extends RefCounted
## Shared helpers of the AGE art pass group 3 builders (models_age_g3_*.gd): the AGE palette meaning as
## muted realistic colours, weathering on boxes, plates and cylinders, rivets, cables and hazard marks.
## Everything draws into a MeshKit in its current transform (metres, +Y up, front -Z).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")

## The levels' CLT entries 0..15 (JOUR_<p>): 1 red, 2 green, 3 blue, 4..7 brown -> orange ramp, 8 black,
## 9..14 the planet ramp (planet 1 mauve, 2 teal, 4 tan), 15 light grey. Realistic, muted versions.
const RAMP := {
	1: [Color(0.25, 0.2, 0.27), Color(0.33, 0.27, 0.37), Color(0.42, 0.36, 0.47), Color(0.52, 0.45, 0.57), Color(0.63, 0.57, 0.68), Color(0.75, 0.7, 0.79)],
	2: [Color(0.1, 0.22, 0.2), Color(0.14, 0.3, 0.27), Color(0.22, 0.4, 0.36), Color(0.36, 0.52, 0.48), Color(0.55, 0.68, 0.64), Color(0.78, 0.86, 0.83)],
	4: [Color(0.25, 0.17, 0.08), Color(0.33, 0.23, 0.12), Color(0.45, 0.34, 0.2), Color(0.57, 0.46, 0.31), Color(0.68, 0.58, 0.43), Color(0.8, 0.72, 0.58)],
}
const RED := Color(0.55, 0.12, 0.08)
const GREEN := Color(0.25, 0.45, 0.2)
const BLUE := Color(0.16, 0.24, 0.45)
const BROWNS := [Color(0.27, 0.13, 0.06), Color(0.4, 0.22, 0.1), Color(0.55, 0.34, 0.14), Color(0.68, 0.47, 0.2)]
const BLACK := Color(0.07, 0.07, 0.075)
const GREY := Color(0.7, 0.69, 0.66)
const RUST := Color(0.36, 0.17, 0.08)
const GRIME := Color(0.17, 0.14, 0.11)


## Muted colour of CLT entry i (planet p's ramp for 9..14; gradient indices >= 16 use their base ramp).
static func ac(i: int, p := 1) -> Color:
	if i >= 16:
		i = 9 + clampi((i & 0x0F) / 3, 0, 5)
	match i:
		1: return RED
		2: return GREEN
		3: return BLUE
		4, 5, 6, 7: return BROWNS[i - 4]
		8, 0: return BLACK
		15: return GREY
	var r: Array = RAMP.get(p, RAMP[1])
	return r[clampi(i - 9, 0, 5)]


## Grime and wear decals on one face of a box: `o` face centre, `u` (width dir, half-length = |u|), `v` (up,
## half-height = |v|), normal n. Soot/rust streaks from the top, a grime band at the bottom, scratches.
static func weather_face(k: MeshKit, rng: RandomNumberGenerator, o: Vector3, u: Vector3, v: Vector3, n: Vector3, streaks := 2, rust := true) -> void:
	var hw := u.length()
	var hh := v.length()
	k.push(PropKit.plane_xf(o + n.normalized() * 0.0035, u, n))
	# ground grime band
	k.push_tint(GRIME)
	k.quad("matte", Vector3(-hw * 0.98, -hh, 0), Vector3(hw * 0.98, -hh, 0), Vector3(hw * 0.9, -hh + minf(hh * 0.35, 0.5), 0), Vector3(-hw * 0.95, -hh + minf(hh * 0.25, 0.4), 0))
	k.pop_tint()
	for i in streaks:
		var x := rng.randf_range(-hw * 0.8, hw * 0.8)
		var col := RUST if rust and rng.randf() < 0.5 else PropKit.SOOT
		PropKit.streak(k, x, hh * rng.randf_range(0.6, 0.95), rng.randf_range(0.04, 0.12) * minf(hw, 1.0) * 1.5, hh * rng.randf_range(0.4, 1.1), col.lerp(GRIME, 0.3), 0.001, "matte")
	if hw > 0.15:
		PropKit.scratches(k, rng, rng.randf_range(-hw * 0.5, hw * 0.5), rng.randf_range(-hh * 0.3, hh * 0.4), hw * 0.5, hh * 0.4, 4, 0.0015)
	k.pop()


## A weathered box: the box in `key` plus grime / streaks on its four sides.
static func wbox(k: MeshKit, rng: RandomNumberGenerator, key: String, c: Vector3, size: Vector3, bevel := 0.01, streaks := 1) -> void:
	k.box(key, c, size, bevel)
	var h := size * 0.5
	for f in [[Vector3(0, 0, -h.z), Vector3(h.x, 0, 0), Vector3(0, 0, -1)], [Vector3(0, 0, h.z), Vector3(-h.x, 0, 0), Vector3(0, 0, 1)],
			[Vector3(-h.x, 0, 0), Vector3(0, 0, -h.z), Vector3(-1, 0, 0)], [Vector3(h.x, 0, 0), Vector3(0, 0, h.z), Vector3(1, 0, 0)]]:
		weather_face(k, rng, c + f[0], f[1], Vector3(0, h.y, 0), f[2], streaks)


## A row of rivet heads from a to b.
static func rivets(k: MeshKit, a: Vector3, b: Vector3, n: int, s := 0.018, col := Color(0.32, 0.3, 0.28)) -> void:
	k.push_tint(col)
	for i in n:
		var p := a.lerp(b, (i + 0.5) / float(n))
		k.box("steel", p, Vector3(s, s, s), s * 0.3)
	k.pop_tint()


## A weathered polygonal slab between the four corners (CCW from outside), thickness t towards -normal.
static func slab(k: MeshKit, key: String, pts: Array, t: float) -> void:
	var n: Vector3 = ((pts[1] - pts[0]).cross(pts[2] - pts[0])).normalized()
	var back := []
	for p in pts:
		back.append(p - n * t)
	k.poly(key, pts)
	var rb := back.duplicate()
	rb.reverse()
	k.poly(key, rb)
	for i in pts.size():
		var j := (i + 1) % pts.size()
		k.quad(key, pts[j], pts[i], back[i], back[j], 1.0, false)


## A triangular / polygonal flat sheet of thickness t: like slab but for any convex outline.
static func sheet(k: MeshKit, key: String, pts: Array, t: float) -> void:
	slab(k, key, pts, t)


## Hazard chevron band on a plane frame (x0..x0+w, y0..y0+h).
static func hazard(k: MeshKit, x0: float, y0: float, w: float, h: float, z := 0.003) -> void:
	PropKit.stripes(k, x0, y0, w, h, z, PropKit.mute(Parts.HAZARD, 0.35), Color(0.07, 0.07, 0.07), maxf(h * 1.2, 0.06))


## Sagging cable between two points.
static func cable(k: MeshKit, a: Vector3, b: Vector3, r := 0.012, sag := 0.1) -> void:
	PropKit.cable(k, a, b, r, sag)


## Small dust / sand mound around a footprint (on the ground, y = 0).
static func dust(k: MeshKit, rng: RandomNumberGenerator, c: Vector3, r: float, col := Color(0.5, 0.43, 0.36)) -> void:
	PropKit.ground_dirt(k, c, r, rng, col)
