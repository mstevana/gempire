extends RefCounted
## Reusable detail parts for the builders (windows, doors, vents, lamps, pipes, antennas...).
## All functions draw into a MeshKit in its current transform. Convention for wall-mounted parts:
## local X = along the wall, Y = up, +Z = out of the wall (use `wall_xf`).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")

## Realistic, muted versions of the 16 EGA colours so the world stays recognisable.
const EGA_REAL := [
	Color(0.09, 0.09, 0.1), Color(0.17, 0.23, 0.42), Color(0.24, 0.38, 0.23), Color(0.2, 0.44, 0.47),
	Color(0.5, 0.15, 0.11), Color(0.44, 0.2, 0.42), Color(0.47, 0.31, 0.17), Color(0.62, 0.62, 0.6),
	Color(0.32, 0.33, 0.34), Color(0.45, 0.52, 0.7), Color(0.55, 0.68, 0.48), Color(0.56, 0.74, 0.75),
	Color(0.78, 0.38, 0.31), Color(0.74, 0.45, 0.7), Color(0.86, 0.72, 0.3), Color(0.86, 0.86, 0.83),
]

const STEEL := Color(0.55, 0.56, 0.58)
const DARK_STEEL := Color(0.25, 0.26, 0.28)
const HAZARD := Color(0.88, 0.66, 0.12)
const RUBBER := Color(0.08, 0.08, 0.085)
const CONCRETE := Color(0.6, 0.57, 0.52)
const WARM_LIGHT := Color(1.0, 0.8, 0.55)
const COLD_LIGHT := Color(0.7, 0.9, 1.0)


static func ega(i: int) -> Color:
	return EGA_REAL[i & 15]


## Transform whose X runs from `a` to `b` (bottom edge of a wall), Y towards `top` (up the wall) and
## Z = X x Y (out of the wall when a->b runs counter-clockwise seen from outside... i.e. left to right
## when looking at the wall from outside).
static func wall_xf(a: Vector3, b: Vector3, top: Vector3) -> Transform3D:
	var x := (b - a).normalized()
	var y := (top - a)
	y = (y - x * y.dot(x)).normalized()
	var z := x.cross(y)
	return Transform3D(Basis(x, y, z), a)


