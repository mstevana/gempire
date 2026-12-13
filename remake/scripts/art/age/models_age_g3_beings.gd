extends RefCounted
## AGE art group 3: Beings and creatures (sprite models in the original: pre-drawn distance frames only) as
## animated 3D models on the frames' silhouettes, colours and sizes (the billboard's world size, focal 200;
## the root scales them in M1_01). Facing -Z. Parts by role (age_g3_art.gd plays idle / move / attack /
## hit / death from AgeCombat's record):
##   GORE (Being 50): a hooded insectoid brute with bulging green eyes and four long clawed arms (1.38 m).
##   GREMLIN (Being 44): a small armoured gremlin, horned shoulder plates, an orange visor face (1.06 m).
##   MARCHAND (Being 32): the merchant: a heavy orange exo-suit, blue-striped helmet, ribbed mechanical arms,
##     pouches and a pack of wares (1.35 m).
##   MEDUSE / MEDUSE2 (creatures 2 / 12): a floating purple jellyfish, a pulsing bell over trailing tentacles
##     with glowing orange nodules (1.06 m).
##   MOTO / MOTO2 (Being 33, teal in the fortress / purple in the city): a hover bike with its armoured rider,
##     front lamp, side intakes, hover jets, a nose gun (1.37 m).
##   MUTANTE (Being 47): a chained orange mutant crouched in a teal cage frame with frond spikes (1.39 m).
##   PIEUVRE / PIEUVRE2 (creature 4, city / desert): a floating eight-legged "octopus" spider, 0.4 m off the
##     ground, a glossy body with red eye clusters and fangs (0.8 m).
##   NBC / NBC2 / NBC3 (ids 610 / 611): markers whose sprite frames are fully transparent: they draw nothing in
##     the original, so nothing in the remake either (declared hidden, like GE's NULOS).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const K := preload("res://scripts/art/age/age_g3_kit.gd")
const B := preload("res://scripts/art/age/age_g3_build.gd")

const MODELS := {
	"GORE": "gore",
	"GREMLIN": "gremlin",
	"MARCHAND": "marchand",
	"MEDUSE": "meduse",
	"MEDUSE2": "meduse2",
	"MOTO": "moto",
	"MOTO2": "moto2",
	"MUTANTE": "mutante",
	"PIEUVRE": "pieuvre",
	"PIEUVRE2": "pieuvre2",
	"NBC": "hidden",
	"NBC2": "hidden",
	"NBC3": "hidden",
}


static func part(parts: Array, name: String, pivot: Vector3, parent: String, role: String, side := 0.0, phase := 0.0) -> MeshKit:
	var k := B.part_kit(pivot)
	parts.append({"name": name, "kit": k, "pivot": pivot, "parent": parent, "role": role, "side": side, "phase": phase})
	return k


## A tapered limb segment with ball ends.
static func limb(k: MeshKit, key: String, a: Vector3, b: Vector3, r0: float, r1: float, col: Color, segs := 8) -> void:
	k.push_tint(col)
	k.rod(key, a, b, r0, segs, true, r1)
	k.sphere(key, a, Vector3.ONE * r0 * 1.05, 4, segs)
	k.sphere(key, b, Vector3.ONE * r1 * 1.05, 4, segs)
	k.pop_tint()


static func ball(k: MeshKit, key: String, c: Vector3, r: Vector3, col: Color, rings := 6, segs := 10) -> void:
	k.push_tint(col)
	k.sphere(key, c, r, rings, segs)
	k.pop_tint()


## Ring bands (armour segments) around a limb from a to b.
static func bands(k: MeshKit, key: String, a: Vector3, b: Vector3, r: float, n: int, col: Color) -> void:
	k.push_tint(col)
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		k.rod(key, p - (b - a).normalized() * 0.012, p + (b - a).normalized() * 0.012, r, 8)
	k.pop_tint()


## Claws: n curved spikes from p along d.
static func claws(k: MeshKit, p: Vector3, d: Vector3, n: int, l: float, col: Color) -> void:
	var side := d.cross(Vector3.UP)
	if side.length() < 0.1:
		side = Vector3.RIGHT
	side = side.normalized()
	k.push_tint(col)
	for i in n:
		var o := side * (i - (n - 1) * 0.5) * 0.035
		var a := p + o
		var b := a + d * l * 0.6 + Vector3(0, -l * 0.15, 0)
		var c := b + d * l * 0.4 + Vector3(0, -l * 0.3, 0)
		k.tube("chitin", [a, b, c], [0.016, 0.01, 0.002], 5, false)
	k.pop_tint()


## Pass 3 detail helpers. Small bumps (warts, scale knobs) on the front / sides of an ellipsoid (centre c, radii r).
static func warts(k: MeshKit, rng: RandomNumberGenerator, key: String, c: Vector3, r: Vector3, n: int, s: float, col: Color, back := false) -> void:
	k.push_tint(col)
	for i in n:
		var u := rng.randf_range(-PI * 0.85, PI * 0.85) if back else rng.randf_range(-PI * 0.55, PI * 0.55)
		var v := rng.randf_range(-0.9, 0.9)
		var d := Vector3(sin(u) * cos(v), sin(v), -cos(u) * cos(v))
		k.sphere(key, c + d * r, Vector3.ONE * s * rng.randf_range(0.6, 1.3), 3, 5)
	k.pop_tint()


## An armour plate: a bevelled slab at c turned by basis b, with rivets in its corners and a dark worn edge line.
static func plate(k: MeshKit, key: String, c: Vector3, size: Vector3, b: Basis, col: Color, rivet := true) -> void:
	k.push(Transform3D(b, c))
	k.push_tint(col)
	k.box(key, Vector3.ZERO, size, minf(size.z * 0.45, 0.012))
	k.pop_tint()
	k.push_tint(col.darkened(0.45))
	k.box(key, Vector3(0, -size.y * 0.5 + 0.004, -size.z * 0.5), Vector3(size.x * 0.96, 0.006, 0.004))
	k.pop_tint()
	if rivet:
		k.push_tint(Color(0.3, 0.28, 0.26))
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				k.sphere("steel", Vector3(sx * (size.x * 0.5 - 0.018), sy * (size.y * 0.5 - 0.016), -size.z * 0.5), Vector3.ONE * 0.008, 2, 5)
		k.pop_tint()
	k.pop()


## Scars / creases: thin dark curved lines over an ellipsoid's front.
static func scars(k: MeshKit, rng: RandomNumberGenerator, key: String, c: Vector3, r: Vector3, n: int, col: Color) -> void:
	k.push_tint(col)
	for i in n:
		var u := rng.randf_range(-1.2, 1.2)
		var v := rng.randf_range(-0.7, 0.7)
		var du := rng.randf_range(0.15, 0.35) * (1.0 if rng.randf() < 0.5 else -1.0)
		var dv := rng.randf_range(-0.25, 0.25)
		var pts := []
		for j in 3:
			var uu := u + du * j * 0.5
			var vv := v + dv * j * 0.5
			pts.append(c + Vector3(sin(uu) * cos(vv), sin(vv), -cos(uu) * cos(vv)) * r * 1.005)
		k.tube(key, pts, [0.004, 0.006, 0.003], 4, false)
	k.pop_tint()


