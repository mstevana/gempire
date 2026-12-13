extends RefCounted
## AGE art pass, group 2: buildings, structures and street props (art/README.md "AGE art", group 2).
## Every builder keeps the original model's shape, footprint and proportions (vertices quoted in original units,
## Godot axes: x, y up, z = -original z; the model's front is -Z); the root keeps the original model for collision
## and F2's classic look (age_g2_save.gd). Gritty and dirty: weathered materials (ArchKit.grit), grime from the
## ground, streaks, rust, soot, scratches, patched panels, dust drifts in the level's soil colour.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const K := preload("res://scripts/art/age/age_g2_kit.gd")
const Save := preload("res://scripts/art/age/age_g2_save.gd")

const MODELS := {
	"CELULE": "celule",
	"CENTRE": "centre",
	"CENTRIF": "centrif",
	"CLIPONT": "clipont",
	"CONSI": "consi",
	"EGLISE": "eglise",
	"EXPRESS": "express",
	"DECO": "deco",
	"DECOBASE": "decobase",
	"DISROU1": "dis_rou",
	"DISVER1": "dis_ver",
	"DISBLU1": "dis_blu",
	"DEPOT": "depot",
	"DEPOBIS": "depobis",
	"DEPOTDIS": "depotdis",
	"DERRIK": "derrik",
	"DERRIK2": "derrik2",
	"COLONE": "colone",
	"COIN": "coin",
	"CUBE": "cube",
	"CLIKFLIC": "clikflic",
	"CLIPRIS": "clipris",
}

const U := 1.0 / 16.0


static func _u(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z) * U


# ---------------------------------------------------------------------------------------------- CELULE
## Prison cell of M1_01 (6 placed): a box 50 x 55 units, 50 high, open at the front (-Z) between two slanted
## jambs (x 25 -> 20 over z -30 -> -40) under a sloping hood (y 35 at z -40 to 50 at z -30); a darker kerb band
## (colour 9) to 10 units on the side walls. Remake: cast concrete cell with steel-lined front, the barred gate
## slid open behind the right jamb (no furniture inside: user rule), a caged ceiling lamp, scratched tallies,
## water stains, a floor drain; the hood carries the cell lamp and a number plate.
static func celule(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.35)
	var f := K.fine_kit(k)
	var wall := K.M1_WALL.lerp(Color(0.5, 0.5, 0.5), 0.35)
	var dado := K.M1_DARK
	var x0 := -25.0 * U
	var x1 := 25.0 * U
	var zf := -30.0 * U
	var zb := 25.0 * U
	var h := 50.0 * U
	var t := 0.12
	# floor (inside, slightly raised slab with a worn path to the door)
	K.box_mm(k, "concrete", Vector3(x0, -0.02, zf), Vector3(x1, 0.025, zb), Color(0.42, 0.4, 0.4), 0.01)
	# walls: inner faces on the original planes, thickness outwards
	K.box_mm(k, "concrete", Vector3(x0, 0, zb), Vector3(x1, h, zb + t), wall, 0.02)            # back
	K.box_mm(k, "concrete", Vector3(x0 - t, 0, zf), Vector3(x0, h, zb + t), wall, 0.02)        # left
	K.box_mm(k, "concrete", Vector3(x1, 0, zf), Vector3(x1 + t, h, zb + t), wall, 0.02)        # right
	K.box_mm(k, "concrete", Vector3(x0 - t, h, zf - 0.05), Vector3(x1 + t, h + 0.16, zb + t), wall.darkened(0.05), 0.03)   # roof slab
	# kerb band (original colour 9 below 10 units): a dark painted dado inside, scuffed
	k.push_tint(dado)
	k.box_mm("paint", Vector3(x0 + 0.004, 0.02, zf + 0.02), Vector3(x0 + 0.012, 10 * U, zb - 0.004), 0.0)
	k.box_mm("paint", Vector3(x1 - 0.012, 0.02, zf + 0.02), Vector3(x1 - 0.004, 10 * U, zb - 0.004), 0.0)
	k.box_mm("paint", Vector3(x0 + 0.004, 0.02, zb - 0.012), Vector3(x1 - 0.004, 10 * U, zb - 0.004), 0.0)
	k.pop_tint()
	# outer walls: plinth course and kerb band outside too
	K.box_mm(k, "grimy", Vector3(x0 - t - 0.03, 0, zf), Vector3(x0 - t, 10 * U, zb + t + 0.03), dado, 0.01)
	K.box_mm(k, "grimy", Vector3(x1 + t, 0, zf), Vector3(x1 + t + 0.03, 10 * U, zb + t + 0.03), dado, 0.01)
	K.box_mm(k, "grimy", Vector3(x0 - t - 0.03, 0, zb + t), Vector3(x1 + t + 0.03, 10 * U, zb + t + 0.03), dado, 0.01)
	# front: steel-lined slanted jambs (x 25 -> 20 over z -30 -> -40) to the hood
	var steel := Color(0.33, 0.32, 0.36)
	for s in [-1.0, 1.0]:
		var a := _u(25 * s, 0, -30)
		var b := _u(20 * s, 0, -40)
		var a2 := _u(25 * s, 50, -30)
		var b2 := _u(20 * s, 35, -40)
		k.push_tint(steel)
		K.slab(k, "hull", a, b, b2, a2, 0.05, s > 0)
		k.pop_tint()
		# vertical rail of the sliding gate along the jamb + rivets
		K.beam(k, "steel", _u(21.5 * s, 0, -38) + Vector3(0, 0, 0.0), _u(21.5 * s, 35, -38), 0.05, 0.05, Color(0.22, 0.22, 0.24))
		K.bolts(f, _u(24.5 * s, 2, -31) + Vector3(0, 0, -0.02), _u(24.5 * s, 46, -31) + Vector3(0, 0, -0.02), 9, 0.012)
	# hood: sloping steel plate from y 35 (z -40) to 50 (z -30) with the cell lamp and a number plate
	k.push_tint(steel.darkened(0.1))
	K.slab(k, "hull", _u(-20, 35, -40), _u(20, 35, -40), _u(25, 50, -30), _u(-25, 50, -30), 0.06, true)
	k.pop_tint()
	K.lamp(k, _u(0, 33.5, -37) , Vector3(0, -1, -0.3), 0.07, Color(1.0, 0.75, 0.45), "glow_flicker")
	k.push(PropKit.plane_xf(_u(0, 41, -36), Vector3.RIGHT, Vector3(0, 10, -15).normalized()))
	K.box(k, "grimy", Vector3(0, 0, 0.01), Vector3(0.32, 0.18, 0.02), Color(0.7, 0.66, 0.5), 0.004)
	PropKit.digits(k, str(rng.randi_range(10, 39)), 0, 0, 0.12, Color(0.1, 0.1, 0.1), 0.022)
	k.pop()
	# the barred gate, slid open behind the right wall (outside the opening: no pass-through bars)
	var gx := x1 + t + 0.06
	K.beam(k, "steel", Vector3(gx, h - 0.05, zf - 0.6), Vector3(gx, h - 0.05, zb - 0.6), 0.06, 0.08, Color(0.2, 0.2, 0.22))  # top rail
	var g0 := zf + 0.05
	var g1 := zf + 2.2
	var bar := Color(0.3, 0.29, 0.28)
	K.box_mm(k, "rust", Vector3(gx - 0.02, 0.08, g0), Vector3(gx + 0.02, 0.14, g1), bar, 0.005)
	K.box_mm(k, "rust", Vector3(gx - 0.02, 2.05, g0), Vector3(gx + 0.02, 2.11, g1), bar, 0.005)
	K.box_mm(k, "rust", Vector3(gx - 0.02, 1.0, g0), Vector3(gx + 0.02, 1.05, g1), bar, 0.005)
	var nb := 11
	for i in nb:
		var zz := lerpf(g0 + 0.05, g1 - 0.05, float(i) / (nb - 1))
		K.rod(k, "steel", Vector3(gx, 0.08, zz), Vector3(gx, 2.11, zz), 0.016, bar.lerp(K.RUST, rng.randf_range(0.0, 0.5)), 6)
	K.rod(k, "steel", Vector3(gx, 2.11, g0 + 0.1), Vector3(gx, h - 0.05, g0 + 0.1), 0.02, bar, 6)   # hanger
	K.rod(k, "steel", Vector3(gx, 2.11, g1 - 0.1), Vector3(gx, h - 0.05, g1 - 0.1), 0.02, bar, 6)
	K.box(k, "grimy", Vector3(gx + 0.04, 1.0, g0 + 0.15), Vector3(0.06, 0.18, 0.12), Color(0.2, 0.2, 0.2))   # lock box
	# caged ceiling lamp (one dead)
	K.box(k, "grimy", Vector3(0, h - 0.04, 0.2), Vector3(0.36, 0.06, 0.2), Color(0.2, 0.2, 0.2))
	K.box(k, "glow" if rng.randf() < 0.6 else "glow_flicker", Vector3(0, h - 0.09, 0.2), Vector3(0.28, 0.04, 0.12), Color(0.95, 0.88, 0.7))
	for i in 4:
		K.rod(f, "steel", Vector3(-0.16 + i * 0.107, h - 0.04, 0.12), Vector3(-0.16 + i * 0.107, h - 0.16, 0.2), 0.005, Color(0.2, 0.2, 0.2), 4)
	# floor: drain, stains, worn path, dirt in the corners, a tin cup and scraps
	K.box(k, "steel", Vector3(0.3, 0.03, 0.6), Vector3(0.18, 0.01, 0.18), Color(0.15, 0.15, 0.15), 0.0)
	k.push(PropKit.plane_xf(Vector3(0, 0.027, 0), Vector3.RIGHT, Vector3.UP))
	ArchKit.smudge(k, rng, "concrete", Color(0.42, 0.4, 0.4), K.WATER, 0.3, -0.6, 0.5, 0.4, 0.002, 0.6)
	ArchKit.smudge(k, rng, "concrete", Color(0.42, 0.4, 0.4), K.DIRT, 0.0, 1.0, 0.9, 0.7, 0.003, 0.5)
	ArchKit.smudge(k, rng, "concrete", Color(0.42, 0.4, 0.4), Color(0.3, 0.12, 0.08), -0.8, -0.2, 0.3, 0.25, 0.004, 0.5)
	k.pop()
	K.rod(f, "steel", Vector3(-0.5, 0.0, -0.4), Vector3(-0.5, 0.09, -0.4), 0.04, Color(0.5, 0.48, 0.42), 8)
	ArchKit.debris(f, rng, Vector3(0, 0.025, 0.2), 1.0, 5, [[x0 + 0.8, -2.0, x1, 2.0]])
	# walls: weathering inside (tallies, scratches, water runs) and outside (grime, streaks, spray)
	var faces := [
		[Vector3(x1 - 0.003, 0, zb - 0.003), Vector3.LEFT, Vector3.FORWARD, x1 - x0, true],       # back wall inside
		[Vector3(x0 + 0.003, 0, zb), Vector3.FORWARD, Vector3.RIGHT, zb - zf, true],             # left wall inside
		[Vector3(x1 - 0.003, 0, zf), Vector3.BACK, Vector3.LEFT, zb - zf, true],                 # right wall inside
		[Vector3(x0 - t, 0, zb + t), Vector3.RIGHT, Vector3.BACK, x1 - x0 + 2 * t, false],       # back outside
		[Vector3(x0 - t, 0, zf), Vector3.BACK, Vector3.LEFT, zb - zf + t, false],               # left outside
		[Vector3(x1 + t, 0, zb + t), Vector3.FORWARD, Vector3.RIGHT, zb - zf + t, false],        # right outside
	]
	for fc in faces:
		K.face(k, fc[0], fc[1], fc[2])
		K.weather(k, rng, "concrete", wall, fc[3], h, {"cracks": 2, "scratches": 10 if fc[4] else 4,
			"graffiti": 1 if not fc[4] and rng.randf() < 0.6 else 0, "grime_h": 0.9})
		k.pop()
	# tally marks scratched inside (left wall)
	K.face(f, Vector3(x0 + 0.004, 0, zb), Vector3.FORWARD, Vector3.RIGHT)
	for g in 5:
		for i in 5:
			var xx := 0.6 + g * 0.16 + i * 0.022
			if i == 4:
				ArchKit.ribbon(f, "matte", [Vector2(xx - 0.09, 1.25), Vector2(xx + 0.0, 1.38)], 0.006, 0.003, Color(0.72, 0.7, 0.66))
			else:
				ArchKit.ribbon(f, "matte", [Vector2(xx, 1.22), Vector2(xx + 0.004, 1.4)], 0.006, 0.003, Color(0.72, 0.7, 0.66))
	f.pop()
	# conduit + junction box outside along the back wall, cables up to the roof
	ArchKit.conduit(f, [Vector3(x0 - t - 0.03, 2.6, zb + t + 0.03), Vector3(x1 + t + 0.03, 2.6, zb + t + 0.03)], 0.022)
	K.box(f, "grimy", Vector3(x1 - 0.3, 2.45, zb + t + 0.07), Vector3(0.22, 0.28, 0.08), Color(0.4, 0.42, 0.38))
	K.drift(k, rng, Vector3(x0 - t, 0, zb + t), Vector3(x1 + t, 0, zb + t), Vector3.BACK, 1, 0.35, 0.12)
	K.drift(k, rng, Vector3(x0 - t, 0, zf + 0.4), Vector3(x0 - t, 0, zb), Vector3.LEFT, 1, 0.35, 0.12)
	return {"fine": f, "fine_end": 45.0, "visibility_end": 220.0, "extras": [_light("CellLight", Vector3(0, h - 0.3, 0.1), Color(1.0, 0.86, 0.66), 0.7, 3.6)]}


