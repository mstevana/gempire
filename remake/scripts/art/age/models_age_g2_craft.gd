extends RefCounted
## AGE art pass, group 2: craft, robots and items: CERBER (the robot complex's sentry), DELTA (the fortress's
## delta drone), FLYMEC01 / FLYMEC02 (M2_09's flying hauler, which morphs from one to the other), and the pickups
## CONSIGNE and ETOURDIS. Same contract as models_age_g2_struct.gd (original shape, footprint and proportions; the
## root keeps the original model for collision and F2's look).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")
const K := preload("res://scripts/art/age/age_g2_kit.gd")
const Save := preload("res://scripts/art/age/age_g2_save.gd")

const MODELS := {
	"CERBER": "cerber",
	"DELTA": "delta",
	"FLYMEC01": "flymec01",
	"FLYMEC02": "flymec02",
	"CONSIGNE": "consigne",
	"ETOURDIS": "etourdis",
}

const U := 1.0 / 16.0
const ANIM := "res://scripts/art/age/age_g2_anim.gd"


static func _u(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z) * U


static func _part(k: MeshKit, model: String, name: String, pivot: Vector3, metas := {}, shadow := true) -> MeshInstance3D:
	var mi := Save.child_mesh(k, model, name.to_lower(), 0.0, shadow, false)
	mi.name = name
	mi.position = pivot
	for m in metas:
		mi.set_meta(m, metas[m])
	return mi


static func _pk(k: MeshKit, pivot: Vector3) -> MeshKit:
	var p := K.fine_kit(k)
	p.push(Transform3D(Basis.IDENTITY, -pivot))
	return p


