extends RefCounted
## Props, pickups and machines: supply dispensers, terminals, scanners, ammunition, keycards, tanks, mines, the
## flying craft, a fixed laser turret, ground markings. Detail pass 2026-10-03 (art direction "gritty and dirty"):
## worn, battle-used imperial kit: chipped and patched paint, grime, soot, oil and rust run-off, dusty screens and
## glass, stencils, cables, status lights; muted colours, low specular (materials "hull", "grimy", "soot",
## "grimy_glass", "screen_worn*", "glow_blink"; parts in prop_kit.gd). Every model keeps the original's origin,
## axes, scale and footprint (the root is still the blockout = collision); pickups stay readable at a glance.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const Mats := preload("res://scripts/art/materials.gd")
const ArtBuilder := preload("res://scripts/art/art_builder.gd")

const MODELS := {
	"DISTRIBU": "distribu",
	"BORNE": "borne",
	"RADHUMAN": "radhuman",
	"RADHUM01": "radhum01",
	"OXYGENE": "oxygene",
	"CARTE": "carte",
	"BADGE": "badge",
	"MUNITION": "munition",
	"GRENADE": "grenade",
	"MINE": "mine",
	"VOLANT": "volant",
	"FLECHE": "fleche",
	"LAZFIX": "lazfix",
	"ETOURDIS": "etourdis",
}


## A small extra mesh (a part shown / hidden at runtime) saved as art/meshes/<file>, in a MeshInstance3D.
static func _extra_mesh(k: MeshKit, file: String, node_name: String, vis_end: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = ArtBuilder.save_mesh(k.commit(Mats.all(), false), file)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = vis_end
	mi.visibility_range_end_margin = 4.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	return mi


## Cheap status light (no shadow, fades out with distance).
static func _status_light(pos: Vector3, col: Color, energy := 0.5, rng_ := 1.8) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = "StatusLight"
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng_
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 24.0
	l.distance_fade_length = 8.0
	return l


# =====================================================================================================
# DISTRIBU: supply dispenser (1.25 m square, 0.75 m pedestal; the original's EGA 9 / 10 sloped faces) with the
# hovering holo frame (EGA 6) at 1.62 m. Heavy skid base, battered panels, a delivery bay with a hazard flap,
# keypad, a scuffed supply screen and a backlit function sign: oxygen (blue "O2") or recharge (yellow bolt),
# chosen per dispenser at runtime (prop_dispenser.gd), plus a small status light in that colour.
static func _distribu_front(k: MeshKit) -> void:
	# the front face's frame (-Z slope): X runs along the face (reads left to right), Y up the slope, Z out
	k.push(Parts.wall_xf(Vector3(0.6, 0.08, -0.6), Vector3(-0.6, 0.08, -0.6), Vector3(0.44, 0.75, -0.44)) * Transform3D(Basis.IDENTITY, Vector3(0.07, 0, 0.05)))


static func _distribu_sign(k: MeshKit, oxygen: bool) -> void:
	var P := PropKit
	var col := Color(0.35, 0.7, 1.0) if oxygen else Color(1.0, 0.78, 0.25)
	_distribu_front(k)
	# supply screen (gauge layout) in the bezel left of the keypad
	k.panel("screen_o2" if oxygen else "screen_charge", Vector3(0.24, 0.355, 0.016), Vector3(0.26, 0, 0), Vector3(0, 0.15, 0))
	# backlit sign plate at the top of the slope: dark plate, glowing pictogram
	k.push_tint(Color(0.06, 0.06, 0.07))
	k.box("grimy", Vector3(0.53, 0.6, 0.012), Vector3(0.3, 0.11, 0.016), 0.004)
	k.pop_tint()
	k.push_tint(col)
	if oxygen:
		P.ring(k, "glow_soft", 0.495, 0.6, 0.021, 0.033, 0.024, 14)
		P.digits(k, "2", 0.56, 0.588, 0.04, col, 0.024, "glow_soft")
	else:
		P.bolt_icon(k, "glow_soft", 0.53, 0.6, 0.085, 0.024)
		P.stripes(k, 0.4, 0.552, 0.07, 0.015, 0.024, Color(1.0, 0.8, 0.2), Color(0.05, 0.05, 0.05), 0.02)
		P.stripes(k, 0.59, 0.552, 0.07, 0.015, 0.024, Color(1.0, 0.8, 0.2), Color(0.05, 0.05, 0.05), 0.02)
	k.pop_tint()
	# coloured lip around the delivery bay
	k.push_tint(col * 0.8)
	for e in [[0.33, 0.255, 0.73, 0.265], [0.33, 0.095, 0.34, 0.265], [0.72, 0.095, 0.73, 0.265]]:
		P.flat(k, "glow_soft", e[0], e[1], e[2], e[3], 0.016)
	k.pop_tint()
	k.pop()
	# coded band painted round the pedestal's corner posts (blue = oxygen, yellow / black = power)
	for i in 4:
		var a := Vector3(0.53, 0.3, -0.53).rotated(Vector3.UP, i * PI / 2)
		k.push_tint((Color(0.25, 0.45, 0.7) if oxygen else Color(0.75, 0.6, 0.15)).darkened(0.1))
		k.box("grimy", a * Vector3(1.0, 1.0, 1.0) + Vector3(0, 0, 0), Vector3(0.075, 0.06, 0.075))
		k.pop_tint()


static func distribu(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var P := PropKit
	var blue := P.mute(Parts.ega(9).lerp(Color(0.45, 0.5, 0.58), 0.45), 0.5).darkened(0.12)
	var green := P.mute(Parts.ega(10).lerp(Color(0.5, 0.55, 0.45), 0.45), 0.5).darkened(0.12)
	var b := [Vector3(-0.6, 0, -0.6), Vector3(0.6, 0, -0.6), Vector3(0.6, 0, 0.6), Vector3(-0.6, 0, 0.6)]
	var t := [Vector3(-0.44, 0.75, -0.44), Vector3(0.44, 0.75, -0.44), Vector3(0.44, 0.75, 0.44), Vector3(-0.44, 0.75, 0.44)]
	# skid base: steel frame, fork channels, anchor bolts
	k.push_tint(P.GUNMETAL.darkened(0.1))
	k.box("grimy", Vector3(0, 0.04, 0), Vector3(1.28, 0.08, 1.28), 0.015)
	k.pop_tint()
	k.push_tint(Color(0.04, 0.04, 0.04))
	for s in [-1.0, 1.0]:
		k.box("rubber", Vector3(s * 0.3, 0.035, -0.641), Vector3(0.22, 0.045, 0.004))
		k.box("rubber", Vector3(s * 0.3, 0.035, 0.641), Vector3(0.22, 0.045, 0.004))
	k.pop_tint()
	for i in 4:
		var c := Vector3(0.6, 0.0, 0.6).rotated(Vector3.UP, i * PI / 2)
		k.push_tint(Parts.STEEL.darkened(0.35))
		k.box("steel", c * 1.02 + Vector3(0, 0.03, 0), Vector3(0.1, 0.06, 0.1))
		k.cyl("steel", c * 1.02 + Vector3(0, 0.06, 0), 0.02, 0.02, 0.03, 6)
		k.pop_tint()
	# pedestal: four battered panels (EGA 9 / 10), corner posts
	for i in 4:
		var j := (i + 1) % 4
		k.push_tint(blue if i % 2 == 1 else green)
		Parts.slab(k, "hull", b[i] + Vector3(0, 0.08, 0), b[j] + Vector3(0, 0.08, 0), t[j], t[i], 0.05)
		k.pop_tint()
		k.push_tint(P.GUNMETAL)
		k.beam("grimy", (b[i] as Vector3) * 0.98 + Vector3(0, 0.08, 0), (t[i] as Vector3) * 0.98 + Vector3(0, 0.0, 0), 0.05, 0.05, 0.01)
		k.pop_tint()
	# top cap with bolts
	k.push_tint(P.GUNMETAL.darkened(0.05))
	k.box("grimy", Vector3(0, 0.78, 0), Vector3(0.95, 0.06, 0.95), 0.015)
	k.pop_tint()
	P.bolt_row(k, Vector3(-0.44, 0.815, -0.44), Vector3(0.44, 0.815, -0.44), 6)
	P.bolt_row(k, Vector3(-0.44, 0.815, 0.44), Vector3(0.44, 0.815, 0.44), 6)

	# front (-Z): delivery bay with a hazard flap, keypad, screen bezel, LEDs, card slot, wear
	_distribu_front(k)
	k.push_tint(Color(0.03, 0.03, 0.03))
	k.box("rubber", Vector3(0.53, 0.175, -0.01), Vector3(0.38, 0.15, 0.03))
	k.pop_tint()
	k.push_tint(P.GUNMETAL.darkened(0.2))
	k.box("steel", Vector3(0.53, 0.115, 0.0), Vector3(0.36, 0.02, 0.04))   # tray lip
	k.pop_tint()
	k.push(Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0.53, 0.25, 0.012)))
	k.push_tint(P.GUNMETAL)
	k.box("grimy", Vector3(0, -0.035, 0.0), Vector3(0.38, 0.07, 0.012), 0.003)
	k.pop_tint()
	P.stripes(k, -0.19, -0.065, 0.38, 0.05, 0.007)
	k.pop()
	k.push_tint(P.GUNMETAL)
	k.box("grimy", Vector3(0.37, 0.43, 0.006), Vector3(0.3, 0.19, 0.012), 0.004)
	k.pop_tint()
	P.keypad(k, 0.72, 0.43, 3, 4, 0.04, rng)
	P.led(k, 0.84, 0.48, Color(0.2, 1.0, 0.3), 0.015, 0.0, "glow_blink")
	P.led(k, 0.84, 0.44, Color(1.0, 0.25, 0.1), 0.015)
	P.led(k, 0.84, 0.40, Color(1.0, 0.7, 0.2), 0.015)
	k.push_tint(Color(0.04, 0.04, 0.04))
	P.flat(k, "rubber", 0.67, 0.315, 0.78, 0.325, 0.006)   # card slot
	k.pop_tint()
	P.streak(k, 0.7, 0.3, 0.05, 0.18, P.OIL, 0.004)
	P.patch(k, 0.12, 0.2, 0.1, 0.14, blue.darkened(0.2), 0.0, "grimy", 2)
	k.pop()
	# sides (+-X): louvred vents, warning plate, conduit down into the base
	for s in [-1.0, 1.0]:
		var sx := Parts.wall_xf(Vector3(s * 0.6, 0.08, s * 0.6), Vector3(s * 0.6, 0.08, -s * 0.6), Vector3(s * 0.44, 0.75, s * 0.44))
		k.push(sx * Transform3D(Basis.IDENTITY, Vector3(0.07, 0, 0.05)))
		P.grille(k, 0.53, 0.3, 0.42, 0.18)
		P.warning(k, 0.53, 0.53, 0.09)
		P.streak(k, 0.4, 0.2, 0.08, 0.14, Color(0.2, 0.12, 0.06), 0.003)
		k.pop()
		k.push_tint(P.GUNMETAL.darkened(0.15))
		k.tube("steel", [Vector3(s * 0.5, 0.5, 0.2), Vector3(s * 0.6, 0.45, 0.2), Vector3(s * 0.66, 0.2, 0.2), Vector3(s * 0.66, 0.085, 0.2)], [0.022, 0.022, 0.022, 0.022], 6, false)
		k.box("grimy", Vector3(s * 0.66, 0.1, 0.2), Vector3(0.07, 0.04, 0.07))
		k.pop_tint()
	# back (+Z): service hatch with seam, hinges, padlock, stencilled number
	var bx := Parts.wall_xf(Vector3(-0.6, 0.08, 0.6), Vector3(0.6, 0.08, 0.6), Vector3(-0.44, 0.75, 0.44))
	k.push(bx * Transform3D(Basis.IDENTITY, Vector3(0.07, 0, 0.05)))
	k.push_tint(Color(0.04, 0.04, 0.04))
	for e in [[0.3, 0.12, 0.76, 0.13], [0.3, 0.5, 0.76, 0.51], [0.3, 0.12, 0.31, 0.51], [0.75, 0.12, 0.76, 0.51]]:
		P.flat(k, "grimy", e[0], e[1], e[2], e[3], 0.003)
	k.pop_tint()
	k.push_tint(P.GUNMETAL)
	for y in [0.2, 0.42]:
		k.box("steel", Vector3(0.3, y, 0.01), Vector3(0.025, 0.05, 0.02))
	k.box("steel", Vector3(0.72, 0.31, 0.012), Vector3(0.04, 0.05, 0.02))
	k.pop_tint()
	P.digits(k, "202", 0.53, 0.6, 0.06)
	P.streak(k, 0.82, 0.45, 0.06, 0.25, Color(0.3, 0.22, 0.15), 0.003)
	k.pop()
	# holo emitter: housing, grimy lens, struts; the hovering frame of the original (EGA 6) as worn light bars
	k.push_tint(P.GUNMETAL.darkened(0.1))
	k.cyl("grimy", Vector3(0, 0.81, 0), 0.2, 0.16, 0.07, 14)
	k.cyl("steel", Vector3(0, 0.88, 0), 0.15, 0.13, 0.02, 14)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.55, 0.18))
	k.disc("glow", Vector3(0, 0.902, 0), 0.1, 14, true)
	k.pop_tint()
	for i in 4:
		var a := Vector3(0.18, 0.81, 0).rotated(Vector3.UP, i * PI / 2 + PI / 4)
		k.push_tint(Color(0.04, 0.04, 0.04))
		P.cable(k, a + Vector3(0, 0.03, 0), a * Vector3(2.0, 1, 2.0) + Vector3(0, 0.0, 0), 0.008, 0.02)
		k.pop_tint()
	var s2 := 0.44
	k.push_tint(Color(1.0, 0.58, 0.2))
	for i in 4:
		var a := Vector3(-s2, 1.62, -s2).rotated(Vector3.UP, i * PI / 2)
		var c := Vector3(-s2, 1.62, -s2).rotated(Vector3.UP, (i + 1) * PI / 2)
		k.rod("glow_soft", a, c, 0.011, 4)
		k.rod("glow_soft", a + Vector3(0, -0.07, 0), c + Vector3(0, -0.07, 0), 0.005, 4)
	k.pop_tint()
	k.push_tint(Color(0.45, 0.26, 0.09))
	for i in 4:
		var a := Vector3(-s2, 1.55, -s2).rotated(Vector3.UP, i * PI / 2)
		k.rod("glow_soft", Vector3(0, 0.91, 0), a, 0.004, 3)
	k.pop_tint()
	# function signs (shown per dispenser by prop_dispenser.gd) + the status light
	var ko := MeshKit.new()
	_distribu_sign(ko, true)
	var kc := MeshKit.new()
	_distribu_sign(kc, false)
	var light := _status_light(Vector3(0, 0.5, -0.85), Color(0.35, 0.7, 1.0), 0.45, 1.6)
	return {"visibility_end": 150.0, "script": "res://scripts/art/prop_dispenser.gd",
		"detail_extras": [_extra_mesh(ko, "distribu_o2.res", "Oxygen", 70.0), _extra_mesh(kc, "distribu_charge.res", "Charge", 70.0), light]}