## A small shadowless omni light (lamps of the remake; faded out with distance).
static func _light(n: String, p: Vector3, col: Color, energy: float, rng_m: float, fade := 35.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = n
	l.position = p
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng_m
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = fade
	l.distance_fade_length = 10.0
	return l


## Weathers a planar quad face of the model (a -> b = bottom edge, d above a; `n` = the outward normal):
## the decals sit just off the face.
static func _wq(k: MeshKit, rng: RandomNumberGenerator, key: String, wall: Color, a: Vector3, b: Vector3, d: Vector3, n: Vector3, opts := {}) -> void:
	var x := (b - a)
	if n.cross(x).dot(d - a) < 0.0:
		# the frame's Y (normal x X) must run up the face, towards d: start from b instead
		var a0 := a
		a = b
		b = a0
		d = d + (a - b)
		x = b - a
	var w := x.length()
	var up := d - a
	var h := (up - x.normalized() * up.dot(x.normalized())).length()
	if w < 0.2 or h < 0.2:
		return
	K.face(k, a, x, n)
	K.weather(k, rng, key, wall, w, h, opts)
	k.pop()


## Outward normal of the polygon a, b, c relative to an interior point.
static func _nout(a: Vector3, b: Vector3, c: Vector3, inside: Vector3) -> Vector3:
	var n := (b - a).cross(c - a).normalized()
	return n if n.dot(a - inside) > 0.0 else -n


# ---------------------------------------------------------------------------------------------- CENTRE
## Shade's centre marker (M1_00, at the map origin): a triangular canopy at 30 units (corners (+-40, 30, 30),
## (0, 30, -40)) on three splayed triangular fins (feet (+-30, 0, 20) / (0, 0, -30) out to (+-50, 10, 40) /
## (0, 10, -50)). Remake: a weathered steel canopy (folded plate, perimeter channel, rain gutter, a hanging lamp,
## stained underside) on three braced A-frame legs with base plates, bolts, cable runs and a city plaque.
static func centre(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.3)
	var f := K.fine_kit(k)
	var leg_col := K.BRASS.lerp(Color(0.4, 0.4, 0.38), 0.45)
	var roof_col := Color(0.42, 0.24, 0.16)
	var tops := [_u(40, 30, 30), _u(-40, 30, 30), _u(0, 30, -40)]
	var feet_in := [[_u(30, 0, 20), _u(50, 10, 40)], [_u(-30, 0, 20), _u(-50, 10, 40)], [_u(0, 0, -30), _u(0, 10, -50)]]
	var ctr := Vector3(0, 30 * U, 0)
	for i in 3:
		var top: Vector3 = tops[i]
		var fi: Vector3 = feet_in[i][0]
		var fo: Vector3 = feet_in[i][1]
		# the fin as an A-frame: two box legs from the feet to the canopy corner, a web plate between
		K.beam(k, "grimy", fi, top + Vector3(0, -0.05, 0), 0.12, 0.12, leg_col, 0.01)
		K.beam(k, "grimy", fo, top + Vector3(0, -0.05, 0), 0.12, 0.12, leg_col, 0.01)
		var nrm := _nout(fi, fo, top, ctr)
		var web := [fi.lerp(top, 0.25), fo.lerp(top, 0.25), top.lerp(fi.lerp(fo, 0.5), 0.15)]
		K.plate(k, "grimy", web, 0.02, leg_col.darkened(0.15), nrm)
		for j in 3:   # cross braces
			var t0 := 0.3 + j * 0.2
			K.beam(k, "steel", fi.lerp(top, t0), fo.lerp(top, t0 + 0.1), 0.035, 0.035, Color(0.3, 0.3, 0.3), 0.004)
		# base plates on the ground at the feet (fo is 10 units up: a short pier carries it)
		K.box(k, "concrete", Vector3(fi.x, 0.06, fi.z), Vector3(0.45, 0.12, 0.45), Color(0.45, 0.43, 0.4), 0.02)
		K.box(k, "concrete", Vector3(fo.x, fo.y * 0.5, fo.z), Vector3(0.4, fo.y + 0.02, 0.4), Color(0.45, 0.43, 0.4), 0.02)
		K.bolts(f, fi + Vector3(-0.15, 0.125, -0.15), fi + Vector3(0.15, 0.125, -0.15), 3)
		K.bolts(f, fi + Vector3(-0.15, 0.125, 0.15), fi + Vector3(0.15, 0.125, 0.15), 3)
		var outd := Vector3(fi.x, 0, fi.z).normalized()
		K.drift(k, rng, fi + outd.cross(Vector3.UP) * 0.4 + outd * 0.25, fi - outd.cross(Vector3.UP) * 0.4 + outd * 0.25, outd, 1, 0.4, 0.1)
		K.cables(f, rng, fo + Vector3(0, 0.1, 0), top + Vector3(0, -0.1, 0), 2, 0.12)
	# canopy: thick folded plate with a raised perimeter channel and a gutter
	var t := 0.08
	var pts := []
	for p in tops:
		pts.append(p + Vector3(0, 0.02, 0))
	K.plate(k, "hull", pts, t, roof_col, Vector3.UP)
	for i in 3:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % 3]
		K.beam(k, "grimy", a + Vector3(0, 0.07, 0), b + Vector3(0, 0.07, 0), 0.08, 0.1, roof_col.darkened(0.25), 0.01)
		K.beam(k, "steel", ctr + Vector3(0, -0.04, 0), (a + b) * 0.5 + Vector3(0, -0.04, 0), 0.05, 0.08, Color(0.25, 0.25, 0.26))
	# gutter spout, hanging lamp under the centre
	K.rod(k, "steel", pts[2] + Vector3(0, 0.0, -0.05), pts[2] + Vector3(0, -0.35, -0.12), 0.035, Color(0.3, 0.3, 0.28))
	K.rod(f, "steel", ctr + Vector3(0, -0.05, 0), ctr + Vector3(0, -0.45, 0), 0.008, Color(0.15, 0.15, 0.15), 4)
	K.lamp(k, ctr + Vector3(0, -0.5, 0), Vector3.DOWN, 0.09, Color(1.0, 0.78, 0.5), "glow_flicker" if rng.randf() < 0.3 else "glow")
	k.push_tint(Color(0.2, 0.2, 0.2))
	k.cyl("grimy", ctr + Vector3(0, -0.52, 0), 0.22, 0.06, 0.12, 12, false)
	k.pop_tint()
	# stained underside and top (soft decals)
	k.push(PropKit.plane_xf(ctr + Vector3(0, 0.02 - t * 0.5 - 0.004, 0), Vector3.RIGHT, Vector3.DOWN))
	for i in 3:
		ArchKit.smudge(k, rng, "hull", roof_col, K.SOOT, rng.randf_range(-0.8, 0.8), rng.randf_range(-0.6, 0.8), 0.6, 0.4, 0.0, 0.5)
	k.pop()
	k.push(PropKit.plane_xf(ctr + Vector3(0, 0.02 + t * 0.5 + 0.004, 0), Vector3.RIGHT, Vector3.UP))
	for i in 4:
		ArchKit.smudge(k, rng, "hull", roof_col, K.RUST, rng.randf_range(-1.2, 1.2), rng.randf_range(-1.0, 1.4), 0.5, 0.35, 0.0, 0.55)
	ArchKit.smudge(k, rng, "hull", roof_col, Color(0.5, 0.48, 0.42), 0.0, 0.3, 1.2, 0.9, 0.001, 0.3)
	k.pop()
	# city plaque on the -Z fin (an engraved disc with rings; no text)
	var pz: Vector3 = feet_in[2][0].lerp(tops[2], 0.45)
	k.push(PropKit.plane_xf(pz + Vector3(0, 0, -0.08), Vector3.RIGHT, Vector3.FORWARD))
	K.box(k, "steel", Vector3(0, 0, 0.0), Vector3(0.36, 0.36, 0.02), K.BRASS, 0.01)
	PropKit.ring(k, "grimy", 0, 0, 0.1, 0.14, 0.012)
	PropKit.ring(k, "grimy", 0, 0, 0.03, 0.06, 0.012)
	k.pop()
	return {"fine": f, "fine_end": 55.0, "visibility_end": 260.0}


# ---------------------------------------------------------------------------------------------- CENTRIF
## The centrifuge pit (M1_00 1, M2_00 2): four leaning wall panels on the diagonals (bottom edge (50, -15) -> (15,
## -50), top (50, -30) -> (30, -50) at 25 units), two crossing floor plates, a full octagon ceiling at 25 units
## (one-sided, dark underside; a half roof until the v5 loader read all 8 vertices, 2026-10-08); the four CLIPONT
## drawbridges close the gaps on the axes. Remake: armoured panels with ribs and rivets on a braced frame, a steel
## deck with a turntable hub (the centrifuge), a lattice roof open from above over a dark soffit, lamps, warning
## chevrons, scorched and oil-stained.
static func centrif(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.3)
	var f := K.fine_kit(k)
	var wall := K.ORANGE.lerp(Color(0.4, 0.38, 0.35), 0.4)
	var deck := Color(0.32, 0.31, 0.3)
	var ctr := Vector3(0, 0.5, 0)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var a := _u(50 * sx, 0, 15 * sz)
			var b := _u(15 * sx, 0, 50 * sz)
			var c := _u(30 * sx, 25, 50 * sz)
			var d := _u(50 * sx, 25, 30 * sz)
			k.push_tint(wall)
			K.slab(k, "hull", a, b, c, d, 0.06, true)
			k.pop_tint()
			var n := _nout(a, b, c, ctr)
			for j in 4:
				var tt := (j + 0.5) / 4.0
				K.beam(k, "steel", a.lerp(b, tt) + n * 0.03, d.lerp(c, tt) + n * 0.03, 0.05, 0.04, Color(0.25, 0.24, 0.23))
			K.beam(k, "steel", d + n * 0.02, c + n * 0.02, 0.08, 0.08, Color(0.22, 0.22, 0.22))
			K.bolts(f, a.lerp(d, 0.06) + n * 0.035, b.lerp(c, 0.06) + n * 0.035, 8)
			K.bolts(f, a.lerp(d, 0.94) + n * 0.035, b.lerp(c, 0.94) + n * 0.035, 8)
			_wq(k, rng, "hull", wall, a + n * 0.004, b + n * 0.004, d + n * 0.004, n, {"scratches": 6, "graffiti": 1 if rng.randf() < 0.4 else 0})
			# inner side: hazard stripes along the bottom
			_push_up(k, b - n * 0.065 + Vector3(0, 0.08, 0), a - n * 0.065 + Vector3(0, 0.08, 0), -n)
			PropKit.stripes(k, 0.05, 0.0, a.distance_to(b) - 0.1, 0.18, 0.004)
			k.pop()
			# a braced foot behind each panel
			K.beam(k, "steel", a.lerp(b, 0.5) + n * 0.4, a.lerp(b, 0.5).lerp(c.lerp(d, 0.5), 0.6) + n * 0.03, 0.08, 0.08, Color(0.25, 0.25, 0.25))
			K.box(k, "concrete", a.lerp(b, 0.5) + n * 0.4 + Vector3(0, 0.04, 0), Vector3(0.3, 0.08, 0.3), Color(0.42, 0.4, 0.37))
			K.drift(k, rng, a + n * 0.05, b + n * 0.05, n, 1, 0.5, 0.14)
			K.lamp(k, d.lerp(c, 0.5) + Vector3(0, 0.08, 0) - n * 0.1, -n + Vector3(0, -0.6, 0), 0.06, Color(1.0, 0.6, 0.25), "glow_blink" if (sx * sz) > 0 else "glow")
	# deck: the two crossing plates of the original as one octagonal steel deck with tread bars
	var oct := []
	for p in [[50, 15], [50, -15], [15, -50], [-15, -50], [-50, -15], [-50, 15], [-15, 50], [15, 50]]:
		oct.append(Vector3(p[0] * U, 0.02, p[1] * U))
	K.plate(k, "steel", oct, 0.04, deck, Vector3.UP)
	for i in 14:
		var zz := lerpf(-2.8, 2.8, (i + 0.5) / 14.0)
		var hw := 3.1 - maxf(0.0, absf(zz) - 0.94) - 0.12
		K.box(f, "steel", Vector3(0, 0.045, zz), Vector3(hw * 2.0, 0.008, 0.03), deck.darkened(0.2), 0.0)
	# turntable hub (flat on the deck)
	k.push_tint(Color(0.35, 0.34, 0.32))
	k.cyl("steel", Vector3(0, 0.03, 0), 1.0, 1.0, 0.06, 32)
	k.cyl("grimy", Vector3(0, 0.09, 0), 0.35, 0.3, 0.12, 18)
	k.pop_tint()
	k.push(PropKit.plane_xf(Vector3(0, 0.042, 0), Vector3.RIGHT, Vector3.UP))
	for i in 5:
		ArchKit.smudge(k, rng, "steel", deck, PropKit.OIL if i % 2 else K.SOOT, rng.randf_range(-2.0, 2.0), rng.randf_range(-2.0, 2.0), 0.5, 0.4, 0.0, 0.6)
	k.pop()
	# roof: the original's full octagon ceiling at 25 units (+-50 / +-30, 1.56 m; colour 8, one-sided facing down:
	# a dark lid seen from inside, nothing from outside). Remake: a lattice frame open from above, closed below by
	# a dark one-sided soffit; nothing hangs into the rider's view (the 0.6..1.4 m band stays clear).
	var r := []
	for p in [[50, 30], [30, 50], [-30, 50], [-50, 30], [-50, -30], [-30, -50], [30, -50], [50, -30]]:
		r.append(_u(p[0], 25, p[1]))
	for i in 8:
		K.beam(k, "steel", r[i], r[(i + 1) % 8], 0.1, 0.12, Color(0.26, 0.25, 0.24))
	for i in 9:
		var zz := lerpf(-50.0, 50.0, (i + 0.5) / 9.0)
		var hw := 50.0 - maxf(0.0, absf(zz) - 30.0)
		K.beam(k, "steel", _u(-hw, 25, zz) + Vector3(0, 0.02, 0), _u(hw, 25, zz) + Vector3(0, 0.02, 0), 0.04, 0.08, Color(0.3, 0.29, 0.28))
	K.beam(k, "steel", _u(0, 25, -50) + Vector3(0, 0.05, 0), _u(0, 25, 50) + Vector3(0, 0.05, 0), 0.06, 0.1, Color(0.24, 0.23, 0.22))
	var up := _u(0, 60, 0)
	k.push_tint(Color(0.07, 0.07, 0.075))
	for i in range(1, 7):
		k.tri_out("grimy", r[0] - Vector3(0, 0.07, 0), r[i] - Vector3(0, 0.07, 0), r[i + 1] - Vector3(0, 0.07, 0), up + Vector3(0, 10.0, 0))
	k.pop_tint()
	return {"fine": f, "fine_end": 55.0, "visibility_end": 260.0}


