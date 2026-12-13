extends RefCounted
## Alien flora of the Ether wilderness (planet 4). Leaves are folded ribbons with UVs (x across, y along) and
## a per-vertex flex weight (COLOR.a) for the foliage shader's wind sway; stems and trunks use the "organic"
## surface. Colours keep the original EGA hues: blue/cyan/green leaves (9/10/11), magenta tips (5), and the
## trunk colours of each model.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
## door-art mode rig helpers (morph_art.gd): the five planet-4 plants below morph for ever in the original
const Doors := preload("res://scripts/art/models_doors.gd")

const MODELS := {
	"PALMIER": "palmier",
	"HERBE": "herbe",
	"HERBE1": "herbe1",
	"PLANTE": "plante",
	"JARB1": "jarb1",
	"GRASS": "grass",
	"PLANT": "plant",
	"VERDUR": "verdur",
	"ANEMONE": "anemone",
	# morph destinations (store templates the morphs read their target shape from; never drawn)
	"GRASS1": "grass",
	"PLANT1": "plant",
	"PLANTE1": "plante",
	"VERDUR1": "verdur",
	"ANEMONE1": "anemone",
}

const BARK := Color(0.3, 0.27, 0.22)


static func _lin(c: Color, a: float) -> Color:
	var l := c.srgb_to_linear()
	return Color(l.r, l.g, l.b, a)


## Folded ribbon along a polyline. widths per point, `fold` lifts the midrib (fraction of width),
## colours blend c0 -> c1 along the length, flex goes f0 -> f1.
static func ribbon(k: MeshKit, key: String, pts: Array, widths: Array, up_hint: Vector3, c0: Color, c1: Color, fold := 0.15, f0 := 0.0, f1 := 1.0) -> void:
	var n := pts.size()
	var L := []
	var C := []
	var R := []
	var N := []
	for i in n:
		var t: Vector3
		if i == 0:
			t = (pts[1] - pts[0]).normalized()
		elif i == n - 1:
			t = (pts[n - 1] - pts[n - 2]).normalized()
		else:
			t = (pts[i + 1] - pts[i - 1]).normalized()
		var side := t.cross(up_hint)
		if side.length() < 0.01:
			side = t.cross(Vector3.RIGHT)
		side = side.normalized()
		var nr := side.cross(t).normalized()
		var w: float = widths[i]
		var p: Vector3 = pts[i]
		L.append(p - side * w * 0.5)
		R.append(p + side * w * 0.5)
		C.append(p + nr * w * fold)
		N.append(nr)
	for i in n - 1:
		var ta := float(i) / (n - 1)
		var tb := float(i + 1) / (n - 1)
		var ca := _lin(c0.lerp(c1, ta), lerpf(f0, f1, ta))
		var cb := _lin(c0.lerp(c1, tb), lerpf(f0, f1, tb))
		var na: Vector3 = N[i]
		var nb: Vector3 = N[i + 1]
		# left half (UV x 0 -> 0.5), right half (0.5 -> 1)
		k.tri_n(key, L[i], C[i], C[i + 1], na, na, nb, ca, ca, cb, Vector2(0, ta), Vector2(0.5, ta), Vector2(0.5, tb))
		k.tri_n(key, L[i], C[i + 1], L[i + 1], na, nb, nb, ca, cb, cb, Vector2(0, ta), Vector2(0.5, tb), Vector2(0, tb))
		k.tri_n(key, C[i], R[i], R[i + 1], na, na, nb, ca, ca, cb, Vector2(0.5, ta), Vector2(1, ta), Vector2(1, tb))
		k.tri_n(key, C[i], R[i + 1], C[i + 1], na, nb, nb, ca, cb, cb, Vector2(0.5, ta), Vector2(1, tb), Vector2(0.5, tb))