static func hidden(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return {"hidden": true}


# =====================================================================================================
# GORE: 1.47 x 1.36 m.
static func gore(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame (1.47 x 1.36 m): a squat, bulky orange-brown brute: a thick
	# torso (0.6 m) with violet slotted armour plates down both sides of the orange ribbed chest, violet shoulder
	# pads, the violet belt with the red buckle and hip plates; the head a ridged cone (crest to 1.33 m) widening to
	# the cheeks with small side spikes, huge slanted green eyes with dark pupils, a dark fanged mouth; two pairs of
	# thick arms reaching out to the frame's edges (claws at ~0.5 and ~0.3 m), short heavy legs on wide feet with a
	# violet toe band. Detail: warts, scars, chitin ridges, rivets, worn plate edges, a pouch.
	var parts := []
	var shell := Color(0.74, 0.4, 0.08)
	var hide := Color(0.56, 0.29, 0.07)
	var dark := Color(0.26, 0.13, 0.05)
	var violet := Color(0.46, 0.34, 0.55)
	var lilac := Color(0.7, 0.6, 0.78)
	var hip := Vector3(0, 0.4, 0)
	part(parts, "Rig", Vector3(0, 0, 0), "", "rig")
	var t := part(parts, "Torso", hip, "Rig", "torso")
	# the trunk: a broad barrel, darker at the back
	ball(t, "organic", Vector3(0, 0.63, 0.03), Vector3(0.28, 0.27, 0.21), hide, 8, 14)
	ball(t, "organic", Vector3(0, 0.5, 0.02), Vector3(0.25, 0.14, 0.19), hide.darkened(0.1), 6, 14)
	# the orange ribbed chest between the plates
	for i in 7:
		var y := 0.5 + i * 0.05
		var w := 0.1 - absf(i - 3) * 0.008
		t.push_tint(shell.lightened(0.12) if i % 2 == 0 else shell)
		t.tube("organic", [Vector3(-w, y, -0.18), Vector3(0, y - 0.006, -0.215), Vector3(w, y, -0.18)], [0.016, 0.02, 0.016], 6, true)
		t.pop_tint()
	ball(t, "organic", Vector3(0, 0.66, -0.15), Vector3(0.12, 0.2, 0.07), dark, 6, 10)   # the dark gap behind the ribs
	# violet slotted armour plates down both sides of the chest, black slots in them
	for s in [-1.0, 1.0]:
		for j in 3:
			var y := 0.53 + j * 0.105
			plate(t, "paint", Vector3(s * 0.165, y, -0.17 + absf(j - 1) * 0.01), Vector3(0.14, 0.09, 0.03), Basis(Vector3.UP, s * 0.45), violet.lightened(0.18 if j == 1 else 0.05))
			t.push_tint(Color(0.04, 0.03, 0.05))
			t.push(Transform3D(Basis(Vector3.UP, s * 0.45), Vector3(s * 0.168, y, -0.188)))
			t.box("plastic", Vector3(s * 0.01, 0.0, 0.0), Vector3(0.07, 0.016, 0.006))
			t.pop()
			t.pop_tint()
		# shoulder pads: layered violet domes with a pale rim
		t.push(Transform3D(Basis(Vector3.BACK, s * 0.35), Vector3(s * 0.26, 0.87, 0.0)))
		ball(t, "grime_paint", Vector3.ZERO, Vector3(0.14, 0.065, 0.15), violet, 6, 12)
		ball(t, "grime_paint", Vector3(0, -0.035, 0), Vector3(0.155, 0.03, 0.16), lilac, 4, 12)
		t.pop()
		K.rivets(t, Vector3(s * 0.2, 0.9, -0.12), Vector3(s * 0.33, 0.84, -0.12), 3, 0.012)
		# hip plates
		plate(t, "paint", Vector3(s * 0.27, 0.34, -0.06), Vector3(0.1, 0.12, 0.05), Basis(Vector3.UP, s * 0.7), violet)
	t.push_tint(Color(0.3, 0.2, 0.12))
	t.box("cloth", Vector3(-0.31, 0.27, 0.02), Vector3(0.07, 0.1, 0.12), 0.02)   # a pouch on the left hip
	t.pop_tint()
	# the belt with the red buckle
	t.push_tint(violet.darkened(0.15))
	t.cyl("cloth", Vector3(0, 0.41, 0.02), 0.27, 0.26, 0.07, 18, false)
	t.pop_tint()
	t.push_tint(lilac)
	t.cyl("cloth", Vector3(0, 0.445, 0.02), 0.275, 0.275, 0.01, 18, false)
	t.pop_tint()
	t.push_tint(Color(0.85, 0.08, 0.06))
	t.box("plastic", Vector3(0, 0.41, -0.255), Vector3(0.1, 0.08, 0.03), 0.008)
	t.pop_tint()
	t.push_tint(Color(0.35, 0.33, 0.3))
	t.box("steel", Vector3(0, 0.41, -0.272), Vector3(0.05, 0.035, 0.008), 0.003)
	t.pop_tint()
	warts(t, rng, "organic", Vector3(0, 0.66, 0.03), Vector3(0.28, 0.25, 0.21), 12, 0.016, hide.lightened(0.12), true)
	scars(t, rng, "organic", Vector3(0, 0.62, 0.03), Vector3(0.28, 0.26, 0.21), 5, dark)
	# head: a ridged cone widening to the cheeks
	var h := part(parts, "Head", Vector3(0, 0.88, 0.0), "Torso", "head")
	h.push(Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.82)), Vector3(0, 0, -0.02)))
	h.push_tint(shell)
	h.lathe("organic", [Vector2(0.18, 0.78), Vector2(0.25, 0.84), Vector2(0.285, 0.92), Vector2(0.26, 1.0), Vector2(0.2, 1.08), Vector2(0.13, 1.17), Vector2(0.07, 1.25), Vector2(0.025, 1.31), Vector2(0.0, 1.33)], 16, true)
	h.pop_tint()
	h.pop()
	# the crest: a knobbed ridge up the middle and dark ridge lines down to the brows
	for i in 6:
		var f := i / 5.0
		ball(h, "organic", Vector3(0, lerpf(1.08, 1.33, f), lerpf(-0.17, -0.01, f)), Vector3(0.028, 0.035, 0.03) * (1.0 - f * 0.4), shell.darkened(0.2 + 0.1 * (i % 2)), 3, 6)
	for s in [-1.0, 0.0, 1.0]:
		h.push_tint(dark)
		h.tube("organic", [Vector3(s * 0.05, 1.24, -0.06), Vector3(s * 0.09, 1.12, -0.15), Vector3(s * 0.11, 1.03, -0.2)], [0.006, 0.008, 0.005], 4, false)
		h.pop_tint()
	# cheek spikes, pointing out and down
	for s in [-1.0, 1.0]:
		h.push_tint(shell.darkened(0.15))
		h.tube("organic", [Vector3(s * 0.26, 0.95, -0.04), Vector3(s * 0.33, 0.93, -0.05), Vector3(s * 0.38, 0.89, -0.05)], [0.03, 0.016, 0.003], 5, false)
		h.tube("organic", [Vector3(s * 0.22, 1.05, -0.04), Vector3(s * 0.28, 1.06, -0.05), Vector3(s * 0.32, 1.05, -0.05)], [0.02, 0.01, 0.002], 5, false)
		h.pop_tint()
	warts(h, rng, "organic", Vector3(0, 1.0, -0.02), Vector3(0.24, 0.2, 0.2), 10, 0.012, shell.lightened(0.15))
	var eyes := part(parts, "Eyes", Vector3(0, 0.95, -0.2), "Head", "glow")
	for s in [-1.0, 1.0]:
		h.push(Transform3D(Basis(Vector3.FORWARD, -s * 0.42), Vector3(s * 0.105, 0.95, -0.19)))
		ball(h, "organic", Vector3.ZERO, Vector3(0.1, 0.165, 0.06), Color(0.06, 0.1, 0.03), 6, 10)   # dark socket rim
		h.pop()
		eyes.push(Transform3D(Basis(Vector3.FORWARD, -s * 0.42), Vector3(s * 0.105, 0.95, -0.215)))
		ball(eyes, "glow", Vector3(0, 0, -0.008), Vector3(0.082, 0.145, 0.045), Color(0.3, 1.0, 0.25), 6, 10)
		ball(eyes, "plastic", Vector3(s * 0.012, -0.01, -0.045), Vector3(0.03, 0.04, 0.012), Color(0.05, 0.08, 0.03), 4, 8)
		ball(eyes, "glow_soft", Vector3(s * -0.012, 0.004, -0.055), Vector3(0.013, 0.014, 0.006), Color(1.0, 1.0, 1.0), 3, 6)
		eyes.pop()
	# the mouth: a dark slot with fangs (jaw part)
	var jaw := part(parts, "Jaw", Vector3(0, 0.82, -0.18), "Head", "jaw")
	jaw.push_tint(Color(0.06, 0.03, 0.02))
	jaw.box("organic", Vector3(0, 0.8, -0.205), Vector3(0.14, 0.05, 0.03), 0.012)
	jaw.pop_tint()
	for i in 5:
		var x := (i - 2) * 0.026
		jaw.push_tint(Color(0.85, 0.78, 0.6))
		jaw.cyl("organic", Vector3(x, 0.812 - (0.006 if i % 2 else 0.0), -0.222), 0.008, 0.0, -0.028, 5, false)
		jaw.pop_tint()
	for s in [-1.0, 1.0]:
		jaw.push_tint(dark)
		jaw.tube("organic", [Vector3(s * 0.08, 0.83, -0.2), Vector3(s * 0.075, 0.78, -0.23), Vector3(s * 0.03, 0.75, -0.24)], [0.02, 0.014, 0.004], 5, false)
		jaw.pop_tint()
	# two pairs of thick arms out to the frame's edges
	for s in [-1.0, 1.0]:
		var sd := "L" if s < 0 else "R"
		var sh := Vector3(s * 0.31, 0.84, 0.0)
		var arm := part(parts, "Arm" + sd, sh, "Torso", "arm", s, 0.0)
		var el := sh + Vector3(s * 0.2, -0.13, -0.05)
		limb(arm, "organic", sh, el, 0.08, 0.068, shell)
		bands(arm, "organic", sh.lerp(el, 0.15), el, 0.083, 3, hide)
		var fo := part(parts, "Fore" + sd, el, "Arm" + sd, "fore", s)
		var wr := el + Vector3(s * 0.21, -0.2, -0.04)
		limb(fo, "organic", el, wr, 0.066, 0.05, shell.darkened(0.06))
		bands(fo, "organic", el, wr, 0.065, 2, hide.darkened(0.1))
		claws(fo, wr, Vector3(s * 0.55, -0.7, -0.45).normalized(), 3, 0.16, Color(0.85, 0.72, 0.5))
		var sh2 := Vector3(s * 0.25, 0.62, -0.06)
		var arm2 := part(parts, "Arm2" + sd, sh2, "Torso", "arm", s, 1.6)
		var el2 := sh2 + Vector3(s * 0.2, -0.13, -0.06)
		limb(arm2, "organic", sh2, el2, 0.06, 0.05, shell.darkened(0.12))
		var wr2 := el2 + Vector3(s * 0.2, -0.19, -0.04)
		limb(arm2, "organic", el2, wr2, 0.05, 0.04, shell.darkened(0.18))
		bands(arm2, "organic", el2, wr2, 0.05, 2, hide.darkened(0.15))
		claws(arm2, wr2, Vector3(s * 0.5, -0.75, -0.4).normalized(), 3, 0.13, Color(0.85, 0.72, 0.5))
		# short heavy legs on wide feet
		var hp := Vector3(s * 0.15, 0.38, 0.02)
		var leg := part(parts, "Leg" + sd, hp, "Rig", "leg", s)
		var kn := hp + Vector3(s * 0.07, -0.16, -0.06)
		limb(leg, "organic", hp, kn, 0.13, 0.11, shell.darkened(0.1))
		ball(leg, "grime_paint", kn + Vector3(0, 0.01, -0.07), Vector3(0.08, 0.07, 0.05), violet, 5, 8)
		var shin := part(parts, "Shin" + sd, kn, "Leg" + sd, "shin", s)
		var an := kn + Vector3(s * 0.02, -0.14, 0.04)
		limb(shin, "organic", kn, an, 0.1, 0.085, hide)
		shin.push_tint(shell)
		shin.box("organic", an + Vector3(s * 0.02, -0.04, -0.06), Vector3(0.25, 0.09, 0.32), 0.035)
		shin.pop_tint()
		shin.push_tint(lilac.darkened(0.1))
		shin.box("grime_paint", an + Vector3(s * 0.02, -0.07, -0.2), Vector3(0.25, 0.03, 0.05), 0.008)
		shin.pop_tint()
		claws(shin, an + Vector3(s * 0.02, -0.05, -0.2), Vector3(s * 0.1, -0.3, -1.0).normalized(), 3, 0.06, Color(0.2, 0.12, 0.08))
	return {"visibility_end": 160.0, "parts": parts, "being": "humanoid"}