# =====================================================================================================
# BORNE: info terminal, a wedge (0.62 m, 1 m tall) with its tip at +X: angled faces -Z (EGA 8) and +Z (EGA 1),
# the flat back / console face at -X (EGA 12), sloped head (EGA 6). The console face carries the main screen,
# keypad, card reader and a handset on a coiled cable; the angled faces a side screen and service vents; cables
# run from the plinth into the ground; a grimy amber beacon dome on the head; a soft screen light.
static func borne(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var P := PropKit
	var face_m := P.mute(Parts.ega(8), 0.25)
	var face_p := P.mute(Parts.ega(1).lerp(Color(0.3, 0.33, 0.4), 0.4), 0.35)
	var back := P.mute(Parts.ega(12).lerp(Color(0.55, 0.32, 0.27), 0.4), 0.4)
	var top := P.mute(Parts.ega(6).lerp(Color(0.42, 0.33, 0.24), 0.35), 0.35)
	# plinth (concrete, chipped) with anchor bolts
	k.push_tint(Parts.CONCRETE.darkened(0.25))
	k.prism("concrete", [Vector2(-0.38, -0.38), Vector2(0.4, 0.0), Vector2(-0.38, 0.38)], 0.0, 0.08, true)
	k.pop_tint()
	P.bolt_row(k, Vector3(-0.33, 0.085, -0.3), Vector3(-0.33, 0.085, 0.3), 3, 0.02)
	# body: the original's triangular prism (0.08 .. 0.69 m) and its EGA 6 head band (0.69 .. 1.0 m), flat top
	var ctr := Vector3(-0.1, 0.5, 0.0)
	var corners := [Vector2(-0.31, -0.31), Vector2(0.31, 0.0), Vector2(-0.31, 0.31)]
	var face_cols := [face_m, face_p, back]
	for i in 3:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 3]
		k.push_tint(face_cols[i])
		k.tri_out("hull", Vector3(a.x, 0.08, a.y), Vector3(b.x, 0.08, b.y), Vector3(b.x, 0.69, b.y), ctr, 0.0)
		k.tri_out("hull", Vector3(a.x, 0.08, a.y), Vector3(b.x, 0.69, b.y), Vector3(a.x, 0.69, a.y), ctr, 0.0)
		k.pop_tint()
		k.push_tint(top)
		k.tri_out("grimy", Vector3(a.x, 0.69, a.y), Vector3(b.x, 0.69, b.y), Vector3(b.x, 1.0, b.y), ctr, 0.0)
		k.tri_out("grimy", Vector3(a.x, 0.69, a.y), Vector3(b.x, 1.0, b.y), Vector3(a.x, 1.0, a.y), ctr, 0.0)
		k.pop_tint()
	k.push_tint(top.darkened(0.1))
	k.tri("grimy", Vector3(-0.31, 1.0, -0.31), Vector3(-0.31, 1.0, 0.31), Vector3(0.31, 1.0, 0.0))
	k.pop_tint()
	# edge trims: the three vertical edges, the joint between body and head, the top rim
	k.push_tint(P.GUNMETAL)
	for i in 3:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 3]
		k.beam("grimy", Vector3(a.x, 0.08, a.y), Vector3(a.x, 1.0, a.y), 0.045, 0.045, 0.012)
		k.beam("grimy", Vector3(a.x, 0.69, a.y), Vector3(b.x, 0.69, b.y), 0.03, 0.03, 0.008)
		k.beam("grimy", Vector3(a.x, 1.0, a.y), Vector3(b.x, 1.0, b.y), 0.03, 0.03, 0.008)
	k.pop_tint()
	# console face (-X; seen from -X, right is +Z)
	k.push(PropKit.plane_xf(Vector3(-0.31, 0.0, 0.0), Vector3(0, 0, 1), Vector3(-1, 0, 0)))
	P.screen(k, "screen_worn", 0.0, 0.52, 0.36, 0.2)
	P.keypad(k, -0.06, 0.29, 4, 3, 0.042, rng)
	k.push_tint(P.GUNMETAL.darkened(0.1))
	k.box("grimy", Vector3(0.17, 0.3, 0.02), Vector3(0.09, 0.16, 0.04), 0.006)   # card reader
	k.pop_tint()
	k.push_tint(Color(0.03, 0.03, 0.03))
	P.flat(k, "rubber", 0.135, 0.355, 0.205, 0.363, 0.041)
	k.pop_tint()
	P.led(k, 0.17, 0.25, Color(0.2, 1.0, 0.3), 0.012, 0.04, "glow_blink")
	# handset in its cradle + coiled cable down to the plinth
	k.push_tint(Color(0.12, 0.12, 0.12))
	k.box("grimy", Vector3(-0.235, 0.3, 0.03), Vector3(0.05, 0.2, 0.05), 0.012)
	k.box("plastic", Vector3(-0.235, 0.3, 0.065), Vector3(0.045, 0.24, 0.035), 0.012)
	var coil := []
	var rad := []
	for i in 13:
		var tt := float(i) / 12.0
		coil.append(Vector3(-0.235 + cos(tt * TAU * 3.0) * 0.015, 0.18 - tt * 0.1, 0.06 + sin(tt * TAU * 3.0) * 0.015))
		rad.append(0.006)
	k.tube("rubber", coil, rad, 5, false)
	k.pop_tint()
	# head band: backlit info strip and the stencilled terminal number
	k.push_tint(Color(0.05, 0.05, 0.05))
	k.box("grimy", Vector3(0.0, 0.79, 0.008), Vector3(0.4, 0.07, 0.016), 0.004)
	k.pop_tint()
	k.push_tint(Color(0.55, 0.85, 1.0))
	P.flat(k, "glow_soft", -0.18, 0.775, 0.06, 0.805, 0.0175)
	k.pop_tint()
	P.digits(k, "357", 0.0, 0.92, 0.05)
	P.streak(k, 0.12, 0.2, 0.06, 0.12, P.OIL, 0.004)
	P.patch(k, 0.1, 0.13, 0.16, 0.08, back.darkened(0.25), 0.0, "grimy", 4)
	k.pop()
	# angled faces: side screen (+Z face), service vents and a warning plate (-Z face)
	for s in [-1.0, 1.0]:
		var a := Vector3(0.31, 0.08, 0.0)
		var bb := Vector3(-0.31, 0.08, s * 0.31)
		var n := Vector3(0.31, 0, s * 0.62).normalized()
		var xdir := (a - bb) if s > 0 else (bb - a)
		k.push(PropKit.plane_xf((a + bb) * 0.5, xdir, n))
		if s > 0:
			P.screen(k, "screen_worn_amber", 0.0, 0.45, 0.24, 0.16)
			P.led(k, 0.16, 0.28, Color(1.0, 0.6, 0.2), 0.012)
		else:
			P.grille(k, 0.0, 0.3, 0.3, 0.2)
			P.warning(k, 0.0, 0.55, 0.1)
		P.streak(k, -0.1 * s, 0.2, 0.08, 0.15, Color(0.2, 0.12, 0.06), 0.003)
		k.pop()
	# cables from the base into the ground
	for zz in [-0.18, 0.15]:
		P.cable(k, Vector3(-0.29, 0.12, zz), Vector3(-0.55, 0.0, zz * 1.4), 0.018, 0.05)
	# beacon on the head: grimy amber dome + glow core
	k.push_tint(P.GUNMETAL)
	k.cyl("steel", Vector3(-0.15, 1.0, 0.0), 0.055, 0.055, 0.04, 10)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.7, 0.3))
	k.sphere("glow_blink", Vector3(-0.15, 1.06, 0.0), Vector3.ONE * 0.022, 3, 6)
	k.pop_tint()
	k.sphere("grimy_glass", Vector3(-0.15, 1.055, 0.0), Vector3(0.045, 0.04, 0.045), 4, 10)
	var light := _status_light(Vector3(-0.75, 0.6, 0.0), Color(0.6, 1.0, 0.75), 0.12, 1.3)
	return {"visibility_end": 120.0, "detail_extras": [light]}


