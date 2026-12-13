extends RefCounted
## AGE art group 3: items and shot models (FUSION, GRENADE, LAZLEGER, LUNET, MASGAZ, MINE, MISSIL, OXYGENE,
## OXYFLY, MERDOS). Model space metres, +Y up; every piece keeps the original's footprint and orientation
## (AGE's items lie as the original draws them: the guns along +X, muzzle at +X). Worn and dirty.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const K := preload("res://scripts/art/age/age_g3_kit.gd")
const B := preload("res://scripts/art/age/age_g3_build.gd")

const MODELS := {
	"FUSION": "fusion",
	"GRENADE": "grenade",
	"LAZLEGER": "lazleger",
	"LUNET": "lunet",
	"MASGAZ": "masgaz",
	"MINE": "mine",
	"MISSIL": "missil",
	"OXYGENE": "oxygene",
	"OXYFLY": "oxyfly",
	"MERDOS": "merdos",
}

const GUN := Color(0.22, 0.22, 0.24)
const GUN_DARK := Color(0.12, 0.12, 0.13)


## Frame on the side of a gun lying along X (normal +Z or -Z), for stencils.
static func _side(k: MeshKit, o: Vector3, s: float) -> void:
	k.push(PropKit.plane_xf(o, Vector3(s, 0, 0), Vector3(0, 0, s)))


# =====================================================================================================
# FUSION: the fusion gun (1.7 m along X): an angular black receiver (ridge 0.56 m, flanks out to 0.25 m), a
# stock tapering back to x = -1.06, four containment rails from the receiver face (x = 0) to the emitter pyramid
# (x 0.31 .. 0.62, red faces). Remake: armoured receiver with heat-sink fins, a glowing fusion core in a
# cage between the rails, the emitter as a ringed cone with a hot tip, grip, cables, scorched muzzle.
static func fusion(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	# receiver: lofted hexagonal section from the stock (x -1.06) to the face (x 0)
	var secs := [[-1.06, 0.06, 0.06, 0.0], [-0.94, 0.12, 0.3, 0.25], [-0.81, 0.18, 0.5, 0.25], [-0.44, 0.1, 0.52, 0.22], [0.0, 0.12, 0.5, 0.19]]
	k.push_tint(GUN)
	for i in secs.size() - 1:
		var a: Array = secs[i]
		var b: Array = secs[i + 1]
		var ra := _hex(a)
		var rb := _hex(b)
		for j in 6:
			var j2 := (j + 1) % 6
			k.quad("hull", ra[j], ra[j2], rb[j2], rb[j], 0.3, false)
	k.pop_tint()
	k.push_tint(GUN_DARK)
	k.poly("hull", _hex(secs[4]))
	k.pop_tint()
	# underside plate (the original's mauve faces): worn ceramic armour
	k.push_tint(K.ac(12).darkened(0.2))
	k.box("hull", Vector3(-0.5, 0.13, 0), Vector3(0.8, 0.06, 0.34), 0.015)
	k.pop_tint()
	# heat-sink fins on both flanks
	for s in [-1.0, 1.0]:
		_side(k, Vector3(-0.42, 0.33, s * 0.225), s)
		PropKit.fins(k, 0.0, 0.0, 0.5, 0.12, 9, 0.03, 0.0, GUN_DARK)
		PropKit.digits(k, "57", -0.2 * s, -0.11, 0.05, PropKit.STENCIL_Y, 0.002)
		PropKit.scratches(k, rng, 0.0, 0.0, 0.5, 0.15, 5, 0.001)
		k.pop()
	# grip + trigger guard under the receiver
	k.push_tint(Color(0.1, 0.09, 0.08))
	k.beam("rubber", Vector3(-0.55, 0.12, 0), Vector3(-0.62, -0.0, 0), 0.07, 0.06, 0.01)
	k.pop_tint()
	k.push_tint(GUN_DARK)
	k.beam("steel", Vector3(-0.45, 0.1, 0), Vector3(-0.5, 0.03, 0), 0.015, 0.03)
	k.pop_tint()
	# core cage: four rails (the original's lines) + a glowing core between them
	k.push_tint(Parts.STEEL.darkened(0.35))
	var rails := [[Vector3(0, 0.5, 0), Vector3(0.31, 0.44, -0.12)], [Vector3(0, 0.31, 0.19), Vector3(0.31, 0.44, 0.12)],
		[Vector3(0, 0.12, 0), Vector3(0.31, 0.19, 0.12)], [Vector3(0, 0.31, -0.19), Vector3(0.31, 0.19, -0.12)]]
	for r in rails:
		k.rod("steel", r[0], r[1], 0.018, 6)
		k.box("steel", r[0] + (r[1] - r[0]) * 0.5, Vector3(0.03, 0.03, 0.03), 0.005)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.55, 0.25))
	k.sphere("glow", Vector3(0.16, 0.31, 0), Vector3(0.07, 0.07, 0.07), 6, 10)
	k.pop_tint()
	k.push_tint(Color(0.6, 0.25, 0.12))
	k.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(0.16, 0.31, 0)))
	for i in 3:
		k.lathe("steel", [Vector2(0.1, -0.08 + i * 0.07), Vector2(0.11, -0.07 + i * 0.07), Vector2(0.1, -0.06 + i * 0.07)], 12, true)
	k.pop()
	k.pop_tint()
	# emitter: ringed cone along +X, the original's red faces = hot ceramic, tip glow
	k.push(Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3(0.31, 0.31, 0)))
	k.push_tint(Color(0.45, 0.13, 0.08))
	k.lathe("hull", [Vector2(0.17, 0.0), Vector2(0.15, 0.08), Vector2(0.09, 0.22), Vector2(0.03, 0.31)], 8, false)
	k.pop_tint()
	k.push_tint(GUN_DARK)
	k.cyl("steel", Vector3(0, -0.02, 0), 0.18, 0.18, 0.04, 8)
	k.cyl("steel", Vector3(0, 0.12, 0), 0.135, 0.13, 0.025, 8)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.6, 0.3))
	k.sphere("glow_soft", Vector3(0, 0.31, 0), Vector3.ONE * 0.025, 4, 6)
	k.pop_tint()
	k.pop()
	# soot on the emitter, a power cable from the stock to the cage
	K.cable(k, Vector3(-0.8, 0.5, 0.1), Vector3(0.0, 0.48, 0.12), 0.014, 0.03)
	k.push(PropKit.plane_xf(Vector3(0.45, 0.31, 0.105), Vector3(1, 0, 0), Vector3(0, 0, 1)))
	PropKit.scorch(k, 0.0, 0.0, 0.06, rng)
	k.pop()
	return {"visibility_end": 80.0, "no_shadow": false}


