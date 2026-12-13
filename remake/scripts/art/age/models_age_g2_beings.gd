extends RefCounted
## AGE art pass, group 2: the sprite models (no geometry in the original, only distance frames) remade in 3D in the
## remake look, like GE's animals: Beings CHEFSOLD, DOUANIER, DOUANE2, FOURBE, FOURBE2; creatures CRABE, CRABE2,
## CLOPORT, CRAPAUD, ESCARGO, FISH, FISH2; plants / crystals CHARDON, CRISTAU; the countdown digit COMREB and the
## flak burst DCA1. Each is a set of part MeshInstance3Ds under Detail, named by animation role (see
## age_g2_sprite.gd), built facing -Z with the base at the object's position (the frames' bottom-centre anchor),
## sized on the frames (focal 200: the close frame 56 x 66 px is ~1.73 m high) and coloured after them. The root
## stays a SpriteBillboard, so F2 shows the original frames.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const CreatureKit := preload("res://scripts/art/creature_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")
const K := preload("res://scripts/art/age/age_g2_kit.gd")
const Save := preload("res://scripts/art/age/age_g2_save.gd")

const MODELS := {
	"CRABE": "crabe",
	"CRABE2": "crabe2",
	"CLOPORT": "cloport",
	"CRAPAUD": "crapaud",
	"ESCARGO": "escargo",
	"FISH": "fish",
	"FISH2": "fish2",
	"FOURBE": "fourbe",
	"FOURBE2": "fourbe2",
	"DOUANIER": "douanier",
	"DOUANE2": "douane2",
	"CHEFSOLD": "chefsold",
	"CHARDON": "chardon",
	"CRISTAU": "cristau",
	"COMREB": "comreb",
	"DCA1": "dca1",
}

const EYE_RED := Color(1.0, 0.1, 0.05)


## A kit for one part: draw in model space; the part node is put at `pivot`.
static func _pk(pivot: Vector3, grit := true, grade := 0.22) -> CreatureKit:
	var k := CreatureKit.new()
	if grit:
		K.grit(k, grade)
	k.push(Transform3D(Basis.IDENTITY, -pivot))
	return k