# =====================================================================================================
# RADHUMAN / RADHUM01: portable life-sign scanner: a ruggedised case (EGA 9 top, 12 / 15 sides) with rubber
# bumpers, a radar-sweep screen, knobs and switches, a folding diamond antenna (EGA 6) and a sensor ring.
static func _scanner(k: MeshKit, rng: RandomNumberGenerator, mast: float) -> void:
	var P := PropKit
	var top := P.mute(Parts.ega(9).lerp(Color(0.5, 0.55, 0.65), 0.35), 0.35)
	var red := P.mute(Parts.ega(12).lerp(Color(0.6, 0.3, 0.25), 0.3), 0.35)
	var white := P.mute(Parts.ega(15).lerp(Color(0.7, 0.7, 0.68), 0.4), 0.3)
	k.push_tint(Color(0.1, 0.1, 0.1))
	k.box("rubber", Vector3(0, 0.07, 0), Vector3(0.8, 0.06, 1.04), 0.02)
	k.pop_tint()
	var b := [Vector3(-0.38, 0.1, -0.5), Vector3(0.38, 0.1, -0.5), Vector3(0.38, 0.1, 0.5), Vector3(-0.38, 0.1, 0.5)]
	var t := [Vector3(-0.31, 0.31, -0.38), Vector3(0.31, 0.31, -0.38), Vector3(0.31, 0.31, 0.38), Vector3(-0.31, 0.31, 0.38)]
	var cols := [white, red, white, red]
	for i in 4:
		var j := (i + 1) % 4
		k.push_tint(cols[i])
		Parts.slab(k, "grimy", b[i], b[j], t[j], t[i], 0.03)
		k.pop_tint()
	# rubber corner bumpers
	k.push_tint(Color(0.07, 0.07, 0.07))
	for i in 4:
		k.beam("rubber", (b[i] as Vector3) * Vector3(1.02, 1, 1.02), (t[i] as Vector3) * Vector3(1.02, 1, 1.02) + Vector3(0, 0.015, 0), 0.06, 0.06, 0.015)
	k.pop_tint()
	k.push_tint(top)
	k.box("grimy", Vector3(0, 0.32, 0), Vector3(0.62, 0.03, 0.76), 0.01)
	k.pop_tint()
	# carry handles, latches, stencils on the long sides
	for s in [-1.0, 1.0]:
		k.push_tint(P.GUNMETAL)
		k.tube("steel", [Vector3(s * 0.39, 0.16, -0.15), Vector3(s * 0.45, 0.19, -0.1), Vector3(s * 0.45, 0.19, 0.1), Vector3(s * 0.39, 0.16, 0.15)], [0.015, 0.015, 0.015, 0.015], 6, false)
		for zz in [-0.3, 0.3]:
			k.box("steel", Vector3(s * 0.36, 0.25, zz), Vector3(0.03, 0.05, 0.05))
		k.pop_tint()
		var nrm := Vector3(s * 0.21, 0.07, 0).normalized()
		k.push(PropKit.plane_xf(Vector3(s * 0.345, 0.2, 0.0), Vector3(0, 0, -s), nrm))
		P.digits(k, "75" + str(3 + int(s > 0)), 0.0, 0.0, 0.05)
		P.streak(k, 0.2, 0.02, 0.05, 0.08, P.OIL, 0.004)
		k.pop()
	# radar screen in a bezel, knobs, toggle switches, LEDs on top
	k.push(PropKit.plane_xf(Vector3(0, 0.335, 0.08), Vector3(1, 0, 0), Vector3.UP))
	P.screen(k, "screen_radar", 0.0, 0.0, 0.34, 0.26)
	k.pop()
	for i in 4:
		k.push_tint(Color(0.85, 0.65, 0.2) if i == 0 else Color(0.18, 0.18, 0.18))
		k.cyl("plastic", Vector3(-0.15 + i * 0.1, 0.335, -0.2), 0.022, 0.02, 0.025, 8)
		k.pop_tint()
	k.push_tint(Parts.STEEL)
	for i in 3:
		k.push(Transform3D(Basis(Vector3.RIGHT, 0.4 if i % 2 else -0.4), Vector3(0.18 + i * 0.045, 0.34, -0.29)))
		k.box("steel", Vector3(0, 0.02, 0), Vector3(0.008, 0.04, 0.008))
		k.pop()
	k.pop_tint()
	k.push(PropKit.plane_xf(Vector3(0, 0.335, -0.29), Vector3(1, 0, 0), Vector3.UP))
	P.led(k, -0.22, 0.0, Color(0.2, 1.0, 0.3), 0.014, 0.0, "glow_blink")
	P.led(k, -0.17, 0.0, Color(1.0, 0.3, 0.1), 0.014)
	k.pop()
	# mast, sensor ring (in Z) and diamond antenna (in X/Y), cable to the case
	k.push_tint(Parts.STEEL.darkened(0.2))
	k.cyl("steel", Vector3(0, 0.33, 0.3), 0.03, 0.025, mast, 8)
	k.pop_tint()
	var c := Vector3(0, 0.33 + mast * 0.45 + 0.1, 0.3)
	var ant := P.mute(Parts.ega(6).lerp(Color(0.7, 0.55, 0.3), 0.3), 0.3)
	k.push_tint(ant)
	var d := [c + Vector3(0, 0.32, 0), c + Vector3(0.25, 0.06, 0), c + Vector3(0, -0.12, 0), c + Vector3(-0.25, 0.06, 0)]
	for i in 4:
		k.rod("steel", d[i], d[(i + 1) % 4], 0.012, 5)
	k.pop_tint()
	k.push(Transform3D(Basis.IDENTITY, c + Vector3(0, -0.06, 0)))
	k.push_tint(Color(0.2, 0.2, 0.22))
	k.lathe("grimy", [Vector2(0.24, -0.015), Vector2(0.26, 0.0), Vector2(0.24, 0.015)], 24, true)
	k.pop_tint()
	k.pop()
	P.cable(k, Vector3(0.05, 0.34, 0.33), Vector3(0.12, 0.34, 0.1), 0.007, 0.03)
	k.push_tint(Color(0.3, 1.0, 0.5))
	k.sphere("glow_blink", d[0] + Vector3(0, 0.02, 0), Vector3.ONE * 0.022, 3, 8)
	k.pop_tint()


static func radhuman(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	_scanner(k, rng, 0.18)
	return {"visibility_end": 100.0}


static func radhum01(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	_scanner(k, rng, 0.3)
	return {"visibility_end": 100.0}


# =====================================================================================================
# OXYGENE: oxygen reserve (0.62 m), a battered blue sphere tank (EGA 1/2/3/4) in a protective cage: white "O2"
# band (readable at a glance), valve with a red handwheel, pressure gauge under grimy glass, dents and scuffs.
static func oxygene(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var P := PropKit
	var c := Vector3(0, 0.3, 0)
	k.push_tint(P.mute(Parts.ega(1).lerp(Color(0.25, 0.38, 0.6), 0.45), 0.2))
	k.sphere("grimy", c, Vector3(0.25, 0.24, 0.25), 10, 16)
	k.pop_tint()
	# weld seam band + label band ("O2" on both sides, white)
	k.push_tint(P.mute(Parts.ega(3).lerp(Color(0.3, 0.5, 0.5), 0.3), 0.3))
	k.cyl("grimy", c + Vector3(0, -0.02, 0), 0.255, 0.255, 0.04, 20)
	k.pop_tint()
	k.push_tint(P.STENCIL)
	k.cyl("grimy", c + Vector3(0, 0.06, 0), 0.252, 0.246, 0.07, 20, false)
	k.pop_tint()
	for a in [0.0, PI]:
		k.push(Transform3D(Basis(Vector3.UP, a), c + Vector3(0, 0.095, 0)) * PropKit.plane_xf(Vector3(0, 0, -0.253), Vector3.LEFT, Vector3.FORWARD))
		k.push_tint(Color(0.12, 0.2, 0.35))
		P.ring(k, "grimy", -0.025, 0.0, 0.016, 0.026, 0.004, 12)
		k.pop_tint()
		P.digits(k, "2", 0.02, -0.01, 0.026, Color(0.12, 0.2, 0.35), 0.004)
		k.pop()
	# valve head with a red handwheel, outlet pipe stub
	k.push_tint(Parts.STEEL.darkened(0.2))
	k.cyl("steel", c + Vector3(0, 0.22, 0), 0.05, 0.05, 0.06, 10)
	k.cyl("steel", c + Vector3(0, 0.28, 0), 0.03, 0.03, 0.03, 8)
	k.rod("steel", c + Vector3(0, 0.25, 0), c + Vector3(0.1, 0.25, 0), 0.015, 6)
	k.pop_tint()
	k.push_tint(P.mute(Parts.ega(4).lerp(Color(0.6, 0.2, 0.15), 0.2), 0.2))
	k.push(Transform3D(Basis.IDENTITY, c + Vector3(0, 0.31, 0)))
	k.lathe("grimy", [Vector2(0.06, -0.01), Vector2(0.065, 0.0), Vector2(0.06, 0.01)], 12, true)
	k.pop()
	for i in 3:
		k.rod("grimy", c + Vector3(0, 0.31, 0), c + Vector3(0, 0.31, 0) + Vector3(0.06, 0, 0).rotated(Vector3.UP, i * TAU / 3), 0.006, 4)
	k.pop_tint()
	# pressure gauge: bezel + grimy glass + needle hint
	k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2 + 0.6), c + Vector3(0, 0.18, -0.16)))
	k.push_tint(Parts.STEEL.darkened(0.25))
	k.cyl("steel", Vector3.ZERO, 0.045, 0.045, 0.018, 12)
	k.pop_tint()
	k.push_tint(Color(0.85, 0.83, 0.75))
	k.disc("plastic", Vector3(0, 0.019, 0), 0.037, 12, true)
	k.pop_tint()
	k.push_tint(Color(0.7, 0.1, 0.05))
	k.box("grimy", Vector3(0.01, 0.0205, 0.004), Vector3(0.028, 0.002, 0.004))
	k.pop_tint()
	k.pop()
	# cage: 4 hoops (EGA 2) + base ring + feet
	k.push_tint(P.mute(Parts.ega(2).lerp(Color(0.3, 0.4, 0.3), 0.3), 0.35))
	for i in 4:
		var a := i * PI / 4
		var pts := []
		var rad := []
		for j in 13:
			var tt := PI * j / 12.0
			pts.append(c + Vector3(cos(a) * sin(tt), -cos(tt), sin(a) * sin(tt)) * 0.285)
			rad.append(0.01)
		k.tube("grimy", pts, rad, 6, false)
	k.pop_tint()
	k.push_tint(P.GUNMETAL)
	k.cyl("grimy", Vector3(0, 0.0, 0), 0.2, 0.18, 0.04, 16)
	for i in 4:
		k.box("grimy", Vector3(0.17, 0.015, 0).rotated(Vector3.UP, i * PI / 2 + PI / 4), Vector3(0.07, 0.03, 0.05))
	k.pop_tint()
	# scuffs / grime on the tank
	k.push(Transform3D(Basis(Vector3.UP, 2.1), c) * PropKit.plane_xf(Vector3(0, -0.06, -0.24), Vector3.LEFT, Vector3(0, -0.25, -1.0)))
	P.streak(k, 0.0, 0.03, 0.06, 0.1, Color(0.25, 0.2, 0.15), 0.006)
	k.pop()
	return {"visibility_end": 90.0}


# =====================================================================================================
# CARTE: key / data card (0.38 x 0.56 m standing plaque): EGA 8 faces, 6 / 4 edges: contact pads, a magnetic
# stripe, a glowing data line and a hologram chip, worn corners, a dusty stand.
static func carte(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var P := PropKit
	k.push_tint(P.mute(Parts.ega(8).lerp(Color(0.22, 0.22, 0.24), 0.3), 0.2))
	k.box("grimy", Vector3(0, 0.3, 0), Vector3(0.34, 0.5, 0.05), 0.02)
	k.pop_tint()
	k.push_tint(P.mute(Parts.ega(4).lerp(Color(0.6, 0.2, 0.15), 0.2), 0.2))
	k.box("grimy", Vector3(0, 0.51, 0), Vector3(0.345, 0.08, 0.055), 0.015)
	k.pop_tint()
	for s in [-1.0, 1.0]:
		k.push(PropKit.plane_xf(Vector3(0, 0, s * 0.025), Vector3(s, 0, 0), Vector3(0, 0, s)))
		# gold contact pads
		k.push_tint(Color(0.75, 0.6, 0.3))
		for i in 6:
			P.flat(k, "steel", -0.13 + i * 0.045, 0.06, -0.1 + i * 0.045, 0.14, 0.003)
		k.pop_tint()
		# magnetic stripe, data line, chip
		k.push_tint(Color(0.05, 0.05, 0.05))
		P.flat(k, "grimy", -0.17, 0.4, 0.17, 0.44, 0.003)
		k.pop_tint()
		k.push_tint(Color(0.2, 0.7, 1.0))
		P.flat(k, "glow_soft", -0.13, 0.32, 0.13, 0.333, 0.004)
		P.flat(k, "glow_soft", -0.13, 0.355, 0.0, 0.363, 0.004)
		k.pop_tint()
		k.push_tint(P.mute(Parts.ega(1).lerp(Color(0.3, 0.4, 0.7), 0.3), 0.2))
		k.box("chitin", Vector3(0.09, 0.22, 0.004), Vector3(0.08, 0.06, 0.004), 0.002)
		k.pop_tint()
		P.digits(k, "863", -0.06, 0.24, 0.035, P.STENCIL, 0.003)
		P.streak(k, 0.12, 0.3, 0.04, 0.12, P.DIRT, 0.0035)
		k.pop()
	k.push_tint(P.GUNMETAL)
	k.box("grimy", Vector3(0, 0.02, 0), Vector3(0.3, 0.04, 0.12), 0.01)
	k.pop_tint()
	return {"visibility_end": 80.0}


# =====================================================================================================
# BADGE: exit badge / ID emblem (0.62 m wide): a faceted medallion (EGA 13 / 8) on a mount (6 / 5): engraved
# rings, rivets, a lit gem, scratched.
static func badge(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var P := PropKit
	k.push_tint(P.mute(Parts.ega(6).lerp(Color(0.45, 0.33, 0.2), 0.3), 0.3))
	k.box("grimy", Vector3(0, 0.03, -0.12), Vector3(0.6, 0.06, 0.24), 0.02)
	k.pop_tint()
	P.bolt_row(k, Vector3(-0.26, 0.065, -0.2), Vector3(0.26, 0.065, -0.2), 4)
	k.push(Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0, 0.28, -0.12)))
	k.push_tint(P.mute(Parts.ega(5).lerp(Color(0.5, 0.3, 0.5), 0.3), 0.25))
	k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	k.cyl("steel", Vector3(0, -0.02, 0), 0.22, 0.22, 0.04, 6)
	k.pop()
	k.pop_tint()
	k.push_tint(P.mute(Parts.ega(13).lerp(Color(0.8, 0.5, 0.75), 0.3), 0.25))
	k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, -0.02)))
	k.lathe("chitin", [Vector2(0.18, 0.0), Vector2(0.14, 0.03), Vector2(0.0, 0.045)], 6, false)
	k.pop()
	k.pop_tint()
	# engraved rings and rivets on the rim (front = -Z)
	k.push(PropKit.plane_xf(Vector3(0, 0, -0.02), Vector3.LEFT, Vector3.FORWARD))
	k.push_tint(Color(0.15, 0.1, 0.14))
	P.ring(k, "grimy", 0.0, 0.0, 0.185, 0.19, 0.0035, 6)
	k.pop_tint()
	k.pop()
	for i in 6:
		var a := i * TAU / 6 + PI / 6
		k.push_tint(Parts.STEEL.darkened(0.2))
		k.box("steel", Vector3(cos(a) * 0.2, sin(a) * 0.2, -0.042), Vector3(0.014, 0.014, 0.006))
		k.pop_tint()
	k.push_tint(Parts.ega(14))
	k.box("glow_soft", Vector3(0, 0, -0.068), Vector3(0.05, 0.05, 0.01))
	k.pop_tint()
	k.pop()
	return {"visibility_end": 80.0}


