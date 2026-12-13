extends RefCounted
## Helpers of the AGE art pass, group 1 (scripts/art/age/models_age_g1_*.gd): the original AGE model's faces in
## metres, its colours read through the level's VGA palette (JOUR_<planet>), a "shell" built on the original faces
## (the remake keeps the original's shape, footprint and proportions) with bevelled edge trims, and generic
## weathering of a face (dirt rising from the ground, rust / water / soot runs from the top edge, blotches, cracks,
## scuffs, spray marks), every decal kept inside the face's own outline and 3..12 mm off it (never coplanar).
## Art direction (user, standing): worn, gritty and dirty, at least the detail of GE's latest passes.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")

const RUST := Color(0.36, 0.18, 0.08)
const SOOT := Color(0.05, 0.045, 0.04)
const DIRT := Color(0.2, 0.16, 0.12)
const WATER := Color(0.13, 0.12, 0.11)
const OIL := Color(0.07, 0.06, 0.05)
const GUNMETAL := Color(0.25, 0.26, 0.27)
const CONCRETE := Color(0.52, 0.5, 0.46)
const HAZARD := Color(0.75, 0.58, 0.14)

static var _pal := {}


## Colour `idx` of the level palette of `planet` (1 city / prison, 2 fortress, 4 island) as an sRGB Color; a
## gradient colour (>= 16) gives the middle of its ramp.
static func pc(planet: int, idx: int) -> Color:
	if not _pal.has(planet):
		_pal[planet] = AgePalette.clt("JOUR_%d.CLT" % planet)
	var p: PackedColorArray = _pal[planet]
	if idx >= 16:
		idx = (idx & 0xF0) + 7
	return p[idx] if idx < p.size() else Color.GRAY


## Palette colour turned into a believable worn material tint: muted (`mute` 0..1) and pulled `toward` a
## natural colour by `pull`.
static func tone(planet: int, idx: int, mute := 0.4, toward := Color(-1, 0, 0), pull := 0.3) -> Color:
	var c := pc(planet, idx)
	if toward.r >= 0.0:
		c = c.lerp(toward, pull * 0.65)   # keep the original palette's identity (GE: EGA colours as base tints)
	return PropKit.mute(c, mute * 0.7)


static func model(name: String) -> Model3D:
	for ext in [".3D", ".3DB"]:
		var m := Model3D.load_model(name + ext)
		if m and not m.is_sprite():
			return m
	return null


## The polygon points of face fi in metres (Godot frame), [] for a line / point face.
static func face_pts(m: Model3D, fi: int) -> Array:
	var f: PackedInt32Array = m.faces[fi]
	var out := []
	if f.size() < 3:
		return out
	for i in f:
		out.append(m.vertices[i] * Model3D.unit_scale)
	return out


static func vtx(m: Model3D, i: int) -> Vector3:
	return m.vertices[i] * Model3D.unit_scale


static func centroid(pts: Array) -> Vector3:
	var c := Vector3.ZERO
	for p in pts:
		c += p
	return c / maxf(pts.size(), 1)


## Newell normal of a polygon (not normalised for degenerate input).
static func normal(pts: Array) -> Vector3:
	var n := Vector3.ZERO
	for i in pts.size():
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % pts.size()]
		n += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
	return n.normalized() if n.length() > 1e-9 else Vector3.UP


## Normal of the face pointing away from `inside` (a point inside the solid).
static func out_normal(pts: Array, inside: Vector3) -> Vector3:
	var n := normal(pts)
	return -n if n.dot(centroid(pts) - inside) < 0.0 else n


## Draws a face polygon (fan) facing away from `inside` (both sides when `both`).
static func face(k: MeshKit, key: String, pts: Array, inside: Vector3, both := false, e := 0.0) -> void:
	var c := centroid(pts)
	var n := out_normal(pts, inside)
	for i in range(1, pts.size() - 1):
		var a: Vector3 = pts[0]
		var b: Vector3 = pts[i]
		var d: Vector3 = pts[i + 1]
		if (b - a).cross(d - a).dot(n) < 0.0:
			k.tri(key, a, d, b, e)
			if both:
				k.tri(key, a, b, d, e)
		else:
			k.tri(key, a, b, d, e)
			if both:
				k.tri(key, a, d, b, e)
	if c == Vector3.INF:
		pass


