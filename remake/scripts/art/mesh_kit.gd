extends RefCounted
## MeshKit: a small procedural modelling toolkit used by the art builders.
##
## Geometry is collected per material key ("paint", "concrete", "glass"...) and committed into ONE
## ArrayMesh with one surface per material. Every vertex carries:
##   COLOR.rgb = linear tint (set with `tint()` from an sRGB colour), COLOR.a = edge mask / flex weight
##   UV        = panel UVs where it matters (screens, windows, leaves), else (0,0)
## A transform stack (`push`/`pop`) places parts. All `tri`/`quad` input is counter-clockwise seen from
## the outside (normal = (b-a)x(c-a)); the kit emits Godot's clockwise front-face order.

var xf := Transform3D.IDENTITY
var color := Color(1, 1, 1, 0)   # linear rgb + edge/flex alpha
var _stack: Array[Transform3D] = []
var _cstack: Array[Color] = []
var _st := {}
## Optional material-key remap applied to everything drawn (e.g. {"paint": "grime_paint"}: a builder switches a
## whole model to the weathered variants without touching every call).
var key_map := {}
## Optional colour grade of non-emissive surfaces (0..1): desaturates and darkens vertex tints (gritty look).
## Emissive / glass / window keys keep their colours (window uses COLOR.rg as a per-pane seed).
var grade := 0.0
const _NO_GRADE := ["glow", "glow_soft", "glow_flicker", "screen", "screen_amber", "laser", "window", "glass",
	"sand", "foliage", "foliage_glow", "formec_signal", "formec_emitter", "formec_hover", "formec_glass"]


# ------------------------------------------------------------------ state

func push(t: Transform3D = Transform3D.IDENTITY) -> void:
	_stack.push_back(xf)
	xf = xf * t


func pop() -> void:
	xf = _stack.pop_back()


func push_at(pos: Vector3, rot_y := 0.0, scl := Vector3.ONE) -> void:
	push(Transform3D(Basis(Vector3.UP, rot_y).scaled(scl), pos))


## Set the current tint from an sRGB colour (e.g. an EGA palette colour or a hand-picked one).
func tint(c: Color, alpha := -1.0) -> void:
	var l := c.srgb_to_linear()
	color = Color(l.r, l.g, l.b, color.a if alpha < 0.0 else alpha)


func push_tint(c: Color) -> void:
	_cstack.push_back(color)
	tint(c)


func pop_tint() -> void:
	color = _cstack.pop_back()


func _s(key: String) -> SurfaceTool:
	key = key_map.get(key, key)
	if not _st.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[key] = st
	return _st[key]


func has_surface(key: String) -> bool:
	return _st.has(key_map.get(key, key))


## Graded vertex colour for material `key` (see `grade`).
func _g(key: String, c: Color) -> Color:
	if grade <= 0.0 or key_map.get(key, key) in _NO_GRADE:
		return c
	var l := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
	var d := Color(l, l, l, c.a).lerp(c, 1.0 - grade)
	return Color(d.r * (1.0 - grade * 0.25), d.g * (1.0 - grade * 0.25), d.b * (1.0 - grade * 0.25), c.a)


# ------------------------------------------------------------------ primitives

func _nx(n: Vector3) -> Vector3:
	return (xf.basis.inverse().transposed() * n).normalized()


func _v(st: SurfaceTool, p: Vector3, n: Vector3, uv: Vector2, c: Color) -> void:
	st.set_color(c)
	st.set_normal(n)
	st.set_uv(uv)
	st.add_vertex(p)


## Flat triangle in local space (CCW seen from outside).
func tri(key: String, a: Vector3, b: Vector3, c: Vector3, e := -1.0, uva := Vector2.ZERO, uvb := Vector2.ZERO, uvc := Vector2.ZERO) -> void:
	var wa := xf * a
	var wb := xf * b
	var wc := xf * c
	var n := (wb - wa).cross(wc - wa)
	if n.length_squared() < 1e-14:
		return
	n = n.normalized()
	var col := _g(key, color)
	if e >= 0.0:
		col.a = e
	var st := _s(key)
	_v(st, wa, n, uva, col)
	_v(st, wc, n, uvc, col)
	_v(st, wb, n, uvb, col)


## Smooth triangle with explicit local normals.
func tri_n(key: String, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ca := Color(-1, 0, 0), cb := Color(-1, 0, 0), cc := Color(-1, 0, 0), uva := Vector2.ZERO, uvb := Vector2.ZERO, uvc := Vector2.ZERO) -> void:
	var st := _s(key)
	var wa := xf * a
	var wb := xf * b
	var wc := xf * c
	if ((wb - wa).cross(wc - wa)).length_squared() < 1e-16:
		return
	_v(st, wa, _nx(na), uva, _g(key, color if ca.r < 0.0 else ca))
	_v(st, wc, _nx(nc), uvc, _g(key, color if cc.r < 0.0 else cc))
	_v(st, wb, _nx(nb), uvb, _g(key, color if cb.r < 0.0 else cb))


func quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, e := -1.0, uv := true) -> void:
	if uv:
		tri(key, a, b, c, e, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
		tri(key, a, c, d, e, Vector2(0, 1), Vector2(1, 0), Vector2(0, 0))
	else:
		tri(key, a, b, c, e)
		tri(key, a, c, d, e)


## Convex polygon (CCW from outside), fan-triangulated.
func poly(key: String, pts: Array, e := -1.0) -> void:
	for i in range(1, pts.size() - 1):
		tri(key, pts[0], pts[i], pts[i + 1], e)


## Outward-facing triangle for convex solids: flips so the normal points away from `center`.
func tri_out(key: String, a: Vector3, b: Vector3, c: Vector3, center: Vector3, e := -1.0) -> void:
	var n := (b - a).cross(c - a)
	if n.dot((a + b + c) / 3.0 - center) < 0.0:
		tri(key, a, c, b, e)
	else:
		tri(key, a, b, c, e)


## Chamfered box centred at `c`. Bevel strips get edge alpha 1 (drives edge wear in the shader).
func box(key: String, c: Vector3, size: Vector3, bevel := 0.0) -> void:
	var h := size * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.9)
	if b <= 0.0005:
		_plain_box(key, c, h)
		return
	var e0 := color.a
	# point on face `ax` for corner signs s
	var P := func(s: Vector3, ax: int) -> Vector3:
		var p := Vector3()
		for i in 3:
			p[i] = s[i] * (h[i] if i == ax else h[i] - b)
		return c + p
	for ax in 3:
		for sgn in [-1.0, 1.0]:
			var u := (ax + 1) % 3
			var v := (ax + 2) % 3
			var pts := []
			for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var s := Vector3()
				s[ax] = sgn
				s[u] = k[0]
				s[v] = k[1]
				pts.append(P.call(s, ax))
			tri_out(key, pts[0], pts[1], pts[2], c, e0)
			tri_out(key, pts[0], pts[2], pts[3], c, e0)
	# edges
	for ax in 3:   # edge runs along ax
		var u := (ax + 1) % 3
		var v := (ax + 2) % 3
		for su in [-1.0, 1.0]:
			for sv in [-1.0, 1.0]:
				var s0 := Vector3()
				s0[ax] = -1.0
				s0[u] = su
				s0[v] = sv
				var s1 := s0
				s1[ax] = 1.0
				var a0: Vector3 = P.call(s0, u)
				var a1: Vector3 = P.call(s1, u)
				var b1: Vector3 = P.call(s1, v)
				var b0: Vector3 = P.call(s0, v)
				tri_out(key, a0, a1, b1, c, 1.0)
				tri_out(key, a0, b1, b0, c, 1.0)
	# corners
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var s := Vector3(sx, sy, sz)
				tri_out(key, P.call(s, 0), P.call(s, 1), P.call(s, 2), c, 1.0)


func _plain_box(key: String, c: Vector3, h: Vector3) -> void:
	for ax in 3:
		for sgn in [-1.0, 1.0]:
			var u := (ax + 1) % 3
			var v := (ax + 2) % 3
			var pts := []
			for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var p := Vector3()
				p[ax] = sgn * h[ax]
				p[u] = k[0] * h[u]
				p[v] = k[1] * h[v]
				pts.append(c + p)
			tri_out(key, pts[0], pts[1], pts[2], c)
			tri_out(key, pts[0], pts[2], pts[3], c)


## Box between two corner points.
func box_mm(key: String, a: Vector3, b: Vector3, bevel := 0.0) -> void:
	box(key, (a + b) * 0.5, (b - a).abs(), bevel)


## Box oriented along the segment a->b (e.g. beams, struts), cross-section w x d.
func beam(key: String, a: Vector3, b: Vector3, w: float, d: float, bevel := 0.0, up := Vector3.UP) -> void:
	var dir := b - a
	var l := dir.length()
	if l < 1e-5:
		return
	var z := dir / l
	var x := up.cross(z)
	if x.length() < 0.01:
		x = Vector3.RIGHT.cross(z)
	x = x.normalized()
	var y := z.cross(x)
	push(Transform3D(Basis(x, y, z), (a + b) * 0.5))
	box(key, Vector3.ZERO, Vector3(w, d, l), bevel)
	pop()