# ---------------------------------------------------------------------------------------------- CLIPONT
## The centrifuge's drawbridges (M1_00 4, M2_00 8): a flat plate 20 units wide at the hinge (z = 0) tapering to 10
## at z = -30; the actor swings it up about X at its origin (op 0x05 +-5 degrees a tick). Remake: ribbed steel
## ramp with a hinge barrel, tread bars, hazard stripes at the tip, chain lugs, worn and oily.
static func clipont(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.3)
	var f := K.fine_kit(k)
	var col := Color(0.42, 0.4, 0.36)
	var t := 0.06
	var top := [_u(10, 0, 0) + Vector3(0, -0.005, 0), _u(-10, 0, 0) + Vector3(0, -0.005, 0), _u(-5, 0, -30) + Vector3(0, -0.005, 0), _u(5, 0, -30) + Vector3(0, -0.005, 0)]
	K.plate(k, "hull", top, t, col, Vector3.UP)
	for s: float in [-1.0, 1.0]:
		K.beam(k, "steel", _u(10 * s, 0, 0) + Vector3(-0.03 * s, -0.08, 0), _u(5 * s, 0, -30) + Vector3(-0.03 * s, -0.08, 0), 0.04, 0.1, Color(0.25, 0.25, 0.25))
	for i in 3:
		var zz := -0.4 - i * 0.55
		var hw := lerpf(10.0, 5.0, -zz / (30 * U)) * U - 0.04
		K.beam(k, "steel", Vector3(-hw, -0.07, zz), Vector3(hw, -0.07, zz), 0.04, 0.08, Color(0.27, 0.27, 0.27))
	K.rod(k, "steel", Vector3(-10 * U, -0.03, 0.03), Vector3(10 * U, -0.03, 0.03), 0.06, Color(0.28, 0.28, 0.28), 12)
	for i in 4:
		var xx := lerpf(-0.5, 0.5, i / 3.0)
		K.rod(k, "rust", Vector3(xx - 0.06, -0.03, 0.03), Vector3(xx + 0.06, -0.03, 0.03), 0.08, Color(0.35, 0.22, 0.12), 10)
	# tread bars + hazard stripes on top (plane frame: x right, y = -z of the model)
	k.push(PropKit.plane_xf(Vector3(0, t * 0.5 - 0.005, 0), Vector3.RIGHT, Vector3.UP))
	for i in 9:
		var zz := 0.15 + i * 0.19
		var hw := lerpf(10.0, 5.0, zz / (30 * U)) * U - 0.12
		K.box(f, "steel", Vector3(0, zz, 0.006), Vector3(hw * 2.0, 0.035, 0.008), col.darkened(0.25), 0.002)
	PropKit.stripes(k, -0.27, 1.62, 0.54, 0.22, 0.004)
	ArchKit.smudge(k, rng, "hull", col, PropKit.OIL, 0.0, 0.8, 0.25, 0.4, 0.002, 0.6)
	ArchKit.smudge(k, rng, "hull", col, K.DIRT, 0.1, 0.3, 0.4, 0.25, 0.003, 0.5)
	k.pop()
	for s: float in [-1.0, 1.0]:
		K.box(f, "steel", _u(4 * s, 0, -28) + Vector3(0, 0.05, 0), Vector3(0.04, 0.08, 0.08), Color(0.3, 0.3, 0.3))
	return {"fine": f, "fine_end": 40.0, "visibility_end": 200.0, "lods": false}


# ---------------------------------------------------------------------------------------------- CONSI
## The kiosk of M1_00 (2 placed): a sunken floor (+-35 x +-30) inside an 8-unit berm sloping out to +-50 at the
## ground (back edge z 45), and a square roof (+-40 x +-35) floating at 40 units (a light ramp colour). Remake: a
## cast concrete berm with a kerb and steps, four slender steel posts to a roof with a lamp-panel underside, a
## stained and littered pit.
static func consi(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.3)
	var f := K.fine_kit(k)
	var conc := K.M1_LIGHT.lerp(Color(0.55, 0.53, 0.5), 0.5)
	var outer := [_u(50, 0, -35), _u(-50, 0, -35), _u(-50, 0, 45), _u(50, 0, 45)]
	var rim := [_u(40, 8, -35), _u(-40, 8, -35), _u(-40, 8, 35), _u(40, 8, 35)]
	var inner := [_u(35, 0, -30), _u(-35, 0, -30), _u(-35, 0, 30), _u(35, 0, 30)]
	var under := Vector3(0, -1, 0.3)
	for i in 4:
		var j := (i + 1) % 4
		k.push_tint(conc)
		k.tri_out("concrete", outer[i], outer[j], rim[j], under)
		k.tri_out("concrete", outer[i], rim[j], rim[i], under)
		k.tri_out("concrete", inner[i], inner[j], rim[j], Vector3(0, 3, 0))
		k.tri_out("concrete", inner[i], rim[j], rim[i], Vector3(0, 3, 0))
		k.pop_tint()
		K.beam(k, "concrete", rim[i] + Vector3(0, 0.03, 0), rim[j] + Vector3(0, 0.03, 0), 0.14, 0.07, conc.darkened(0.1), 0.015)
		var n := _nout(outer[i], outer[j], rim[j], under)
		_wq(k, rng, "concrete", conc, outer[i] + n * 0.004, outer[j] + n * 0.004, rim[i] + n * 0.004, n, {"streaks": 0, "cracks": 2, "smudges": 2})
		var flat := Vector3(n.x, 0, n.z).normalized()
		K.drift(k, rng, outer[i].lerp(outer[j], 0.1) + flat * 0.02, outer[i].lerp(outer[j], 0.8) + flat * 0.02, flat, 1, 0.4, 0.1)
	k.push_tint(conc.darkened(0.25))
	k.poly("concrete", [inner[3] + Vector3(0, 0.01, 0), inner[2] + Vector3(0, 0.01, 0), inner[1] + Vector3(0, 0.01, 0), inner[0] + Vector3(0, 0.01, 0)])
	k.pop_tint()
	k.push(PropKit.plane_xf(Vector3(0, 0.015, 0), Vector3.RIGHT, Vector3.UP))
	for i in 4:
		ArchKit.smudge(k, rng, "concrete", conc.darkened(0.25), K.WATER, rng.randf_range(-1.6, 1.6), rng.randf_range(-1.4, 1.4), 0.6, 0.5, 0.0, 0.6)
	ArchKit.graffiti(k, rng, 0.8, -0.5, 1.2, 0.8, 0.003, 1)
	k.pop()
	ArchKit.debris(f, rng, Vector3(0, 0.015, 0), 1.6, 9)
	for i in 3:
		var y := 0.17 * (i + 1)
		K.box(k, "concrete", Vector3(0, y * 0.5, -35 * U - 0.15 - 0.22 * (2 - i)), Vector3(1.0, y, 0.22), conc.darkened(0.05), 0.01)
	var roof_y := 40 * U
	var post_col := Color(0.3, 0.3, 0.32)
	for c in [[38, -33], [-38, -33], [-38, 33], [38, 33]]:
		var base := _u(c[0], 8, c[1])
		K.rod(k, "steel", base, Vector3(base.x, roof_y - 0.05, base.z), 0.045, post_col, 10)
		K.box(k, "steel", base + Vector3(0, 0.02, 0), Vector3(0.18, 0.04, 0.18), post_col, 0.005)
		K.cables(f, rng, base + Vector3(0.05, 0.3, 0), Vector3(base.x + 0.05, roof_y - 0.1, base.z), 1, 0.02)
	K.box_mm(k, "hull", _u(-40, 40, -35), _u(40, 40, 35) + Vector3(0, 0.14, 0), Color(0.38, 0.3, 0.42), 0.02)
	K.box_mm(k, "glow_soft", _u(-34, 40, -29) + Vector3(0, -0.012, 0), _u(34, 40, 29) + Vector3(0, -0.004, 0), Color(0.95, 0.9, 0.8), 0.0)
	for i in 6:
		var xx := lerpf(-34.0, 34.0, i / 5.0) * U
		K.box(k, "steel", Vector3(xx, roof_y - 0.02, 0), Vector3(0.04, 0.03, 58 * U), Color(0.2, 0.2, 0.2), 0.0)
	k.push(PropKit.plane_xf(Vector3(0, roof_y + 0.144, 0), Vector3.RIGHT, Vector3.UP))
	for i in 4:
		ArchKit.smudge(k, rng, "hull", Color(0.38, 0.3, 0.42), K.RUST if i % 2 else K.DIRT, rng.randf_range(-2.0, 2.0), rng.randf_range(-1.6, 1.6), 0.6, 0.4, 0.0, 0.55)
	k.pop()
	return {"fine": f, "fine_end": 50.0, "visibility_end": 260.0,
		"extras": [_light("KioskLight", Vector3(0, roof_y - 0.3, 0), Color(1.0, 0.92, 0.8), 0.6, 5.0)]}


