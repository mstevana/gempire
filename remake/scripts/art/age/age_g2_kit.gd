extends RefCounted
## Helpers of the AGE art pass, group 2 (scripts/art/age/models_age_g2_*.gd): level palettes made physical,
## weathering in one call per face, slabs with thickness on the original's planes, dust drifts in the level's soil
## colour. Built on the shared kits (MeshKit, PropKit, ArchKit, Parts): only their drawing helpers are used (the
## ArchKit fine() / ground() savers write into GE's art folder and are NOT used here).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")

const U := 1.0 / 16.0   # original unit in metres

## Level looks (the AGE day palettes JOUR_1 / 2 / 4: indices 8..14 are each level's material ramp).
## M1 Shade (capital city): violet-grey plaster and painted steel; M2 the fortress: verdigris teal military paint;
## M4 desert / robot complex: sandstone, rusted tan steel.
const M1_WALL := Color(0.44, 0.38, 0.5)
const M1_LIGHT := Color(0.62, 0.56, 0.68)
const M1_DARK := Color(0.24, 0.2, 0.28)
const M2_WALL := Color(0.25, 0.42, 0.38)
const M2_LIGHT := Color(0.46, 0.6, 0.55)
const M2_DARK := Color(0.1, 0.2, 0.18)
const M4_WALL := Color(0.56, 0.45, 0.32)
const M4_LIGHT := Color(0.72, 0.62, 0.46)
const M4_DARK := Color(0.3, 0.2, 0.1)
const ORANGE := Color(0.72, 0.42, 0.12)    # palette 4..7: the brass / ochre ramp of every level
const BRASS := Color(0.62, 0.48, 0.22)
## Soil of the levels (the ground ramps 0xF0..: M1 green-teal, M2 salmon, M4 olive): dust and drifts.
const SOIL := {1: Color(0.43, 0.41, 0.36), 2: Color(0.6, 0.42, 0.37), 4: Color(0.47, 0.45, 0.24)}
const DIRT := Color(0.16, 0.13, 0.1)
const SOOT := Color(0.05, 0.045, 0.04)
const RUST := Color(0.34, 0.17, 0.07)
const WATER := Color(0.13, 0.12, 0.11)


## The kit of a gritty model: weathered material variants (ArchKit.GRIT_MAP) and muted tints.
static func grit(k: MeshKit, grade := 0.3) -> MeshKit:
	return ArchKit.grit(k, grade)


static func fine_kit(k: MeshKit) -> MeshKit:
	var f := MeshKit.new()
	f.key_map = k.key_map.duplicate()
	f.grade = k.grade
	return f


## Original-unit vector -> metres (the dumps of the original vertices are in units, Godot axes).
static func u(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z) * U


## Push a face frame: origin o, X along `xdir`, +Z = `normal` (out of the face); draw in (x, y, z-out) after it.
static func face(k: MeshKit, o: Vector3, xdir: Vector3, normal: Vector3) -> void:
	k.push(PropKit.plane_xf(o, xdir, normal))


## Weathering of a wall face (call inside face()): the wall spans x 0..w, y 0..h; decals at z (>= 3 mm).
## grime from the ground, streaks from the top, smudges, a few cracks / scratches, optional spray marks.
static func weather(k: MeshKit, rng: RandomNumberGenerator, key: String, wall: Color, w: float, h: float, opts := {}) -> void:
	var z := float(opts.get("z", 0.004))
	var ground := bool(opts.get("ground", true))
	if ground:
		ArchKit.base_stain(k, rng, key, wall, DIRT, 0.05, w - 0.05, minf(h * 0.4, float(opts.get("grime_h", 0.6))), z, 0.7)
	var ns := int(opts.get("streaks", maxi(1, int(w / 1.2))))
	if ns > 0 and h > 0.6:
		ArchKit.streaks(k, rng, key, wall, opts.get("streak_col", WATER), 0.1, w - 0.1, h - 0.03, minf(h * 0.7, 1.8), ns, z + 0.001, 0.6)
	for i in int(opts.get("smudges", 1 + int(w * h / 6.0))):
		ArchKit.smudge(k, rng, key, wall, opts.get("smudge_col", DIRT), rng.randf_range(0.2, w - 0.2), rng.randf_range(0.2, h - 0.2),
			rng.randf_range(0.15, 0.5), rng.randf_range(0.1, 0.35), z + 0.002, rng.randf_range(0.35, 0.6))
	for i in int(opts.get("cracks", 0)):
		ArchKit.crack(k, rng, rng.randf_range(0.2, w - 0.2), rng.randf_range(0.1, h * 0.6), rng.randf_range(0.2, 0.6), rng.randf_range(0.6, 2.5), z + 0.003)
	var nsc := int(opts.get("scratches", 0))
	for c in (nsc + 3) / 4:
		# clusters of short scuffs (lengths 0.2..0.5 x the cluster box)
		var cw := minf(0.5, w * 0.3)
		PropKit.scratches(k, rng, rng.randf_range(cw, w - cw), rng.randf_range(0.3, minf(h - 0.2, 1.8)), cw, cw * 0.6,
			mini(4, nsc - c * 4), z + 0.003, Color(0.5, 0.48, 0.45), 0.003)
	if int(opts.get("graffiti", 0)) > 0:
		ArchKit.graffiti(k, rng, w * rng.randf_range(0.3, 0.7), h * 0.35, minf(w * 0.6, 1.6), minf(h * 0.4, 0.9), z + 0.004, int(opts.graffiti))


