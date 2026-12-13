extends RefCounted
## AGE art group 4: the craft (art/README.md "AGE art (group 4)"): VEHIC01 (the player's own FORMEC, drawn in
## the outside view and parked / flown in the levels' sequences), VOLANT / VOLANT2 (the delta flyers), VAISSEAU
## (the transport ship). Original shape, footprint and proportions; the blockout stays the root (= collision).
## VEHIC01 follows GE's approved Warhound FORMEC design language (models_formec.gd): gunmetal faceted armour,
## bolted applique plates, dark amber vision slits (formec_glass), red running lights on the waist crease, slit
## headlights, a scanner bar, a roof turret, exhaust grilles and tail lights, skirted hover emitters with the amber
## plasma field (formec_emitter + the VOLANT lift-jet look).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Kit := preload("res://scripts/art/age/age_g4_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const Formec := preload("res://scripts/art/models_formec.gd")
const GEProps := preload("res://scripts/art/models_props.gd")

const MODELS := {
	"VEHIC01": "vehic01",
	"VOLANT": "volant",
	"VOLANT2": "volant2",
	"VAISSEAU": "vaisseau",
}

const GUN := Color(0.27, 0.285, 0.3)        # Warhound gunmetal
const GUN_D := Color(0.17, 0.18, 0.2)
const UNDER := Color(0.07, 0.075, 0.085)
const EMIT := Color(1.0, 0.62, 0.32)        # amber plasma
const RED := Color(1.0, 0.06, 0.03)
const HEADLAMP := Color(0.85, 0.92, 1.0)


## Quad facing away from `ctr` (flat facet).
static func _q(k: MeshKit, key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ctr: Vector3, e := 0.0) -> void:
	k.tri_out(key, a, b, c, ctr, e)
	k.tri_out(key, a, c, d, ctr, e)


## A raised plate on facet (a, b, c, d) between u0..u1 (a->b) and v0..v1 (a->d), thickness t, facing away from ctr.
static func _plate(k: MeshKit, key: String, q: Array, u0: float, u1: float, v0: float, v1: float, t: float, ctr: Vector3) -> void:
	var a: Vector3 = q[0]
	var b: Vector3 = q[1]
	var d: Vector3 = q[3]
	var n := (b - a).cross(d - a).normalized()
	var mid := (a + b + d + (q[2] as Vector3)) * 0.25
	if n.dot(mid - ctr) < 0.0:
		n = -n
	var P := func(u: float, v: float) -> Vector3:
		return a.lerp(b, u).lerp(d.lerp(q[2], u), v)
	var p := [P.call(u0, v0), P.call(u1, v0), P.call(u1, v1), P.call(u0, v1)]
	var o := []
	for x in p:
		o.append((x as Vector3) + n * t)
	_q(k, key, o[0], o[1], o[2], o[3], ctr)
	for i in 4:
		var j := (i + 1) % 4
		_q(k, key, p[i], p[j], o[j], o[i], ctr, 1.0)