static func _add(model: String, parent: Node3D, name: String, k: MeshKit, pivot: Vector3, metas := {}, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var mesh := k.commit(Save.materials(), false)
	Save.save_res(mesh, "%s_%s.res" % [model.to_lower(), name.to_lower()])
	mi.mesh = mesh
	mi.position = pivot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m in metas:
		mi.set_meta(m, metas[m])
	parent.add_child(mi)
	return mi


## Moves a part under another part (keeps its model-space place).
static func _nest(child: Node3D, parent: Node3D) -> void:
	child.get_parent().remove_child(child)
	child.position -= parent.position
	parent.add_child(child)


static func _detail() -> Node3D:
	var d := Node3D.new()
	d.name = "Detail"
	return d


static func _ball(k: MeshKit, key: String, c: Vector3, r: Vector3, col: Color, rings := 6, segs := 12) -> void:
	k.push_tint(col)
	k.sphere(key, c, r, rings, segs)
	k.pop_tint()


static func _spike(k: CreatureKit, base: Vector3, dir: Vector3, l: float, r: float, c0: Color, c1: Color, key := "cr_horn") -> void:
	k.horn(key, [base, base + dir.normalized() * l * 0.5, base + dir.normalized() * l], r, c0, c1, 6)


## A sharp spine / tooth / bristle (NPC pass 3): two tapered rods to a fine point (the horn-based _spike keeps a
## 2 cm blunt tip), colours c0 at the root -> c1 at the tip.
static func _spine(k: MeshKit, base: Vector3, dir: Vector3, l: float, r: float, c0: Color, c1: Color, key := "cr_horn", segs := 5) -> void:
	var dn := dir.normalized()
	var mid := base + dn * l * 0.5
	k.push_tint(c0)
	k.rod(key, base, mid, r, segs, false, r * 0.55)
	k.pop_tint()
	k.push_tint(c1)
	k.rod(key, mid, base + dn * l, r * 0.55, segs, false, 0.0008)
	k.pop_tint()


## A jointed leg (tube through the points, tapered) with a claw tip.
static func _leg(k: CreatureKit, pts: Array, r0: float, r1: float, col: Color, tip: Color, key := "cr_chitin") -> void:
	var radii := []
	for i in pts.size():
		radii.append(lerpf(r0, r1, float(i) / (pts.size() - 1)))
	k.push_tint(col)
	k.tube(key, pts, radii, 7, true)
	k.pop_tint()
	for i in range(1, pts.size() - 1):
		_ball(k, key, pts[i], Vector3.ONE * radii[i] * 1.25, col.darkened(0.15), 4, 7)
	var a: Vector3 = pts[pts.size() - 2]
	var b: Vector3 = pts[pts.size() - 1]
	_spike(k, b, b - a, 0.08, r1, tip, tip.darkened(0.4))


static func _eye(k: CreatureKit, p: Vector3, dir: Vector3, r: float, iris: Color) -> void:
	k.eye(p, dir, r, iris, Color(0.08, 0.06, 0.05), false)


# ---------------------------------------------------------------------------------------------- CRABE / CRABE2
## The crab (M1_00 5 CRABE, M4_00 7 CRABE2; frames: an orange-brown crab, claws raised, red mouth plate, eye
## stalks, eight legs). Remake: a heavy armoured shore crab: ridged, pitted carapace with barnacle nodules and old
## scars, red mouth plate with mandibles, eye stalks, two big claws (moving fingers) and eight jointed legs.
static func crabe(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _crab("CRABE", rng, Color(0.95, 0.44, 0.03))


static func crabe2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _crab("CRABE2", rng, Color(0.9, 0.5, 0.08))


static func _crab(model: String, rng: RandomNumberGenerator, shell: Color) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame: ~1.25 m across, the shell high (0.62..1.19 m) on thin legs
	# that hang down to the ground; the -X claw raised and arched over the top of the shell, the +X claw held low in
	# front under the face, curled inwards; big pale eyes at the outer front corners of the shell, a pale brow band
	# between them, a dark face with pale mouthparts, the red mouth plate. Deep orange with dark brown shading.
	var d := _detail()
	var cy := 0.88
	var dark := Color(shell.r * 0.5, shell.g * 0.3, shell.b * 0.3)
	var deep := Color(shell.r * 0.72, shell.g * 0.5, shell.b * 0.4)
	var joint := Color(0.34, 0.18, 0.3)
	var pale := Color(0.9, 0.84, 0.86)
	var b := _pk(Vector3(0, cy, 0), true, 0.05)
	# carapace: a broad flattened dome (wider than deep), a darker rim and underside, a lighter crown
	_ball(b, "cr_chitin", Vector3(0, cy, 0.03), Vector3(0.54, 0.27, 0.4), deep, 9, 22)
	_ball(b, "cr_chitin", Vector3(0, cy - 0.09, 0.03), Vector3(0.5, 0.17, 0.37), dark, 6, 18)
	_ball(b, "cr_chitin", Vector3(0, cy + 0.07, 0.07), Vector3(0.4, 0.18, 0.3), shell, 7, 16)
	# the frame's lighter front lobes either side of the face, dark grooves between the carapace regions
	for s: float in [-1.0, 1.0]:
		_ball(b, "cr_chitin", Vector3(0.24 * s, cy + 0.02, -0.26), Vector3(0.2, 0.15, 0.12), shell.lightened(0.06), 6, 12)
		b.push_tint(dark.darkened(0.3))
		b.tube("cr_chitin", [Vector3(0.1 * s, cy + 0.2, -0.24), Vector3(0.16 * s, cy + 0.24, -0.06), Vector3(0.2 * s, cy + 0.2, 0.16), Vector3(0.3 * s, cy + 0.08, 0.3)], [0.008, 0.011, 0.01, 0.007], 4)
		b.tube("cr_chitin", [Vector3(0.36 * s, cy + 0.12, -0.2), Vector3(0.48 * s, cy + 0.06, -0.02), Vector3(0.45 * s, cy + 0.02, 0.2)], [0.007, 0.009, 0.006], 4)
		b.pop_tint()
	# a serrated rim: small spines round the front edge
	for i in 9:
		var a := lerpf(-1.3, 1.3, i / 8.0)
		var p := Vector3(sin(a) * 0.53, cy + 0.0, 0.03 - cos(a) * 0.38)
		_spike(b, p, Vector3(sin(a), 0.15, -cos(a) * 0.6), 0.05, 0.018, shell.lightened(0.15), dark)
	# pits, barnacles and grit over the shell
	for i in 26:
		var a2 := rng.randf() * TAU
		var rr := sqrt(rng.randf()) * 0.85
		var p2 := Vector3(cos(a2) * rr * 0.46, 0.0, sin(a2) * rr * 0.34 + 0.05)
		p2.y = cy + 0.26 * sqrt(maxf(0.0, 1.0 - (p2.x / 0.52) ** 2 - ((p2.z - 0.03) / 0.4) ** 2)) - 0.01
		var bar := i % 4 == 0
		_ball(b, "cr_horn" if bar else "cr_chitin", p2, Vector3(0.024, 0.016, 0.024) * rng.randf_range(0.7, 1.5), Color(0.8, 0.74, 0.62) if bar else dark, 3, 6)
	# a pale old scar across the shell
	b.push_tint(shell.lightened(0.35))
	b.tube("cr_chitin", [Vector3(-0.26, cy + 0.17, -0.06), Vector3(-0.05, cy + 0.21, 0.04), Vector3(0.18, cy + 0.17, 0.14)], [0.008, 0.011, 0.007], 5)
	b.pop_tint()
	# the frame's pale brow band along the front edge, from eye to eye
	b.push_tint(pale)
	b.tube("cr_chitin", [Vector3(-0.42, cy + 0.12, -0.22), Vector3(-0.2, cy + 0.17, -0.34), Vector3(0.0, cy + 0.175, -0.36), Vector3(0.2, cy + 0.17, -0.34), Vector3(0.42, cy + 0.12, -0.22)], [0.026, 0.032, 0.034, 0.032, 0.026], 6)
	b.pop_tint()
	# face: a dark recess with pale mouthparts (the frame's lilac-white bars), the red mouth plate under it
	_ball(b, "cr_mouth", Vector3(0, cy + 0.02, -0.37), Vector3(0.14, 0.09, 0.05), Color(0.16, 0.06, 0.04), 5, 10)
	for i in 4:
		var x := lerpf(-0.06, 0.06, i / 3.0)
		b.push_tint(Color(0.82, 0.76, 0.86) if i % 3 != 0 else Color(0.3, 0.18, 0.24))
		b.tube("cr_chitin", [Vector3(x, cy + 0.08, -0.405), Vector3(x * 1.1, cy + 0.0, -0.415), Vector3(x * 1.2, cy - 0.04, -0.405)], [0.012, 0.012, 0.008], 4)
		b.pop_tint()
	_ball(b, "cr_mouth", Vector3(0, cy - 0.12, -0.33), Vector3(0.2, 0.08, 0.06), Color(0.9, 0.05, 0.03), 5, 12)
	_ball(b, "cr_horn", Vector3(0, cy - 0.11, -0.39), Vector3(0.015, 0.015, 0.01), Color(0.95, 0.9, 0.9), 3, 5)
	for s: float in [-1.0, 1.0]:
		_spike(b, Vector3(0.08 * s, cy - 0.04, -0.4), Vector3(-0.3 * s, -0.5, -1.0), 0.07, 0.014, Color(0.3, 0.15, 0.08), Color(0.1, 0.06, 0.04))
	# underside plates (seen between the hanging legs)
	for i in 4:
		_ball(b, "cr_chitin", Vector3(0, cy - 0.2 + i * 0.0, -0.15 + i * 0.1), Vector3(0.22 - i * 0.03, 0.04, 0.05), dark.lightened(0.1 * (i % 2)), 4, 10)
	_add(model, d, "Body", b, Vector3(0, cy, 0))
	# eyes: big pale bulbs on short stalks at the outer front corners of the shell (the frame's white / lilac eyes)
	for s: float in [-1.0, 1.0]:
		var piv := Vector3(0.38 * s, cy + 0.1, -0.26)
		var e := _pk(piv, true, 0.05)
		_leg(e, [piv, piv + Vector3(0.02 * s, 0.04, -0.02), piv + Vector3(0.04 * s, 0.07, -0.03)], 0.035, 0.03, deep, deep)
		_ball(e, "cr_eye", piv + Vector3(0.05 * s, 0.1, -0.05), Vector3(0.075, 0.055, 0.06), Color(0.93, 0.9, 0.95), 6, 10)
		_ball(e, "cr_eye", piv + Vector3(0.06 * s, 0.1, -0.105), Vector3(0.026, 0.03, 0.012), Color(0.03, 0.02, 0.02), 4, 6)
		_ball(e, "cr_chitin", piv + Vector3(0.05 * s, 0.145, -0.04), Vector3(0.07, 0.025, 0.05), deep, 4, 8)   # lid
		_add(model, d, "Stalk%s" % ("L" if s < 0 else "R"), e, piv)
	# claws: the -X one raised and arched over the shell, the pincer turned inwards above it; the +X one held low in
	# front under the face, the pincer curled inwards. The moving finger as its own part.
	for s: float in [-1.0, 1.0]:
		var up := s < 0.0
		var sh := Vector3(0.4 * s, cy - 0.02, -0.2)
		var arm := _pk(sh, true, 0.05)
		var el: Vector3
		var wr: Vector3
		if up:
			el = sh + Vector3(0.2 * s, 0.25, -0.04)
			wr = el + Vector3(-0.05 * s, 0.24, 0.0)
		else:
			el = sh + Vector3(0.16 * s, -0.28, -0.14)
			wr = el + Vector3(-0.17 * s, -0.17, -0.06)
		_leg(arm, [sh, el, wr], 0.085, 0.072, shell, shell)
		for jp: Vector3 in [el, wr]:
			_ball(arm, "cr_chitin", jp, Vector3.ONE * 0.085, joint, 4, 8)
			arm.push_tint(joint.darkened(0.3))
			arm.tube("cr_chitin", [jp + Vector3(-0.07, 0, -0.04), jp + Vector3(0.07, 0, -0.04)], [0.01, 0.01], 4)
			arm.pop_tint()
		# the pincer hand: a swollen palm turned inwards, the fixed finger curling, pale teeth along its edge
		var hc := wr + Vector3(-0.16 * s, 0.04 if up else 0.0, 0.0 if up else -0.03)
		var fdir := Vector3(-1.0 * s, -0.45 if up else 0.2, -0.1)
		_ball(arm, "cr_chitin", hc, Vector3(0.18, 0.11, 0.11), shell.lightened(0.05), 7, 14)
		_ball(arm, "cr_chitin", hc + Vector3(0, 0.065, 0), Vector3(0.16, 0.04, 0.085), shell.lightened(0.2), 4, 10)
		_ball(arm, "cr_chitin", hc + Vector3(0, -0.06, 0), Vector3(0.15, 0.04, 0.09), dark, 4, 10)
		arm.push_tint(joint)
		arm.tube("cr_chitin", [hc + Vector3(0.11 * s, 0.0, -0.08), hc + Vector3(-0.1 * s, 0.02, -0.095)], [0.012, 0.01], 4)
		arm.pop_tint()
		for i in 5:
			_ball(arm, "cr_horn", hc + Vector3(rng.randf_range(-0.12, 0.12), 0.08, rng.randf_range(-0.06, 0.06)), Vector3.ONE * 0.012, Color(0.78, 0.7, 0.55), 3, 5)
		_spike(arm, hc + Vector3(-0.17 * s, -0.03, 0.0), fdir, 0.22, 0.06, shell, Color(0.3, 0.12, 0.04))
		for i in 4:
			_ball(arm, "cr_horn", hc + Vector3((-0.2 - i * 0.035) * s, -0.04 + fdir.y * i * 0.03, 0.0), Vector3.ONE * 0.009, Color(0.9, 0.85, 0.7), 3, 5)
		var arm_node := _add(model, d, "Arm%s" % ("L" if s < 0 else "R"), arm, sh)
		var fp := hc + Vector3(-0.15 * s, 0.07, 0.0)
		var fk := _pk(fp, true, 0.05)
		_spike(fk, fp, Vector3(-1.0 * s, 0.3 if up else 0.55, -0.05), 0.24, 0.055, shell.lightened(0.05), Color(0.25, 0.1, 0.04))
		var claw := _add(model, d, "Claw%s" % ("L" if s < 0 else "R"), fk, fp, {"side": -s, "phase": 0.5 + s * 0.3})
		_nest(claw, arm_node)
	# eight thin legs, four a side, hanging from the shell sides down to the ground (purple-brown joint bands, black
	# tips); alternate legs share one part per side (two gait groups a side)
	for s: float in [-1.0, 1.0]:
		for g in 2:
			var gp := Vector3(0.42 * s, cy - 0.1, 0.08)
			var lk := _pk(gp, true, 0.05)
			for i in range(g, 4, 2):
				var piv := Vector3(0.42 * s, cy - 0.1, -0.12 + i * 0.1)
				var out := Vector3(s, 0, -0.35 + i * 0.25).normalized()
				var knee := piv + out * 0.16 + Vector3(0, 0.03, 0)
				var foot := piv + out * 0.26 + Vector3(0, -cy + 0.17, 0)
				var mid := knee.lerp(foot, 0.5) + out * 0.035
				_leg(lk, [piv, knee, mid, foot], 0.042, 0.02, shell.darkened(0.08), Color(0.06, 0.04, 0.05))
				for jp: Vector3 in [knee, mid]:
					_ball(lk, "cr_chitin", jp, Vector3.ONE * 0.04, joint, 3, 6)
				# bristles on the shins
				for c in 3:
					var bp: Vector3 = mid.lerp(foot, 0.2 + c * 0.25)
					_spike(lk, bp, out + Vector3(0, -0.4, 0), 0.03, 0.006, dark, dark.darkened(0.4))
			var even: bool = (g == 0) == (s > 0.0)
			_add(model, d, "Leg%s%d" % ["L" if s < 0 else "R", g], lk, gp, {"phase": 0.0 if even else 0.5, "side": s})
	return {"sprite_detail": d, "rig": "creature", "idle_style": 0, "ground_lock": true}


# ---------------------------------------------------------------------------------------------- CLOPORT
## The giant woodlouse of M4_00 (9 placed; frames: a brown segmented bug reared up towards the viewer, red eyes,
## long antennae, many legs). Remake: a rearing armoured isopod: overlapping dorsal plates with pale rims, pitted
## and dusty, a head shield with red compound eyes and mandibles, two whip antennae, fourteen legs, tail uropods.
static func cloport(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame: ~1.44 m high, reared upright, belly to the viewer; a chestnut
	# carapace with tan rims, a red rim round the head shield running down the body sides, big pale eyes ringed red,
	# the pale-ringed oval belly plate, many thin tan legs splayed out sideways (curled tips, dark joints), curled
	# antennae, the body narrowing to a forked tail standing on the ground.
	var model := "CLOPORT"
	var d := _detail()
	var chest := Color(0.52, 0.27, 0.1)
	var band := Color(0.2, 0.1, 0.05)
	var rim := Color(0.88, 0.7, 0.45)
	var red := Color(0.86, 0.1, 0.04)
	var leg_c := Color(0.8, 0.62, 0.38)
	var cy := 0.55
	var b := _pk(Vector3(0, cy, 0), true, 0.06)
	# the body rears up: plates along a curve from the tail (low, +Z) to the head (high, -Z), chestnut plates with
	# pale tan rims and dark joints between them, pits
	var segs := 9
	for i in segs:
		var t := float(i) / (segs - 1)
		var c := Vector3(0, lerpf(0.26, 1.02, t), lerpf(0.3, 0.0, t * t))
		var w := lerpf(0.16, 0.4, smoothstep(0.0, 0.8, t)) * (0.8 if i == segs - 1 else 1.0)
		b.push(Transform3D(Basis(Vector3.RIGHT, -lerpf(0.9, 1.45, t)), c))
		_ball(b, "cr_chitin", Vector3.ZERO, Vector3(w, 0.12, 0.12), chest if i % 2 == 0 else chest.darkened(0.2), 6, 14)
		_ball(b, "cr_chitin", Vector3(0, 0, 0.07), Vector3(w * 1.05, 0.075, 0.04), band, 4, 14)
		_ball(b, "cr_chitin", Vector3(0, 0.02, -0.07), Vector3(w * 0.98, 0.045, 0.03), rim.darkened(0.1), 4, 14)
		for j in 3:
			_ball(b, "cr_horn", Vector3(rng.randf_range(-w * 0.6, w * 0.6), rng.randf_range(-0.05, 0.05), -0.11), Vector3.ONE * 0.014, band, 3, 5)
		b.pop()
	# the red side rims (the frame's red outline down the upper body)
	for s: float in [-1.0, 1.0]:
		b.push_tint(red)
		b.tube("cr_chitin", [Vector3(0.3 * s, 1.08, -0.1), Vector3(0.38 * s, 0.95, -0.1), Vector3(0.36 * s, 0.8, -0.07), Vector3(0.3 * s, 0.66, -0.04)], [0.03, 0.034, 0.028, 0.015], 5)
		b.pop_tint()
	# the belly towards the viewer: an orange-brown oval plate in the frame's pale ring, dark ribs across it
	_ball(b, "cr_skin", Vector3(0, 0.7, -0.13), Vector3(0.17, 0.27, 0.1), Color(0.72, 0.42, 0.14), 6, 12)
	_ball(b, "cr_skin", Vector3(0, 0.72, -0.2), Vector3(0.08, 0.13, 0.04), Color(0.9, 0.55, 0.15), 4, 8)
	for i in 20:
		var a := TAU * i / 20.0
		_ball(b, "cr_horn", Vector3(sin(a) * 0.16, 0.7 + cos(a) * 0.25, -0.2 + absf(sin(a)) * 0.05), Vector3(0.032, 0.032, 0.028), rim.lightened(0.15), 3, 6)
	for i in 5:
		var y := 0.56 + i * 0.07
		b.push_tint(band)
		b.tube("cr_skin", [Vector3(-0.1, y, -0.215), Vector3(0, y - 0.012, -0.228), Vector3(0.1, y, -0.215)], [0.01, 0.012, 0.01], 4)
		b.pop_tint()
	# the forked tail: two dark legs-like uropods down to the ground with a gap between them
	for s: float in [-1.0, 1.0]:
		b.push_tint(band.lightened(0.1))
		b.tube("cr_chitin", [Vector3(0.06 * s, 0.34, 0.12), Vector3(0.11 * s, 0.2, 0.02), Vector3(0.14 * s, 0.08, -0.04), Vector3(0.15 * s, 0.01, -0.06)], [0.05, 0.04, 0.03, 0.02], 6)
		b.pop_tint()
		_ball(b, "cr_horn", Vector3(0.15 * s, 0.02, -0.07), Vector3(0.035, 0.02, 0.05), rim, 3, 6)
	_add(model, d, "Body", b, Vector3(0, cy, 0))
	# head: shield with the red rim, big pale eyes ringed red with dark pupils, mandibles
	var hp := Vector3(0, 1.16, -0.08)
	var h := _pk(hp, true, 0.06)
	_ball(h, "cr_chitin", hp + Vector3(0, 0.02, -0.02), Vector3(0.27, 0.16, 0.15), chest.darkened(0.05), 6, 14)
	_ball(h, "cr_chitin", hp + Vector3(0, -0.06, -0.1), Vector3(0.12, 0.1, 0.08), band, 4, 10)
	h.push_tint(red)
	var arc := []
	var rads := []
	for i in 9:
		var a := lerpf(-1.8, 1.8, i / 8.0)
		arc.append(hp + Vector3(sin(a) * 0.27, 0.03 + cos(a) * 0.16, -0.06 - cos(a) * 0.02))
		rads.append(0.038)
	h.tube("cr_chitin", arc, rads, 6)
	h.pop_tint()
	h.push_tint(rim)
	h.tube("cr_chitin", [hp + Vector3(-0.06, 0.15, -0.13), hp + Vector3(0, 0.17, -0.15), hp + Vector3(0.06, 0.15, -0.13)], [0.012, 0.014, 0.012], 4)
	h.pop_tint()
	for s: float in [-1.0, 1.0]:
		_torus(h, hp + Vector3(0.115 * s, 0.04, -0.15), Vector3(0, 0, -1), 0.07, 0.016, red)
		_ball(h, "cr_eye", hp + Vector3(0.115 * s, 0.04, -0.14), Vector3(0.075, 0.06, 0.05), Color(0.93, 0.88, 0.86), 5, 10)
		_ball(h, "cr_eye", hp + Vector3(0.12 * s, 0.03, -0.185), Vector3(0.03, 0.03, 0.012), Color(0.12, 0.05, 0.03), 4, 8)
		_ball(h, "cr_chitin", hp + Vector3(0.115 * s, 0.1, -0.14), Vector3(0.08, 0.025, 0.05), chest.darkened(0.2), 4, 8)   # lid
	var jaw := _pk(hp + Vector3(0, -0.12, -0.12), true, 0.06)
	for s: float in [-1.0, 1.0]:
		_spike(jaw, hp + Vector3(0.05 * s, -0.13, -0.14), Vector3(-0.4 * s, -0.6, -1.0), 0.12, 0.025, rim.darkened(0.2), Color(0.12, 0.06, 0.03))
	var head := _add(model, d, "Head", h, hp)
	var jn := _add(model, d, "Jaw", jaw, hp + Vector3(0, -0.12, -0.12))
	_nest(jn, head)
	# curled orange-tan antennae
	for s: float in [-1.0, 1.0]:
		var ap := hp + Vector3(0.12 * s, 0.14, -0.1)
		var ak := _pk(ap, true, 0.06)
		var pts := [ap]
		var p := ap
		var dir := Vector3(0.5 * s, 0.85, -0.2).normalized()
		for i in 7:
			dir = (dir + Vector3(0.22 * s, -0.16, 0.0)).normalized()
			p += dir * 0.05
			pts.append(p)
		_leg(ak, pts, 0.014, 0.006, Color(0.85, 0.48, 0.12), Color(0.95, 0.75, 0.35))
		var an := _add(model, d, "Stalk%s" % ("L" if s < 0 else "R"), ak, ap)
		_nest(an, head)
	# legs: seven a side out of the body sides, thin and splayed out sideways, curled tips; the lowest pair down to
	# the ground
	for s: float in [-1.0, 1.0]:
		for g in 2:
			var gp := Vector3(0.3 * s, 0.66, 0.06)
			var lk := _pk(gp, true, 0.06)
			for i in range(g, 7, 2):
				var t := (i + 0.5) / 7.0
				var piv := Vector3(lerpf(0.18, 0.34, t) * s, lerpf(0.36, 1.04, t), lerpf(0.2, -0.04, t))
				var lift := lerpf(-0.05, 0.12, t)
				var knee := piv + Vector3(0.17 * s, 0.07 + lift + rng.randf_range(-0.03, 0.03), -0.05)
				var ank := knee + Vector3(0.15 * s, -0.08 + lift * 0.4, -0.05)
				var tip := ank + Vector3(0.05 * s, -0.12, -0.03)
				if i < 1:
					ank = Vector3(piv.x + 0.3 * s, 0.12, piv.z - 0.06)
					tip = Vector3(piv.x + 0.36 * s, 0.03, piv.z - 0.08)
				_leg(lk, [piv, knee, ank, tip], 0.026, 0.012, leg_c, band)
				for jp: Vector3 in [knee, ank]:
					_ball(lk, "cr_chitin", jp, Vector3.ONE * 0.026, band, 3, 6)
				# a curled hook at the tip, a few bristles
				_spike(lk, tip, Vector3(-0.3 * s, -0.6, -0.3), 0.05, 0.008, leg_c.lightened(0.2), band)
				_spike(lk, knee.lerp(ank, 0.5), Vector3(0, 1, -0.2), 0.03, 0.005, rim, band)
			_add(model, d, "Leg%s%d" % ["L" if s < 0 else "R", g], lk, gp, {"phase": 0.5 * g + (0.5 if s > 0 else 0.0), "side": s})
	return {"sprite_detail": d, "rig": "creature", "idle_style": 0, "ground_lock": true}


## A ring round `axis` (eye rims) on a creature kit.
static func _torus(k: MeshKit, c: Vector3, axis: Vector3, R: float, r: float, col: Color, segs := 14) -> void:
	var ax := axis.normalized()
	var e1 := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var e2 := ax.cross(e1)
	var pts := []
	var radii := []
	for i in segs + 1:
		var a := TAU * i / segs
		pts.append(c + (e1 * cos(a) + e2 * sin(a)) * R)
		radii.append(r)
	k.push_tint(col)
	k.tube("cr_chitin", pts, radii, 5, false)
	k.pop_tint()


# ---------------------------------------------------------------------------------------------- CRAPAUD
## The desert toad of M4_00 (6 placed; frames: a squat orange lumpy creature, a wide grin full of teeth, short dark
## legs). Remake: a huge warty toad: a lumpy leathery body with glandular ridges, eye turrets, a wide lower jaw
## with teeth, a throat sac, four stubby clawed legs, dust caked on the lower body.
static func crapaud(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	# sized on the close frame: ~1.44 m wide, ~1.15 m high, saturated orange; a big flat face plate with the
	# toothy mouth slot, a crown of knobs along the top, small eyes in the side bulges, short black legs
	var model := "CRAPAUD"
	var d := _detail()
	var skin := Color(0.92, 0.42, 0.01)
	var belly := Color(0.74, 0.3, 0.01)
	var cy := 0.66
	var b := _pk(Vector3(0, cy, 0), true, 0.05)
	_ball(b, "cr_skin", Vector3(0, cy + 0.04, 0.06), Vector3(0.6, 0.38, 0.48), skin, 10, 20)
	_ball(b, "cr_skin", Vector3(0, cy - 0.2, 0.0), Vector3(0.72, 0.24, 0.5), belly, 8, 18)
	# side bulges (cheeks) with the small eyes
	for s: float in [-1.0, 1.0]:
		_ball(b, "cr_skin", Vector3(0.5 * s, cy - 0.02, -0.18), Vector3(0.2, 0.2, 0.22), skin.lightened(0.05), 6, 10)
		# the frame's tall oval eye sockets high on the cheeks: a dark rim, an orange eyeball, a black slit
		_ball(b, "cr_skin", Vector3(0.42 * s, cy + 0.12, -0.45), Vector3(0.075, 0.11, 0.05), skin.darkened(0.55), 5, 10)
		_ball(b, "cr_eye", Vector3(0.42 * s, cy + 0.12, -0.475), Vector3(0.055, 0.09, 0.04), Color(1.0, 0.62, 0.1), 5, 10)
		_ball(b, "cr_eye", Vector3(0.42 * s, cy + 0.12, -0.512), Vector3(0.012, 0.065, 0.008), Color(0.05, 0.02, 0.01), 3, 6)
		_ball(b, "cr_skin", Vector3(0.42 * s, cy + 0.215, -0.46), Vector3(0.09, 0.035, 0.05), skin.lightened(0.08), 4, 8)
	# a crown of knobs along the top rim, warts over the back
	for i in 7:
		var x := lerpf(-0.48, 0.48, i / 6.0)
		var kr := 0.075 + absf(x) * 0.09
		_ball(b, "cr_skin", Vector3(x, cy + 0.33 - absf(x) * 0.12, -0.24 + absf(x) * 0.08), Vector3.ONE * kr, skin.lightened(0.08), 6, 10)
		_ball(b, "cr_skin", Vector3(x - 0.02, cy + 0.33 - absf(x) * 0.12 + kr * 0.7, -0.26 + absf(x) * 0.08 - kr * 0.4), Vector3.ONE * kr * 0.28, Color(1.0, 0.82, 0.5), 3, 5)
	for i in 26:
		var a := rng.randf() * TAU
		var e := rng.randf_range(0.0, 1.2)
		var p := Vector3(cos(a) * cos(e) * 0.6, cy + 0.04 + sin(e) * 0.38, 0.06 + absf(sin(a)) * cos(e) * 0.48)
		_ball(b, "cr_skin", p, Vector3.ONE * rng.randf_range(0.03, 0.07), skin.lightened(rng.randf_range(-0.15, 0.2)), 4, 7)
	# the face plate: a broad flat front, darker brow ridge, the mouth slot with the upper teeth
	_ball(b, "cr_skin", Vector3(0, cy + 0.02, -0.42), Vector3(0.46, 0.3, 0.09), skin.lightened(0.06), 6, 14)
	# dark cracks and creases across the face plate (the frame's brown lines), pale highlights on the bumps
	for i in 9:
		var p0 := Vector3(rng.randf_range(-0.4, 0.4), cy + rng.randf_range(0.0, 0.26), -0.5)
		var p1 := p0 + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.06, 0.06), 0.0)
		var p2 := p1 + Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.05, 0.05), 0.0)
		for q: Vector3 in [p0, p1, p2]:
			q.z = -0.42 - 0.085 * sqrt(maxf(0.0, 1.0 - (q.x / 0.46) ** 2 - ((q.y - cy - 0.02) / 0.3) ** 2))
		b.push_tint(skin.darkened(0.45))
		b.tube("cr_skin", [p0 + Vector3(0, 0, -0.005), p1 + Vector3(0, 0, -0.005), p2 + Vector3(0, 0, -0.005)], [0.006, 0.008, 0.004], 4)
		b.pop_tint()
	_ball(b, "cr_mouth", Vector3(0, cy - 0.06, -0.47), Vector3(0.38, 0.12, 0.06), Color(0.04, 0.015, 0.01), 4, 12)
	# the upper teeth: big, irregular, yellowed pegs (some broken), as the frame's jagged white row
	var tx := -0.3
	while tx < 0.31:
		var tl := rng.randf_range(0.07, 0.15) * (1.0 - absf(tx) * 0.9)
		var tw := rng.randf_range(0.022, 0.034)
		_spike(b, Vector3(tx, cy + 0.04, -0.55 + absf(tx) * 0.1), Vector3(rng.randf_range(-0.15, 0.15), -1, -0.1), tl, tw, Color(0.95, 0.92, 0.8), Color(0.78, 0.7, 0.52))
		tx += rng.randf_range(0.055, 0.085)
	_add(model, d, "Body", b, Vector3(0, cy, 0))
	# lower jaw: the lower lip of the face plate with the lower teeth, the throat sac under it
	var jp := Vector3(0, cy - 0.14, -0.3)
	var j := _pk(jp, true, 0.05)
	# the frame's wide lower lip: a flat plate flaring out to the sides under the face, cracked, darker below
	_ball(j, "cr_skin", Vector3(0, cy - 0.19, -0.42), Vector3(0.6, 0.08, 0.16), belly, 8, 18)
	_ball(j, "cr_skin", Vector3(0, cy - 0.235, -0.4), Vector3(0.56, 0.05, 0.14), belly.darkened(0.35), 5, 16)
	for s: float in [-1.0, 1.0]:
		_ball(j, "cr_skin", Vector3(0.56 * s, cy - 0.2, -0.32), Vector3(0.16, 0.07, 0.14), belly.lightened(0.05), 5, 10)
	for i in 5:
		var x := rng.randf_range(-0.45, 0.45)
		j.push_tint(belly.darkened(0.55))
		j.tube("cr_skin", [Vector3(x, cy - 0.14, -0.54 + absf(x) * 0.12), Vector3(x + 0.03, cy - 0.17, -0.57 + absf(x) * 0.12), Vector3(x + 0.02, cy - 0.21, -0.56 + absf(x) * 0.12)], [0.005, 0.006, 0.004], 3)
		j.pop_tint()
	var lx := -0.26
	while lx < 0.27:
		_spike(j, Vector3(lx, cy - 0.15, -0.55 + absf(lx) * 0.1), Vector3(rng.randf_range(-0.2, 0.2), 1, -0.1), rng.randf_range(0.06, 0.11), rng.randf_range(0.02, 0.03), Color(0.93, 0.9, 0.78), Color(0.75, 0.66, 0.5))
		lx += rng.randf_range(0.06, 0.1)
	_ball(j, "cr_membrane", Vector3(0, cy - 0.3, -0.3), Vector3(0.28, 0.1, 0.16), Color(0.95, 0.6, 0.25), 5, 12)
	_add(model, d, "Jaw", j, jp)
	# four short black legs
	for s: float in [-1.0, 1.0]:
		for f in 2:
			var piv := Vector3(0.5 * s, cy - 0.3, -0.2 + f * 0.4)
			var lk := _pk(piv, true, 0.05)
			var foot := piv + Vector3(0.12 * s, -cy + 0.38, -0.06 + f * 0.06)
			_leg(lk, [piv, piv + Vector3(0.12 * s, -0.12, 0), foot], 0.09, 0.06, Color(0.1, 0.07, 0.05), Color(0.05, 0.04, 0.03), "cr_skin")
			for c in 3:
				_spike(lk, foot + Vector3(0, 0.02, 0), Vector3(s * 0.4 + (c - 1) * 0.5, -0.2, -0.8), 0.08, 0.018, Color(0.15, 0.1, 0.06), Color(0.05, 0.04, 0.03))
			_add(model, d, "Leg%s%d" % ["L" if s < 0 else "R", f], lk, piv, {"phase": 0.5 * f + (0.25 if s > 0 else 0.0), "side": s})
	return {"sprite_detail": d, "rig": "creature", "idle_style": 0, "ground_lock": true}