## Hexagonal section at x (a = [x, bottom y, top y, half width]).
static func _hex(a: Array) -> Array:
	var x: float = a[0]
	var y0: float = a[1]
	var y1: float = a[2]
	var w: float = a[3]
	var m := (y0 + y1) * 0.5
	return [Vector3(x, y0, 0.0 if w < 0.001 else -w * 0.4), Vector3(x, y0, w * 0.4), Vector3(x, m, w), Vector3(x, y1, w * 0.3),
		Vector3(x, y1, -w * 0.3), Vector3(x, m, -w)]


# =====================================================================================================
# GRENADE: a 0.38 m cube (y 0.06 .. 0.31) with a pyramid top to 0.56 m and a tapered foot to a small red plate.
# Remake: a heavy cast casing with fragmentation ribs, a conical fuse head with the pull ring and a red arming
# cap, a stencilled band, chipped paint and rust.
static func grenade(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var body := K.ac(11).lerp(Color(0.3, 0.32, 0.26), 0.55)
	k.push_tint(body)
	k.box("grimy", Vector3(0, 0.185, 0), Vector3(0.37, 0.25, 0.37), 0.03)
	k.pop_tint()
	# fragmentation ribs on every side
	k.push_tint(body.darkened(0.15))
	for i in 4:
		var a := i * PI / 2
		k.push(Transform3D(Basis(Vector3.UP, a), Vector3.ZERO))
		for r in 3:
			k.box("grimy", Vector3(0, 0.1 + r * 0.075, -0.19), Vector3(0.3, 0.03, 0.02), 0.006)
		k.pop()
	k.pop_tint()
	# tapered foot (the original's c10 faces) and the red base plate
	k.push_tint(K.ac(10).lerp(PropKit.GUNMETAL, 0.5))
	k.lathe("grimy", [Vector2(0.09, 0.0), Vector2(0.24, 0.06)], 4, false, PI / 4, PI / 4 + TAU)
	k.pop_tint()
	k.push_tint(K.RED)
	k.box("grimy", Vector3(0, 0.004, 0), Vector3(0.12, 0.008, 0.12))
	k.pop_tint()
	# fuse cone (the pyramid), pull ring, red arming cap
	k.push_tint(K.ac(12).lerp(Color(0.4, 0.38, 0.33), 0.5))
	k.lathe("grimy", [Vector2(0.25, 0.31), Vector2(0.2, 0.36), Vector2(0.09, 0.47), Vector2(0.05, 0.5)], 4, false, PI / 4, PI / 4 + TAU)
	k.pop_tint()
	k.push_tint(Parts.STEEL.darkened(0.2))
	k.cyl("steel", Vector3(0, 0.49, 0), 0.04, 0.035, 0.04, 10)
	k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0.07, 0.5, 0)))
	k.lathe("steel", [Vector2(0.035, -0.004), Vector2(0.04, 0.0), Vector2(0.035, 0.004)], 12, true)
	k.pop()
	k.beam("steel", Vector3(0.0, 0.48, -0.03), Vector3(-0.05, 0.36, -0.15), 0.025, 0.01)
	k.pop_tint()
	k.push_tint(Color(0.85, 0.18, 0.1))
	k.cyl("glow_blink", Vector3(0, 0.53, 0), 0.025, 0.02, 0.03, 8)
	k.pop_tint()
	# stencil band and wear
	for i in 2:
		k.push(Transform3D(Basis(Vector3.UP, i * PI), Vector3.ZERO) * PropKit.plane_xf(Vector3(0, 0.2, -0.186), Vector3.RIGHT, Vector3.FORWARD))
		PropKit.stripes(k, -0.17, -0.025, 0.34, 0.05, 0.002, PropKit.mute(Parts.HAZARD, 0.35))
		PropKit.digits(k, "810", 0.0, 0.07, 0.035, PropKit.STENCIL, 0.002)
		PropKit.blotch(k, "matte", rng.randf_range(-0.1, 0.1), -0.08, 0.04, rng, K.RUST, 0.003)
		k.pop()
	return {"visibility_end": 70.0}