# =====================================================================================================
# VEHIC01: the FORMEC (1.25 x 0.75 x 2 m; origin at the eye, 0.94 m over the ground): the original's flat belly
# (y -0.44), the chines at y -0.19 (x +-0.62), the chined bow rising from the belly at z -0.5 to the nose at
# -0.94, the long glacis from the nose up to the roof ridge (0.31 m, x +-0.31, z 0.5), the steep rear face and
# the right-rear whip aerial. Warhound treatment: gunmetal facets, applique plates and a skirt plate per flank,
# a glacis plate, an armoured canopy band with two vision slits of dark amber glass and side vision blocks near
# the top of the glacis, slit headlights in the nose lip, red running lights along the chine, a scanner bar,
# a twin-laser roof turret (AGE's lasers) on a ring, exhaust grilles and tail light bars on the rear face, a
# number plate, four skirted hover emitters with the amber plasma field, dents, soot, scratches.
static func vehic01(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var f := Kit.kit()
	var ctr := Vector3(0, -0.15, 0.1)
	var v := [Vector3(-0.438, -0.438, 0.938), Vector3(-0.625, -0.188, 0.875), Vector3(0.625, -0.188, 0.875), Vector3(0.438, -0.438, 0.938),
		Vector3(0.625, -0.188, -0.938), Vector3(0.438, -0.438, -0.5), Vector3(-0.438, -0.438, -0.5), Vector3(-0.625, -0.188, -0.938),
		Vector3(-0.312, 0.312, 0.5), Vector3(0.312, 0.312, 0.5)]
	# hull facets: belly, bow chamfers, flanks (the original's faces), with a lower skirt chamfer
	k.push_tint(UNDER)
	_q(k, "hull", v[6], v[5], v[3], v[0], ctr)
	k.pop_tint()
	k.push_tint(GUN_D)
	_q(k, "hull", v[7], v[4], v[5], v[6], ctr)            # bow underside
	_q(k, "hull", v[4], v[2], v[3], v[5], ctr)            # right lower flank
	_q(k, "hull", v[7], v[6], v[0], v[1], ctr)            # left lower flank
	_q(k, "hull", v[2], v[1], v[0], v[3], ctr)            # rear lower face
	k.pop_tint()
	# upper body: glacis (front, to the ridge), side triangles, rear face
	k.push_tint(GUN)
	_q(k, "hull", v[4], v[7], v[8], v[9], ctr)            # glacis
	k.tri_out("hull", v[2], v[4], v[9], ctr)              # right side
	k.tri_out("hull", v[8], v[7], v[1], ctr)              # left side
	k.pop_tint()
	k.push_tint(GUN.darkened(0.12))
	_q(k, "hull", v[2], v[9], v[8], v[1], ctr)            # rear face
	k.pop_tint()
	# chine rails (the waist crease) with red running lights
	for xs in [-1.0, 1.0]:
		k.push_tint(GUN_D.darkened(0.2))
		k.beam("hull", Vector3(xs * 0.63, -0.19, -0.92), Vector3(xs * 0.63, -0.19, 0.87), 0.04, 0.045, 0.008)
		k.pop_tint()
		for i in 4:
			k.push_tint(RED)
			k.box("glow", Vector3(xs * 0.655, -0.19, -0.6 + i * 0.4), Vector3(0.008, 0.016, 0.07))
			k.pop_tint()
	# glacis armour plate, applique plates on each upper side, a skirt plate on each lower flank
	_plate(k, "hull", [v[7], v[4], v[9], v[8]], 0.08, 0.92, 0.06, 0.42, 0.018, ctr)
	for xs in [-1.0, 1.0]:
		var up_q := [v[4], v[2], v[9], v[9]] if xs > 0 else [v[1], v[7], v[8], v[8]]
		k.push_tint(GUN.lightened(0.04))
		_plate(k, "hull", [up_q[0], up_q[1], up_q[2], up_q[3]], 0.12, 0.42, 0.05, 0.45, 0.014, ctr)
		_plate(k, "hull", [up_q[0], up_q[1], up_q[2], up_q[3]], 0.48, 0.82, 0.05, 0.45, 0.014, ctr)
		k.pop_tint()
		var lo_q := [v[4], v[2], v[3], v[5]] if xs > 0 else [v[1], v[7], v[6], v[0]]
		k.push_tint(GUN_D.lightened(0.05))
		_plate(k, "hull", lo_q, 0.1, 0.9, 0.05, 0.55, 0.012, ctr)
		k.pop_tint()
	# armoured canopy band on the glacis near the ridge: two vision slits of dark amber glass, side blocks
	var g0: Vector3 = (v[7] as Vector3).lerp(v[8], 0.68)
	var g1: Vector3 = (v[4] as Vector3).lerp(v[9], 0.68)
	var g2: Vector3 = (v[4] as Vector3).lerp(v[9], 0.86)
	var g3: Vector3 = (v[7] as Vector3).lerp(v[8], 0.86)
	var gn := (g1 - g0).cross(g3 - g0).normalized()
	if gn.dot(g0 - ctr) < 0.0:
		gn = -gn
	k.push_tint(GUN_D)
	_q(k, "hull", g0 + gn * 0.02, g1 + gn * 0.02, g2 + gn * 0.02, g3 + gn * 0.02, ctr)
	k.pop_tint()
	for s in [[0.16, 0.46], [0.54, 0.84]]:
		var a := g0.lerp(g1, s[0]).lerp(g3.lerp(g2, s[0]), 0.35) + gn * 0.026
		var b := g0.lerp(g1, s[1]).lerp(g3.lerp(g2, s[1]), 0.35) + gn * 0.026
		var c := g0.lerp(g1, s[1]).lerp(g3.lerp(g2, s[1]), 0.65) + gn * 0.026
		var d := g0.lerp(g1, s[0]).lerp(g3.lerp(g2, s[0]), 0.65) + gn * 0.026
		k.push_tint(Color(1, 1, 1))
		_q(k, "formec_glass", a, b, c, d, ctr)
		k.pop_tint()
	for xs in [-1.0, 1.0]:
		var p := Vector3(xs * 0.41, 0.12, 0.25)
		k.push_tint(GUN_D)
		k.box("hull", p, Vector3(0.05, 0.08, 0.16), 0.01)
		k.pop_tint()
		k.push_tint(Color(1, 1, 1))
		k.box("formec_glass", p + Vector3(xs * 0.027, 0.0, 0), Vector3(0.006, 0.03, 0.11))
		k.pop_tint()
	# scanner bar across the top of the canopy band
	k.push_tint(GUN_D.darkened(0.3))
	k.beam("hull", g3 + gn * 0.035 + (g2 - g3) * 0.1, g2 + gn * 0.035 - (g2 - g3) * 0.1, 0.03, 0.02, 0.004, gn)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.25, 0.1))
	k.beam("glow_blink", g3 + gn * 0.05 + (g2 - g3) * 0.25, g2 + gn * 0.05 - (g2 - g3) * 0.25, 0.012, 0.008, 0.0, gn)
	k.pop_tint()
	# slit headlights in the nose lip
	for xs in [-1.0, 1.0]:
		var hp := Vector3(xs * 0.36, -0.16, -0.925)
		k.push_tint(UNDER)
		k.box("hull", hp, Vector3(0.2, 0.035, 0.03), 0.005)
		k.pop_tint()
		k.push_tint(HEADLAMP)
		k.box("glow", hp + Vector3(0, 0, -0.016), Vector3(0.17, 0.012, 0.006))
		k.pop_tint()
	# roof turret: ring + twin-laser head on the ridge
	var tr := Vector3(0, 0.312, 0.32)
	k.push_tint(GUN_D)
	k.cyl("hull", tr, 0.17, 0.16, 0.04, 16)
	k.pop_tint()
	k.push_tint(GUN.lightened(0.05))
	k.box("hull", tr + Vector3(0, 0.1, -0.02), Vector3(0.24, 0.12, 0.26), 0.025)
	k.pop_tint()
	for xs in [-1.0, 1.0]:
		k.push_tint(GUN_D.darkened(0.2))
		k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), tr + Vector3(xs * 0.07, 0.1, -0.12)))
		k.cyl("steel", Vector3.ZERO, 0.022, 0.018, 0.34, 10)
		k.cyl("steel", Vector3(0, 0.05, 0), 0.03, 0.03, 0.08, 10)
		k.pop()
		k.pop_tint()
		k.push_tint(Color(1.0, 0.3, 0.12))
		k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), tr + Vector3(xs * 0.07, 0.1, -0.12)))
		k.disc("glow_soft", Vector3(0, 0.341, 0), 0.012, 8, true)
		k.pop()
		k.pop_tint()
	# sensor mast with a red tip, the original's whip aerial at the right rear (x 0.62, z 0.75 .. 1.06)
	k.push_tint(GUN_D)
	k.rod("steel", Vector3(-0.15, 0.27, 0.45), Vector3(-0.15, 0.46, 0.45), 0.01, 6)
	k.rod("steel", Vector3(0.6, -0.17, 0.82), Vector3(0.625, 0.312, 0.75), 0.005, 4)
	k.pop_tint()
	k.push_tint(RED)
	k.sphere("glow_blink", Vector3(-0.15, 0.47, 0.45), Vector3.ONE * 0.012, 3, 6)
	k.pop_tint()
	# rear face: exhaust grilles, tail light bars, number plate
	var rn: Vector3 = ((v[9] as Vector3) - v[2]).cross((v[1] as Vector3) - v[2]).normalized()
	if rn.z < 0.0:
		rn = -rn
	var rc: Vector3 = ((v[1] as Vector3) + v[2] + v[8] + v[9]) * 0.25
	f.push(PropKit.plane_xf(rc + rn * 0.004, Vector3.LEFT, rn))
	PropKit.grille(f, -0.32, -0.08, 0.2, 0.09, 0.0, GUN_D)
	PropKit.grille(f, 0.32, -0.08, 0.2, 0.09, 0.0, GUN_D)
	f.push_tint(RED)
	PropKit.flat(f, "glow", -0.55, -0.2, -0.36, -0.18, 0.006)
	PropKit.flat(f, "glow", 0.36, -0.2, 0.55, -0.18, 0.006)
	f.pop_tint()
	f.push_tint(Color(0.75, 0.72, 0.62))
	PropKit.flat(f, "grimy", -0.11, 0.02, 0.11, 0.08, 0.004)
	f.pop_tint()
	PropKit.digits(f, "001", 0.0, 0.05, 0.04, Color(0.1, 0.1, 0.1), 0.006)
	PropKit.scorch(f, -0.32, -0.02, 0.12, rng, Kit.SOOT, 0.005)
	PropKit.scorch(f, 0.32, -0.02, 0.12, rng, Kit.SOOT, 0.005)
	f.pop()
	# hover emitters (four, skirted) under the belly with the amber plasma field
	var em := [Vector3(-0.3, -0.44, -0.3), Vector3(0.3, -0.44, -0.3), Vector3(-0.3, -0.44, 0.65), Vector3(0.3, -0.44, 0.65)]
	for e in em:
		Formec._emitter(k, (e as Vector3) + Vector3(0, 0.0, 0), 0.1, EMIT, GUN_D)
	var jets := []
	for e in em:
		jets.append([(e as Vector3) + Vector3(0, -0.05, 0), 0.07, 0.12, 0.38, 0.2])
	var jet_mi := MeshInstance3D.new()
	jet_mi.name = "Jets"
	jet_mi.mesh = Kit.save_mesh(GEProps._volant_jets(jets), "vehic01_jets.res")
	jet_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet_mi.set_meta("glow", true)
	jet_mi.visibility_range_end = 120.0
	# weathering: scratches / soot / dents on the glacis and sides, rivets along the plates
	var glc: Vector3 = ((v[7] as Vector3) + v[4] + v[8] + v[9]) * 0.25
	var gln: Vector3 = ((v[4] as Vector3) - v[7]).cross((v[8] as Vector3) - v[7]).normalized()
	if gln.dot(glc - ctr) < 0.0:
		gln = -gln
	f.push(PropKit.plane_xf(glc + gln * 0.022, Vector3.RIGHT, gln))
	PropKit.scratches(f, rng, 0.0, -0.1, 1.0, 0.5, 10, 0.0)
	PropKit.scorch(f, 0.25, -0.2, 0.08, rng, Kit.SOOT, 0.001)
	PropKit.digits(f, "07", -0.32, -0.25, 0.06, PropKit.STENCIL, 0.001)
	f.pop()
	for xs in [-1.0, 1.0]:
		PropKit.bolt_row(f, Vector3(xs * 0.64, -0.215, -0.85), Vector3(xs * 0.64, -0.215, 0.8), 10, 0.012)
		f.push(PropKit.plane_xf(Vector3(xs * 0.55, -0.31, 0.2), Vector3(0, 0, -xs), Vector3(xs, -0.75, 0).normalized()))
		PropKit.blotch(f, "grimy", -0.3, 0.0, 0.12, rng, Kit.DIRT, 0.016)
		PropKit.blotch(f, "grimy", 0.35, 0.02, 0.1, rng, Kit.DIRT, 0.016)
		f.pop()
	var light := Kit.light(Vector3(0, -0.75, 0.15), EMIT, 0.6, 1.6, 40.0)
	light.name = "HoverLight"
	return {"visibility_end": 260.0, "detail_extras": [Kit.fine(f, "VEHIC01", 40.0), jet_mi], "extras": [light]}