# =====================================================================================================
# GREMLIN: 0.96 x 1.06 m.
static func gremlin(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame (~1.05 m high, ~0.94 m wide): the big orange bulb head (0.47 ..
	# 0.95 m, widest at the top) carved like a mask (brow arches, nose ridge, cheek plates, a dark mouth with pale
	# studs) under a pointed dark-purple faceted hood (green lamps at its rim ends) with pale lilac horns curving down
	# its sides to the lilac shoulder balls; the orange belt right under the chin, a short purple body, thin arms
	# hanging to dark claws with orange tips, purple legs splayed to the ground. Detail: hood seams and rivets, a
	# chipped belt with a pale tag, worn horn rings, skin pits.
	var parts := []
	var armour := Color(0.36, 0.24, 0.44)
	var hood := Color(0.27, 0.17, 0.33)
	var dark := Color(0.17, 0.11, 0.2)
	var lilac := Color(0.74, 0.64, 0.86)
	var orange := Color(0.9, 0.5, 0.06)
	var brown := Color(0.5, 0.24, 0.05)
	part(parts, "Rig", Vector3.ZERO, "", "rig")
	var t := part(parts, "Torso", Vector3(0, 0.3, 0), "Rig", "torso")
	ball(t, "hull", Vector3(0, 0.34, 0.02), Vector3(0.16, 0.13, 0.13), armour, 6, 12)
	ball(t, "hull", Vector3(0, 0.26, 0.02), Vector3(0.12, 0.07, 0.1), dark, 5, 10)
	# the orange belt under the chin, a pale tag, rivets
	t.push_tint(Color(0.95, 0.6, 0.1))
	t.cyl("grime_paint", Vector3(0, 0.43, 0.02), 0.19, 0.18, 0.07, 16, false)
	t.pop_tint()
	t.push_tint(Color(0.55, 0.3, 0.06))
	t.cyl("grime_paint", Vector3(0, 0.396, 0.02), 0.185, 0.185, 0.008, 16, false)
	t.pop_tint()
	t.push_tint(Color(0.95, 0.92, 0.85))
	t.box("plastic", Vector3(0.13, 0.43, -0.15), Vector3(0.025, 0.05, 0.02), 0.004)
	t.pop_tint()
	K.rivets(t, Vector3(-0.15, 0.43, -0.12), Vector3(0.08, 0.43, -0.18), 4, 0.01)
	for s in [-1.0, 1.0]:
		ball(t, "hull", Vector3(s * 0.2, 0.6, 0.02), Vector3(0.075, 0.075, 0.075), lilac, 6, 10)   # lilac shoulder balls
		ball(t, "hull", Vector3(s * 0.2, 0.6, 0.02), Vector3(0.08, 0.02, 0.08), lilac.darkened(0.3), 3, 10)
	var h := part(parts, "Head", Vector3(0, 0.5, 0), "Torso", "head")
	# the bulb: wide upper dome tapering down to the chin (faceted, mask-like)
	h.push(Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.8)), Vector3(0, 0, -0.02)))
	h.push_tint(orange)
	h.lathe("skin", [Vector2(0.03, 0.47), Vector2(0.08, 0.5), Vector2(0.13, 0.56), Vector2(0.19, 0.64), Vector2(0.24, 0.72), Vector2(0.27, 0.8), Vector2(0.275, 0.86), Vector2(0.22, 0.9)], 12, false)
	h.pop_tint()
	h.pop()
	# the mask: brow arches, nose ridge, cheek plates, mouth
	for s in [-1.0, 1.0]:
		h.push_tint(brown)
		h.tube("skin", [Vector3(s * 0.02, 0.8, -0.215), Vector3(s * 0.1, 0.84, -0.205), Vector3(s * 0.2, 0.8, -0.16)], [0.012, 0.018, 0.01], 5, false)
		h.tube("skin", [Vector3(s * 0.04, 0.73, -0.215), Vector3(s * 0.11, 0.71, -0.2), Vector3(s * 0.18, 0.73, -0.16)], [0.008, 0.01, 0.007], 4, false)
		h.pop_tint()
		ball(h, "skin", Vector3(s * 0.11, 0.765, -0.19), Vector3(0.05, 0.03, 0.02), Color(0.35, 0.16, 0.04), 4, 8)   # sunk eye pits
		h.push(Transform3D(Basis(Vector3.UP, s * 0.5), Vector3(s * 0.13, 0.63, -0.15)))
		h.push_tint(orange.darkened(0.12))
		h.box("skin", Vector3.ZERO, Vector3(0.09, 0.08, 0.025), 0.01)   # cheek plates
		h.pop_tint()
		h.pop()
	h.push_tint(orange.lightened(0.1))
	h.tube("skin", [Vector3(0, 0.8, -0.215), Vector3(0, 0.7, -0.225), Vector3(0, 0.64, -0.2)], [0.014, 0.02, 0.016], 5)
	h.pop_tint()
	h.push_tint(Color(0.16, 0.07, 0.03))
	h.box("skin", Vector3(0, 0.575, -0.15), Vector3(0.1, 0.035, 0.03), 0.01)
	h.pop_tint()
	for i in 5:
		var a := lerpf(-1.0, 1.0, i / 4.0)
		ball(h, "hull", Vector3(a * 0.05, 0.575 + (0.012 if i % 2 else -0.012), -0.167), Vector3.ONE * 0.011, lilac, 3, 5)
	for i in 3:
		ball(h, "hull", Vector3((i - 1) * 0.06, 0.87, -0.19), Vector3.ONE * 0.014, Color(0.95, 0.9, 0.8), 3, 5)
	warts(h, rng, "skin", Vector3(0, 0.72, -0.02), Vector3(0.22, 0.14, 0.17), 12, 0.008, orange.darkened(0.3))
	# the hood: a pointed dark-purple faceted cap with a rim, seams and a pale stud at the tip
	h.push_tint(hood)
	h.lathe("hull", [Vector2(0.27, 0.86), Vector2(0.27, 0.9), Vector2(0.19, 0.96), Vector2(0.08, 1.02), Vector2(0.0, 1.06)], 8, false, PI / 8, PI / 8 + TAU)
	h.pop_tint()
	h.push_tint(dark)
	h.push(Transform3D(Basis.IDENTITY, Vector3(0, 0.88, -0.02)))
	h.lathe("hull", [Vector2(0.27, -0.022), Vector2(0.285, 0.0), Vector2(0.27, 0.022)], 16, true)
	h.pop()
	for i in 8:
		var a := PI / 8 + TAU * i / 8.0
		h.tube("hull", [Vector3(sin(a) * 0.272, 0.9, cos(a) * 0.272), Vector3(sin(a) * 0.14, 0.99, cos(a) * 0.14), Vector3(0, 1.055, 0)], [0.006, 0.006, 0.004], 4, false)
	h.pop_tint()
	ball(h, "hull", Vector3(0, 1.06, 0), Vector3.ONE * 0.016, Color(0.92, 0.9, 0.95), 3, 6)
	K.rivets(h, Vector3(-0.22, 0.885, -0.17), Vector3(0.22, 0.885, -0.17), 7, 0.01)
	# pale horns from the hood corners curving out and down the head's sides to the shoulders, with worn rings
	for s in [-1.0, 1.0]:
		var hp := [Vector3(s * 0.24, 0.9, -0.02), Vector3(s * 0.34, 0.86, 0.0), Vector3(s * 0.36, 0.74, 0.0), Vector3(s * 0.3, 0.62, -0.02)]
		h.push_tint(lilac)
		h.tube("chitin", hp, [0.04, 0.034, 0.026, 0.008], 7, false)
		h.pop_tint()
		for j in 3:
			var p: Vector3 = hp[1].lerp(hp[2], 0.2 + j * 0.3)
			h.push_tint(lilac.darkened(0.35))
			h.sphere("chitin", p, Vector3(0.034, 0.008, 0.034), 2, 8)
			h.pop_tint()
	var eyes := part(parts, "Eyes", Vector3(0, 0.9, -0.17), "Head", "glow")
	for s in [-1.0, 1.0]:
		ball(eyes, "glow", Vector3(s * 0.21, 0.915, -0.15), Vector3(0.022, 0.018, 0.018), Color(0.4, 1.0, 0.4), 3, 6)
	for s in [-1.0, 1.0]:
		var sd := "L" if s < 0 else "R"
		var sh := Vector3(s * 0.2, 0.57, 0.0)
		var arm := part(parts, "Arm" + sd, sh, "Torso", "arm", s)
		var el := sh + Vector3(s * 0.1, -0.15, -0.03)
		limb(arm, "hull", sh, el, 0.035, 0.03, armour)
		var fo := part(parts, "Fore" + sd, el, "Arm" + sd, "fore", s)
		var wr := el + Vector3(s * 0.06, -0.14, -0.05)
		limb(fo, "skin", el, wr, 0.03, 0.026, dark)
		bands(fo, "hull", el, wr, 0.032, 2, armour.lightened(0.15))
		claws(fo, wr, Vector3(s * 0.5, -0.6, -0.4).normalized(), 3, 0.08, Color(0.1, 0.06, 0.1))
		for c in 3:
			ball(fo, "hull", wr + Vector3(s * 0.5, -0.6, -0.4).normalized() * 0.075 + Vector3(s * (c - 1) * 0.02, -0.025, 0), Vector3.ONE * 0.008, Color(0.95, 0.5, 0.1), 2, 4)
		var hp2 := Vector3(s * 0.08, 0.28, 0.0)
		var leg := part(parts, "Leg" + sd, hp2, "Rig", "leg", s)
		var kn := hp2 + Vector3(s * 0.08, -0.12, -0.07)
		limb(leg, "hull", hp2, kn, 0.06, 0.048, armour)
		ball(leg, "hull", kn + Vector3(0, 0, -0.03), Vector3(0.045, 0.04, 0.035), lilac.darkened(0.25), 4, 8)
		var sn := part(parts, "Shin" + sd, kn, "Leg" + sd, "shin", s)
		var an := kn + Vector3(s * 0.05, -0.14, 0.05)
		limb(sn, "hull", kn, an, 0.045, 0.035, dark)
		sn.push_tint(dark)
		sn.box("hull", an + Vector3(s * 0.02, -0.015, -0.05), Vector3(0.1, 0.04, 0.16), 0.015)
		sn.pop_tint()
		claws(sn, an + Vector3(s * 0.02, -0.02, -0.12), Vector3(s * 0.2, -0.2, -1.0).normalized(), 3, 0.05, Color(0.6, 0.3, 0.1))
	return {"visibility_end": 140.0, "parts": parts, "being": "humanoid"}