# ---------------------------------------------------------------------------------------------- CERBER
## The robot complex's sentry (M4_01, 1): an hourglass: a lower frustum (base +-7 x -9..10 units, waist +-3 at 10
## units, side bulges (+-9, 6)), a wide head (sides +-11 at 15, top +-7 at 20) with a visor face (ramp colour)
## sloping down to the waist at the front. Remake: an armoured hover sentry: a skirt with lift emitters and side
## thruster pods, a jointed neck, a head turret with a glowing visor slit that sweeps, twin guns that charge
## during the wind-up, antennae, battle damage, oil and soot. The head scans (age_g2_anim.gd).
static func cerber(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.2)
	var f := K.fine_kit(k)
	# NPC pass 3 (2026-10-11): the original's M4_01 livery: tan body, cream side bulges and head slopes, a brown
	# head top, the red striped visor face sloping from the head down to the waist at the front
	var armour := Color(0.74, 0.46, 0.14)
	var cream := Color(0.95, 0.82, 0.5)
	var brown := Color(0.5, 0.29, 0.1)
	var dark := Color(0.2, 0.15, 0.1)
	var ctr := _u(0, 5, 0)
	# lower body: the original frustum faces with thickness, plus the side bulges as thruster pods
	var base := [_u(7, 0, 10), _u(7, 0, -9), _u(-7, 0, -9), _u(-7, 0, 10)]
	var waist := [_u(3, 10, 4), _u(3, 10, -3), _u(-3, 10, -3), _u(-3, 10, 4)]
	for i in 4:
		var j := (i + 1) % 4
		k.push_tint(armour.darkened(0.05 * i))
		k.tri_out("hull", base[i], base[j], waist[j], ctr)
		k.tri_out("hull", base[i], waist[j], waist[i], ctr)
		k.pop_tint()
	k.push_tint(dark)
	k.poly("grimy", [base[3] + Vector3(0, 0.02, 0), base[2] + Vector3(0, 0.02, 0), base[1] + Vector3(0, 0.02, 0), base[0] + Vector3(0, 0.02, 0)])
	k.pop_tint()
	for s: float in [-1.0, 1.0]:
		# the side bulges: faceted cream wedges out to the original's (+-9, 6) point, a thruster under each
		var tip := _u(9 * s, 6, 0.5)
		var bf := _u(7 * s, 0, -9)
		var bb := _u(7 * s, 0, 10)
		var wf := _u(3 * s, 10, -3)
		var wb := _u(3 * s, 10, 4)
		var bc := _u(5.5 * s, 5, 0.5)
		k.push_tint(cream)
		k.tri_out("hull", wf, wb, tip, bc)
		k.tri_out("hull", wb, bb, tip, bc)
		k.pop_tint()
		k.push_tint(cream.darkened(0.25))
		k.tri_out("hull", bf, wf, tip, bc)
		k.pop_tint()
		k.push_tint(armour.darkened(0.3))
		k.tri_out("hull", bb, bf, tip, bc)
		k.pop_tint()
		for ri in 4:
			K.box(k, "steel", tip.lerp(wf, 0.2 + ri * 0.2) + Vector3(0, 0.01, 0), Vector3(0.016, 0.016, 0.016), Color(0.3, 0.27, 0.24), 0.004)
		PropKit.nozzle(k, tip + Vector3(-0.06 * s, -0.12, 0.1), Vector3(0, -1, 0.5), 0.04, 0.05, 0.07, Color(1.0, 0.55, 0.2))
	for p in [_u(4, 0, 5), _u(-4, 0, 5), _u(4, 0, -5), _u(-4, 0, -5)]:
		k.push_tint(Color(1.0, 0.6, 0.25))
		k.cyl("glow_soft", (p as Vector3) + Vector3(0, 0.01, 0), 0.06, 0.06, 0.01, 10, true)
		k.pop_tint()
	# neck joint
	K.rod(k, "steel", _u(0, 9, 0.5), _u(0, 12, 0.5), 0.12, dark, 12)
	for i in 3:
		K.rod(f, "rubber", _u(0, 9.4 + i * 0.9, 0.5), _u(0, 9.8 + i * 0.9, 0.5), 0.13, Color(0.1, 0.1, 0.1), 12)
	K.cables(f, rng, _u(2, 9, 2), _u(2, 13, 3), 2, 0.04)
	# lower-body weathering
	for i in 4:
		var j := (i + 1) % 4
		var n: Vector3 = ((base[i] + base[j]) * 0.5 - ctr)
		n = Vector3(n.x, 0.4, n.z).normalized()
		var a: Vector3 = base[i]
		var b: Vector3 = base[j]
		var up: Vector3 = waist[i]
		if n.cross(b - a).dot(up - a) < 0.0:
			var tmp := a
			a = b
			b = tmp
			up = waist[j]
		K.face(k, a + n * 0.004, b - a, n)
		K.weather(k, rng, "hull", armour, a.distance_to(b), 0.6, {"ground": false, "streaks": 1, "smudges": 2, "scratches": 4, "streak_col": PropKit.OIL})
		k.pop()
	# head: the original's wide block, visor face, guns, antennae (a "scan" part)
	var hp := _u(0, 15, 0.5)
	var h := _pk(k, hp)
	var top := [_u(7, 20, -3), _u(7, 20, 6), _u(-7, 20, 6), _u(-7, 20, -3)]
	var mid := [_u(11, 15, -5), _u(11, 15, 8), _u(-11, 15, 8), _u(-11, 15, -5)]
	var hc := _u(0, 15, 1)
	for i in 4:
		var j := (i + 1) % 4
		h.push_tint(cream if i % 2 == 1 else armour)
		h.tri_out("hull", top[i], top[j], mid[j], hc)
		h.tri_out("hull", top[i], mid[j], mid[i], hc)
		h.pop_tint()
	h.push_tint(brown)
	h.poly("hull", [top[0], top[1], top[2], top[3]])
	h.pop_tint()
	# under-head facets down to the neck (the original's faces 14/19/1/7 etc.)
	var low := [_u(3, 10, 4), _u(3, 10, -3), _u(-3, 10, -3), _u(-3, 10, 4)]
	for i in 4:
		var j := (i + 1) % 4
		h.push_tint(dark.lightened(0.1))
		h.tri_out("hull", mid[i], mid[j], low[j], hc)
		h.tri_out("hull", mid[i], low[j], low[i], hc)
		h.pop_tint()
	# the red striped visor face from the head's front edge down to the waist (the original's ramp face)
	var vt0 := _u(-10.6, 15, -5.2)
	var vt1 := _u(10.6, 15, -5.2)
	var vb0 := _u(-3, 10, -3.2)
	var vb1 := _u(3, 10, -3.2)
	h.push_tint(Color(0.12, 0.02, 0.02))
	h.quad("grimy", vb0, vb1, vt1, vt0)
	h.quad("grimy", vt0, vt1, vb1, vb0)
	h.pop_tint()
	h.push_tint(Color(1.0, 0.12, 0.06))
	for st in 3:
		var t0 := 0.12 + st * 0.3
		var t1 := t0 + 0.14
		var a0 := vb0.lerp(vt0, t0) + Vector3(0, 0, -0.01)
		var a1 := vb1.lerp(vt1, t0) + Vector3(0, 0, -0.01)
		var c0 := vb0.lerp(vt0, t1) + Vector3(0, 0, -0.01)
		var c1 := vb1.lerp(vt1, t1) + Vector3(0, 0, -0.01)
		h.quad("glow", a0, a1, c1, c0)
		h.quad("glow", c0, c1, a1, a0)
	h.pop_tint()
	K.lamp(h, _u(0, 18, -3.5), Vector3(0, 0.2, -1), 0.04, Color(1.0, 0.3, 0.1), "glow_blink")
	for s: float in [-1.0, 1.0]:
		K.rod(h, "steel", _u(11 * s, 14, -2), _u(11 * s, 14, -9) + Vector3(0, 0, -0.1), 0.045, dark, 10)
		K.rod(h, "soot", _u(11 * s, 14, -9) + Vector3(0, 0, -0.1), _u(11 * s, 14, -9) + Vector3(0, 0, -0.14), 0.05, Color(0.1, 0.08, 0.06), 10)
		K.box(h, "hull", _u(11 * s, 14, 0), Vector3(0.14, 0.16, 0.4), armour.darkened(0.2), 0.02)
		K.rod(h, "steel", _u(5 * s, 20, 4), _u(6 * s, 20, 4) + Vector3(0, 0.45, 0.05), 0.008, dark, 4)
		K.box(h, "glow_blink", _u(6 * s, 20, 4) + Vector3(0, 0.46, 0.05), Vector3(0.02, 0.02, 0.02), Color(1.0, 0.2, 0.1), 0.0)
	h.push(PropKit.plane_xf(_u(0, 20, 1.5) + Vector3(0, 0.004, 0), Vector3.RIGHT, Vector3.UP))
	PropKit.digits(h, "52", 0, 0, 0.12, PropKit.STENCIL_Y, 0.0)
	ArchKit.smudge(h, rng, "hull", armour, K.SOOT, 0.2, -0.1, 0.2, 0.15, 0.002, 0.6)
	h.pop()
	var head := _part(h, "CERBER", "Head", hp, {"anim": "scan", "amp": 0.9, "speed": 0.6})
	# muzzle charge glows (the wind-up) on the head
	for s: float in [-1.0, 1.0]:
		var mp := _u(11 * s, 14, -9) + Vector3(0, 0, -0.17) - hp
		var ck := MeshKit.new()
		ck.push_tint(Color(1.0, 0.45, 0.15))
		ck.sphere("glow_soft", Vector3.ZERO, Vector3.ONE * 0.07, 4, 8)
		ck.pop_tint()
		var c := _part(ck, "CERBER", "Charge%s" % ("L" if s < 0 else "R"), mp, {"wind": true}, false)
		head.add_child(c)
	return {"fine": f, "fine_end": 40.0, "visibility_end": 220.0, "script": ANIM, "extras": [head]}