# =====================================================================================================
# MUNITION: ammunition case (0.5 x 0.25 x 0.31 m): chipped olive drab (EGA 3 / 4 / 1 / 2), stencilled lot number
# and a yellow band, latches, hinges, rope grab handles, a dented corner, dust.
static func munition(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var P := PropKit
	var drab := P.mute(Parts.ega(2).lerp(Color(0.33, 0.35, 0.25), 0.6), 0.25)
	k.push_tint(drab)
	k.box("grimy", Vector3(0, 0.1, -0.035), Vector3(0.48, 0.2, 0.29), 0.02)
	k.pop_tint()
	k.push_tint(drab.darkened(0.15))
	k.box("grimy", Vector3(0, 0.215, -0.035), Vector3(0.5, 0.04, 0.31), 0.012)
	k.pop_tint()
	# ribs on the long sides
	k.push_tint(drab.darkened(0.08))
	for x in [-0.16, 0.0, 0.16]:
		for s in [-1.0, 1.0]:
			k.box("grimy", Vector3(x, 0.1, -0.035 + s * 0.147), Vector3(0.02, 0.17, 0.008))
	k.pop_tint()
	k.push_tint(P.GUNMETAL)
	k.tube("steel", [Vector3(-0.08, 0.235, -0.035), Vector3(-0.07, 0.26, -0.035), Vector3(0.07, 0.26, -0.035), Vector3(0.08, 0.235, -0.035)], [0.01, 0.01, 0.01, 0.01], 6, false)
	for s in [-1.0, 1.0]:
		k.box("steel", Vector3(s * 0.18, 0.18, -0.188), Vector3(0.04, 0.06, 0.012), 0.004)
		k.box("steel", Vector3(s * 0.15, 0.2, 0.118), Vector3(0.05, 0.03, 0.01))   # hinges
	k.pop_tint()
	# rope handles on the ends
	for s in [-1.0, 1.0]:
		k.push_tint(Color(0.35, 0.3, 0.22))
		k.tube("cloth", [Vector3(s * 0.24, 0.15, -0.1), Vector3(s * 0.27, 0.12, -0.07), Vector3(s * 0.27, 0.12, 0.0), Vector3(s * 0.24, 0.15, 0.03)], [0.009, 0.009, 0.009, 0.009], 5, false)
		k.pop_tint()
	# stencils: band, lot number, a warning mark (front -Z and back)
	for s in [-1.0, 1.0]:
		k.push(PropKit.plane_xf(Vector3(0, 0, -0.035 + s * 0.1555), Vector3(s, 0, 0), Vector3(0, 0, s)))
		k.push_tint(P.mute(Parts.ega(14), 0.3))
		P.flat(k, "grimy", -0.15, 0.085, 0.15, 0.115, 0.004)
		k.pop_tint()
		P.digits(k, "798", -0.06, 0.155, 0.04)
		k.push_tint(P.mute(Parts.ega(4), 0.2))
		P.flat(k, "grimy", -0.21, 0.04, -0.17, 0.16, 0.004)
		k.pop_tint()
		P.streak(k, 0.12, 0.17, 0.05, 0.1, P.DIRT, 0.0045)
		k.pop()
	return {"visibility_end": 70.0}


# =====================================================================================================
# GRENADE: gas/frag grenade on a transport cradle (EGA 8 body, 12 / 14 bands, 5 / 6 cradle): ribbed body,
# pin and ring, spoon lever, a stencil band, scuffed cradle.
static func grenade(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var P := PropKit
	k.push_tint(P.mute(Parts.ega(6).lerp(Color(0.45, 0.35, 0.25), 0.3), 0.3))
	for s in [-1.0, 1.0]:
		k.beam("grimy", Vector3(s * 0.2, 0.0, -0.22), Vector3(s * 0.2, 0.0, 0.22), 0.04, 0.03, 0.005)
		k.beam("grimy", Vector3(s * 0.2, 0.0, 0.0), Vector3(s * 0.1, 0.16, 0.0), 0.03, 0.03, 0.005)
		k.beam("grimy", Vector3(s * 0.2, 0.0, -0.18), Vector3(s * 0.12, 0.12, -0.08), 0.02, 0.02)
	k.pop_tint()
	var c := Vector3(0, 0.28, 0)
	k.push_tint(P.mute(Parts.ega(8).lerp(Color(0.3, 0.33, 0.28), 0.35), 0.15))
	k.push(Transform3D(Basis.IDENTITY, c + Vector3(0, -0.14, 0)))
	var prof := [Vector2(0.0, 0.0), Vector2(0.1, 0.01), Vector2(0.13, 0.06)]
	for i in 6:   # ribbed segments
		var y := 0.07 + i * 0.035
		prof.append(Vector2(0.14, y))
		prof.append(Vector2(0.132, y + 0.017))
	prof.append_array([Vector2(0.12, 0.27), Vector2(0.06, 0.3), Vector2(0.0, 0.31)])
	k.lathe("grimy", prof, 16, false)
	k.pop()
	k.pop_tint()
	k.push_tint(P.mute(Parts.ega(12).lerp(Color(0.7, 0.3, 0.25), 0.3), 0.25))
	k.cyl("grimy", c + Vector3(0, -0.04, 0), 0.143, 0.143, 0.03, 16, false)
	k.pop_tint()
	k.push_tint(P.mute(Parts.ega(14), 0.3))
	k.cyl("grimy", c + Vector3(0, 0.04, 0), 0.142, 0.142, 0.025, 16, false)
	k.pop_tint()
	k.push_tint(Parts.STEEL.darkened(0.15))
	k.cyl("steel", c + Vector3(0, 0.16, 0), 0.04, 0.035, 0.07, 10)
	k.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), c + Vector3(0.05, 0.19, 0)))
	k.lathe("steel", [Vector2(0.035, -0.005), Vector2(0.04, 0.0), Vector2(0.035, 0.005)], 12, true)
	k.pop()
	k.beam("steel", c + Vector3(-0.03, 0.2, -0.03), c + Vector3(-0.07, 0.02, -0.12), 0.02, 0.008)
	k.pop_tint()
	k.push(Transform3D(Basis(Vector3.UP, 0.6), c) * PropKit.plane_xf(Vector3(0, -0.005, -0.1435), Vector3.LEFT, Vector3.FORWARD))
	P.digits(k, "950", 0.0, 0.0, 0.03, Color(0.1, 0.1, 0.1), 0.0)
	k.pop()
	return {"visibility_end": 70.0}


# =====================================================================================================
# MINE: pressure mine (1 m): a low disc (EGA 3 / 2 skirt, 1 top) with a crown of trigger prongs (EGA 6): rusty,
# dusty, a hazard ring, a blinking arming light.
static func mine(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var P := PropKit
	k.push_tint(P.mute(Parts.ega(3).lerp(Color(0.3, 0.35, 0.3), 0.5), 0.3))
	k.lathe("grimy", [Vector2(0.5, 0.0), Vector2(0.48, 0.1), Vector2(0.4, 0.2), Vector2(0.3, 0.26)], 20, false)
	k.pop_tint()
	k.push_tint(P.mute(Parts.ega(1).lerp(Color(0.2, 0.25, 0.35), 0.4), 0.3))
	k.cyl("grimy", Vector3(0, 0.26, 0), 0.3, 0.26, 0.06, 20)
	k.pop_tint()
	# hazard ring on the top
	k.push(PropKit.plane_xf(Vector3(0, 0.32, 0), Vector3.RIGHT, Vector3.UP))
	for i in 12:
		var a0 := TAU * i / 12
		var a1 := TAU * (i + 1) / 12
		k.push_tint(P.mute(Parts.HAZARD, 0.3) if i % 2 == 0 else Color(0.06, 0.06, 0.06))
		k.poly("grimy", [Vector3(cos(a0) * 0.16, sin(a0) * 0.16, 0.003), Vector3(cos(a0) * 0.24, sin(a0) * 0.24, 0.003),
			Vector3(cos(a1) * 0.24, sin(a1) * 0.24, 0.003), Vector3(cos(a1) * 0.16, sin(a1) * 0.16, 0.003)])
		k.pop_tint()
	k.pop()
	k.push_tint(P.GUNMETAL.darkened(0.2))
	for i in 12:
		var a := i * TAU / 12
		k.box("grimy", Vector3(cos(a) * 0.45, 0.07, sin(a) * 0.45), Vector3(0.05, 0.08, 0.05), 0.01)
	k.pop_tint()
	k.push_tint(Color(0.32, 0.16, 0.08))
	for i in 3:
		var a := rng.randf() * TAU
		k.push(PropKit.plane_xf(Vector3(cos(a) * 0.46, 0.12, sin(a) * 0.46), Vector3(-sin(a), 0, cos(a)), Vector3(cos(a), 0.4, sin(a))))
		P.streak(k, 0.0, 0.03, 0.05, 0.08, Color(0.32, 0.16, 0.08), 0.005)
		k.pop()
	k.pop_tint()
	# trigger crown
	k.push_tint(P.mute(Parts.ega(6).lerp(Color(0.7, 0.55, 0.3), 0.3), 0.3))
	for i in 5:
		var a := i * TAU / 5
		var base := Vector3(cos(a) * 0.12, 0.32, sin(a) * 0.12)
		var tip := Vector3(cos(a) * 0.2, 0.86, sin(a) * 0.2)
		k.rod("steel", base, tip, 0.012, 5, true, 0.006)
		k.push_tint(Color(1.0, 0.2, 0.1))
		k.sphere("glow", tip, Vector3.ONE * 0.015, 3, 6)
		k.pop_tint()
	k.cyl("steel", Vector3(0, 0.32, 0), 0.14, 0.12, 0.06, 12)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.15, 0.05))
	k.sphere("glow_blink", Vector3(0, 0.39, 0), Vector3.ONE * 0.025, 3, 8)
	k.pop_tint()
	return {"visibility_end": 70.0}


# =====================================================================================================
# VOLANT: the flying craft circling over the arrival compound (planet 1: 333 / 334 at 15.6 m, planet 2: two at
# 5.6 m). Built on the original silhouette: a faceted fuselage (flat belly, slab flanks up to a chine, a roof rising
# to a spine), a narrower overhanging nose carrying the canopy, and on each side a triangular pylon: the upper wing
# from the chine and a lower strut from the outrigger strake, meeting at the high wing tip. 4.3 x 3.9 m, belly at
# 0.625 m, outriggers 0.31 m. A battered light transport: patched, scorched, oil-stained, grimy amber canopy,
# engine nacelles on the outriggers, two main nozzles, lift-fan wells, a ventral ramp, chin guns.
# Lift engines below (2026-10-03): amber emitters in the fan wells and in a ventral nozzle under each of the four
# engines, additive jets + halos (Detail/Jets, "volant_lift") and a faint downward spot (LiftLight).
const _V_TOP := Vector3(0.316, 0.949, 0.0)     # top slope normal (x sign per side)
const _V_SIDE := Vector3(0.928, -0.373, 0.0)   # flank normal (x sign per side)


## Frame on a top slope (u 0 = chine .. 1 = spine), x along the hull so stencils read from that side.
static func _vtop_xf(s: float, u: float, z: float) -> Transform3D:
	return PropKit.plane_xf(Vector3(s * (0.938 - 0.938 * u), 0.938 + 0.312 * u, z), Vector3(0, 0, -s), Vector3(s * _V_TOP.x, _V_TOP.y, 0))