# =====================================================================================================
# LAZLEGER: the light laser (Laser A..E, 1.25 m along X): a box body (x -0.19 .. 0.19, flared at the back to
# z +-0.31), a stock block back to x = -0.62 with a top ridge (0.44 m), a red pyramid emitter to x = 0.62.
# Remake: a stubby energy rifle: battered body with a cell magazine, a vented stock, a red crystal emitter
# in a steel collar, sling, scope rail.
static func lazleger(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var body := K.ac(13).lerp(Color(0.42, 0.42, 0.44), 0.6)
	# receiver (the flared box of the original)
	k.push_tint(body)
	k.prism("hull", [Vector2(0.19, 0.19), Vector2(-0.19, 0.31), Vector2(-0.19, -0.31), Vector2(0.19, -0.19)], 0.0, 0.25, true, true)
	k.pop_tint()
	# stock wedge rising to the ridge
	k.push_tint(K.ac(8).lerp(GUN, 0.6))
	k.prism("hull", [Vector2(-0.19, 0.3), Vector2(-0.62, 0.3), Vector2(-0.62, -0.3), Vector2(-0.19, -0.3)], 0.0, 0.25, true, true)
	k.quad("hull", Vector3(-0.19, 0.25, -0.28), Vector3(-0.19, 0.25, 0.28), Vector3(-0.62, 0.44, 0.0), Vector3(-0.62, 0.44, 0.0))
	k.tri("hull", Vector3(-0.19, 0.25, 0.28), Vector3(-0.62, 0.25, 0.3), Vector3(-0.62, 0.44, 0.0))
	k.tri("hull", Vector3(-0.62, 0.25, -0.3), Vector3(-0.19, 0.25, -0.28), Vector3(-0.62, 0.44, 0.0))
	k.pop_tint()
	# vents on the stock flanks, stencils and scratches on the receiver
	for s in [-1.0, 1.0]:
		_side(k, Vector3(-0.42, 0.13, s * 0.305), s)
		PropKit.grille(k, 0.0, 0.0, 0.3, 0.13, 0.0, GUN_DARK, 0.025)
		k.pop()
		_side(k, Vector3(0.0, 0.13, s * (0.25 + 0.002)), s)
		PropKit.digits(k, "813", 0.0, 0.03, 0.05, PropKit.STENCIL, 0.003)
		PropKit.scratches(k, rng, 0.0, -0.04, 0.3, 0.12, 6, 0.003)
		k.pop()
	# cell magazine under the receiver with a charge LED
	k.push_tint(GUN_DARK)
	k.box("grimy", Vector3(0.02, -0.0, 0), Vector3(0.14, 0.02, 0.2), 0.005)
	k.pop_tint()
	# scope rail and a small optic on top
	k.push_tint(GUN_DARK)
	k.box("steel", Vector3(0.0, 0.265, 0), Vector3(0.34, 0.03, 0.08), 0.005)
	k.rod("steel", Vector3(-0.12, 0.33, 0), Vector3(0.1, 0.33, 0), 0.04, 10)
	k.pop_tint()
	k.push_tint(Color(0.55, 0.15, 0.1))
	k.disc("grimy_glass", Vector3(0.1, 0.33, 0), 0.035, 10, true)
	k.pop_tint()
	# emitter: steel collar + red crystal pyramid (the original's red faces)
	k.push_tint(Parts.STEEL.darkened(0.3))
	k.box("steel", Vector3(0.22, 0.125, 0), Vector3(0.06, 0.27, 0.4), 0.01)
	k.pop_tint()
	k.push_tint(Color(0.75, 0.12, 0.08))
	for q in [[Vector3(0.25, 0.25, 0.19), Vector3(0.25, 0.0, 0.19)], [Vector3(0.25, 0.0, 0.19), Vector3(0.25, 0.0, -0.19)],
			[Vector3(0.25, 0.0, -0.19), Vector3(0.25, 0.25, -0.19)], [Vector3(0.25, 0.25, -0.19), Vector3(0.25, 0.25, 0.19)]]:
		k.tri_out("chitin", q[0], q[1], Vector3(0.62, 0.12, 0), Vector3(0.35, 0.12, 0))
	k.pop_tint()
	k.push_tint(Color(1.0, 0.25, 0.15))
	k.sphere("glow_soft", Vector3(0.5, 0.12, 0), Vector3(0.05, 0.035, 0.035), 4, 8)
	k.pop_tint()
	# sling
	K.cable(k, Vector3(-0.6, 0.2, 0.3), Vector3(0.18, 0.2, 0.3), 0.012, 0.12)
	return {"visibility_end": 70.0}


# =====================================================================================================
# LUNET: the Visionight (night vision, 1.5 m wide): a wide back housing (x +-0.62..0.75, y 0..0.5, z +0.31..
# +0.94) tapering forward to a small blue objective at z = -0.62. Remake: binocular headset: padded
# eyepiece housing with two eyecups and a head strap at the back, a ribbed body narrowing to one big
# objective lens (dusty blue glass), battery pod, IR emitter, worn rubber armour.
static func lunet(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var shell := K.ac(10).lerp(Color(0.2, 0.21, 0.2), 0.6)
	# body loft: back plate -> front objective (the original's two tapered quads + top)
	var back := [Vector3(-0.62, 0.02, 0.94), Vector3(0.62, 0.02, 0.94), Vector3(0.62, 0.31, 0.94), Vector3(-0.62, 0.31, 0.94)]
	var mid := [Vector3(-0.75, 0.0, 0.31), Vector3(0.75, 0.0, 0.31), Vector3(0.75, 0.48, 0.31), Vector3(-0.75, 0.48, 0.31)]
	var front := [Vector3(-0.19, 0.0, -0.62), Vector3(0.19, 0.0, -0.62), Vector3(0.19, 0.19, -0.62), Vector3(-0.19, 0.19, -0.62)]
	k.push_tint(shell)
	for ring in [[back, mid], [mid, front]]:
		var a: Array = ring[0]
		var b: Array = ring[1]
		for i in 4:
			var j := (i + 1) % 4
			k.quad("hull", a[j], a[i], b[i], b[j], 0.4, false)
	k.poly("hull", [back[3], back[2], back[1], back[0]])
	k.pop_tint()
	# rubber armour bands around the body
	k.push_tint(Color(0.08, 0.08, 0.08))
	for t in [0.2, 0.55, 0.8]:
		var pa: Array = []
		for i in 4:
			pa.append((mid[i] as Vector3).lerp(front[i], t))
		var c: Vector3 = (pa[0] + pa[2]) * 0.5
		k.box("rubber", c, Vector3(absf(pa[1].x - pa[0].x) + 0.04, absf(pa[2].y - pa[1].y) + 0.03, 0.05), 0.01)
	k.pop_tint()
	# objective lens + hood
	k.push_tint(Color(0.1, 0.1, 0.1))
	k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.1, -0.6)))
	k.lathe("rubber", [Vector2(0.13, 0.0), Vector2(0.16, 0.08), Vector2(0.155, 0.1)], 14, true)
	k.pop()
	k.pop_tint()
	k.push_tint(Color(0.25, 0.45, 0.8))
	k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.1, -0.62)))
	k.disc("grimy_glass", Vector3(0, 0.03, 0), 0.12, 14, true)
	k.pop()
	k.pop_tint()
	k.push_tint(Color(0.3, 0.6, 1.0))
	k.sphere("glow_soft", Vector3(0, 0.1, -0.64), Vector3(0.05, 0.05, 0.01), 3, 8)
	k.pop_tint()
	# eyecups at the back + strap
	for s in [-1.0, 1.0]:
		k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(s * 0.3, 0.17, 0.94)))
		k.push_tint(Color(0.07, 0.07, 0.07))
		k.lathe("rubber", [Vector2(0.11, 0.0), Vector2(0.13, 0.06), Vector2(0.11, 0.09), Vector2(0.07, 0.08)], 12, true)
		k.pop_tint()
		k.pop()
	k.push_tint(Color(0.18, 0.16, 0.13))
	var strap := []
	var rad := []
	for i in 9:
		var a := PI * i / 8.0
		strap.append(Vector3(cos(a) * 0.72, 0.03, 0.94 - sin(a) * 0.4))
		rad.append(0.02)
	k.tube("cloth", strap, rad, 4, false)
	k.pop_tint()
	# battery pod + IR emitter on top
	k.push_tint(GUN)
	k.rod("grimy", Vector3(-0.35, 0.42, 0.2), Vector3(-0.35, 0.42, 0.65), 0.06, 8)
	k.pop_tint()
	PropKit.led(k, 0.3, 0.45, Color(0.9, 0.2, 0.15), 0.025)
	k.push_tint(Color(0.5, 0.1, 0.1))
	k.sphere("glow_blink", Vector3(0.3, 0.44, 0.3), Vector3.ONE * 0.02, 3, 6)
	k.pop_tint()
	k.push(PropKit.plane_xf(Vector3(0, 0.25, 0.945), Vector3(-1, 0, 0), Vector3(0, 0, 1)))
	PropKit.digits(k, "838", 0.4, 0.0, 0.06, PropKit.STENCIL, 0.002)
	PropKit.scratches(k, rng, 0.0, 0.0, 1.0, 0.2, 8, 0.002)
	k.pop()
	return {"visibility_end": 70.0}