# ---------------------------------------------------------------------------------------------- DELTA
## The fortress's delta drone (M2_00, 1, 70 units up among the flak): a flat delta: front edge (+-10, 10, -20), nose
## underside (0, 0, -10), wing tips (+-30, 5, 20), tail (0, 5, 20) with a line to (0, 5, 30); a blue windscreen
## (colour 3). Remake: a battered delta-wing recon drone: faceted armour panels, a dusty blue sensor canopy,
## leading-edge armour, wing-tip lights, a jet nozzle with heat staining and a tail probe, scorch and flak damage.
static func delta(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.3)
	var f := K.fine_kit(k)
	var paint := K.M2_WALL.lerp(Color(0.4, 0.42, 0.4), 0.3)
	var under := paint.darkened(0.35)
	var v0 := _u(-10, 10, -20)
	var v1 := _u(10, 10, -20)
	var v2 := _u(0, 0, -10)
	var v3 := _u(0, 5, 20)
	var v4 := _u(30, 5, 20)
	var v5 := _u(-30, 5, 20)
	var ctr := _u(0, 5, 0)
	var top := [[v1, v0, v3, paint], [v1, v3, v4, paint.darkened(0.05)], [v3, v0, v5, paint.darkened(0.05)]]
	var bot := [[v1, v4, v2, under], [v0, v2, v5, under], [v3, v5, v2, under.darkened(0.1)], [v2, v4, v3, under.darkened(0.1)]]
	for fc in top + bot:
		k.push_tint(fc[3])
		k.tri_out("hull", fc[0], fc[1], fc[2], ctr)
		k.pop_tint()
	# windscreen (the original's colour 3 triangle v2, v0, v1): a dusty blue sensor canopy
	k.push_tint(Color(0.3, 0.42, 0.65))
	k.tri_out("grimy_glass", v2 + Vector3(0, 0.0, -0.01), v0 + Vector3(0, 0, -0.01), v1 + Vector3(0, 0, -0.01), ctr)
	k.pop_tint()
	K.beam(k, "steel", v0, v1, 0.05, 0.05, Color(0.2, 0.2, 0.2))
	K.beam(k, "steel", v0, v2, 0.04, 0.04, Color(0.2, 0.2, 0.2))
	K.beam(k, "steel", v1, v2, 0.04, 0.04, Color(0.2, 0.2, 0.2))
	# leading edges, panel seams, wing-tip lights
	for s: float in [-1.0, 1.0]:
		var vt := v4 if s > 0 else v5
		var vf := v1 if s > 0 else v0
		K.beam(k, "steel", vf, vt, 0.06, 0.03, Color(0.3, 0.3, 0.32), 0.004)
		for j in 3:
			var tt := (j + 1) / 4.0
			K.beam(f, "steel", vf.lerp(vt, tt) + Vector3(0, 0.012, 0), v3.lerp(vt, tt) + Vector3(0, 0.012, 0), 0.015, 0.006, paint.darkened(0.3), 0.0)
		K.lamp(k, vt + Vector3(0, 0, 0.02), Vector3(s, 0, 0), 0.04, Color(1.0, 0.15, 0.1) if s < 0 else Color(0.2, 1.0, 0.3), "glow_blink")
	# jet nozzle and the tail probe (the original's line to z 30)
	PropKit.nozzle(k, v3 + Vector3(0, 0.0, -0.1), Vector3.BACK, 0.12, 0.1, 0.2, Color(0.4, 0.6, 1.0))
	K.rod(k, "steel", v3 + Vector3(0, 0.0, 0.1), _u(0, 5, 30), 0.012, Color(0.25, 0.4, 0.25), 5)
	K.box(k, "glow_blink", _u(0, 5, 30), Vector3(0.025, 0.025, 0.025), Color(0.3, 1.0, 0.35), 0.0)
	# stencil, flak holes and scorches on the top
	f.push(PropKit.plane_xf(_u(0, 8, -6) + Vector3(0, 0.02, 0), Vector3.RIGHT, (v0 - v3).cross(v1 - v3).normalized() * -1.0))
	PropKit.digits(f, "619", 0, 0, 0.12, PropKit.STENCIL, 0.0)
	f.pop()
	k.push(PropKit.plane_xf(_u(10, 6, 12) + Vector3(0, 0.01, 0), Vector3.RIGHT, Vector3.UP))
	PropKit.scorch(k, 0.0, 0.0, 0.25, rng)
	for i in 5:
		K.box(f, "soot", Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.3, 0.3), 0.002), Vector3(0.03, 0.03, 0.004), Color(0.05, 0.05, 0.05), 0.0)
	k.pop()
	return {"fine": f, "fine_end": 50.0, "visibility_end": 300.0}