## Frame on a flank (v 0 = belly edge .. 1 = chine).
static func _vside_xf(s: float, v: float, z: float) -> Transform3D:
	return PropKit.plane_xf(Vector3(s * (0.812 + 0.126 * v), 0.625 + 0.313 * v, z), Vector3(0, 0, -s), Vector3(s * _V_SIDE.x, _V_SIDE.y, 0))


## Frame on the belly (facing down).
static func _vbelly_xf(x: float, z: float) -> Transform3D:
	return PropKit.plane_xf(Vector3(x, 0.625, z), Vector3.RIGHT, Vector3.DOWN)


## Triangular slab (wing panels): triangle a b c thickened by t about its plane.
static func _tri_slab(k: MeshKit, key: String, a: Vector3, b: Vector3, c: Vector3, t: float) -> void:
	var n := (b - a).cross(c - a).normalized() * t * 0.5
	Parts.hexa(k, key, [a - n, b - n, c - n, c - n, a + n, b + n, c + n, c + n], 0.0)


static func _quad_slab(k: MeshKit, key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> void:
	var n := (b - a).cross(d - a).normalized() * t * 0.5
	Parts.hexa(k, key, [a - n, b - n, c - n, d - n, a + n, b + n, c + n, d + n], 0.0)


## Seam outline of a hatch / door (dark grooves) in the plane frame, half sizes hw x hh.
static func _seam_box(k: MeshKit, hw: float, hh: float, z := 0.003, t := 0.012) -> void:
	k.push_tint(Color(0.04, 0.04, 0.04))
	for e in [[-hw, hh, hw, hh + t], [-hw, -hh - t, hw, -hh], [-hw - t, -hh, -hw, hh], [hw, -hh, hw + t, hh]]:
		PropKit.flat(k, "grimy", e[0], e[1], e[2], e[3], z)
	k.pop_tint()


## Lift thrusters (user request 2026-10-03: glowing engines below, in the FORMEC01 pods' hover-glow language):
## the emitter colour (amber, the pods' EMIT and the hull's existing nozzle / canopy amber), the jet / halo
## material (materials.gd "volant_lift", shaders/lift_jet.gdshader) and the faint downward light.
const _V_LIFT := Color(1.0, 0.6, 0.3)
const _V_LIGHT := Color(1.0, 0.56, 0.26)


## Ventral lift nozzle hanging from `top` (on the hull): a bolted collar / duct (duct_h x duct_r), a heat-stained
## bell pointing down (throat r0, exit r1, length l) with a bright emitter inside. Returns its jet entry.
static func _v_lift_nozzle(k: MeshKit, top: Vector3, duct_h: float, duct_r: float, r0: float, r1: float, l: float,
		jet_len: float, halo: float) -> Array:
	var base := top + Vector3(0, -duct_h, 0)
	k.push_tint(PropKit.GUNMETAL.darkened(0.15))
	k.cyl("grimy", base, duct_r * 0.92, duct_r, duct_h + 0.01, 12)
	k.cyl("steel", base + Vector3(0, duct_h * 0.45, 0), duct_r * 1.12, duct_r * 1.12, 0.012, 12)
	k.pop_tint()
	PropKit.nozzle(k, base, Vector3.DOWN, r0, r1, l, Color(1.0, 0.5, 0.2), 12)
	var e := base + Vector3(0, -l * 0.27, 0)
	k.push_tint(_V_LIFT)
	k.disc("formec_emitter", e, r0 * 0.86, 12, false)
	k.pop_tint()
	return [e, r0 * 0.8, r1 * 1.9, jet_len, halo]


## Additive lift jets (cones from the emitters downwards: an outer plume and a brighter narrow core) and halo
## cards just below each emitter; one surface, "volant_lift".
static func _volant_jets(jets: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 12
	for j_ in jets:
		var j: Array = j_
		var top: Vector3 = j[0]
		for layer in [[1.0, 1.0, 0.55], [0.5, 0.6, 1.0]]:   # [radius scale, length scale, brightness]
			var r0: float = j[1] * layer[0]
			var r1: float = j[2] * layer[0]
			var h: float = j[3] * layer[1]
			var col := Color(layer[2], layer[2], layer[2], 1.0)
			for i in segs:
				var a0 := TAU * i / segs
				var a1 := TAU * (i + 1) / segs
				var d0 := Vector3(cos(a0), 0, sin(a0))
				var d1 := Vector3(cos(a1), 0, sin(a1))
				var q := [top + d0 * r0, top + d1 * r0, top + d1 * r1 + Vector3(0, -h, 0), top + d0 * r1 + Vector3(0, -h, 0)]
				var uv := [Vector2(float(i) / segs, 0), Vector2(float(i + 1) / segs, 0), Vector2(float(i + 1) / segs, 1), Vector2(float(i) / segs, 1)]
				var nr := [d0, d1, d1, d0]
				for t in [[0, 1, 2], [0, 2, 3]]:
					for v in t:
						st.set_color(col)
						st.set_uv(uv[v])
						st.set_normal(nr[v])
						st.add_vertex(q[v])
		# halo card a little below the emitter (reads from below, where the cones are edge-on)
		var hr: float = j[4]
		var y := top.y - 0.03
		var corners := [Vector3(-hr, y, -hr) + Vector3(top.x, 0, top.z), Vector3(hr, y, -hr) + Vector3(top.x, 0, top.z),
			Vector3(hr, y, hr) + Vector3(top.x, 0, top.z), Vector3(-hr, y, hr) + Vector3(top.x, 0, top.z)]
		var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for t in [[0, 1, 2], [0, 2, 3]]:
			for v in t:
				st.set_color(Color(1, 1, 1, 0))
				st.set_uv(uvs[v])
				st.set_normal(Vector3.DOWN)
				st.add_vertex(corners[v])
	var m := st.commit()
	m.surface_set_material(0, Mats.get_mat("volant_lift"))
	return m


static func volant(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var P := PropKit
	var hull_top := P.mute(Parts.ega(1).lerp(Parts.ega(2), 0.35).lerp(Color(0.33, 0.35, 0.37), 0.35), 0.35)
	var flank := P.mute(Parts.ega(4).lerp(Color(0.4, 0.2, 0.15), 0.35), 0.35)
	var belly := P.mute(Parts.ega(2).lerp(Color(0.32, 0.32, 0.29), 0.55), 0.45)
	var rear := P.mute(Parts.ega(6).lerp(Color(0.3, 0.27, 0.23), 0.4), 0.4)
	var nose_c := P.mute(Parts.ega(8), 0.2)
	var wing_c := P.mute(Parts.ega(8).lerp(Color(0.42, 0.42, 0.4), 0.3), 0.25)
	var patch_cols := [hull_top.darkened(0.18), hull_top.lightened(0.1), P.mute(Parts.ega(3), 0.5), Color(0.36, 0.35, 0.32), flank.darkened(0.2)]

	# ---------------------------------------------------------------- fuselage (the original faces, exact)
	var v1 := Vector3(-0.938, 0.938, -0.188)
	var v2 := Vector3(0.0, 1.25, -0.188)
	var v3 := Vector3(0.0, 1.25, -0.5)
	var v4 := Vector3(-0.625, 0.938, -0.5)
	var v5 := Vector3(0.938, 0.938, -0.188)
	var v6 := Vector3(0.625, 0.938, -0.5)
	var v7 := Vector3(-0.5, 0.625, -0.5)
	var v8 := Vector3(-0.812, 0.625, -0.188)
	var v9 := Vector3(0.812, 0.625, -0.188)
	var v10 := Vector3(0.5, 0.625, -0.5)
	var v11 := Vector3(-0.938, 0.938, 2.25)
	var v12 := Vector3(0.0, 1.25, 1.312)
	var v13 := Vector3(0.938, 0.938, 2.25)
	var v14 := Vector3(-0.812, 0.625, 1.938)
	var v15 := Vector3(0.812, 0.625, 1.938)
	var bc := Vector3(0, 0.85, 0.9)
	var fc := Vector3(0, 0.85, -0.3)
	var n26 := Vector3(-0.625, 0.938, -0.5)
	var n27 := Vector3(0.625, 0.938, -0.5)
	var n28 := Vector3(0.0, 1.25, -0.5)
	var n29 := Vector3(0.0, 1.25, -1.125)
	var n30 := Vector3(0.5, 0.625, -1.25)
	var n31 := Vector3(-0.5, 0.625, -1.25)
	var n32 := Vector3(0.5, 0.625, -0.5)
	var n33 := Vector3(-0.5, 0.625, -0.5)
	var n34 := Vector3(-0.625, 0.938, -1.688)
	var n35 := Vector3(0.625, 0.938, -1.688)
	var nc := Vector3(0, 0.82, -1.0)
	var faces := [
		[[v1, v2, v3, v4], hull_top, fc], [[v2, v5, v6, v3], hull_top, fc], [[v1, v4, v7, v8], nose_c, fc],
		[[v5, v9, v10, v6], nose_c, fc], [[v10, v9, v8, v7], belly, fc],
		[[v1, v11, v12, v2], hull_top, bc], [[v2, v12, v13, v5], hull_top, bc], [[v12, v11, v13], hull_top.darkened(0.08), bc],
		[[v14, v15, v13, v11], rear, bc], [[v8, v9, v15, v14], belly, bc], [[v5, v13, v15, v9], flank, bc],
		[[v14, v11, v1, v8], flank, bc],
		[[n31, n34, n35, n30], nose_c, nc], [[n35, n27, n32, n30], nose_c, nc], [[n31, n33, n26, n34], nose_c, nc],
		[[n29, n34, n26, n28], hull_top, nc], [[n29, n35, n34], nose_c, nc], [[n29, n28, n27, n35], hull_top, nc],
		[[n30, n32, n33, n31], belly, nc],
	]
	for f in faces:
		var pts: Array = f[0]
		k.push_tint(f[1])
		k.tri_out("hull", pts[0], pts[1], pts[2], f[2], 0.0)
		if pts.size() == 4:
			k.tri_out("hull", pts[0], pts[2], pts[3], f[2], 0.0)
		k.pop_tint()
	# edge trims (bevelled: the shader chips their edges): chines, belly edges, nose edges, spine
	k.push_tint(P.GUNMETAL)
	for s in [-1.0, 1.0]:
		k.beam("grimy", Vector3(s * 0.938, 0.938, -0.188), Vector3(s * 0.938, 0.938, 2.25), 0.05, 0.035, 0.012)
		k.beam("grimy", Vector3(s * 0.812, 0.625, -0.188), Vector3(s * 0.812, 0.625, 1.938), 0.04, 0.03, 0.01)
		k.beam("grimy", Vector3(s * 0.625, 0.938, -0.5), Vector3(s * 0.625, 0.938, -1.688), 0.04, 0.03, 0.01)
		k.beam("grimy", Vector3(s * 0.5, 0.625, -0.5), Vector3(s * 0.5, 0.625, -1.25), 0.035, 0.03, 0.01)
		k.beam("grimy", Vector3(s * 0.938, 0.938, 2.25), Vector3(s * 0.812, 0.625, 1.938), 0.04, 0.03, 0.01)
		k.beam("grimy", Vector3(s * 0.5, 0.625, -1.25), Vector3(s * 0.625, 0.938, -1.688), 0.035, 0.03, 0.01)
	k.beam("grimy", Vector3(0, 1.25, -0.188), Vector3(0, 1.25, 1.312), 0.06, 0.04, 0.014)
	k.beam("grimy", Vector3(0, 1.25, 1.312), Vector3(0, 0.95, 2.22), 0.05, 0.035, 0.01)
	k.pop_tint()

	# ---------------------------------------------------------------- canopy (grimy amber glass, framed)
	var g := 0.012
	for s in [-1.0, 1.0]:
		var nrm := Vector3(s * 0.447, 0.894, 0.0)
		var a := Vector3(s * 0.08, 1.21, -0.56) + nrm * g
		var b := Vector3(s * 0.56, 0.97, -0.56) + nrm * g
		var c := Vector3(s * 0.56, 0.97, -1.56) + nrm * g
		var d := Vector3(s * 0.08, 1.21, -1.13) + nrm * g
		k.tri_out("grimy_glass", a, b, c, nc)
		k.tri_out("grimy_glass", a, c, d, nc)
		k.push_tint(P.GUNMETAL.darkened(0.1))
		k.beam("grimy", a + nrm * 0.008, b + nrm * 0.008, 0.035, 0.03, 0.008)
		k.beam("grimy", c + nrm * 0.008, d + nrm * 0.008, 0.035, 0.03, 0.008)
		k.beam("grimy", b + nrm * 0.008, c + nrm * 0.008, 0.035, 0.03, 0.008)
		k.beam("grimy", a.lerp(d, 0.5) + nrm * 0.008, b.lerp(c, 0.55) + nrm * 0.008, 0.03, 0.025, 0.006)
		k.pop_tint()
		P.bolt_row(k, Vector3(s * 0.585, 0.965, -0.6), Vector3(s * 0.585, 0.965, -1.5), 5, 0.014)
	# windscreen = the original's EGA 11 triangle (29, 35, 34), framed
	var wn := (n34 - n29).cross(n35 - n29).normalized()
	if wn.dot(n29 - nc) < 0.0:
		wn = -wn
	var w0 := n29.lerp((n34 + n35) * 0.5, 0.1) + wn * g
	var w1 := n34.lerp(n35, 0.08).lerp(n29, 0.08) + wn * g
	var w2 := n35.lerp(n34, 0.08).lerp(n29, 0.08) + wn * g
	k.tri_out("grimy_glass", w0, w1, w2, nc)
	k.push_tint(P.GUNMETAL.darkened(0.1))
	k.beam("grimy", w0, w1, 0.035, 0.03, 0.008)
	k.beam("grimy", w1, w2, 0.035, 0.03, 0.008)
	k.beam("grimy", w2, w0, 0.035, 0.03, 0.008)
	k.beam("grimy", Vector3(0, 1.262, -0.5), Vector3(0, 1.262, -1.14), 0.04, 0.03, 0.008)   # canopy spine
	k.pop_tint()

	# ---------------------------------------------------------------- top slopes: patches, vents, stencils
	for s in [-1.0, 1.0]:
		for i in 3:
			var z := rng.randf_range(0.05, 1.7)
			var u := rng.randf_range(0.25, 0.7)
			k.push(_vtop_xf(s, u, z))
			P.patch(k, 0.0, 0.0, rng.randf_range(0.18, 0.34), rng.randf_range(0.12, 0.24), patch_cols[rng.randi() % patch_cols.size()], 0.0, "grimy", 4)
			k.pop()
		# grime / exhaust-film blotches (darker, browner versions of the hull paint)
		for i in 4:
			k.push(_vtop_xf(s, rng.randf_range(0.15, 0.8), rng.randf_range(-0.1, 2.0)))
			P.scorch(k, 0.0, 0.0, rng.randf_range(0.12, 0.3), rng, hull_top.lerp(P.DIRT, 0.5).darkened(0.25), 0.002)
			k.pop()
		# engine-bay vent grille near the rear with a soot streak running aft (local -x = aft on both sides)
		k.push(_vtop_xf(s, 0.45, 1.5))
		P.grille(k, 0.0, 0.0, 0.3, 0.16, 0.0)
		k.push(Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3(-0.17, 0.0, 0.0)))
		P.streak(k, 0.0, 0.0, 0.16, 0.42, P.SOOT, 0.003)
		k.pop()
		k.pop()
		# non-slip walkway stripes along the spine
		k.push(_vtop_xf(s, 0.88, 0.6))
		P.stripes(k, -0.6, -0.025, 1.2, 0.05, 0.004, P.STENCIL_Y, Color(0.12, 0.12, 0.12), 0.08)
		k.pop()
	k.push(_vtop_xf(1.0, 0.45, 0.85))
	P.digits(k, "07", 0.0, 0.0, 0.2, P.STENCIL, 0.004)
	k.pop()
	k.push(_vtop_xf(-1.0, 0.45, 0.95))
	P.digits(k, "334", 0.0, 0.0, 0.15, P.STENCIL, 0.004)
	P.warning(k, 0.42, 0.0, 0.12)
	k.pop()
	# dorsal maintenance hatch on the spine behind the canopy
	k.push(PropKit.plane_xf(Vector3(0, 1.25, -0.05), Vector3.RIGHT, Vector3.UP))
	_seam_box(k, 0.2, 0.16, 0.021)
	k.push_tint(P.GUNMETAL.lightened(0.05))
	k.box("steel", Vector3(0, 0.0, 0.03), Vector3(0.12, 0.02, 0.015))
	k.pop_tint()
	k.pop()
	# whip + blade antennas, a sensor dome, red anti-collision beacon
	k.push_tint(Parts.STEEL.darkened(0.3))
	k.cyl("steel", Vector3(0, 1.265, 1.0), 0.03, 0.025, 0.04, 8)
	k.rod("steel", Vector3(0, 1.3, 1.0), Vector3(0, 1.85, 1.25), 0.006, 4, true, 0.003)
	k.pop_tint()
	k.push_tint(P.GUNMETAL)
	Parts.hexa(k, "grimy", [Vector3(-0.01, 1.27, 0.45), Vector3(0.01, 1.27, 0.45), Vector3(0.01, 1.27, 0.7), Vector3(-0.01, 1.27, 0.7),
		Vector3(-0.008, 1.45, 0.62), Vector3(0.008, 1.45, 0.62), Vector3(0.008, 1.45, 0.72), Vector3(-0.008, 1.45, 0.72)], 1.0)
	k.sphere("grimy", Vector3(0, 1.27, 0.2), Vector3(0.07, 0.04, 0.07), 4, 10)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.15, 0.08))
	k.sphere("glow_blink", Vector3(0, 1.29, 0.3), Vector3.ONE * 0.025, 3, 8)
	k.pop_tint()

	# ---------------------------------------------------------------- flanks: crew door, portholes, conduit, stains
	for s in [-1.0, 1.0]:
		var hw := 0.26
		var hh := 0.11
		k.push(_vside_xf(s, 0.5, 0.55 if s < 0 else 1.2))
		_seam_box(k, hw, hh)
		k.push_tint(P.GUNMETAL)
		k.box("steel", Vector3(hw * 0.6, 0, 0.012), Vector3(0.05, 0.025, 0.02))
		k.box("grimy", Vector3(-hw - 0.03, 0, 0.012), Vector3(0.025, hh * 2.2, 0.025))
		k.pop_tint()
		P.stripes(k, -hw, -hh - 0.045, hw * 2, 0.03, 0.004)
		P.streak(k, hw * 0.6, -0.02, 0.06, 0.16, P.OIL, 0.004)
		k.pop()
		for zz in [0.1, 0.32]:
			k.push(_vside_xf(s, 0.6, zz if s < 0 else zz + 1.1))
			k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
			k.push_tint(P.GUNMETAL)
			k.lathe("grimy", [Vector2(0.062, 0.0), Vector2(0.064, 0.012), Vector2(0.046, 0.016)], 12, false)
			k.pop_tint()
			k.disc("grimy_glass", Vector3(0, 0.01, 0), 0.047, 12, true)
			k.pop()
			k.pop()
		var c0 := Vector3(s * 0.93, 0.885, -0.1)
		var c1 := Vector3(s * 0.93, 0.885, 2.1)
		k.push_tint(P.GUNMETAL.darkened(0.15))
		k.rod("steel", c0, c1, 0.018, 6)
		for i in 6:
			k.box("grimy", c0.lerp(c1, (i + 0.5) / 6.0), Vector3(0.05, 0.05, 0.03))
		k.pop_tint()
		k.push(_vside_xf(s, 0.95, 1.7))
		P.streak(k, 0.0, 0.0, 0.1, 0.28, Color(0.22, 0.12, 0.07), 0.003)
		k.pop()
		k.push(_vside_xf(s, 0.55, 0.15 if s > 0 else 1.6))
		P.scorch(k, 0.0, 0.0, 0.11, rng)
		k.pop()

	# ---------------------------------------------------------------- belly (what the player mostly sees)
	var jets := []   # lift thrusters: [nozzle centre, top radius, bottom radius, length, halo radius] (_volant_jets)
	for fz in [0.15, 1.05]:
		var cfan := Vector3(0, 0.625, fz)
		k.push(Transform3D(Basis(Vector3.RIGHT, PI), cfan))   # local +Y = down
		k.push_tint(P.GUNMETAL)
		k.lathe("grimy", [Vector2(0.37, 0.0), Vector2(0.38, 0.012), Vector2(0.34, 0.022)], 20, false)
		k.pop_tint()
		k.pop()
		k.push_tint(Color(0.03, 0.03, 0.03))
		k.disc("rubber", cfan + Vector3(0, -0.003, 0), 0.34, 20, false)
		k.pop_tint()
		# lift emitter: a bright amber ring (the pods' formec_emitter look) around a dark fan hub
		k.push_tint(_V_LIFT)
		k.disc("formec_emitter", cfan + Vector3(0, -0.006, 0), 0.31, 20, false)
		k.pop_tint()
		k.push_tint(P.GUNMETAL.darkened(0.35))
		k.cyl("steel", cfan + Vector3(0, -0.03, 0), 0.055, 0.075, 0.024, 10)
		k.pop_tint()
		jets.append([cfan + Vector3(0, -0.02, 0), 0.29, 0.5, 2.0, 0.85])
		k.push_tint(P.GUNMETAL.darkened(0.2))
		for i in 7:
			var gx := -0.27 + i * 0.09
			var hl := sqrt(maxf(0.0, 0.34 * 0.34 - gx * gx))
			k.box("steel", cfan + Vector3(gx, -0.018, 0), Vector3(0.012, 0.02, hl * 2.0))
		k.box("steel", cfan + Vector3(0, -0.02, 0), Vector3(0.68, 0.02, 0.015))
		k.pop_tint()
		k.push(_vbelly_xf(0.0, fz + 0.4))
		P.streak(k, 0.0, 0.0, 0.5, 0.35, P.SOOT, 0.003)
		k.pop()
	# ventral ramp at the rear (closed): plate, hinge rod, hazard bands, a hydraulic leak
	k.push(_vbelly_xf(0.0, 1.62))
	k.push_tint(belly.darkened(0.12))
	k.box("grimy", Vector3(0, 0, 0.008), Vector3(0.9, 0.5, 0.016), 0.004)
	k.pop_tint()
	P.stripes(k, -0.45, 0.205, 0.9, 0.035, 0.0175)
	P.stripes(k, -0.45, -0.24, 0.9, 0.035, 0.0175)
	k.push_tint(P.GUNMETAL)
	k.rod("steel", Vector3(-0.47, 0.25, 0.012), Vector3(0.47, 0.25, 0.012), 0.016, 6)
	k.pop_tint()
	P.streak(k, 0.2, 0.2, 0.08, 0.35, P.OIL, 0.019)
	k.pop()
	# nose-gear doors (closed), landing lights, belly beacon
	k.push(_vbelly_xf(0.0, -0.85))
	_seam_box(k, 0.2, 0.25)
	P.flat(k, "grimy", -0.005, -0.25, 0.005, 0.25, 0.003)
	P.stripes(k, -0.2, -0.31, 0.4, 0.03, 0.004)
	P.led(k, -0.3, -0.25, Parts.WARM_LIGHT, 0.04)
	P.led(k, 0.3, -0.25, Parts.WARM_LIGHT, 0.04)
	k.pop()
	k.push_tint(Color(1.0, 0.15, 0.08))
	k.sphere("glow_blink", Vector3(0, 0.6, 0.6), Vector3.ONE * 0.025, 3, 8)
	k.pop_tint()
	for i in 4:
		k.push(_vbelly_xf(rng.randf_range(-0.55, 0.55), rng.randf_range(-0.1, 1.3)))
		P.patch(k, 0.0, 0.0, rng.randf_range(0.18, 0.3), rng.randf_range(0.14, 0.24), patch_cols[rng.randi() % patch_cols.size()], 0.0, "grimy", 4)
		k.pop()
	k.push(_vbelly_xf(-0.55, 0.62))
	P.digits(k, "07", 0.0, 0.0, 0.16, P.STENCIL, 0.004)
	k.pop()
	k.push(_vbelly_xf(0.5, 0.6))
	P.warning(k, 0.0, 0.0, 0.14)
	P.streak(k, 0.05, -0.1, 0.07, 0.4, P.OIL, 0.004)
	k.pop()
	# chin guns: twin barrels in a housing, scorched muzzles
	for s in [-1.0, 1.0]:
		k.push_tint(P.GUNMETAL.darkened(0.2))
		k.box("grimy", Vector3(s * 0.3, 0.585, -0.95), Vector3(0.1, 0.08, 0.3), 0.01)
		k.rod("steel", Vector3(s * 0.3, 0.58, -1.1), Vector3(s * 0.3, 0.58, -1.58), 0.024, 8)
		k.pop_tint()
		k.push_tint(Color(0.12, 0.1, 0.09))
		k.rod("soot", Vector3(s * 0.3, 0.58, -1.55), Vector3(s * 0.3, 0.58, -1.68), 0.032, 8)
		k.pop_tint()
	# nose front: sensor grille, headlights, a scorch
	k.push(PropKit.plane_xf((n31 + n34 + n35 + n30) * 0.25, Vector3.RIGHT, Vector3(0, -0.814, -0.581)))
	P.grille(k, 0.0, 0.02, 0.32, 0.12, 0.0)
	for s in [-1.0, 1.0]:
		k.push_tint(P.GUNMETAL)
		k.box("grimy", Vector3(s * 0.38, 0.0, 0.015), Vector3(0.14, 0.08, 0.03), 0.006)
		k.pop_tint()
		k.push_tint(Parts.WARM_LIGHT)
		k.box("glow", Vector3(s * 0.38, 0.0, 0.032), Vector3(0.11, 0.05, 0.004))
		k.pop_tint()
	P.scorch(k, 0.15, -0.1, 0.09, rng)
	k.pop()

	# belly greebles: ventral blade antennas, a sensor ball under the nose, hydraulic lines to the ramp, drain
	# valves, lifting eyes on the chines
	k.push_tint(P.GUNMETAL)
	for x in [-0.35, 0.35]:
		Parts.hexa(k, "grimy", [Vector3(x - 0.008, 0.62, 0.55), Vector3(x + 0.008, 0.62, 0.55), Vector3(x + 0.008, 0.62, 0.8), Vector3(x - 0.008, 0.62, 0.8),
			Vector3(x - 0.006, 0.5, 0.72), Vector3(x + 0.006, 0.5, 0.72), Vector3(x + 0.006, 0.5, 0.8), Vector3(x - 0.006, 0.5, 0.8)], 1.0)
	k.cyl("grimy", Vector3(0, 0.6, -0.42), 0.07, 0.07, 0.03, 10)
	k.pop_tint()
	k.push_tint(Color(0.08, 0.08, 0.09))
	k.sphere("grimy", Vector3(0, 0.56, -0.42), Vector3(0.065, 0.06, 0.065), 5, 10)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.2, 0.1))
	k.box("glow", Vector3(0, 0.545, -0.48), Vector3(0.03, 0.012, 0.01))
	k.pop_tint()
	for s in [-1.0, 1.0]:
		P.cable(k, Vector3(s * 0.38, 0.615, 1.15), Vector3(s * 0.45, 0.615, 1.85), 0.012, -0.004, P.GUNMETAL.darkened(0.3), 5)
		k.push_tint(Parts.STEEL.darkened(0.3))
		k.cyl("steel", Vector3(s * 0.62, 0.6, 0.4), 0.018, 0.018, 0.025, 6)
		k.pop_tint()
		for zz in [-0.05, 2.05]:
			k.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(s * 0.94, 0.985, zz)))
			k.push_tint(P.GUNMETAL.darkened(0.2))
			k.lathe("steel", [Vector2(0.03, -0.008), Vector2(0.036, 0.0), Vector2(0.03, 0.008)], 8, true)
			k.pop_tint()
			k.pop()
	# rivet rows along the chines and the wing roots
	for s in [-1.0, 1.0]:
		P.bolt_row(k, Vector3(s * 0.9, 0.95, -0.1), Vector3(s * 0.9, 0.95, 2.2), 18, 0.012)
		P.bolt_row(k, Vector3(s * 0.84, 0.6, -0.1), Vector3(s * 0.84, 0.6, 1.9), 14, 0.012)

	# ---------------------------------------------------------------- rear: main engines, heat staining, tail light
	k.push(PropKit.plane_xf(Vector3(0, 0.78, 2.094), Vector3.RIGHT, Vector3(0, -0.707, 0.707)))
	P.scorch(k, -0.42, 0.0, 0.2, rng)
	P.scorch(k, 0.42, 0.0, 0.2, rng)
	P.led(k, 0.0, 0.14, Color(1.0, 0.12, 0.08), 0.035)
	k.pop()
	for s in [-1.0, 1.0]:
		k.push_tint(P.GUNMETAL.darkened(0.1))
		k.rod("grimy", Vector3(s * 0.42, 0.78, 1.95), Vector3(s * 0.42, 0.78, 2.08), 0.15, 14)
		k.pop_tint()
		P.nozzle(k, Vector3(s * 0.42, 0.78, 2.07), Vector3.BACK, 0.1, 0.135, 0.2, Color(1.0, 0.5, 0.2), 14)
		# ventral lift nozzle under the main engine: a bleed duct from the engine pipe to a downward bell
		jets.append(_v_lift_nozzle(k, Vector3(s * 0.42, 0.635, 2.01), 0.075, 0.07, 0.06, 0.085, 0.06, 1.1, 0.32))
		k.push(PropKit.plane_xf(Vector3(s * 0.4, 1.0, 1.95), Vector3.RIGHT, Vector3(0, 0.949, 0.316)))
		P.streak(k, 0.0, 0.1, 0.2, 0.45, P.SOOT, 0.004)
		k.pop()

	# ---------------------------------------------------------------- side pylons: wing, strut, strake, nacelle
	for s in [-1.0, 1.0]:
		var tip := Vector3(2.125 if s > 0 else -2.188, 1.875, 0.875)
		var A := Vector3(s * 0.938, 0.938, 0.375)
		var B := Vector3(s * 0.938, 0.938, 1.688)
		var ox := 1.5 if s > 0 else -1.562
		var C := Vector3(ox, 0.312, 0.375)
		var D := Vector3(ox, 0.312, 1.312)
		# upper wing (armoured slab) with a leading-edge strip, faded band, a patch
		k.push_tint(wing_c)
		_tri_slab(k, "hull", A, B, tip, 0.06)
		k.pop_tint()
		k.push_tint(P.GUNMETAL.darkened(0.1))
		k.beam("grimy", A.lerp(tip, 0.03), tip.lerp(A, 0.05), 0.045, 0.045, 0.01)
		k.pop_tint()
		var wn2 := (B - A).cross(tip - A).normalized()
		if wn2.y < 0.0:
			wn2 = -wn2
		var wc := (A + B + tip) / 3.0
		k.push(PropKit.plane_xf(wc + wn2 * 0.03, Vector3(0, 0, -s), wn2))
		P.stripes(k, -0.2, -0.04, 0.4, 0.08, 0.004, flank.lightened(0.15), Color(0.1, 0.1, 0.1), 0.1)
		P.patch(k, 0.15, 0.18, 0.18, 0.12, patch_cols[(int(s) + 2) % patch_cols.size()], 0.0, "grimy", 4)
		k.pop()
		# lower strut panel
		k.push_tint(wing_c.darkened(0.15))
		_tri_slab(k, "hull", C + Vector3(0, 0.12, 0.05), D + Vector3(0, 0.12, -0.05), tip, 0.035)
		k.pop_tint()
		# outrigger strake (body edge -> outrigger)
		k.push_tint(belly.darkened(0.08))
		_quad_slab(k, "hull", Vector3(s * 0.812, 0.625, -0.188), Vector3(s * 0.812, 0.625, 1.938), Vector3(ox, 0.36, 1.312), Vector3(ox, 0.36, 0.375), 0.04)
		k.pop_tint()
		# wing-tip navigation light (red port / green starboard) + white strobe
		k.push_tint(P.GUNMETAL)
		k.sphere("grimy", tip + Vector3(0, -0.02, 0), Vector3(0.05, 0.035, 0.08), 4, 8)
		k.pop_tint()
		k.push_tint(Color(1.0, 0.15, 0.08) if s < 0 else Color(0.2, 1.0, 0.35))
		k.sphere("glow", tip + Vector3(s * 0.02, 0.0, -0.05), Vector3.ONE * 0.03, 3, 8)
		k.pop_tint()
		k.push_tint(Color(1.0, 0.95, 0.85))
		k.sphere("glow_blink", tip + Vector3(0, 0.0, 0.07), Vector3.ONE * 0.022, 3, 6)
		k.pop_tint()
		# engine nacelle on the outrigger: intake (dark, spinner, guard bars), cowling bands, exhaust
		var ny := 0.47
		var z0 := 0.12
		var z1 := 1.5
		k.push_tint(hull_top.darkened(0.05))
		k.rod("hull", Vector3(ox, ny, z0 + 0.06), Vector3(ox, ny, z1), 0.15, 14)
		k.pop_tint()
		k.push_tint(P.GUNMETAL)
		k.rod("grimy", Vector3(ox, ny, z0), Vector3(ox, ny, z0 + 0.08), 0.165, 14)
		for zb in [0.55, 1.0, 1.42]:
			k.rod("grimy", Vector3(ox, ny, zb), Vector3(ox, ny, zb + 0.04), 0.158, 14)
		k.pop_tint()
		k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(ox, ny, z0 - 0.002)))
		k.push_tint(Color(0.03, 0.03, 0.03))
		k.disc("rubber", Vector3.ZERO, 0.13, 14, true)
		k.pop_tint()
		k.push_tint(P.GUNMETAL.darkened(0.2))
		k.cyl("steel", Vector3.ZERO, 0.04, 0.02, 0.05, 8)
		k.box("steel", Vector3(0, 0.004, 0), Vector3(0.27, 0.008, 0.012))
		k.box("steel", Vector3(0, 0.004, 0), Vector3(0.012, 0.008, 0.27))
		k.pop_tint()
		k.pop()
		P.nozzle(k, Vector3(ox, ny, z1), Vector3.BACK, 0.1, 0.125, 0.18, Color(1.0, 0.5, 0.2), 12)
		# ventral lift nozzle on the nacelle's inner underside (clear of the skid)
		var lx: float = ox - s * 0.11
		jets.append(_v_lift_nozzle(k, Vector3(lx, 0.39, 0.85), 0.025, 0.055, 0.045, 0.06, 0.04, 0.95, 0.26))
		# skid / landing foot under the nacelle (the original's lowest edge, y 0.31)
		k.push_tint(P.GUNMETAL.darkened(0.25))
		k.box("grimy", Vector3(ox, 0.33, 0.85), Vector3(0.09, 0.04, 1.0), 0.01)
		for zz in [0.5, 1.2]:
			k.beam("grimy", Vector3(ox, 0.34, zz), Vector3(ox, 0.4, zz), 0.05, 0.05)
		k.pop_tint()
		k.push(PropKit.plane_xf(Vector3(ox + s * 0.15, ny, 0.8), Vector3(0, 0, -s), Vector3(s, 0, 0)))
		P.digits(k, "1" if s < 0 else "2", 0.0, 0.0, 0.1, P.STENCIL, 0.006)
		P.streak(k, 0.35, -0.03, 0.08, 0.12, P.OIL, 0.006)
		k.pop()

	# ---------------------------------------------------------------- lift jets + a faint downward light
	# Jets (child of Detail: FX tint reaches it through the shader's fx_tint, the FX outline skips it via the
	# "glow" meta, it fades with the craft); LiftLight (child of the root, hidden by the classic look): one
	# shadowless amber spot straight down, so the ground / roofs below get a soft pool that is brighter under the
	# low craft of planet 2 (5.6 m) than under planet 1's (15.6 m); fades out with distance.
	var jm := MeshInstance3D.new()
	jm.name = "Jets"
	jm.mesh = ArtBuilder.save_mesh(_volant_jets(jets), "volant_jets.res")
	jm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jm.visibility_range_end = 200.0
	jm.visibility_range_end_margin = 4.0
	jm.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	jm.set_meta("glow", true)
	var sl := SpotLight3D.new()
	sl.name = "LiftLight"
	sl.position = Vector3(0, 0.5, 0.75)
	sl.rotation = Vector3(-PI / 2, 0, 0)   # -Z (the spot axis) -> down
	sl.light_color = _V_LIGHT
	sl.light_energy = 10.0
	sl.light_specular = 0.15
	sl.spot_range = 24.0
	sl.spot_attenuation = 1.2
	sl.spot_angle = 42.0
	sl.spot_angle_attenuation = 1.6
	sl.shadow_enabled = false
	sl.distance_fade_enabled = true
	sl.distance_fade_begin = 90.0
	sl.distance_fade_length = 30.0
	return {"visibility_end": 260.0, "detail_extras": [jm], "extras": [sl]}