# =====================================================================================================
# MASGAZ: the anti-gas screen (0.5 x 0.25 x 0.38 m): a box pinched to its centre with green end faces (x = +-0.25).
# Remake: a twin-filter respirator lying on its face: rubber mask shell pinched at the nose bridge, two filter
# canisters along X ending in the original's green caps, cracked visor, head straps.
static func masgaz(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var rubber := K.ac(9).lerp(Color(0.12, 0.11, 0.1), 0.55)
	# shell: two lofted halves pinched at the middle (the original's faces to the centre point)
	k.push_tint(rubber)
	for s in [-1.0, 1.0]:
		var prof := [Vector2(0.06, 0.0), Vector2(0.16, 0.05), Vector2(0.18, 0.12), Vector2(0.16, 0.19), Vector2(0.06, 0.24)]
		var pts := []
		var rad := []
		for i in 5:
			var x: float = s * (0.02 + i * 0.045)
			pts.append(Vector3(x, 0.12, 0))
			rad.append(0.07 + 0.05 * sin(PI * (0.3 + i * 0.14)))
		k.tube("rubber", pts, rad, 10, true)
	k.pop_tint()
	# visor (cracked dusty glass) on top
	k.push_tint(Color(0.5, 0.55, 0.45))
	k.push(Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 0)))
	k.sphere("grimy_glass", Vector3.ZERO, Vector3(0.16, 0.04, 0.11), 4, 10)
	k.pop()
	k.pop_tint()
	# filter canisters with green caps (the original's c2 faces)
	for s in [-1.0, 1.0]:
		k.push_tint(PropKit.GUNMETAL)
		k.rod("grimy", Vector3(s * 0.12, 0.12, 0), Vector3(s * 0.235, 0.12, 0), 0.105, 12)
		k.pop_tint()
		k.push_tint(K.GREEN)
		k.rod("grimy", Vector3(s * 0.235, 0.12, 0), Vector3(s * 0.25, 0.12, 0), 0.11, 12)
		k.pop_tint()
		k.push(PropKit.plane_xf(Vector3(s * 0.252, 0.12, 0), Vector3(0, 0, s), Vector3(s, 0, 0)))
		PropKit.grille(k, 0.0, 0.0, 0.11, 0.11, 0.0, Color(0.15, 0.2, 0.12), 0.02)
		k.pop()
	# straps
	k.push_tint(Color(0.16, 0.15, 0.12))
	for z in [-0.12, 0.12]:
		var pts := []
		var rad := []
		for i in 7:
			var a := PI * i / 6.0
			pts.append(Vector3(cos(a) * 0.22, 0.01 + sin(a) * 0.02, z + sin(a) * 0.06 * signf(z)))
			rad.append(0.012)
		k.tube("cloth", pts, rad, 4, false)
	k.pop_tint()
	return {"visibility_end": 60.0}