# =====================================================================================================
# VOLANT / VOLANT2 (the delta flyers: M2_00's bunker craft / patrol, VOLANT2 the M0_00 formation): the original's
# dart (nose 1.25 m ahead + a 0.5 m probe), the cockpit block (0.75 m wide, 0.19 .. 0.44 m, z 0 .. 1.25, the
# canopy the gradient face), the flat delta wings to 1.56 m with red wing-tip fins down = a battered delta
# interceptor: faceted fuselage, framed grimy canopy, wing panels with seams, flaps, tip fins with nav lights,
# twin engines in the tail with heat-stained nozzles, a nose probe, belly lift fans glowing amber, hull numbers,
# soot, scorches, oil.
static func _flyer(k: MeshKit, rng: RandomNumberGenerator, model: String, level: String, num: String) -> Dictionary:
	# the original's livery, worn but kept (audit 2026-10-08: was muted to grey / tan): the nose's top facet
	# blue (colour 3), the flanks / top orange (4 / 6 / 7), the wings orange (5)
	var grey := Color(0.38, 0.36, 0.34)
	# (the base 16 colours, shared by every level: 3 = 0,0,63; 4..7 the orange ramp 26,8,0 .. 63,41,0)
	var hullc := Color8(200, 108, 0).lerp(grey, 0.22)
	var wingc := Color8(152, 64, 0).lerp(grey, 0.2)
	var topc := Color8(200, 108, 0).lerp(grey, 0.18)
	var sidec := Color8(104, 32, 0).lerp(grey, 0.15)
	var frontc := Color8(252, 164, 0).lerp(grey, 0.22)
	var bluec := Color8(0, 0, 252).lerp(grey, 0.2)
	var f := Kit.kit()
	var ctr := Vector3(0, 0.2, 0.2)
	var v4 := Vector3(0.375, 0.438, 0.0)
	var v5 := Vector3(-0.375, 0.438, 0.0)
	var v6 := Vector3(0, 0, -1.25)
	var v0 := Vector3(-0.375, 0.188, 1.25)
	var v1 := Vector3(0.375, 0.188, 1.25)
	var v2 := Vector3(-0.375, 0.438, 0.938)
	var v3 := Vector3(0.375, 0.438, 0.938)
	# fuselage facets (the original's faces), a belly
	k.push_tint(bluec)
	k.tri_out("hull", v4, v6, v5, ctr)
	k.pop_tint()
	k.push_tint(sidec)
	k.tri_out("hull", v4, v3, v1, ctr)
	k.tri_out("hull", v5, v0, v2, ctr)
	k.pop_tint()
	k.push_tint(frontc)
	k.tri_out("hull", v1, v6, v4, ctr)
	k.tri_out("hull", v5, v6, v0, ctr)
	k.pop_tint()
	k.push_tint(hullc)
	k.tri_out("hull", v0, v6, v1, ctr)
	k.pop_tint()
	k.push_tint(topc)
	_q(k, "hull", v5, v2, v3, v4, ctr)
	k.pop_tint()
	# canopy (the gradient face at the rear top: 0, 1, 3, 2) framed, grimy amber glass
	k.push_tint(Color(1, 1, 1))
	var cn := (v1 - v0).cross(v2 - v0).normalized()
	if cn.z < 0.0:
		cn = -cn
	_q(k, "formec_glass", v0 + cn * 0.008 + Vector3(0.04, 0.02, 0), v1 + cn * 0.008 + Vector3(-0.04, 0.02, 0), v3 + cn * 0.008 + Vector3(-0.04, -0.02, 0), v2 + cn * 0.008 + Vector3(0.04, -0.02, 0), ctr)
	k.pop_tint()
	# flat delta wings (thin slabs) from the fuselage to the tips (+-1.56, z 0 .. 0.62)
	for xs in [-1.0, 1.0]:
		var root_f := Vector3(xs * 0.3, 0.06, -0.55)
		var root_r := Vector3(xs * 0.36, 0.08, 1.0)
		var tip_f := Vector3(xs * 1.562, 0.0, 0.0)
		var tip_r := Vector3(xs * 1.562, 0.0, 0.625)
		k.push_tint(wingc)
		Parts.hexa(k, "hull", [root_f, tip_f, tip_r, root_r, root_f + Vector3(0, 0.06, 0), tip_f + Vector3(0, 0.025, 0), tip_r + Vector3(0, 0.025, 0), root_r + Vector3(0, 0.06, 0)], 0.0)  # no all-over edge wear: the orange livery shows
		k.pop_tint()
		# flap at the trailing edge, seams, a hazard stripe at the root, nav light
		k.push_tint(wingc.darkened(0.2))
		k.box("hull", Vector3(xs * 0.95, 0.03, 0.82), Vector3(0.8, 0.02, 0.12), 0.005)
		k.pop_tint()
		f.push(PropKit.plane_xf(Vector3(xs * 0.9, 0.06, 0.4), Vector3(xs, 0, 0), Vector3.UP))
		PropKit.scratches(f, rng, 0.0, 0.0, 1.0, 0.6, 6, 0.0)
		PropKit.digits(f, num, 0.1 * xs, 0.0, 0.12, PropKit.STENCIL, 0.002)
		PropKit.blotch(f, "grimy", -0.2, 0.1, 0.12, rng, Kit.SOOT, 0.002)
		f.pop()
		# the red tip fins (the original's lines down from the tips)
		k.push_tint(Kit.pal(1, level).lerp(Color(0.45, 0.12, 0.08), 0.5))
		Kit.slab(k, "hull", [Vector3(xs * 1.56, 0.0, 0.0), Vector3(xs * 1.56, 0.0, 0.625), Vector3(xs * 1.56, -0.22, 0.6), Vector3(xs * 1.56, -0.18, 0.15)], 0.025)
		k.pop_tint()
		k.push_tint(Color(1.0, 0.1, 0.05) if xs < 0 else Color(0.1, 1.0, 0.2))
		k.sphere("glow_blink", Vector3(xs * 1.58, 0.0, 0.05), Vector3.ONE * 0.025, 3, 6)
		k.pop_tint()
		# engine pod and heat-stained nozzle under the wing root
		k.push_tint(Kit.GUNMETAL)
		k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(xs * 0.48, 0.05, 0.3)))
		k.cyl("hull", Vector3(0, 0, 0), 0.11, 0.12, 0.85, 12)
		k.pop()
		k.pop_tint()
		PropKit.nozzle(k, Vector3(xs * 0.48, 0.05, 1.15), Vector3(0, 0, 1), 0.08, 0.11, 0.16)
		k.push_tint(Color(0.05, 0.05, 0.05))
		k.disc("rubber", Vector3(xs * 0.48, 0.05, 0.3), 0.1, 10, true)
		k.pop_tint()
	# nose probe (the original's line to z -1.75), sensor ring, chin light
	k.push_tint(Kit.GUNMETAL.lightened(0.1))
	k.rod("steel", v6 + Vector3(0, 0.02, 0.05), Vector3(0, 0.02, -1.75), 0.012, 6, true, 0.004)
	k.cyl("steel", Vector3(0, 0.02, -1.42), 0.025, 0.025, 0.02, 8)
	k.pop_tint()
	Kit.lamp(f, Vector3(0, -0.01, -0.95), Vector3(0, -0.3, -1).normalized(), Color(1, 0.95, 0.8), 0.03, "glow")
	# belly lift fans (amber), a lift-jet look under them
	var fans := [Vector3(-0.2, -0.005, 0.1), Vector3(0.2, -0.005, 0.1)]
	for p in fans:
		Formec._emitter(k, (p as Vector3) + Vector3(0, 0.05, 0), 0.1, EMIT, GUN_D)
	var jets := []
	for p in fans:
		jets.append([(p as Vector3) + Vector3(0, -0.01, 0), 0.08, 0.14, 0.7, 0.25])
	var jet_mi := MeshInstance3D.new()
	jet_mi.name = "Jets"
	jet_mi.mesh = Kit.save_mesh(GEProps._volant_jets(jets), model.to_lower() + "_jets.res")
	jet_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet_mi.set_meta("glow", true)
	jet_mi.visibility_range_end = 180.0
	# soot aft of the nozzles, oil run from the canopy, rivets
	f.push(PropKit.plane_xf((v4 + v5 + v2 + v3) * 0.25 + Vector3(0, 0.004, 0), Vector3.RIGHT, Vector3.UP))
	PropKit.scratches(f, rng, 0.0, 0.0, 0.6, 0.8, 5, 0.0)
	PropKit.patch(f, 0.12, -0.2, 0.18, 0.14, topc.darkened(0.25), 0.0, "grimy", 4)
	f.pop()
	PropKit.bolt_row(f, Vector3(-0.36, 0.445, 0.05), Vector3(-0.36, 0.445, 0.9), 6, 0.012)
	PropKit.bolt_row(f, Vector3(0.36, 0.445, 0.05), Vector3(0.36, 0.445, 0.9), 6, 0.012)
	return {"visibility_end": 300.0, "detail_extras": [Kit.fine(f, model, 50.0), jet_mi]}