## Polygon moved `d` metres along its outward normal.
static func offset(pts: Array, inside: Vector3, d: float) -> Array:
	var n := out_normal(pts, inside)
	var out := []
	for p in pts:
		out.append(p + n * d)
	return out


## Polygon shrunk towards its centroid by `d` metres (approximate inset for convex faces).
static func inset(pts: Array, d: float) -> Array:
	var c := centroid(pts)
	var out := []
	for p in pts:
		var v: Vector3 = p - c
		var l := v.length()
		out.append(c + v * maxf(0.0, (l - d) / maxf(l, 1e-6)))
	return out


## Bevelled trim beams along the edges of a polygon (edge alpha 1: the shaders wear them first). Edges lying on
## the ground (y < 0.02 at both ends) are skipped.
static func trims(k: MeshKit, key: String, pts: Array, inside: Vector3, w: float, col: Color, skip_ground := true) -> void:
	k.push_tint(col)
	var n := out_normal(pts, inside)
	for i in pts.size():
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % pts.size()]
		if skip_ground and a.y < 0.02 and b.y < 0.02:
			continue
		k.color.a = 1.0
		k.beam(key, a, b, w, w, w * 0.3, n if absf(n.dot((b - a).normalized())) < 0.9 else Vector3.UP)
	k.color.a = 0.0
	k.pop_tint()


# ------------------------------------------------------------------ plane frames

## Frame on a face: +Z = outward normal, +Y up the face (or along the face's depth for a horizontal face), origin
## at the centroid. Returns [xf, poly2d (PackedVector2Array in the frame)].
static func frame(pts: Array, inside: Vector3) -> Array:
	var n := out_normal(pts, inside)
	var c := centroid(pts)
	var xdir := Vector3.UP.cross(n)
	if xdir.length() < 0.2:   # horizontal face: X along its longest edge
		var best := 0.0
		for i in pts.size():
			var e: Vector3 = pts[(i + 1) % pts.size()] - pts[i]
			if e.length() > best:
				best = e.length()
				xdir = e
	var xf := PropKit.plane_xf(c, xdir, n)
	if absf(n.y) < 0.95 and xf.basis.y.y < 0.0:
		xf = PropKit.plane_xf(c, -xdir, n)
	var inv := xf.affine_inverse()
	var poly := PackedVector2Array()
	for p in pts:
		var q: Vector3 = inv * p
		poly.append(Vector2(q.x, q.y))
	return [xf, poly]


## True when the rectangle (x0, y0) - (x1, y1) lies inside the 2D polygon (corners and edge midpoints).
static func fits(poly: PackedVector2Array, x0: float, y0: float, x1: float, y1: float) -> bool:
	for p in [Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1), Vector2((x0 + x1) * 0.5, y0),
			Vector2((x0 + x1) * 0.5, y1), Vector2(x0, (y0 + y1) * 0.5), Vector2(x1, (y0 + y1) * 0.5)]:
		if not Geometry2D.is_point_in_polygon(p, poly):
			return false
	return true


## The x range of the polygon's horizontal slice at height y (empty Vector2(1, -1) if none).
static func span_at(poly: PackedVector2Array, y: float) -> Vector2:
	var lo := INF
	var hi := -INF
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		if (a.y - y) * (b.y - y) <= 0.0 and absf(a.y - b.y) > 1e-6:
			var t := (y - a.y) / (b.y - a.y)
			var x := lerpf(a.x, b.x, t)
			lo = minf(lo, x)
			hi = maxf(hi, x)
		elif absf(a.y - y) < 1e-6:
			lo = minf(lo, a.x)
			hi = maxf(hi, a.x)
	return Vector2(lo, hi) if lo <= hi else Vector2(1, -1)


static func ybounds(poly: PackedVector2Array) -> Vector2:
	var lo := INF
	var hi := -INF
	for p in poly:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	return Vector2(lo, hi)


## A random point inside the polygon with a clear margin r (or Vector2.INF after 30 tries).
static func inside_pt(poly: PackedVector2Array, rng: RandomNumberGenerator, r: float) -> Vector2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in poly:
		lo = lo.min(p)
		hi = hi.max(p)
	for i in 30:
		var p := Vector2(rng.randf_range(lo.x, hi.x), rng.randf_range(lo.y, hi.y))
		if fits(poly, p.x - r, p.y - r, p.x + r, p.y + r):
			return p
	return Vector2.INF