# ---------------------------------------------------------------------------------------------- ESCARGO
## The giant snail of M4_00 (7 placed; frames: a tall tan cone shell with spikes over a body with a dark head).
## Remake: a desert snail: a spiralled conical shell with growth ridges, horn spikes, chips and sand, a leathery
## foot body with a slime sheen, eye stalks and mouth feelers.
static func escargo(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame: ~1.35 m high, a gnarled upright stump of a shell (pale tan,
	# a cream highlight down its +X side, dark streaks, a pale hooked spur at the top on the +X side, long thin
	# twigs out to both sides), the dark face sunk in an arched niche at the shell's foot under an orange rim,
	# orange arms straight out to the sides ending in black knobs, a splayed foot of root-like tan lobes.
	var model := "ESCARGO"
	var d := _detail()
	var shell := Color(0.5, 0.32, 0.14)
	var cream := Color(0.88, 0.72, 0.45)
	var streak := Color(0.24, 0.13, 0.05)
	var orange := Color(0.95, 0.5, 0.06)
	var foot := Color(0.6, 0.44, 0.24)
	var b := _pk(Vector3(0, 0.2, 0), true, 0.08)
	# foot: a splayed skirt of root-like lobes, dark creases between them, a slime-dark rim on the ground
	_ball(b, "slime", Vector3(0, 0.1, 0.04), Vector3(0.44, 0.11, 0.38), foot.darkened(0.1), 6, 16)
	for i in 7:
		var a := lerpf(-2.6, 2.6, i / 6.0) + rng.randf_range(-0.12, 0.12)
		var dir := Vector3(sin(a), 0, -cos(a))
		var l := rng.randf_range(0.5, 0.62) * (1.1 if absf(sin(a)) > 0.7 else 0.9)
		var r0 := 0.12 if absf(sin(a)) > 0.5 else 0.09
		b.push_tint(foot.lightened(rng.randf_range(-0.05, 0.12)))
		b.tube("slime", [dir * 0.15 + Vector3(0, 0.16, 0.04), dir * l * 0.6 + Vector3(0, 0.1, 0.04), dir * l + Vector3(0, 0.04, 0.04)], [r0, r0 * 0.75, r0 * 0.35], 7)
		b.pop_tint()
		b.push_tint(streak.darkened(0.3))
		b.tube("slime", [dir * 0.2 + Vector3(0, 0.22, 0.04), dir * l * 0.75 + Vector3(0, 0.1, 0.04)], [0.01, 0.006], 3)
		b.pop_tint()
	_ball(b, "slime", Vector3(0, 0.02, 0.04), Vector3(0.6, 0.03, 0.46), foot.darkened(0.45), 4, 16)
	_add(model, d, "Body", b, Vector3(0, 0.2, 0))
	# shell: an upright gnarled stump rising from the foot, a rounded top, a pale hooked spur on its +X shoulder
	var sh := _pk(Vector3(0, 0.4, 0.05), true, 0.08)
	var pts := []
	var radii := []
	var n := 14
	for i in n:
		var t := float(i) / (n - 1)
		pts.append(Vector3(0.05 * t * t, 0.2 + t * 1.0, 0.1 + 0.03 * t))
		radii.append(lerpf(0.33, 0.24, t) * (1.0 - 0.75 * pow(maxf(t - 0.8, 0.0) / 0.2, 2.0)) + 0.012 * sin(t * 23.0))
	var shf := func(_f: float, dd: Vector3, p: Vector3) -> Color:
		var c := shell.lerp(cream, smoothstep(0.1, 0.8, dd.x) * 0.8)
		c = c.lerp(streak, smoothstep(-0.1, 0.9, -dd.x) * 0.6)
		var str := 0.5 + 0.5 * sin(atan2(dd.z, dd.x) * 11.0 + p.y * 3.0)
		return c.lerp(streak, smoothstep(0.75, 1.0, str) * 0.5)
	sh.push_tint(Color.WHITE)
	sh.loft("cr_skin", _secs(pts, radii), shell, shell, 16, true, true, Vector3.BACK, func(i: int, a: float) -> Color:
		var dd := Vector3(cos(a), 0, sin(a))
		return shf.call(0.0, dd, pts[mini(i, n - 1)]))
	sh.pop_tint()
	# dark streaks running up the shell, growth ridges, chips
	for j in 6:
		var a := lerpf(-2.6, 0.4, j / 5.0) + rng.randf_range(-0.15, 0.15)
		var sp := []
		var sr := []
		for i in range(0, n - 2):
			var p: Vector3 = pts[i]
			sp.append(p + Vector3(cos(a), 0, -sin(a)).rotated(Vector3.UP, 0.0) * float(radii[i]) * 0.98 + Vector3(0, 0, 0))
			sr.append(0.011)
		sh.push_tint(streak)
		sh.tube("cr_skin", sp, sr, 4)
		sh.pop_tint()
	for i in range(1, n - 3, 2):
		var p: Vector3 = pts[i]
		_ball(sh, "cr_skin", p, Vector3(float(radii[i]) * 1.03, 0.02, float(radii[i]) * 1.03), shell.darkened(0.18), 3, 14)
	# the hooked spur at the top on the +X side (the frame's pale hook)
	var top: Vector3 = pts[n - 3]
	sh.horn("cr_horn", [top + Vector3(0.08, -0.02, 0.0), top + Vector3(0.17, 0.1, -0.02), top + Vector3(0.22, 0.22, -0.03), top + Vector3(0.17, 0.3, -0.03)], 0.1, shell.lerp(cream, 0.5), Color(0.98, 0.92, 0.78), 7)
	sh.horn("cr_horn", [top + Vector3(-0.08, 0.02, 0.0), top + Vector3(-0.12, 0.1, 0.0), top + Vector3(-0.1, 0.16, 0.02)], 0.05, shell.darkened(0.15), streak, 5)
	# long thin twigs out to both sides (more on -X), pale tips, a side branch on some
	for i in 9:
		var side := -1.0 if i % 3 != 0 else 1.0
		var t := rng.randf_range(0.3, 0.92)
		var idx := int(t * (n - 1))
		var p: Vector3 = pts[idx]
		var outv := Vector3(side, rng.randf_range(0.1, 0.55), rng.randf_range(-0.4, 0.3)).normalized()
		var L := rng.randf_range(0.18, 0.38)
		var base := p + outv * float(radii[idx]) * 0.9
		_spike(sh, base, outv, L, 0.02, Color(0.26, 0.15, 0.06), Color(0.55, 0.4, 0.24) if i % 3 else Color(0.9, 0.82, 0.66))
		if i % 2 == 0:
			_spike(sh, base + outv * L * 0.5, outv + Vector3(0, 0.8, 0), L * 0.4, 0.01, Color(0.3, 0.18, 0.08), Color(0.12, 0.08, 0.05))
	# the face niche: a dark arched recess low on the front, an orange rim over it
	_ball(sh, "cr_mouth", Vector3(0, 0.58, -0.22), Vector3(0.15, 0.2, 0.08), Color(0.05, 0.03, 0.02), 6, 12)
	var arc := []
	var ar := []
	for i in 9:
		var a := lerpf(-1.9, 1.9, i / 8.0)
		arc.append(Vector3(sin(a) * 0.17, 0.58 + cos(a) * 0.22, -0.25 - cos(a) * 0.02))
		ar.append(0.035)
	sh.push_tint(orange)
	sh.tube("cr_skin", arc, ar, 6)
	sh.pop_tint()
	_ball(sh, "cr_skin", Vector3(0, 0.8, -0.24), Vector3(0.25, 0.05, 0.08), orange.darkened(0.15), 5, 12)
	_add(model, d, "Hover", sh, Vector3(0, 0.4, 0.05))
	# head: the dark face in the niche, the pale cross mark on it, two glints
	var hp := Vector3(0, 0.56, -0.28)
	var h := _pk(hp, true, 0.08)
	_ball(h, "cr_skin", hp + Vector3(0, 0.0, 0.02), Vector3(0.1, 0.14, 0.06), Color(0.1, 0.06, 0.04), 6, 12)
	_ball(h, "cr_skin", hp + Vector3(0, -0.05, -0.01), Vector3(0.06, 0.05, 0.04), Color(0.2, 0.11, 0.06), 4, 8)
	h.push_tint(Color(0.92, 0.9, 0.84))
	h.tube("cr_horn", [hp + Vector3(0, 0.08, -0.045), hp + Vector3(0, -0.1, -0.045)], [0.012, 0.01], 4)
	h.tube("cr_horn", [hp + Vector3(-0.055, -0.01, -0.05), hp + Vector3(0.055, -0.01, -0.05)], [0.01, 0.01], 4)
	h.pop_tint()
	for s: float in [-1.0, 1.0]:
		_ball(h, "cr_glow", hp + Vector3(0.05 * s, 0.07, -0.04), Vector3(0.016, 0.013, 0.008), Color(0.95, 0.85, 0.5), 3, 5)
	var head := _add(model, d, "Head", h, hp)
	for s: float in [-1.0, 1.0]:
		# orange arms straight out to the sides, ending in the black knobs (the eyes)
		var sp := hp + Vector3(0.14 * s, 0.1, 0.0)
		var st := _pk(sp, true, 0.08)
		_leg(st, [sp, sp + Vector3(0.18 * s, 0.0, -0.02), sp + Vector3(0.36 * s, -0.01, -0.03)], 0.045, 0.035, orange, orange, "slime")
		for r in 3:
			st.push_tint(orange.darkened(0.35))
			st.tube("slime", [sp + Vector3((0.1 + r * 0.09) * s, 0.04, -0.02), sp + Vector3((0.1 + r * 0.09) * s, -0.04, -0.03)], [0.006, 0.006], 3)
			st.pop_tint()
		_ball(st, "cr_eye", sp + Vector3(0.42 * s, 0.0, -0.03), Vector3.ONE * 0.065, Color(0.04, 0.03, 0.03), 5, 8)
		_ball(st, "cr_glow", sp + Vector3(0.43 * s, 0.03, -0.09), Vector3.ONE * 0.012, Color(0.9, 0.9, 0.85), 3, 4)
		var sn := _add(model, d, "Stalk%s" % ("L" if s < 0 else "R"), st, sp)
		_nest(sn, head)
		var fp := hp + Vector3(0.06 * s, -0.14, -0.06)
		var fk := _pk(fp, true, 0.08)
		_leg(fk, [fp, fp + Vector3(0.05 * s, -0.05, -0.06), fp + Vector3(0.08 * s, -0.08, -0.09)], 0.022, 0.01, orange.darkened(0.2), orange, "slime")
		var fn := _add(model, d, "Tent%s" % ("L" if s < 0 else "R"), fk, fp)
		_nest(fn, head)
	return {"sprite_detail": d, "rig": "creature", "idle_style": 0, "ground_lock": true}


## Loft sections [centre, r, r] from points and radii (CreatureKit.loft).
static func _secs(pts: Array, radii: Array) -> Array:
	var out := []
	for i in pts.size():
		out.append([pts[i], radii[i], radii[i]])
	return out


# ---------------------------------------------------------------------------------------------- FISH / FISH2
## The spiny swamp fish (M2_00 5 FISH teal, M1_00 5 FISH2 violet; frames: a small round spiky creature with red
## eyes low on the ground). Remake: a spiny ball sitting on the ground (no fins; NPC fix 2026-10-09): a scaled
## mottled body bristling with short spines, a spine crest along the top, red eyes, a dark fanged mouth.
static func fish(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _fish("FISH", rng, Color(0.2, 0.42, 0.38))


static func fish2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _fish("FISH2", rng, Color(0.42, 0.26, 0.48))


static func _fish(model: String, rng: RandomNumberGenerator, col: Color) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame: a ~0.5 m wide, ~0.48 m high upright lump sitting on the ground
	# (0.73 m across its side spines, 0.58 m to the crest tip), the red eyes in bulges at the top corners, a tall
	# central crest spine with smaller ones beside it, a big dark gaping mouth in the middle of the front with pale
	# teeth, thin dark spines bristling down the sides (a few pale tips), rust-brown flecks.
	var d := _detail()
	var cy := 0.25
	var b := _pk(Vector3(0, cy, 0), true, 0.1)
	_ball(b, "cr_scales", Vector3(0, cy, 0.02), Vector3(0.25, 0.24, 0.24), col, 9, 18)
	_ball(b, "cr_scales", Vector3(0, cy + 0.01, -0.05), Vector3(0.23, 0.22, 0.2), col.lightened(0.06), 7, 14)
	_ball(b, "cr_scales", Vector3(0, 0.1, 0.0), Vector3(0.25, 0.09, 0.24), col.darkened(0.25), 6, 16)
	_ball(b, "cr_skin", Vector3(0, 0.05, -0.02), Vector3(0.23, 0.05, 0.22), col.darkened(0.45), 4, 14)
	# scale rows: dark arcs over the back
	for r in 4:
		var y := cy + 0.02 + r * 0.05
		var rr := sqrt(maxf(0.0, 1.0 - ((y - cy) / 0.24) ** 2))
		var arc := []
		var rad := []
		for q in 9:
			var a := lerpf(0.25, PI - 0.25, q / 8.0)
			arc.append(Vector3(cos(a) * 0.25 * rr, y, 0.02 + sin(a) * 0.24 * rr))
			rad.append(0.006)
		b.push_tint(col.darkened(0.5))
		b.tube("cr_skin", arc, rad, 3)
		b.pop_tint()
	# mottling: dark, pale and rust flecks
	for i in 34:
		var a := rng.randf() * TAU
		var e := rng.randf_range(-0.3, 1.2)
		var n := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
		var fc := col.darkened(0.55) if i % 3 == 1 else (col.lightened(0.5) if i % 3 == 2 else Color(0.45, 0.2, 0.08))
		_ball(b, "cr_skin", Vector3(n.x * 0.25, cy + n.y * 0.24, 0.02 + n.z * 0.24), Vector3.ONE * rng.randf_range(0.016, 0.03), fc, 3, 5)
	# thin dark spines bristling over the sides and back (few on the face), some pale tips
	for i in 60:
		var a := rng.randf() * TAU
		var e := rng.randf_range(-0.4, 1.1)
		var n := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
		if n.z < -0.55 and absf(n.x) < 0.6:
			continue
		var p := Vector3(n.x * 0.25, cy + n.y * 0.24, 0.02 + n.z * 0.24)
		_spine(b, p, n + Vector3(0, 0.2, 0.15), rng.randf_range(0.05, 0.11), 0.01, col.darkened(0.55), Color(0.9, 0.88, 0.8) if i % 4 == 0 else col.darkened(0.75))
	# the crest: a tall central spine with smaller ones beside and behind it
	_spine(b, Vector3(0, cy + 0.2, -0.04), Vector3(0, 1, 0.05), 0.2, 0.032, col.darkened(0.55), Color(0.06, 0.08, 0.08))
	for i in 4:
		var z := 0.04 + i * 0.06
		_spine(b, Vector3(0, cy + 0.23 - i * 0.03, z), Vector3(0, 1, 0.4 + i * 0.2), 0.1 - i * 0.015, 0.02, col.darkened(0.55), Color(0.06, 0.08, 0.08))
	for s: float in [-1.0, 1.0]:
		for i in 2:
			_spine(b, Vector3((0.08 + i * 0.06) * s, cy + 0.2 - i * 0.03, -0.06), Vector3(0.3 * s, 1, 0.1), 0.09 - i * 0.025, 0.018, col.darkened(0.55), Color(0.06, 0.08, 0.08))
	# the red eyes in bulges at the top corners
	for s: float in [-1.0, 1.0]:
		var ep := Vector3(0.14 * s, cy + 0.17, -0.15)
		_ball(b, "cr_scales", ep + Vector3(0, 0, 0.03), Vector3(0.09, 0.08, 0.08), col.darkened(0.15), 6, 10)
		_ball(b, "cr_skin", ep + Vector3(0, 0, -0.03), Vector3(0.075, 0.068, 0.05), col.darkened(0.65), 5, 10)
		_ball(b, "cr_eye", ep + Vector3(0, 0, -0.05), Vector3(0.062, 0.056, 0.045), Color(0.95, 0.92, 0.9), 5, 10)
		_ball(b, "cr_glow", ep + Vector3(0.005 * s, -0.005, -0.085), Vector3(0.038, 0.038, 0.016), EYE_RED, 4, 8)
		_ball(b, "cr_eye", ep + Vector3(0.008 * s, -0.008, -0.1), Vector3(0.013, 0.013, 0.006), Color(0.05, 0.02, 0.02), 3, 6)
	_add(model, d, "Body", b, Vector3(0, cy, 0))
	# the jaw: the big dark mouth in the middle of the front, pale teeth, a heavy lower lip
	var jp := Vector3(0, cy - 0.04, -0.2)
	var j := _pk(jp, true, 0.1)
	_ball(j, "cr_mouth", jp + Vector3(0, 0.01, -0.02), Vector3(0.13, 0.11, 0.05), Color(0.04, 0.03, 0.03), 6, 12)
	_ball(j, "cr_scales", jp + Vector3(0, -0.11, 0.0), Vector3(0.16, 0.04, 0.06), col.darkened(0.3), 4, 10)
	for i in 5:
		var x := lerpf(-0.08, 0.08, i / 4.0)
		_spine(j, jp + Vector3(x, -0.085, -0.055), Vector3(rng.randf_range(-0.2, 0.2), 1, -0.2), rng.randf_range(0.04, 0.06), 0.012, Color(0.82, 0.86, 0.8), Color(0.95, 0.95, 0.9))
	for i in 4:
		var x := lerpf(-0.07, 0.07, i / 3.0)
		_spine(j, jp + Vector3(x, 0.1, -0.055), Vector3(0, -1, -0.2), 0.035, 0.01, Color(0.82, 0.86, 0.8), Color(0.95, 0.95, 0.9))
	_add(model, d, "Jaw", j, jp)
	# side spine tufts (they flare in the wind-up) and a short tail tuft
	for s: float in [-1.0, 1.0]:
		var fp := Vector3(0.22 * s, cy - 0.05, 0.0)
		var fk := _pk(fp, true, 0.1)
		for i in 8:
			_spine(fk, fp + Vector3(0, -0.09 + i * 0.03, -0.07 + i * 0.022), Vector3(s, -0.35 + i * 0.13, 0.1), 0.15 + rng.randf_range(-0.03, 0.03), 0.012, col.darkened(0.5), Color(0.88, 0.86, 0.78) if i % 2 == 0 else col.darkened(0.8))
		_add(model, d, "Tent%s" % ("L" if s < 0 else "R"), fk, fp)
	var tp := Vector3(0, cy - 0.02, 0.24)
	var tk := _pk(tp, true, 0.1)
	for i in 3:
		_spine(tk, tp + Vector3(-0.05 + i * 0.05, 0, 0), Vector3(-0.3 + i * 0.3, 0.2, 1), 0.1, 0.016, col.darkened(0.5), col.darkened(0.7))
	_add(model, d, "Tail", tk, tp)
	return {"sprite_detail": d, "rig": "creature", "idle_style": 0}


# ---------------------------------------------------------------------------------------------- FOURBE / FOURBE2
## The Fourbes (M2_00 1 teal, M1_00 2 violet; Beings): a crested goblin-like alien, red eyes, clawed hands at its
## face, riding a hover sled with a green glow bar. Remake: a gaunt crested alien in a ragged mantle on a battered
## hover sled (rust, scrapes, a green lift strip, exhaust ports), crest spines, glowing red eyes, long fingers.
static func fourbe(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _fourbe("FOURBE", rng, Color(0.5, 0.74, 0.7))


static func fourbe2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _fourbe("FOURBE2", rng, Color(0.68, 0.56, 0.8))


static func _fourbe(model: String, rng: RandomNumberGenerator, skin: Color) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame (1.65 m to the crest tips, ~1.0 m across the sled): a big
	# mask-like face framed by a mane of broad pale spines (a crown on top, running down both sides to the
	# shoulders), huge red eyes in dark rims, a narrow nose ridge, a wide dark grin with ragged teeth and a red tongue
	# tip, bony arms bent up with the forearms crossed under the face, pale knuckles and claws gripping the sled's
	# front edge; the sled: a brown deck with rolled side bolsters curving up at both sides, a brown drop-shaped
	# shield in the middle of the front, the green lift strip across it, red lights under the rim. Worn and scuffed.
	var d := _detail()
	var pale := skin.lightened(0.5)
	var bone := skin.lightened(0.3)
	var brown := Color(0.42, 0.22, 0.08)
	var rimc := Color(0.86, 0.46, 0.1)
	# the sled
	var sp := Vector3(0, 0.15, 0)
	var sl := _pk(sp)
	K.grit(sl, 0.25)
	sl.push_tint(brown)
	sl.box("paint", Vector3(0, 0.16, 0.02), Vector3(1.0, 0.14, 0.66), 0.05)
	sl.pop_tint()
	sl.push_tint(rimc)
	sl.box("paint", Vector3(0, 0.245, 0.02), Vector3(0.94, 0.035, 0.6), 0.012)
	sl.pop_tint()
	sl.push_tint(Color(0.2, 0.14, 0.09))
	sl.box("grimy", Vector3(0, 0.06, 0.02), Vector3(0.86, 0.07, 0.5), 0.02)
	sl.pop_tint()
	# the green lift strip across the front and its bracket
	sl.push_tint(Color(0.2, 1.0, 0.25))
	sl.box("glow", Vector3(0, 0.17, -0.316), Vector3(0.84, 0.065, 0.01), 0.0)
	sl.pop_tint()
	sl.push_tint(Color(0.12, 0.1, 0.08))
	sl.box("grimy", Vector3(0, 0.17, -0.312), Vector3(0.9, 0.09, 0.01), 0.004)
	sl.pop_tint()
	for i in 8:
		K.box(sl, "steel", Vector3(-0.42 + i * 0.12, 0.17, -0.322), Vector3(0.012, 0.08, 0.008), Color(0.25, 0.22, 0.2), 0.002)
	# rolled side bolsters: brown tubes curving up from the front corners and back over the sides, an orange edge
	for s: float in [-1.0, 1.0]:
		var bpts := [Vector3(0.46 * s, 0.22, -0.3), Vector3(0.5 * s, 0.34, -0.22), Vector3(0.52 * s, 0.46, -0.08), Vector3(0.5 * s, 0.5, 0.08), Vector3(0.44 * s, 0.44, 0.24)]
		sl.push_tint(brown.lightened(0.05))
		sl.tube("paint", bpts, [0.07, 0.085, 0.09, 0.08, 0.06], 10)
		sl.pop_tint()
		var epts := []
		for q: Vector3 in bpts:
			epts.append(q + Vector3(-0.03 * s, 0.07, -0.02))
		sl.push_tint(rimc)
		sl.tube("paint", epts, [0.02, 0.025, 0.026, 0.024, 0.018], 6)
		sl.pop_tint()
		K.bolts(sl, bpts[1] + Vector3(0.0, 0.0, -0.09), bpts[3] + Vector3(0.0, 0.0, -0.09), 3, 0.012, Color(0.3, 0.26, 0.22))
		PropKit.nozzle(sl, Vector3(0.34 * s, 0.03, 0.02), Vector3.DOWN, 0.06, 0.08, 0.06, Color(0.3, 1.0, 0.4))
		for i in 3:
			K.lamp(sl, Vector3((0.12 + i * 0.13) * s, 0.06, -0.27), Vector3(0, 0, -1), 0.018, Color(1.0, 0.15, 0.08), "glow_blink")
	# the drop-shaped shield in the middle of the front: brown, an orange rim, a rivet
	sl.push_tint(brown.darkened(0.1))
	sl.sphere("paint", Vector3(0, 0.33, -0.33), Vector3(0.1, 0.11, 0.05), 6, 12)
	sl.rod("paint", Vector3(0, 0.33, -0.33), Vector3(0, 0.17, -0.34), 0.08, 10, true, 0.015)
	sl.pop_tint()
	sl.push_tint(rimc)
	sl.sphere("paint", Vector3(0, 0.37, -0.36), Vector3(0.07, 0.05, 0.03), 5, 10)
	sl.pop_tint()
	K.bolts(sl, Vector3(-0.03, 0.32, -0.385), Vector3(0.03, 0.32, -0.385), 2, 0.01, Color(0.3, 0.26, 0.22))
	sl.push(PropKit.plane_xf(Vector3(0, 0.12, -0.32), Vector3.RIGHT, Vector3.FORWARD))
	PropKit.scratches(sl, rng, 0.3, 0.0, 0.4, 0.08, 5, 0.0)
	sl.pop()
	_add(model, d, "Hover", sl, sp)
	# body: a short hunched torso sunk in the sled, bony knees, pale knuckles and claws on the front edge
	var bp := Vector3(0, 0.45, 0.05)
	var b := _pk(bp)
	_ball(b, "cr_skin", Vector3(0, 0.5, 0.08), Vector3(0.3, 0.26, 0.24), skin.darkened(0.08), 8, 14)
	for s: float in [-1.0, 1.0]:
		_ball(b, "cr_skin", Vector3(0.22 * s, 0.36, -0.12), Vector3(0.13, 0.1, 0.16), skin, 6, 10)   # knees
		_ball(b, "cr_skin", Vector3(0.24 * s, 0.38, -0.25), Vector3(0.08, 0.07, 0.06), bone, 5, 8)
		for f in 3:
			var base := Vector3((0.16 + f * 0.07) * s, 0.3, -0.28)
			_ball(b, "cr_skin", base, Vector3(0.035, 0.03, 0.04), pale, 4, 6)
			_spine(b, base + Vector3(0, -0.01, -0.02), Vector3(0.1 * s, -0.6, -1.0), 0.1, 0.02, pale, pale.darkened(0.35), "cr_horn")
	# the ribs showing over the belly
	for i in 3:
		b.push_tint(skin.darkened(0.3))
		b.tube("cr_skin", [Vector3(-0.18, 0.54 + i * 0.06, -0.13), Vector3(0, 0.52 + i * 0.06, -0.17), Vector3(0.18, 0.54 + i * 0.06, -0.13)], [0.01, 0.012, 0.01], 4)
		b.pop_tint()
	_add(model, d, "Body", b, bp)
	# head: the mask face, the spine mane, red eyes, the grin
	var hp := Vector3(0, 0.8, 0.0)
	var h := _pk(hp)
	_ball(h, "cr_skin", Vector3(0, 1.06, 0.02), Vector3(0.27, 0.3, 0.25), skin, 10, 18)
	_ball(h, "cr_skin", Vector3(0, 1.0, -0.12), Vector3(0.23, 0.24, 0.15), skin.lightened(0.08), 8, 14)
	_ball(h, "cr_skin", Vector3(0, 0.86, -0.12), Vector3(0.2, 0.12, 0.15), skin.darkened(0.1), 6, 12)   # jaw / chin
	# the mane: broad pale spines on an arc round the face, longest on top, shorter down the sides to the shoulders
	for i in 15:
		var a := lerpf(-2.35, 2.35, i / 14.0)
		var top := cos(a)
		var base := Vector3(sin(a) * 0.25, 1.04 + cos(a) * 0.27, 0.06)
		var l := 0.16 + 0.24 * maxf(top, 0.0) + (0.05 if i % 2 == 0 else -0.02)
		var w := 0.06 + 0.035 * maxf(top, 0.0)
		_spine(h, base, Vector3(sin(a) * 1.2, cos(a) + 0.25, 0.1), l, w, skin.lerp(pale, 0.4), pale.lightened(0.25), "cr_horn", 6)
		_spine(h, base + Vector3(0, -0.02, 0.1), Vector3(sin(a) * 1.3, cos(a), 0.5), l * 0.6, w * 0.8, skin, pale, "cr_horn", 5)
	# eyes: dark rims, big red glossy eyes, a pale highlight
	for s: float in [-1.0, 1.0]:
		var ec := Vector3(0.115 * s, 1.1, -0.22)
		_ball(h, "cr_skin", ec + Vector3(0, 0, 0.02), Vector3(0.12, 0.11, 0.08), skin.darkened(0.5), 6, 10)
		_ball(h, "cr_eye", ec + Vector3(0, 0, -0.02), Vector3(0.095, 0.09, 0.06), Color(0.6, 0.03, 0.02), 7, 12)
		_ball(h, "cr_glow", ec + Vector3(0, 0, -0.055), Vector3(0.078, 0.075, 0.03), EYE_RED, 5, 10)
		_ball(h, "cr_eye", ec + Vector3(0, 0, -0.08), Vector3(0.02, 0.02, 0.01), Color(0.05, 0.02, 0.02), 3, 6)
		_ball(h, "cr_eye", ec + Vector3(-0.03 * s, 0.035, -0.078), Vector3(0.012, 0.012, 0.006), Color(1, 1, 1), 3, 5)
		_ball(h, "cr_skin", ec + Vector3(0, 0.085, -0.03), Vector3(0.1, 0.03, 0.05), skin.darkened(0.2), 4, 8)   # brow
	# nose ridge, nostrils
	h.push_tint(skin.lightened(0.15))
	h.tube("cr_skin", [Vector3(0, 1.14, -0.24), Vector3(0, 1.04, -0.29), Vector3(0, 0.97, -0.29)], [0.02, 0.026, 0.03], 6)
	h.pop_tint()
	for s: float in [-1.0, 1.0]:
		_ball(h, "cr_mouth", Vector3(0.018 * s, 0.965, -0.31), Vector3(0.01, 0.007, 0.006), Color(0.05, 0.02, 0.02), 3, 5)
	# the grin: a wide dark mouth with ragged teeth top and bottom, a red tongue tip at one corner
	_ball(h, "cr_mouth", Vector3(0, 0.88, -0.235), Vector3(0.2, 0.085, 0.045), Color(0.04, 0.025, 0.025), 6, 14)
	for i in 9:
		var x := lerpf(-0.15, 0.15, i / 8.0)
		var z := -0.275 + absf(x) * 0.3
		_spine(h, Vector3(x, 0.935 - absf(x) * 0.2, z), Vector3(0, -1, -0.1), rng.randf_range(0.035, 0.055), 0.012, Color(0.9, 0.88, 0.8), Color(0.75, 0.72, 0.62))
		if i % 2 == 0:
			_spine(h, Vector3(x, 0.82 - absf(x) * 0.1, z), Vector3(0, 1, -0.1), rng.randf_range(0.03, 0.045), 0.011, Color(0.9, 0.88, 0.8), Color(0.75, 0.72, 0.62))
	h.push_tint(Color(0.85, 0.1, 0.1))
	h.sphere("cr_mouth", Vector3(0.1, 0.86, -0.27), Vector3(0.035, 0.018, 0.02), 4, 6)
	h.pop_tint()
	_add(model, d, "Head", h, hp)
	# arms: bony, up from the shoulders, the forearms crossed under the face, long clawed fingers
	for s: float in [-1.0, 1.0]:
		var ap := Vector3(0.3 * s, 0.76, 0.02)
		var ak := _pk(ap)
		var el := Vector3(0.38 * s, 0.6, -0.2)
		var hand := Vector3(-0.2 * s, 0.7 + 0.03 * s, -0.36)
		_leg(ak, [ap, el, hand], 0.065, 0.05, bone.darkened(0.1), bone, "cr_skin")
		_ball(ak, "cr_skin", el, Vector3(0.075, 0.07, 0.075), pale, 5, 8)   # knobbly elbow
		for q in 3:
			_ball(ak, "cr_skin", el.lerp(hand, 0.25 + q * 0.22) + Vector3(0, 0.04, 0), Vector3(0.025, 0.02, 0.03), pale, 3, 5)
		_ball(ak, "cr_skin", hand, Vector3(0.06, 0.05, 0.06), bone, 5, 8)
		for f in 4:
			_spine(ak, hand, Vector3(-s, 0.35 * f - 0.4, -0.25), 0.15, 0.016, pale, pale.darkened(0.45), "cr_horn")
		_add(model, d, "Arm%s" % ("L" if s < 0 else "R"), ak, ap)
	return {"sprite_detail": d, "rig": "creature", "idle_style": 1}


# ---------------------------------------------------------------------------------------------- DOUANIER / DOUANE2
## The customs officers (M2_00 2 teal DOUANIER, M1_00 4 violet DOUANE2; Beings): a squat armoured walker suit with
## a visor head, shoulder pads in the ochre ramp, a chest console with lights, stubby legs. Remake: a battered
## customs mech: panelled armour in the faction colour, scuffed ochre pads, a chest console (screen, LEDs, a card
## slot), a domed helmet with a dark visor and a green beacon, hydraulic legs, a scanner arm and a stun pistol.
static func douanier(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _douane("DOUANIER", rng, Color(0.42, 0.66, 0.6))


static func douane2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _douane("DOUANE2", rng, Color(0.66, 0.5, 0.76))


static func _douane(model: String, rng: RandomNumberGenerator, armour: Color) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame (1.47 m high, 1.28 m across the splayed feet): rounded heavy
	# armour (no box shapes): a big domed helmet sunk between the shoulders with a black T visor (a glint at its
	# upper left) and a green beacon; round ochre pauldrons; the pale chest console (a dark slot, two green LEDs,
	# red / blue pips); under it the black crescent of the waist with an ochre lower rim; thick rounded arms (the -X
	# one ending in an ochre glove with the stun pistol, the +X one with a red lamp); short thighs, ribbed ochre knee
	# rings, big feet with black toe treads. Paint scuffed and chipped, soot, panel seams and rivets.
	var d := _detail()
	var ochre := Color(0.92, 0.55, 0.1)
	var dark := Color(0.06, 0.07, 0.07)
	var light := armour.lightened(0.35)
	var deep := armour.darkened(0.35)
	var console := Color(0.84, 0.9, 0.88) if armour.g > armour.b else Color(0.88, 0.84, 0.92)
	# legs: short thigh, ribbed ochre knee ring, shin, a big rounded foot with black toe treads
	for s: float in [-1.0, 1.0]:
		var hp := Vector3(0.22 * s, 0.62, 0.02)
		var lk := _pk(hp, false)
		var knee := Vector3(0.34 * s, 0.46, -0.02)
		var ankle := Vector3(0.42 * s, 0.2, -0.02)
		K.rod(lk, "paint", hp, knee, 0.14, armour, 12, 0.15)
		for i in 5:
			var y := 0.4 + i * 0.03
			K.rod(lk, "paint", Vector3(knee.x + (y - 0.46) * 0.2 * s, y, -0.02), Vector3(knee.x + (y - 0.46) * 0.2 * s, y + 0.022, -0.02), 0.175 - absf(i - 2) * 0.008, ochre if i % 2 == 0 else ochre.darkened(0.45), 14)
		K.rod(lk, "paint", knee, ankle, 0.14, armour.darkened(0.05), 12, 0.15)
		_ball(lk, "paint", Vector3(ankle.x, 0.13, -0.08), Vector3(0.2, 0.12, 0.27), armour.darkened(0.08), 7, 14)
		_ball(lk, "paint", Vector3(ankle.x, 0.2, -0.04), Vector3(0.15, 0.06, 0.15), light, 5, 10)
		_ball(lk, "rubber", Vector3(ankle.x, 0.04, -0.06), Vector3(0.22, 0.04, 0.3), dark, 4, 12)
		for i in 5:
			var tx := ankle.x + (-0.16 + i * 0.08)
			K.box(lk, "rubber", Vector3(tx, 0.045, -0.33), Vector3(0.05, 0.08, 0.06), dark, 0.012)
		K.bolts(lk, Vector3(ankle.x - 0.1, 0.2, -0.17), Vector3(ankle.x + 0.1, 0.2, -0.17), 3, 0.012, deep)
		_scuffs(lk, rng, Vector3(ankle.x, 0.13, -0.08), Vector3(0.2, 0.12, 0.27), 10, armour)
		_ball(lk, "grimy", Vector3(ankle.x, 0.05, -0.3), Vector3(0.2, 0.05, 0.08), K.DIRT, 3, 8)
		_add(model, d, "Leg%s" % ("L" if s < 0 else "R"), lk, hp)
	# torso: a broad rounded barrel, the console, the black waist crescent with its ochre rim, a backpack
	var bp := Vector3(0, 0.66, 0)
	var b := _pk(bp, false)
	b.push_tint(armour)
	b.push(Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.78)), Vector3(0, 0, 0.03)))
	b.lathe("paint", [Vector2(0.26, 0.6), Vector2(0.34, 0.68), Vector2(0.44, 0.82), Vector2(0.47, 0.96), Vector2(0.44, 1.08),
		Vector2(0.34, 1.15), Vector2(0.0, 1.17)], 22, true)
	b.pop()
	b.pop_tint()
	# the waist crescent: black, wide on top, an ochre rim along its lower curve
	b.push(Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.7)), Vector3(0, 0, -0.03)))
	b.push_tint(dark)
	b.lathe("rubber", [Vector2(0.3, 0.645), Vector2(0.38, 0.68), Vector2(0.45, 0.74), Vector2(0.49, 0.8), Vector2(0.47, 0.86)], 20, true, -PI * 0.92, -PI * 0.08)
	b.pop_tint()
	b.push_tint(ochre)
	b.lathe("paint", [Vector2(0.28, 0.615), Vector2(0.35, 0.63), Vector2(0.41, 0.675), Vector2(0.4, 0.7)], 20, true, -PI * 0.92, -PI * 0.08)
	b.pop_tint()
	b.pop()
	# chest console
	K.box(b, "paint", Vector3(0, 0.94, -0.335), Vector3(0.58, 0.2, 0.07), console, 0.025)
	K.box(b, "rubber", Vector3(-0.13, 0.92, -0.368), Vector3(0.14, 0.05, 0.01), dark, 0.0)
	for i in 2:
		PropKit.led(b, 0.08 + i * 0.07, 0.95, Color(0.2, 1.0, 0.3), 0.024, -0.372)
	PropKit.led(b, 0.0, 0.89, Color(1.0, 0.15, 0.1), 0.012, -0.372)
	PropKit.led(b, 0.04, 0.89, Color(0.25, 0.35, 1.0), 0.012, -0.372)
	K.bolts(b, Vector3(-0.22, 1.0, -0.37), Vector3(0.22, 1.0, -0.37), 5, 0.009, Color(0.4, 0.42, 0.42))
	b.push(PropKit.plane_xf(Vector3(0, 0.93, -0.367), Vector3.RIGHT, Vector3.FORWARD))
	PropKit.scratches(b, rng, 0.0, 0.0, 0.22, 0.07, 5, 0.0, Color(0.35, 0.35, 0.35), 0.002)
	b.pop()
	# panel seams round the barrel, rivets
	for y: float in [0.82, 1.06]:
		var rr := 0.465 if y < 1.0 else 0.445
		b.push_tint(deep)
		var pts := []
		var rad := []
		for q in 13:
			var a := lerpf(-PI * 0.95, -PI * 0.05, q / 12.0)
			pts.append(Vector3(cos(a) * rr, y, 0.03 + sin(a) * rr * 0.78))
			rad.append(0.006)
		b.tube("paint", pts, rad, 3)
		b.pop_tint()
	_scuffs(b, rng, Vector3(0, 0.95, 0.03), Vector3(0.47, 0.2, 0.37), 22, armour)
	# backpack, vents
	K.box(b, "paint", Vector3(0, 0.95, 0.38), Vector3(0.56, 0.4, 0.2), deep, 0.06)
	b.push(PropKit.plane_xf(Vector3(0, 0.95, 0.482), Vector3.LEFT, Vector3.BACK))
	PropKit.grille(b, 0, 0, 0.34, 0.2, 0.0)
	ArchKit.smudge(b, rng, "paint", deep, K.SOOT, 0, 0.2, 0.15, 0.2, 0.004, 0.6)
	b.pop()
	_add(model, d, "Body", b, bp)
	# helmet: a big dome sunk between the shoulders, the black T visor with a glint, the green beacon
	var hp := Vector3(0, 1.12, 0)
	var h := _pk(hp, false)
	h.push_tint(armour.lightened(0.06))
	h.lathe("paint", [Vector2(0.3, 1.02), Vector2(0.33, 1.12), Vector2(0.33, 1.24), Vector2(0.29, 1.35), Vector2(0.2, 1.42), Vector2(0.0, 1.45)], 20, true)
	h.pop_tint()
	# the visor: a wide dark band round the front and a bar down the middle (the frame's T), glass with a glint
	h.push_tint(dark)
	h.push(Transform3D(Basis.IDENTITY, Vector3(0, 0, 0)))
	h.lathe("rubber", [Vector2(0.335, 1.15), Vector2(0.345, 1.22), Vector2(0.338, 1.29), Vector2(0.31, 1.35)], 16, true, -PI * 0.8, -PI * 0.2)
	h.pop()
	h.pop_tint()
	K.box(h, "rubber", Vector3(0, 1.07, -0.318), Vector3(0.13, 0.2, 0.05), dark, 0.02)
	K.box(h, "glow_soft", Vector3(0.15, 1.31, -0.325), Vector3(0.09, 0.018, 0.01), Color(0.85, 0.95, 0.95), 0.0)
	for s: float in [-1.0, 1.0]:
		K.box(h, "paint", Vector3(0.17 * s, 1.08, -0.29), Vector3(0.15, 0.08, 0.06), light, 0.025)
		K.bolts(h, Vector3(0.12 * s, 1.08, -0.325), Vector3(0.22 * s, 1.08, -0.325), 2, 0.008, deep)
	K.box(h, "paint", Vector3(0, 1.45, -0.02), Vector3(0.18, 0.05, 0.14), dark, 0.015)
	K.box(h, "glow", Vector3(0, 1.48, -0.03), Vector3(0.14, 0.05, 0.1), Color(0.3, 1.0, 0.35), 0.012)
	K.rod(h, "steel", Vector3(0.22, 1.3, 0.1), Vector3(0.25, 1.6, 0.14), 0.008, dark, 4)
	_scuffs(h, rng, Vector3(0, 1.22, 0), Vector3(0.33, 0.22, 0.33), 14, armour)
	h.push(PropKit.plane_xf(Vector3(0.1, 1.33, -0.29), Vector3.RIGHT, Vector3.FORWARD))
	PropKit.scratches(h, rng, 0.0, 0.0, 0.15, 0.06, 4, 0.0)
	h.pop()
	_add(model, d, "Head", h, hp)
	# round ochre pauldrons + thick rounded arms (stun pistol in the ochre -X glove, a red lamp on the +X forearm)
	for s: float in [-1.0, 1.0]:
		var ap := Vector3(0.46 * s, 1.06, 0.0)
		var ak := _pk(ap, false)
		_ball(ak, "paint", ap + Vector3(0.04 * s, 0.07, 0.0), Vector3(0.18, 0.12, 0.2), ochre, 7, 14)
		_ball(ak, "paint", ap + Vector3(0.1 * s, 0.03, 0.0), Vector3(0.12, 0.08, 0.17), ochre.darkened(0.3), 5, 10)
		_scuffs(ak, rng, ap + Vector3(0.04 * s, 0.07, 0.0), Vector3(0.18, 0.12, 0.2), 6, ochre)
		K.rod(ak, "paint", ap + Vector3(0.08 * s, -0.04, 0), ap + Vector3(0.12 * s, -0.3, -0.04), 0.12, armour.darkened(0.04), 12)
		K.rod(ak, "rubber", ap + Vector3(0.12 * s, -0.3, -0.04), ap + Vector3(0.12 * s, -0.36, -0.06), 0.095, dark, 12)
		var fore := ochre if s < 0 else armour.lightened(0.1)
		_ball(ak, "paint", ap + Vector3(0.12 * s, -0.47, -0.1), Vector3(0.12, 0.14, 0.14), fore, 6, 12)
		if s < 0:
			K.box(ak, "steel", ap + Vector3(-0.1, -0.5, -0.3), Vector3(0.07, 0.09, 0.22), Color(0.15, 0.15, 0.15), 0.01)
			K.box(ak, "glow", ap + Vector3(-0.1, -0.5, -0.415), Vector3(0.03, 0.03, 0.01), Color(0.5, 0.8, 1.0), 0.0)
		else:
			_ball(ak, "glow", ap + Vector3(0.18, -0.44, -0.2), Vector3(0.018, 0.018, 0.012), Color(1.0, 0.12, 0.08), 3, 6)
			K.box(ak, "screen_worn", ap + Vector3(0.1, -0.4, -0.215), Vector3(0.1, 0.07, 0.01), Color(1, 1, 1), 0.0)
			K.rod(ak, "rubber", ap + Vector3(0.0, 0.0, -0.22), ap + Vector3(0.06, -0.38, -0.24), 0.018, dark, 6)
		_add(model, d, "Arm%s" % ("L" if s < 0 else "R"), ak, ap)
	var cp := Vector3(-0.54, 0.54, -0.44)
	var ch := _pk(cp)
	_ball(ch, "glow_soft", cp, Vector3.ONE * 0.08, Color(0.5, 0.8, 1.0), 4, 8)
	_add(model, d, "Charge", ch, cp, {}, false)
	return {"sprite_detail": d, "rig": "creature", "idle_style": 0, "ground_lock": true}


