extends "res://scripts/art/mesh_kit.gd"
## MeshKit for animal parts (shaders/creature.gdshader). Adds the rig attributes:
##   CUSTOM0 = (pivot.xyz in model metres, rig code)   COLOR.a = flex weight
## and organic primitives: lofts with countershading, eyes, horns, claws, two-sided membranes.
## Builders work in ORIGINAL UNITS (1/16 m, +Y up, front = -X) inside `begin_units()`.

const U := 1.0 / 16.0

# rig codes, keep in sync with shaders/creature.gdshader
const BODY := 0
const HEAD := 1
const JAW := 2
const HEAD_FLEX := 3
const LEG := 4
const SHIN := 5
const WING := 6
const TAIL := 7
const STATIC := 8
const BODY_FLEX := 9
const HOP_THIGH := 10
const HOP_SHIN := 11
const HEAD_PULSE := 12

var anim := Color(0, 0, 0, 0)


func begin_units() -> void:
	push(Transform3D(Basis.from_scale(Vector3.ONE * U), Vector3.ZERO))


## Selects the rig channel for the next geometry; `pivot` is in the current (unit) space.
func rig(code: int, pivot := Vector3.ZERO) -> void:
	var p := xf * pivot
	anim = Color(p.x, p.y, p.z, float(code))


func flex(w: float) -> void:
	color.a = w


func _s(key: String) -> SurfaceTool:
	if not _st.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
		_st[key] = st
	return _st[key]


func _v(st: SurfaceTool, p: Vector3, n: Vector3, uv: Vector2, c: Color) -> void:
	st.set_custom(0, anim)
	super._v(st, p, n, uv, c)


static func lin(c: Color, a := 1.0) -> Color:
	var l := c.srgb_to_linear()
	return Color(l.r, l.g, l.b, a)