## Convex hexahedron from 8 corners: bottom quad b0..b3 then top quad t0..t3 (same order).
static func hexa(k: MeshKit, key: String, p: Array, edge := -1.0) -> void:
	var c := Vector3.ZERO
	for q in p:
		c += q
	c /= 8.0
	var faces := [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
	for f in faces:
		k.tri_out(key, p[f[0]], p[f[1]], p[f[2]], c, edge)
		k.tri_out(key, p[f[0]], p[f[2]], p[f[3]], c, edge)


## Slab between an outer quad (a,b at bottom, c,d at top, CCW from outside) and the same quad pushed
## `t` metres inward along its normal.
static func slab(k: MeshKit, key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float, edge := -1.0) -> void:
	var n := (b - a).cross(d - a).normalized()
	hexa(k, key, [a, b, b - n * t, a - n * t, d, c, c - n * t, d - n * t], edge)


## Framed window in wall space: centred at (cx, cy), size w x h, frame depth into the wall.
static func window(k: MeshKit, cx: float, cy: float, w: float, h: float, frame_col := DARK_STEEL, mullions := 1, sill := true, hood := false) -> void:
	var f := 0.06
	k.push_tint(frame_col)
	# frame (4 bevelled bars proud of the wall)
	k.box("paint", Vector3(cx, cy + h * 0.5 + f * 0.5, 0.03), Vector3(w + f * 2, f, 0.08), 0.012)
	k.box("paint", Vector3(cx, cy - h * 0.5 - f * 0.5, 0.03), Vector3(w + f * 2, f, 0.08), 0.012)
	k.box("paint", Vector3(cx - w * 0.5 - f * 0.5, cy, 0.03), Vector3(f, h, 0.08), 0.012)
	k.box("paint", Vector3(cx + w * 0.5 + f * 0.5, cy, 0.03), Vector3(f, h, 0.08), 0.012)
	for i in range(1, mullions + 1):
		var x := cx - w * 0.5 + w * float(i) / (mullions + 1)
		k.box("paint", Vector3(x, cy, 0.0), Vector3(0.035, h, 0.04), 0.008)
	if sill:
		k.push_tint(Color(0.5, 0.5, 0.5))
		k.box("concrete", Vector3(cx, cy - h * 0.5 - f - 0.03, 0.07), Vector3(w + 0.22, 0.06, 0.2), 0.015)
		k.pop_tint()
	if hood:
		k.box("paint", Vector3(cx, cy + h * 0.5 + f + 0.04, 0.2), Vector3(w + 0.3, 0.04, 0.4), 0.01)
	k.pop_tint()
	# recessed glass pane (per-pane random seed in COLOR.rg)
	var seed := Color(randf(), randf(), 0.0, 1.0)
	var old := k.color
	k.color = seed
	k.panel("window", Vector3(cx - w * 0.5, cy - h * 0.5, -0.04), Vector3(w, 0, 0), Vector3(0, h, 0))
	k.color = old
	# reveal (the wall thickness around the pane)
	k.push_tint(Color(0.4, 0.4, 0.4))
	k.quad("paint", Vector3(cx - w * 0.5, cy - h * 0.5, -0.04), Vector3(cx + w * 0.5, cy - h * 0.5, -0.04), Vector3(cx + w * 0.5, cy - h * 0.5, 0.0), Vector3(cx - w * 0.5, cy - h * 0.5, 0.0))
	k.pop_tint()


## Hazard stripes (alternating yellow/black diagonal bands) on a flat strip in wall space.
static func hazard_strip(k: MeshKit, x0: float, y0: float, w: float, h: float, z := 0.005, stripe := 0.12) -> void:
	var n := int(ceil(w / stripe))
	for i in n:
		var a := x0 + i * stripe
		var b := minf(a + stripe, x0 + w)
		k.push_tint(HAZARD if i % 2 == 0 else RUBBER)
		# parallelogram clipped to the strip
		var sk := h * 0.6
		var p0 := Vector3(a, y0, z)
		var p1 := Vector3(b, y0, z)
		var p2 := Vector3(minf(b + sk, x0 + w), y0 + h, z)
		var p3 := Vector3(minf(a + sk, x0 + w), y0 + h, z)
		k.poly("paint", [p0, p1, p2, p3])
		k.pop_tint()


## Wall lamp: bracket + housing + emissive lens pointing down/out. Wall space, at (x, y).
static func wall_lamp(k: MeshKit, x: float, y: float, light := WARM_LIGHT) -> void:
	k.push_tint(DARK_STEEL)
	k.box("paint", Vector3(x, y, 0.04), Vector3(0.14, 0.2, 0.08), 0.01)
	k.box("paint", Vector3(x, y + 0.06, 0.16), Vector3(0.28, 0.07, 0.24), 0.015)
	k.pop_tint()
	k.push_tint(light)
	k.quad("glow", Vector3(x - 0.12, y + 0.02, 0.06), Vector3(x + 0.12, y + 0.02, 0.06), Vector3(x + 0.12, y + 0.02, 0.26), Vector3(x - 0.12, y + 0.02, 0.26))
	k.pop_tint()


## Louvred vent grille, wall space, centred at (x, y).
static func vent(k: MeshKit, x: float, y: float, w: float, h: float, col := DARK_STEEL) -> void:
	k.push_tint(col)
	k.box("paint", Vector3(x, y, 0.02), Vector3(w + 0.06, h + 0.06, 0.04), 0.01)
	k.pop_tint()
	k.push_tint(Color(0.05, 0.05, 0.05))
	k.panel("rubber", Vector3(x - w * 0.5, y - h * 0.5, 0.041), Vector3(w, 0, 0), Vector3(0, h, 0))
	k.pop_tint()
	k.push_tint(col)
	var n := int(h / 0.045)
	for i in n:
		var yy := y - h * 0.5 + (i + 0.5) * h / n
		k.push(Transform3D(Basis(Vector3.RIGHT, -0.6), Vector3(x, yy, 0.05)))
		k.box("steel", Vector3.ZERO, Vector3(w, 0.008, 0.045))
		k.pop()
	k.pop_tint()


## Pipe run along a polyline with flanges at the joints and wall brackets.
static func pipe(k: MeshKit, pts: Array, r: float, col := STEEL, key := "steel", brackets := true) -> void:
	k.push_tint(col)
	var radii := []
	for p in pts:
		radii.append(r)
	k.tube(key, pts, radii, 10, true)
	for i in pts.size():
		if i > 0 and i < pts.size() - 1:
			k.sphere(key, pts[i], Vector3.ONE * r * 1.15, 5, 10)
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var l := a.distance_to(b)
		var n := int(l / 0.9)
		for j in range(1, n + 1):
			var p := a.lerp(b, float(j) / (n + 1))
			k.rod(key, p - (b - a).normalized() * 0.02, p + (b - a).normalized() * 0.02, r * 1.35, 10)
	k.pop_tint()


## Antenna mast with cross-bars and a red beacon.
static func antenna(k: MeshKit, base: Vector3, h: float) -> void:
	k.push_tint(STEEL)
	k.cyl("steel", base, 0.06, 0.06, 0.08, 10)
	k.rod("steel", base, base + Vector3(0, h, 0), 0.025, 6, true, 0.012)
	for i in 3:
		var y := h * (0.45 + i * 0.17)
		var w := 0.35 - i * 0.08
		k.rod("steel", base + Vector3(-w, y, 0), base + Vector3(w, y, 0), 0.008, 4)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.12, 0.08))
	k.sphere("glow", base + Vector3(0, h + 0.03, 0), Vector3.ONE * 0.04, 4, 8)
	k.pop_tint()