## Chips and scuffs on a rounded part (NPC pass 3): small flattened paint flecks on the front half of the
## ellipsoid (c, r): darker chips (bare primer / dirt) and lighter scrapes.
static func _scuffs(k: MeshKit, rng: RandomNumberGenerator, c: Vector3, r: Vector3, n: int, col: Color) -> void:
	for i in n:
		var a := rng.randf_range(PI * 0.15, PI * 0.85)
		var e := rng.randf_range(-0.9, 0.9)
		var dd := Vector3(cos(a) * cos(e), sin(e), -sin(a) * cos(e))
		var p := c + dd * r * 1.005
		var nrm := (dd / r).normalized()
		var s := rng.randf_range(0.012, 0.03)
		var b := Basis.looking_at(nrm, Vector3.UP if absf(nrm.y) < 0.95 else Vector3.RIGHT)
		k.push_tint(col.darkened(rng.randf_range(0.45, 0.7)) if i % 3 else col.lightened(0.35))
		k.push(Transform3D(b, p))
		k.sphere("paint", Vector3.ZERO, Vector3(s * rng.randf_range(0.6, 1.8), s * 0.6, 0.003), 2, 6)
		k.pop()
		k.pop_tint()


# ---------------------------------------------------------------------------------------------- CHEFSOLD
## The soldier chief of M2_00 (1, a Being; frames: a white-armoured trooper with a helmet, a red badge, a green
## chest light, brown boots, a rifle). Remake: a veteran in scuffed off-white plate armour over a dark undersuit,
## a helmet with a visor and a red rank badge, a chest unit with a green status light, pouches, brown boots, a
## battered rifle, soot and dust.
static func chefsold(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame (1.31 m high, ~0.8 m across the shoulders, 1.0 m with the
	# rifle): a padded white suit shaded cool teal, a round white hood with a red dot on the brow, a black visor band
	# across the eyes over the dark moustached face and its cigar, a red patch on the +X shoulder, orange cuffs and
	# gloves resting at the hips, a teal chest unit with green lights, a dark belt with the big green buckle light,
	# dark teal knee pads, wide brown boots, the rifle upright on the -X side (teal-white with red bands, an ochre
	# grip). Scuffed, dusty, the suit quilted with seams.
	var model := "CHEFSOLD"
	var d := _detail()
	var plate := Color(0.92, 0.95, 0.93)
	var shade := Color(0.5, 0.72, 0.68)
	var teal := Color(0.2, 0.45, 0.42)
	var under := Color(0.1, 0.16, 0.16)
	var boot := Color(0.5, 0.26, 0.08)
	var glove := Color(0.92, 0.55, 0.1)
	var red := Color(0.85, 0.1, 0.06)
	var skin := Color(0.5, 0.27, 0.12)
	for s: float in [-1.0, 1.0]:
		var hp := Vector3(0.15 * s, 0.46, 0.0)
		var lk := _pk(hp, false)
		var knee := Vector3(0.18 * s, 0.25, -0.06)
		K.rod(lk, "cloth", hp, knee, 0.11, plate, 12, 0.095)
		K.rod(lk, "cloth", knee, Vector3(0.18 * s, 0.13, 0.0), 0.09, shade.lerp(plate, 0.5), 12, 0.1)
		# the dark teal knee pad: a ring with a dark centre
		_ball(lk, "rubber", knee + Vector3(0, 0, -0.06), Vector3(0.085, 0.08, 0.05), teal, 6, 12)
		_ball(lk, "rubber", knee + Vector3(0, 0, -0.1), Vector3(0.045, 0.042, 0.02), under, 4, 8)
		# quilting seams down the leg
		lk.push_tint(shade)
		lk.tube("cloth", [hp + Vector3(0.0, -0.03, -0.1), knee.lerp(hp, 0.5) + Vector3(0, 0, -0.11), knee + Vector3(0, 0.08, -0.1)], [0.006, 0.006, 0.006], 3)
		lk.pop_tint()
		# wide brown boots: a rounded toe cap, a sole, a cuff, laces
		_ball(lk, "rubber", Vector3(0.18 * s, 0.08, -0.08), Vector3(0.13, 0.08, 0.19), boot, 6, 12)
		K.box(lk, "rubber", Vector3(0.18 * s, 0.015, -0.06), Vector3(0.25, 0.03, 0.38), boot.darkened(0.5), 0.012)
		K.rod(lk, "rubber", Vector3(0.18 * s, 0.1, 0.0), Vector3(0.18 * s, 0.19, 0.0), 0.11, boot.darkened(0.12), 12)
		for i in 3:
			K.rod(lk, "cloth", Vector3(0.14 * s, 0.11 + i * 0.025, -0.2), Vector3(0.22 * s, 0.11 + i * 0.025, -0.2), 0.005, boot.darkened(0.55), 4)
		_ball(lk, "grimy", Vector3(0.18 * s, 0.05, -0.2), Vector3(0.09, 0.04, 0.06), K.DIRT, 3, 6)
		_scuffs(lk, rng, Vector3(0.18 * s, 0.08, -0.08), Vector3(0.13, 0.08, 0.19), 5, boot)
		_add(model, d, "Leg%s" % ("L" if s < 0 else "R"), lk, hp)
	var bp := Vector3(0, 0.5, 0)
	var b := _pk(bp, false)
	# the suit: a padded barrel torso, white, the flanks shaded teal, quilted seams, the belt
	var suitf := func(_i: int, a: float) -> Color:
		return plate.lerp(shade, smoothstep(0.35, 0.95, absf(cos(a))) * 0.75)
	b.push(Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.75)), Vector3.ZERO))
	b.loft("cloth", [[Vector3(0, 0.44, 0), 0.25, 0.25], [Vector3(0, 0.54, 0), 0.3, 0.3], [Vector3(0, 0.68, 0), 0.33, 0.33], [Vector3(0, 0.82, 0), 0.33, 0.33],
		[Vector3(0, 0.93, 0), 0.26, 0.26], [Vector3(0, 0.98, 0), 0.12, 0.12]], plate, plate, 18, true, true, Vector3.BACK, suitf)
	b.pop()
	for y: float in [0.6, 0.74, 0.86]:
		var pts := []
		var rad := []
		for q in 11:
			var a := lerpf(-PI * 0.9, -PI * 0.1, q / 10.0)
			var rr := 0.335 if y < 0.9 else 0.3
			pts.append(Vector3(cos(a) * rr, y, sin(a) * rr * 0.75))
			rad.append(0.007)
		b.push_tint(shade.darkened(0.15))
		b.tube("cloth", pts, rad, 3)
		b.pop_tint()
	# teal side panels under the arms (the frame's dark-teal flanks with orange trim)
	for s: float in [-1.0, 1.0]:
		K.box(b, "paint", Vector3(0.29 * s, 0.7, -0.1), Vector3(0.06, 0.26, 0.16), teal, 0.02)
		K.box(b, "paint", Vector3(0.3 * s, 0.86, -0.1), Vector3(0.07, 0.07, 0.15), glove.darkened(0.1), 0.02)
	K.box(b, "rubber", Vector3(0, 0.46, -0.01), Vector3(0.58, 0.08, 0.48), under, 0.025)
	K.box(b, "steel", Vector3(0, 0.46, -0.256), Vector3(0.16, 0.09, 0.012), Color(0.2, 0.22, 0.22), 0.004)
	K.box(b, "glow", Vector3(0, 0.46, -0.264), Vector3(0.12, 0.06, 0.01), Color(0.2, 1.0, 0.3), 0.0)
	for s: float in [-1.0, 1.0]:
		K.box(b, "cloth", Vector3(0.17 * s, 0.46, -0.25), Vector3(0.09, 0.09, 0.05), Color(0.28, 0.3, 0.24), 0.015)
		K.bolts(b, Vector3(0.13 * s, 0.49, -0.278), Vector3(0.21 * s, 0.49, -0.278), 2, 0.006, Color(0.5, 0.48, 0.4))
	# chest unit: a teal panel, two green lights, red / blue pips, a vent
	K.box(b, "paint", Vector3(0, 0.68, -0.255), Vector3(0.26, 0.13, 0.04), teal, 0.012)
	for i in 2:
		PropKit.led(b, -0.05 + i * 0.1, 0.7, Color(0.2, 1.0, 0.3), 0.018, -0.277)
	PropKit.led(b, 0.0, 0.65, Color(1.0, 0.15, 0.1), 0.01, -0.277)
	PropKit.led(b, 0.03, 0.65, Color(0.25, 0.35, 1.0), 0.01, -0.277)
	K.bolts(b, Vector3(-0.11, 0.735, -0.277), Vector3(0.11, 0.735, -0.277), 4, 0.006, Color(0.5, 0.55, 0.55))
	K.box(b, "paint", Vector3(0.24, 0.84, -0.17), Vector3(0.1, 0.08, 0.02), red, 0.01)   # rank patch
	# backpack (life support), hoses
	K.box(b, "paint", Vector3(0, 0.74, 0.28), Vector3(0.46, 0.4, 0.16), shade, 0.05)
	K.box(b, "grimy", Vector3(0, 0.6, 0.37), Vector3(0.3, 0.08, 0.04), Color(0.25, 0.27, 0.26), 0.01)
	for s: float in [-1.0, 1.0]:
		PropKit.hose(b, [Vector3(0.2 * s, 0.84, 0.22), Vector3(0.2 * s, 0.94, 0.1), Vector3(0.12 * s, 0.95, 0.02)], 0.02, under)
	_scuffs(b, rng, Vector3(0, 0.7, 0), Vector3(0.33, 0.24, 0.25), 16, plate)
	b.push(PropKit.plane_xf(Vector3(-0.1, 0.56, -0.25), Vector3.RIGHT, Vector3.FORWARD))
	ArchKit.smudge(b, rng, "paint", plate, K.DIRT, 0.25, 0.0, 0.12, 0.08, 0.003, 0.5)
	b.pop()
	_add(model, d, "Body", b, bp)
	# hood: a big round white hood open at the front, the black visor band, the face, the cigar
	var hp2 := Vector3(0, 0.97, 0)
	var h := _pk(hp2, false)
	h.push_tint(plate)
	h.lathe("cloth", [Vector2(0.0, 0.93), Vector2(0.19, 0.95), Vector2(0.26, 1.02), Vector2(0.28, 1.12),
		Vector2(0.26, 1.22), Vector2(0.18, 1.3), Vector2(0.0, 1.33)], 18, true, -PI * 0.25, PI * 1.25)
	h.pop_tint()
	# the hood's rim round the face opening (shaded teal) and its brow
	h.push_tint(shade)
	h.tube("cloth", [Vector3(-0.19, 0.98, -0.18), Vector3(-0.2, 1.1, -0.19), Vector3(-0.16, 1.22, -0.18), Vector3(0, 1.27, -0.2), Vector3(0.16, 1.22, -0.18), Vector3(0.2, 1.1, -0.19), Vector3(0.19, 0.98, -0.18)], [0.03, 0.035, 0.035, 0.035, 0.035, 0.035, 0.03], 6, false)
	h.pop_tint()
	K.rod(h, "rubber", Vector3(-0.17, 0.99, -0.17), Vector3(0.17, 0.99, -0.17), 0.03, under, 6)   # chin ring
	_ball(h, "cr_skin", Vector3(0, 1.1, -0.06), Vector3(0.15, 0.15, 0.15), skin, 6, 12)
	_ball(h, "cr_skin", Vector3(0, 1.08, -0.2), Vector3(0.045, 0.04, 0.04), skin.lightened(0.08), 4, 8)  # nose
	# the black visor band across the eyes, a red light on it
	K.box(h, "rubber", Vector3(0, 1.15, -0.19), Vector3(0.36, 0.075, 0.06), Color(0.03, 0.03, 0.03), 0.025)
	K.box(h, "glow", Vector3(0.03, 1.15, -0.217), Vector3(0.02, 0.02, 0.008), Color(1.0, 0.12, 0.05), 0.0)
	for s: float in [-1.0, 1.0]:
		K.rod(h, "cloth", Vector3(0.0, 1.045, -0.21), Vector3(0.085 * s, 1.025, -0.19), 0.017, Color(0.05, 0.04, 0.03), 5)   # moustache
	K.rod(h, "paint", Vector3(-0.04, 1.01, -0.2), Vector3(-0.15, 0.99, -0.27), 0.012, Color(0.85, 0.82, 0.74), 6)
	K.box(h, "glow", Vector3(-0.155, 0.99, -0.272), Vector3(0.018, 0.018, 0.018), Color(1.0, 0.4, 0.1), 0.0)
	K.box(h, "glow", Vector3(0, 1.255, -0.235), Vector3(0.045, 0.045, 0.02), Color(1.0, 0.12, 0.05), 0.0)   # red brow dot
	K.rod(h, "steel", Vector3(0.21, 1.13, 0.0), Vector3(0.24, 1.38, 0.0), 0.008, under, 4)
	K.box(h, "glow", Vector3(0.24, 1.385, 0.0), Vector3(0.018, 0.018, 0.018), Color(1.0, 0.15, 0.08), 0.0)
	_scuffs(h, rng, Vector3(0, 1.13, 0), Vector3(0.28, 0.2, 0.28), 8, plate)
	_add(model, d, "Head", h, hp2)
	for s: float in [-1.0, 1.0]:
		var ap := Vector3(0.34 * s, 0.84, 0)
		var ak := _pk(ap, false)
		_ball(ak, "cloth", ap + Vector3(0.02 * s, 0.02, 0), Vector3(0.12, 0.11, 0.13), plate, 7, 12)
		var el := ap + Vector3(0.06 * s, -0.22, 0.02)
		K.rod(ak, "cloth", ap, el, 0.08, plate.lerp(shade, 0.3), 12)
		K.rod(ak, "cloth", el, ap + Vector3(0.03 * s, -0.33, -0.1), 0.075, plate.lerp(shade, 0.45), 12)
		# orange cuff and glove resting on the hip
		K.rod(ak, "paint", ap + Vector3(0.03 * s, -0.31, -0.08), ap + Vector3(0.03 * s, -0.35, -0.11), 0.082, glove.darkened(0.15), 12)
		_ball(ak, "rubber", ap + Vector3(0.02 * s, -0.39, -0.13), Vector3(0.075, 0.075, 0.08), glove, 6, 10)
		for f in 3:
			K.rod(ak, "rubber", ap + Vector3((0.0 + f * 0.02) * s, -0.4, -0.19), ap + Vector3((-0.01 + f * 0.02) * s, -0.43, -0.16), 0.016, glove.darkened(0.2), 5)
		if s > 0:
			_ball(ak, "paint", ap + Vector3(0.04, 0.06, -0.06), Vector3(0.07, 0.05, 0.06), red, 4, 8)   # the red shoulder patch
		else:
			for i in 3:
				K.rod(ak, "paint", ap + Vector3(-0.18, 0.02 - i * 0.04, 0.06), ap + Vector3(-0.24, 0.02 - i * 0.04, 0.06), 0.03, red, 8)
			# the rifle, upright at the side: a teal-white body, red bands, an ochre grip, a dark muzzle
			K.box(ak, "paint", ap + Vector3(-0.2, -0.12, 0.04), Vector3(0.065, 0.62, 0.09), shade.lerp(plate, 0.4), 0.014)
			K.box(ak, "steel", ap + Vector3(-0.21, 0.12, 0.06), Vector3(0.035, 0.2, 0.05), Color(0.25, 0.28, 0.28), 0.006)
			K.box(ak, "grimy", ap + Vector3(-0.21, -0.36, 0.08), Vector3(0.06, 0.16, 0.12), Color(0.62, 0.42, 0.12), 0.01)
			K.rod(ak, "steel", ap + Vector3(-0.21, 0.19, 0.06), ap + Vector3(-0.21, 0.34, 0.06), 0.016, Color(0.12, 0.12, 0.12), 6)
			K.box(ak, "glow", ap + Vector3(-0.21, -0.02, 0.015), Vector3(0.02, 0.02, 0.01), Color(1.0, 0.15, 0.08), 0.0)
			K.bolts(ak, ap + Vector3(-0.21, -0.25, 0.018), ap + Vector3(-0.21, 0.0, 0.018), 3, 0.006, Color(0.4, 0.42, 0.42))
		_add(model, d, "Arm%s" % ("L" if s < 0 else "R"), ak, ap)
	var cp := Vector3(-0.55, 1.16, 0.06)
	var ch := _pk(cp)
	_ball(ch, "glow_soft", cp, Vector3.ONE * 0.07, Color(1.0, 0.5, 0.2), 4, 8)
	_add(model, d, "Charge", ch, cp, {}, false)
	return {"sprite_detail": d, "rig": "creature", "idle_style": 0, "ground_lock": true}