# ------------------------------------------------------------------ weathering

## Weathers one face (`pts`, metres, outward away from `inside`) in material `key` whose tint is `wall`:
## opts: dirt (0..1, ground band if the face reaches the ground), runs (count of rust / water / soot runs from the
## top edge), run_col, blotches, cracks, scuffs, spray (spray-mark tags), z0 (first decal offset).
static func weather(k: MeshKit, rng: RandomNumberGenerator, key: String, pts: Array, inside: Vector3, wall: Color, opts := {}) -> void:
	var fr := frame(pts, inside)
	var xf: Transform3D = fr[0]
	var poly: PackedVector2Array = fr[1]
	var yb := ybounds(poly)
	var z := float(opts.get("z0", 0.004))
	var vertical: bool = absf(xf.basis.z.y) < 0.75
	k.push(xf)
	# dirt / sand scour rising from the ground
	var low: float = (xf * Vector3(0, yb.x, 0)).y
	if vertical and low < 0.05 and float(opts.get("dirt", 0.8)) > 0.0:
		var h := clampf((yb.y - yb.x) * 0.3, 0.25, 1.1) * float(opts.get("dirt", 0.8))
		var s0 := span_at(poly, yb.x + 0.01)
		var s1 := span_at(poly, yb.x + h * 1.3)
		var x0 := maxf(s0.x, s1.x) + 0.03
		var x1 := minf(s0.y, s1.y) - 0.03
		if x1 - x0 > 0.2:
			k.push(Transform3D(Basis.IDENTITY, Vector3(0, yb.x, 0)))
			ArchKit.base_stain(k, rng, key, wall, opts.get("dirt_col", DIRT), x0, x1, h, z, 0.8)
			k.pop()
	z += 0.004
	# runs from the top edge (rust / water / soot)
	var runs := int(opts.get("runs", 3))
	if vertical and runs > 0:
		var top := yb.y - 0.03
		var length := clampf((yb.y - yb.x) * 0.55, 0.3, 2.2)
		var s := span_at(poly, top - length)
		var s2 := span_at(poly, top)
		var x0 := maxf(s.x, s2.x) + 0.08
		var x1 := minf(s.y, s2.y) - 0.08
		if x1 - x0 > 0.15:
			ArchKit.streaks(k, rng, key, wall, opts.get("run_col", WATER), x0, x1, top, length, runs, z, 0.75)
	z += 0.004
	# blotches (rust bloom, oil, soot)
	for i in int(opts.get("blotches", 2)):
		var r := rng.randf_range(0.12, 0.35) * float(opts.get("blotch_size", 1.0))
		var p := inside_pt(poly, rng, r)
		if p != Vector2.INF:
			var cols: Array = opts.get("blotch_cols", [RUST, DIRT, OIL])
			ArchKit.smudge(k, rng, key, wall, cols[rng.randi() % cols.size()], p.x, p.y, r, r * 0.8, z, 0.7)
	z += 0.004
	for i in int(opts.get("cracks", 0)):
		var p := inside_pt(poly, rng, 0.4)
		if p != Vector2.INF:
			ArchKit.crack(k, rng, p.x, p.y, rng.randf_range(0.25, 0.6), rng.randf_range(-2.5, -0.6), z)
	var sc := int(opts.get("scuffs", 0))
	if sc > 0:
		var p := inside_pt(poly, rng, 0.3)
		if p != Vector2.INF:
			PropKit.scratches(k, rng, p.x, p.y, 0.5, 0.4, sc, z + 0.002)
	if int(opts.get("spray", 0)) > 0 and vertical:
		var p := inside_pt(poly, rng, 0.55)
		if p != Vector2.INF and (xf * Vector3(0, p.y, 0)).y < 2.4:
			ArchKit.graffiti(k, rng, p.x, p.y, 0.9, 0.5, z + 0.004, int(opts.spray))
	k.pop()