# ---------------------------------------------------------------------------------------------- FLYMEC01 / FLYMEC02
## M2_09's flying machine: FLYMEC01 (a compact boxy fuselage +-9 x -15..16, a dorsal ridge at 12 units, drooping
## swept wings to x +-30) morphs into FLYMEC02 (the same topology +-54 x -38..22, 30 high, no wings) as it comes
## in (actor 652). Remake: a battered courier drone that unfolds into a heavy hauler: shared livery (scorched
## ochre panels, black intakes, amber lift glows); FLYMEC01's scene carries FLYMEC02's art as "Big", and the morph
## grows the small one box-to-box into it (age_g2_anim.gd).
static func flymec01(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.3)
	var f := K.fine_kit(k)
	_flymec_body(k, f, rng, Model3D.load_model("FLYMEC01.3D"), true)
	# the destination's art as a hidden child "Big" (the morph target)
	var bk := K.grit(MeshKit.new(), 0.3)
	var bf := K.fine_kit(bk)
	_flymec_body(bk, bf, rng, Model3D.load_model("FLYMEC02.3D"), false)
	var big := Save.child_mesh(bk, "FLYMEC01", "big", 0.0, true, true)
	big.name = "Big"
	var bfm := Save.child_mesh(bf, "FLYMEC01", "big_fine", 60.0, false, true)
	bfm.name = "Fine"
	big.add_child(bfm)
	big.set_meta("src_box", _body_box(Model3D.load_model("FLYMEC01.3D")))
	big.set_meta("dst_box", _body_box(Model3D.load_model("FLYMEC02.3D")))
	return {"fine": f, "fine_end": 60.0, "visibility_end": 400.0, "script": ANIM, "extras": [big]}