# ---------------------------------------------------------------------------------------------- CHARDON / CRISTAU
## CHARDON (M1_00, 12): a thistle (frames: a purple spiky rosette with an orange heart, ~1 m across, low). Remake:
## a rosette of spiny purple leaves round a bristling orange flower head, dried brown leaf tips, dust.
static func chardon(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var model := "CHARDON"
	var d := _detail()
	var leaf := Color(0.26, 0.13, 0.3)
	var b := _pk(Vector3.ZERO)
	for i in 11:
		var a := TAU * i / 11.0 + rng.randf_range(-0.15, 0.15)
		var l := rng.randf_range(0.38, 0.5)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var pts := []
		var radii := []
		for j in 5:
			var t := j / 4.0
			pts.append(dir * l * t + Vector3(0, 0.08 + 0.18 * sin(t * PI * 0.8), 0))
			radii.append(lerpf(0.05, 0.008, t))
		b.push_tint(leaf.lerp(Color(0.45, 0.32, 0.18), 0.3 if i % 3 == 0 else 0.0))
		b.tube("foliage", pts, radii, 6)
		b.pop_tint()
		for j in [0, 2]:
			var p: Vector3 = pts[int(j) + 1]
			var side := dir.cross(Vector3.UP)
			for s: float in [-1.0, 1.0]:
				_spike(b, p, side * s + Vector3(0, 0.3, 0), 0.05, 0.005, leaf.lightened(0.1), Color(0.6, 0.55, 0.45), "cr_horn")
	_ball(b, "cr_skin", Vector3(0, 0.28, 0), Vector3(0.12, 0.1, 0.12), Color(0.45, 0.28, 0.15), 6, 10)
	for i in 18:
		var a := rng.randf() * TAU
		var e := rng.randf_range(0.2, 1.4)
		var n := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
		_spike(b, Vector3(0, 0.3, 0) + n * 0.1, n, 0.1, 0.01, Color(0.85, 0.45, 0.1), Color(1.0, 0.75, 0.3), "cr_horn")
	_ball(b, "rock", Vector3(0, 0.0, 0), Vector3(0.35, 0.04, 0.35), K.SOIL[1], 4, 10)
	_add(model, d, "Body", b, Vector3.ZERO)
	return {"sprite_detail": d, "rig": "static"}


## CRISTAU (M2_00, 1): a cluster of teal crystals lying low (~1.5 m across, 0.3 m high). Remake: teal hexagonal
## crystal prisms breaking out of a cracked rock bed, a faint inner glow, dust in the joints, a few broken shards.
static func cristau(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var model := "CRISTAU"
	var d := _detail()
	var b := _pk(Vector3.ZERO, false)
	K.grit(b, 0.1)
	_ball(b, "rock", Vector3(0, 0.0, 0), Vector3(0.75, 0.12, 0.4), Color(0.42, 0.36, 0.34), 6, 14)
	for i in 9:
		var a := lerpf(-1.3, 1.3, i / 8.0) + rng.randf_range(-0.1, 0.1)
		var base := Vector3(sin(a) * 0.5, 0.05, rng.randf_range(-0.15, 0.15))
		var dir := Vector3(sin(a) * 1.4, 0.7, rng.randf_range(-0.3, 0.3)).normalized()
		var l := rng.randf_range(0.25, 0.55)
		var r := rng.randf_range(0.04, 0.08)
		var x := dir.cross(Vector3.UP).normalized()
		b.push(Transform3D(Basis(x, dir, x.cross(dir)), base))
		b.push_tint(Color(0.2, 0.6, 0.55).lerp(Color(0.5, 0.75, 0.7), rng.randf()))
		b.lathe("grimy_glass", [Vector2(r, 0.0), Vector2(r, l * 0.8), Vector2(0.002, l)], 6, false)
		b.pop_tint()
		b.push_tint(Color(0.3, 0.9, 0.8))
		b.cyl("glow_soft", Vector3(0, 0.02, 0), r * 0.35, r * 0.2, l * 0.6, 5, false)
		b.pop_tint()
		b.pop()
	ArchKit.debris(b, rng, Vector3.ZERO, 0.8, 5)
	_add(model, d, "Body", b, Vector3.ZERO)
	return {"sprite_detail": d, "rig": "static"}


# ---------------------------------------------------------------------------------------------- COMREB
## The countdown of M2_00 (1, 15 units up; frames 59..68 = the red digits 0..9, stepped down by the level script,
## op 0x2B). Remake: a rugged seven-segment display box on a post: each segment lit red or dark, a bezel with
## screws, a cable, a red lamp; it shows the digit the script sets.
static func comreb(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var model := "COMREB"
	var d := _detail()
	var b := _pk(Vector3.ZERO, true)
	var h := 0.84
	K.box(b, "hull", Vector3(0, h * 0.5, 0.05), Vector3(0.7, h, 0.12), Color(0.24, 0.26, 0.25), 0.03)
	K.box(b, "grimy", Vector3(0, h * 0.5, -0.012), Vector3(0.6, h - 0.1, 0.01), Color(0.05, 0.05, 0.05), 0.0)
	for c in [[-0.3, 0.05], [0.3, 0.05], [-0.3, h - 0.05], [0.3, h - 0.05]]:
		K.box(b, "steel", Vector3(c[0], c[1], -0.012), Vector3(0.025, 0.025, 0.01), Color(0.4, 0.4, 0.4), 0.004)
	K.rod(b, "steel", Vector3(0, -0.94, 0.12), Vector3(0, 0.05, 0.12), 0.03, Color(0.25, 0.25, 0.25), 8)
	K.cables(b, rng, Vector3(0.1, 0.1, 0.12), Vector3(0.2, -0.9, 0.3), 1, 0.1)
	K.lamp(b, Vector3(0.28, h + 0.03, 0.05), Vector3.UP, 0.03, Color(1.0, 0.2, 0.1), "glow_blink")
	b.push(PropKit.plane_xf(Vector3(0, 0.0, 0.112), Vector3.LEFT, Vector3.BACK))
	ArchKit.smudge(b, rng, "hull", Color(0.24, 0.26, 0.25), K.RUST, 0.0, 0.3, 0.2, 0.25, 0.0, 0.5)
	b.pop()
	_add(model, d, "Body", b, Vector3.ZERO)
	# segments a..g of a 0.42 x 0.66 digit, each as a lit and a dark part
	var w := 0.42
	var dh := 0.66
	var t := 0.07
	var y0 := (h - dh) * 0.5
	# seen from the front (-Z) the model's -X is on the viewer's right: b, c on -X
	var segs := [[0.0, dh, true], [-w * 0.5, dh * 0.75, false], [-w * 0.5, dh * 0.25, false], [0.0, 0.0, true],
		[w * 0.5, dh * 0.25, false], [w * 0.5, dh * 0.75, false], [0.0, dh * 0.5, true]]
	for i in 7:
		var sg: Array = segs[i]
		var c := Vector3(sg[0], y0 + sg[1], -0.02)
		var size := Vector3(w - t, t, 0.012) if sg[2] else Vector3(t, dh * 0.5 - t, 0.012)
		for lit in [true, false]:
			var sk := _pk(c, false)
			K.box(sk, "glow" if lit else "grimy", c, size, Color(1.0, 0.08, 0.04) if lit else Color(0.12, 0.05, 0.04), 0.008)
			_add(model, d, "Seg%d%s" % [i, "on" if lit else "off"], sk, c, {"seg": i, "lit": true} if lit else {"seg": i}, false)
	return {"sprite_detail": d, "rig": "digit"}


# ---------------------------------------------------------------------------------------------- DCA1
## The flak bursts of M2_00 (3, round the DELTA; the level script shows them and steps frames 5..10, then hides
## them). Remake: an anti-aircraft shell burst: a white-orange fire core with shrapnel sparks inside a growing,
## darkening cloud of smoke puffs; the script's frames drive its growth.
static func dca1(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var model := "DCA1"
	var d := _detail()
	var c := Vector3(0, 0.75, 0)
	var f := _pk(c, false)
	_ball(f, "glow", c, Vector3.ONE * 0.35, Color(1.0, 0.65, 0.25), 6, 12)
	_ball(f, "glow_soft", c, Vector3.ONE * 0.55, Color(1.0, 0.35, 0.08), 6, 12)
	for i in 14:
		var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		f.push_tint(Color(1.0, 0.8, 0.4))
		f.rod("glow", c + n * 0.3, c + n * rng.randf_range(0.6, 0.9), 0.012, 4, true, 0.002)
		f.pop_tint()
	_add(model, d, "BurstFire", f, c, {"burst": "fire"}, false)
	var s := _pk(c, false)
	for i in 11:
		var n2 := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1), rng.randf_range(-1, 1)).normalized()
		_ball(s, "matte", c + n2 * rng.randf_range(0.2, 0.45), Vector3.ONE * rng.randf_range(0.22, 0.36), Color(0.16, 0.14, 0.13).lerp(Color(0.35, 0.3, 0.28), rng.randf()), 5, 9)
	_add(model, d, "BurstSmoke", s, c, {"burst": "smoke"}, false)
	return {"sprite_detail": d, "rig": "flak"}