# =====================================================================================================
# MARCHAND: 1.46 x 1.35 m.
static func marchand(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame (1.36 m high, 1.42 m across the yoke): a stocky trader: a big
	# round orange helmet (blue mark on top, a brim) over a dark recessed face with the round breathing ring and an
	# orange chin; a brown suit with the orange ribbed chest panel between two lilac ribbed braces, a straight lilac
	# ribbed yoke out from the shoulders to flat caps at the frame's edges, the pack behind with red lamps and the
	# aerial on the left; the dark belt with the red buckle in a lilac frame, a blue patch on the left upper arm,
	# brown upper arms and big orange gloved fists, a lilac tool on the left hip, brown trousers, big blue knee pads
	# with dark centres, brown boots. Detail: seams, rivets, straps, buckles, scuffs, worn paint.
	var parts := []
	var orange := Color(1.0, 0.6, 0.1)
	var brown := Color(0.42, 0.22, 0.08)
	var blue := Color(0.12, 0.22, 0.9)
	var lilac := Color(0.78, 0.66, 0.9)
	var violet := Color(0.42, 0.3, 0.52)
	var dark := Color(0.12, 0.08, 0.06)
	part(parts, "Rig", Vector3.ZERO, "", "rig")
	var t := part(parts, "Torso", Vector3(0, 0.52, 0), "Rig", "torso")
	t.push_tint(brown)
	t.push(Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.75)), Vector3.ZERO))
	t.lathe("cloth", [Vector2(0.2, 0.5), Vector2(0.24, 0.58), Vector2(0.27, 0.72), Vector2(0.28, 0.86),
		Vector2(0.22, 0.95), Vector2(0.1, 0.99), Vector2(0.0, 1.0)], 14, true)
	t.pop()
	t.pop_tint()
	# the orange ribbed chest panel
	t.push_tint(orange.darkened(0.3))
	t.box("paint", Vector3(0, 0.75, -0.2), Vector3(0.17, 0.27, 0.03), 0.01)
	t.pop_tint()
	for i in 5:
		t.push_tint(orange)
		t.box("paint", Vector3(0, 0.65 + i * 0.05, -0.218), Vector3(0.15, 0.026, 0.02), 0.006)
		t.pop_tint()
	# the belt with the red buckle in a lilac frame, pouches, rivets
	t.push_tint(violet.darkened(0.35))
	t.box("rubber", Vector3(0, 0.54, 0.0), Vector3(0.5, 0.1, 0.37), 0.02)
	t.pop_tint()
	t.push_tint(lilac)
	t.box("paint", Vector3(0, 0.54, -0.185), Vector3(0.12, 0.09, 0.02), 0.008)
	t.pop_tint()
	t.push_tint(Color(0.85, 0.08, 0.05))
	t.box("plastic", Vector3(0, 0.54, -0.196), Vector3(0.07, 0.06, 0.01), 0.004)
	t.pop_tint()
	K.rivets(t, Vector3(-0.22, 0.54, -0.18), Vector3(-0.08, 0.54, -0.19), 3, 0.012)
	K.rivets(t, Vector3(0.08, 0.54, -0.19), Vector3(0.22, 0.54, -0.18), 3, 0.012)
	for s in [-1.0, 1.0]:
		t.push_tint(Color(0.34, 0.22, 0.12))
		t.box("cloth", Vector3(s * 0.2, 0.5, -0.14), Vector3(0.07, 0.08, 0.05), 0.015)
		t.pop_tint()
		# braces: lilac ribbed hoses from the shoulders down to the belt
		bands(t, "paint", Vector3(s * 0.15, 0.94, -0.17), Vector3(s * 0.14, 0.6, -0.2), 0.036, 8, lilac)
		t.push_tint(dark)
		t.rod("rubber", Vector3(s * 0.15, 0.94, -0.165), Vector3(s * 0.14, 0.6, -0.195), 0.026, 6)
		t.pop_tint()
	# a lilac tool hanging on the left hip
	t.push_tint(lilac.darkened(0.2))
	t.box("paint", Vector3(0.3, 0.42, -0.06), Vector3(0.07, 0.16, 0.06), 0.012)
	t.pop_tint()
	t.push_tint(Color(0.3, 0.28, 0.27))
	t.rod("steel", Vector3(0.3, 0.34, -0.06), Vector3(0.3, 0.29, -0.07), 0.014, 6)
	t.pop_tint()
	# the pack behind, red lamps on its left post, the aerial
	t.push_tint(violet)
	t.box("grime_paint", Vector3(0, 0.84, 0.24), Vector3(0.42, 0.34, 0.18), 0.03)
	t.box("grime_paint", Vector3(0.2, 1.02, 0.12), Vector3(0.06, 0.26, 0.06), 0.01)
	t.pop_tint()
	t.push_tint(Color(1.0, 0.12, 0.08))
	for i in 3:
		t.box("glow_soft", Vector3(0.2, 0.95 + i * 0.055, 0.088), Vector3(0.025, 0.025, 0.01))
	t.pop_tint()
	t.push_tint(Color(0.2, 0.2, 0.2))
	t.rod("steel", Vector3(0.2, 1.15, 0.12), Vector3(0.21, 1.42, 0.13), 0.006, 4)
	t.pop_tint()
	ball(t, "plastic", Vector3(0.21, 1.42, 0.13), Vector3.ONE * 0.012, Color(0.95, 0.95, 0.95), 3, 5)
	# the yoke: straight lilac ribbed hoses out from the shoulders to flat caps
	for s in [-1.0, 1.0]:
		var a := Vector3(s * 0.2, 0.98, 0.1)
		var e := Vector3(s * 0.64, 0.92, 0.04)
		t.push_tint(dark)
		t.rod("rubber", a, e, 0.03, 6)
		t.pop_tint()
		bands(t, "paint", a, e, 0.042, 11, lilac)
		t.push_tint(lilac.darkened(0.1))
		t.push(Transform3D(Basis(Vector3.BACK, s * PI * 0.5), e + Vector3(s * 0.03, 0, 0)))
		t.cyl("paint", Vector3.ZERO, 0.06, 0.07, 0.05, 12)
		t.pop()
		t.pop_tint()
		K.rivets(t, e + Vector3(s * 0.058, 0.04, -0.04), e + Vector3(s * 0.058, -0.04, -0.04), 2, 0.01)
	t.push(PropKit.plane_xf(Vector3(-0.08, 0.7, -0.236), Vector3.RIGHT, Vector3.FORWARD))
	PropKit.scratches(t, rng, 0, 0, 0.12, 0.2, 5, 0.003)
	t.pop()
	# head: big round helmet with a brim, the dark recessed face, the breathing ring, the orange chin
	var h := part(parts, "Head", Vector3(0, 0.98, 0), "Torso", "head")
	h.push_tint(orange)
	h.sphere("paint", Vector3(0, 1.16, 0.02), Vector3(0.21, 0.19, 0.2), 8, 16)
	h.pop_tint()
	h.push_tint(orange.darkened(0.2))
	h.push(Transform3D(Basis.IDENTITY, Vector3(0, 1.07, 0.0)))
	h.lathe("paint", [Vector2(0.19, -0.015), Vector2(0.225, 0.0), Vector2(0.19, 0.015)], 18, true)
	h.pop()
	h.pop_tint()
	h.push_tint(Color(0.3, 0.14, 0.05))
	h.sphere("rubber", Vector3(0, 1.03, -0.1), Vector3(0.14, 0.09, 0.1), 6, 12)   # the dark face under the brim
	h.pop_tint()
	h.push_tint(orange.darkened(0.1))
	h.sphere("paint", Vector3(0, 0.97, -0.12), Vector3(0.07, 0.04, 0.05), 4, 8)   # chin guard
	h.pop_tint()
	h.push_tint(dark)
	h.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.02, -0.19)))
	h.lathe("rubber", [Vector2(0.022, -0.012), Vector2(0.04, -0.012), Vector2(0.045, 0.0), Vector2(0.04, 0.012), Vector2(0.022, 0.012)], 12, true)
	h.pop()
	h.pop_tint()
	h.push_tint(blue)
	h.box("paint", Vector3(-0.02, 1.29, -0.12), Vector3(0.06, 0.13, 0.07), 0.01)
	h.box("paint", Vector3(0.04, 1.31, -0.08), Vector3(0.07, 0.04, 0.06), 0.01)
	h.box("paint", Vector3(0.06, 1.27, -0.12), Vector3(0.04, 0.05, 0.05), 0.01)
	h.pop_tint()
	K.rivets(h, Vector3(-0.17, 1.1, -0.1), Vector3(0.17, 1.1, -0.1), 6, 0.01)
	var eyes := part(parts, "Visor", Vector3(0, 1.06, -0.16), "Head", "glow")
	eyes.push_tint(Color(1.0, 0.7, 0.3))
	for s in [-1.0, 1.0]:
		eyes.box("glow_soft", Vector3(s * 0.05, 1.065, -0.192), Vector3(0.035, 0.012, 0.01))
	eyes.pop_tint()
	for s in [-1.0, 1.0]:
		var sd := "L" if s < 0 else "R"
		var sh := Vector3(s * 0.29, 0.9, 0.0)
		var arm := part(parts, "Arm" + sd, sh, "Torso", "arm", s)
		ball(arm, "cloth", sh, Vector3(0.11, 0.1, 0.11), brown.lightened(0.1), 5, 10)
		var el := sh + Vector3(s * 0.08, -0.22, 0.02)
		limb(arm, "cloth", sh, el, 0.075, 0.065, brown)
		if s > 0:
			arm.push_tint(blue)
			arm.rod("paint", sh + Vector3(0.03, -0.04, 0), sh + Vector3(0.06, -0.15, 0.01), 0.085, 10)
			arm.pop_tint()
			arm.push_tint(Color(0.9, 0.55, 0.1))
			arm.box("paint", Vector3(0.355, 0.8, -0.075), Vector3(0.03, 0.03, 0.01), 0.004)
			arm.pop_tint()
		var fo := part(parts, "Fore" + sd, el, "Arm" + sd, "fore", s)
		var wr := el + Vector3(-s * 0.01, -0.2, -0.08)
		limb(fo, "cloth", el, wr, 0.065, 0.06, brown.darkened(0.1))
		fo.push_tint(orange.darkened(0.1))
		fo.rod("rubber", wr + Vector3(0, 0.06, 0.02), wr + Vector3(0, -0.01, -0.005), 0.075, 10)   # glove cuff
		fo.pop_tint()
		ball(fo, "rubber", wr + Vector3(0, -0.06, -0.01), Vector3(0.09, 0.085, 0.09), orange, 6, 10)
		for f in 3:
			ball(fo, "rubber", wr + Vector3(-s * 0.06, -0.05 + (f - 1) * 0.03, -0.06), Vector3(0.022, 0.016, 0.03), orange.darkened(0.2), 3, 5)
		var hp := Vector3(s * 0.13, 0.5, 0.02)
		var leg := part(parts, "Leg" + sd, hp, "Rig", "leg", s)
		var kn := hp + Vector3(s * 0.03, -0.22, -0.05)
		limb(leg, "cloth", hp, kn, 0.1, 0.085, brown)
		# big blue knee pads, dark centre with an orange stud, straps behind
		leg.push(Transform3D(Basis.IDENTITY, kn + Vector3(0, 0.0, -0.06)))
		leg.push_tint(blue)
		leg.box("paint", Vector3.ZERO, Vector3(0.2, 0.14, 0.06), 0.02)
		leg.pop_tint()
		leg.push_tint(Color(0.2, 0.14, 0.24))
		leg.box("rubber", Vector3(0, 0, -0.03), Vector3(0.1, 0.07, 0.02), 0.01)
		leg.pop_tint()
		leg.push_tint(orange)
		leg.box("paint", Vector3(0, 0, -0.042), Vector3(0.03, 0.03, 0.008), 0.004)
		leg.pop_tint()
		leg.pop()
		leg.push_tint(dark)
		leg.rod("rubber", kn + Vector3(0, 0.05, 0.0), kn + Vector3(0, 0.05, 0.001), 0.092, 10)
		leg.pop_tint()
		var sn := part(parts, "Shin" + sd, kn, "Leg" + sd, "shin", s)
		var an := kn + Vector3(0, -0.18, 0.04)
		limb(sn, "cloth", kn, an, 0.08, 0.075, brown.darkened(0.1))
		sn.push_tint(brown.darkened(0.15))
		sn.box("rubber", an + Vector3(0, -0.04, -0.05), Vector3(0.18, 0.1, 0.28), 0.03)
		sn.pop_tint()
		sn.push_tint(orange.darkened(0.25))
		sn.box("paint", an + Vector3(0, -0.01, -0.17), Vector3(0.12, 0.04, 0.04), 0.01)
		sn.pop_tint()
		sn.push_tint(dark)
		sn.box("rubber", an + Vector3(0, -0.085, -0.05), Vector3(0.19, 0.02, 0.29), 0.005)
		sn.pop_tint()
	return {"visibility_end": 160.0, "parts": parts, "being": "humanoid"}