## A leaf from `base` heading along `dir` (rising by `lift`, drooping by `droop`), leaf-shaped width profile.
static func leaf(k: MeshKit, base: Vector3, dir: Vector3, length: float, width: float, lift: float, droop: float, c0: Color, c1: Color,
		segs := 7, key := "foliage", shape := 0.8, f0 := 0.1, fold := 0.15) -> void:
	var d := Vector3(dir.x, 0, dir.z).normalized()
	var pts := []
	var ws := []
	for i in segs + 1:
		var t := float(i) / segs
		pts.append(base + d * length * t + Vector3.UP * (lift * length * t - droop * length * t * t))
		ws.append(width * maxf(sin(PI * pow(t, shape)), 0.0) + (0.02 * width if i == 0 else 0.0))
	ribbon(k, key, pts, ws, Vector3.UP, c0, c1, fold, f0, 1.0)


## Grass blade: tapering, arching.
static func blade(k: MeshKit, base: Vector3, dir: Vector3, height: float, width: float, bend: float, c0: Color, c1: Color, segs := 5, key := "foliage") -> void:
	var d := Vector3(dir.x, 0, dir.z).normalized()
	var pts := []
	var ws := []
	for i in segs + 1:
		var t := float(i) / segs
		pts.append(base + Vector3.UP * height * t + d * bend * height * t * t)
		ws.append(width * (1.0 - t * 0.92))
	ribbon(k, key, pts, ws, d.cross(Vector3.UP) if d.length() > 0.1 else Vector3.RIGHT, c0, c1, 0.12, 0.0, 1.0)


## Stem / trunk: tube with bark, flex rising along it (so crowns sway a little).
static func stem(k: MeshKit, pts: Array, radii: Array, col: Color, key := "organic", segs := 10, flex_top := 0.15) -> void:
	var fl := []
	for i in pts.size():
		fl.append(flex_top * float(i) / (pts.size() - 1))
	k.push_tint(col)
	k.tube(key, pts, radii, segs, true, fl)
	k.pop_tint()


# =====================================================================================================
# PALMIER: goblet palm, 6.4 m. Trunk flares from a narrow foot to a 1.5 m crown (EGA 2/1/4/3 faces),
# a pale (15) crown cap, two sweeping frond fans (9/10/11).
static func palmier(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var trunk_a := Parts.ega(2).lerp(BARK, 0.55)
	var trunk_b := Parts.ega(1).lerp(BARK, 0.6)
	# flared trunk (lathe), ring-segmented bark
	var prof := []
	for i in 19:
		var t := float(i) / 18.0
		var y := 3.6 * t
		var r := 0.2 + 0.52 * pow(t, 2.2) + 0.03 * sin(t * 40.0)
		prof.append(Vector2(r, y))
	k.push_tint(trunk_a)
	k.lathe("organic", prof, 14, true)
	k.pop_tint()
	# root flare
	for i in 6:
		var a := i * TAU / 6 + rng.randf() * 0.4
		var d := Vector3(cos(a), 0, sin(a))
		stem(k, [d * 0.1 + Vector3(0, 0.5, 0), d * 0.35 + Vector3(0, 0.12, 0), d * 0.6 + Vector3(0, -0.02, 0)], [0.1, 0.07, 0.03], trunk_b, "organic", 6, 0.0)
	# bark plates spiralling up
	for i in 26:
		var t := 0.12 + 0.82 * float(i) / 26.0
		var a := i * 2.4
		var y := 3.6 * t
		var r := 0.2 + 0.52 * pow(t, 2.2)
		k.push_tint(trunk_a.lerp(trunk_b, 0.5).darkened(rng.randf() * 0.15))
		k.push(Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, -0.3), Vector3(cos(a) * r, y, sin(a) * r)))
		k.box("organic", Vector3(0.0, 0, 0), Vector3(0.035, 0.18, 0.14), 0.015)
		k.pop()
		k.pop_tint()
	# crown cap (EGA 15 pale) and fibre skirt
	k.push_tint(Parts.ega(15).lerp(Color(0.42, 0.4, 0.32), 0.7))
	k.sphere("organic", Vector3(0, 3.62, 0), Vector3(0.74, 0.3, 0.74), 6, 14)
	k.pop_tint()
	var fibre := Color(0.45, 0.4, 0.3)
	for i in 20:
		var a := i * TAU / 20
		var d := Vector3(cos(a), 0, sin(a))
		blade(k, d * 0.7 + Vector3(0, 3.55, 0), d, -0.7, 0.1, 0.5, fibre, fibre.darkened(0.3), 3)
	# fronds: two fans rising from the crown (towards +-X like the original) + a ring of drooping ones
	var cols := [Parts.ega(9), Parts.ega(10), Parts.ega(11)]
	for i in 14:
		var a := i * TAU / 14 + rng.randf_range(-0.15, 0.15)
		var d := Vector3(cos(a), 0, sin(a))
		var along_x := absf(d.x)
		var length := lerpf(2.6, 3.6, along_x) * rng.randf_range(0.9, 1.1)
		var lift := lerpf(0.5, 1.1, along_x)
		var droop := lerpf(1.1, 0.75, along_x)
		var c: Color = (cols[i % 3] as Color).lerp(Color(0.2, 0.35, 0.3), 0.45)
		leaf(k, d * 0.45 + Vector3(0, 3.8, 0), d, length, 0.75, lift, droop, c.darkened(0.3), c.lerp(Parts.ega(5), 0.25), 9, "foliage", 0.7)
	# upright young fronds reaching the 6.4 m top
	for s in [-1.0, 1.0]:
		var d := Vector3(s, 0, 0.05 * s)
		var c: Color = (cols[1] as Color).lerp(Color(0.3, 0.45, 0.3), 0.4)
		var pts := []
		var ws := []
		for i in 9:
			var t := float(i) / 8.0
			pts.append(Vector3(0, 3.9, 0) + d * 1.9 * t + Vector3.UP * (2.6 * t - 0.3 * t * t))
			ws.append(0.55 * sin(PI * pow(t, 0.75)))
		ribbon(k, "foliage", pts, ws, Vector3.UP, c.darkened(0.25), c.lightened(0.1), 0.2, 0.1, 1.0)
	# seed pods under the crown (glowing faintly)
	for i in 5:
		var a := i * TAU / 5 + 0.3
		k.push_tint(Parts.ega(12).lerp(Color(0.6, 0.3, 0.2), 0.3))
		k.sphere("organic_glow", Vector3(cos(a) * 0.62, 3.25, sin(a) * 0.62), Vector3(0.1, 0.16, 0.1), 5, 8)
		k.pop_tint()
	return {"visibility_end": 350.0}