# =====================================================================================================
# MINE: a hovering mine: an inverted square frustum (rim 1 m at y 0.31, the point at 0.12 m), a white sensor
# plate on top (0.5 m at 0.5 m) and two whip antennas to (+-0.38, 0.88, +-0.38). Remake: armoured hull with
# armour seams, the sensor plate as a scuffed white pressure pad, red-tipped antennas, an amber arming light
# and a faint grav glow under the point.
static func mine(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var hull := K.ac(11).lerp(Color(0.35, 0.33, 0.3), 0.5)
	var rim := [Vector3(-0.5, 0.31, -0.5), Vector3(0.5, 0.31, -0.5), Vector3(0.5, 0.31, 0.5), Vector3(-0.5, 0.31, 0.5)]
	var top := [Vector3(-0.25, 0.5, -0.25), Vector3(0.25, 0.5, -0.25), Vector3(0.25, 0.5, 0.25), Vector3(-0.25, 0.5, 0.25)]
	var tip := Vector3(0, 0.12, 0)
	k.push_tint(hull.darkened(0.15))
	for i in 4:
		var j := (i + 1) % 4
		k.tri_out("hull", rim[i], rim[j], tip, Vector3(0, 0.3, 0), 0.3)
	k.pop_tint()
	k.push_tint(K.ac(12).lerp(Color(0.4, 0.37, 0.33), 0.5))
	for i in 4:
		var j := (i + 1) % 4
		var c: Vector3 = (rim[i] + rim[j] + top[i] + top[j]) / 4.0
		k.tri_out("hull", rim[i], rim[j], top[j], c - Vector3(0, 1, 0) * 0.0 + (Vector3(0, 0.35, 0) - c) * 2.0)
		k.tri_out("hull", rim[i], top[j], top[i], c + (Vector3(0, 0.35, 0) - c) * 2.0)
	k.pop_tint()
	# rim band with bolts and hazard marks
	k.push_tint(PropKit.GUNMETAL)
	for i in 4:
		var j := (i + 1) % 4
		k.beam("grimy", rim[i], rim[j], 0.04, 0.04, 0.008)
		K.rivets(k, rim[i] + Vector3(0, 0.03, 0), rim[j] + Vector3(0, 0.03, 0), 6, 0.02)
	k.pop_tint()
	# pressure pad (the white plate)
	k.push_tint(Color(0.72, 0.7, 0.66))
	k.box("rubber", Vector3(0, 0.505, 0), Vector3(0.46, 0.02, 0.46), 0.01)
	k.pop_tint()
	k.push(PropKit.plane_xf(Vector3(0, 0.516, 0), Vector3.RIGHT, Vector3.UP))
	K.hazard(k, -0.2, -0.2, 0.4, 0.04, 0.001)
	K.hazard(k, -0.2, 0.16, 0.4, 0.04, 0.001)
	PropKit.blotch(k, "matte", 0.05, 0.0, 0.08, rng, K.GRIME, 0.002)
	PropKit.scratches(k, rng, 0, 0, 0.35, 0.35, 6, 0.002, Color(0.3, 0.3, 0.3))
	k.pop()
	# antennas (the original's dark red lines) with red tips, arming light
	for a in [[Vector3(-0.25, 0.5, -0.25), Vector3(-0.38, 0.88, -0.38)], [Vector3(0.25, 0.5, 0.25), Vector3(0.38, 0.88, 0.38)]]:
		k.push_tint(Color(0.18, 0.06, 0.05))
		k.rod("steel", a[0], a[1], 0.01, 5, true, 0.005)
		k.cyl("steel", a[0] - Vector3(0, 0.01, 0), 0.025, 0.02, 0.03, 8)
		k.pop_tint()
		k.push_tint(Color(1.0, 0.15, 0.08))
		k.sphere("glow_blink", a[1], Vector3.ONE * 0.018, 3, 6)
		k.pop_tint()
	k.push_tint(Color(1.0, 0.55, 0.12))
	k.sphere("glow_blink", Vector3(0.0, 0.53, 0.0), Vector3(0.03, 0.012, 0.03), 3, 8)
	k.pop_tint()
	# grav emitter at the point
	k.push_tint(Parts.STEEL.darkened(0.3))
	k.cyl("steel", Vector3(0, 0.1, 0), 0.04, 0.06, 0.06, 10)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.45, 0.2))
	k.disc("glow_soft", Vector3(0, 0.098, 0), 0.035, 10, false)
	k.pop_tint()
	# weathering on the four slopes
	for i in 4:
		var j := (i + 1) % 4
		var c: Vector3 = (rim[i] + rim[j]) * 0.5 * 0.7 + Vector3(0, 0.22, 0)
		var n: Vector3 = ((rim[j] - rim[i]).cross(tip - rim[i])).normalized()
		if n.dot(c) < 0.0:
			n = -n
		k.push(PropKit.plane_xf(c + n * 0.004, rim[j] - rim[i], n))
		PropKit.blotch(k, "matte", rng.randf_range(-0.1, 0.1), 0.0, 0.06, rng, K.RUST, 0.0)
		k.pop()
	return {"visibility_end": 70.0}