# ---------------------------------------------------------------------------------------------- EGLISE
## Shade's church (M1_00, turned 180): a flared base (floor 120 x 120 units, eaves 160 x 75 at 50 units; the
## front face leans back), a pyramid roof to 140 units, the entrance gable on +Z (door 50 wide, 40 high) with a
## light triangle from the door to the apex, and a finial on a mast (a triangle 160..180 with two raked arms).
## Remake: ochre lime-plaster walls over a stone plinth, buttress ribs, a copper-sheet roof gone green and black,
## a tall triangular stained-glass window, a stone portal with a studded double door and steps, a brass finial,
## soot and rain streaks, a lantern over the door.
static func eglise(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.28)
	var f := K.fine_kit(k)
	var plaster := Color(0.62, 0.44, 0.26)
	var stone := Color(0.42, 0.38, 0.33)
	var roof := Color(0.42, 0.3, 0.2)
	var apex := _u(0, 140, 0)
	var ctr := _u(0, 30, 15)
	# side walls (flared), the front wall (leaning back)
	var walls := [
		[_u(60, 0, 75), _u(60, 0, -45), _u(80, 50, -30), _u(80, 50, 45)],
		[_u(-60, 0, -45), _u(-60, 0, 75), _u(-80, 50, 45), _u(-80, 50, -30)],
		[_u(60, 0, -45), _u(-60, 0, -45), _u(-80, 50, -30), _u(80, 50, -30)],
	]
	for w in walls:
		k.push_tint(plaster)
		K.slab(k, "stucco", w[0], w[1], w[2], w[3], 0.25, true)
		k.pop_tint()
		var n := _nout(w[0], w[1], w[2], ctr)
		# stone plinth course, buttress ribs, cornice
		var pa: Vector3 = w[0]
		var pb: Vector3 = w[1]
		var up_a: Vector3 = (w[3] - w[0]).normalized()
		var up_b: Vector3 = (w[2] - w[1]).normalized()
		k.push_tint(stone)
		K.slab(k, "rock", pa + n * 0.08, pb + n * 0.08, pb + up_b * 0.7 + n * 0.08, pa + up_a * 0.7 + n * 0.08, 0.1, true)
		k.pop_tint()
		for j in 3:
			var tt := (j + 1) / 4.0
			K.beam(k, "rock", pa.lerp(pb, tt) + n * 0.12, (w[3] as Vector3).lerp(w[2], tt) + n * 0.05, 0.3, 0.22, stone.lightened(0.05), 0.03)
		K.beam(k, "rock", (w[3] as Vector3) + n * 0.1 + Vector3(0, -0.05, 0), (w[2] as Vector3) + n * 0.1 + Vector3(0, -0.05, 0), 0.25, 0.2, stone, 0.03)
		_wq(k, rng, "stucco", plaster, pa + n * 0.004, pb + n * 0.004, w[3] + n * 0.004, n, {"cracks": 3, "streaks": 5, "smudges": 4, "grime_h": 1.2,
			"graffiti": 1 if rng.randf() < 0.5 else 0, "streak_col": K.SOOT})
		K.drift(k, rng, pa.lerp(pb, 0.05) + n * 0.2, pa.lerp(pb, 0.6) + n * 0.2, Vector3(n.x, 0, n.z).normalized(), 1, 0.6, 0.18)
		# narrow lancet windows between the ribs (dark glass with a lead frame)
		for j in 2:
			var tt := (j + 0.5) / 2.0 * 0.5 + 0.25
			var base: Vector3 = pa.lerp(pb, tt).lerp((w[3] as Vector3).lerp(w[2], tt), 0.35) + n * 0.01
			var side: Vector3 = (pb - pa).normalized()
			var upv: Vector3 = up_a.lerp(up_b, tt)
			k.push(Transform3D(Basis(side, upv, n), base))
			K.box(k, "grimy_glass", Vector3(0, 0.55, 0.0), Vector3(0.32, 1.1, 0.02), Color(0.35, 0.3, 0.4), 0.0)
			k.tri("grimy_glass", Vector3(-0.16, 1.1, 0.012), Vector3(0.16, 1.1, 0.012), Vector3(0, 1.4, 0.012))
			K.box(k, "rock", Vector3(0, -0.05, 0.03), Vector3(0.45, 0.08, 0.1), stone, 0.01)
			K.box(f, "steel", Vector3(0, 0.55, 0.015), Vector3(0.02, 1.1, 0.01), Color(0.15, 0.15, 0.15), 0.0)
			K.box(f, "steel", Vector3(0, 0.6, 0.015), Vector3(0.32, 0.02, 0.01), Color(0.15, 0.15, 0.15), 0.0)
			k.pop()
	# entrance gable (+Z, the original's colour 7 / 6 faces): wall pieces beside the door to the eaves
	var gab := [[_u(25, 0, 75), _u(60, 0, 75), _u(80, 50, 45), _u(20, 40, 75)], [_u(-60, 0, 75), _u(-25, 0, 75), _u(-20, 40, 75), _u(-80, 50, 45)]]
	for g in gab:
		k.push_tint(plaster.darkened(0.08))
		k.tri_out("stucco", g[0], g[1], g[2], ctr)
		k.tri_out("stucco", g[0], g[2], g[3], ctr)
		k.tri_out("stucco", g[0] + Vector3(0, 0, -0.25), g[2] + Vector3(0, 0, -0.25), g[1] + Vector3(0, 0, -0.25), ctr + Vector3(0, 0, 20))
		k.pop_tint()
		_wq(k, rng, "stucco", plaster.darkened(0.08), g[0] + Vector3(0, 0, 0.004), g[1] + Vector3(0, 0, 0.004), g[3] + Vector3(0, 0, 0.004), Vector3.BACK,
			{"cracks": 2, "streaks": 2, "smudges": 2, "streak_col": K.SOOT})
	# portal: stone frame, studded double door, steps
	var dz := 75 * U
	K.box_mm(k, "rock", Vector3(-25 * U - 0.25, 0, dz - 0.1), Vector3(-25 * U + 0.05, 40 * U + 0.2, dz + 0.22), stone, 0.03)
	K.box_mm(k, "rock", Vector3(25 * U - 0.05, 0, dz - 0.1), Vector3(25 * U + 0.25, 40 * U + 0.2, dz + 0.22), stone, 0.03)
	K.box_mm(k, "rock", Vector3(-25 * U - 0.3, 40 * U - 0.05, dz - 0.1), Vector3(25 * U + 0.3, 40 * U + 0.3, dz + 0.25), stone.darkened(0.05), 0.03)
	var wood := Color(0.3, 0.18, 0.1)
	for s: float in [-1.0, 1.0]:
		var x0 := 0.02 * s
		var x1 := (25 * U - 0.05) * s
		K.box_mm(k, "organic", Vector3(minf(x0, x1), 0.0, dz - 0.06), Vector3(maxf(x0, x1), 40 * U - 0.05, dz - 0.0), wood, 0.01)
		for r in 4:
			for c in 3:
				var px := lerpf(x0, x1, (c + 0.5) / 3.0)
				var py := 0.35 + r * 0.55
				K.box(f, "steel", Vector3(px, py, dz + 0.01), Vector3(0.035, 0.035, 0.02), Color(0.2, 0.18, 0.15), 0.006)
		K.box(f, "steel", Vector3(0.12 * s, 1.1, dz + 0.02), Vector3(0.04, 0.2, 0.03), Color(0.35, 0.28, 0.15))
		for hy in [0.4, 2.0]:
			K.box(k, "steel", Vector3((25 * U - 0.35) * s, hy, dz + 0.005), Vector3(0.5, 0.06, 0.012), Color(0.18, 0.17, 0.16), 0.004)
	for i in 3:
		var sh := 0.14 * (i + 1)
		K.box(k, "rock", Vector3(0, sh * 0.5, dz + 0.3 + (2 - i) * 0.3), Vector3(3.6 - i * 0.3, sh, 0.3), stone.darkened(0.04 * i), 0.02)
	K.lamp(k, Vector3(0, 40 * U + 0.55, dz + 0.3), Vector3(0, -0.3, 1), 0.08, Color(1.0, 0.75, 0.42), "glow")
	K.box(k, "steel", Vector3(0, 40 * U + 0.55, dz + 0.18), Vector3(0.06, 0.06, 0.3), Color(0.2, 0.2, 0.2))
	# the tall triangular window (colour 14): leaded stained glass in a stone frame
	var w0 := _u(20, 40, 75) + Vector3(0, 0.35, 0.03)
	var w1 := _u(-20, 40, 75) + Vector3(0, 0.35, 0.03)
	var w2 := apex.lerp(_u(0, 40, 75), 0.12) + Vector3(0, 0, 0.03)
	var hue := [Color(0.55, 0.2, 0.25), Color(0.25, 0.3, 0.6), Color(0.6, 0.5, 0.2), Color(0.3, 0.5, 0.35), Color(0.45, 0.3, 0.55)]
	var rows := 7
	for r in rows:
		var t0 := float(r) / rows
		var t1 := float(r + 1) / rows
		var la := w0.lerp(w2, t0)
		var ra := w1.lerp(w2, t0)
		var lb := w0.lerp(w2, t1)
		var rb := w1.lerp(w2, t1)
		var cols := maxi(1, 4 - r / 2)
		for c in cols:
			var u0 := float(c) / cols
			var u1 := float(c + 1) / cols
			k.push_tint(hue[(r * 3 + c) % hue.size()].lerp(Color(0.3, 0.28, 0.25), 0.35))
			k.quad("grimy_glass", la.lerp(ra, u1), la.lerp(ra, u0), lb.lerp(rb, u0), lb.lerp(rb, u1))
			k.pop_tint()
		K.beam(f, "steel", la, ra, 0.03, 0.03, Color(0.12, 0.12, 0.12))
	K.beam(k, "rock", w0, w2, 0.2, 0.15, stone, 0.02)
	K.beam(k, "rock", w1, w2, 0.2, 0.15, stone, 0.02)
	K.beam(k, "rock", w0, w1, 0.2, 0.15, stone, 0.02)
	# roof: copper sheet with standing seams, all four slopes (the front slope closed too)
	var eave := [_u(80, 50, -30), _u(80, 50, 45), _u(-80, 50, 45), _u(-80, 50, -30)]
	var slopes := [[eave[0], eave[1]], [eave[2], eave[3]], [eave[3], eave[0]], [eave[1], _u(20, 40, 75)], [_u(-20, 40, 75), eave[2]]]
	for sl in slopes:
		k.push_tint(roof)
		k.tri_out("hull", sl[0], sl[1], apex, ctr)
		k.pop_tint()
		var a: Vector3 = sl[0]
		var b: Vector3 = sl[1]
		var n := _nout(a, b, apex, ctr)
		var ns := int(a.distance_to(b) / 0.6)
		for j in range(1, ns):
			var p := a.lerp(b, float(j) / ns)
			K.beam(f, "steel", p + n * 0.02, apex.lerp(p, 0.04) + n * 0.02, 0.025, 0.04, roof.darkened(0.2), 0.004)
		# verdigris / soot runs down the slope
		k.push(Transform3D(Basis((b - a).normalized(), (apex - a.lerp(b, 0.5)).normalized(), n).orthonormalized(), a.lerp(b, 0.5) + n * 0.004))
		for j in 5:
			ArchKit.smudge(k, rng, "hull", roof, K.SOOT if j % 2 else Color(0.25, 0.45, 0.38), rng.randf_range(-1.5, 1.5), rng.randf_range(0.3, 2.5), 0.5, 0.9, 0.0, 0.6)
		k.pop()
		K.beam(k, "grimy", a + Vector3(0, -0.04, 0) + n * 0.03, b + Vector3(0, -0.04, 0) + n * 0.03, 0.12, 0.08, Color(0.25, 0.2, 0.15), 0.01)
	# finial: mast 140..160, the raked arms (+-20 -> +-30 at 170), the triangle to 180
	var brass := K.BRASS
	K.rod(k, "steel", apex + Vector3(0, -0.2, 0), _u(0, 162, 0), 0.06, brass, 10)
	K.rod(k, "steel", _u(-20, 160, 0), _u(20, 160, 0), 0.04, brass, 8)
	K.rod(k, "steel", _u(20, 160, 0), _u(30, 170, 0), 0.035, brass, 8)
	K.rod(k, "steel", _u(-20, 160, 0), _u(-30, 170, 0), 0.035, brass, 8)
	for s: float in [-1.0, 1.0]:
		K.sphere_tint(k, "steel", _u(30 * s, 170, 0), 0.06, brass)
	K.plate(k, "steel", [_u(0, 180, 0), _u(-20, 160, 0) + Vector3(0, 0.05, 0), _u(20, 160, 0) + Vector3(0, 0.05, 0)], 0.05, brass.darkened(0.2), Vector3.BACK)
	K.box(k, "glow_blink", _u(0, 180, 0) + Vector3(0, 0.05, 0), Vector3(0.06, 0.06, 0.06), Color(1.0, 0.2, 0.15), 0.0)
	return {"fine": f, "fine_end": 70.0, "visibility_end": 600.0,
		"extras": [_light("DoorLamp", Vector3(0, 40 * U + 0.4, dz + 0.7), Color(1.0, 0.78, 0.5), 0.8, 4.5, 45.0)]}