# =====================================================================================================
# MEDUSE / MEDUSE2: 0.56 x 1.06 m, floating.
static func _jelly(k: MeshKit, rng: RandomNumberGenerator, tint: Color) -> Dictionary:
	var parts := []
	var bell_c := Vector3(0, 0.85, 0)
	part(parts, "Rig", Vector3(0, 0.6, 0), "", "rig")
	var bell := part(parts, "Bell", bell_c, "Rig", "bell")
	# NPC pass 3 (2026-10-11), after the close frame (1.05 m high, the mantle ~0.3 m wide): a dark mottled purple
	# mantle, round on top, narrowing into a stalk (0.5 m), a pale glint on its upper left; thin black segmented
	# tentacles spreading out sideways from the stalk (~0.42 m across) and down, with orange tips. Detail: lighter
	# mottles, veins, a frilled collar under the mantle, beaded tentacle joints.
	bell.push_tint(tint)
	bell.lathe("slime", [Vector2(0.0, 0.5), Vector2(0.05, 0.52), Vector2(0.065, 0.6), Vector2(0.09, 0.7), Vector2(0.12, 0.79), Vector2(0.145, 0.88), Vector2(0.145, 0.95), Vector2(0.12, 1.01), Vector2(0.07, 1.04), Vector2(0.0, 1.05)], 14, true)
	bell.pop_tint()
	# mottles: flattened lighter blotches pressed into the mantle
	bell.push_tint(tint.lightened(0.14))
	for i in 22:
		var y := rng.randf_range(0.66, 1.02)
		var rr := 0.0
		var prof := [[0.6, 0.065], [0.7, 0.09], [0.79, 0.12], [0.88, 0.145], [0.95, 0.145], [1.01, 0.12], [1.04, 0.07]]
		for q in prof.size() - 1:
			if y >= prof[q][0] and y <= prof[q + 1][0]:
				rr = lerpf(prof[q][1], prof[q + 1][1], (y - prof[q][0]) / (prof[q + 1][0] - prof[q][0]))
		if rr <= 0.0:
			continue
		var a := rng.randf_range(-PI * 0.75, PI * 0.75) - PI * 0.5
		var d := Vector3(cos(a), 0, sin(a))
		bell.push(Transform3D(Basis.looking_at(d, Vector3.UP), Vector3(0, y, 0) + d * rr * 0.97))
		bell.sphere("slime", Vector3.ZERO, Vector3(rng.randf_range(0.015, 0.035), rng.randf_range(0.01, 0.03), 0.008), 3, 6)
		bell.pop()
	bell.pop_tint()
	# veins
	bell.push_tint(tint.darkened(0.35))
	for i in 6:
		var a := TAU * i / 6.0 + 0.4
		bell.tube("slime", [Vector3(cos(a) * 0.065, 1.03, sin(a) * 0.065), Vector3(cos(a) * 0.14, 0.94, sin(a) * 0.14), Vector3(cos(a + 0.2) * 0.13, 0.82, sin(a + 0.2) * 0.13), Vector3(cos(a + 0.3) * 0.075, 0.68, sin(a + 0.3) * 0.075)], [0.004, 0.006, 0.005, 0.003], 4, false)
	bell.pop_tint()
	bell.push_tint(Color(0.95, 0.9, 1.0))
	bell.sphere("slime", Vector3(0.06, 0.97, -0.115), Vector3(0.03, 0.035, 0.012), 4, 8)   # the pale glint (screen left)
	bell.pop_tint()
	# the frilled collar where the tentacles leave the stalk
	bell.push_tint(tint.darkened(0.3))
	for i in 10:
		var a := TAU * i / 10.0
		bell.sphere("slime", Vector3(cos(a) * 0.045, 0.6, sin(a) * 0.045), Vector3(0.022, 0.012, 0.022), 3, 6)
	bell.pop_tint()
	var glow := part(parts, "Organs", Vector3(0, 0.9, 0), "Bell", "glow")
	ball(glow, "glow_soft", Vector3(0, 0.88, 0), Vector3(0.05, 0.08, 0.05), Color(1.0, 0.55, 0.25), 4, 8)
	# tentacles: 6 chains of 3 thin black segments spreading out and down, beaded joints, orange tips
	var black := Color(0.08, 0.05, 0.09)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var p0 := Vector3(cos(a) * 0.04, 0.62 - (i % 2) * 0.08, sin(a) * 0.04)
		var parent := "Rig"
		var p := p0
		var lens := [0.1, 0.16, 0.2]
		var outs := [0.15, 0.07, 0.01]
		for j in 3:
			var name := "Tent%d_%d" % [i, j]
			var tk := part(parts, name, p, parent, "tent", 1.0 if i % 2 == 0 else -1.0, a + j * 0.9)
			var q := p + Vector3(cos(a) * float(outs[j]), -float(lens[j]), sin(a) * float(outs[j]))
			tk.push_tint(black)
			tk.tube("slime", [p, p.lerp(q, 0.5) + Vector3(cos(a), 0, sin(a)) * 0.015, q], [0.013 - j * 0.003, 0.011 - j * 0.003, 0.009 - j * 0.002], 5, false)
			for b in 3:
				tk.sphere("slime", p.lerp(q, (b + 0.5) / 3.0), Vector3.ONE * (0.015 - j * 0.003), 3, 5)
			tk.pop_tint()
			if j == 2:
				tk.push_tint(Color(1.0, 0.55, 0.12))
				tk.sphere("organic_glow", q, Vector3(0.016, 0.026, 0.016), 3, 6)
				tk.pop_tint()
			elif j == 1:
				tk.push_tint(Color(0.95, 0.5, 0.15))
				tk.sphere("organic_glow", p.lerp(q, 0.95), Vector3.ONE * 0.011, 3, 5)
				tk.pop_tint()
			parent = name
			p = q
	# fine oral arms in the middle (static under the bell)
	var arms := part(parts, "OralArms", Vector3(0, 0.6, 0), "Rig", "tent", 1.0, 2.0)
	arms.push_tint(tint.darkened(0.2))
	for i in 3:
		var a := TAU * i / 3.0
		var pts := []
		var rad := []
		for j in 5:
			pts.append(Vector3(cos(a + j * 0.6) * 0.025, 0.58 - j * 0.06, sin(a + j * 0.6) * 0.025))
			rad.append(0.012 - j * 0.002)
		arms.tube("slime", pts, rad, 5, false)
	arms.pop_tint()
	return {"visibility_end": 140.0, "parts": parts, "being": "jelly", "no_shadow": true}