## A thick slab on a quad of the original (a, b along the bottom, c, d along the top, CCW seen from the side the
## normal points to), thickness t pushed AWAY from `out` (so the original plane stays the visible face).
static func slab(k: MeshKit, key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float, inward := true) -> void:
	var n := (b - a).cross(d - a).normalized()
	var o := -n * t if inward else n * t
	var pts := [a, b, c, d]
	var back := [a + o, b + o, c + o, d + o]
	var ctr := (a + b + c + d) * 0.25 + o * 0.5
	k.tri_out(key, a, b, c, ctr)
	k.tri_out(key, a, c, d, ctr)
	k.tri_out(key, back[0], back[1], back[2], ctr)
	k.tri_out(key, back[0], back[2], back[3], ctr)
	for i in 4:
		var j := (i + 1) % 4
		k.tri_out(key, pts[i], pts[j], back[j], ctr, 1.0)
		k.tri_out(key, pts[i], back[j], back[i], ctr, 1.0)


## Dust drifts against a straight base a -> b (model space, y = 0), piling out along `out`.
static func drift(k: MeshKit, rng: RandomNumberGenerator, a: Vector3, b: Vector3, out: Vector3, level: int, depth := 0.45, height := 0.16) -> void:
	var save := k.key_map.duplicate()
	k.key_map["sand"] = "rock"
	ArchKit.sand_drift(k, rng, a, b, out, depth, height, SOIL.get(level, SOIL[1]))
	k.key_map = save


## Drifts around a convex polygon footprint (model space points on y = 0, any winding).
static func drifts_poly(k: MeshKit, rng: RandomNumberGenerator, pts: Array, level: int, depth := 0.45, height := 0.16, chance := 0.75) -> void:
	var c := Vector3.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	for i in pts.size():
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % pts.size()]
		if rng.randf() > chance:
			continue
		var mid := (a + b) * 0.5
		var out := Vector3(mid.x - c.x, 0, mid.z - c.z).normalized()
		var t0 := rng.randf_range(0.05, 0.3)
		var t1 := rng.randf_range(0.6, 0.95)
		drift(k, rng, a.lerp(b, t0), a.lerp(b, t1), out, level, depth, height)


## Bolt heads along a -> b (model space).
static func bolts(k: MeshKit, a: Vector3, b: Vector3, n: int, r := 0.016, col := Color(0.3, 0.3, 0.3)) -> void:
	k.push_tint(col)
	PropKit.bolt_row(k, a, b, n, r)
	k.pop_tint()


## A cluster of loose cables between two points (model space).
static func cables(k: MeshKit, rng: RandomNumberGenerator, a: Vector3, b: Vector3, n := 3, sag := 0.25) -> void:
	for i in n:
		var off := Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.02, 0.02), rng.randf_range(-0.03, 0.03))
		PropKit.cable(k, a + off, b + off, rng.randf_range(0.008, 0.016), sag * rng.randf_range(0.7, 1.3),
			[Color(0.07, 0.07, 0.07), Color(0.25, 0.1, 0.06), Color(0.12, 0.14, 0.1)][i % 3])


## Glow / lamp helper: a small emissive lens with a dark housing (model space, facing `dir`).
static func lamp(k: MeshKit, p: Vector3, dir: Vector3, r: float, col: Color, key := "glow", housing := Color(0.18, 0.18, 0.18)) -> void:
	var d := dir.normalized()
	k.push_tint(housing)
	k.rod("grimy", p - d * r * 0.8, p + d * r * 0.2, r * 1.25, 10)
	k.pop_tint()
	k.push_tint(col)
	k.sphere(key, p + d * r * 0.25, Vector3.ONE * r * 0.9, 4, 10)
	k.pop_tint()


## A cylinder rod with a tint (model space).
static func rod(k: MeshKit, key: String, a: Vector3, b: Vector3, r: float, col: Color, segs := 8, r1 := -1.0) -> void:
	k.push_tint(col)
	k.rod(key, a, b, r, segs, true, r1)
	k.pop_tint()


static func box(k: MeshKit, key: String, c: Vector3, s: Vector3, col: Color, bevel := 0.01) -> void:
	k.push_tint(col)
	k.box(key, c, s, bevel)
	k.pop_tint()


## Box between two corner points with a tint.
static func box_mm(k: MeshKit, key: String, a: Vector3, b: Vector3, col: Color, bevel := 0.01) -> void:
	k.push_tint(col)
	k.box_mm(key, a, b, bevel)
	k.pop_tint()


## A beam a -> b with a tint.
static func beam(k: MeshKit, key: String, a: Vector3, b: Vector3, w: float, d: float, col: Color, bevel := 0.006) -> void:
	k.push_tint(col)
	k.beam(key, a, b, w, d, bevel)
	k.pop_tint()


## Flat convex polygon (model space, any winding) with thickness t along `n` (both faces + rim).
static func plate(k: MeshKit, key: String, pts: Array, t: float, col: Color, n := Vector3.ZERO) -> void:
	if n == Vector3.ZERO:
		n = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
	var c := Vector3.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	var top := []
	var bot := []
	for p in pts:
		top.append(p + n * t * 0.5)
		bot.append(p - n * t * 0.5)
	k.push_tint(col)
	for i in range(1, pts.size() - 1):
		k.tri_out(key, top[0], top[i], top[i + 1], c - n)
		k.tri_out(key, bot[0], bot[i], bot[i + 1], c + n)
	for i in pts.size():
		var j := (i + 1) % pts.size()
		k.tri_out(key, top[i], top[j], bot[j], c, 1.0)
		k.tri_out(key, top[i], bot[j], bot[i], c, 1.0)
	k.pop_tint()


static func sphere_tint(k: MeshKit, key: String, c: Vector3, r: float, col: Color, rings := 5, segs := 10) -> void:
	k.push_tint(col)
	k.sphere(key, c, Vector3.ONE * r, rings, segs)
	k.pop_tint()