# =====================================================================================================
# MISSIL: a 0.6 m dart: an orange delta wing (apex at +Z, span 0.5 m at z = 0) and a black diamond fin (z -0.31 ..
# +0.31, +-0.12 m). The original's apex is its nose. Remake: a small guided missile on that silhouette: body
# tube along the fin, seeker nose at +Z, delta wing, dorsal / ventral fins, exhaust nozzle at -Z.
static func missil(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	k.push_tint(Color(0.3, 0.3, 0.3))
	k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	k.lathe("hull", [Vector2(0.035, -0.26), Vector2(0.045, -0.22), Vector2(0.045, 0.18), Vector2(0.03, 0.27), Vector2(0.0, 0.31)], 10, true)
	k.pop()
	k.pop_tint()
	k.push_tint(Color(0.55, 0.12, 0.08))
	k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	k.lathe("hull", [Vector2(0.046, 0.12), Vector2(0.046, 0.16)], 10, true)
	k.pop()
	k.pop_tint()
	k.push_tint(Color(0.2, 0.25, 0.3))
	k.sphere("grimy_glass", Vector3(0, 0, 0.29), Vector3(0.02, 0.02, 0.025), 4, 8)
	k.pop_tint()
	# delta wing (the original's orange faces)
	k.push_tint(PropKit.mute(K.BROWNS[2], 0.3))
	K.sheet(k, "hull", [Vector3(-0.25, -0.004, 0.0), Vector3(0.25, -0.004, 0.0), Vector3(0.0, -0.004, 0.31)], 0.012)
	k.pop_tint()
	# fins (the black diamond)
	k.push_tint(Color(0.1, 0.1, 0.11))
	K.sheet(k, "hull", [Vector3(0.003, 0.0, -0.31), Vector3(0.003, 0.12, 0.0), Vector3(0.003, 0.0, 0.31), Vector3(0.003, -0.12, 0.0)], 0.006)
	k.pop_tint()
	PropKit.nozzle(k, Vector3(0, 0, -0.26), Vector3(0, 0, -1), 0.02, 0.035, 0.05, Color(1.0, 0.5, 0.2), 10)
	k.push(PropKit.plane_xf(Vector3(0, 0.001, 0.1), Vector3.RIGHT, Vector3.UP))
	PropKit.digits(k, "111", 0.0, 0.0, 0.03, PropKit.STENCIL, 0.006)
	k.pop()
	return {"visibility_end": 120.0, "lods": false}


# =====================================================================================================
# OXYGENE / OXYFLY: an octagonal oxygen cell (0.62 m, y 0.25 .. 0.81): white faces with blue bands (OXYGENE:
# blue top and bottom caps too). OXYFLY floats in the levels (6 m up at its objects): the same cell carried
# by a small hover ring with a beacon.
static func _oxy_cell(k: MeshKit, rng: RandomNumberGenerator, blue_caps: bool) -> void:
	var c := Vector3(0, 0.53, 0)
	var white := Color(0.78, 0.77, 0.73)
	k.push_tint(white)
	k.push(Transform3D(Basis(Vector3.UP, PI / 8), c))
	k.lathe("grimy", [Vector2(0.2, -0.28), Vector2(0.3, -0.12), Vector2(0.31, 0.0), Vector2(0.3, 0.12), Vector2(0.2, 0.28)], 8, false)
	k.pop()
	k.pop_tint()
	# blue bands (the original's c3 faces) and caps
	k.push_tint(K.BLUE.lightened(0.1))
	k.push(Transform3D(Basis(Vector3.UP, PI / 8), c))
	k.lathe("grimy", [Vector2(0.312, -0.04), Vector2(0.315, 0.0), Vector2(0.312, 0.04)], 8, false)
	k.pop()
	if blue_caps:
		k.box("grimy", c + Vector3(0, 0.285, 0), Vector3(0.38, 0.015, 0.38), 0.005)
		k.box("grimy", c - Vector3(0, 0.285, 0), Vector3(0.38, 0.015, 0.38), 0.005)
	k.pop_tint()
	# valve / regulator on top, gauge on the side, "O2" stencils
	k.push_tint(Parts.STEEL.darkened(0.2))
	k.cyl("steel", c + Vector3(0, 0.28, 0), 0.06, 0.05, 0.05, 10)
	k.cyl("steel", c + Vector3(0, 0.33, 0), 0.025, 0.025, 0.05, 8)
	k.rod("steel", c + Vector3(0, 0.36, 0), c + Vector3(0.09, 0.36, 0), 0.012, 6)
	k.pop_tint()
	k.push_tint(Color(0.6, 0.18, 0.12))
	k.cyl("grimy", c + Vector3(0, 0.38, 0), 0.05, 0.05, 0.015, 10)
	k.pop_tint()
	for a in [0.0, PI]:
		k.push(Transform3D(Basis(Vector3.UP, a + PI / 8), c) * PropKit.plane_xf(Vector3(0, 0.08, -0.288), Vector3.LEFT, Vector3.FORWARD))
		PropKit.digits(k, "2", 0.02, 0.0, 0.05, K.BLUE, 0.004)
		k.push_tint(K.BLUE)
		PropKit.ring(k, "grimy", -0.04, 0.0, 0.03, 0.045, 0.004, 12)
		k.pop_tint()
		k.pop()
	k.push(Transform3D(Basis(Vector3.UP, PI / 2 + PI / 8), c) * PropKit.plane_xf(Vector3(0, -0.1, -0.29), Vector3.LEFT, Vector3.FORWARD))
	PropKit.gauge(k, 0.0, 0.0, 0.04, rng)
	k.pop()
	for i in 3:
		var a := rng.randf() * TAU
		k.push(Transform3D(Basis(Vector3.UP, a), c) * PropKit.plane_xf(Vector3(0, -0.15, -0.305), Vector3.LEFT, Vector3(0, -0.3, -1)))
		PropKit.streak(k, 0.0, 0.04, 0.05, 0.1, K.GRIME, 0.002, "matte")
		k.pop()


static func oxygene(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	_oxy_cell(k, rng, true)
	# carry frame + feet (the cell sits 0.25 m up in the original)
	k.push_tint(PropKit.GUNMETAL)
	for i in 4:
		var a := PI / 4 + i * PI / 2
		var d := Vector3(cos(a), 0, sin(a))
		k.beam("grimy", d * 0.28 + Vector3(0, 0.0, 0), d * 0.26 + Vector3(0, 0.3, 0), 0.04, 0.04, 0.006)
		k.box("rubber", d * 0.29 + Vector3(0, 0.015, 0), Vector3(0.08, 0.03, 0.08), 0.006)
	k.cyl("grimy", Vector3(0, 0.22, 0), 0.3, 0.3, 0.03, 8)
	k.pop_tint()
	K.dust(k, rng, Vector3.ZERO, 0.42)
	return {"visibility_end": 80.0}


static func oxyfly(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	_oxy_cell(k, rng, false)
	# hover ring under the cell: struts, four ducted fans, amber lift glow, beacon
	k.push_tint(PropKit.GUNMETAL)
	k.push(Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 0)))
	k.lathe("grimy", [Vector2(0.36, -0.02), Vector2(0.4, 0.0), Vector2(0.4, 0.04), Vector2(0.36, 0.05)], 16, false)
	k.pop()
	for i in 4:
		var a := PI / 4 + i * PI / 2
		var d := Vector3(cos(a), 0, sin(a))
		k.beam("grimy", d * 0.2 + Vector3(0, 0.25, 0), d * 0.38 + Vector3(0, 0.21, 0), 0.03, 0.02)
		k.push(Transform3D(Basis.IDENTITY, d * 0.47 + Vector3(0, 0.2, 0)))
		k.lathe("grimy", [Vector2(0.09, -0.03), Vector2(0.1, 0.0), Vector2(0.1, 0.04), Vector2(0.09, 0.05)], 12, false)
		k.pop()
		k.push_tint(Color(1.0, 0.5, 0.22))
		k.disc("glow_soft", d * 0.47 + Vector3(0, 0.17, 0), 0.08, 12, false)
		k.pop_tint()
	k.pop_tint()
	k.push_tint(Color(0.2, 0.9, 0.4))
	k.sphere("glow_blink", Vector3(0, 0.95, 0), Vector3.ONE * 0.025, 3, 6)
	k.pop_tint()
	return {"visibility_end": 120.0}


# =====================================================================================================
# MERDOS: the gas projector item (ALL item 8). The original model is a single point (it draws nothing), also
# used as a plain marker (M2_00 id 621 x4, M1_01 id 733). The remake shows a gas projector only where the object
# is the item (id >= 800, the item placeholders); the markers stay invisible as in the original.
static func merdos(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var olive := Color(0.3, 0.33, 0.22)
	# tank
	k.push_tint(olive)
	k.rod("grimy", Vector3(-0.35, 0.1, 0), Vector3(0.05, 0.1, 0), 0.09, 12)
	k.sphere("grimy", Vector3(-0.35, 0.1, 0), Vector3(0.09, 0.09, 0.09), 5, 12)
	k.pop_tint()
	k.push_tint(PropKit.mute(Parts.HAZARD, 0.3))
	k.rod("grimy", Vector3(-0.2, 0.1, 0), Vector3(-0.16, 0.1, 0), 0.093, 12)
	k.pop_tint()
	# nozzle barrel with a flared mouth
	k.push_tint(PropKit.GUNMETAL)
	k.rod("steel", Vector3(0.05, 0.1, 0), Vector3(0.45, 0.1, 0), 0.03, 8)
	k.rod("steel", Vector3(0.45, 0.1, 0), Vector3(0.52, 0.1, 0), 0.03, 8, true, 0.055)
	k.box("rubber", Vector3(0.0, 0.0, 0), Vector3(0.06, 0.12, 0.05), 0.01)
	k.pop_tint()
	k.push_tint(Color(0.55, 0.85, 0.3))
	k.sphere("glow_soft", Vector3(0.5, 0.1, 0), Vector3(0.012, 0.04, 0.04), 3, 8)
	k.pop_tint()
	K.cable(k, Vector3(-0.3, 0.18, 0.05), Vector3(0.2, 0.13, 0.03), 0.012, 0.04)
	k.push(PropKit.plane_xf(Vector3(-0.15, 0.1, 0.092), Vector3.RIGHT, Vector3.BACK))
	PropKit.digits(k, "814", 0.0, 0.0, 0.04, PropKit.STENCIL, 0.0)
	k.pop()
	return {"visibility_end": 60.0, "metas": {"item_only": true}}