# =====================================================================================================
# HERBE: tall reed clump, 3.4 m, blades 9/11/10/5 and a flower head (12 / 7). 70 placements on planet 4.
static func herbe(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	_reed_clump(k, rng, 1.0, 14)
	return {"visibility_end": 170.0, "no_shadow": false}


static func herbe1(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	_reed_clump(k, rng, 0.6, 9)
	return {"visibility_end": 140.0}


static func _reed_clump(k: MeshKit, rng: RandomNumberGenerator, s: float, n: int) -> void:
	var cols := [Parts.ega(9), Parts.ega(11), Parts.ega(10)]
	# the original's big blades: toward +X (to 2.1 m out, 3.4 up), -Z (to 2.25 m, 3.1 up), -X, +Z
	var mains := [[Vector3(1, 0, 0), 3.4, 0.55], [Vector3(0, 0, -1), 3.1, 0.7], [Vector3(-1, 0, 0), 2.8, 0.35], [Vector3(0, 0, 1), 1.9, 0.9]]
	for m in mains:
		var d: Vector3 = m[0]
		var c: Color = (cols[rng.randi() % 3] as Color).lerp(Color(0.2, 0.35, 0.3), 0.45)
		blade(k, d * 0.08, d, float(m[1]) * s, 0.22 * s, float(m[2]), c.darkened(0.35), c.lerp(Parts.ega(5), 0.35), 7)
	for i in n:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var h := rng.randf_range(0.8, 2.6) * s
		var c: Color = (cols[i % 3] as Color).lerp(Color(0.25, 0.4, 0.3), 0.5)
		blade(k, d * rng.randf_range(0.0, 0.2), d, h, rng.randf_range(0.08, 0.16) * s, rng.randf_range(0.2, 0.8), c.darkened(0.35), c.lerp(Parts.ega(5), rng.randf() * 0.4), 5)
	# central flower stalk and head (EGA 12 bud, 7 petals)
	stem(k, [Vector3(0, 0, 0), Vector3(0.02, 1.0 * s, 0.01), Vector3(-0.02, 1.9 * s, 0.0), Vector3(0, 2.2 * s, 0)], [0.03 * s, 0.025 * s, 0.02 * s, 0.02 * s], Color(0.3, 0.4, 0.28), "organic", 6, 0.6)
	var head := Vector3(0, 2.2 * s, 0)
	k.push_tint(Parts.ega(12).lerp(Color(0.6, 0.25, 0.25), 0.3))
	k.push(Transform3D(Basis.IDENTITY, head))
	k.lathe("organic_glow", [Vector2(0.0, 0.0), Vector2(0.09 * s, 0.06 * s), Vector2(0.11 * s, 0.18 * s), Vector2(0.06 * s, 0.3 * s), Vector2(0.0, 0.34 * s)], 10, true)
	k.pop()
	k.pop_tint()
	var petal := Parts.ega(7).lerp(Color(0.8, 0.75, 0.8), 0.3)
	for i in 5:
		var a := i * TAU / 5
		var d := Vector3(cos(a), 0, sin(a))
		leaf(k, head + d * 0.05 * s + Vector3(0, 0.08 * s, 0), d, 0.35 * s, 0.14 * s, 0.9, 1.2, petal.darkened(0.2), petal, 4, "foliage", 0.9, 0.7)


# =====================================================================================================
# PLANTE: low succulent, 1.1 m: two long fleshy leaves along +-X (9/10/11) and a central spike (3/6/2).
static func plante(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var zc := -0.28
	var cols := [Parts.ega(9), Parts.ega(10), Parts.ega(11)]
	# PLANTE1: both leaf fans lift (the right one more) and the spike straightens up and grows
	var parts := []
	for s: float in [-1.0, 1.0]:
		var lk := MeshKit.new()
		for j in 3:
			var d := Vector3(s, 0, (j - 1) * 0.35).normalized()
			var c: Color = (cols[j] as Color).lerp(Color(0.25, 0.4, 0.3), 0.4)
			var length := (1.6 if s < 0 else 2.0) * (1.0 - absf(j - 1) * 0.3)
			leaf(lk, Vector3(s * 0.2, 0.05, zc), d, length, 0.45, 0.9, 1.0, c.darkened(0.3), c.lerp(Parts.ega(5), 0.3), 8, "foliage", 0.6, 0.0, 0.3)
		parts.append(Doors._part("Fan%s" % ("L" if s < 0 else "R"), lk, {"pivot": Vector3(s * 0.2, 0.05, zc), "axis": Vector3.BACK,
			"angle": s * (0.25 if s < 0 else 0.42), "ease": 1.3}, "plante_fan_%s" % ("l" if s < 0 else "r")))
	# rosette of short thick leaves round the base
	for i in 9:
		var a := i * TAU / 9 + rng.randf() * 0.3
		var d := Vector3(cos(a), 0, sin(a))
		var c: Color = (cols[i % 3] as Color).lerp(Color(0.2, 0.35, 0.25), 0.5)
		leaf(k, Vector3(0, 0.02, zc) + d * 0.08, d, 0.55, 0.26, 1.4, 1.6, c.darkened(0.35), c, 5, "foliage", 0.7, 0.0, 0.35)
	# central spike (EGA 6 stem, 3 tip, 2 base)
	var sk := MeshKit.new()
	stem(sk, [Vector3(0, 0, zc), Vector3(-0.03, 0.4, zc), Vector3(-0.1, 0.8, zc - 0.03), Vector3(-0.2, 1.1, zc)], [0.07, 0.05, 0.035, 0.01], Parts.ega(6).lerp(Color(0.4, 0.3, 0.2), 0.3), "organic", 8, 0.5)
	sk.push_tint(Parts.ega(3).lerp(Color(0.2, 0.5, 0.5), 0.2))
	sk.sphere("organic_glow", Vector3(-0.08, 0.82, zc - 0.02), Vector3(0.07, 0.12, 0.07), 5, 8)
	sk.pop_tint()
	parts.append(Doors._part("Spike", sk, {"pivot": Vector3(0, 0, zc), "axis": Vector3.BACK, "angle": -0.5, "scale": Vector3(1.35, 1.35, 1.35), "ease": 1.3}, "plante_spike"))
	return Doors._rig(rng, parts, {"visibility_end": 120.0}, ["PLANTE", "PLANTE1"])


# =====================================================================================================
# JARB1: giant canopy tree, 14 m wide, 7.9 m tall: buttressed trunk (EGA 2 / 1), four arching limbs each
# ending in a broad leaf fan (3/5, 2/11, 4/10, 3/9 like the original's four branch pairs).
static func jarb1(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var bark := Parts.ega(2).lerp(BARK, 0.6)
	var bark2 := Parts.ega(1).lerp(BARK, 0.6)
	# trunk: a flaring lathe with a twist of buttress roots
	var prof := []
	for i in 13:
		var t := float(i) / 12.0
		prof.append(Vector2(0.62 + 0.28 * t + 0.22 * pow(1.0 - t, 4.0), 4.6 * t))
	k.push_tint(bark)
	k.lathe("organic", prof, 16, true)
	k.pop_tint()
	for i in 7:
		var a := i * TAU / 7 + rng.randf() * 0.3
		var d := Vector3(cos(a), 0, sin(a))
		stem(k, [d * 0.4 + Vector3(0, 1.8, 0), d * 0.85 + Vector3(0, 0.8, 0), d * 1.35 + Vector3(0, 0.15, 0), d * 1.7 + Vector3(0, -0.05, 0)],
			[0.26, 0.22, 0.14, 0.05], bark2, "organic", 8, 0.0)
	# hanging moss strands
	for i in 16:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.8, 1.0)
		var top := Vector3(cos(a) * r, rng.randf_range(2.5, 4.4), sin(a) * r)
		var c := Color(0.35, 0.45, 0.25)
		blade(k, top, Vector3(cos(a), 0, sin(a)), -rng.randf_range(0.6, 1.4), 0.08, 0.1, c, c.darkened(0.3), 3)
	# four limbs with leaf fans (+X, -Z, -X, +Z)
	var dirs := [Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 0, 1)]
	var leafc := [[Parts.ega(2), Parts.ega(11)], [Parts.ega(3), Parts.ega(5)], [Parts.ega(4), Parts.ega(10)], [Parts.ega(3), Parts.ega(9)]]
	for li in 4:
		var d: Vector3 = dirs[li]
		var side := d.cross(Vector3.UP)
		var pts := [d * 0.5 + Vector3(0, 4.3, 0), d * 1.6 + Vector3(0, 6.0, 0) + side * 0.2, d * 2.9 + Vector3(0, 7.2, 0) - side * 0.1, d * 3.5 + Vector3(0, 7.5, 0)]
		stem(k, pts, [0.45, 0.32, 0.2, 0.12], bark, "organic", 10, 0.12)
		# leaf fan: many broad leaves spreading from the limb end, drooping outward (to ~6.9 m, 6.2 m high)
		var fan_base: Vector3 = pts[3]
		var c0: Color = (leafc[li][0] as Color).lerp(Color(0.18, 0.3, 0.2), 0.55)
		var c1: Color = (leafc[li][1] as Color).lerp(Color(0.3, 0.45, 0.35), 0.4)
		for j in 11:
			var spread := lerpf(-1.1, 1.1, float(j) / 10.0) + rng.randf_range(-0.08, 0.08)
			var ld := d.rotated(Vector3.UP, spread)
			var length := rng.randf_range(2.4, 3.6) * (1.0 - absf(spread) * 0.25)
			leaf(k, fan_base + ld * 0.1, ld, length, rng.randf_range(0.9, 1.3), 0.35, 0.9, c0, c1, 8, "foliage", 0.75, 0.2, 0.2)
		for j in 6:
			var ld := d.rotated(Vector3.UP, rng.randf_range(-2.5, 2.5))
			leaf(k, fan_base + Vector3(0, 0.1, 0), ld, rng.randf_range(1.2, 2.0), 0.7, 0.8, 0.9, c0, c1, 6, "foliage", 0.75, 0.2, 0.2)
		# glowing fruit clusters under the fan
		for j in 4:
			var p := fan_base + d.rotated(Vector3.UP, rng.randf_range(-0.8, 0.8)) * rng.randf_range(0.2, 0.9) + Vector3(0, -0.3 - rng.randf() * 0.4, 0)
			k.push_tint(Color(0.9, 0.5, 0.2))
			k.sphere("organic_glow", p, Vector3.ONE * rng.randf_range(0.08, 0.13), 4, 8)
			k.pop_tint()
	return {"visibility_end": 450.0}


# =====================================================================================================
# GRASS / PLANT / PLANTE / VERDUR / ANEMONE (planet 4). One instance of each morphs back and forth for ever
# in the original (op 28 + 0x24 ping-pong towards GRASS1 / PLANT1 / PLANTE1 / VERDUR1 / ANEMONE1): the plant
# "breathes". The replacements carry a morph rig (morph_art.gd): the moving leaves are parts posed from the
# morph t (the foliage shader's wind sway runs on top). The *1 models build the same art resting at t = 1.

# GRASS: a 1.5 m tuft of arching blades (EGA 1/2/3, a cyan seed stalk 11).
# The morph (GRASS1) stretches the blades 3-6 times taller: the tuft shoots up and sinks back.
static func grass(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var cols := [Parts.ega(1), Parts.ega(2), Parts.ega(3)]
	var tk := MeshKit.new()
	var sk := MeshKit.new()
	for i in 22:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var c: Color = (cols[i % 3] as Color).lerp(Color(0.3, 0.42, 0.28), 0.5)
		blade(tk, Vector3(-0.2, 0, 0) + d * rng.randf_range(0.0, 0.15), d, rng.randf_range(0.35, 0.65), rng.randf_range(0.05, 0.09), rng.randf_range(0.6, 1.4), c.darkened(0.35), c.lightened(0.1), 4)
	for i in 3:
		var a := rng.randf() * TAU
		var top := Vector3(-0.2 + cos(a) * 0.2, rng.randf_range(0.5, 0.65), sin(a) * 0.2)
		stem(sk, [Vector3(-0.2, 0, 0), top], [0.008, 0.006], Color(0.5, 0.55, 0.4), "organic", 4, 0.8)
		sk.push_tint(Parts.ega(11).lerp(Color(0.6, 0.7, 0.6), 0.4))
		sk.sphere("organic", top, Vector3(0.018, 0.05, 0.018), 3, 6)
		sk.pop_tint()
	# a few short blades stay put at the root
	for i in 6:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var c: Color = (cols[i % 3] as Color).lerp(Color(0.3, 0.42, 0.28), 0.55)
		blade(k, Vector3(-0.2, 0, 0) + d * 0.1, d, 0.18, 0.06, 1.2, c.darkened(0.4), c, 3)
	var root := Vector3(-0.2, 0, 0)
	var parts := [
		Doors._part("Tuft", tk, {"pivot": root, "scale": Vector3(0.9, 3.2, 0.9), "ease": 1.4}, "grass_tuft"),
		Doors._part("Stalks", sk, {"pivot": root, "scale": Vector3(1.0, 5.0, 1.0), "ease": 1.4}, "grass_stalks"),
	]
	for p in parts:
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return Doors._rig(rng, parts, {"visibility_end": 90.0, "no_shadow": true}, ["GRASS", "GRASS1"])


# PLANT: squat bulb plant (1.1 m): a four-sided stem bulb (EGA 1/4/2/3) with four arching leaves (5 / 11).
static func plant(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var prof := [Vector2(0.18, 0.0), Vector2(0.3, 0.15), Vector2(0.32, 0.35), Vector2(0.24, 0.55), Vector2(0.14, 0.66), Vector2(0.0, 0.7)]
	k.push_tint(Parts.ega(2).lerp(Color(0.35, 0.35, 0.25), 0.5))
	k.lathe("organic", prof, 12, true)
	k.pop_tint()
	for i in 12:
		var a := i * TAU / 12
		k.push_tint(Parts.ega(4 if i % 2 == 0 else 1).lerp(Color(0.35, 0.3, 0.25), 0.55))
		k.push(Transform3D(Basis(Vector3.UP, -a), Vector3.ZERO))
		k.lathe("organic", [Vector2(0.305, 0.12), Vector2(0.33, 0.35), Vector2(0.25, 0.56)], 1, true, 0.0, 0.12)
		k.pop()
		k.pop_tint()
	# PLANT1: the four long leaves arch up (knees 0.9 -> 1.9 m), the four short ones fold down
	var parts := []
	for i in 4:
		var a := PI / 4 + i * PI / 2
		var d := Vector3(cos(a), 0, sin(a))
		var c := Parts.ega(11).lerp(Color(0.25, 0.4, 0.35), 0.45)
		var lk := MeshKit.new()
		var base := d * 0.12 + Vector3(0, 0.62, 0)
		leaf(lk, base, d, 1.7, 0.4, 0.55, 0.95, Parts.ega(5).lerp(c, 0.5), c, 8, "foliage", 0.7, 0.1, 0.25)
		parts.append(Doors._part("Leaf%d" % i, lk, {"pivot": base, "axis": d.cross(Vector3.UP), "angle": 0.5, "ease": 1.3}, "plant_leaf%d" % i))
	for i in 4:
		var a := i * PI / 2 + 0.2
		var d := Vector3(cos(a), 0, sin(a))
		var c := Parts.ega(10).lerp(Color(0.25, 0.4, 0.3), 0.5)
		var lk := MeshKit.new()
		var base := d * 0.2 + Vector3(0, 0.4, 0)
		leaf(lk, base, d, 0.9, 0.35, 0.9, 1.2, c.darkened(0.3), c, 6, "foliage", 0.7, 0.1, 0.25)
		parts.append(Doors._part("Low%d" % i, lk, {"pivot": base, "axis": d.cross(Vector3.UP), "angle": -0.45, "ease": 1.3}, "plant_low%d" % i))
	k.push_tint(Parts.ega(5).lerp(Color(0.6, 0.3, 0.6), 0.3))
	k.sphere("organic_glow", Vector3(0, 0.74, 0), Vector3(0.1, 0.08, 0.1), 5, 8)
	k.pop_tint()
	return Doors._rig(rng, parts, {"visibility_end": 120.0}, ["PLANT", "PLANT1"])


# VERDUR: ground creeper, four long flat leaves radiating (2 / 5 / 11 / 3), 0.6 m high.
static func verdur(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var spec := [[Vector3(1.88, 0, -1.88), Parts.ega(2)], [Vector3(1.88, 0, 2.5), Parts.ega(5)], [Vector3(-2.5, 0, -1.25), Parts.ega(11)], [Vector3(-2.5, 0, 2.5), Parts.ega(3)]]
	# VERDUR1: the four leaves fold up into a closed cone 2.5 m tall, then open again
	var parts := []
	var n := 0
	for s in spec:
		var tgt: Vector3 = s[0]
		# lifted: the dark EGA 5 / 3 leaves read near-black on the closed cone's outside (their undersides)
		var c: Color = (s[1] as Color).lerp(Color(0.36, 0.5, 0.38), 0.45).lightened(0.12)
		var d := tgt.normalized()
		var d2 := d.rotated(Vector3.UP, 0.35)
		var lk := MeshKit.new()
		leaf(lk, Vector3(0, 0.03, 0), d, tgt.length() * 0.95, 0.75, 0.55, 0.5, c.darkened(0.2), c, 9, "foliage", 0.6, 0.0, 0.1)
		parts.append(Doors._part("Leaf%d" % n, lk, {"pivot": Vector3(0, 0.03, 0), "axis": d.cross(Vector3.UP), "angle": 1.25, "ease": 1.2}, "verdur_leaf%d" % n))
		var sk := MeshKit.new()
		leaf(sk, Vector3(0, 0.02, 0), d2, tgt.length() * 0.6, 0.45, 0.4, 0.5, c.darkened(0.25), c, 6, "foliage", 0.6, 0.0, 0.1)
		parts.append(Doors._part("Side%d" % n, sk, {"pivot": Vector3(0, 0.02, 0), "axis": d2.cross(Vector3.UP), "angle": 1.1, "ease": 1.2}, "verdur_side%d" % n))
		n += 1
	for i in 8:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var c := Parts.ega(10).lerp(Color(0.25, 0.38, 0.25), 0.55)
		leaf(k, Vector3(0, 0.02, 0), d, rng.randf_range(0.5, 0.9), 0.3, 0.9, 1.2, c.darkened(0.3), c, 5)
	for p in parts:
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return Doors._rig(rng, parts, {"visibility_end": 110.0, "no_shadow": true}, ["VERDUR", "VERDUR1"])


# ANEMONE: 7.7 m tentacle tree: a stalk (2/3/1) and three great drooping fronds (10/11/9, tips 11/5/10).
static func anemone(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	stem(k, [Vector3(0, 0, 0.1), Vector3(0.05, 2.3, 0.15), Vector3(-0.05, 5.0, 0.1), Vector3(0, 7.0, 0.1), Vector3(0, 7.6, 0.05)],
		[0.42, 0.3, 0.22, 0.18, 0.05], Parts.ega(2).lerp(BARK, 0.5), "organic", 12, 0.1)
	# collar of rings on the stalk
	for i in 8:
		var y := 1.0 + i * 0.75
		k.push_tint(Parts.ega(3).lerp(BARK, 0.5))
		k.cyl("organic", Vector3(0, y, 0.12), 0.34 - i * 0.02, 0.28 - i * 0.02, 0.1, 12)
		k.pop_tint()
	var fronds := [[Vector3(3.8, 1.1, -2.2), Parts.ega(10), Parts.ega(11)], [Vector3(-3.4, 1.4, -2.9), Parts.ega(11), Parts.ega(5)], [Vector3(0.0, 1.4, 4.3), Parts.ega(9), Parts.ega(10)]]
	# ANEMONE1: the three fronds rise from hanging to raised (tips 1.2 -> 7.8 m), like an umbrella turning inside out
	var parts := []
	var crown := Vector3(0, 7.1, 0.1)
	var k0 := k
	for fi in fronds.size():
		var f: Array = fronds[fi]
		k = MeshKit.new()
		var tip: Vector3 = f[0]
		var pts := []
		var ws := []
		var start := Vector3(0, 7.1, 0.1)
		var ctrl := Vector3(tip.x * 0.55, 7.8, tip.z * 0.55)
		for i in 13:
			var t := float(i) / 12.0
			var p := start.lerp(ctrl, t).lerp(ctrl.lerp(tip, t), t)
			pts.append(p)
			ws.append(0.9 * sin(PI * pow(t, 0.6)) + 0.05)
		var c0: Color = (f[1] as Color).lerp(Color(0.2, 0.35, 0.3), 0.45)
		var c1: Color = (f[2] as Color).lerp(Color(0.4, 0.4, 0.45), 0.3)
		ribbon(k, "foliage", pts, ws, Vector3.UP, c0, c1, 0.25, 0.2, 1.0)
		var h := Vector3(tip.x, 0, tip.z).normalized()
		var spec := {"pivot": crown, "axis": h.cross(Vector3.UP), "angle": 1.2, "ease": 1.3}
		var frond := Doors._part("Frond%d" % fi, k, spec, "anemone_frond%d" % fi)
		# dangling tendrils along the frond: each counter-rotates about its attachment, so it keeps hanging
		for i in range(3, 12, 2):
			var p: Vector3 = pts[i]
			var c := c1.lerp(Parts.ega(5), 0.3)
			var tend := [p, p + Vector3(0.05, -0.6, 0.02), p + Vector3(0.1, -1.2, 0.0)]
			var tk := MeshKit.new()
			tk.push_tint(c)
			tk.tube("foliage_glow", tend, [0.03, 0.02, 0.005], 5, false, [0.5, 0.8, 1.0])
			tk.pop_tint()
			frond.add_child(Doors._part("Tendril%d" % i, tk, {"pivot": p, "axis": spec.axis, "angle": -1.2, "ease": 1.3}, "anemone_tendril%d_%d" % [fi, i]))
		parts.append(frond)
	k = k0
	k.push_tint(Parts.ega(5).lerp(Color(0.7, 0.4, 0.7), 0.3))
	k.sphere("organic_glow", Vector3(0, 7.55, 0.08), Vector3(0.3, 0.25, 0.3), 6, 10)
	k.pop_tint()
	return Doors._rig(rng, parts, {"visibility_end": 400.0}, ["ANEMONE", "ANEMONE1"])