static func meduse(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _jelly(k, rng, Color(0.42, 0.27, 0.48))


static func meduse2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _jelly(k, rng, Color(0.44, 0.27, 0.48))


# =====================================================================================================
# MOTO / MOTO2: 1.37 x 1.37 m.
static func _moto(k: MeshKit, rng: RandomNumberGenerator, body: Color) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame (1.36 x 1.36 m): a wide, low armoured hover bike seen nose-on:
	# the ribbed chin grille reaching the ground, two round black intakes low at the sides with a hub between them,
	# a pale faceted front fairing, tall blue side panels, broad orange wedge wings at shoulder height (1.35 m
	# across) with brown undersides, the green orb lamp in the middle over a brown bar; the rider almost hidden: a
	# big helmet (dark goggle visor, orange crest stripe) just over the fairing. Detail: panel seams, rivets,
	# vents, scuffs, the stencilled number, soot round the intakes, hoses.
	var parts := []
	var orange := Color(0.92, 0.55, 0.1)
	var brown := Color(0.45, 0.22, 0.08)
	var blue := Color(0.12, 0.2, 0.85)
	var pale := body.lerp(Color(0.92, 0.95, 0.94), 0.62)
	var dark := body.darkened(0.55)
	part(parts, "Rig", Vector3(0, 0.4, 0), "", "rig")
	var b := part(parts, "Bike", Vector3(0, 0.4, 0), "Rig", "")
	# the hull: a wide flattened capsule, the deck on top
	b.push_tint(body)
	b.push(Transform3D(Basis.from_scale(Vector3(1.45, 0.72, 1.0)), Vector3(0, 0.42, 0.05)))
	b.sphere("hull", Vector3.ZERO, Vector3(0.4, 0.42, 0.52), 10, 18)
	b.pop()
	b.box("hull", Vector3(0, 0.66, 0.1), Vector3(0.74, 0.14, 0.66), 0.05)
	b.pop_tint()
	# the pale faceted front fairing
	b.push_tint(pale)
	K.slab(b, "hull", [Vector3(-0.3, 0.5, -0.4), Vector3(0.3, 0.5, -0.4), Vector3(0.22, 0.68, -0.33), Vector3(-0.22, 0.68, -0.33)], 0.03)
	K.slab(b, "hull", [Vector3(-0.22, 0.68, -0.33), Vector3(0.22, 0.68, -0.33), Vector3(0.14, 0.74, -0.26), Vector3(-0.14, 0.74, -0.26)], 0.03)
	b.pop_tint()
	b.push_tint(pale.darkened(0.3))
	b.box("hull", Vector3(0, 0.63, -0.37), Vector3(0.012, 0.25, 0.012))   # centre seam
	for s in [-1.0, 1.0]:
		K.slab(b, "hull", [Vector3(s * 0.3, 0.5, -0.4), Vector3(s * 0.38, 0.52, -0.3), Vector3(s * 0.3, 0.76, -0.24), Vector3(s * 0.22, 0.76, -0.3)] if s < 0 else [Vector3(s * 0.38, 0.52, -0.3), Vector3(s * 0.3, 0.5, -0.4), Vector3(s * 0.22, 0.76, -0.3), Vector3(s * 0.3, 0.76, -0.24)], 0.03)
	b.pop_tint()
	K.rivets(b, Vector3(-0.26, 0.52, -0.41), Vector3(0.26, 0.52, -0.41), 7, 0.012)
	for s in [-1.0, 1.0]:
		# intakes: a drum with a black mouth, a teal rim, soot
		b.push(Transform3D(Basis(Vector3.RIGHT, PI / 2).scaled(Vector3.ONE * 0.75), Vector3(s * 0.24, 0.4, -0.34)))
		b.push_tint(body.darkened(0.1))
		b.lathe("hull", [Vector2(0.15, -0.16), Vector2(0.17, -0.06), Vector2(0.17, 0.08), Vector2(0.15, 0.14)], 14, true)
		b.pop_tint()
		b.push_tint(body.lightened(0.2))
		b.lathe("hull", [Vector2(0.15, -0.17), Vector2(0.165, -0.165), Vector2(0.15, -0.155)], 14, true)
		b.pop_tint()
		b.push_tint(Color(0.03, 0.03, 0.03))
		b.disc("rubber", Vector3(0, -0.12, 0), 0.135, 14, false)
		b.pop_tint()
		b.push_tint(Color(0.2, 0.2, 0.2))
		for f in 4:
			var a := f * PI / 4
			b.box("steel", Vector3(0, -0.11, 0), Vector3(0.25 * cos(a) + 0.01, 0.01, 0.25 * sin(a) + 0.01))
		b.pop_tint()
		b.pop()
		# orange / brown accent strips over the intakes
		b.push_tint(orange.darkened(0.15))
		b.box("hull", Vector3(s * 0.4, 0.5, -0.27), Vector3(0.14, 0.045, 0.16), 0.01)
		b.pop_tint()
		b.push_tint(brown)
		b.box("hull", Vector3(s * 0.4, 0.465, -0.27), Vector3(0.13, 0.02, 0.15), 0.005)
		b.pop_tint()
		# tall blue side panels
		b.push_tint(blue)
		b.box("paint", Vector3(s * 0.33, 0.72, -0.22), Vector3(0.14, 0.26, 0.05), 0.015)
		b.pop_tint()
		K.rivets(b, Vector3(s * 0.33, 0.6, -0.248), Vector3(s * 0.33, 0.84, -0.248), 4, 0.01)
		# hoses from the intakes to the deck
		b.push_tint(Color(0.1, 0.1, 0.1))
		b.tube("rubber", [Vector3(s * 0.45, 0.32, -0.12), Vector3(s * 0.5, 0.48, -0.05), Vector3(s * 0.4, 0.66, 0.0)], [0.02, 0.02, 0.02], 6, false)
		b.pop_tint()
	# the hub between the intakes
	b.push_tint(body.lightened(0.15))
	b.sphere("hull", Vector3(0, 0.4, -0.4), Vector3(0.08, 0.075, 0.05), 6, 10)
	b.pop_tint()
	b.push_tint(pale)
	b.sphere("hull", Vector3(0.0, 0.42, -0.445), Vector3(0.03, 0.025, 0.012), 3, 6)
	b.pop_tint()
	# chin grille down to the ground
	for i in 7:
		b.push_tint(dark if i % 2 == 0 else body.darkened(0.25))
		b.box("hull", Vector3(0, 0.03 + i * 0.038, -0.3 + i * 0.006), Vector3(0.36 - i * 0.012, 0.022, 0.14), 0.006)
		b.pop_tint()
	b.push_tint(dark)
	for s in [-1.0, 1.0]:
		b.box("hull", Vector3(s * 0.19, 0.15, -0.3), Vector3(0.025, 0.28, 0.15), 0.006)
	b.pop_tint()
	b.push(PropKit.plane_xf(Vector3(0.27, 0.6, -0.33), Vector3.LEFT, Vector3(0.2, 0.1, -1).normalized()))
	PropKit.scratches(b, rng, 0, 0, 0.3, 0.2, 6, 0.004)
	PropKit.digits(b, "33", 0.0, 0.0, 0.05, PropKit.STENCIL_Y, 0.005)
	b.pop()
	# the brown bar under the lamp with its dark slit
	b.push_tint(brown)
	b.box("hull", Vector3(0, 0.9, -0.2), Vector3(0.5, 0.08, 0.08), 0.02)
	b.pop_tint()
	b.push_tint(Color(0.04, 0.03, 0.03))
	b.box("hull", Vector3(0, 0.9, -0.242), Vector3(0.12, 0.018, 0.01))
	b.pop_tint()
	# broad orange wedge wings at the shoulders, brown undersides, seams and rivets
	var w := part(parts, "Wings", Vector3(0, 0.9, 0.05), "Bike", "")
	for s in [-1.0, 1.0]:
		w.push(Transform3D(Basis(Vector3.BACK, s * 0.18), Vector3(s * 0.46, 0.86, -0.02)))
		w.push_tint(orange)
		K.slab(w, "paint", [Vector3(-0.22, 0.05, -0.2), Vector3(0.22, 0.03, -0.2), Vector3(0.22, 0.03, 0.18), Vector3(-0.22, 0.05, 0.18)] if s > 0 else [Vector3(0.22, 0.05, -0.2), Vector3(0.22, 0.05, 0.18), Vector3(-0.22, 0.03, 0.18), Vector3(-0.22, 0.03, -0.2)], 0.08)
		w.box("paint", Vector3(s * 0.12, -0.02, -0.21), Vector3(0.2, 0.09, 0.02), 0.01)
		w.pop_tint()
		w.push_tint(brown)
		w.box("paint", Vector3(0, -0.06, -0.0), Vector3(0.42, 0.03, 0.36), 0.01)
		w.box("paint", Vector3(s * 0.21, -0.07, -0.02), Vector3(0.05, 0.04, 0.34), 0.01)
		w.pop_tint()
		w.push_tint(orange.darkened(0.45))
		w.box("paint", Vector3(s * 0.05, 0.05, 0.0), Vector3(0.012, 0.012, 0.36))
		w.pop_tint()
		K.rivets(w, Vector3(-0.18, 0.06, -0.19), Vector3(0.18, 0.04, -0.19), 5, 0.01)
		w.pop()
	var lamp := part(parts, "Lamp", Vector3(0, 0.88, -0.28), "Bike", "glow")
	ball(lamp, "glow", Vector3(0, 0.83, -0.29), Vector3(0.07, 0.07, 0.045), Color(0.3, 1.0, 0.25), 6, 10)
	b.push_tint(dark)
	b.cyl("steel", Vector3(0, 0.83, -0.27), 0.085, 0.085, 0.04, 12)
	b.pop_tint()
	var gun := part(parts, "Gun", Vector3(0, 0.2, -0.4), "Bike", "gun")
	gun.push_tint(Color(0.18, 0.18, 0.19))
	gun.rod("steel", Vector3(0, 0.36, -0.42), Vector3(0, 0.36, -0.56), 0.022, 8)
	gun.box("hull", Vector3(0, 0.36, -0.42), Vector3(0.07, 0.06, 0.08), 0.01)
	gun.pop_tint()
	var jets := part(parts, "Jets", Vector3(0, -0.02, 0.0), "Bike", "hover")
	for p in [Vector3(-0.3, 0.12, -0.1), Vector3(0.3, 0.12, -0.1), Vector3(0, 0.12, 0.35)]:
		jets.push_tint(Color(1.0, 0.5, 0.2))
		jets.push(Transform3D(Basis.IDENTITY, p))
		jets.lathe("volant_lift", [Vector2(0.08, 0.0), Vector2(0.05, -0.16), Vector2(0.0, -0.22)], 10, true)
		jets.pop()
		jets.pop_tint()
	# rider: almost hidden behind the fairing, a big helmet
	var t := part(parts, "Rider", Vector3(0, 0.72, 0.18), "Rig", "torso")
	t.push_tint(body.darkened(0.3))
	t.box("cloth", Vector3(0, 0.9, 0.16), Vector3(0.3, 0.24, 0.2), 0.05)
	t.pop_tint()
	for s in [-1.0, 1.0]:
		ball(t, "hull", Vector3(s * 0.17, 0.98, 0.15), Vector3(0.08, 0.05, 0.08), orange.darkened(0.2), 5, 10)
	var h := part(parts, "Head", Vector3(0, 1.04, 0.1), "Rider", "head")
	h.push_tint(body.lightened(0.05))
	h.sphere("hull", Vector3(0, 1.14, 0.06), Vector3(0.21, 0.2, 0.21), 8, 16)
	h.pop_tint()
	h.push_tint(body.lightened(0.25))
	h.sphere("hull", Vector3(-0.17, 1.13, 0.03), Vector3(0.07, 0.09, 0.09), 5, 8)   # ear pods
	h.sphere("hull", Vector3(0.17, 1.13, 0.03), Vector3(0.07, 0.09, 0.09), 5, 8)
	h.pop_tint()
	h.push_tint(orange)
	h.box("paint", Vector3(-0.04, 1.31, 0.0), Vector3(0.12, 0.06, 0.3), 0.02)   # crest stripe
	h.pop_tint()
	h.push_tint(Color(0.04, 0.05, 0.05))
	h.box("hull", Vector3(-0.02, 1.13, -0.12), Vector3(0.26, 0.11, 0.06), 0.025)   # goggle recess
	h.pop_tint()
	K.rivets(h, Vector3(-0.16, 1.21, -0.11), Vector3(0.14, 1.21, -0.12), 5, 0.01)
	var visor := part(parts, "Visor", Vector3(0, 1.13, -0.15), "Head", "glow")
	visor.push_tint(Color(0.25, 0.55, 0.6))
	for s in [-1.0, 1.0]:
		visor.sphere("glow_soft", Vector3(s * 0.06 - 0.02, 1.13, -0.152), Vector3(0.04, 0.032, 0.01), 4, 8)
	visor.pop_tint()
	for s in [-1.0, 1.0]:
		var sh := Vector3(s * 0.17, 0.96, 0.16)
		var arm := part(parts, "Arm%s" % ("L" if s < 0 else "R"), sh, "Rider", "arm", s)
		limb(arm, "cloth", sh, Vector3(s * 0.22, 0.86, 0.02), 0.04, 0.035, body.darkened(0.3))
		limb(arm, "cloth", Vector3(s * 0.22, 0.86, 0.02), Vector3(s * 0.2, 0.82, -0.12), 0.035, 0.03, body.darkened(0.4))
		ball(arm, "rubber", Vector3(s * 0.2, 0.82, -0.13), Vector3.ONE * 0.035, Color(0.12, 0.12, 0.12), 3, 6)
	return {"visibility_end": 180.0, "parts": parts, "being": "biker"}


static func moto(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _moto(k, rng, Color(0.2, 0.48, 0.42))


static func moto2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _moto(k, rng, Color(0.46, 0.32, 0.56))


# =====================================================================================================
# MUTANTE: 1.47 x 1.39 m.
static func mutante(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame (1.47 x 1.39 m): a big orange mutant crammed into a narrow cage
	# (dark posts at +-0.3 m with teal trim, a dark top bar at 1.2 m): the head with two short horns under the bar,
	# the arms thrown up over the top bar and hanging outside the posts, the torso twisted, the heavy legs coiled
	# down and out past the -X post; a chain down the +X post; pale teal-white crystal shards bursting out at both top
	# corners and low on the +X side. Detail: welded brackets, rivets, rust, worn teal paint, cuffs, veins, scars.
	var parts := []
	var teal := Color(0.18, 0.45, 0.42)
	var bar := Color(0.08, 0.09, 0.09)
	var shard := Color(0.72, 0.9, 0.86)
	var flesh := Color(0.8, 0.46, 0.08)
	var flesh2 := Color(0.62, 0.34, 0.07)
	# the cage (static): dark posts with teal trim, top and base bars, brackets
	for s in [-1.0, 1.0]:
		k.push_tint(bar)
		k.box("grime_steel", Vector3(s * 0.31, 0.62, 0.12), Vector3(0.06, 1.2, 0.07), 0.01)
		k.pop_tint()
		k.push_tint(teal)
		k.box("grime_paint", Vector3(s * 0.355, 0.62, 0.12), Vector3(0.03, 1.2, 0.08), 0.008)
		k.pop_tint()
		K.rivets(k, Vector3(s * 0.31, 0.2, 0.08), Vector3(s * 0.31, 1.1, 0.08), 6, 0.012)
		k.push_tint(K.RUST)
		k.box("rust", Vector3(s * 0.31, 0.1, 0.085), Vector3(0.064, 0.15, 0.004))
		k.pop_tint()
	k.push_tint(bar)
	k.box("grime_steel", Vector3(0, 1.2, 0.12), Vector3(0.78, 0.07, 0.08), 0.01)
	k.box("grime_steel", Vector3(0, 0.04, 0.12), Vector3(0.9, 0.08, 0.3), 0.015)
	k.pop_tint()
	k.push_tint(teal.darkened(0.2))
	k.box("grime_paint", Vector3(0, 1.245, 0.12), Vector3(0.82, 0.02, 0.09), 0.005)
	k.pop_tint()
	k.push(PropKit.plane_xf(Vector3(0.31, 0.5, 0.083), Vector3.LEFT, Vector3.FORWARD))
	PropKit.scratches(k, rng, 0, 0, 0.03, 0.8, 4, 0.003)
	PropKit.streak(k, 0.0, 0.4, 0.03, 0.5, K.RUST, 0.004, "matte")
	k.pop()
	# crystal shards bursting out at the top corners and low on the +X side
	var bursts := [[Vector3(0.36, 1.18, 0.1), 1.0, 7], [Vector3(-0.36, 1.18, 0.1), -1.0, 7], [Vector3(0.36, 0.35, 0.05), 1.0, 6], [Vector3(0.36, 0.75, 0.1), 1.0, 3], [Vector3(-0.38, 0.6, 0.1), -1.0, 4]]
	for bu in bursts:
		var c: Vector3 = bu[0]
		var s: float = bu[1]
		for j in int(bu[2]):
			var a := rng.randf_range(-0.9, 0.7) if c.y > 1.0 else rng.randf_range(-0.8, 0.5)
			var d := Vector3(s * cos(a), sin(a) + 0.15, rng.randf_range(-0.5, 0.3)).normalized()
			var l := rng.randf_range(0.3, 0.5)
			var tip := c + d * l
			var side := d.cross(Vector3.BACK).normalized() * rng.randf_range(0.04, 0.07)
			k.push_tint(shard.darkened(rng.randf_range(0.0, 0.35)) if j % 3 else teal.lightened(0.15))
			k.tri("hull", c + side, tip, c - side)
			k.tri("hull", c - side, tip, c + side)
			k.tri("hull", c + side * 0.6 + Vector3(0, 0, -0.03), tip, c - side * 0.6 + Vector3(0, 0, 0.03))
			k.tri("hull", c - side * 0.6 + Vector3(0, 0, 0.03), tip, c + side * 0.6 + Vector3(0, 0, -0.03))
			k.pop_tint()
	# the chain down the +X post, and short chains to the arm cuffs
	for s in [-1.0, 1.0]:
		var c := part(parts, "Chain%s" % ("L" if s < 0 else "R"), Vector3(s * 0.33, 1.0, 0.05), "", "chain", s, s)
		c.push_tint(Color(0.22, 0.21, 0.2))
		var a0 := Vector3(s * 0.33, 1.0, 0.05)
		var a1 := Vector3(s * 0.33, 0.3, 0.02) if s > 0 else Vector3(s * 0.4, 0.88, -0.02)
		var n := 10 if s > 0 else 4
		for j in n:
			var p := a0.lerp(a1, j / float(n - 1))
			c.push(Transform3D(Basis(Vector3.UP, (j % 2) * PI / 2), p))
			c.lathe("grime_steel", [Vector2(0.02, -0.025), Vector2(0.027, 0.0), Vector2(0.02, 0.025)], 8, true)
			c.pop()
		c.pop_tint()
	# the mutant: twisted torso, head under the bar, arms over the bar
	part(parts, "Rig", Vector3(0, 0.1, 0), "", "rig")
	var t := part(parts, "Torso", Vector3(0, 0.4, 0.0), "Rig", "torso")
	t.push_tint(flesh)
	t.sphere("skin", Vector3(-0.02, 0.44, 0.0), Vector3(0.19, 0.12, 0.15), 6, 12)                  # hips
	t.tube("skin", [Vector3(-0.02, 0.46, 0.0), Vector3(0.0, 0.62, -0.01), Vector3(0.02, 0.8, 0.0)], [0.15, 0.14, 0.18], 10, true)
	t.sphere("skin", Vector3(0.02, 0.84, 0.0), Vector3(0.23, 0.14, 0.15), 7, 12)                   # chest
	t.pop_tint()
	t.push_tint(flesh.lightened(0.1))
	for xs in [-1.0, 1.0]:
		t.sphere("skin", Vector3(0.02 + xs * 0.09, 0.83, -0.11), Vector3(0.09, 0.07, 0.05), 5, 8)   # pecs
		t.sphere("skin", Vector3(0.02 + xs * 0.21, 0.92, 0.0), Vector3(0.09, 0.08, 0.09), 5, 8)    # deltoids
	for i in 3:
		for xs in [-1.0, 1.0]:
			t.sphere("skin", Vector3(0.01 + xs * 0.04, 0.68 - i * 0.07, -0.12), Vector3(0.035, 0.03, 0.022), 3, 6)  # abs
	t.pop_tint()
	warts(t, rng, "skin", Vector3(0.0, 0.65, 0.0), Vector3(0.17, 0.25, 0.15), 10, 0.014, flesh2)
	scars(t, rng, "skin", Vector3(0.0, 0.7, 0.0), Vector3(0.18, 0.22, 0.15), 6, Color(0.45, 0.18, 0.05))
	t.push_tint(Color(0.12, 0.1, 0.08))
	t.cyl("rubber", Vector3(-0.02, 0.47, 0.0), 0.17, 0.18, 0.05, 12)   # a rag belt
	t.pop_tint()
	var h := part(parts, "Head", Vector3(0.02, 0.96, -0.02), "Torso", "head")
	ball(h, "skin", Vector3(0.03, 1.04, -0.05), Vector3(0.09, 0.1, 0.095), flesh.lightened(0.05), 6, 10)
	ball(h, "skin", Vector3(0.03, 1.0, -0.13), Vector3(0.055, 0.045, 0.04), flesh2, 4, 8)
	ball(h, "skin", Vector3(0.03, 1.07, -0.12), Vector3(0.07, 0.025, 0.035), flesh2.darkened(0.1), 3, 8)   # brow
	for s in [-1.0, 1.0]:
		h.push_tint(flesh.darkened(0.15))
		h.tube("skin", [Vector3(0.03 + s * 0.04, 1.12, -0.06), Vector3(0.03 + s * 0.06, 1.17, -0.04), Vector3(0.03 + s * 0.09, 1.19, -0.01)], [0.018, 0.012, 0.003], 5, false)
		h.pop_tint()
	var eyes := part(parts, "Eyes", Vector3(0.03, 1.05, -0.14), "Head", "glow")
	for s in [-1.0, 1.0]:
		ball(eyes, "glow_soft", Vector3(0.03 + s * 0.035, 1.05, -0.135), Vector3(0.016, 0.01, 0.01), Color(1.0, 0.3, 0.15), 3, 6)
	for s in [-1.0, 1.0]:
		var sh := Vector3(0.02 + s * 0.22, 0.92, 0.0)
		var arm := part(parts, "Arm%s" % ("L" if s < 0 else "R"), sh, "Torso", "arm", s, s)
		var el := Vector3(s * 0.33, 1.27, 0.05)   # over the top bar
		limb(arm, "skin", sh, el, 0.075, 0.06, flesh)
		ball(arm, "skin", sh.lerp(el, 0.45) + Vector3(0, 0.0, -0.035), Vector3(0.065, 0.055, 0.055), flesh.lightened(0.1), 4, 8)   # biceps
		var fo := part(parts, "Fore%s" % ("L" if s < 0 else "R"), el, "Arm%s" % ("L" if s < 0 else "R"), "fore", s)
		var wr := Vector3(s * 0.5, 1.0, 0.0)   # hanging outside the post
		limb(fo, "skin", el, wr, 0.06, 0.05, flesh2.lightened(0.1))
		ball(fo, "skin", wr + Vector3(s * 0.01, -0.05, 0), Vector3(0.055, 0.06, 0.05), flesh, 4, 8)
		fo.push_tint(Color(0.2, 0.2, 0.2))
		fo.push(Transform3D(Basis(Vector3.BACK, s * 0.6), wr + Vector3(0, 0.03, 0.0)))
		fo.cyl("grime_steel", Vector3.ZERO, 0.058, 0.058, 0.05, 10)
		fo.pop()
		fo.pop_tint()
	# the heavy legs coiled down and out past the -X post
	k.push_tint(flesh)
	k.tube("skin", [Vector3(-0.08, 0.5, 0.05), Vector3(-0.28, 0.36, -0.12), Vector3(-0.5, 0.2, -0.16), Vector3(-0.66, 0.1, -0.1)], [0.13, 0.12, 0.1, 0.08], 10, true)
	k.tube("skin", [Vector3(-0.66, 0.1, -0.1), Vector3(-0.5, 0.07, 0.05), Vector3(-0.25, 0.07, 0.12)], [0.09, 0.08, 0.06], 8, true)
	k.tube("skin", [Vector3(0.1, 0.48, 0.0), Vector3(0.0, 0.3, -0.22), Vector3(-0.22, 0.17, -0.3)], [0.12, 0.1, 0.085], 10, true)
	k.tube("skin", [Vector3(-0.22, 0.17, -0.3), Vector3(-0.1, 0.08, -0.18), Vector3(0.08, 0.07, -0.08)], [0.1, 0.08, 0.06], 8, true)
	k.pop_tint()
	k.push_tint(flesh.lightened(0.08))
	k.sphere("skin", Vector3(-0.66, 0.1, -0.1), Vector3(0.09, 0.085, 0.09), 5, 8)
	k.sphere("skin", Vector3(-0.22, 0.17, -0.3), Vector3(0.1, 0.09, 0.1), 5, 8)
	k.pop_tint()
	warts(k, rng, "skin", Vector3(-0.35, 0.22, -0.15), Vector3(0.25, 0.12, 0.15), 10, 0.014, flesh2)
	return {"visibility_end": 160.0, "parts": parts, "being": "caged"}


# =====================================================================================================
# PIEUVRE / PIEUVRE2: 0.8 x 0.82 m, floating 0.4 m up.
static func _spider(k: MeshKit, rng: RandomNumberGenerator, body: Color, mark: Color) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame (0.79 m across, floating 0.42 .. 1.2 m): a round dark mantle
	# (0.45 m) with two big round brown-orange eyes on its sides (dark pupils, a white glint), thin pale bristles
	# radiating from its crown with red beads at their roots, a pale beak stripe down the front ending in a red bead,
	# eight thin black legs radiating out from under it and curling down and in to hooked tips, orange spots at the
	# joints. Detail: mottled skin, ridges, wet glints, segment rings on the legs.
	var parts := []
	var c := Vector3(0, 0.88, 0)
	var black := Color(0.06, 0.04, 0.06)
	part(parts, "Rig", c, "", "rig")
	var bd := part(parts, "Body", c, "Rig", "")
	ball(bd, "slime", c + Vector3(0, 0.02, 0.06), Vector3(0.22, 0.17, 0.2), body, 9, 14)      # mantle
	ball(bd, "slime", c + Vector3(0, 0.12, 0.05), Vector3(0.12, 0.08, 0.13), body.darkened(0.35), 5, 10)   # dark crown
	ball(bd, "slime", c + Vector3(0, -0.11, 0.0), Vector3(0.16, 0.06, 0.16), black, 5, 12)    # the dark underside
	warts(bd, rng, "slime", c + Vector3(0, 0.02, 0.06), Vector3(0.215, 0.165, 0.195), 12, 0.014, body.lightened(0.08), true)
	# bristles radiating from the crown, red beads at their roots
	for i in 7:
		var a := lerpf(-1.1, 1.1, i / 6.0)
		var root := c + Vector3(sin(a) * 0.12, 0.13 + cos(a) * 0.03, -0.02)
		var tip := root + Vector3(sin(a) * 0.17, cos(a) * 0.15 + 0.05, -0.02)
		bd.push_tint(mark)
		bd.tube("slime", [root, root.lerp(tip, 0.5), tip], [0.008, 0.006, 0.0015], 4, false)
		bd.pop_tint()
		if i % 2 == 0:
			bd.push_tint(Color(1.0, 0.1, 0.06))
			bd.sphere("glow_soft", root, Vector3.ONE * 0.016, 3, 6)
			bd.pop_tint()
	# the beak stripe down the front
	bd.push_tint(mark.darkened(0.2))
	bd.tube("slime", [c + Vector3(0, 0.06, -0.2), c + Vector3(0, -0.08, -0.19), c + Vector3(0, -0.2, -0.12), c + Vector3(0, -0.28, -0.06)], [0.014, 0.016, 0.012, 0.005], 6, false)
	bd.pop_tint()
	bd.push_tint(Color(1.0, 0.1, 0.06))
	bd.sphere("glow_soft", c + Vector3(0, -0.23, -0.1), Vector3.ONE * 0.016, 3, 6)
	bd.pop_tint()
	var h := part(parts, "Head", c + Vector3(0, 0.0, -0.15), "Body", "head")
	# the eye mounds
	for s in [-1.0, 1.0]:
		ball(h, "slime", c + Vector3(s * 0.15, 0.0, -0.1), Vector3(0.1, 0.11, 0.1), body.darkened(0.2), 6, 10)
	var eyes := part(parts, "Eyes", c + Vector3(0, 0.0, -0.18), "Head", "glow")
	for s in [-1.0, 1.0]:
		var e := c + Vector3(s * 0.16, 0.0, -0.15)
		ball(eyes, "slime", e, Vector3(0.075, 0.085, 0.06), Color(0.42, 0.16, 0.03), 6, 10)
		ball(eyes, "glow_soft", e + Vector3(s * 0.01, 0.0, -0.04), Vector3(0.045, 0.06, 0.03), Color(0.7, 0.32, 0.04), 5, 8)
		ball(eyes, "plastic", e + Vector3(s * 0.02, -0.01, -0.05), Vector3(0.03, 0.045, 0.015), Color(0.15, 0.05, 0.02), 4, 8)
		ball(eyes, "glow_soft", e + Vector3(s * 0.03, 0.02, -0.06), Vector3(0.012, 0.014, 0.006), Color(1.0, 1.0, 0.95), 3, 6)
	var jaw := part(parts, "Fangs", c + Vector3(0, -0.12, -0.12), "Head", "jaw")
	for s in [-1.0, 1.0]:
		jaw.push_tint(black)
		jaw.tube("slime", [c + Vector3(s * 0.05, -0.1, -0.12), c + Vector3(s * 0.06, -0.16, -0.15), c + Vector3(s * 0.025, -0.2, -0.14)], [0.014, 0.01, 0.002], 5, false)
		jaw.pop_tint()
	# eight legs: out from under the mantle, then curling down and in to hooked tips
	for i in 8:
		var s := -1.0 if i < 4 else 1.0
		var j := i % 4
		var z := -0.12 + j * 0.08
		var hip := c + Vector3(s * 0.12, -0.1, z)
		var name := "Leg%d" % i
		var lk := part(parts, name, hip, "Body", "sleg", s, j * PI * 0.5 + (0.0 if s < 0 else PI * 0.5))
		var out := Vector3(s, 0, (j - 1.5) * 0.7).normalized()
		var kn := hip + out * (0.26 + (0.04 if j == 0 or j == 3 else 0.0)) + Vector3(0, 0.02 - j * 0.02, 0)
		limb(lk, "slime", hip, kn, 0.022, 0.018, black)
		lk.push_tint(mark.darkened(0.2))
		lk.sphere("slime", hip.lerp(kn, 0.5), Vector3(0.024, 0.008, 0.024), 2, 6)
		lk.pop_tint()
		var kk := part(parts, "Knee%d" % i, kn, name, "knee", s, j * PI * 0.5)
		var mid := kn + out * 0.12 + Vector3(0, -0.15, 0)
		var ft := kn - out * 0.03 + Vector3(0, -0.3 - (j % 2) * 0.06, 0)
		var hook := ft - out * 0.05 + Vector3(0, 0.03, 0)
		kk.push_tint(black)
		kk.tube("slime", [kn, mid, ft, hook], [0.018, 0.014, 0.008, 0.002], 5, false)
		kk.pop_tint()
		kk.push_tint(Color(0.95, 0.52, 0.1))
		kk.sphere("organic_glow", kn, Vector3.ONE * 0.016, 3, 6)
		kk.sphere("organic_glow", mid, Vector3.ONE * 0.013, 3, 6)
		kk.pop_tint()
	return {"visibility_end": 140.0, "parts": parts, "being": "spider"}


static func pieuvre(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _spider(k, rng, Color(0.34, 0.2, 0.34), Color(0.72, 0.58, 0.82))


static func pieuvre2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _spider(k, rng, Color(0.4, 0.24, 0.1), Color(0.86, 0.72, 0.5))