## Lathe / surface of revolution around local Y. profile = [Vector2(radius, y), ...] bottom to top.
func lathe(key: String, profile: Array, segs := 16, smooth := true, a0 := 0.0, a1 := TAU, cap := false) -> void:
	var full := is_equal_approx(a1 - a0, TAU)
	var nring := segs if full else segs + 1
	# per-profile-point 2D normals
	var pn := []
	for i in profile.size():
		var p0: Vector2 = profile[maxi(i - 1, 0)]
		var p1: Vector2 = profile[mini(i + 1, profile.size() - 1)]
		var t := (p1 - p0).normalized()
		pn.append(Vector2(t.y, -t.x))   # outward (radius grows -> normal points out)
	for i in profile.size() - 1:
		var pa: Vector2 = profile[i]
		var pb: Vector2 = profile[i + 1]
		var seg_n := Vector2((pb - pa).y, -(pb - pa).x).normalized()
		for j in segs:
			var t0 := a0 + (a1 - a0) * float(j) / segs
			var t1 := a0 + (a1 - a0) * float(j + 1) / segs
			var c0 := Vector3(cos(t0), 0, sin(t0))
			var c1 := Vector3(cos(t1), 0, sin(t1))
			var A := c0 * pa.x + Vector3(0, pa.y, 0)
			var B := c1 * pa.x + Vector3(0, pa.y, 0)
			var C := c1 * pb.x + Vector3(0, pb.y, 0)
			var D := c0 * pb.x + Vector3(0, pb.y, 0)
			var na: Vector2 = pn[i] if smooth else seg_n
			var nb: Vector2 = pn[i + 1] if smooth else seg_n
			var nA := c0 * na.x + Vector3(0, na.y, 0)
			var nB := c1 * na.x + Vector3(0, na.y, 0)
			var nC := c1 * nb.x + Vector3(0, nb.y, 0)
			var nD := c0 * nb.x + Vector3(0, nb.y, 0)
			var uA := Vector2(float(j) / segs, pa.y)
			# CCW from outside: A (t0,bottom) -> D (t0,top) -> C (t1, top): check orientation
			tri_n(key, A, D, C, nA, nD, nC)
			tri_n(key, A, C, B, nA, nC, nB)
	if cap:
		var top: Vector2 = profile[profile.size() - 1]
		var bot: Vector2 = profile[0]
		if top.x > 0.001:
			disc(key, Vector3(0, top.y, 0), top.x, segs, true)
		if bot.x > 0.001:
			disc(key, Vector3(0, bot.y, 0), bot.x, segs, false)


func disc(key: String, c: Vector3, r: float, segs := 16, up := true) -> void:
	for j in segs:
		var t0 := TAU * j / segs
		var t1 := TAU * (j + 1) / segs
		var a := c + Vector3(cos(t0), 0, sin(t0)) * r
		var b := c + Vector3(cos(t1), 0, sin(t1)) * r
		if up:
			tri(key, c, b, a)
		else:
			tri(key, c, a, b)


## Cylinder / cone frustum along local Y from y0 to y1.
func cyl(key: String, c: Vector3, r0: float, r1: float, h: float, segs := 12, caps := true, smooth := true) -> void:
	push(Transform3D(Basis.IDENTITY, c))
	lathe(key, [Vector2(r0, 0), Vector2(r1, h)], segs, smooth, 0.0, TAU, caps)
	pop()


## Cylinder between two points.
func rod(key: String, a: Vector3, b: Vector3, r: float, segs := 8, caps := true, r1 := -1.0) -> void:
	var dir := b - a
	var l := dir.length()
	if l < 1e-5:
		return
	var y := dir / l
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	push(Transform3D(Basis(x, y, z), a))
	lathe(key, [Vector2(r, 0), Vector2(r if r1 < 0.0 else r1, l)], segs, true, 0.0, TAU, caps)
	pop()


## Ellipsoid.
func sphere(key: String, c: Vector3, r: Vector3, rings := 8, segs := 12) -> void:
	var prof := []
	for i in rings + 1:
		var t := -PI / 2 + PI * i / rings
		prof.append(Vector2(cos(t), sin(t)))
	push(Transform3D(Basis.from_scale(r), c))
	# ellipsoid normals: lathe normals on a unit sphere then _nx handles the non-uniform scale
	lathe(key, prof, segs, true)
	pop()