# ---------------------------------------------------------------------------------------------- EXPRESS
## The express stop (M1_00 2, M3_00 1): a horseshoe island open to -X: a ridge 6 units high (-8, -42) -> (22, -30)
## -> (22, 30) -> (-8, 42) sloping in to the inner edge and out to the ground, and a sign pole 40 units high at the
## (-33, -30) corner. Remake: precast concrete island, tactile strips and bollards on the ridge, a worn stencil
## line, a signal mast with a lit route plate (pictogram, no text), a timetable box and a call button, oil stains
## where the cars stop, litter.
static func express(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.3)
	var f := K.fine_kit(k)
	var conc := Color(0.5, 0.48, 0.46)
	var ridge := [_u(-8, 6, -42), _u(22, 6, -30), _u(22, 6, 30), _u(-8, 6, 42)]
	# The shell: exactly the original's 12 faces (EXPRESS.3D, Godot axes), each turned to face its own outward
	# hint. (Until 2026-10-08 every face was turned away from one point under the bay, which flipped the two arms'
	# inner slopes and the bay-side corner ramps face-down, so they were culled: holes from above; and an extra
	# copy of each end's outer slope triangle z-fought with the first.)
	for s: float in [-1.0, 1.0]:
		var r0 := _u(-8, 6, 42 * s)      # ridge end (vertices 6 / 7)
		var r1 := _u(22, 6, 30 * s)      # ridge bend (11 / 12)
		k.push_tint(conc.darkened(0.06))
		_express_face(k, [_u(-8, 0, 30 * s), _u(13, 0, 21 * s), r1, r0], Vector3(0, 1, -0.5 * s))      # inner slope
		_express_face(k, [r0, _u(-33, 0, 31 * s), _u(-8, 0, 30 * s)], Vector3(0, 1, -0.5 * s))           # bay-side corner ramp
		k.pop_tint()
		k.push_tint(conc)
		_express_face(k, [_u(34, 0, 42 * s), r1, r0], Vector3(0, 1, 0.3 * s))                            # outer slope
		_express_face(k, [r0, _u(-33, 0, 31 * s), _u(-26, 0, 42 * s)], Vector3(-0.3, 1, 0.2 * s))        # outer corner ramp
		k.pop_tint()
		k.push_tint(conc.darkened(0.05))
		_express_face(k, [_u(34, 0, 42 * s), r0, _u(-26, 0, 42 * s)], Vector3(0, 0, s))                  # end face
		k.pop_tint()
	k.push_tint(conc.darkened(0.06))
	_express_face(k, [_u(13, 0, 21), _u(13, 0, -21), ridge[1], ridge[2]], Vector3(-1, 1, 0))             # inner back slope
	k.pop_tint()
	k.push_tint(conc)
	_express_face(k, [_u(34, 0, 42), _u(34, 0, -42), ridge[1], ridge[2]], Vector3(1, 1, 0))              # outer back slope
	k.pop_tint()
	for i in 3:
		# tactile strip and the ridge coping
		K.beam(k, "concrete", ridge[i] + Vector3(0, -0.025, 0), ridge[i + 1] + Vector3(0, -0.025, 0), 0.22, 0.13, conc.lightened(0.08), 0.01)   # deep enough to meet both slopes
		var nb := int(ridge[i].distance_to(ridge[i + 1]) / 0.12)
		for j in nb:
			var p: Vector3 = ridge[i].lerp(ridge[i + 1], (j + 0.5) / nb)
			K.box(f, "plastic", p + Vector3(0, 0.046, 0), Vector3(0.1, 0.012, 0.1), Color(0.7, 0.58, 0.18), 0.003)
	# bollards on the ridge corners, worn yellow
	for p in [ridge[1], ridge[2], ridge[0].lerp(ridge[1], 0.12), ridge[3].lerp(ridge[2], 0.12)]:
		K.rod(k, "steel", p, p + Vector3(0, 0.7, 0), 0.07, Color(0.62, 0.5, 0.15), 10)
		K.rod(f, "grimy", p + Vector3(0, 0.55, 0), p + Vector3(0, 0.6, 0), 0.075, Color(0.1, 0.1, 0.1), 10)
	# signal mast at (-33, -30) to 40 units: route plate (pictogram), lamp, timetable box, call button
	var pb := _u(-33, 0, -30)
	K.box(k, "concrete", pb + Vector3(0, 0.08, 0), Vector3(0.5, 0.16, 0.5), conc.darkened(0.1), 0.02)
	K.rod(k, "steel", pb, pb + Vector3(0, 40 * U, 0), 0.07, Color(0.32, 0.32, 0.34), 12)
	K.rod(k, "steel", pb + Vector3(0, 40 * U, 0), pb + Vector3(0, 40 * U + 0.2, 0), 0.04, Color(0.32, 0.32, 0.34), 8)
	k.push(Transform3D(Basis(Vector3.UP, PI * 0.25), pb + Vector3(0, 2.05, 0)))
	K.box(k, "hull", Vector3(0, 0, 0), Vector3(0.6, 0.6, 0.08), Color(0.2, 0.32, 0.5), 0.02)
	k.push(PropKit.plane_xf(Vector3(0, 0, -0.045), Vector3.LEFT, Vector3.FORWARD))
	K.box(k, "glow_soft", Vector3(0, 0, 0.0), Vector3(0.48, 0.48, 0.006), Color(0.85, 0.9, 1.0), 0.0)
	k.push_tint(Color(0.12, 0.18, 0.3))
	k.box("grimy", Vector3(0, -0.02, 0.008), Vector3(0.3, 0.12, 0.006), 0.0)       # the car pictogram
	k.cyl("grimy", Vector3(-0.09, -0.1, 0.008), 0.03, 0.03, 0.006, 8)
	k.box("grimy", Vector3(0, 0.1, 0.008), Vector3(0.36, 0.03, 0.006), 0.0)         # the rail
	k.pop_tint()
	k.pop()
	k.pop()
	K.lamp(k, pb + Vector3(0, 40 * U + 0.25, 0), Vector3.UP, 0.07, Color(0.4, 0.75, 1.0), "glow_blink")
	K.box(k, "hull", pb + Vector3(0.12, 1.2, 0.12), Vector3(0.25, 0.45, 0.12), Color(0.35, 0.36, 0.3), 0.01)
	K.box(f, "screen_worn", pb + Vector3(0.12, 1.25, 0.185), Vector3(0.18, 0.28, 0.01), Color(1, 1, 1), 0.0)
	K.box(f, "glow", pb + Vector3(0.12, 1.02, 0.185), Vector3(0.04, 0.04, 0.01), Color(1.0, 0.4, 0.1), 0.0)
	K.cables(f, rng, pb + Vector3(0.08, 0.2, 0.0), pb + Vector3(0.6, 0.0, 0.5), 2, 0.05)
	# inner bay: oil stains and tyre marks where the cars stop
	k.push(PropKit.plane_xf(Vector3(0, 0.005, 0), Vector3.RIGHT, Vector3.UP))
	for i in 4:
		ArchKit.smudge(k, rng, "matte", Color(0.4, 0.38, 0.33), PropKit.OIL, rng.randf_range(-0.9, -0.1), rng.randf_range(-1.0, 1.0), 0.35, 0.25, 0.0, 0.7)
	k.pop()
	ArchKit.debris(f, rng, _u(5, 0, 0), 1.0, 6)
	for s: float in [-1.0, 1.0]:
		K.drift(k, rng, _u(30, 0, 40 * s), _u(-20, 0, 42 * s) + Vector3(0, 0, 0.05 * s), Vector3(0, 0, s), 1, 0.45, 0.1)
	return {"fine": f, "fine_end": 45.0, "visibility_end": 260.0}


## One original polygon (convex, a fan), its front turned towards `out`.
static func _express_face(k: MeshKit, pts: Array, out: Vector3) -> void:
	var ctr := Vector3.ZERO
	for p in pts:
		ctr += p
	ctr /= pts.size()
	for i in range(1, pts.size() - 1):
		k.tri_out("concrete", pts[0], pts[i], pts[i + 1], ctr - out)


# ---------------------------------------------------------------------------------------------- DECO / DECOBASE
## DECO (M1_00 6, M3_00 3): a vertical blade in the x = 0 plane, (0, 0, 0) -> (0, 40, -20) -> (0, 80, -10): three of
## them stand round a DECOBASE, whose three rods run from a hub at 50 units up to their tips (+-30, 80, 30),
## (0, 80, -40), with a blue drop (30..50) hanging under the hub. Remake: tall cast-bronze blades (chamfered,
## patinated, streaked, a foot anchor), and a riveted tie-rod crown with a hanging glass lantern.
static func deco(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.25)
	var f := K.fine_kit(k)
	var bronze := Color(0.38, 0.3, 0.42)
	var a := _u(0, 0, 0)
	var b := _u(0, 40, -20)
	var c := _u(0, 80, -10)
	var rows := 10
	var prev := []
	for i in rows + 1:
		var t := float(i) / rows
		# outline: lower edge a -> b -> c (the belly) and the back edge a -> c
		var front := a.lerp(b, t * 2.0) if t <= 0.5 else b.lerp(c, (t - 0.5) * 2.0)
		var back := a.lerp(c, t)
		var th := lerpf(0.11, 0.02, t)
		var row := [back + Vector3(-th, 0, 0), front + Vector3(-th * 0.4, 0, 0), front + Vector3(th * 0.4, 0, 0), back + Vector3(th, 0, 0)]
		if i > 0:
			k.push_tint(bronze.lerp(Color(0.28, 0.42, 0.36), 0.25 * t))
			for j in 4:
				var jn := (j + 1) % 4
				k.tri_out("hull", prev[j], prev[jn], row[jn], (back + front) * 0.5 + Vector3(0, -0.01, 0))
				k.tri_out("hull", prev[j], row[jn], row[j], (back + front) * 0.5 + Vector3(0, -0.01, 0))
			k.pop_tint()
		prev = row
	k.push_tint(bronze)
	k.tri_out("hull", prev[0], prev[1], prev[2], c + Vector3(0, -1, 0))
	k.tri_out("hull", prev[0], prev[2], prev[3], c + Vector3(0, -1, 0))
	k.pop_tint()
	# patina / soot runs on both faces
	for s: float in [-1.0, 1.0]:
		k.push(PropKit.plane_xf(Vector3(0.115 * s, 0, 0), Vector3(0, 0, -s), Vector3(s, 0, 0)))
		for j in 6:
			ArchKit.streak(k, rng, "hull", bronze, Color(0.25, 0.48, 0.4) if j % 2 else K.SOOT, rng.randf_range(0.15, 0.7) * s, rng.randf_range(1.2, 4.5), rng.randf_range(0.6, 1.4), 0.08, 0.0, 0.6)
		k.pop()
	# foot anchor plate and bolts, a small drift
	K.box(k, "steel", Vector3(0, 0.05, -0.1), Vector3(0.4, 0.1, 0.5), Color(0.28, 0.27, 0.26), 0.01)
	K.bolts(f, Vector3(-0.15, 0.105, -0.3), Vector3(-0.15, 0.105, 0.1), 3)
	K.bolts(f, Vector3(0.15, 0.105, -0.3), Vector3(0.15, 0.105, 0.1), 3)
	K.drift(k, rng, Vector3(-0.3, 0, 0.2), Vector3(0.3, 0, 0.2), Vector3.BACK, 1, 0.3, 0.08)
	# tip cap with a lug for the crown's tie rod
	K.box(k, "steel", c + Vector3(0, -0.04, 0), Vector3(0.08, 0.1, 0.12), Color(0.3, 0.28, 0.25))
	return {"fine": f, "fine_end": 50.0, "visibility_end": 300.0}


static func decobase(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.25)
	var f := K.fine_kit(k)
	var steel := Color(0.36, 0.33, 0.38)
	var hub := _u(0, 50, 0)
	for tip in [_u(30, 80, 30), _u(-30, 80, 30), _u(0, 80, -40)]:
		K.rod(k, "steel", hub, tip, 0.035, steel, 8)
		K.rod(k, "steel", hub.lerp(tip, 0.45), hub.lerp(tip, 0.55), 0.05, steel.darkened(0.2), 8)   # turnbuckle
		K.box(f, "steel", tip, Vector3(0.07, 0.07, 0.07), steel.darkened(0.2))
	k.push_tint(steel.darkened(0.1))
	k.sphere("steel", hub, Vector3(0.12, 0.1, 0.12), 6, 10)
	k.pop_tint()
	# the hanging drop (the original's blue line 30..50): a chain and a glass lantern
	var lan := _u(0, 33, 0)
	for i in 6:
		var y := lerpf(hub.y - 0.1, lan.y + 0.3, i / 5.0)
		K.box(f, "steel", Vector3(0, y, 0), Vector3(0.025, 0.04, 0.012 if i % 2 else 0.025), Color(0.2, 0.2, 0.2), 0.004)
	k.push_tint(Color(0.18, 0.18, 0.2))
	k.cyl("grimy", lan + Vector3(0, 0.22, 0), 0.06, 0.14, 0.1, 8)
	k.cyl("grimy", lan + Vector3(0, -0.12, 0), 0.12, 0.05, 0.08, 8)
	k.pop_tint()
	k.push_tint(Color(0.3, 0.45, 0.85))
	k.sphere("glow_soft", lan + Vector3(0, 0.05, 0), Vector3(0.11, 0.17, 0.11), 6, 10)
	k.pop_tint()
	for a in 4:
		var ang := a * PI * 0.5
		var o := Vector3(cos(ang), 0, sin(ang)) * 0.125
		K.rod(f, "steel", lan + o + Vector3(0, -0.12, 0), lan + o + Vector3(0, 0.22, 0), 0.008, Color(0.18, 0.18, 0.18), 4)
	return {"fine": f, "fine_end": 45.0, "visibility_end": 300.0, "no_shadow": false}


