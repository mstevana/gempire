extends RefCounted
## AGE art group 3: the sprite plants (no geometry in the original, only pre-drawn distance frames) as 3D
## plants on the frames' silhouettes and colours, at the billboard's world size (built for focal 200, the
## root scales them in M1_01). Leaves sway (foliage shader, COLOR.a flex); dust and dry litter at the foot.
##   GROPOT41 / 4D / 4F (same frames, M4_00): a desert agave: a rosette of broad cream-and-tan leaves with
##     dry curled tips and a tall red-orange flower spike with feelers (1.1 m).
##   GROPOT4C / 4E, GROPOTO4 (same frames, M4_00): a golden flame bush: tall upright pointed blades (1.4 m).
##   GROPOTO (M1_00, the street plants repeated along the roads): a purple coral tree with orange leaf tufts.
##   GROPOTO2 (M2_00, the fortress area's repeated plants): a teal seed pod (0.9 x 1.5 m) with red diamond
##     markings and two antenna stalks.
## Variants (4D / 4F, 4E / GROPOTO4) get other seeds, so neighbours differ.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const Flora := preload("res://scripts/art/models_flora.gd")
const K := preload("res://scripts/art/age/age_g3_kit.gd")

const MODELS := {
	"GROPOT41": "agave",
	"GROPOT4D": "agave",
	"GROPOT4F": "agave",
	"GROPOT4C": "flame_bush",
	"GROPOT4E": "flame_bush",
	"GROPOTO4": "flame_bush",
	"GROPOTO": "coral_tree",
	"GROPOTO2": "seed_pod",
}


static func _litter(k: MeshKit, rng: RandomNumberGenerator, r: float, col: Color, dust := Color(0.62, 0.53, 0.4)) -> void:
	K.dust(k, rng, Vector3.ZERO, r * 0.9, dust)
	for i in 7:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.3, 1.0) * r
		var p := Vector3(cos(a) * d, 0.01, sin(a) * d)
		k.push_tint(col.darkened(rng.randf_range(0.2, 0.5)))
		k.push(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, -PI / 2 + 0.05), p))
		k.quad("organic", Vector3(-0.03, 0, 0), Vector3(0.03, 0, 0), Vector3(0.01, rng.randf_range(0.1, 0.2), 0), Vector3(-0.01, rng.randf_range(0.1, 0.2), 0))
		k.pop()
		k.pop_tint()
	for i in 4:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.4, 1.0) * r
		var s := rng.randf_range(0.04, 0.09)
		k.push_tint(Color(0.45, 0.38, 0.3))
		k.sphere("rock", p + Vector3(0, s * 0.4, 0), Vector3(s, s * 0.7, s * 0.9), 3, 5)
		k.pop_tint()