# =====================================================================================================
# FLECHE: painted guidance arrow on the ground (EGA 5), 5 m long, on a worn concrete apron: chipped faded paint,
# cracks, tyre / skid marks, inset guide lights (some dead), oil stains.
static func fleche(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var P := PropKit
	var mag := P.mute(Parts.ega(5).lerp(Color(0.55, 0.25, 0.5), 0.25), 0.3)
	k.push_tint(Parts.CONCRETE.darkened(0.28))
	k.box("concrete", Vector3(0, 0.005, 0.3), Vector3(3.6, 0.03, 5.5), 0.01)
	k.pop_tint()
	# expansion joints
	k.push_tint(Color(0.12, 0.11, 0.1))
	for z in [-1.0, 0.9, 2.3]:
		k.box("grimy", Vector3(0, 0.0205, z), Vector3(3.6, 0.002, 0.025))
	k.box("grimy", Vector3(0, 0.0205, 0.3), Vector3(0.025, 0.002, 5.5))
	k.pop_tint()
	# arrow paint, broken up by bare patches (concrete showing through)
	k.push_tint(mag)
	k.poly("grimy", [Vector3(0, 0.022, -2.19), Vector3(-1.56, 0.022, 0.0), Vector3(1.56, 0.022, 0.0)])
	k.poly("grimy", [Vector3(-0.44, 0.022, 0.0), Vector3(-0.44, 0.022, 2.81), Vector3(0.44, 0.022, 2.81), Vector3(0.44, 0.022, 0.0)])
	k.pop_tint()
	k.push(PropKit.plane_xf(Vector3(0, 0.0225, 0), Vector3.RIGHT, Vector3.UP))
	for i in 9:
		P.scorch(k, rng.randf_range(-0.9, 0.9), rng.randf_range(-2.5, 1.6), rng.randf_range(0.08, 0.22), rng, Parts.CONCRETE.darkened(0.3), 0.0015)
	# tyre / skid marks and oil
	for i in 2:   # pairs of faint tyre tracks
		var x := rng.randf_range(-1.2, 0.9)
		var y0 := rng.randf_range(-2.0, 0.5)
		var l := rng.randf_range(1.2, 2.0)
		k.push_tint(Parts.CONCRETE.darkened(0.5))
		for dx in [0.0, 0.42]:
			P.flat(k, "grimy", x + dx, y0, x + dx + 0.09, y0 + l, 0.002 + i * 0.0005)
		k.pop_tint()
	P.scorch(k, 0.6, 1.2, 0.3, rng, Color(0.17, 0.15, 0.13), 0.0025)
	k.pop()
	# inset guide lights along the shaft (one dead)
	for i in 5:
		k.push_tint(P.GUNMETAL)
		k.cyl("steel", Vector3(0, 0.018, 2.4 - i * 0.55), 0.075, 0.075, 0.008, 10, true)
		k.pop_tint()
		k.push_tint(Color(1.0, 0.4, 0.9) if i != 3 else Color(0.1, 0.08, 0.1))
		k.cyl("glow_soft" if i != 3 else "grimy", Vector3(0, 0.026, 2.4 - i * 0.55), 0.055, 0.055, 0.004, 10, true)
		k.pop_tint()
	return {"visibility_end": 150.0, "no_shadow": true}


# =====================================================================================================
# LAZFIX: fixed laser turret (1.1 m): tripod pedestal on a cracked concrete pad and a sloped armoured head with
# twin emitters: heat-scorched barrels with cooling fins, a sensor eye, power cables, bolted armour, hazard band.
static func lazfix(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var P := PropKit
	var armour := P.mute(Parts.ega(8).lerp(Color(0.4, 0.4, 0.42), 0.3), 0.2)
	k.push_tint(Parts.CONCRETE.darkened(0.25))
	k.cyl("concrete", Vector3(0, 0, 0.1), 0.45, 0.42, 0.1, 14)
	k.pop_tint()
	for i in 6:
		var a := i * TAU / 6
		k.push_tint(Parts.STEEL.darkened(0.35))
		k.cyl("steel", Vector3(cos(a) * 0.36, 0.1, 0.1 + sin(a) * 0.36), 0.02, 0.02, 0.025, 6)
		k.pop_tint()
	k.push_tint(P.GUNMETAL)
	for i in 3:
		var a := i * TAU / 3 + 0.3
		k.beam("grimy", Vector3(cos(a) * 0.35, 0.1, 0.1 + sin(a) * 0.35), Vector3(0, 0.6, 0.1), 0.06, 0.06, 0.01)
	k.cyl("grimy", Vector3(0, 0.1, 0.1), 0.1, 0.08, 0.55, 12)
	k.cyl("steel", Vector3(0, 0.58, 0.1), 0.14, 0.14, 0.04, 14)   # slew ring
	k.pop_tint()
	# power cables from a junction box on the pad into the head
	k.push_tint(P.GUNMETAL.darkened(0.1))
	k.box("grimy", Vector3(0.22, 0.17, 0.32), Vector3(0.12, 0.14, 0.1), 0.01)
	k.pop_tint()
	P.cable(k, Vector3(0.22, 0.2, 0.37), Vector3(0.08, 0.66, 0.4), 0.014, 0.08)
	P.cable(k, Vector3(0.18, 0.18, 0.37), Vector3(-0.1, 0.66, 0.42), 0.012, 0.1, Color(0.35, 0.28, 0.08))
	# armoured head (the original's hexahedron)
	k.push_tint(armour)
	Parts.hexa(k, "hull", [Vector3(-0.3, 0.62, -0.25), Vector3(0.3, 0.62, -0.25), Vector3(0.38, 0.62, 0.45), Vector3(-0.38, 0.62, 0.45),
		Vector3(-0.25, 0.9, -0.2), Vector3(0.25, 0.9, -0.2), Vector3(0.38, 1.12, 0.45), Vector3(-0.38, 1.12, 0.45)], 0.0)
	k.pop_tint()
	# bolted add-on plates on the sloped top and the cheeks, a scorch
	var tn := (Vector3(0.25, 0.9, -0.2) - Vector3(-0.25, 0.9, -0.2)).cross(Vector3(-0.38, 1.12, 0.45) - Vector3(-0.25, 0.9, -0.2)).normalized()
	if tn.y < 0.0:
		tn = -tn
	k.push(PropKit.plane_xf(Vector3(0, 1.01, 0.12), Vector3.LEFT, tn))
	P.patch(k, 0.12, 0.0, 0.22, 0.26, armour.darkened(0.2), 0.0, "grimy", 4)
	P.patch(k, -0.15, 0.08, 0.18, 0.14, armour.lightened(0.08), 0.0, "grimy", 4)
	P.scorch(k, -0.05, -0.1, 0.1, rng)
	P.digits(k, "866", 0.0, -0.2, 0.05)
	k.pop()
	for s in [-1.0, 1.0]:
		var cn := Vector3(s, 0.0, -0.08).normalized()
		k.push(PropKit.plane_xf(Vector3(s * 0.335, 0.83, 0.1), Vector3(0, 0, -s), cn))
		P.grille(k, 0.0, 0.0, 0.22, 0.12)
		P.streak(k, 0.0, -0.08, 0.1, 0.12, P.SOOT, 0.003)
		k.pop()
	# twin emitters: barrel, cooling fins, scorched muzzle, glowing lens
	for s in [-1.0, 1.0]:
		k.push_tint(Color(0.15, 0.15, 0.16))
		k.rod("steel", Vector3(s * 0.14, 0.76, -0.2), Vector3(s * 0.14, 0.76, -0.45), 0.04, 10)
		k.pop_tint()
		k.push_tint(P.GUNMETAL.darkened(0.15))
		for i in 4:
			var z := -0.24 - i * 0.04
			k.rod("steel", Vector3(s * 0.14, 0.76, z), Vector3(s * 0.14, 0.76, z - 0.012), 0.055, 10)
		k.pop_tint()
		k.push_tint(Color(0.2, 0.16, 0.2))
		k.rod("soot", Vector3(s * 0.14, 0.76, -0.41), Vector3(s * 0.14, 0.76, -0.452), 0.045, 10)
		k.pop_tint()
		k.push_tint(Color(1.0, 0.25, 0.15))
		k.disc("glow", Vector3(s * 0.14, 0.76, -0.4525), 0.025, 10, false)
		k.pop_tint()
	# sensor eye between the barrels and the red status strip
	k.push_tint(Color(0.05, 0.05, 0.05))
	k.rod("grimy", Vector3(0, 0.82, -0.21), Vector3(0, 0.82, -0.25), 0.045, 12)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.2, 0.1))
	k.disc("glow_blink", Vector3(0, 0.82, -0.251), 0.022, 10, false)
	k.box("glow", Vector3(0, 0.95, -0.2), Vector3(0.2, 0.03, 0.02))
	k.pop_tint()
	k.push(PropKit.plane_xf(Vector3(0, 0, 0.45), Vector3.RIGHT, Vector3.BACK))
	P.stripes(k, -0.35, 0.68, 0.7, 0.1, 0.004)
	k.pop()
	return {"visibility_end": 150.0}