## Tube along a polyline with per-point radius (pipes, cables, stems, tentacles).
## `flex` (optional) per point goes to COLOR.a (foliage wind weight).
func tube(key: String, pts: Array, radii: Array, segs := 8, cap_end := true, flex: Array = []) -> void:
	var n := pts.size()
	if n < 2:
		return
	var frames := []
	var t0: Vector3 = (pts[1] - pts[0]).normalized()
	var ref := Vector3.UP if absf(t0.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var nrm := t0.cross(ref).normalized()
	for i in n:
		var t: Vector3
		if i == 0:
			t = (pts[1] - pts[0]).normalized()
		elif i == n - 1:
			t = (pts[n - 1] - pts[n - 2]).normalized()
		else:
			t = ((pts[i + 1] - pts[i]).normalized() + (pts[i] - pts[i - 1]).normalized()).normalized()
		nrm = (nrm - t * nrm.dot(t)).normalized()
		frames.append([t, nrm, t.cross(nrm)])
	var rings := []
	for i in n:
		var f: Array = frames[i]
		var ring := []
		for j in segs:
			var a := TAU * j / segs
			var d: Vector3 = f[1] * cos(a) + f[2] * sin(a)
			ring.append([pts[i] + d * float(radii[i]), d])
		rings.append(ring)
	for i in n - 1:
		var ca := color
		var cb := color
		if flex.size() == n:
			ca.a = flex[i]
			cb.a = flex[i + 1]
		for j in segs:
			var k := (j + 1) % segs
			var A: Array = rings[i][j]
			var B: Array = rings[i][k]
			var C: Array = rings[i + 1][k]
			var D: Array = rings[i + 1][j]
			tri_n(key, A[0], B[0], C[0], A[1], B[1], C[1], ca, ca, cb)
			tri_n(key, A[0], C[0], D[0], A[1], C[1], D[1], ca, cb, cb)
	if cap_end and float(radii[n - 1]) > 0.0005:
		var c: Vector3 = pts[n - 1]
		var tt: Vector3 = frames[n - 1][0]
		for j in segs:
			var k := (j + 1) % segs
			tri(key, c, rings[n - 1][j][0], rings[n - 1][k][0])
	if float(radii[0]) > 0.0005:
		var c0: Vector3 = pts[0]
		for j in segs:
			var k := (j + 1) % segs
			tri(key, c0, rings[0][k][0], rings[0][j][0])


## Vertical prism from a 2D outline (x, z), CCW seen from above, between y0 and y1.
func prism(key: String, outline: Array, y0: float, y1: float, top := true, bottom := false, e := -1.0) -> void:
	var m := outline.size()
	var area := 0.0
	for i in m:
		var p0: Vector2 = outline[i]
		var p1: Vector2 = outline[(i + 1) % m]
		area += p0.x * p1.y - p1.x * p0.y
	if area > 0.0:
		outline = outline.duplicate()
		outline.reverse()
	for i in m:
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % m]
		quad(key, Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y), e, false)
	var pk := PackedVector2Array(outline)
	var idx := Geometry2D.triangulate_polygon(pk)
	for i in range(0, idx.size(), 3):
		var p: Vector2 = pk[idx[i]]
		var q: Vector2 = pk[idx[i + 1]]
		var r: Vector2 = pk[idx[i + 2]]
		if top:
			tri_out(key, Vector3(p.x, y1, p.y), Vector3(q.x, y1, q.y), Vector3(r.x, y1, r.y), Vector3((p.x + q.x + r.x) / 3.0, y1 - 1.0, (p.y + q.y + r.y) / 3.0))
		if bottom:
			tri_out(key, Vector3(p.x, y0, p.y), Vector3(q.x, y0, q.y), Vector3(r.x, y0, r.y), Vector3((p.x + q.x + r.x) / 3.0, y0 + 1.0, (p.y + q.y + r.y) / 3.0))


## Flat UV-mapped panel: origin + u (width vector) + v (height vector); normal = u x v.
func panel(key: String, o: Vector3, u: Vector3, v: Vector3) -> void:
	tri(key, o, o + u, o + u + v, -1.0, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
	tri(key, o, o + u + v, o + v, -1.0, Vector2(0, 1), Vector2(1, 0), Vector2(0, 0))


# ------------------------------------------------------------------ output

## Commits all surfaces into one ArrayMesh; `materials` maps key -> Material.
func commit(materials: Dictionary, lods := false) -> ArrayMesh:
	var keys := _st.keys()
	keys.sort()
	if not lods:
		var mesh := ArrayMesh.new()
		for key in keys:
			var st: SurfaceTool = _st[key]
			st.index()
			st.commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, materials.get(key))
			mesh.surface_set_name(mesh.get_surface_count() - 1, key)
		return mesh
	var im := ImporterMesh.new()
	for key in keys:
		var st: SurfaceTool = _st[key]
		st.index()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, materials.get(key), key)
	im.generate_lods(60.0, 0.0, [])
	return im.get_mesh()


func triangle_count() -> int:
	var n := 0
	for k in _st:
		var arr: Array = (_st[k] as SurfaceTool).commit_to_arrays()
		n += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n