## The original's faces as a shell: every polygon face of `m` (lines and points skipped) drawn in material
## `key_of.call(colour)` (default "grime_paint") with tint `tint_of.call(colour)`, facing away from `inside`
## (both sides for two-sided faces, sidedness flag 0 / 2). Returns [[pts, colour, key, tint], ...].
static func shell(k: MeshKit, m: Model3D, inside: Vector3, key_of: Callable, tint_of: Callable, skip: Array = []) -> Array:
	var out := []
	for fi in m.faces.size():
		if fi in skip:
			continue
		var pts := face_pts(m, fi)
		if pts.size() < 3:
			continue
		var col := m.face_colors[fi]
		var key: String = key_of.call(col)
		var tint: Color = tint_of.call(col)
		k.push_tint(tint)
		face(k, key, pts, inside, (m.face_flags[fi] & 3) != 1)
		k.pop_tint()
		out.append([pts, col, key, tint, fi])
	return out


## Lamp housing with a glowing lens on a plane frame (+Z out): state 0 lit, 1 flickering, 2 dead.
static func lamp(k: MeshKit, x: float, y: float, z: float, state := 0, light := Color(1.0, 0.82, 0.55), s := 1.0) -> void:
	k.push_tint(GUNMETAL)
	k.box("grimy", Vector3(x, y, z + 0.04 * s), Vector3(0.22, 0.12, 0.08) * s, 0.01 * s)
	k.pop_tint()
	if state == 2:
		k.push_tint(Color(0.18, 0.17, 0.15))
		k.box("grimy_glass", Vector3(x, y - 0.01 * s, z + 0.085 * s), Vector3(0.18, 0.05, 0.02) * s, 0.004)
		k.pop_tint()
	else:
		k.push_tint(light)
		k.box("glow_flicker" if state == 1 else "glow", Vector3(x, y - 0.01 * s, z + 0.085 * s), Vector3(0.18, 0.05, 0.02) * s, 0.004)
		k.pop_tint()