## Rooftop HVAC unit: louvred box + fan grille on top. Centre of the base at `c`.
static func hvac(k: MeshKit, c: Vector3, size := Vector3(1.0, 0.6, 0.8), col := Color(0.6, 0.6, 0.58)) -> void:
	k.push_tint(col)
	k.box("paint_panel", c + Vector3(0, size.y * 0.5, 0), size, 0.03)
	k.pop_tint()
	k.push_tint(DARK_STEEL)
	k.cyl("steel", c + Vector3(0, size.y, 0), size.z * 0.36, size.z * 0.36, 0.05, 20)
	k.pop_tint()
	k.push_tint(Color(0.06, 0.06, 0.06))
	k.disc("rubber", c + Vector3(0, size.y + 0.051, 0), size.z * 0.3, 20)
	k.pop_tint()
	k.push_tint(STEEL)
	for i in 4:
		var a := i * PI / 4
		var d := Vector3(cos(a), 0, sin(a)) * size.z * 0.32
		k.rod("steel", c + Vector3(0, size.y + 0.06, 0) - d, c + Vector3(0, size.y + 0.06, 0) + d, 0.006, 4)
	# fan blades
	for i in 5:
		var a := i * TAU / 5 + 0.3
		k.push(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.4), c + Vector3(0, size.y + 0.03, 0)))
		k.box("steel", Vector3(size.z * 0.15, 0, 0), Vector3(size.z * 0.26, 0.004, 0.07))
		k.pop()
	k.pop_tint()
	# side louvres
	k.push(Transform3D(Basis.IDENTITY, c + Vector3(0, 0, size.z * 0.5)))
	vent(k, 0.0, size.y * 0.5, size.x * 0.7, size.y * 0.55, DARK_STEEL)
	k.pop()


## Junction box with conduit going down into the ground. Wall space.
static func junction_box(k: MeshKit, x: float, y: float, col := Color(0.55, 0.57, 0.5)) -> void:
	k.push_tint(col)
	k.box("paint", Vector3(x, y, 0.08), Vector3(0.36, 0.46, 0.16), 0.02)
	k.pop_tint()
	k.push_tint(DARK_STEEL)
	k.box("paint", Vector3(x, y + 0.24, 0.1), Vector3(0.4, 0.03, 0.2), 0.005)
	k.pop_tint()
	pipe(k, [Vector3(x - 0.08, y - 0.23, 0.08), Vector3(x - 0.08, 0.0, 0.08)], 0.025, DARK_STEEL, "steel", false)
	pipe(k, [Vector3(x + 0.08, y - 0.23, 0.08), Vector3(x + 0.08, 0.12, 0.08), Vector3(x + 0.08, 0.12, 0.4), Vector3(x + 0.08, -0.05, 0.4)], 0.02, DARK_STEEL, "steel", false)
	k.push_tint(Color(0.1, 1.0, 0.2))
	k.box("glow", Vector3(x + 0.1, y + 0.14, 0.165), Vector3(0.03, 0.03, 0.01))
	k.pop_tint()


## Bolt heads in a row (wall space).
static func bolts(k: MeshKit, a: Vector3, b: Vector3, n: int, r := 0.018) -> void:
	k.push_tint(STEEL)
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), p))
		k.cyl("steel", Vector3.ZERO, r, r * 0.8, 0.012, 6, true, false)
		k.pop()
	k.pop_tint()


## Small wall plate with an emissive status strip (signage / house number stand-in).
static func sign_plate(k: MeshKit, x: float, y: float, w: float, h: float, col: Color, light := COLD_LIGHT) -> void:
	k.push_tint(col)
	k.box("plastic", Vector3(x, y, 0.02), Vector3(w, h, 0.03), 0.008)
	k.pop_tint()
	k.push_tint(light)
	k.panel("glow_soft", Vector3(x - w * 0.4, y - h * 0.3, 0.036), Vector3(w * 0.8, 0, 0), Vector3(0, h * 0.18, 0))
	k.pop_tint()


## Scattered rocks / debris around a base (for weathering the ground contact). `pieces` (optional) receives one
## Vector4(centre in the kit's model space, radius) per rock (ArchKit.scatter / ScatterClip).
static func rubble(k: MeshKit, center: Vector3, radius: float, n: int, rng: RandomNumberGenerator, col := Color(0.45, 0.4, 0.34), pieces = null) -> void:
	k.push_tint(col)
	for i in n:
		var a := rng.randf() * TAU
		var d := radius * sqrt(rng.randf())
		var s := rng.randf_range(0.05, 0.16)
		var p := center + Vector3(cos(a) * d, s * 0.25, sin(a) * d)
		if pieces is Array:
			var w := k.xf * p
			pieces.append(Vector4(w.x, w.y, w.z, s))
		k.push(Transform3D(Basis(Vector3(rng.randf(), rng.randf(), rng.randf()).normalized(), rng.randf() * TAU), p))
		k.sphere("rock", Vector3.ZERO, Vector3(s, s * 0.6, s * 0.8), 3, 5)
		k.pop()
	k.pop_tint()