static func volant(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _flyer(k, rng, "VOLANT", "M2_00", "608")


static func volant2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _flyer(k, rng, "VOLANT2", "M2_00", "609")


# =====================================================================================================
# VAISSEAU (the transport ship: M0_00, M2_01, M2_09, M3_00, M5_00, M9_00): the original's hexagonal hull (x
# -3.44 .. 3.12, z +-3.38 at 1.12 .. 3.38 m) under a low pyramid to 4.5 m, a belly frustum to the ground plate,
# and three arms: forward to the bow at x 9.9 and two aft to the wing pods at z +-10.1, each ending in a pod
# whose end face is the gradient (the engines). A weathered heavy transport: panelled hull with seams and repair
# plates, the pyramid roof with a bridge band of amber windows, antennae and beacons, the arms as tapered
# box girders with walkways and lights, each pod with an engine bell (heat-stained, glowing), landing pads on
# struts under the belly, hatches, numbers, soot behind the engines, rust runs.
static func vaisseau(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M2_00"
	var hullc := Kit.mpal(7, L, 0.5).lerp(Color(0.48, 0.45, 0.4), 0.5)
	var hull2 := Kit.mpal(5, L, 0.5).lerp(Color(0.38, 0.34, 0.3), 0.5)
	var hull3 := Kit.mpal(6, L, 0.5).lerp(Color(0.42, 0.38, 0.33), 0.5)
	var roofc := Kit.mpal(3, L, 0.5).lerp(Color(0.3, 0.33, 0.4), 0.55)
	var f := Kit.kit()
	var O := func(i: int) -> Vector3:
		return Kit.ov("VAISSEAU", i)
	var ctr := Vector3(0, 2.2, 0)
	# hex hull: the vertical sides (the original's col-7 faces) and the rest of the band
	var top := [O.call(0), O.call(4), O.call(3), O.call(2), O.call(5), O.call(1)]
	var bot := [O.call(8), O.call(7), O.call(9), O.call(10), O.call(6), O.call(11)]
	for i in 6:
		var j := (i + 1) % 6
		k.push_tint(hullc if i % 2 == 0 else hull3)
		_q(k, "paint_panel", bot[i], bot[j], top[j], top[i], ctr)
		k.pop_tint()
	# pyramid roof to 4.5
	var apex: Vector3 = O.call(16)
	for i in 6:
		var j := (i + 1) % 6
		k.push_tint(roofc if i % 2 == 0 else roofc.darkened(0.1))
		k.tri_out("paint_panel", top[i], top[j], apex, ctr)
		k.pop_tint()
	# belly frustum to the ground plate
	var gp := [O.call(17), O.call(18), O.call(20), O.call(21), O.call(19), O.call(22)]
	for i in 6:
		var j := (i + 1) % 6
		k.push_tint(hull2 if i % 2 == 0 else hull2.darkened(0.1))
		_q(k, "paint_panel", gp[i], gp[j], bot[j], bot[i], Vector3(0, 0.8, 0))
		k.pop_tint()
	k.push_tint(Color(0.1, 0.1, 0.1))
	k.poly("grimy", [gp[0], gp[5], gp[4], gp[3], gp[2], gp[1]])
	k.poly("grimy", [gp[0], gp[1], gp[2], gp[3], gp[4], gp[5]])
	k.pop_tint()
	# arms: bow (to 12..15) and the two aft pods (23..26, 27..30)
	var arms := [[O.call(8), O.call(0), O.call(1), O.call(11), O.call(14), O.call(15), O.call(12), O.call(13)],
		[O.call(7), O.call(4), O.call(3), O.call(9), O.call(24), O.call(23), O.call(26), O.call(25)],
		[O.call(6), O.call(5), O.call(2), O.call(10), O.call(27), O.call(28), O.call(29), O.call(30)]]
	for ai in 3:
		var a: Array = arms[ai]
		var ac: Vector3 = ((a[0] as Vector3) + a[1] + a[2] + a[3] + a[4] + a[5] + a[6] + a[7]) / 8.0
		k.push_tint(hull3 if ai == 0 else hull2)
		_q(k, "paint_panel", a[0], a[4], a[5], a[1], ac)
		_q(k, "paint_panel", a[1], a[5], a[6], a[2], ac)
		_q(k, "paint_panel", a[2], a[6], a[7], a[3], ac)
		_q(k, "paint_panel", a[3], a[7], a[4], a[0], ac)
		k.pop_tint()
		# engine end face (the gradient): bell, glow core
		var ec: Vector3 = ((a[4] as Vector3) + a[5] + a[6] + a[7]) * 0.25
		var en: Vector3 = (ec - ((a[0] as Vector3) + a[1] + a[2] + a[3]) * 0.25).normalized()
		k.push_tint(Kit.GUNMETAL.darkened(0.2))
		_q(k, "grimy", a[4], a[5], a[6], a[7], ac)
		k.pop_tint()
		PropKit.nozzle(k, ec, en, 0.35, 0.5, 0.6, Color(1.0, 0.55, 0.25))
		# walkway lights along the arm top, a ladder of rivets
		var t0: Vector3 = ((a[1] as Vector3) + a[2]) * 0.5
		var t1: Vector3 = ((a[5] as Vector3) + a[6]) * 0.5
		for li in 5:
			var p: Vector3 = t0.lerp(t1, (li + 0.5) / 5.0) + Vector3(0, 0.03, 0)
			Kit.lamp(f, p, Vector3.UP, Color(1.0, 0.7, 0.3) if li % 2 == 0 else Color(1.0, 0.15, 0.1), 0.06, "glow_blink" if li == 4 else "glow")
		PropKit.bolt_row(f, ((a[1] as Vector3) + Vector3(0, 0.02, 0)), ((a[5] as Vector3) + Vector3(0, 0.02, 0)), 14, 0.04)
		PropKit.bolt_row(f, ((a[2] as Vector3) + Vector3(0, 0.02, 0)), ((a[6] as Vector3) + Vector3(0, 0.02, 0)), 14, 0.04)
		# soot behind the engines on the arm's flanks
		var sn: Vector3 = ((a[5] as Vector3) - a[4]).cross((a[1] as Vector3) - a[4]).normalized()
		if sn.dot(((a[0] as Vector3) + a[4]) * 0.5 - ac) < 0.0:
			sn = -sn
		f.push(PropKit.plane_xf(((a[0] as Vector3) + a[4] + a[5] + a[1]) * 0.25 + sn * 0.01, (a[4] as Vector3) - a[0], sn))
		ArchKit.smudge(f, rng, "paint_panel", hull2, ArchKit.SOOT, 1.5, 0.0, 1.2, 0.35, 0.0, 0.7)
		PropKit.scratches(f, rng, 0.0, 0.0, 3.0, 0.6, 8, 0.002)
		ArchKit.stencil_digits(f, "0" + str(ai + 4), -1.0, 0.0, 0.35, 0.003)
		f.pop()
	# bridge band of amber windows round the hull top, antennae, beacon on the apex
	for i in 6:
		var j := (i + 1) % 6
		var a: Vector3 = top[i]
		var b: Vector3 = top[j]
		var n := (b - a).cross(Vector3.UP).normalized()
		if n.dot((a + b) * 0.5 - Vector3(0, a.y, 0)) < 0.0:
			n = -n
		for w in 4:
			var p := a.lerp(b, (w + 0.6) / 5.0) + Vector3(0, -0.45, 0) + n * 0.012
			k.push(PropKit.plane_xf(p, b - a, n))
			k.push_tint(Color(1, 1, 1))
			k.box("formec_glass", Vector3.ZERO, Vector3(0.4, 0.22, 0.02), 0.0)
			k.pop_tint()
			k.pop()
		f.push(PropKit.plane_xf((a + b) * 0.5 + Vector3(0, -1.1, 0) + n * 0.01, b - a, n))
		ArchKit.streaks(f, rng, "paint_panel", hullc, ArchKit.RUST, -1.5, 1.5, 1.0, 1.0, 3, 0.0, 0.6)
		PropKit.patch(f, rng.randf_range(-1.0, 1.0), -0.3, 0.6, 0.4, hull3.darkened(0.2), 0.0, "grimy", 4)
		f.pop()
	k.push_tint(Kit.GUNMETAL)
	k.rod("steel", apex, apex + Vector3(0, 1.0, 0), 0.04, 6)
	k.rod("steel", apex + Vector3(0.6, -0.25, 0.4), apex + Vector3(0.6, 0.6, 0.4), 0.02, 4)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.15, 0.1))
	k.sphere("glow_blink", apex + Vector3(0, 1.03, 0), Vector3.ONE * 0.08, 3, 6)
	k.pop_tint()
	# landing struts with pads under the belly ring
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		var d := Vector3(cos(a), 0, sin(a))
		k.push_tint(Kit.GUNMETAL.darkened(0.1))
		k.beam("grime_steel", d * 1.0 + Vector3(0, 0.9, 0), d * 1.9 + Vector3(0, 0.05, 0), 0.12, 0.12, 0.01)
		k.cyl("steel", d * 1.9, 0.3, 0.32, 0.06, 10)
		k.pop_tint()
	return {"visibility_end": 2500.0, "detail_extras": [Kit.fine(f, "VAISSEAU", 120.0)]}