## An omni light (no shadow, distance fade) for lamps / glows.
static func omni(pos: Vector3, col: Color, energy: float, rng_: float, fade := 40.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng_
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = fade
	l.distance_fade_length = fade * 0.3
	return l


## Plane frame at `o` on a face with outward normal `n`, +Y up the face (X = UP x n: to the right for a viewer
## looking at the face). Horizontal faces: X = +X.
static func up_xf(o: Vector3, n: Vector3) -> Transform3D:
	n = n.normalized()
	var x := Vector3.UP.cross(n)
	if x.length() < 0.05:
		x = Vector3.RIGHT
	return PropKit.plane_xf(o, x, n)


## The y range of the polygon's vertical slice at x.
static func vspan_at(poly: PackedVector2Array, x: float) -> Vector2:
	var t := PackedVector2Array()
	for p in poly:
		t.append(Vector2(p.y, p.x))
	return span_at(t, x)


## Surface articulation of a big face, drawn in the face's own material `key` (darker tint, 3 mm off it, clipped to
## the outline): style "formwork" (cast concrete: lift joints every ~0.6 m, panel joints every ~1.2 m, tie holes),
## "plates" (steel: plate seams in a grid with bolt rows in `fine`), "planks" (boards: vertical joints, nail
## heads), "blocks" (masonry courses, staggered joints). `pitch` scales the grid.
static func panelize(k: MeshKit, rng: RandomNumberGenerator, key: String, pts: Array, inside: Vector3, wall: Color,
		style := "formwork", fine: MeshKit = null, pitch := 1.0) -> void:
	var fr := frame(pts, inside)
	var xf: Transform3D = fr[0]
	var poly: PackedVector2Array = fr[1]
	var yb := ybounds(poly)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in poly:
		lo = lo.min(p)
		hi = hi.max(p)
	var joint := wall.darkened(0.45)
	var z := 0.02
	var w := 0.022
	var hstep := 0.6 * pitch
	var vstep := 1.2 * pitch
	match style:
		"plates":
			hstep = 0.9 * pitch
			vstep = 1.1 * pitch
			w = 0.014
		"planks":
			hstep = 0.0
			vstep = 0.2 * pitch
			w = 0.012
		"blocks":
			hstep = 0.3 * pitch
			vstep = 0.6 * pitch
			w = 0.016
	k.push(xf)
	k.push_tint(joint)
	# horizontal joints
	if hstep > 0.0:
		var y := yb.x + hstep
		var row := 0
		while y < yb.y - 0.05:
			var s := span_at(poly, y)
			if s.y - s.x > 0.1:
				k.quad(key, Vector3(s.x + 0.01, y - w * 0.5, z), Vector3(s.y - 0.01, y - w * 0.5, z), Vector3(s.y - 0.01, y + w * 0.5, z), Vector3(s.x + 0.01, y + w * 0.5, z), -1.0, false)
				if style == "blocks":
					# staggered head joints in this course
					var x := s.x + (vstep * 0.5 if row % 2 == 1 else 0.0) + vstep
					while x < s.y - 0.05:
						if Geometry2D.is_point_in_polygon(Vector2(x, y + hstep * 0.5), poly) and Geometry2D.is_point_in_polygon(Vector2(x, y + hstep - 0.01), poly):
							k.quad(key, Vector3(x - w * 0.5, y, z), Vector3(x + w * 0.5, y, z), Vector3(x + w * 0.5, y + hstep, z), Vector3(x - w * 0.5, y + hstep, z), -1.0, false)
						x += vstep
			y += hstep
			row += 1
	# vertical joints
	if style != "blocks":
		var x2 := lo.x + vstep * rng.randf_range(0.6, 1.0)
		while x2 < hi.x - 0.05:
			var s2 := vspan_at(poly, x2)
			if s2.y - s2.x > 0.1:
				k.quad(key, Vector3(x2 - w * 0.5, s2.x + 0.01, z), Vector3(x2 + w * 0.5, s2.x + 0.01, z), Vector3(x2 + w * 0.5, s2.y - 0.01, z), Vector3(x2 - w * 0.5, s2.y - 0.01, z), -1.0, false)
				if style == "plates" and fine:
					fine.push(xf)
					PropKit.bolt_row(fine, Vector3(x2 - 0.04, s2.x + 0.08, z + 0.004), Vector3(x2 - 0.04, s2.y - 0.08, z + 0.004), maxi(2, int((s2.y - s2.x) / 0.3)), 0.014)
					fine.pop()
			x2 += vstep
	k.pop_tint()
	# tie holes (formwork) / nail heads (planks)
	if style == "formwork" or style == "planks":
		k.push_tint(wall.darkened(0.6))
		var y3 := yb.x + hstep * 0.5 if style == "formwork" else yb.x + 0.3
		var ystep := hstep if style == "formwork" else 0.9 * pitch
		while y3 < yb.y - 0.05:
			var s3 := span_at(poly, y3)
			var x3 := s3.x + 0.3
			while x3 < s3.y - 0.15:
				var r := 0.022 if style == "formwork" else 0.01
				if Geometry2D.is_point_in_polygon(Vector2(x3, y3), poly):
					k.quad(key, Vector3(x3 - r, y3 - r, z + 0.001), Vector3(x3 + r, y3 - r, z + 0.001), Vector3(x3 + r, y3 + r, z + 0.001), Vector3(x3 - r, y3 + r, z + 0.001), -1.0, false)
				x3 += 0.6 * pitch if style == "formwork" else vstep
			y3 += ystep
		k.pop_tint()
	k.pop()


## Hazard stripes on a vertical strip (x0, y0, w, h) of the plane frame (PropKit.stripes is for horizontal strips).
static func vstripes(k: MeshKit, x0: float, y0: float, w: float, h: float, z := 0.004, pitch := 0.14) -> void:
	k.push(Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3.ZERO))
	PropKit.stripes(k, y0, -(x0 + w), h, w, z, HAZARD, Color(0.06, 0.06, 0.06), pitch)
	k.pop()


## Tyre / skid tracks on the ground (y = 4 mm) from a to b (dashed, uneven), width w, colour col.
static func tracks(k: MeshKit, rng: RandomNumberGenerator, a: Vector3, b: Vector3, w: float, col := Color(0.12, 0.11, 0.1)) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.1:
		return
	var dir := d / l
	var side := Vector3(-dir.z, 0, dir.x)
	var t := 0.0
	while t < l:
		var seg := rng.randf_range(0.4, 1.2)
		var t1 := minf(l, t + seg)
		var ww := w * rng.randf_range(0.6, 1.0)
		var p0 := a + dir * t + side * rng.randf_range(-0.02, 0.02)
		var p1 := a + dir * t1 + side * rng.randf_range(-0.02, 0.02)
		k.push_tint(col.lerp(Color(0.25, 0.23, 0.2), rng.randf_range(0.0, 0.4)))
		k.quad("matte", Vector3(p0.x, 0.004, p0.z) - side * ww * 0.5, Vector3(p0.x, 0.004, p0.z) + side * ww * 0.5,
			Vector3(p1.x, 0.004, p1.z) + side * ww * 0.5, Vector3(p1.x, 0.004, p1.z) - side * ww * 0.5, -1.0, false)
		k.pop_tint()
		t = t1 + rng.randf_range(0.05, 0.5)