static func flymec02(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.3)
	var f := K.fine_kit(k)
	_flymec_body(k, f, rng, Model3D.load_model("FLYMEC02.3D"), false)
	return {"fine": f, "fine_end": 60.0, "visibility_end": 500.0}


## The fuselage box of vertices 0..23 (no wings), metres.
static func _body_box(m: Model3D) -> AABB:
	var b := AABB(m.vertices[0] * U, Vector3.ZERO)
	for i in mini(24, m.vertices.size()):
		b = b.expand(m.vertices[i] * U)
	return b


static func _flymec_body(k: MeshKit, f: MeshKit, rng: RandomNumberGenerator, m: Model3D, wings: bool) -> void:
	var v := []
	for p in m.vertices:
		v.append(p * U)
	var box := _body_box(m)
	var ctr := box.get_center()
	var ochre := Color(0.8, 0.46, 0.1)
	var dark := Color(0.2, 0.22, 0.32)   # colour 0 draws the level's dark violet-blue in M2_09
	# the original's coloured faces (5/6/7 orange ramp, 3 the dorsal blue, 4 the orange rear), black faces as dark
	# intakes; the livery kept saturated under the wear (audit 2026-10-08: the dorsal was a dull grey-blue)
	for fi in m.faces.size():
		var idx: PackedInt32Array = m.faces[fi]
		if idx.size() < 3:
			continue
		var col := m.face_colors[fi]
		var c := dark if col == 0 else ({3: Color(0.1, 0.2, 0.72), 4: Color(0.92, 0.5, 0.06), 5: ochre.darkened(0.1), 6: ochre, 7: ochre.lightened(0.12)}.get(col, ochre) as Color)
		var pts := []
		for ii in idx:
			pts.append(v[ii])
		var centre: Vector3 = ctr
		if fi >= 18:   # the wings: thin plates
			K.plate(k, "hull", pts, 0.04, ochre.darkened(0.15))
			continue
		k.push_tint(c)
		for t in range(1, pts.size() - 1):
			k.tri_out("hull" if col != 0 else "grimy", pts[0], pts[t], pts[t + 1], centre)
		k.pop_tint()
	var size := box.size
	var sc := size.x / 1.25   # 1 for FLYMEC01's body width
	# canopy on the dorsal face, intake grilles, lift glows, nav lights, stencils
	var dors := box.get_center() + Vector3(0, size.y * 0.5, -size.z * 0.05)
	k.push_tint(Color(0.32, 0.36, 0.4))
	k.sphere("grimy_glass", dors + Vector3(0, -0.02 * sc, -size.z * 0.15), Vector3(size.x * 0.2, size.y * 0.12, size.z * 0.2), 5, 10)
	k.pop_tint()
	for s: float in [-1.0, 1.0]:
		var side := Vector3(box.position.x if s < 0 else box.end.x, ctr.y, ctr.z)
		k.push(PropKit.plane_xf(side + Vector3(0.01 * s, 0, 0), Vector3(0, 0, -s), Vector3(s, 0, 0)))
		PropKit.grille(k, -size.z * 0.15, 0.0, size.z * 0.3, size.y * 0.25, 0.0)
		PropKit.digits(k, "21" if s > 0 else "12", size.z * 0.25, size.y * 0.15, size.y * 0.2, PropKit.STENCIL, 0.0)
		ArchKit.smudge(k, rng, "hull", ochre, K.SOOT, size.z * 0.3, -size.y * 0.1, size.z * 0.15, size.y * 0.2, 0.002, 0.6)
		k.pop()
		K.lamp(k, Vector3(box.end.x * 0.9 if s > 0 else box.position.x * 0.9, ctr.y, box.position.z + 0.05), Vector3(s, 0, -1), 0.03 * sc, Color(1.0, 0.2, 0.1) if s < 0 else Color(0.2, 1.0, 0.3), "glow_blink")
	for p in [Vector3(-0.3, 0, -0.3), Vector3(0.3, 0, -0.3), Vector3(-0.3, 0, 0.3), Vector3(0.3, 0, 0.3)]:
		var lp := Vector3(ctr.x + p.x * size.x, box.position.y + 0.01, ctr.z + p.z * size.z)
		PropKit.nozzle(k, lp, Vector3.DOWN, 0.06 * sc, 0.08 * sc, 0.05 * sc, Color(1.0, 0.6, 0.2))
	PropKit.nozzle(k, Vector3(ctr.x, ctr.y, box.end.z), Vector3.BACK, 0.12 * sc, 0.1 * sc, 0.15 * sc, Color(1.0, 0.5, 0.2))
	K.rod(f, "steel", dors + Vector3(size.x * 0.2, 0.0, size.z * 0.2), dors + Vector3(size.x * 0.2, 0.3 * sc, size.z * 0.25), 0.008 * sc, dark, 4)
	if wings:
		for s: float in [-1.0, 1.0]:
			var tip := _u(30 * s, -5, 10)
			K.lamp(k, tip, Vector3(s, 0, 0), 0.025, Color(1.0, 0.85, 0.6), "glow_blink")
			K.beam(f, "steel", _u(10 * s, 0, -8), _u(29 * s, -5, 8), 0.03, 0.02, Color(0.25, 0.25, 0.25), 0.003)