# ---------------------------------------------------------------------------------------------- DISROU1 / DISVER1 / DISBLU1
## The coloured landing markers (M1_00 7, M2_00 4, M4_00 3, M3_00 1): two wedge housings leaning out from the edges
## of a 40 x 40 square pad (feet at x +-20, apex (+-30, 15, 0), a sloped skirt to (+-15, 5, +-15)), the inner face
## in the marker colour (1 red, 2 green, 3 blue) and an antenna line (+-15, 20) -> (+-30, 15). Remake: armoured
## signal housings with a lamp bank in the inner face (the marker colour), whip antennas, a stencilled pad between
## them, cables, rust and dust.
static func dis_rou(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _dis(k, rng, Color(1.0, 0.18, 0.1))


static func dis_ver(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _dis(k, rng, Color(0.25, 1.0, 0.3))


static func dis_blu(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _dis(k, rng, Color(0.25, 0.5, 1.0))


static func _dis(k: MeshKit, rng: RandomNumberGenerator, lit: Color) -> Dictionary:
	K.grit(k, 0.3)
	var f := K.fine_kit(k)
	var hull := Color(0.42, 0.38, 0.46)
	for s: float in [-1.0, 1.0]:
		var apex := _u(30 * s, 15, 0)
		var f0 := _u(20 * s, 0, -20)
		var f1 := _u(20 * s, 0, 20)
		var i0 := _u(15 * s, 5, -15)
		var i1 := _u(15 * s, 5, 15)
		var ctr := _u(20 * s, 6, 0)
		k.push_tint(hull)
		k.tri_out("hull", apex, f0, f1, ctr)            # outer slope (outer side of the wedge)
		k.tri_out("hull", apex, f0, i0, ctr)            # end facets
		k.tri_out("hull", apex, i1, f1, ctr)
		k.tri_out("hull", i0, f0, f1, ctr)              # skirt
		k.tri_out("hull", i0, f1, i1, ctr)
		k.pop_tint()
		# inner face: the lamp bank in the marker colour, set in a bezel
		k.push_tint(Color(0.12, 0.12, 0.12))
		k.tri_out("grimy", i0, i1, apex, ctr)
		k.pop_tint()
		var n := _nout(i0, i1, apex, ctr)
		var mid := (i0 + i1 + apex) / 3.0
		for j in 5:
			var p := i0.lerp(i1, (j + 0.5) / 5.0).lerp(apex, 0.35) + n * 0.02
			K.lamp(k, p, n, 0.055, lit, "glow" if j != 2 or rng.randf() < 0.5 else "glow_flicker", Color(0.15, 0.15, 0.15))
		# ribs on the outer slope, bolts, a grille, stencilled number
		for j in 3:
			var tt := (j + 1) / 4.0
			K.beam(f, "steel", f0.lerp(f1, tt) + Vector3(0.02 * s, 0.01, 0), apex + Vector3(-0.02 * s, -0.02, 0).lerp(Vector3.ZERO, 0.0), 0.03, 0.03, hull.darkened(0.3), 0.003)
		var no := _nout(apex, f0, f1, ctr)
		k.push(PropKit.plane_xf(f0.lerp(f1, 0.5).lerp(apex, 0.3) + no * 0.005, Vector3(0, 0, -s), no))
		PropKit.digits(k, str(rng.randi_range(1, 9)), 0, 0, 0.16, PropKit.STENCIL, 0.0)
		PropKit.grille(k, 0, -0.3, 0.4, 0.14, 0.0)
		k.pop()
		_wq(k, rng, "hull", hull, f1 + no * 0.003, f0 + no * 0.003, apex + no * 0.003, no, {"streaks": 1, "smudges": 2, "ground": true, "grime_h": 0.3})
		# whip antenna from (15, 20) to (30, 15) of the original (a raked mast)
		K.rod(k, "steel", apex + Vector3(-0.05 * s, 0.02, 0), _u(15 * s, 20, 0), 0.012, Color(0.25, 0.25, 0.25), 6)
		K.box(f, "glow_blink", _u(15 * s, 20, 0), Vector3(0.03, 0.03, 0.03), lit, 0.0)
		K.cables(f, rng, f0.lerp(f1, 0.3) + Vector3(-0.1 * s, 0.02, 0), Vector3(0, 0.01, -0.6), 2, 0.0)
		K.drift(k, rng, f0 + Vector3(0.05 * s, 0, 0), f1 + Vector3(0.05 * s, 0, 0), Vector3(s, 0, 0), 1, 0.45, 0.12)
	# the pad between them: a flat stencilled plate (2.5 m square of the original's base vertices)
	K.box(k, "concrete", Vector3(0, 0.01, 0), Vector3(15 * 2 * U, 0.02, 40 * U), Color(0.35, 0.34, 0.33), 0.005)
	k.push(PropKit.plane_xf(Vector3(0, 0.022, 0), Vector3.RIGHT, Vector3.UP))
	PropKit.ring(k, "grimy", 0, 0, 0.55, 0.62, 0.002)
	k.push_tint(lit.lerp(Color(0.5, 0.5, 0.45), 0.55))
	k.box("matte", Vector3(0, 0, 0.003), Vector3(0.6, 0.08, 0.004), 0.0)
	k.box("matte", Vector3(0, 0, 0.003), Vector3(0.08, 0.6, 0.004), 0.0)
	k.pop_tint()
	for i in 3:
		ArchKit.smudge(k, rng, "concrete", Color(0.35, 0.34, 0.33), PropKit.OIL, rng.randf_range(-0.6, 0.6), rng.randf_range(-0.8, 0.8), 0.3, 0.25, 0.004, 0.6)
	k.pop()
	return {"fine": f, "fine_end": 45.0, "visibility_end": 260.0}


# ---------------------------------------------------------------------------------------------- DEPOT / DEPOBIS / DEPOTDIS
## The fortress depot (M2_00): an octagonal pyramid (base (+-50, +-25) / (+-25, +-50), apex 50 units), the +Z face
## light (colour 15). Remake: an armoured bunker: plated facets with seams and rivets, a blast door in the +Z facet,
## vents, a sensor mast on the apex, sandbags, verdigris military paint, soot and rust.
static func depot(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.32)
	var f := K.fine_kit(k)
	var paint := K.M2_WALL
	var base := []
	for p in [[50, 25], [50, -25], [25, -50], [-25, -50], [-50, -25], [-50, 25], [-25, 50], [25, 50]]:
		base.append(_u(p[0], 0, p[1]))
	var apex := _u(0, 50, 0)
	var ctr := _u(0, 15, 0)
	for i in 8:
		var a: Vector3 = base[i]
		var b: Vector3 = base[(i + 1) % 8]
		var n := _nout(a, b, apex, ctr)
		var col := paint.darkened(0.06 * (i % 3))
		k.push_tint(col)
		k.tri_out("hull", a, b, apex.lerp((a + b) * 0.5, 0.06), ctr)
		k.pop_tint()
		# plating seams (horizontal bands) and rivets
		for j in 3:
			var tt := (j + 1) / 4.0
			K.beam(f, "steel", a.lerp(apex, tt) + n * 0.012, b.lerp(apex, tt) + n * 0.012, 0.035, 0.02, col.darkened(0.25), 0.003)
		K.beam(k, "steel", a + n * 0.02, apex + n * 0.02, 0.07, 0.05, col.darkened(0.3), 0.01)
		var is_door := i == 6   # the +Z facet (25, 50) -> (-25, 50): the original's light face
		if is_door:
			# blast door: frame + two leaves with hazard stripes
			var mid := (a + b) * 0.5
			k.push(PropKit.plane_xf(mid + n * 0.02, (b - a).normalized(), n))
			# the facet slopes: the plane frame's Y follows the facet up
			K.box(k, "hull", Vector3(0, 0.75, 0.02), Vector3(1.5, 1.5, 0.08), Color(0.3, 0.32, 0.3), 0.02)
			K.box(k, "hull", Vector3(-0.36, 0.7, 0.07), Vector3(0.68, 1.3, 0.04), Color(0.4, 0.44, 0.38), 0.01)
			K.box(k, "hull", Vector3(0.36, 0.7, 0.07), Vector3(0.68, 1.3, 0.04), Color(0.4, 0.44, 0.38), 0.01)
			PropKit.stripes(k, -0.7, 0.08, 1.4, 0.16, 0.095)
			PropKit.warning(k, 0.36, 1.05, 0.22, 0.095)
			K.box(f, "glow", Vector3(0.62, 1.38, 0.1), Vector3(0.05, 0.05, 0.02), Color(1.0, 0.25, 0.1))
			PropKit.keypad(f, 0.92, 0.9, 3, 4, 0.03, rng, 0.0)
			k.pop()
		else:
			_wq(k, rng, "hull", col, a + n * 0.004, b + n * 0.004, apex + n * 0.004, n, {"streaks": 2, "smudges": 2, "cracks": 0, "graffiti": 1 if i == 2 else 0})
			if i % 2 == 0:
				var vm := a.lerp(b, 0.5).lerp(apex, 0.45) + n * 0.03
				k.push(PropKit.plane_xf(vm, (b - a).normalized(), n))
				PropKit.grille(k, 0, 0, 0.5, 0.25, 0.0)
				ArchKit.smudge(k, rng, "hull", col, K.SOOT, 0, 0.3, 0.3, 0.35, 0.004, 0.6)
				k.pop()
		K.drift(k, rng, a.lerp(b, 0.15), a.lerp(b, 0.85), Vector3(n.x, 0, n.z).normalized(), 2, 0.6, 0.16)
	# sensor mast on the apex: a dish, a whip antenna, a red beacon
	K.rod(k, "steel", apex + Vector3(0, -0.1, 0), apex + Vector3(0, 1.0, 0), 0.05, Color(0.3, 0.3, 0.3), 8)
	k.push(Transform3D(Basis(Vector3.RIGHT, -0.6), apex + Vector3(0, 0.7, -0.05)))
	k.push_tint(Color(0.45, 0.47, 0.44))
	k.lathe("grimy", [Vector2(0.02, 0.0), Vector2(0.25, 0.06), Vector2(0.3, 0.09)], 14, true)
	k.pop_tint()
	k.pop()
	K.rod(k, "steel", apex + Vector3(0.05, 0.9, 0), apex + Vector3(0.05, 2.2, 0), 0.012, Color(0.25, 0.25, 0.25), 5)
	K.box(k, "glow_blink", apex + Vector3(0.05, 2.22, 0), Vector3(0.05, 0.05, 0.05), Color(1.0, 0.15, 0.1), 0.0)
	# sandbags at two facets
	for i in [1, 3]:
		var a: Vector3 = base[i]
		var b: Vector3 = base[(i + 1) % 8]
		var n := Vector3(((a + b) * 0.5).x, 0, ((a + b) * 0.5).z).normalized()
		for j in 6:
			var p := a.lerp(b, (j % 3 + 0.5) / 3.0) + n * 0.45 + Vector3(0, 0.1 + 0.18 * (j / 3), 0)
			k.push(Transform3D(Basis(Vector3.UP, atan2(n.x, n.z) + rng.randf_range(-0.2, 0.2)), p))
			K.box(k, "cloth", Vector3.ZERO, Vector3(0.55, 0.18, 0.3), Color(0.45, 0.4, 0.3).darkened(rng.randf_range(0, 0.15)), 0.07)
			k.pop()
	return {"fine": f, "fine_end": 60.0, "visibility_end": 400.0}


## DEPOBIS (green, 1) / DEPOTDIS (blue, 3): the depot's guard pylons, two triangles from a ridge (0, 25, +-20) down to
## the ground points (+-20, 0, 0). Remake: an A-frame of two armoured triangular plates on a ridge beam, an energy
## lens in each plate, feet plates, cable bundles, a beacon on the ridge. The plates are painted the original's
## pure green / pure blue (the colour is what tells the two apart; audit 2026-10-08), worn like the rest.
static func depobis(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _pylon(k, rng, Color(0.3, 1.0, 0.35), Color(0.08, 0.6, 0.1))


static func depotdis(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _pylon(k, rng, Color(0.3, 0.5, 1.0), Color(0.08, 0.2, 0.78))


static func _pylon(k: MeshKit, rng: RandomNumberGenerator, lit: Color, canvas: Color) -> Dictionary:
	K.grit(k, 0.3)
	var f := K.fine_kit(k)
	var paint := canvas
	var r0 := _u(0, 25, -20)
	var r1 := _u(0, 25, 20)
	var ctr := _u(0, 12, 0)
	for s: float in [-1.0, 1.0]:
		var foot := _u(20 * s, 0, 0)
		var tri := [r0, r1, foot]
		var n := _nout(r0, r1, foot, ctr)
		# plate with thickness inward, bevelled border, the energy lens
		K.plate(k, "hull", [r0 - n * 0.03, r1 - n * 0.03, foot - n * 0.03 + Vector3(0, 0.02, 0)], 0.06, paint, n)
		var lc := (r0 + r1 + foot) / 3.0 + n * 0.02
		k.push(PropKit.plane_xf(lc, Vector3(0, 0, 1), n))
		K.box(k, "grimy", Vector3(0, 0, 0.0), Vector3(0.36, 0.36, 0.03), Color(0.15, 0.15, 0.15), 0.01)
		k.push_tint(lit)
		k.box("glow", Vector3(0, 0, 0.02), Vector3(0.24, 0.24, 0.012), 0.0)
		k.pop_tint()
		PropKit.ring(f, "steel", 0, 0, 0.13, 0.17, 0.035)
		ArchKit.smudge(k, rng, "hull", paint, K.SOOT, 0.0, 0.3, 0.2, 0.25, -0.02, 0.6)
		k.pop()
		K.bolts(f, r0.lerp(foot, 0.1) + n * 0.01, r0.lerp(foot, 0.9) + n * 0.01, 6)
		K.bolts(f, r1.lerp(foot, 0.1) + n * 0.01, r1.lerp(foot, 0.9) + n * 0.01, 6)
		_wq(k, rng, "hull", paint, foot + n * 0.004 + Vector3(0, 0.0, -0.3), foot + n * 0.004 + Vector3(0, 0, 0.3), r1 + n * 0.004, n, {"streaks": 1, "smudges": 1, "ground": false})
		# foot plate and anchor
		K.box(k, "steel", foot + Vector3(0, 0.03, 0), Vector3(0.3, 0.06, 0.3), Color(0.28, 0.28, 0.27), 0.01)
		K.bolts(f, foot + Vector3(-0.1, 0.065, -0.1), foot + Vector3(-0.1, 0.065, 0.1), 2)
		K.drift(k, rng, foot + Vector3(0, 0, -0.35), foot + Vector3(0, 0, 0.35), Vector3(s, 0, 0), 2, 0.35, 0.1)
		K.cables(f, rng, foot + Vector3(-0.05 * s, 0.05, 0.1), foot + Vector3(-0.4 * s, 0.0, 0.6), 2, 0.0)
	K.rod(k, "steel", r0, r1, 0.05, Color(0.3, 0.3, 0.3), 10)
	K.box(k, "glow_blink", (r0 + r1) * 0.5 + Vector3(0, 0.07, 0), Vector3(0.06, 0.06, 0.06), lit, 0.0)
	return {"fine": f, "fine_end": 40.0, "visibility_end": 260.0}


# ---------------------------------------------------------------------------------------------- DERRIK / DERRIK2
## The desert drilling rigs (M4_00 21; DERRIK2 the same model, 1 in the off-map store): a ring berm (+-25 at the
## ground to +-20 at 10 units) around a funnel pit down to the centre, four legs from the berm's corners to an
## apex at 30 units and the drill string (0, 30) -> (0, 10). Remake: a sandbagged concrete collar round a sludge
## pit, an angle-iron derrick with cross bracing, a crown block with sheave, the drill string with a swivel and
## kelly, a small diesel pump on the collar (exhaust stack, hoses into the pit), drums, rust, oil and sand.
## DERRIK2 is the abandoned twin: no lights, more rust, a snapped brace.
static func derrik(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _derrik(k, rng, false)


static func derrik2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _derrik(k, rng, true)


static func _derrik(k: MeshKit, rng: RandomNumberGenerator, dead: bool) -> Dictionary:
	K.grit(k, 0.35)
	var f := K.fine_kit(k)
	var conc := Color(0.66, 0.58, 0.46)
	var iron := Color(0.36, 0.22, 0.12) if dead else Color(0.48, 0.36, 0.18)
	var ob := [_u(25, 0, 25), _u(25, 0, -25), _u(-25, 0, -25), _u(-25, 0, 25)]
	var tp := [_u(20, 10, 20), _u(20, 10, -20), _u(-20, 10, -20), _u(-20, 10, 20)]
	var centre := Vector3(0, -0.02, 0)
	for i in 4:
		var j := (i + 1) % 4
		k.push_tint(conc)
		k.tri_out("concrete", ob[i], ob[j], tp[j], Vector3(0, -1, 0))
		k.tri_out("concrete", ob[i], tp[j], tp[i], Vector3(0, -1, 0))
		k.pop_tint()
		# the funnel (sludge-stained concrete) down to the pit centre
		k.push_tint(conc.darkened(0.35))
		k.tri_out("concrete", tp[i], tp[j], centre, Vector3(0, 3, 0))
		k.pop_tint()
		var n := _nout(ob[i], ob[j], tp[j], Vector3(0, -1, 0))
		_wq(k, rng, "concrete", conc, ob[i] + n * 0.004, ob[j] + n * 0.004, tp[i] + n * 0.004, n, {"streaks": 1, "smudges": 2, "cracks": 1, "streak_col": PropKit.OIL})
		K.beam(k, "concrete", tp[i] + Vector3(0, 0.02, 0), tp[j] + Vector3(0, 0.02, 0), 0.12, 0.05, conc.darkened(0.1), 0.01)
		K.drift(k, rng, ob[i].lerp(ob[j], 0.1), ob[i].lerp(ob[j], 0.8), Vector3(n.x, 0, n.z).normalized(), 4, 0.6, 0.2)
	# sludge surface in the pit
	k.push_tint(Color(0.07, 0.06, 0.05))
	k.cyl("slime", Vector3(0, 0.12, 0), 0.6, 0.6, 0.01, 18, true)
	k.pop_tint()
	# legs: angle iron from the collar corners to the crown, horizontal braces + diagonals
	var crown := _u(0, 30, 0)
	for i in 4:
		var base: Vector3 = tp[i] + Vector3(0, 0.03, 0)
		K.beam(k, "rust", base, crown, 0.07, 0.07, iron, 0.004)
		K.box(k, "steel", base + Vector3(0, 0.02, 0), Vector3(0.2, 0.04, 0.2), iron.darkened(0.3), 0.005)
	for lvl in 3:
		var t0 := 0.2 + lvl * 0.25
		for i in 4:
			var j := (i + 1) % 4
			var a: Vector3 = (tp[i] as Vector3).lerp(crown, t0)
			var b: Vector3 = (tp[j] as Vector3).lerp(crown, t0)
			if dead and lvl == 1 and i == 2:
				K.beam(k, "rust", a, a.lerp(b, 0.4) + Vector3(0, -0.15, 0), 0.03, 0.03, iron, 0.0)   # snapped brace
				continue
			K.beam(k, "rust", a, b, 0.035, 0.035, iron, 0.0)
			if lvl < 2:
				K.beam(f, "rust", a, (tp[j] as Vector3).lerp(crown, t0 + 0.25), 0.025, 0.025, iron.darkened(0.15), 0.0)
	# crown block, sheave, cable, swivel, kelly and drill string into the pit
	K.box(k, "steel", crown + Vector3(0, 0.06, 0), Vector3(0.36, 0.14, 0.36), iron.darkened(0.2), 0.02)
	k.push(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), crown + Vector3(0, 0.2, 0)))
	K.rod(k, "steel", Vector3(0, -0.04, 0), Vector3(0, 0.04, 0), 0.14, Color(0.3, 0.3, 0.3), 14)
	k.pop()
	K.rod(f, "steel", crown + Vector3(0.12, 0.2, 0), _u(0, 22, 0) + Vector3(0.12, 0.0, 0), 0.01, Color(0.15, 0.15, 0.15), 4)
	K.box(k, "steel", _u(0, 22, 0), Vector3(0.18, 0.22, 0.18), Color(0.45, 0.38, 0.15), 0.02)
	K.rod(k, "steel", _u(0, 22, 0) + Vector3(0, -0.1, 0), _u(0, 10, 0) + Vector3(0, -0.5, 0), 0.05, Color(0.32, 0.3, 0.28), 8)
	K.box(k, "steel", _u(0, 14, 0), Vector3(0.12, 0.3, 0.12), Color(0.25, 0.25, 0.25), 0.01)
	# diesel pump unit on the collar (+X side) with its exhaust and hoses into the pit
	var pu := _u(22, 10, 0) + Vector3(0.05, 0.0, 0)
	K.box(k, "hull", pu + Vector3(0.05, 0.22, 0), Vector3(0.38, 0.4, 0.6), Color(0.6, 0.42, 0.12) if not dead else Color(0.42, 0.3, 0.16), 0.03)
	k.push(PropKit.plane_xf(pu + Vector3(0.24, 0.22, 0), Vector3.FORWARD, Vector3.RIGHT))
	PropKit.fins(k, 0.0, 0.0, 0.45, 0.28, 7, 0.04)
	k.pop()
	K.rod(k, "soot", pu + Vector3(0.12, 0.4, 0.2), pu + Vector3(0.12, 0.95, 0.2), 0.035, Color(0.2, 0.15, 0.1), 8)
	K.box(k, "grimy", pu + Vector3(0.05, 0.3, -0.31), Vector3(0.3, 0.2, 0.02), Color(0.15, 0.15, 0.15))
	PropKit.hose(f, [pu + Vector3(-0.12, 0.15, 0.2), Vector3(0.6, 0.35, 0.3), Vector3(0.2, 0.1, 0.15)], 0.03)
	PropKit.hose(f, [pu + Vector3(-0.12, 0.15, -0.2), Vector3(0.7, 0.4, -0.4), Vector3(0.25, 0.1, -0.2)], 0.025, Color(0.25, 0.12, 0.06))
	if not dead:
		K.box(f, "glow_flicker", pu + Vector3(0.05, 0.44, -0.2), Vector3(0.04, 0.04, 0.04), Color(1.0, 0.6, 0.15), 0.0)
		K.lamp(k, crown + Vector3(0.0, 0.34, 0), Vector3.UP, 0.05, Color(1.0, 0.25, 0.1), "glow_blink")
	# drums and soot / oil around
	for d in 2:
		var dp := _u(-27, 0, -10 + d * 9) + Vector3(-0.2, 0, 0)
		k.push_tint(Color(0.3, 0.32, 0.25) if d else Color(0.45, 0.2, 0.1))
		k.cyl("rust", dp, 0.22, 0.22, 0.85 if d else 0.3, 12)
		k.pop_tint()
	if dead:
		K.box(k, "rust", _u(-27, 0, 8) + Vector3(-0.1, 0.1, 0.5), Vector3(0.7, 0.2, 0.5), Color(0.35, 0.22, 0.12), 0.0)
	return {"fine": f, "fine_end": 55.0, "visibility_end": 400.0}


# ---------------------------------------------------------------------------------------------- COLONE
## The robot complex's pillars (M4_01, 30 placed): a tapered square column (+-20 at the ground to +-15 at 200 units)
## with two vertical triangles (+-30, 15) -> (0, 40) standing 30 units in front of and behind it. Remake: a
## reinforced concrete pillar with steel corner angles and bands, a conduit with junction boxes, a hazard collar,
## a beacon cap; the triangles are warning shields on bracket arms. Spalled, rust-streaked, soot at the top.
static func colone(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.3)
	var f := K.fine_kit(k)
	var conc := K.M4_LIGHT.lerp(Color(0.55, 0.52, 0.48), 0.4)
	var b := [_u(20, 0, 20), _u(20, 0, -20), _u(-20, 0, -20), _u(-20, 0, 20)]
	var t := [_u(15, 200, 15), _u(15, 200, -15), _u(-15, 200, -15), _u(-15, 200, 15)]
	var ctr := _u(0, 100, 0)
	for i in 4:
		var j := (i + 1) % 4
		var col := conc.darkened(0.05 * i)
		k.push_tint(col)
		k.tri_out("concrete", b[i], b[j], t[j], ctr)
		k.tri_out("concrete", b[i], t[j], t[i], ctr)
		k.pop_tint()
		var n := _nout(b[i], b[j], t[j], ctr)
		_wq(k, rng, "concrete", col, b[i] + n * 0.004, b[j] + n * 0.004, t[i] + n * 0.004, n,
			{"streaks": 3, "smudges": 5, "cracks": 3, "grime_h": 1.0, "streak_col": K.RUST, "graffiti": 1 if rng.randf() < 0.3 else 0})
		# steel corner angle
		K.beam(k, "steel", b[i] + Vector3(0, 0, 0), t[i], 0.08, 0.08, Color(0.3, 0.3, 0.3), 0.004)
		K.drift(k, rng, b[i].lerp(b[j], 0.15), b[i].lerp(b[j], 0.85), Vector3(n.x, 0, n.z).normalized(), 4, 0.5, 0.15)
	# bands every 2 m, hazard collar at the base
	for lvl in 6:
		var y := 2.0 + lvl * 2.0
		var hw := lerpf(20.0, 15.0, y / (200 * U)) * U + 0.02
		K.box(k, "steel", Vector3(0, y, 0), Vector3(hw * 2, 0.12, hw * 2), Color(0.32, 0.31, 0.3), 0.01)
	var hb := 20 * U + 0.015
	for i in 4:
		var a: Vector3 = b[i]
		var c: Vector3 = b[(i + 1) % 4]
		var n := Vector3(((a + c) * 0.5).x, 0, ((a + c) * 0.5).z).normalized()
		k.push(PropKit.plane_xf((a + c) * 0.5 + n * 0.012 + Vector3(0, 0.25, 0), (c - a).normalized(), n))
		PropKit.stripes(k, -hb + 0.05, -0.15, hb * 2 - 0.1, 0.3, 0.0)
		k.pop()
	# conduit on the +X face with two junction boxes
	ArchKit.conduit(f, [_u(21, 0, 6), _u(16, 200, 6) + Vector3(0.06, 0, 0)], 0.03)
	for y in [1.4, 6.5]:
		var hw2 := lerpf(20.0, 15.0, y / (200 * U)) * U
		K.box(f, "grimy", Vector3(hw2 + 0.06, y, 6 * U), Vector3(0.1, 0.3, 0.22), Color(0.38, 0.4, 0.36))
	# cap and beacon
	K.box(k, "steel", Vector3(0, 200 * U + 0.06, 0), Vector3(0.5, 0.12, 0.5), Color(0.25, 0.25, 0.25), 0.02)
	K.lamp(k, Vector3(0, 200 * U + 0.16, 0), Vector3.UP, 0.07, Color(1.0, 0.3, 0.1), "glow_blink")
	# the two warning shields (front / back): bracket arms from the column, the triangle plate, stripes
	for s: float in [-1.0, 1.0]:
		var tri := [_u(30, 15, 30 * s), _u(-30, 15, 30 * s), _u(0, 40, 30 * s)]
		var nn := Vector3(0, 0, s)
		K.plate(k, "hull", tri, 0.04, Color(0.55, 0.42, 0.15), nn)
		K.beam(k, "steel", tri[0], tri[1], 0.06, 0.06, Color(0.25, 0.25, 0.25), 0.004)
		K.beam(k, "steel", tri[1], tri[2], 0.05, 0.05, Color(0.25, 0.25, 0.25), 0.004)
		K.beam(k, "steel", tri[2], tri[0], 0.05, 0.05, Color(0.25, 0.25, 0.25), 0.004)
		var cc: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
		K.beam(k, "steel", cc - nn * 0.03, Vector3(0, cc.y, 19.5 * U * s), 0.06, 0.06, Color(0.28, 0.28, 0.28))
		K.beam(k, "steel", Vector3(0, 15 * U, 30 * U * s) - nn * 0.03, Vector3(0, 15 * U - 0.3, 20 * U * s), 0.05, 0.05, Color(0.28, 0.28, 0.28))
		k.push(PropKit.plane_xf(cc + nn * 0.025, Vector3(s, 0, 0), nn))
		PropKit.warning(k, 0.0, 0.0, 0.7, 0.0)
		ArchKit.smudge(k, rng, "hull", Color(0.55, 0.42, 0.15), K.RUST, 0.3, -0.2, 0.3, 0.2, 0.003, 0.6)
		k.pop()
	return {"fine": f, "fine_end": 50.0, "visibility_end": 600.0}


# ---------------------------------------------------------------------------------------------- COIN
## The robot complex's overhead lights (M4_01, 10 placed, 60 units up): one double-sided red (colour 1) octagon
## (+-30 / +-50 x, +-20 / +-40 z: 6.25 x 5 m) at the object's height (only its first 4 corners loaded until the v5
## loader fix, 2026-10-08: the earlier remake built that trapezoid). Remake: a suspended red light panel of that
## octagon: a steel housing ring, a red glowing underside (lens panels between ribs), a guard grid, suspension
## cables rising out of view and feed cables, dust on top.
static func coin(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.25)
	var f := K.fine_kit(k)
	var oc := []
	for p in [[30, 40], [50, 20], [50, -20], [30, -40], [-30, -40], [-50, -20], [-50, 20], [-30, 40]]:
		oc.append(_u(p[0], 0, p[1]))
	var housing := Color(0.22, 0.22, 0.24)
	var top := []
	for p in oc:
		top.append(p + Vector3(0, 0.16, 0))
	K.plate(k, "hull", top, 0.12, housing, Vector3.UP)
	# the red underside: a glowing lens over nearly the whole octagon, a little inset
	var lens := []
	for p in oc:
		lens.append((p as Vector3) * 0.94 + Vector3(0, 0.05, 0))
	K.plate(k, "glow", lens, 0.03, Color(0.62, 0.05, 0.03), Vector3.UP)
	# housing rim and ribs under the lens (the guard grid)
	for i in 8:
		K.beam(k, "steel", oc[i] + Vector3(0, 0.06, 0), oc[(i + 1) % 8] + Vector3(0, 0.06, 0), 0.08, 0.12, housing.darkened(0.2))
	for i in 7:
		var xx := lerpf(-46.0, 46.0, (i + 0.5) / 7.0)
		var hz := 40.0 - maxf(0.0, absf(xx) - 30.0) - 3.0
		K.rod(f, "steel", _u(xx, 0, -hz) + Vector3(0, 0.015, 0), _u(xx, 0, hz) + Vector3(0, 0.015, 0), 0.014, Color(0.2, 0.2, 0.2), 5)
	for zz in [-20.0, 0.0, 20.0]:
		K.rod(f, "steel", _u(-48, 0, zz) + Vector3(0, 0.012, 0), _u(48, 0, zz) + Vector3(0, 0.012, 0), 0.014, Color(0.2, 0.2, 0.2), 5)
	# suspension cables up out of view and feed cables
	for p in [oc[0], oc[2], oc[4], oc[6]]:
		var q: Vector3 = (p as Vector3) * 0.85
		K.rod(k, "steel", q + Vector3(0, 0.22, 0), q + Vector3(0, 7.0, 0), 0.012, Color(0.2, 0.2, 0.2), 4)
	K.cables(f, rng, Vector3(0, 0.22, 0), Vector3(0.3, 6.5, 0.2), 2, 0.3)
	k.push(PropKit.plane_xf(Vector3(0, 0.224, 0), Vector3.RIGHT, Vector3.UP))
	for i in 3:
		ArchKit.smudge(k, rng, "hull", housing, Color(0.5, 0.45, 0.35), rng.randf_range(-1.5, 1.5), rng.randf_range(-1.0, 1.0), 0.8, 1.0, 0.0, 0.6)
	k.pop()
	return {"fine": f, "fine_end": 40.0, "visibility_end": 300.0, "no_shadow": true,
		"extras": [_light("AlarmLight", Vector3(0, -0.3, 0), Color(1.0, 0.2, 0.1), 1.0, 8.0, 60.0)]}


# ---------------------------------------------------------------------------------------------- CUBE
## The toxic-gas cube of M2_00 (3 placed; a bump releases gas): the three LOWER faces of a cube standing on a
## corner (edges ~18 units from the corner near the origin, faces up to 23 units), open at the top. Remake: a
## thick-walled waste container of that shell, ribbed and hazard-marked, standing in a three-legged cradle, filled
## with glowing green sludge, crusted drips down the sides, corrosion.
static func cube(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.3)
	var f := K.fine_kit(k)
	var m := Model3D.load_model("CUBE.3D")
	var v := m.vertices
	var o := Vector3.ZERO
	var e1 := ((v[1] - v[0]) + (v[9] - v[8])) * 0.5 * U
	var e2 := ((v[3] - v[0]) + (v[5] - v[6])) * 0.5 * U
	var e3 := ((v[7] - v[6]) + (v[11] - v[8])) * 0.5 * U
	var top := o + e1 + e2 + e3
	var inside := o + (e1 + e2 + e3) * 0.5
	var shell := Color(0.32, 0.4, 0.38)
	var faces := [[e1, e2], [e2, e3], [e3, e1]]
	var t := 0.06
	for fc in faces:
		var a: Vector3 = fc[0]
		var b: Vector3 = fc[1]
		var q := [o, o + a, o + a + b, o + b]
		var n := _nout(q[0], q[1], q[2], inside)
		k.push_tint(shell)
		K.slab(k, "hull", q[0], q[1], q[2], q[3], t, true)
		k.pop_tint()
		# rim lip on the open edges, ribs, hazard trefoil-like marks (rings), drips
		K.beam(k, "steel", o + a + n * 0.01 - n * t * 0.5, o + a + b + n * 0.01 - n * t * 0.5, 0.08, 0.08, shell.darkened(0.3), 0.01)
		for j in 2:
			var tt := (j + 1) / 3.0
			K.beam(f, "steel", o + a * tt + n * 0.012, o + a * tt + b + n * 0.012, 0.04, 0.025, shell.darkened(0.2), 0.004)
		k.push(PropKit.plane_xf(o + (a + b) * 0.5 + n * 0.006, a.normalized(), n))
		PropKit.warning(k, 0.0, 0.0, 0.32, 0.0)
		for j in 4:
			ArchKit.streak(k, rng, "hull", shell, Color(0.35, 0.55, 0.1), rng.randf_range(-0.4, 0.4), 0.55, rng.randf_range(0.3, 0.7), 0.06, 0.002, 0.7)
		ArchKit.smudge(k, rng, "hull", shell, K.RUST, rng.randf_range(-0.3, 0.3), -0.3, 0.3, 0.2, 0.003, 0.6)
		k.pop()
	# sludge: a glowing surface inside, at 80 % of the depth
	var lvl := 0.82
	var sl := []
	for fc in faces:
		var a: Vector3 = fc[0]
		sl.append(o + (e1 + e2 + e3) * lvl * 0.5 + (a - (e1 + e2 + e3) / 3.0) * 0.55)
	k.push_tint(Color(0.35, 0.9, 0.2))
	k.tri_out("organic_glow", sl[0], sl[1], sl[2], o)
	k.pop_tint()
	# cradle: three short legs from the corner to the ground, a base ring
	for d in [e1, e2, e3]:
		var dir := Vector3((d as Vector3).x, 0, (d as Vector3).z).normalized()
		K.beam(k, "steel", o + (d as Vector3) * 0.25, dir * 0.55 + Vector3(0, 0.02, 0), 0.05, 0.05, Color(0.3, 0.28, 0.26), 0.004)
		K.box(k, "steel", dir * 0.55 + Vector3(0, 0.02, 0), Vector3(0.14, 0.04, 0.14), Color(0.25, 0.25, 0.25), 0.004)
	K.box(k, "steel", o + Vector3(0, 0.05, 0), Vector3(0.18, 0.1, 0.18), Color(0.25, 0.25, 0.25), 0.02)
	k.push(PropKit.plane_xf(Vector3(0, 0.005, 0), Vector3.RIGHT, Vector3.UP))
	ArchKit.smudge(k, rng, "matte", Color(0.6, 0.42, 0.37), Color(0.3, 0.45, 0.12), 0.1, 0.0, 0.6, 0.5, 0.0, 0.6)
	k.pop()
	return {"fine": f, "fine_end": 40.0, "visibility_end": 260.0}


# ---------------------------------------------------------------------------------------------- CLIKFLIC
## The fortress door sensors (M2_00, 8 placed in pairs at doorways, 10 units up): a black panel 12 x 8 units
## (double-sided) with six red lines (two chevrons and a V). Remake: a slim two-sided scanner panel: steel housing,
## dark screens with the red chevron segments lit, a sensor eye, conduit up the wall, scuffs.
static func clikflic(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.25)
	var f := K.fine_kit(k)
	K.box(k, "hull", _u(0, 4, 0), Vector3(12 * U + 0.06, 8 * U + 0.06, 0.06), Color(0.25, 0.27, 0.27), 0.01)
	var segs := [[[5, 4], [3, 1]], [[3, 7], [5, 4]], [[0, 5], [3, 7]], [[-3, 7], [0, 5]], [[-3, 1], [-5, 4]], [[-5, 4], [-3, 7]]]
	for s: float in [-1.0, 1.0]:
		var z := 0.031 * s
		K.box(k, "grimy_glass", Vector3(0, 4 * U, z), Vector3(12 * U - 0.02, 8 * U - 0.02, 0.004), Color(0.05, 0.05, 0.06), 0.0)
		for sg in segs:
			var a := _u(sg[0][0], sg[0][1], 0) + Vector3(0, 0, z * 1.15)
			var b := _u(sg[1][0], sg[1][1], 0) + Vector3(0, 0, z * 1.15)
			K.beam(k, "glow", a, b, 0.018, 0.004, Color(1.0, 0.12, 0.08), 0.0)
		K.box(f, "glow_blink", _u(5, 7, 0) + Vector3(0, 0, z * 1.2), Vector3(0.015, 0.015, 0.006), Color(1.0, 0.6, 0.1), 0.0)
		k.push(PropKit.plane_xf(Vector3(0, 0.02, z * 1.05), Vector3(-s, 0, 0), Vector3(0, 0, s)))
		PropKit.scratches(f, rng, 0, 0.1, 0.5, 0.1, 4, 0.0)
		k.pop()
	K.box(k, "steel", _u(0, 8, 0) + Vector3(0, 0.05, 0), Vector3(0.12, 0.05, 0.08), Color(0.2, 0.2, 0.2))
	K.lamp(k, _u(0, 8, 0) + Vector3(0, 0.05, -0.05), Vector3(0, -0.2, -1), 0.02, Color(0.4, 1.0, 0.5), "glow_blink")
	ArchKit.conduit(f, [_u(0, 8, 0) + Vector3(0, 0.08, 0), _u(0, 8, 0) + Vector3(0, 1.0, 0)], 0.015)
	return {"fine": f, "fine_end": 30.0, "visibility_end": 120.0, "lods": false, "no_shadow": true}


# ---------------------------------------------------------------------------------------------- CLIPRIS
## The beacon board of M1_00 / M4_00: a flat sign 26 x 18 units: a top bar (colour 14, +-13 -> +-10 at 15..18), a
## bottom bar (12, at 0..4) and a down-pointing triangle (5, 12) / (0, 7) between. Remake: a free-standing steel
## board on two posts: lit light bars, a blinking triangle lamp, a mesh back panel, bolts, grime, sand at the feet.
static func clipris(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.3)
	var f := K.fine_kit(k)
	var frame := Color(0.3, 0.29, 0.32)
	for s: float in [-1.0, 1.0]:
		K.box_mm(k, "steel", _u(13 * s, 0, 0) + Vector3(-0.035, 0, 0.0), _u(13 * s, 18, 0) + Vector3(0.035, 0.08, 0.08), frame, 0.008)
		K.box(k, "concrete", _u(13 * s, 0, 0) + Vector3(0, 0.05, 0.04), Vector3(0.2, 0.1, 0.25), Color(0.42, 0.4, 0.37), 0.01)
	K.box_mm(k, "grimy", _u(-12.5, 4, 0) + Vector3(0, 0, 0.03), _u(12.5, 15, 0) + Vector3(0, 0, 0.05), Color(0.14, 0.14, 0.15), 0.004)
	# the bars (trapezoids of the original) as lit panels in steel frames
	var top := [_u(13, 18, 0), _u(-13, 18, 0), _u(-10, 15, 0), _u(10, 15, 0)]
	var bot := [_u(10, 4, 0), _u(-10, 4, 0), _u(-13, 0.5, 0), _u(13, 0.5, 0)]
	K.plate(k, "glow_soft", top, 0.03, Color(0.85, 0.82, 0.95), Vector3.FORWARD)
	K.plate(k, "glow_soft", bot, 0.03, Color(0.75, 0.68, 0.9), Vector3.FORWARD)
	K.beam(k, "steel", _u(-13, 18, 0) + Vector3(0, 0.02, 0), _u(13, 18, 0) + Vector3(0, 0.02, 0), 0.05, 0.06, frame, 0.004)
	K.beam(k, "steel", _u(-13, 0.5, 0) + Vector3(0, -0.02, 0), _u(13, 0.5, 0) + Vector3(0, -0.02, 0), 0.05, 0.06, frame, 0.004)
	K.plate(k, "glow_blink", [_u(5, 12, 0) + Vector3(0, 0, -0.01), _u(-5, 12, 0) + Vector3(0, 0, -0.01), _u(0, 7, 0) + Vector3(0, 0, -0.01)], 0.02, Color(1.0, 0.45, 0.12), Vector3.FORWARD)
	K.beam(f, "steel", _u(5, 12, 0) + Vector3(0, 0, -0.02), _u(-5, 12, 0) + Vector3(0, 0, -0.02), 0.02, 0.02, Color(0.15, 0.15, 0.15))
	K.beam(f, "steel", _u(-5, 12, 0) + Vector3(0, 0, -0.02), _u(0, 7, 0) + Vector3(0, 0, -0.02), 0.02, 0.02, Color(0.15, 0.15, 0.15))
	K.beam(f, "steel", _u(0, 7, 0) + Vector3(0, 0, -0.02), _u(5, 12, 0) + Vector3(0, 0, -0.02), 0.02, 0.02, Color(0.15, 0.15, 0.15))
	K.face(k, _u(12.5, 4, 0) + Vector3(0, 0, 0.025), Vector3.LEFT, Vector3.FORWARD)
	K.weather(k, rng, "grimy", Color(0.14, 0.14, 0.15), 25 * U, 11 * U, {"ground": false, "streaks": 2, "smudges": 2, "scratches": 4})
	k.pop()
	K.bolts(f, _u(-12, 15, 0) + Vector3(0, 0.08, -0.02), _u(12, 15, 0) + Vector3(0, 0.08, -0.02), 6)
	K.cables(f, rng, _u(13, 3, 0) + Vector3(0.05, 0, 0.06), _u(16, 0, 4), 2, 0.05)
	for s: float in [-1.0, 1.0]:
		K.drift(k, rng, _u(13 * s, 0, 0) + Vector3(-0.3, 0, 0.18), _u(13 * s, 0, 0) + Vector3(0.3, 0, 0.18), Vector3.BACK, 1, 0.3, 0.1)
	return {"fine": f, "fine_end": 35.0, "visibility_end": 200.0}


## Pushes a face frame on the edge p -> q (normal n) whose Y runs upwards: origin p and X towards q, or the
## reverse when that frame would hang down.
static func _push_up(k: MeshKit, p: Vector3, q: Vector3, n: Vector3) -> void:
	if n.cross(q - p).y >= 0.0:
		k.push(PropKit.plane_xf(p, q - p, n))
	else:
		k.push(PropKit.plane_xf(q, p - q, n))