## A wall of sandbags along a -> b (ground points), `rows` high, staggered, sun-faded khaki cloth.
static func sandbags(k: MeshKit, rng: RandomNumberGenerator, a: Vector3, b: Vector3, rows := 2, col := Color(0.46, 0.42, 0.32)) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.3:
		return
	var dir := d / l
	var yaw := atan2(-dir.z, dir.x)
	var bag := Vector3(0.55, 0.14, 0.3)
	for r in rows:
		var n := int(l / (bag.x * 0.92))
		var off := 0.0 if r % 2 == 0 else bag.x * 0.46
		for i in n:
			var t := off + bag.x * 0.5 + i * bag.x * 0.92
			if t > l - bag.x * 0.3:
				break
			var p := a + dir * t + Vector3(0, bag.y * 0.5 + r * bag.y * 0.85, 0)
			k.push_tint(col.lerp(Color(0.33, 0.3, 0.24), rng.randf_range(0.0, 0.6)))
			k.push(Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.12, 0.12)), p))
			k.sphere("cloth", Vector3.ZERO, Vector3(bag.x * 0.5, bag.y * 0.55, bag.z * 0.5) * rng.randf_range(0.9, 1.05), 4, 8)
			k.pop()
			k.pop_tint()


## A drain / service pipe from `top` down to `bottom` with wall brackets and a kinked foot.
static func downpipe(k: MeshKit, top: Vector3, bottom: Vector3, out: Vector3, r := 0.045, col := Color(0.34, 0.33, 0.3)) -> void:
	k.push_tint(col)
	var foot := bottom + out * 0.18
	k.tube("grime_steel", [top, bottom + Vector3(0, 0.25, 0), foot + Vector3(0, 0.06, 0)], [r, r, r * 1.1], 8, true)
	var n := maxi(2, int((top - bottom).length() / 0.9))
	for i in n:
		var p := top.lerp(bottom + Vector3(0, 0.25, 0), (i + 0.5) / n)
		k.box("grime_steel", p - out * r * 0.9, Vector3(r * 2.6, 0.04, r * 2.6), 0.005)
	k.pop_tint()
	k.push_tint(RUST)
	k.push(PropKit.plane_xf(foot + Vector3(0, 0.005, 0) + out * 0.1, Vector3.RIGHT, Vector3.UP))
	PropKit.blotch(k, "matte", 0, 0, 0.22, RandomNumberGenerator.new(), RUST.lerp(DIRT, 0.5), 0.0)
	k.pop()
	k.pop_tint()


## A window on a face plane frame (+Z out; drawn proud of a zero-thickness shell face): frame, pane (the shared
## "window" material: parallax lit interior), sill, optional bars and a grime run under the sill.
static func window(k: MeshKit, cx: float, cy: float, w: float, h: float, frame_col := GUNMETAL, mullions := 1, bars := false, lit := true) -> void:
	var f := 0.06
	k.push_tint(frame_col)
	k.color.a = 1.0
	k.box("grime_paint", Vector3(cx, cy + h * 0.5 + f * 0.5, 0.035), Vector3(w + f * 2, f, 0.07), 0.012)
	k.box("grime_paint", Vector3(cx, cy - h * 0.5 - f * 0.5, 0.035), Vector3(w + f * 2, f, 0.07), 0.012)
	k.box("grime_paint", Vector3(cx - w * 0.5 - f * 0.5, cy, 0.035), Vector3(f, h, 0.07), 0.012)
	k.box("grime_paint", Vector3(cx + w * 0.5 + f * 0.5, cy, 0.035), Vector3(f, h, 0.07), 0.012)
	for i in range(1, mullions + 1):
		var x := cx - w * 0.5 + w * float(i) / (mullions + 1)
		k.box("grime_paint", Vector3(x, cy, 0.03), Vector3(0.035, h, 0.03), 0.008)
	k.color.a = 0.0
	k.pop_tint()
	k.push_tint(CONCRETE.darkened(0.15))
	k.box("grime_concrete", Vector3(cx, cy - h * 0.5 - f - 0.025, 0.06), Vector3(w + 0.2, 0.05, 0.12), 0.012)
	k.pop_tint()
	var old := k.color
	if lit:
		k.color = Color(randf(), randf(), 0.0, 1.0)
		k.panel("window", Vector3(cx - w * 0.5, cy - h * 0.5, 0.012), Vector3(w, 0, 0), Vector3(0, h, 0))
	else:
		k.push_tint(Color(0.12, 0.11, 0.09))
		k.panel("grimy_glass", Vector3(cx - w * 0.5, cy - h * 0.5, 0.012), Vector3(w, 0, 0), Vector3(0, h, 0))
		k.pop_tint()
	k.color = old
	if bars:
		k.push_tint(Color(0.2, 0.19, 0.18))
		var n := maxi(2, int(w / 0.13))
		for i in n:
			var x2 := cx - w * 0.5 + (i + 0.5) * w / n
			k.rod("grime_steel", Vector3(x2, cy - h * 0.5, 0.05), Vector3(x2, cy + h * 0.5, 0.05), 0.012, 5)
		k.pop_tint()