# ---------------------------------------------------------------------------------------------- CONSIGNE / ETOURDIS
## CONSIGNE (an item, OBJ catalogue): an upright token 6 x 10 units with red side wings (+-3..+-5) and a green
## diamond in the middle. Remake: a left-luggage token: a worn red polymer tag in a steel frame with a key ring, a
## green crystal diamond chip set in its face, a bar code strip and scratches.
static func consigne(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.2)
	var f := K.fine_kit(k)
	var red := Color(0.62, 0.12, 0.08)
	K.box(k, "plastic", _u(0, 5, 0), Vector3(6 * U, 10 * U, 0.03), red, 0.01)
	for s: float in [-1.0, 1.0]:
		K.plate(k, "plastic", [_u(3 * s, 10, 0), _u(5 * s, 5, 0), _u(3 * s, 0, 0)], 0.025, red.darkened(0.15), Vector3.BACK)
	K.box(k, "steel", _u(0, 10, 0) + Vector3(0, 0.0, 0), Vector3(6 * U + 0.02, 0.025, 0.04), Color(0.4, 0.4, 0.4), 0.005)
	K.box(k, "steel", _u(0, 0, 0) + Vector3(0, 0.0, 0), Vector3(6 * U + 0.02, 0.025, 0.04), Color(0.4, 0.4, 0.4), 0.005)
	k.push(Transform3D(Basis(Vector3.UP, PI * 0.5), _u(0, 10, 0) + Vector3(0, 0.07, 0)))
	k.push_tint(Color(0.45, 0.45, 0.42))
	k.lathe("steel", [Vector2(0.05, -0.008), Vector2(0.058, 0.0), Vector2(0.05, 0.008)], 16, true)
	k.pop_tint()
	k.pop()
	K.plate(k, "glow_soft", [_u(3, 5, 0), _u(0, 8, 0), _u(-3, 5, 0), _u(0, 2, 0)], 0.05, Color(0.3, 0.9, 0.35), Vector3.BACK)
	for s: float in [-1.0, 1.0]:
		var z := 0.02 * s
		for i in 9:
			K.box(f, "matte", Vector3(-0.08 + i * 0.02, 0.06, z * 1.1), Vector3(0.006 + 0.006 * (i % 2), 0.05, 0.002), Color(0.1, 0.1, 0.1), 0.0)
	k.push(PropKit.plane_xf(Vector3(0, 0.3, -0.017), Vector3.LEFT, Vector3.FORWARD))
	PropKit.scratches(f, rng, 0, 0, 0.3, 0.5, 6, 0.0)
	k.pop()
	return {"fine": f, "fine_end": 20.0, "visibility_end": 80.0, "lods": false}