## Smooth triangle oriented by its vertex normals (winding fixed automatically). Colours are linear.
func tri_auto(key: String, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var fn := (b - a).cross(c - a)
	if fn.dot(na + nb + nc) < 0.0:
		tri_n(key, a, c, b, na, nc, nb, ca, cc, cb)
	else:
		tri_n(key, a, b, c, na, nb, nc, ca, cb, cc)


## Loft style (set before loft(), reset with style()): Catmull-Rom resampling, skin lumps, colour patterns.
var loft_sub := 1
var loft_bumps := 0.0
var loft_pattern := {}   # stripes: Color, stripe_freq (cycles / unit), stripe_amt; spots: Color, spot_amt
var loft_seed := 0.0


func style(sub := 1, bumps := 0.0, pattern := {}, seed_ := 0.0) -> void:
	loft_sub = sub
	loft_bumps = bumps
	loft_pattern = pattern
	loft_seed = seed_


static func _cr(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


static func _h(x: float, y: float) -> float:
	return fposmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0)


## Organic loft: elliptical sections along a spine (resampled with Catmull-Rom, see style()).
## secs = [[centre: Vector3, r_side: float, r_up: float], ...]; `up` = hint for the section's "up" axis.
## Colour: `shade.call(i, angle)` -> sRGB Color if given, else back (`top`) to belly (`bot`) countershading.
## Flex weight per section: `flexes` (same size as secs) or the current color.a.
func loft(key: String, secs: Array, top: Color, bot: Color, segs := 12, cap0 := true, cap1 := true, up := Vector3.UP, shade := Callable(), flexes: Array = []) -> void:
	var n0 := secs.size()
	# colours at the original sections
	var cols0 := []
	for i in n0:
		var row := []
		for j in segs:
			var a := TAU * j / segs
			row.append(shade.call(i, a) if shade.is_valid() else bot.lerp(top, smoothstep(-0.45, 0.5, sin(a))))
		cols0.append(row)
	# resample
	var sub := (loft_sub if n0 < 6 else 0) if n0 > 2 else maxi(loft_sub, 1)
	var R := []   # [centre, rs, ru, flex, i0, f]
	for i in n0 - 1:
		var p0: Vector3 = secs[maxi(i - 1, 0)][0]
		var p1: Vector3 = secs[i][0]
		var p2: Vector3 = secs[i + 1][0]
		var p3: Vector3 = secs[mini(i + 2, n0 - 1)][0]
		if i == 0:
			p0 = p1 - (p2 - p1)
		if i + 2 > n0 - 1:
			p3 = p2 + (p2 - p1)
		for q in sub + 1:
			var f := float(q) / (sub + 1)
			var g := smoothstep(0.0, 1.0, f)
			var fw0: float = flexes[i] if flexes.size() == n0 else color.a
			var fw1: float = flexes[i + 1] if flexes.size() == n0 else color.a
			R.append([_cr(p0, p1, p2, p3, f), lerpf(secs[i][1], secs[i + 1][1], g), lerpf(secs[i][2], secs[i + 1][2], g), lerpf(fw0, fw1, f), i, f])
	R.append([secs[n0 - 1][0], float(secs[n0 - 1][1]), float(secs[n0 - 1][2]), flexes[n0 - 1] if flexes.size() == n0 else color.a, n0 - 2, 1.0])
	var n := R.size()
	var P := []
	var CEN := []
	var TAN := []
	var COL := []
	var arc := 0.0
	var st_col: Color = loft_pattern.get("stripes", Color(-1, 0, 0))
	var st_freq: float = loft_pattern.get("stripe_freq", 0.35)
	var st_amt: float = loft_pattern.get("stripe_amt", 0.6)
	var sp_col: Color = loft_pattern.get("spots", Color(-1, 0, 0))
	var sp_amt: float = loft_pattern.get("spot_amt", 0.15)
	for i in n:
		var c: Vector3 = R[i][0]
		var t: Vector3 = (R[mini(i + 1, n - 1)][0] - R[maxi(i - 1, 0)][0]).normalized()
		if i > 0:
			arc += (c - R[i - 1][0]).length()
		var s := t.cross(up)
		if s.length() < 0.05:
			s = t.cross(Vector3.RIGHT if absf(t.x) < 0.9 else Vector3.BACK)
		s = s.normalized()
		var u := s.cross(t).normalized()
		var edge := sin(PI * float(i) / float(n - 1))
		var ring := []
		var crow := []
		for j in segs:
			var a := TAU * j / segs
			var bump := 1.0
			if loft_bumps > 0.0:
				bump += loft_bumps * edge * (_h(i + loft_seed, j) - 0.5 + 0.6 * (sin(i * 1.9 + j * 2.7 + loft_seed) * 0.5))
			ring.append(c + (s * cos(a) * R[i][1] + u * sin(a) * R[i][2]) * bump)
			var i0: int = R[i][4]
			var col: Color = (cols0[i0][j] as Color).lerp(cols0[mini(i0 + 1, n0 - 1)][j], R[i][5])
			var top_w := smoothstep(-0.25, 0.6, sin(a))
			if st_col.r >= 0.0:
				var sv := 0.5 + 0.5 * sin(arc * st_freq * TAU + cos(a) * 1.2)
				col = col.lerp(st_col, smoothstep(0.55, 0.85, sv) * top_w * st_amt)
			if sp_col.r >= 0.0 and _h(i * 3.1 + loft_seed, j * 1.7) < sp_amt * (0.4 + top_w):
				col = col.lerp(sp_col, 0.6)
			crow.append(lin(col, R[i][3]))
		P.append(ring)
		CEN.append(c)
		TAN.append(t)
		COL.append(crow)
	# normals from the grid (handles taper and lumps), oriented away from the spine
	var N := []
	for i in n:
		var nr := []
		for j in segs:
			var dI: Vector3 = P[mini(i + 1, n - 1)][j] - P[maxi(i - 1, 0)][j]
			var dJ: Vector3 = P[i][(j + 1) % segs] - P[i][(j - 1 + segs) % segs]
			var nn := dI.cross(dJ)
			var out: Vector3 = P[i][j] - CEN[i]
			if nn.dot(out) < 0.0:
				nn = -nn
			nr.append(nn.normalized() if nn.length() > 1e-9 else out.normalized())
		N.append(nr)
	for i in n - 1:
		for j in segs:
			var k := (j + 1) % segs
			tri_auto(key, P[i][j], P[i][k], P[i + 1][k], N[i][j], N[i][k], N[i + 1][k], COL[i][j], COL[i][k], COL[i + 1][k])
			tri_auto(key, P[i][j], P[i + 1][k], P[i + 1][j], N[i][j], N[i + 1][k], N[i + 1][j], COL[i][j], COL[i + 1][k], COL[i + 1][j])
	for e in [[0, cap0, -1.0], [n - 1, cap1, 1.0]]:
		if not e[1]:
			continue
		var ii: int = e[0]
		var cen: Vector3 = CEN[ii]
		var tn: Vector3 = TAN[ii] * e[2]
		var avg := Color(0, 0, 0, 0)
		for cc in COL[ii]:
			avg += cc
		avg /= segs
		var tip := cen + tn * minf(R[ii][1], R[ii][2]) * 0.35
		for j in segs:
			var k := (j + 1) % segs
			tri_auto(key, tip, P[ii][j], P[ii][k], tn, N[ii][j].lerp(tn, 0.5).normalized(), N[ii][k].lerp(tn, 0.5).normalized(), avg, COL[ii][j], COL[ii][k])


## Ellipsoid oriented by a basis (columns = axes, lengths = radii).
func blob(key: String, c: Vector3, axes: Basis, col: Color, rings := 5, segs := 8) -> void:
	push_tint(col)
	push(Transform3D(axes, c))
	sphere(key, Vector3.ZERO, Vector3.ONE, rings, segs)
	pop()
	pop_tint()


## Axis-aligned ellipsoid with a tint.
func ball(key: String, c: Vector3, r: Vector3, col: Color, rings := 5, segs := 8) -> void:
	push_tint(col)
	sphere(key, c, r, rings, segs)
	pop_tint()


## Basis whose Z axis points along `dir` (scaled by rz) with X/Y radii rx/ry; `up` orients Y.
static func aim(dir: Vector3, rx: float, ry: float, rz: float, up := Vector3.UP) -> Basis:
	var z := dir.normalized()
	var x := up.cross(z)
	if x.length() < 0.05:
		x = Vector3.RIGHT.cross(z) if absf(z.x) < 0.9 else Vector3.BACK.cross(z)
	x = x.normalized()
	var y := z.cross(x).normalized()
	return Basis(x * rx, y * ry, z * rz)


## Tapered curved horn / spike / claw along points with per-point radius and colours root->tip.
func horn(key: String, pts: Array, r0: float, c0: Color, c1: Color, segs := 7, r1 := 0.0) -> void:
	var n := pts.size()
	var radii := []
	var flexes := []
	var secs := []
	for i in n:
		var f := float(i) / float(n - 1)
		radii.append(lerpf(r0, r1, pow(f, 0.8)))
	# per-ring colours through loft's shade callable
	for i in n:
		secs.append([pts[i], maxf(radii[i], 0.02), maxf(radii[i], 0.02)])
	var sh := func(i: int, _a: float) -> Color: return c0.lerp(c1, float(i) / float(n - 1))
	var up := Vector3.UP
	var d: Vector3 = (pts[n - 1] - pts[0]).normalized()
	if absf(d.dot(Vector3.UP)) > 0.9:
		up = Vector3.RIGHT
	var keep := [loft_sub, loft_bumps, loft_pattern]
	loft_sub = 0 if n > 3 else (1 if n > 2 else 2)
	loft_bumps = 0.0
	loft_pattern = {}
	loft(key, secs, c0, c0, segs, true, true, up, sh)
	loft_sub = keep[0]
	loft_bumps = keep[1]
	loft_pattern = keep[2]


## Eye: glossy eyeball (`eye`), glowing iris (`glow`) and a pupil (slit or round), looking along `dir`.
## Resolution adapts to the size (small spider eyes are cheap).
func eye(pos: Vector3, dir: Vector3, r: float, iris: Color, ball_col := Color(0.12, 0.1, 0.09), slit := true, lid_col := Color(-1, 0, 0)) -> void:
	var d := dir.normalized()
	var big := r >= 0.9
	ball("cr_eye", pos, Vector3.ONE * r, ball_col, 6 if big else 4, 10 if big else 7)
	blob("cr_glow", pos + d * r * 0.72, aim(d, r * 0.62, r * 0.62, r * 0.32), iris, 4 if big else 3, 10 if big else 6)
	var pr := Vector3(r * 0.12, r * 0.42, r * 0.1) if slit else Vector3(r * 0.25, r * 0.25, r * 0.1)
	if r >= 0.6:
		blob("cr_eye", pos + d * r * 0.9, aim(d, pr.x, pr.y, pr.z), Color(0.02, 0.02, 0.02), 3, 6)
	if lid_col.r >= 0.0:
		# brow ridge over the eye
		var side := d.cross(Vector3.UP).normalized()
		var up := side.cross(d).normalized()
		blob("cr_skin", pos + up * r * 0.55 + d * r * 0.1, Basis(side * r * 1.15, up * r * 0.45, d * r * 0.9), lid_col, 4, 8)


## Two-sided membrane over a grid of points (rows x cols), colours per point (sRGB) and flex per row.
func membrane(key: String, grid: Array, cols: Array, thick := 0.08, flexes: Array = []) -> void:
	var rows := grid.size()
	var nc: int = grid[0].size()
	var norms := []
	for i in rows:
		var nr := []
		for j in nc:
			var du: Vector3 = grid[i][mini(j + 1, nc - 1)] - grid[i][maxi(j - 1, 0)]
			var dv: Vector3 = grid[mini(i + 1, rows - 1)][j] - grid[maxi(i - 1, 0)][j]
			var nn := du.cross(dv)
			nr.append(nn.normalized() if nn.length() > 1e-6 else Vector3.UP)
		norms.append(nr)
	for sgn in [1.0, -1.0]:
		for i in rows - 1:
			for j in nc - 1:
				var q := [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]
				var P := []
				var N := []
				var C := []
				for e in q:
					var nn: Vector3 = norms[e[0]][e[1]] * sgn
					P.append(grid[e[0]][e[1]] + nn * thick * 0.5)
					N.append(nn)
					var fw: float = flexes[e[0]] if flexes.size() == rows else color.a
					C.append(lin(cols[e[0]][e[1]] if cols[e[0]] is Array else cols[e[0]], fw))
				tri_auto(key, P[0], P[1], P[2], N[0], N[1], N[2], C[0], C[1], C[2])
				tri_auto(key, P[0], P[2], P[3], N[0], N[2], N[3], C[0], C[2], C[3])


## Fan membrane: root point + an outline (e.g. a fin), subdivided radially into `steps` rows.
func fan(key: String, root: Vector3, outline: Array, c_root: Color, c_edge: Color, steps := 3, thick := 0.1, flex_root := 0.0, flex_edge := 1.0) -> void:
	var grid := []
	var cols := []
	var flexes := []
	for s in steps + 1:
		var f := float(s) / steps
		var row := []
		for p in outline:
			row.append(root.lerp(p, f))
		grid.append(row)
		cols.append(c_root.lerp(c_edge, f))
		flexes.append(lerpf(flex_root, flex_edge, f))
	membrane(key, grid, cols, thick, flexes)


## Commit to an ArrayMesh with the custom channel (no LODs: the rig attributes must survive).
func commit_rig(materials: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var keys := _st.keys()
	keys.sort()
	for key in keys:
		var st: SurfaceTool = _st[key]
		st.index()
		st.commit(mesh)
		var si := mesh.get_surface_count() - 1
		mesh.surface_set_material(si, materials.get(key))
		mesh.surface_set_name(si, key)
	return mesh