## A door on a face plane frame: frame, two-leaf or single steel door, kick plate, handle, a lamp above.
static func door(k: MeshKit, rng: RandomNumberGenerator, cx: float, w: float, h: float, col: Color, leaves := 1, lamp_state := 0) -> void:
	k.push_tint(GUNMETAL)
	k.color.a = 1.0
	k.box("grime_steel", Vector3(cx, h + 0.04, 0.04), Vector3(w + 0.16, 0.08, 0.08), 0.015)
	k.box("grime_steel", Vector3(cx - w * 0.5 - 0.04, h * 0.5, 0.04), Vector3(0.08, h, 0.08), 0.015)
	k.box("grime_steel", Vector3(cx + w * 0.5 + 0.04, h * 0.5, 0.04), Vector3(0.08, h, 0.08), 0.015)
	k.color.a = 0.0
	k.pop_tint()
	for i in leaves:
		var lw := w / leaves
		var x0 := cx - w * 0.5 + i * lw
		k.push_tint(col)
		k.box("grime_panel", Vector3(x0 + lw * 0.5, h * 0.5, 0.02), Vector3(lw - 0.02, h - 0.01, 0.03), 0.008)
		k.pop_tint()
		k.push_tint(col.darkened(0.3))
		k.box("grime_steel", Vector3(x0 + lw * 0.5, 0.15, 0.04), Vector3(lw - 0.08, 0.28, 0.01), 0.004)
		k.box("grime_steel", Vector3(x0 + lw * 0.5, h * 0.62, 0.04), Vector3(lw * 0.55, 0.03, 0.01), 0.003)
		k.pop_tint()
		k.push_tint(Parts.STEEL)
		var hx := x0 + (lw - 0.1 if i == 0 else 0.1)
		k.box("steel", Vector3(hx, h * 0.48, 0.06), Vector3(0.03, 0.18, 0.03), 0.008)
		k.pop_tint()
		PropKit.scratches(k, rng, x0 + lw * 0.5, h * 0.45, lw * 0.6, 0.6, 4, 0.037)
	lamp(k, cx, h + 0.22, 0.0, lamp_state)


## True when p (metres) is inside the original model's closed solid (ray parity along a skewed +X ray over every
## polygon face; open shells give a best guess).
static func solid_has(m: Model3D, p: Vector3) -> bool:
	var d := Vector3(1.0, 0.0123, 0.0071).normalized()
	var hits := 0
	for fi in m.faces.size():
		var pts := face_pts(m, fi)
		for i in range(1, pts.size() - 1):
			var r = Geometry3D.ray_intersects_triangle(p, d, pts[0], pts[i], pts[i + 1])
			if r != null:
				hits += 1
	return hits % 2 == 1


## A point just inside the solid behind face `pts` (so `face()` / `weather()` orient it outwards), found by
## testing both sides of the face.
static func auto_in(m: Model3D, pts: Array) -> Vector3:
	var c := centroid(pts)
	var n := normal(pts)
	var a := solid_has(m, c + n * 0.06)
	var b := solid_has(m, c - n * 0.06)
	if a and not b:
		return c + n * 0.3
	return c - n * 0.3