# =====================================================================================================
# ETOURDIS: the stunner (1.1 m long weapon pickup): pistol-grip stun rifle, emitter coil at -X: scuffed casing,
# battery pack with charge LEDs, copper coils, insulators, a frayed lanyard.
static func etourdis(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var P := PropKit
	var body := P.mute(Color(0.32, 0.33, 0.34), 0.1)
	k.push_tint(body)
	k.box("grimy", Vector3(0.05, 0.18, 0), Vector3(0.6, 0.12, 0.1), 0.02)
	k.pop_tint()
	k.push_tint(P.GUNMETAL.darkened(0.2))
	k.box("steel", Vector3(0.05, 0.245, 0), Vector3(0.4, 0.015, 0.03))   # top rail
	for i in 8:
		k.box("steel", Vector3(-0.13 + i * 0.05, 0.256, 0), Vector3(0.02, 0.008, 0.032))
	k.pop_tint()
	k.push_tint(Color(0.1, 0.1, 0.1))
	k.push(Transform3D(Basis(Vector3.BACK, -0.3), Vector3(0.2, 0.08, 0)))
	k.box("rubber", Vector3.ZERO, Vector3(0.07, 0.16, 0.06), 0.015)
	k.pop()
	k.box("rubber", Vector3(0.45, 0.17, 0), Vector3(0.25, 0.1, 0.07), 0.02)
	k.pop_tint()
	# trigger guard
	k.push_tint(P.GUNMETAL)
	k.tube("steel", [Vector3(0.14, 0.12, 0), Vector3(0.12, 0.07, 0), Vector3(0.2, 0.05, 0), Vector3(0.25, 0.1, 0)], [0.006, 0.006, 0.006, 0.006], 5, false)
	k.pop_tint()
	# battery pack with charge LEDs
	k.push_tint(P.mute(Parts.ega(14), 0.45).darkened(0.2))
	k.box("grimy", Vector3(-0.02, 0.1, 0), Vector3(0.16, 0.06, 0.085), 0.01)
	k.pop_tint()
	for i in 4:
		k.push_tint(Color(0.3, 1.0, 0.4) if i < 3 else Color(0.08, 0.1, 0.08))
		k.box("glow_soft" if i < 3 else "grimy", Vector3(-0.07 + i * 0.03, 0.1, -0.044), Vector3(0.015, 0.01, 0.003))
		k.pop_tint()
	k.push_tint(Parts.STEEL)
	k.rod("steel", Vector3(-0.25, 0.19, 0), Vector3(-0.5, 0.19, 0), 0.035, 10)
	k.pop_tint()
	# copper coils with ceramic insulators
	for i in 4:
		k.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(-0.3 - i * 0.05, 0.19, 0)))
		k.push_tint(Color(0.62, 0.36, 0.2))
		k.lathe("steel", [Vector2(0.05, -0.01), Vector2(0.055, 0.0), Vector2(0.05, 0.01)], 12, true)
		k.pop_tint()
		k.pop()
	k.push_tint(Color(0.75, 0.72, 0.65))
	for x in [-0.27, -0.48]:
		k.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(x, 0.19, 0)))
		k.cyl("plastic", Vector3(0, -0.012, 0), 0.042, 0.042, 0.024, 10)
		k.pop()
	k.pop_tint()
	k.push_tint(Color(0.4, 0.7, 1.0))
	k.sphere("glow", Vector3(-0.53, 0.19, 0), Vector3.ONE * 0.03, 4, 8)
	k.box("glow", Vector3(0.05, 0.215, -0.051), Vector3(0.2, 0.012, 0.004))
	k.pop_tint()
	# scuffs and a stencil on the side, frayed lanyard
	k.push(PropKit.plane_xf(Vector3(0.05, 0.18, -0.05), Vector3.LEFT, Vector3.FORWARD))
	P.digits(k, "25", 0.15, -0.02, 0.035)
	P.streak(k, -0.12, 0.03, 0.05, 0.06, P.DIRT, 0.0035)
	k.pop()
	P.cable(k, Vector3(0.55, 0.15, 0.03), Vector3(0.62, 0.02, 0.12), 0.006, 0.03, Color(0.3, 0.25, 0.18), 4)
	return {"visibility_end": 70.0}