## ETOURDIS (an item, the AGE stunner): a faceted body (blue sides, ochre ridge, a brown back) from (+-1, 1, +-4) to
## the ridge at 9 units with side wedges to (+-5, 5), between two red wire triangles (+-5: (0, -5) -> (10, 0) ->
## (0, 5)). Remake: a hand stun emitter: a blue enamelled faceted head with a brass ridge, copper coils and a glowing
## core, inside a red-painted triangular roll cage, grip tape, a battery LED, chipped paint.
static func etourdis(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.grit(k, 0.2)
	var f := K.fine_kit(k)
	var m := Model3D.load_model("ETOURDIS.3D")
	var v := []
	for p in m.vertices:
		v.append(p * U)
	var ctr := _u(0, 4, 0)
	var cols := {5: Color(0.6, 0.45, 0.15), 7: Color(0.7, 0.55, 0.25), 3: Color(0.18, 0.28, 0.62), 4: Color(0.35, 0.22, 0.12)}
	for fi in m.faces.size():
		var idx: PackedInt32Array = m.faces[fi]
		if idx.size() < 3:
			continue
		k.push_tint(cols.get(m.face_colors[fi], Color(0.3, 0.3, 0.3)))
		for t in range(1, idx.size() - 1):
			k.tri_out("plastic" if m.face_colors[fi] == 3 else "steel", v[idx[0]], v[idx[t]], v[idx[t + 1]], ctr)
		k.pop_tint()
	# the red roll cage: the two wire triangles as painted tubes, cross bars
	for s: float in [-1.0, 1.0]:
		var a := _u(5 * s, 0, -5)
		var b := _u(5 * s, 10, 0)
		var c := _u(5 * s, 0, 5)
		for e in [[a, b], [b, c], [c, a]]:
			K.rod(k, "paint", e[0], e[1], 0.014, Color(0.6, 0.12, 0.08), 6)
	K.rod(k, "paint", _u(-5, 10, 0), _u(5, 10, 0), 0.012, Color(0.6, 0.12, 0.08), 6)
	K.rod(k, "rubber", _u(-5, 10, 0) + Vector3(0.1, 0, 0), _u(5, 10, 0) - Vector3(0.1, 0, 0), 0.02, Color(0.1, 0.1, 0.1), 6)
	# core glow and coils on the side wedges
	for s: float in [-1.0, 1.0]:
		K.sphere_tint(k, "glow", _u(3 * s, 4.5, 0), 0.025, Color(0.5, 0.75, 1.0))
		for i in 4:
			K.rod(f, "steel", _u(2 * s, 3.6 + i * 0.5, -0.8), _u(2 * s, 3.6 + i * 0.5, 0.8), 0.009, Color(0.7, 0.4, 0.2), 5)
	PropKit.led(f, 0.0, 0.4, Color(0.2, 1.0, 0.3), 0.012, 0.27)
	return {"fine": f, "fine_end": 20.0, "visibility_end": 80.0, "lods": false}