# =====================================================================================================
static func agave(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	# the sprites' saturated golden yellow leaves, orange bases, pale tips (audit 2026-10-08: were cream / tan)
	var cream := Color(1.0, 0.8, 0.12)
	var tan := Color(0.95, 0.48, 0.04)
	var dry := Color(0.7, 0.32, 0.04)
	# outer rosette: broad leaves, low, tips curling down and drying
	var n := 17
	for i in n:
		var a := TAU * i / n + rng.randf_range(-0.15, 0.15)
		var d := Vector3(cos(a), 0, sin(a))
		var l := rng.randf_range(0.6, 0.75)
		Flora.leaf(k, d * 0.05 + Vector3(0, 0.03, 0), d, l, rng.randf_range(0.24, 0.32), rng.randf_range(0.6, 0.9), rng.randf_range(0.6, 0.9), tan, cream.lerp(dry, rng.randf() * 0.6), 7, "foliage", 0.7, 0.05, 0.25)
	# inner leaves: more upright
	for i in 10:
		var a := TAU * i / 10 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		Flora.leaf(k, Vector3(0, 0.05, 0), d, rng.randf_range(0.3, 0.48), 0.13, rng.randf_range(1.3, 2.0), 1.2, tan.darkened(0.1), cream, 6, "foliage", 0.7, 0.05, 0.3)
	# dead leaves lying flat around the rosette
	for i in 5:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		Flora.leaf(k, d * 0.3 + Vector3(0, 0.01, 0), d, rng.randf_range(0.3, 0.4), 0.12, 0.05, 0.1, dry.darkened(0.2), dry, 5, "foliage", 0.7, 0.0, 0.1)
	# flower spike: red-orange stalk with buds and feelers (the frames' red column and its whiskers)
	var spike := [Vector3(0, 0.05, 0), Vector3(0.02, 0.35, 0.01), Vector3(-0.01, 0.65, 0.02), Vector3(0.01, 0.9, 0.0)]
	Flora.stem(k, spike, [0.06, 0.05, 0.04, 0.02], Color(0.85, 0.25, 0.04), "organic", 8, 0.35)
	for i in 9:
		var t := 0.35 + i * 0.07
		var p: Vector3 = spike[1].lerp(spike[3], (t - 0.35) / 0.65)
		k.push_tint(Color(0.85, 0.3, 0.08).lerp(Color(0.95, 0.65, 0.2), rng.randf()))
		k.sphere("organic_glow", p + Vector3(rng.randf_range(-0.04, 0.04), 0, rng.randf_range(-0.04, 0.04)), Vector3(0.05, 0.065, 0.05), 3, 6)
		k.pop_tint()
	for i in 6:
		var a := TAU * i / 6.0
		var base := Vector3(0, 0.9 + rng.randf_range(0.0, 0.1), 0)
		var tip := base + Vector3(cos(a) * 0.18, rng.randf_range(0.05, 0.18), sin(a) * 0.18)
		k.push_tint(Color(0.3, 0.12, 0.06))
		k.tube("organic", [base, base.lerp(tip, 0.5) + Vector3(0, 0.04, 0), tip], [0.006, 0.004, 0.002], 4, false, [0.3, 0.5, 0.7])
		k.pop_tint()
	_litter(k, rng, 0.65, dry)
	return {"visibility_end": 220.0}


# =====================================================================================================
static func flame_bush(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var gold := Color(0.98, 0.66, 0.16)
	var deep := Color(0.72, 0.4, 0.08)
	var tipc := Color(1.0, 0.86, 0.42)
	var n := 26
	for i in n:
		var a := TAU * i / n + rng.randf_range(-0.2, 0.2)
		var d := Vector3(cos(a), 0, sin(a))
		var r := rng.randf_range(0.02, 0.18)
		var h := rng.randf_range(0.8, 1.4) * (1.0 - r)
		Flora.blade(k, d * r, d, h, rng.randf_range(0.14, 0.2), rng.randf_range(0.15, 0.4), deep, tipc.lerp(gold, rng.randf()), 6)
	# inner tall flames
	for i in 5:
		var a := TAU * i / 5 + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		Flora.blade(k, d * 0.03, d, rng.randf_range(1.2, 1.42), 0.13, 0.08, deep, tipc, 6)
	# dry outer blades lying out
	for i in 6:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		Flora.leaf(k, d * 0.15, d, rng.randf_range(0.3, 0.5), 0.07, 0.4, 1.0, deep.darkened(0.3), Color(0.55, 0.45, 0.3), 5)
	_litter(k, rng, 0.6, deep)
	return {"visibility_end": 220.0}


# =====================================================================================================
static func coral_tree(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	# the sprite's lilac / purple coral branches, saturated orange and yellow leaves (audit 2026-10-08)
	var bark := Color(0.68, 0.32, 0.78)
	var bark2 := Color(0.52, 0.2, 0.62)
	var leaf := Color(1.0, 0.5, 0.04)
	var leaf2 := Color(1.0, 0.8, 0.15)
	# trunk with three main forks, each forking again (the frames' coral branching)
	var trunk := [Vector3(0, 0, 0), Vector3(0.02, 0.25, 0.0), Vector3(-0.02, 0.45, 0.02)]
	Flora.stem(k, trunk, [0.09, 0.07, 0.06], bark2, "organic", 8, 0.05)
	k.push_tint(bark2)
	k.sphere("organic", Vector3(0, 0.03, 0), Vector3(0.14, 0.06, 0.14), 3, 8)
	k.pop_tint()
	var tips := []
	for i in 3:
		var a := TAU * i / 3.0 + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		var p0: Vector3 = trunk[2]
		var p1 := p0 + d * 0.22 + Vector3(0, 0.25, 0)
		Flora.stem(k, [p0, p0.lerp(p1, 0.5) + Vector3(0, 0.03, 0), p1], [0.05, 0.04, 0.035], bark, "organic", 7, 0.2)
		for j in 2:
			var b := a + (j - 0.5) * rng.randf_range(0.6, 1.0)
			var e := Vector3(cos(b), 0, sin(b))
			var p2 := p1 + e * rng.randf_range(0.18, 0.28) + Vector3(0, rng.randf_range(0.18, 0.3), 0)
			Flora.stem(k, [p1, p1.lerp(p2, 0.5) + e * 0.03, p2], [0.032, 0.025, 0.018], bark, "organic", 6, 0.4)
			for q in 2:
				var c2 := b + (q - 0.5) * rng.randf_range(0.5, 0.9)
				var e2 := Vector3(cos(c2), 0, sin(c2))
				var p3 := p2 + e2 * rng.randf_range(0.1, 0.17) + Vector3(0, rng.randf_range(0.1, 0.2), 0)
				Flora.stem(k, [p2, p3], [0.016, 0.008], bark.lightened(0.05), "organic", 5, 0.5)
				tips.append([p3, e2])
			tips.append([p2.lerp(p1, 0.3), e])
			# knobbly nodes along the branch
			k.push_tint(bark.lightened(0.1))
			k.sphere("organic", p1.lerp(p2, 0.4), Vector3.ONE * 0.03, 3, 6)
			k.pop_tint()
	# orange leaf tufts at the tips and along the branches
	for t in tips:
		var p: Vector3 = t[0]
		var e: Vector3 = t[1]
		for m in 5:
			var a := rng.randf() * TAU
			var d := Vector3(cos(a), 0, sin(a))
			Flora.leaf(k, p + Vector3(0, rng.randf_range(-0.12, 0.02), 0), (d + e * 0.5).normalized(), rng.randf_range(0.14, 0.22), 0.08, rng.randf_range(0.2, 0.9), 0.5, leaf, leaf2.lerp(leaf, rng.randf()), 4, "foliage", 0.8, 0.4, 0.2)
	_litter(k, rng, 0.55, leaf, Color(0.4, 0.38, 0.36))
	return {"visibility_end": 200.0}


# =====================================================================================================
## GROPOTO2: the sprite's angular bud: a white / teal kite-shaped pod of hard facets (widest low, a long point
## up), a large red diamond with a dark core on each lobe, two long antennae; a teal foot (audit 2026-10-08: the
## earlier smooth blue-grey egg lost the sprite's shape and colours).
static func seed_pod(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var teal := Color(0.06, 0.58, 0.52)
	var white := Color(0.9, 0.94, 0.92)
	var red := Color(0.95, 0.07, 0.04)
	# root flare / stalk
	k.push_tint(teal.darkened(0.35))
	k.lathe("organic", [Vector2(0.3, 0.0), Vector2(0.15, 0.06), Vector2(0.1, 0.2)], 8, true)
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		k.tube("organic", [Vector3(0, 0.08, 0), Vector3(cos(a) * 0.22, 0.03, sin(a) * 0.22), Vector3(cos(a) * 0.4, 0.0, sin(a) * 0.4)], [0.045, 0.028, 0.01], 5, true)
	k.pop_tint()
	# the pod: a kite profile (straight flanks, a hard shoulder at 0.6 m), four lobes of three flat facets each
	var y0 := 0.18
	var ys := 0.6
	var yt := 1.62
	var rs := 0.5
	var rof := func(y: float) -> float:
		return lerpf(0.12, rs, (y - y0) / (ys - y0)) if y <= ys else lerpf(rs, 0.004, (y - ys) / (yt - ys))
	var prof := [Vector2(0.12, y0), Vector2(rs, ys), Vector2(rs * 0.55, lerpf(ys, yt, 0.45)), Vector2(0.004, yt)]
	for lobe in 4:
		var a0 := TAU * lobe / 4.0 + 0.03
		var a1 := TAU * (lobe + 1) / 4.0 - 0.03
		var col := white if lobe % 2 == 0 else teal
		k.push_tint(col.darkened(rng.randf_range(0.0, 0.08)))
		k.lathe("chitin", prof, 3, false, a0, a1)
		k.pop_tint()
		# dark seam ridge between lobes
		k.push_tint(teal.darkened(0.5))
		k.push(Transform3D(Basis(Vector3.UP, -a1 - 0.03), Vector3.ZERO))
		var seam := []
		var rad := []
		for p in prof:
			seam.append(Vector3((p as Vector2).x * 0.99, (p as Vector2).y, 0))
			rad.append(0.02)
		k.tube("organic", seam, rad, 4, false)
		k.pop()
		k.pop_tint()
		# a large red diamond over the shoulder: lower half on the lower flank, upper half on the upper one
		var am := (a0 + a1) * 0.5
		for layer in 2:
			var dy0 := 0.3 if layer == 0 else 0.13
			var dy1 := 0.42 if layer == 0 else 0.19
			var dw := 0.36 if layer == 0 else 0.14
			var off := 0.012 if layer == 0 else 0.02
			var pt := func(y: float, ang: float) -> Vector3:
				# on the middle facet's plane (3 flat facets per lobe: the middle one spans am +-0.24)
				var r: float = rof.call(y) * cos((a1 - a0) / 6.0) / cos(ang - am) + off
				return Vector3(cos(ang) * r, y, sin(ang) * r)
			var bot: Vector3 = pt.call(ys - dy0, am)
			var top: Vector3 = pt.call(ys + dy1, am)
			var lft: Vector3 = pt.call(ys, am - dw)
			var rgt: Vector3 = pt.call(ys, am + dw)
			var ctr := Vector3(0, ys, 0)
			k.push_tint(red if layer == 0 else Color(0.12, 0.03, 0.03))
			k.tri_out("organic_glow" if layer == 0 else "organic", bot, rgt, lft, ctr)
			k.tri_out("organic_glow" if layer == 0 else "organic", top, lft, rgt, ctr)
			k.pop_tint()
	# two long antennae from the tip, bowed out, with pale bulbs
	for s in [-1.0, 1.0]:
		var base := Vector3(s * 0.02, yt - 0.04, 0)
		var tip := Vector3(s * 0.32, yt + 0.55, s * 0.05)
		k.push_tint(teal.darkened(0.2))
		k.tube("foliage", [base, base.lerp(tip, 0.4) + Vector3(s * 0.02, 0.12, 0), tip], [0.014, 0.01, 0.006], 4, false, [0.2, 0.6, 1.0])
		k.pop_tint()
		k.push_tint(Color(0.75, 0.98, 0.92))
		k.sphere("organic_glow", tip, Vector3.ONE * 0.028, 3, 6)
		k.pop_tint()
	_litter(k, rng, 0.45, teal, Color(0.55, 0.36, 0.3))
	return {"visibility_end": 200.0}
