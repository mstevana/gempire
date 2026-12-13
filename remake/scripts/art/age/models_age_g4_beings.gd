extends RefCounted
## AGE art group 4: Beings and creatures (art/README.md "AGE art (group 4)").
## Sprite models (no geometry in the original; their frames stay in the classic look): full 3D remakes built as
## parts on the shared SpriteBillboard root (scripts/art/age/age_g1_being.gd, via AgeG4Kit._save_sprite), sized
## to the sprite's remake size (content of the 56 x 66 frame at the median slot scale, ~1.75 m frame), anchored
## at the origin, facing -Z. Parts by role (Body, Head, Jaw, ArmL, ArmR, LegL, LegR, Stalk*, Tent*, Spin,
## Charge, Glow, Hover) play idle / move / wind-up / hit / death from the gameplay (AgeCombat).
## Polygon Beings (ROBOT1, ROBOT2, TOUREL02): the blockout root (collision) with age_g4_art.gd's rig (Detail/Rig,
## parts with meta "role"), following the same gameplay states.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Kit := preload("res://scripts/art/age/age_g4_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const Flora := preload("res://scripts/art/models_flora.gd")
const Formec := preload("res://scripts/art/models_formec.gd")
const K := preload("res://scripts/art/age/age_g3_kit.gd")      # pass 3: slab / rivets
const G3 := preload("res://scripts/art/age/models_age_g3_beings.gd")   # pass 3: warts / plate / scars

const MODELS := {
	"PRETRE": "pretre",
	"PRETRE2": "pretre2",
	"ROBERT": "robert",
	"ROBOTBM": "robotbm",
	"ROBOTBM2": "robotbm2",
	"ROBY": "roby",
	"TECHNO": "techno",
	"TECHNO2": "techno2",
	"TECHNO3": "techno3",
	"TEKNOTE": "teknote",
	"TORTUE": "tortue",
	"VERS": "vers",
	"YODA": "yoda",
	"ROBOT1": "robot1",
	"ROBOT2": "robot2",
	"TOUREL02": "tourel02",
}

const SKIN := Color(0.78, 0.52, 0.26)       # the priests' / monk's golden-brown skin (sprite colours)
const EMIT := Color(1.0, 0.62, 0.32)


## A part kit for a Being (model space, node at `pivot`): a light grade so the creatures keep their colours.
static func _pk(pivot: Vector3) -> MeshKit:
	return Kit.part_kit(pivot, 0.08)


## Rivets, panel seams and scuffs on an ellipsoid body (centre c, radii r) for the mechanical Beings: n rivet
## heads in rows, two seam rings, a few dark scuffs and rust blooms (gritty, drawn into the part's own kit).
static func _rivets(k: MeshKit, rng: RandomNumberGenerator, c: Vector3, r: Vector3, n: int, col: Color) -> void:
	k.push_tint(col.darkened(0.35))
	for i in n:
		var u := TAU * float(i) / float(n) * 3.0
		var v := lerpf(-0.6, 0.6, float(i % 5) / 4.0)
		var d := Vector3(cos(u) * cos(v), sin(v), sin(u) * cos(v))
		var p := c + d * r * 1.01
		k.push(Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT), p))
		k.cyl("steel", Vector3.ZERO, 0.009, 0.007, 0.006, 6)
		k.pop()
	k.pop_tint()
	k.push_tint(col.darkened(0.5))
	for y in [-0.35, 0.3]:
		k.push(Transform3D(Basis.from_scale(Vector3(r.x, 1.0, r.z)), c + Vector3(0, y * r.y, 0)))
		var rr := sqrt(maxf(0.0, 1.0 - y * y)) * 1.008
		k.lathe("steel", [Vector2(rr, -0.004), Vector2(rr + 0.004, 0.0), Vector2(rr, 0.004)], 32, true)
		k.pop()
	k.pop_tint()
	for i in 5:
		var u := rng.randf() * TAU
		var v := rng.randf_range(-0.7, 0.7)
		var d := Vector3(cos(u) * cos(v), sin(v), sin(u) * cos(v))
		k.push_tint(Kit.RUST if i % 2 else Color(0.08, 0.07, 0.06))
		k.sphere("rust" if i % 2 else "soot", c + d * r * 0.985, Vector3.ONE * rng.randf_range(0.02, 0.04) * r.length(), 3, 6)
		k.pop_tint()


## Pass 3: a part kit whose geometry (written in model space) is lifted by `lift`, its node at pivot + lift.
static func _lk(pivot: Vector3, lift: Vector3) -> MeshKit:
	var k := _pk(pivot + lift)
	k.push(Transform3D(Basis.IDENTITY, lift))
	return k


static func _part(name: String, k: MeshKit, pivot: Vector3, parent := "", no_shadow := false) -> Dictionary:
	var d := {"name": name, "kit": k, "pivot": pivot, "parent": parent}
	if no_shadow:
		d["no_shadow"] = true
	return d


## An alien head (ellipsoid skull, brow ridge, eyes, nose ridge, mouth line), centred at c, radius r, facing -Z.
static func _head(k: MeshKit, c: Vector3, r: float, skin: Color, eye := Color(0.9, 0.8, 0.3), closed := false) -> void:
	k.push_tint(skin)
	k.sphere("skin", c, Vector3(r * 0.86, r, r * 0.92), 13, 20)
	k.sphere("skin", c + Vector3(0, r * 0.25, -r * 0.62), Vector3(r * 0.72, r * 0.18, r * 0.3), 4, 10)   # brow ridge
	k.sphere("skin", c + Vector3(0, -r * 0.1, -r * 0.85), Vector3(r * 0.12, r * 0.3, r * 0.15), 4, 6)     # nose ridge
	k.pop_tint()
	for xs in [-1.0, 1.0]:
		if closed:
			k.push_tint(skin.darkened(0.35))
			k.box("skin", c + Vector3(xs * r * 0.33, r * 0.08, -r * 0.82), Vector3(r * 0.28, r * 0.03, r * 0.05))
			k.pop_tint()
		else:
			k.push_tint(Color(0.05, 0.04, 0.03))
			k.sphere("plastic", c + Vector3(xs * r * 0.33, r * 0.08, -r * 0.78), Vector3(r * 0.15, r * 0.1, r * 0.1), 6, 13)
			k.pop_tint()
			k.push_tint(eye)
			k.sphere("glow_soft", c + Vector3(xs * r * 0.33, r * 0.08, -r * 0.86), Vector3(r * 0.06, r * 0.04, r * 0.03), 5, 10)
			k.pop_tint()
	k.push_tint(skin.darkened(0.45))
	k.box("skin", c + Vector3(0, -r * 0.45, -r * 0.82), Vector3(r * 0.42, r * 0.04, r * 0.06))
	k.pop_tint()


## Hover jets (additive cones, the VOLANT look) at the given emitter tops, as a "Glow" part (hidden at death).
static func _jets(model: String, tops: Array, len := 0.35) -> MeshInstance3D:
	var jets := []
	for t in tops:
		jets.append([t, 0.035, 0.07, len, 0.12])
	var mi := MeshInstance3D.new()
	mi.name = "GlowJets"
	mi.mesh = Kit.save_mesh(preload("res://scripts/art/models_props.gd")._volant_jets(jets), model.to_lower() + "_jets.res")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("glow", true)
	mi.visibility_range_end = 120.0
	return mi


# =====================================================================================================
# PRETRE / PRETRE2 (M1_00 / M4_00 Beings, id 49): the bald bearded priest of the sprite: a long flared robe
# (lilac-white / cream) with blue trim bands and a high hooded collar rising behind the head to a red jewel,
# golden skin, a dark beard, holding a glass orb with a glowing red star (left hand) and a black staff (right
# hand); worn hem with dust, frayed edges, a rope belt with tassels. 1.7 m, 1.4 m across the sleeves.
static func _pretre(k: MeshKit, rng: RandomNumberGenerator, model: String, robe: Color) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame (1.39 x 1.68 m): the hood a five-sided cowl framing the head
	# (violet outer rim, pale inner band, flat top with the red jewel at 1.68 m), the golden-orange mane and the dark
	# beard of a bald golden face inside; brown epaulettes on the robe's shoulders; a black staff from the ground up
	# to the chin in front, three gold rings and a gold chain at its top, the right hand gripping it low (0.5 m);
	# lilac stole panels either side with blue key-pattern trims and blue lines down the robe; the orb on the left
	# (0.73 m) on its hand under a red ornament, two green lights on the left breast. Detail: folds, frayed hem, dust,
	# stitching, worn trims, studs.
	var trim := Color(0.12, 0.2, 0.85)
	var lilac := robe.lerp(Color(0.62, 0.52, 0.78), 0.45)
	var violet := Color(0.4, 0.26, 0.5)
	var gold := Color(0.88, 0.58, 0.12)
	var f := Kit.kit()
	var parts := []
	# robe (Body): flared lathe, folds as ribs, trims, dusty hem
	var b := _pk(Vector3(0, 0.7, 0))
	b.push_tint(robe)
	b.lathe("cloth", [Vector2(0.68, 0.0), Vector2(0.67, 0.06), Vector2(0.62, 0.4), Vector2(0.52, 0.8), Vector2(0.42, 1.08), Vector2(0.3, 1.22), Vector2(0.12, 1.3)], 28, true)
	b.pop_tint()
	b.push_tint(lilac)
	for i in 12:
		var a := TAU * i / 12.0 + 0.2
		var d := Vector3(cos(a), 0, sin(a))
		b.tube("cloth", [d * 0.67 + Vector3(0, 0.02, 0), d * 0.59 + Vector3(0, 0.5, 0), d * 0.45 + Vector3(0, 1.0, 0)], [0.03, 0.022, 0.012], 7, false)
	b.pop_tint()
	b.push_tint(Kit.DUST.darkened(0.15))
	b.lathe("cloth", [Vector2(0.685, 0.0), Vector2(0.675, 0.07), Vector2(0.65, 0.14)], 28, true)
	b.pop_tint()
	# lilac stole panels either side of the staff, blue key trims, blue lines down the robe
	for xs in [-1.0, 1.0]:
		b.push_tint(lilac.darkened(0.08))
		K.slab(b, "cloth", [Vector3(xs * 0.05, 1.18, -0.36), Vector3(xs * 0.17, 1.15, -0.35), Vector3(xs * 0.2, 0.02, -0.7), Vector3(xs * 0.06, 0.02, -0.72)], 0.012)
		b.pop_tint()
		b.push_tint(trim)
		b.tube("cloth", [Vector3(xs * 0.18, 1.1, -0.33), Vector3(xs * 0.26, 0.7, -0.5), Vector3(xs * 0.3, 0.3, -0.6), Vector3(xs * 0.31, 0.03, -0.65)], [0.01, 0.011, 0.012, 0.012], 5, false)
		b.pop_tint()
	b.push_tint(trim)
	for i in 4:   # key pattern on the right stole
		var y := 1.05 - i * 0.075
		var z := lerpf(-0.375, -0.49, (1.1 - y) / 0.4) - 0.014
		b.box("cloth", Vector3(-0.12, y, z), Vector3(0.06, 0.012, 0.006))
		b.box("cloth", Vector3(-0.15 if i % 2 == 0 else -0.09, y - 0.03, z), Vector3(0.012, 0.05, 0.006))
	b.pop_tint()
	for i in 2:
		b.push_tint(Color(0.3, 1.0, 0.3))
		b.sphere("glow_soft", Vector3(0.14, 1.1 - i * 0.05, -0.38 - i * 0.015), Vector3.ONE * 0.016, 3, 6)
		b.pop_tint()
	# brown epaulettes on the shoulders
	for xs in [-1.0, 1.0]:
		b.push(Transform3D(Basis(Vector3.BACK, xs * 0.5), Vector3(xs * 0.36, 1.18, -0.02)))
		b.push_tint(Color(0.4, 0.2, 0.08))
		b.box("cloth", Vector3(xs * 0.04, -0.03, 0.0), Vector3(0.22, 0.07, 0.36), 0.02)
		b.pop_tint()
		b.pop()
	# the hood: a five-sided cowl framing the head; a dark lining panel behind the head
	var cowl := [Vector3(-0.33, 1.22, -0.05), Vector3(-0.33, 1.36, -0.05), Vector3(-0.12, 1.66, -0.02), Vector3(0.12, 1.66, -0.02), Vector3(0.33, 1.36, -0.05), Vector3(0.33, 1.22, -0.05)]
	b.push_tint(gold.darkened(0.25))
	b.poly("cloth", [Vector3(-0.31, 1.22, 0.08), Vector3(-0.31, 1.36, 0.08), Vector3(-0.11, 1.63, 0.08), Vector3(0.11, 1.63, 0.08), Vector3(0.31, 1.36, 0.08), Vector3(0.31, 1.22, 0.08)])
	b.poly("cloth", [Vector3(0.31, 1.22, 0.08), Vector3(0.31, 1.36, 0.08), Vector3(0.11, 1.63, 0.08), Vector3(-0.11, 1.63, 0.08), Vector3(-0.31, 1.36, 0.08), Vector3(-0.31, 1.22, 0.08)])
	b.pop_tint()
	b.push_tint(robe.lightened(0.05))
	for i in cowl.size() - 1:
		b.beam("cloth", cowl[i] + Vector3(0, 0, 0.03), cowl[i + 1] + Vector3(0, 0, 0.03), 0.07, 0.12, 0.01)
	b.pop_tint()
	b.push_tint(violet)
	for i in cowl.size() - 1:
		var o0: Vector3 = cowl[i] + (cowl[i] - Vector3(0, 1.4, 0)).normalized() * 0.05
		var o1: Vector3 = cowl[i + 1] + (cowl[i + 1] - Vector3(0, 1.4, 0)).normalized() * 0.05
		b.beam("cloth", o0 + Vector3(0, 0, 0.0), o1 + Vector3(0, 0, 0.0), 0.04, 0.13, 0.01)
	b.pop_tint()
	b.push_tint(Color(1.0, 0.15, 0.1))
	b.sphere("glow_soft", Vector3(0, 1.69, -0.06), Vector3(0.04, 0.03, 0.025), 5, 10)
	b.pop_tint()
	K.rivets(b, Vector3(-0.1, 1.715, -0.07), Vector3(0.1, 1.715, -0.07), 4, 0.01, gold)
	parts.append(_part("Body", b, Vector3(0, 0.7, 0)))
	# head: a bald golden face, the golden-orange mane filling the cowl, a dark beard and moustache
	var h := _pk(Vector3(0, 1.36, -0.02))
	var hair := Color(0.85, 0.48, 0.08)
	_head(h, Vector3(0, 1.43, -0.08), 0.14, SKIN, Color(0.9, 0.85, 0.5))
	h.push_tint(hair)
	for i in 9:
		var a := lerpf(-2.0, 2.0, i / 8.0)
		var top := Vector3(sin(a) * 0.08, 1.56, -0.04 + cos(a) * 0.02)
		var side := Vector3(sin(a) * 0.19, 1.42, 0.02 - cos(a) * 0.02)
		var end := Vector3(sin(a) * 0.25, 1.24 + absf(cos(a)) * 0.06, 0.0)
		h.tube("cloth", [top, side, end], [0.04, 0.05, 0.025], 6, true)
	h.pop_tint()
	h.push_tint(Color(0.32, 0.16, 0.05))
	h.tube("cloth", [Vector3(-0.08, 1.4, -0.19), Vector3(-0.08, 1.31, -0.19), Vector3(0, 1.22, -0.15)], [0.025, 0.04, 0.015], 8, true)
	h.tube("cloth", [Vector3(0.08, 1.4, -0.19), Vector3(0.08, 1.31, -0.19), Vector3(0, 1.22, -0.15)], [0.025, 0.04, 0.015], 8, true)
	h.tube("cloth", [Vector3(0, 1.36, -0.2), Vector3(0, 1.29, -0.21), Vector3(0, 1.2, -0.16)], [0.06, 0.055, 0.015], 10, true)
	h.tube("cloth", [Vector3(-0.06, 1.385, -0.205), Vector3(0, 1.39, -0.22), Vector3(0.06, 1.385, -0.205)], [0.012, 0.016, 0.012], 6)
	h.pop_tint()
	parts.append(_part("Head", h, Vector3(0, 1.36, -0.02)))
	# arms: wide sleeves; the left hand holds the orb, the right grips the staff low
	for xs in [-1.0, 1.0]:
		var sh := Vector3(xs * 0.32, 1.18, -0.02)
		var a := _pk(sh)
		a.push_tint(robe.darkened(0.05))
		var inward := 0.3 if xs < 0 else 0.0
		var cuff := sh + Vector3(xs * 0.06 + inward, -0.6 if xs < 0 else -0.42, -0.42)
		a.tube("cloth", [sh, sh + Vector3(xs * 0.14 + inward * 0.4, -0.3, -0.2), cuff], [0.12, 0.17, 0.19], 15, true)
		a.pop_tint()
		a.push_tint(lilac)
		a.tube("cloth", [sh + Vector3(xs * 0.05, -0.08, -0.1), sh + Vector3(xs * 0.17 + inward * 0.4, -0.34, -0.26), cuff + Vector3(0, 0.05, 0.04)], [0.02, 0.025, 0.02], 5, false)
		a.pop_tint()
		a.push_tint(trim)
		a.push(Transform3D(Basis(Vector3.RIGHT, -0.5), cuff))
		a.lathe("cloth", [Vector2(0.19, -0.022), Vector2(0.205, 0.0), Vector2(0.19, 0.022)], 19, true)
		a.pop()
		a.pop_tint()
		if xs > 0:
			var hand := cuff + Vector3(0, -0.05, -0.12)
			a.push_tint(SKIN)
			a.sphere("skin", hand, Vector3(0.07, 0.045, 0.07), 6, 13)
			a.pop_tint()
			# the orb (the frame's left, the model's +X): dark glass with the red star, the red ornament over it
			var orb := hand + Vector3(0, 0.1, -0.02)
			a.push_tint(Color(0.38, 0.32, 0.5))
			a.sphere("chitin", orb, Vector3.ONE * 0.09, 10, 20)
			a.pop_tint()
			a.push_tint(gold)
			a.push(Transform3D(Basis.IDENTITY, orb + Vector3(0, -0.06, 0)))
			a.lathe("steel", [Vector2(0.07, -0.01), Vector2(0.08, 0.0), Vector2(0.07, 0.012)], 14, true)
			a.pop()
			a.pop_tint()
			a.push_tint(Color(1.0, 0.1, 0.05))
			var orn := orb + Vector3(0, 0.17, 0.0)
			a.box("plastic", orn, Vector3(0.03, 0.12, 0.025), 0.004)
			a.box("plastic", orn + Vector3(0, 0.02, 0), Vector3(0.16, 0.03, 0.025), 0.004)
			a.box("plastic", orn + Vector3(0, -0.04, 0), Vector3(0.1, 0.025, 0.025), 0.004)
			a.sphere("plastic", orn + Vector3(0, 0.07, 0), Vector3.ONE * 0.022, 3, 6)
			a.pop_tint()
			parts.append(_part("ArmR", a, sh))
			var g := _pk(orb)
			g.push_tint(Color(1.0, 0.15, 0.1))
			for s in 5:
				var ang := TAU * s / 5.0
				g.tri("glow", orb + Vector3(0, 0, -0.091), orb + Vector3(cos(ang) * 0.065, sin(ang) * 0.065, -0.075), orb + Vector3(cos(ang + 0.6) * 0.025, sin(ang + 0.6) * 0.025, -0.085))
				g.tri("glow", orb + Vector3(0, 0, -0.091), orb + Vector3(cos(ang - 0.6) * 0.025, sin(ang - 0.6) * 0.025, -0.085), orb + Vector3(cos(ang) * 0.065, sin(ang) * 0.065, -0.075))
			g.sphere("glow_soft", orb, Vector3.ONE * 0.03, 5, 10)
			g.pop_tint()
			parts.append(_part("Glow", g, orb, "ArmR", true))
			var c := _pk(orb)
			c.push_tint(Color(1.0, 0.25, 0.15))
			c.sphere("laser", orb, Vector3.ONE * 0.18, 8, 17)
			c.pop_tint()
			parts.append(_part("Charge", c, orb, "ArmR", true))
		else:
			# the black staff from the ground to the chin, gripped low; gold rings and a chain at its top
			var hand := Vector3(0.0, cuff.y - 0.06, -0.6)
			var top := Vector3(0, 1.15, -0.46)
			var foot := Vector3(0, 0.02, -0.75)
			a.push_tint(Color(0.05, 0.05, 0.06))
			a.rod("steel", foot, top, 0.03, 8)
			a.pop_tint()
			a.push_tint(gold)
			for i in 3:
				var p := foot.lerp(top, 0.72 + i * 0.07)
				a.cyl("steel", p, 0.045, 0.045, 0.022, 10)
			for i in 9:
				var u := lerpf(-1.0, 1.0, i / 8.0)
				a.sphere("steel", Vector3(u * 0.12, 1.19 - (1.0 - u * u) * 0.08, -0.3 - (1.0 - u * u) * 0.14), Vector3.ONE * 0.014, 3, 6)
			a.pop_tint()
			a.push_tint(SKIN)
			a.sphere("skin", hand, Vector3(0.075, 0.06, 0.06), 6, 13)
			for fi in 4:
				a.rod("skin", hand + Vector3(-0.05 + fi * 0.03, 0.0, -0.04), hand + Vector3(-0.05 + fi * 0.03, -0.02, -0.06), 0.014, 5)
			a.pop_tint()
			parts.append(_part("ArmL", a, sh))
	# fine: frayed hem, stitching on the stoles
	f.push_tint(robe.darkened(0.2))
	for i in 14:
		var a := TAU * i / 14.0
		var d := Vector3(cos(a), 0, sin(a))
		f.quad("cloth", d * 0.676 + Vector3(0, 0.02, 0), d.rotated(Vector3.UP, 0.12) * 0.676 + Vector3(0, 0.02, 0), d.rotated(Vector3.UP, 0.1) * 0.69 + Vector3(0, -0.02 + rng.randf() * 0.01, 0), d.rotated(Vector3.UP, 0.02) * 0.69 + Vector3(0, -0.01, 0), -1.0)
	f.pop_tint()
	f.push_tint(lilac.darkened(0.3))
	for xs in [-1.0, 1.0]:
		for i in 12:
			var p := Vector3(xs * 0.17, 1.12, -0.32).lerp(Vector3(xs * 0.2, 0.06, -0.68), i / 11.0)
			f.box("cloth", p + Vector3(0, 0, -0.012), Vector3(0.004, 0.025, 0.003))
	f.pop_tint()
	return {"idle_style": 0, "visibility_end": 120.0, "parts": parts, "detail_extras": [Kit.fine(f, model, 40.0)]}


static func pretre(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _pretre(k, rng, "PRETRE", Color(0.92, 0.89, 0.97))


static func pretre2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _pretre(k, rng, "PRETRE2", Color(0.97, 0.9, 0.72))


# =====================================================================================================
# ROBERT (M1_00 Being, id 40): the sprite's floating purple orb droid (1 x 0.9 m, floating 0.45 m up): a
# riveted sphere with a glowing violet core window, a dish "hat" with an antenna (the head), a red sensor band,
# two small manipulator arms with pincers, a tail bulb on a stalk, a slowly turning equator ring, scorches.
static func robert(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame (0.97 m across the claws, floating 0.45 .. 1.31 m): a glossy
	# violet egg body (0.43 m) with a bright vertical sheen and orange studs on its flanks; a wide dark flat saucer
	# hat (0.6 m) over a pale collar and two red pegs, a red visor slot in the hat's front rim, an orange knob with a
	# green light on top; orange-brown ball shoulders standing out above the body, thin dark arms hanging down and
	# out to three-fingered claws; an orange-brown tail bulb under it with little dark feelers. Detail: panel seams,
	# rivets, scorches, scratches, vents on the hat.
	var body_c := Color(0.62, 0.46, 0.76)
	var dark := Color(0.16, 0.11, 0.2)
	var amber := Color(0.7, 0.38, 0.1)
	var f := Kit.kit()
	var c := Vector3(0, 0.85, 0)
	var parts := []
	var b := _pk(c)
	b.push_tint(body_c)
	b.sphere("hull", c, Vector3(0.21, 0.23, 0.2), 15, 24)
	b.pop_tint()
	b.push_tint(dark)
	for i in 2:
		b.push(Transform3D(Basis(Vector3.UP, i * PI / 2) * Basis(Vector3.FORWARD, PI / 2).scaled(Vector3(1.0, 1.0, 1.0)), c))
		b.push(Transform3D(Basis.from_scale(Vector3(1.1, 1.0, 1.0)), Vector3.ZERO))
		b.lathe("hull", [Vector2(0.203, -0.006), Vector2(0.21, 0.0), Vector2(0.203, 0.006)], 26, true)
		b.pop()
		b.pop()
	b.pop_tint()
	# the bright vertical sheen
	b.push_tint(Color(0.55, 0.45, 0.7))
	b.sphere("glow_soft", c + Vector3(0, 0.0, -0.19), Vector3(0.06, 0.16, 0.03), 6, 10)
	b.pop_tint()
	b.push_tint(Color(1.0, 1.0, 1.0))
	b.sphere("glow_soft", c + Vector3(0, 0.02, -0.205), Vector3(0.012, 0.06, 0.012), 4, 8)
	b.pop_tint()
	# orange studs on the flanks
	for xs in [-1.0, 1.0]:
		b.push_tint(amber.lightened(0.15))
		b.box("hull", c + Vector3(xs * 0.2, -0.02, -0.04), Vector3(0.04, 0.07, 0.06), 0.01)
		b.pop_tint()
	# tail bulb on a stalk, with feelers
	b.push_tint(dark)
	b.rod("steel", c + Vector3(0, -0.2, 0), c + Vector3(0, -0.3, 0), 0.025, 6)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		b.tube("steel", [c + Vector3(0, -0.36, 0), c + Vector3(cos(a) * 0.08, -0.4, sin(a) * 0.08), c + Vector3(cos(a) * 0.1, -0.47, sin(a) * 0.1)], [0.01, 0.007, 0.002], 4, false)
	b.pop_tint()
	b.push_tint(amber)
	b.sphere("hull", c + Vector3(0, -0.36, 0), Vector3.ONE * 0.065, 8, 13)
	b.pop_tint()
	b.push_tint(Color(1.0, 0.95, 0.85))
	b.sphere("glow_soft", c + Vector3(-0.025, -0.34, -0.055), Vector3.ONE * 0.012, 3, 6)
	b.pop_tint()
	_rivets(b, rng, c, Vector3(0.21, 0.23, 0.2), 24, body_c)
	parts.append(_part("Body", b, c))
	# head: the wide flat saucer hat, the pale collar and red pegs under it, the red visor slot, the knob on top
	var hp := c + Vector3(0, 0.27, 0)
	var h := _pk(hp)
	h.push_tint(Color(0.78, 0.7, 0.86))
	h.cyl("hull", hp + Vector3(0, -0.02, 0), 0.1, 0.11, 0.04, 14)
	h.pop_tint()
	for xs in [-1.0, 1.0]:
		h.push_tint(Color(0.85, 0.08, 0.06))
		h.box("plastic", hp + Vector3(xs * 0.085, -0.05, -0.06), Vector3(0.04, 0.05, 0.04), 0.006)
		h.pop_tint()
	h.push_tint(dark)
	h.push(Transform3D(Basis.IDENTITY, hp))
	h.lathe("hull", [Vector2(0.0, 0.0), Vector2(0.24, 0.0), Vector2(0.3, 0.03), Vector2(0.29, 0.06), Vector2(0.18, 0.11), Vector2(0.06, 0.14), Vector2(0.0, 0.145)], 26, true)
	h.pop()
	h.pop_tint()
	h.push_tint(body_c)
	for i in 10:
		var a := TAU * i / 10.0
		h.sphere("hull", hp + Vector3(cos(a) * 0.22, 0.085, sin(a) * 0.22), Vector3(0.02, 0.012, 0.02), 3, 6)
	h.pop_tint()
	h.push_tint(Color(1.0, 0.12, 0.08))
	h.box("glow", hp + Vector3(0, 0.04, -0.285), Vector3(0.16, 0.022, 0.02), 0.004)
	h.pop_tint()
	h.push_tint(amber.lightened(0.2))
	h.cyl("hull", hp + Vector3(0, 0.16, 0), 0.04, 0.035, 0.05, 10)
	h.pop_tint()
	h.push_tint(Color(0.3, 1.0, 0.3))
	h.sphere("glow_soft", hp + Vector3(0, 0.165, -0.035), Vector3.ONE * 0.013, 3, 6)
	h.pop_tint()
	h.push_tint(Kit.GUNMETAL)
	for i in 3:
		h.box("steel", hp + Vector3(-0.12 + i * 0.12, 0.075, 0.2), Vector3(0.06, 0.008, 0.03))
	h.pop_tint()
	parts.append(_part("Head", h, hp))
	for xs in [-1.0, 1.0]:
		var sh := c + Vector3(xs * 0.27, 0.15, 0)
		var a := _pk(sh)
		a.push_tint(amber)
		a.sphere("hull", sh, Vector3.ONE * 0.075, 8, 13)
		a.pop_tint()
		a.push_tint(Color(1.0, 0.95, 0.85))
		a.sphere("glow_soft", sh + Vector3(-xs * 0.02, 0.025, -0.065), Vector3.ONE * 0.012, 3, 6)
		a.pop_tint()
		a.push_tint(dark.lightened(0.15))
		var wr := sh + Vector3(xs * 0.08, -0.26, -0.04)
		a.tube("steel", [sh + Vector3(0, -0.05, 0), sh + Vector3(xs * 0.03, -0.16, -0.02), wr], [0.02, 0.018, 0.016], 9, true)
		for fi in 3:
			var d := Vector3(xs * (0.3 + fi * 0.35), -1.0 + fi * 0.25, -0.2).normalized()
			a.tube("steel", [wr, wr + d * 0.05, wr + d * 0.09 + Vector3(0, -0.02, 0)], [0.011, 0.009, 0.003], 5, false)
		a.pop_tint()
		parts.append(_part("ArmL" if xs < 0 else "ArmR", a, sh))
	# the equator ring (turns slowly): a slim dark band
	var s := _pk(c)
	s.push_tint(dark.lightened(0.1))
	s.push(Transform3D(Basis.IDENTITY, c + Vector3(0, -0.06, 0)))
	s.lathe("steel", [Vector2(0.205, -0.01), Vector2(0.222, 0.0), Vector2(0.205, 0.01)], 28, true)
	s.pop()
	for i in 6:
		var ang := TAU * i / 6.0
		s.box("steel", c + Vector3(cos(ang) * 0.22, -0.06, sin(ang) * 0.22), Vector3(0.02, 0.02, 0.02))
	s.pop_tint()
	parts.append(_part("Spin", s, c))
	var ch := _pk(c)
	ch.push_tint(Color(0.8, 0.5, 1.0))
	ch.sphere("laser", c + Vector3(0, 0, -0.15), Vector3.ONE * 0.2, 8, 17)
	ch.pop_tint()
	parts.append(_part("Charge", ch, c, "", true))
	f.push(PropKit.plane_xf(c + Vector3(0.12, 0.08, -0.17), Vector3(1, 0, 0.7), Vector3(0.6, 0.3, -0.75).normalized()))
	PropKit.scorch(f, 0.0, 0.0, 0.05, rng, Kit.SOOT, 0.002)
	PropKit.scratches(f, rng, 0.0, 0.0, 0.14, 0.12, 4, 0.003)
	f.pop()
	return {"idle_style": 1, "visibility_end": 120.0, "parts": parts, "detail_extras": [Kit.fine(f, "ROBERT", 40.0)]}


# =====================================================================================================
# ROBOTBM / ROBOTBM2 (M2_00 teal / M4_00, M4_01 bronze Beings, id 48): the sprite's big mech (1.5 m): a round
# skull head with a grille mouth and green eyes, a spherical torso with a red emblem, two shoulder pylons with
# ball tops, big clawed orange hands, thin legs on thruster boots with jets, cables, worn paint, rust, soot.
static func _robotbm(k: MeshKit, rng: RandomNumberGenerator, model: String, col: Color) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame (1.47 m across, floating: boots at 0.43 m, jets below): a round
	# body (0.5 m) and a round head (0.46 m) with "ear" rings at its top corners, a pale skull face plate (green eyes,
	# nose hole, a grille of teeth), two red antenna studs; the red bow at the neck; two side pylons (+-0.47 m): a
	# ball on top (a red stud on one, an aerial on the other), a double column down to the big orange ribbed claw
	# hand; teal struts from the head to the balls, brown cables looping down from the head, flared orange thruster
	# boots right under the body over the jets. Detail: rivets, seams, rust, scratches, cable clamps.
	var dark := col.darkened(0.45)
	var pale := col.lerp(Color(0.92, 0.95, 0.93), 0.55)
	var orange := Color(0.92, 0.55, 0.12)
	var f := Kit.kit()
	var parts := []
	var tc := Vector3(0, 0.8, 0)
	var br := Vector3(0.27, 0.25, 0.24)
	var b := _pk(tc)
	b.push_tint(col)
	b.sphere("hull", tc, br, 15, 24)
	b.pop_tint()
	b.push_tint(dark)
	b.push(Transform3D(Basis.IDENTITY, tc + Vector3(0, -0.12, 0)))
	b.lathe("hull", [Vector2(0.205, -0.02), Vector2(0.222, 0.0), Vector2(0.205, 0.02)], 26, true)
	b.pop()
	b.cyl("steel", tc + Vector3(0, 0.22, 0), 0.07, 0.09, 0.1, 10)
	b.pop_tint()
	b.push_tint(pale)
	b.sphere("hull", tc + Vector3(0.04, 0.06, -0.2), Vector3(0.09, 0.07, 0.04), 5, 10)   # the worn bright patch
	b.pop_tint()
	b.push_tint(Color(0.85, 0.1, 0.08))
	for xs in [-1.0, 1.0]:   # the red bow at the neck
		b.push(Transform3D(Basis(Vector3.BACK, xs * 0.45), tc + Vector3(xs * 0.065, 0.25, -0.17)))
		b.box("hull", Vector3.ZERO, Vector3(0.11, 0.07, 0.04), 0.012)
		b.pop()
	b.box("hull", tc + Vector3(0, 0.25, -0.185), Vector3(0.045, 0.05, 0.05), 0.01)
	b.pop_tint()
	# side pylons: a double column under a ball, struts from the head
	for xs in [-1.0, 1.0]:
		var pb := Vector3(xs * 0.47, 0.82, 0.0)
		b.push_tint(pale)
		for dz in [-0.035, 0.035]:
			b.cyl("hull", pb + Vector3(xs * dz, 0.15, 0), 0.022, 0.022, 0.3, 8)
		b.box("hull", pb + Vector3(0, 0.02, 0), Vector3(0.14, 0.04, 0.1), 0.01)
		b.box("hull", pb + Vector3(0, 0.3, 0), Vector3(0.12, 0.03, 0.09), 0.01)
		b.pop_tint()
		b.push_tint(col.lightened(0.05))
		b.sphere("hull", pb + Vector3(0, 0.41, 0), Vector3.ONE * 0.12, 10, 17)
		b.pop_tint()
		b.push_tint(pale)
		b.sphere("hull", pb + Vector3(-xs * 0.03, 0.44, -0.1), Vector3(0.035, 0.03, 0.02), 4, 8)
		b.pop_tint()
		if xs > 0:
			b.push_tint(Color(1.0, 0.2, 0.1))
			b.sphere("glow_blink", pb + Vector3(0, 0.535, 0), Vector3.ONE * 0.018, 5, 10)
			b.pop_tint()
		else:
			b.push_tint(dark)
			b.rod("steel", pb + Vector3(0, 0.52, 0), pb + Vector3(0, 0.66, 0), 0.008, 5)
			b.pop_tint()
		b.push_tint(col.darkened(0.1))
		b.beam("steel", Vector3(xs * 0.18, 1.22, 0), pb + Vector3(-xs * 0.1, 0.42, 0), 0.05, 0.05, 0.01)
		b.pop_tint()
		# brown cables looping from the head down to the body side, clamps
		b.push_tint(Color(0.42, 0.22, 0.08))
		b.tube("rubber", [Vector3(xs * 0.17, 1.15, -0.06), Vector3(xs * 0.3, 1.02, -0.1), Vector3(xs * 0.26, 0.82, -0.14), Vector3(xs * 0.2, 0.72, -0.16)], [0.008, 0.008, 0.008, 0.008], 4, false)
		b.tube("rubber", [Vector3(xs * 0.2, 1.12, -0.02), Vector3(xs * 0.34, 0.95, -0.04), Vector3(xs * 0.28, 0.7, -0.08)], [0.007, 0.007, 0.007], 4, false)
		b.pop_tint()
		b.push_tint(Kit.GUNMETAL)
		b.box("steel", Vector3(xs * 0.24, 0.73, -0.15), Vector3(0.04, 0.03, 0.03), 0.005)
		b.pop_tint()
	_rivets(b, rng, tc, br, 30, col)
	parts.append(_part("Body", b, tc))
	# head: a round dome, the ears, the skull face plate with green eyes and the grille of teeth
	var hp := Vector3(0, 1.3, -0.02)
	var h := _pk(hp)
	h.push_tint(col.darkened(0.12))
	h.sphere("hull", hp + Vector3(0, 0.02, 0), Vector3(0.22, 0.2, 0.2), 15, 22)
	h.pop_tint()
	h.push_tint(Color(0.86, 0.9, 0.86))
	h.sphere("hull", hp + Vector3(0, -0.01, -0.12), Vector3(0.15, 0.15, 0.1), 10, 16)
	h.pop_tint()
	for xs in [-1.0, 1.0]:
		h.push_tint(col.lightened(0.1))
		h.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), hp + Vector3(xs * 0.2, 0.17, 0.0)))
		h.lathe("hull", [Vector2(0.03, -0.03), Vector2(0.08, -0.03), Vector2(0.09, 0.0), Vector2(0.08, 0.03), Vector2(0.03, 0.03)], 14, true)
		h.pop()
		h.pop_tint()
		h.push_tint(dark.darkened(0.5))
		h.cyl("hull", hp + Vector3(xs * 0.2, 0.17, 0.0), 0.035, 0.035, 0.05, 10)
		h.sphere("plastic", hp + Vector3(xs * 0.065, 0.05, -0.2), Vector3(0.05, 0.035, 0.03), 6, 10)
		h.pop_tint()
		h.push_tint(Color(0.3, 1.0, 0.3))
		h.sphere("glow", hp + Vector3(xs * 0.065, 0.05, -0.225), Vector3(0.032, 0.02, 0.012), 5, 10)
		h.pop_tint()
		h.push_tint(Color(1.0, 0.15, 0.1))
		h.sphere("glow_soft", hp + Vector3(xs * 0.05, 0.235, -0.03), Vector3.ONE * 0.015, 3, 6)
		h.pop_tint()
	h.push_tint(Color(0.08, 0.07, 0.06))
	h.box("plastic", hp + Vector3(0, -0.005, -0.22), Vector3(0.03, 0.035, 0.02), 0.005)
	h.box("plastic", hp + Vector3(0, -0.075, -0.205), Vector3(0.2, 0.07, 0.03), 0.01)
	h.pop_tint()
	h.push_tint(Color(0.94, 0.94, 0.9))
	for i in 6:
		h.box("steel", hp + Vector3(-0.075 + i * 0.03, -0.075, -0.222), Vector3(0.02, 0.06, 0.015), 0.003)
	h.pop_tint()
	_rivets(h, rng, hp + Vector3(0, 0.02, 0), Vector3(0.23, 0.21, 0.21), 18, col)
	parts.append(_part("Head", h, hp))
	# arms: the big orange ribbed claw hands hung under the pylons
	for xs in [-1.0, 1.0]:
		var sh := Vector3(xs * 0.47, 0.8, 0.0)
		var a := _pk(sh)
		a.push_tint(dark)
		a.cyl("steel", sh + Vector3(0, -0.02, 0), 0.04, 0.04, 0.06, 8)
		a.pop_tint()
		var hand := sh + Vector3(xs * 0.02, -0.08, -0.04)
		a.push_tint(orange)
		a.box("hull", hand, Vector3(0.3, 0.18, 0.2), 0.035)
		a.pop_tint()
		a.push_tint(orange.darkened(0.35))
		for rb in 5:
			a.box("hull", hand + Vector3(-0.12 + rb * 0.06, 0.0, -0.102), Vector3(0.012, 0.16, 0.008), 0.002)
		a.pop_tint()
		a.push_tint(orange.darkened(0.1))
		for fz in 4:
			a.tube("hull", [hand + Vector3(-0.1 + fz * 0.065, -0.07, -0.03), hand + Vector3(-0.1 + fz * 0.065, -0.16, -0.06), hand + Vector3(-0.1 + fz * 0.065, -0.22, -0.03)], [0.028, 0.022, 0.01], 7, true)
		a.pop_tint()
		K.rivets(a, hand + Vector3(-0.13, 0.07, -0.1), hand + Vector3(0.13, 0.07, -0.1), 5, 0.012)
		parts.append(_part("ArmL" if xs < 0 else "ArmR", a, sh))
	# flared thruster boots right under the body
	for xs in [-1.0, 1.0]:
		var hip := tc + Vector3(xs * 0.14, -0.2, 0)
		var l := _pk(hip)
		l.push_tint(dark)
		l.rod("steel", hip, hip + Vector3(xs * 0.03, -0.08, 0.0), 0.035, 8)
		l.pop_tint()
		l.push_tint(orange.darkened(0.15))
		l.cyl("hull", hip + Vector3(xs * 0.04, -0.15, 0.0), 0.08, 0.14, 0.13, 12)
		l.pop_tint()
		l.push_tint(Color(0.35, 0.18, 0.06))
		l.cyl("hull", hip + Vector3(xs * 0.04, -0.225, 0.0), 0.14, 0.12, 0.025, 12)
		l.pop_tint()
		l.push_tint(pale)
		l.box("hull", hip + Vector3(xs * 0.04, -0.13, -0.1), Vector3(0.05, 0.08, 0.02), 0.006)
		l.pop_tint()
		parts.append(_part("LegL" if xs < 0 else "LegR", l, hip))
	var jets := _jets(model, [Vector3(-0.18, 0.36, 0), Vector3(0.18, 0.36, 0)], 0.28)
	var ch := _pk(tc)
	ch.push_tint(Color(0.3, 1.0, 0.4))
	ch.sphere("laser", Vector3(0, 1.3, -0.2), Vector3.ONE * 0.16, 6, 17)
	ch.pop_tint()
	parts.append(_part("Charge", ch, tc, "", true))
	f.push(PropKit.plane_xf(tc + Vector3(0.1, 0.1, -0.2), Vector3(1, 0, 0.4), Vector3(0.4, 0.3, -0.85).normalized()))
	PropKit.scratches(f, rng, 0.0, 0.0, 0.2, 0.16, 6, 0.003)
	PropKit.blotch(f, "rust", -0.1, -0.05, 0.05, rng, Kit.RUST, 0.004)
	f.pop()
	return {"idle_style": 1, "visibility_end": 120.0, "parts": parts, "detail_extras": [Kit.fine(f, model, 40.0), jets]}


static func robotbm(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _robotbm(k, rng, "ROBOTBM", Color(0.3, 0.6, 0.56))


static func robotbm2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _robotbm(k, rng, "ROBOTBM2", Color(0.62, 0.4, 0.18))


# =====================================================================================================
# ROBY (M4_01 Being, id 42): the sprite's small capsule robot (0.6 x 0.93 m): a ribbed bronze capsule torso,
# a domed head with a red visor and a green beacon on top, stubby arms, riding a boat-shaped hover sled with a
# red star, amber emitters under the sled; scratches and soot.
static func roby(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	# on the close frame: a segmented dark bronze robot standing in a round pale / gold hover bowl with the red
	# cross on its front; striped posts up from the shoulders past the head, the red visor, the green beacon
	var bronze := Color(0.62, 0.42, 0.2)
	var dark := Color(0.2, 0.13, 0.07)
	var pale := Color(0.92, 0.8, 0.52)
	var f := Kit.kit()
	var parts := []
	var tc := Vector3(0, 0.5, 0)
	var b := _pk(tc)
	# pelvis and the stacked torso segments (dark / bronze), the wide chest plate
	b.push_tint(dark)
	b.box("hull", Vector3(0, 0.25, 0), Vector3(0.2, 0.1, 0.16), 0.02)
	b.pop_tint()
	for i in 4:
		b.push_tint(bronze if i % 2 == 0 else bronze.darkened(0.35))
		b.box("hull", Vector3(0, 0.33 + i * 0.065, 0), Vector3(0.26 + i * 0.03, 0.055, 0.18 + i * 0.01), 0.012)
		b.pop_tint()
	b.push_tint(bronze.lightened(0.08))
	b.box("hull", Vector3(0, 0.6, 0), Vector3(0.42, 0.12, 0.22), 0.02)
	b.pop_tint()
	b.push_tint(dark)
	b.box("steel", Vector3(0, 0.6, -0.101), Vector3(0.14, 0.05, 0.01))
	for xs in [-1.0, 1.0]:
		b.box("hull", Vector3(xs * 0.22, 0.64, 0), Vector3(0.13, 0.09, 0.16), 0.015)
	b.pop_tint()
	# NPC pass 3 (2026-10-11): wider shoulder plates with pale worn edges, chest vents, cables down to the bowl
	for xs in [-1.0, 1.0]:
		b.push_tint(pale)
		b.box("hull", Vector3(xs * 0.24, 0.69, -0.04), Vector3(0.1, 0.012, 0.1), 0.004)
		b.box("hull", Vector3(xs * 0.285, 0.64, -0.05), Vector3(0.012, 0.07, 0.08), 0.004)
		b.pop_tint()
		b.push_tint(Color(0.08, 0.07, 0.06))
		b.tube("rubber", [Vector3(xs * 0.09, 0.42, -0.06), Vector3(xs * 0.13, 0.3, -0.08), Vector3(xs * 0.12, 0.22, -0.06)], [0.012, 0.012, 0.012], 5, false)
		b.pop_tint()
	b.push_tint(dark)
	for i in 3:
		b.box("steel", Vector3(0.0, 0.575 - i * 0.022, -0.104), Vector3(0.1, 0.008, 0.006))
	b.pop_tint()
	# striped posts up from the shoulders past the head (white / black bands)
	for xs in [-1.0, 1.0]:
		for i in 6:
			b.push_tint(Color(0.92, 0.9, 0.85) if i % 2 == 0 else Color(0.06, 0.05, 0.05))
			b.box("hull", Vector3(xs * 0.19, 0.73 + i * 0.04, 0.0), Vector3(0.035, 0.04, 0.035))
			b.pop_tint()
	b.push_tint(Color(0.3, 1.0, 0.4))
	b.box("glow_blink", Vector3(0.08, 0.52, -0.1), Vector3(0.03, 0.015, 0.01))
	b.pop_tint()
	b.push_tint(Color(1.0, 0.6, 0.15))
	b.box("glow", Vector3(-0.08, 0.6, -0.106), Vector3(0.025, 0.015, 0.01))
	b.pop_tint()
	_rivets(b, rng, Vector3(0, 0.45, 0), Vector3(0.14, 0.2, 0.1), 18, bronze)
	parts.append(_part("Body", b, tc))
	var hp := Vector3(0, 0.67, 0)
	var h := _pk(hp)
	h.push_tint(bronze.darkened(0.15))
	h.push(Transform3D(Basis.IDENTITY, hp))
	h.lathe("hull", [Vector2(0.12, 0.0), Vector2(0.125, 0.08), Vector2(0.11, 0.16), Vector2(0.06, 0.22), Vector2(0.0, 0.24)], 19, true)
	h.pop()
	h.pop_tint()
	h.push_tint(Color(1.0, 0.12, 0.08))
	h.box("glow", hp + Vector3(0, 0.12, -0.105), Vector3(0.15, 0.045, 0.02))
	h.pop_tint()
	h.push_tint(Color(0.85, 0.8, 0.65))
	h.box("hull", hp + Vector3(0, 0.05, -0.108), Vector3(0.06, 0.02, 0.01))
	h.pop_tint()
	h.push_tint(Color(0.3, 1.0, 0.3))
	h.sphere("glow_blink", hp + Vector3(0, 0.25, 0), Vector3.ONE * 0.025, 5, 10)
	h.pop_tint()
	h.push_tint(Color(1.0, 0.55, 0.1))
	h.box("glow_soft", hp + Vector3(0, 0.015, -0.1), Vector3(0.04, 0.025, 0.01))
	h.pop_tint()
	_rivets(h, rng, hp + Vector3(0, 0.1, 0), Vector3(0.105, 0.09, 0.105), 10, bronze)
	parts.append(_part("Head", h, hp))
	for xs in [-1.0, 1.0]:
		var sh := Vector3(xs * 0.26, 0.62, 0)
		var a := _pk(sh)
		a.push_tint(dark)
		a.tube("steel", [sh, sh + Vector3(xs * 0.04, -0.12, -0.02), sh + Vector3(xs * 0.03, -0.24, -0.04)], [0.03, 0.028, 0.025], 7, true)
		a.pop_tint()
		a.push_tint(bronze)
		a.box("hull", sh + Vector3(xs * 0.04, -0.12, -0.02), Vector3(0.07, 0.05, 0.07), 0.01)
		a.pop_tint()
		a.push_tint(Color(0.9, 0.84, 0.66))
		a.sphere("hull", sh + Vector3(xs * 0.03, -0.27, -0.05), Vector3(0.04, 0.035, 0.04), 5, 10)
		a.pop_tint()
		parts.append(_part("ArmL" if xs < 0 else "ArmR", a, sh))
	# the hover bowl: round, pale gold, a darker rim band, the red cross on the front
	var sp := Vector3(0, 0.12, 0)
	var s := _pk(sp)
	s.push_tint(pale)
	s.lathe("hull", [Vector2(0.1, 0.02), Vector2(0.18, 0.05), Vector2(0.26, 0.11), Vector2(0.3, 0.18), Vector2(0.27, 0.2), Vector2(0.0, 0.2)], 24, true)
	s.pop_tint()
	s.push_tint(Color(0.55, 0.38, 0.16))
	s.push(Transform3D(Basis.IDENTITY, Vector3(0, 0.18, 0)))
	s.lathe("hull", [Vector2(0.295, -0.012), Vector2(0.305, 0.0), Vector2(0.295, 0.012)], 24, true)
	s.pop()
	s.pop_tint()
	s.push_tint(Color(0.88, 0.1, 0.08))
	s.push(Transform3D(Basis(Vector3.RIGHT, -0.75), Vector3(0, 0.12, -0.262)))
	s.box("hull", Vector3.ZERO, Vector3(0.11, 0.035, 0.03))
	s.box("hull", Vector3.ZERO, Vector3(0.035, 0.11, 0.03))
	s.pop()
	s.pop_tint()
	Formec._emitter(s, Vector3(0, 0.03, -0.06), 0.05, EMIT, dark)
	Formec._emitter(s, Vector3(0, 0.03, 0.08), 0.05, EMIT, dark)
	parts.append(_part("Hover", s, sp))
	var jets := _jets("ROBY", [Vector3(0, 0.01, -0.06), Vector3(0, 0.01, 0.08)], 0.2)
	f.push(PropKit.plane_xf(Vector3(0.115, 0.4, 0.0), Vector3(0, 0, -1), Vector3.RIGHT))
	PropKit.scratches(f, rng, 0.0, 0.0, 0.15, 0.2, 5, 0.002)
	PropKit.digits(f, "42", 0.0, 0.05, 0.03, PropKit.STENCIL, 0.003)
	f.pop()
	return {"idle_style": 1, "visibility_end": 140.0, "parts": parts, "detail_extras": [Kit.fine(f, "ROBY", 35.0), jets]}


# =====================================================================================================
# TECHNO / TECHNO2 / TECHNO3 (M2_00 teal, M1_00 lilac, M4_00 sand Beings, id 45): the sprite's technician in a
# hover chassis (1.2 x 1.6 m): a wide armoured saucer base with three jets underneath, a chest housing with a
# panel (screen, LEDs, the blue mark), big rounded shoulder pads, arms to the controls, the head in a helmet with
# two round goggles (the orange half-face), an aerial; dents, scratches, grime.
static func _techno(k: MeshKit, rng: RandomNumberGenerator, model: String, col: Color) -> Dictionary:
	# NPC model pass (2026-10-08), after the close frame (1.6 m with the jets, 1.15 m wide): an egg-shaped armoured
	# shell on a bulging hover ring, a pale chest plate with a small console (LEDs, the blue mark), big rounded
	# shoulder pods with struts down the flanks to the ring, the technician's dark face sunk in a collar under a
	# helmet with an ochre crest stripe, blue marks, side fins and two big round goggles; three jets below.
	var dark := col.darkened(0.45)
	var pale := col.lightened(0.45)
	var ochre := Color(0.86, 0.52, 0.14)
	var f := Kit.kit()
	var parts := []
	var bc := Vector3(0, 0.5, 0)
	var L := Vector3(0, 0.16, 0)   # NPC pass 3: the frame floats higher (ring 0.25 .. 0.75 m, helmet to 1.6 m)
	var b := _lk(bc, L)
	# hover ring: a fat bulging skirt
	b.push_tint(col)
	b.lathe("hull", [Vector2(0.3, 0.1), Vector2(0.5, 0.14), Vector2(0.62, 0.24), Vector2(0.64, 0.36), Vector2(0.58, 0.46), Vector2(0.44, 0.52)], 28, true)
	b.pop_tint()
	b.push_tint(dark)
	b.push(Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)))
	b.lathe("hull", [Vector2(0.638, -0.02), Vector2(0.655, 0.0), Vector2(0.638, 0.02)], 28, true)
	b.pop()
	b.disc("hull", Vector3(0, 0.12, 0), 0.3, 20, false)
	b.pop_tint()
	for i in 3:
		var ang := TAU * i / 3.0 + PI / 2
		Formec._emitter(b, Vector3(cos(ang) * 0.3, 0.13, sin(ang) * 0.3), 0.07, EMIT, dark)
	# the egg shell
	b.push_tint(col)
	b.push(Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.85)), Vector3.ZERO))
	b.lathe("hull", [Vector2(0.42, 0.46), Vector2(0.46, 0.62), Vector2(0.46, 0.8), Vector2(0.43, 0.96), Vector2(0.36, 1.08), Vector2(0.24, 1.14)], 28, true)
	b.pop()
	b.pop_tint()
	# pale chest plate, console, the blue mark
	b.push_tint(pale)
	b.box("hull", Vector3(0, 0.84, -0.36), Vector3(0.6, 0.48, 0.08), 0.06)
	b.pop_tint()
	b.push_tint(dark.darkened(0.2))
	b.box("hull", Vector3(0, 0.74, -0.405), Vector3(0.16, 0.1, 0.03), 0.01)
	b.pop_tint()
	b.push(PropKit.plane_xf(Vector3(0, 0.74, -0.421), Vector3.RIGHT, Vector3.FORWARD))
	PropKit.led(b, 0.05, 0.02, Color(0.3, 1.0, 0.3), 0.014, 0.0, "glow_blink")
	PropKit.led(b, 0.05, -0.02, Color(1.0, 0.3, 0.1), 0.012, 0.0)
	PropKit.screen(b, "screen_worn", -0.03, 0.0, 0.07, 0.05, 0.0)
	b.pop()
	b.push_tint(Color(0.15, 0.25, 0.85))
	b.box("grimy", Vector3(0.15, 0.9, -0.405), Vector3(0.05, 0.06, 0.01), 0.004)
	b.box("grimy", Vector3(0.17, 0.875, -0.405), Vector3(0.06, 0.015, 0.01), 0.002)
	b.pop_tint()
	for xs in [-1.0, 1.0]:
		b.push_tint(col.darkened(0.15))
		b.box("hull", Vector3(xs * 0.3, 0.62, -0.32), Vector3(0.14, 0.1, 0.1), 0.02)   # side vents
		b.pop_tint()
	# the collar round the face
	b.push_tint(dark)
	b.push(Transform3D(Basis.IDENTITY, Vector3(0, 1.1, -0.02)))
	b.lathe("hull", [Vector2(0.2, -0.03), Vector2(0.22, 0.0), Vector2(0.2, 0.03)], 20, true)
	b.pop()
	b.pop_tint()
	_rivets(b, rng, Vector3(0, 0.32, 0), Vector3(0.58, 0.1, 0.58), 48, col)
	_rivets(b, rng, Vector3(0, 0.8, 0), Vector3(0.46, 0.3, 0.39), 24, col)
	# NPC pass 3: the pale rim on the ring, black slots round it, pale struts, dark claw feet at its sides
	b.push_tint(pale)
	b.push(Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0)))
	b.lathe("hull", [Vector2(0.56, -0.03), Vector2(0.61, 0.0), Vector2(0.56, 0.035)], 28, true)
	b.pop()
	b.pop_tint()
	b.push_tint(Color(0.04, 0.04, 0.05))
	for i in 10:
		var ang := TAU * i / 10.0 + 0.3
		b.push(Transform3D(Basis(Vector3.UP, -ang + PI / 2), Vector3(cos(ang) * 0.64, 0.33, sin(ang) * 0.64)))
		b.box("plastic", Vector3.ZERO, Vector3(0.12, 0.018, 0.02))
		b.pop()
	b.pop_tint()
	for xs in [-1.0, 1.0]:
		b.push_tint(dark.darkened(0.3))
		for c in 3:
			b.tube("steel", [Vector3(xs * 0.6, 0.2, -0.06 + c * 0.06), Vector3(xs * 0.66, 0.08, -0.08 + c * 0.07), Vector3(xs * 0.64, 0.0, -0.12 + c * 0.08)], [0.025, 0.018, 0.006], 5, false)
		b.pop_tint()
	parts.append(_part("Body", b, bc + L))
	# head: dark face, helmet with an ochre crest stripe, fins, two big goggles
	var hp := Vector3(0, 1.12, -0.04)
	var h := _lk(hp, L)
	h.push(Transform3D(Basis.from_scale(Vector3.ONE * 1.22), -0.22 * hp + Vector3(0, -0.03, 0)))   # pass 3: the frame's bigger head
	h.push_tint(Color(0.42, 0.24, 0.12))
	h.sphere("skin", hp + Vector3(0, 0.08, -0.06), Vector3(0.17, 0.15, 0.15), 11, 17)
	h.sphere("skin", hp + Vector3(0, 0.07, -0.21), Vector3(0.04, 0.05, 0.04), 5, 8)
	h.pop_tint()
	h.push_tint(Color(0.1, 0.05, 0.04))
	h.box("skin", hp + Vector3(0, 0.0, -0.2), Vector3(0.08, 0.015, 0.02), 0.004)
	h.pop_tint()
	h.push_tint(col)
	h.push(Transform3D(Basis.IDENTITY, hp + Vector3(0, 0.1, 0.0)))
	h.lathe("hull", [Vector2(0.22, 0.0), Vector2(0.23, 0.08), Vector2(0.215, 0.14)], 22, true, -PI * 0.15, PI * 1.15)
	h.lathe("hull", [Vector2(0.215, 0.14), Vector2(0.2, 0.18), Vector2(0.12, 0.25), Vector2(0.0, 0.28)], 22, true)
	h.pop()
	h.pop_tint()
	h.push_tint(ochre)
	h.push(Transform3D(Basis(Vector3.FORWARD, 0.0), hp + Vector3(0, 0.1, 0.0)))
	h.lathe("hull", [Vector2(0.222, 0.15), Vector2(0.208, 0.19), Vector2(0.128, 0.26), Vector2(0.0, 0.29)], 6, true, PI * 1.42, PI * 1.58)
	h.lathe("hull", [Vector2(0.235, 0.02), Vector2(0.24, 0.1), Vector2(0.21, 0.19), Vector2(0.13, 0.26), Vector2(0.0, 0.29)], 6, true, PI * 0.42, PI * 0.58)
	h.pop()
	h.pop_tint()
	h.push_tint(Color(0.15, 0.25, 0.85))
	h.box("grimy", hp + Vector3(-0.1, 0.3, -0.16), Vector3(0.05, 0.06, 0.02), 0.005)
	h.box("grimy", hp + Vector3(0.1, 0.3, -0.16), Vector3(0.04, 0.04, 0.02), 0.005)
	h.pop_tint()
	for xs in [-1.0, 1.0]:
		h.push_tint(col.darkened(0.1))
		h.box("hull", hp + Vector3(xs * 0.25, 0.17, 0.02), Vector3(0.08, 0.06, 0.16), 0.02)   # side fins
		h.pop_tint()
		var gp := hp + Vector3(xs * 0.085, 0.15, -0.2)
		h.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), gp))
		h.push_tint(Color(0.85, 0.88, 0.85))
		h.cyl("steel", Vector3(0, -0.02, 0), 0.075, 0.075, 0.05, 14)
		h.pop_tint()
		h.pop()
		h.push_tint(Color(0.04, 0.04, 0.05))
		h.sphere("plastic", gp + Vector3(0, 0, -0.03), Vector3(0.05, 0.05, 0.012), 6, 14)
		h.pop_tint()
		h.push_tint(Color(0.85, 0.85, 0.75))
		h.sphere("glow_soft", gp + Vector3(0.015, 0.015, -0.042), Vector3(0.012, 0.012, 0.004), 4, 8)
		h.pop_tint()
	h.push_tint(Kit.GUNMETAL)
	h.rod("steel", hp + Vector3(-0.16, 0.3, 0.05), hp + Vector3(-0.22, 0.52, 0.1), 0.006, 4)
	h.pop_tint()
	h.push_tint(Color(0.4, 0.22, 0.08))
	h.box("hull", hp + Vector3(0.0, 0.36, -0.05), Vector3(0.035, 0.03, 0.3), 0.008)   # the brown stripe beside the crest
	h.pop_tint()
	h.pop()
	parts.append(_part("Head", h, hp + L))
	# shoulder pods with struts down the flanks to the ring
	for xs in [-1.0, 1.0]:
		var sh := Vector3(xs * 0.43, 1.06, 0.0)
		var a := _lk(sh, L)
		a.push_tint(col.lightened(0.1))
		a.sphere("hull", sh + Vector3(xs * 0.05, 0.02, 0), Vector3(0.22, 0.17, 0.24), 10, 17)
		a.pop_tint()
		a.push_tint(dark)
		a.rod("steel", sh + Vector3(xs * 0.1, -0.08, -0.06), Vector3(xs * 0.56, 0.42, -0.06), 0.04, 8)
		a.rod("steel", sh + Vector3(xs * 0.1, -0.08, 0.08), Vector3(xs * 0.56, 0.42, 0.08), 0.03, 8)
		a.pop_tint()
		a.push_tint(col)
		a.box("hull", Vector3(xs * 0.56, 0.62, 0.0), Vector3(0.09, 0.14, 0.2), 0.02)
		a.box("hull", Vector3(xs * 0.56, 0.42, -0.0), Vector3(0.1, 0.06, 0.22), 0.02)
		a.pop_tint()
		a.push_tint(pale)
		a.box("hull", Vector3(xs * 0.6, 0.72, -0.05), Vector3(0.07, 0.36, 0.07), 0.015)
		a.pop_tint()
		parts.append(_part("ArmL" if xs < 0 else "ArmR", a, sh + L))
	var jets := _jets(model, [Vector3(0, 0.06, -0.3) + L, Vector3(0.26, 0.06, 0.15) + L, Vector3(-0.26, 0.06, 0.15) + L], 0.3)
	var ch := _lk(bc, L)
	ch.push_tint(Color(0.4, 0.8, 1.0))
	ch.sphere("laser", Vector3(0, 0.78, -0.5), Vector3.ONE * 0.18, 6, 17)
	ch.pop_tint()
	parts.append(_part("Charge", ch, bc + L, "", true))
	f.push(PropKit.plane_xf(Vector3(0, 0.3, -0.65) + L, Vector3.RIGHT, Vector3(0, 0.3, -1).normalized()))
	PropKit.scratches(f, rng, 0.0, 0.0, 0.8, 0.1, 6, 0.003)
	PropKit.digits(f, "45", 0.3, 0.0, 0.05, PropKit.STENCIL, 0.004)
	f.pop()
	return {"idle_style": 1, "visibility_end": 120.0, "parts": parts, "detail_extras": [Kit.fine(f, model, 40.0), jets]}


static func techno(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _techno(k, rng, "TECHNO", Color(0.48, 0.76, 0.72))


static func techno2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _techno(k, rng, "TECHNO2", Color(0.7, 0.6, 0.84))


static func techno3(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _techno(k, rng, "TECHNO3", Color(0.84, 0.72, 0.52))


# =====================================================================================================
# TEKNOTE (M1_00 Being, id 51): the sprite's cyborg woman kneeling on a hover board (1.4 x 1.67 m): violet
# armour plates over a dark suit, one knee down, the helmet with a green visor bar and red lights, long red
# hair, a heavy gun in the right hand raised; the board with lights and an amber field; scuffs, soot.
static func teknote(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame (1.41 x 1.65 m): a slim armoured woman in lilac kneeling on a
	# hover board (1.4 m): the +X thigh out level to a high knee, its shin straight down; the -X knee down, its shin
	# swept back to a curled toe at the board's end; a slim cuirass with two red lights and a green one at the hip;
	# the helmet (red brow line, green grille) with the long antenna bar (green tips), long auburn hair falling down
	# her -X side; the +X hand holds the pistol at chest height pointing up and out, the -X arm akimbo, its hand on
	# the hip. Detail: armour plate seams, rivets, joint rings, the board's lights, stripes and scuffs.
	var armour := Color(0.66, 0.54, 0.8)
	var plate := Color(0.78, 0.68, 0.9)
	var suit := Color(0.2, 0.15, 0.24)
	var hair := Color(0.5, 0.2, 0.07)
	var f := Kit.kit()
	var parts := []
	# board (Hover)
	var bp := Vector3(0, 0.06, 0)
	var bd := _pk(bp)
	bd.push_tint(Color(0.34, 0.3, 0.38))
	bd.box("hull", Vector3(0, 0.06, 0.02), Vector3(1.4, 0.08, 0.42), 0.03)
	bd.pop_tint()
	bd.push_tint(Color(0.86, 0.82, 0.9))
	bd.box("hull", Vector3(0, 0.104, -0.17), Vector3(1.36, 0.012, 0.05), 0.004)
	bd.pop_tint()
	bd.push_tint(Color(0.25, 1.0, 0.35))
	bd.box("glow", Vector3(0.0, 0.06, -0.192), Vector3(0.06, 0.05, 0.01))
	bd.pop_tint()
	bd.push_tint(Color(1.0, 0.15, 0.1))
	bd.box("glow_blink", Vector3(0.07, 0.06, -0.192), Vector3(0.06, 0.05, 0.01))
	bd.pop_tint()
	bd.push_tint(Color(1.0, 0.6, 0.15))
	bd.box("glow", Vector3(-0.35, 0.06, -0.192), Vector3(0.5, 0.018, 0.01))
	bd.pop_tint()
	K.rivets(bd, Vector3(-0.66, 0.06, -0.195), Vector3(0.66, 0.06, -0.195), 12, 0.01)
	Formec._emitter(bd, Vector3(-0.45, 0.03, 0.02), 0.08, EMIT, suit)
	Formec._emitter(bd, Vector3(0.45, 0.03, 0.02), 0.08, EMIT, suit)
	parts.append(_part("Hover", bd, bp))
	# body: kneeling legs + torso (static Body)
	var tc := Vector3(0, 0.8, 0.05)
	var b := _pk(tc)
	b.push_tint(suit)
	b.tube("skin", [Vector3(0.1, 0.62, 0.05), Vector3(0.48, 0.56, -0.18), Vector3(0.52, 0.16, -0.16)], [0.07, 0.055, 0.04], 10, true)
	b.tube("skin", [Vector3(-0.1, 0.6, 0.05), Vector3(-0.22, 0.2, -0.14), Vector3(-0.58, 0.15, 0.16)], [0.07, 0.055, 0.04], 10, true)
	b.pop_tint()
	b.push_tint(armour)
	# thigh plates, knee caps, shin guards, boots
	b.push(Transform3D(Basis(Vector3.BACK, -0.12), Vector3(0.3, 0.6, -0.07)))
	b.sphere("hull", Vector3.ZERO, Vector3(0.19, 0.07, 0.075), 8, 13)
	b.pop()
	b.sphere("hull", Vector3(-0.17, 0.4, -0.05), Vector3(0.065, 0.16, 0.075), 8, 13)
	b.sphere("hull", Vector3(0.49, 0.56, -0.19), Vector3(0.08, 0.075, 0.08), 6, 12)
	b.sphere("hull", Vector3(-0.22, 0.19, -0.15), Vector3(0.075, 0.07, 0.075), 6, 12)
	b.box("hull", Vector3(0.51, 0.35, -0.18), Vector3(0.08, 0.32, 0.08), 0.03)
	b.box("hull", Vector3(0.53, 0.15, -0.24), Vector3(0.1, 0.07, 0.22), 0.025)
	b.push(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, -0.25), Vector3(-0.42, 0.17, 0.05)))
	b.box("hull", Vector3.ZERO, Vector3(0.34, 0.07, 0.09), 0.025)
	b.pop()
	b.tube("hull", [Vector3(-0.58, 0.15, 0.16), Vector3(-0.66, 0.17, 0.2), Vector3(-0.7, 0.25, 0.22)], [0.04, 0.03, 0.012], 6, false)   # curled toe
	b.pop_tint()
	b.push_tint(plate)
	for p in [Vector3(0.49, 0.56, -0.265), Vector3(-0.22, 0.19, -0.222)]:
		b.sphere("hull", p, Vector3(0.04, 0.035, 0.012), 4, 8)
	b.pop_tint()
	# torso: hips, a slim waist, the cuirass
	b.push_tint(suit)
	b.sphere("skin", Vector3(0, 0.64, 0.05), Vector3(0.14, 0.1, 0.1), 10, 16)
	b.sphere("skin", Vector3(0, 0.78, 0.04), Vector3(0.08, 0.1, 0.07), 8, 12)
	b.pop_tint()
	b.push_tint(armour)
	b.sphere("hull", Vector3(0, 0.66, 0.04), Vector3(0.14, 0.05, 0.1), 8, 14)   # hip plate
	b.sphere("hull", Vector3(0, 1.0, 0.03), Vector3(0.14, 0.19, 0.1), 12, 18)
	for xs in [-1.0, 1.0]:
		b.sphere("hull", Vector3(xs * 0.065, 0.98, -0.06), Vector3(0.055, 0.05, 0.04), 6, 10)
		b.sphere("hull", Vector3(xs * 0.17, 1.15, 0.03), Vector3(0.07, 0.06, 0.07), 8, 12)
	b.pop_tint()
	b.push_tint(plate)
	b.box("hull", Vector3(0, 1.12, -0.085), Vector3(0.14, 0.03, 0.02), 0.008)
	b.box("hull", Vector3(0, 0.86, -0.075), Vector3(0.1, 0.025, 0.02), 0.008)
	b.pop_tint()
	b.push_tint(Color(1.0, 0.15, 0.1))
	for xs in [-1.0, 1.0]:
		b.sphere("glow", Vector3(xs * 0.07, 0.98, -0.1), Vector3.ONE * 0.016, 5, 10)
	b.pop_tint()
	b.push_tint(Color(0.3, 1.0, 0.4))
	b.box("glow_blink", Vector3(-0.15, 0.68, -0.1), Vector3(0.03, 0.05, 0.01))
	b.pop_tint()
	_rivets(b, rng, Vector3(0, 1.0, 0.03), Vector3(0.14, 0.19, 0.1), 18, armour)
	parts.append(_part("Body", b, tc))
	# head: helmet, the red brow line and green grille, the antenna bar, long hair down the -X side
	var hp := Vector3(0, 1.34, 0.02)
	var h := _pk(hp)
	h.push_tint(suit)
	h.cyl("skin", hp + Vector3(0, -0.04, 0), 0.05, 0.055, 0.1, 10)
	h.pop_tint()
	h.push_tint(armour.darkened(0.1))
	h.sphere("hull", hp + Vector3(0, 0.12, 0), Vector3(0.13, 0.16, 0.14), 13, 20)
	h.pop_tint()
	h.push_tint(suit)
	h.box("hull", hp + Vector3(0, 0.1, -0.12), Vector3(0.15, 0.12, 0.04), 0.02)   # the dark face plate
	h.pop_tint()
	h.push_tint(Color(1.0, 0.12, 0.08))
	h.box("glow", hp + Vector3(0, 0.155, -0.142), Vector3(0.12, 0.016, 0.01))
	h.pop_tint()
	h.push_tint(Color(0.3, 1.0, 0.4))
	for i in 4:
		h.box("glow", hp + Vector3(-0.045 + i * 0.03, 0.08, -0.142), Vector3(0.014, 0.05, 0.01))
	h.pop_tint()
	h.push_tint(Color(0.85, 0.82, 0.9))
	h.rod("steel", hp + Vector3(-0.43, 0.17, -0.06), hp + Vector3(0.43, 0.17, -0.06), 0.006, 4)
	h.pop_tint()
	h.push_tint(Color(0.3, 1.0, 0.4))
	for xs in [-1.0, 1.0]:
		h.box("glow", hp + Vector3(xs * 0.39, 0.17, -0.06), Vector3(0.08, 0.014, 0.014))
	h.pop_tint()
	h.push_tint(hair)
	for i in 12:
		var ang := PI * 0.05 + i * PI * 0.9 / 11.0
		var d := Vector3(cos(ang), 0, sin(ang))
		var drop := 0.42 if d.x < 0.2 else 0.22
		h.tube("cloth", [hp + d * 0.1 + Vector3(0, 0.27, 0.02), hp + d * 0.15 + Vector3(0, 0.12, 0.06), hp + d * 0.18 + Vector3(-0.04, -drop * 0.5, 0.1), hp + d * 0.18 + Vector3(-0.09, -drop, 0.1)], [0.035, 0.04, 0.03, 0.008], 6, true)
	h.pop_tint()
	parts.append(_part("Head", h, hp))
	# arms: +X holds the pistol at chest height pointing up and out, -X akimbo
	var shr := Vector3(0.18, 1.16, 0.03)
	var ar := _pk(shr)
	ar.push_tint(armour)
	var elr := Vector3(0.34, 0.88, -0.1)
	var gun := Vector3(0.48, 0.96, -0.2)
	ar.tube("hull", [shr, elr, gun], [0.05, 0.045, 0.038], 10, true)
	ar.sphere("hull", elr, Vector3.ONE * 0.06, 6, 12)
	ar.pop_tint()
	ar.push_tint(plate)
	ar.cyl("hull", shr.lerp(elr, 0.5), 0.064, 0.064, 0.04, 10)
	ar.pop_tint()
	ar.push(Transform3D(Basis(Vector3.BACK, -0.8), gun))
	ar.push_tint(Color(0.18, 0.16, 0.2))
	ar.box("hull", Vector3(0, 0.12, 0), Vector3(0.07, 0.3, 0.08), 0.012)
	ar.box("hull", Vector3(-0.05, -0.0, 0.0), Vector3(0.08, 0.05, 0.05), 0.01)
	ar.cyl("steel", Vector3(0, 0.3, 0), 0.025, 0.02, 0.12, 8)
	ar.pop_tint()
	ar.push_tint(Color(0.55, 0.3, 0.12))
	ar.box("hull", Vector3(0.0, 0.04, -0.045), Vector3(0.05, 0.06, 0.01), 0.004)
	ar.pop_tint()
	ar.push_tint(Color(1.0, 0.3, 0.15))
	ar.disc("glow", Vector3(0, 0.365, 0), 0.016, 8, true)
	ar.pop_tint()
	ar.pop()
	ar.push_tint(armour)
	ar.sphere("hull", gun, Vector3(0.05, 0.045, 0.05), 6, 10)
	ar.pop_tint()
	parts.append(_part("ArmR", ar, shr))
	var shl := Vector3(-0.18, 1.16, 0.03)
	var al := _pk(shl)
	al.push_tint(armour)
	var ell := Vector3(-0.44, 0.95, 0.0)
	var hl := Vector3(-0.2, 0.72, -0.04)
	al.tube("hull", [shl, ell, hl], [0.05, 0.045, 0.038], 10, true)
	al.sphere("hull", ell, Vector3.ONE * 0.06, 6, 12)
	al.sphere("hull", hl, Vector3(0.05, 0.045, 0.055), 6, 12)
	al.pop_tint()
	al.push_tint(plate)
	al.cyl("hull", shl.lerp(ell, 0.5), 0.064, 0.064, 0.04, 10)
	al.pop_tint()
	parts.append(_part("ArmL", al, shl))
	var jets := _jets("TEKNOTE", [Vector3(-0.45, 0.02, 0.02), Vector3(0.45, 0.02, 0.02)], 0.22)
	var cpos := gun + Vector3(0.28, 0.28, 0.0)
	var ch := _pk(gun)
	ch.push_tint(Color(1.0, 0.35, 0.15))
	ch.sphere("laser", cpos, Vector3.ONE * 0.1, 6, 13)
	ch.pop_tint()
	parts.append(_part("Charge", ch, gun, "ArmR", true))
	f.push(PropKit.plane_xf(Vector3(0, 0.1, -0.192), Vector3.RIGHT, Vector3.FORWARD))
	PropKit.scratches(f, rng, 0.0, 0.0, 1.3, 0.05, 8, 0.0)
	PropKit.stripes(f, -0.35, -0.025, 0.5, 0.05, 0.001)
	f.pop()
	return {"idle_style": 1, "visibility_end": 120.0, "parts": parts, "detail_extras": [Kit.fine(f, "TEKNOTE", 40.0), jets]}


# =====================================================================================================
# TORTUE (M4_00 creature, id 11): the sprite's shelled crawler (1.4 x 1.56 m): a high domed shell of cracked,
# mottled plates with two horn spikes, the orange face under the rim with a gaping toothed mouth (Jaw) and small
# eyes, six tentacle legs (Tent) hanging and paddling below; mud on the shell rim, slime on the mouth.
## Pass 3: the radius of a lathe profile (Vector2(r, y), y rising) at height y.
static func _dome_r(prof: Array, y: float) -> float:
	for i in prof.size() - 1:
		var a: Vector2 = prof[i]
		var b: Vector2 = prof[i + 1]
		if y >= a.y and y <= b.y:
			return lerpf(a.x, b.x, (y - a.y) / maxf(b.y - a.y, 0.0001))
	return 0.0


static func tortue(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame (1.41 x 1.57 m): a high brown cracked dome (0.72 .. 1.58 m, a
	# pale worn crown, thin dark horn spikes at its upper sides); on its front an orange fungus-like face patch
	# (0.65 .. 1.24 m) bleeding into the cracks, pitted with dark pores, round a tall dark toothed mouth with two pale
	# fangs; under the dome a thick layered orange fringe (0.42 .. 0.78 m) over a dark belly, and six thin knobbly
	# brown legs straggling down and out to the ground. Detail: crack lines, scale lumps, pores, wet glints, dirt.
	var shell := Color(0.46, 0.3, 0.13)
	var crown := Color(0.88, 0.76, 0.52)
	var face := Color(0.92, 0.56, 0.08)
	var fringe := Color(0.86, 0.5, 0.08)
	var black := Color(0.1, 0.06, 0.03)
	var f := Kit.kit()
	var parts := []
	var sc := Vector3(0, 0.95, 0.05)
	var base := Vector3(0, 0.72, 0.05)
	var prof := [Vector2(0.72, 0.0), Vector2(0.7, 0.12), Vector2(0.62, 0.36), Vector2(0.47, 0.6), Vector2(0.27, 0.78), Vector2(0.0, 0.86)]
	var b := _pk(sc)
	b.push(Transform3D(Basis.IDENTITY, base))
	b.push_tint(shell)
	b.lathe("skin", prof, 28, true)
	b.pop_tint()
	b.push_tint(crown)
	b.sphere("skin", Vector3(0, 0.79, 0.0), Vector3(0.3, 0.09, 0.3), 6, 14)
	b.pop_tint()
	# crack lines over the dome
	b.push_tint(black)
	for c in 12:
		var a0 := TAU * c / 12.0 + rng.randf_range(-0.2, 0.2)
		var pts := []
		for pr: Vector2 in [Vector2(0.71, 0.06), Vector2(0.64, 0.32), Vector2(0.5, 0.56), Vector2(0.3, 0.76)]:
			var aq := a0 + rng.randf_range(-0.18, 0.18)
			pts.append(Vector3(cos(aq) * (pr.x + 0.012), pr.y + 0.01, sin(aq) * (pr.x + 0.012)))
		b.tube("skin", pts, [0.016, 0.014, 0.012, 0.006], 4, true)
	for r in 2:
		var y := 0.26 + r * 0.26
		var rr := 0.66 - r * 0.15
		var pts2 := []
		for i in 13:
			var a := TAU * i / 12.0
			pts2.append(Vector3(cos(a) * (rr + 0.012), y + rng.randf_range(-0.03, 0.03), sin(a) * (rr + 0.012)))
		b.tube("skin", pts2, [0.012], 4, false)
	b.pop_tint()
	b.pop()
	# scale lumps between the cracks
	for i in 18:
		var ang := TAU * i / 18.0 + (0.17 if i % 2 else 0.0)
		var t := 0.25 if i % 2 == 0 else 0.6
		var r := lerpf(0.68, 0.45, t)
		var p := base + Vector3(cos(ang) * r, lerpf(0.12, 0.58, t), sin(ang) * r)
		b.push_tint(shell.lightened(rng.randf_range(0.0, 0.2)))
		b.sphere("skin", p, Vector3(0.11, 0.04, 0.11), 4, 9)
		b.pop_tint()
	# thin dark horn spikes at the upper sides
	for xs in [-1.0, 1.0]:
		b.push_tint(Color(0.3, 0.18, 0.08))
		b.tube("skin", [Vector3(xs * 0.42, 1.36, 0.06), Vector3(xs * 0.56, 1.43, 0.05), Vector3(xs * 0.72, 1.47, 0.04)], [0.03, 0.016, 0.003], 6, false)
		b.tube("skin", [Vector3(xs * 0.5, 1.28, 0.1), Vector3(xs * 0.6, 1.31, 0.12), Vector3(xs * 0.68, 1.32, 0.12)], [0.02, 0.01, 0.002], 5, false)
		b.pop_tint()
	# the thick layered orange fringe under the dome, the dark belly
	for row in 3:
		var y := 0.72 - row * 0.1
		var rr := 0.7 - row * 0.03
		for i in 18:
			var a := TAU * i / 18.0 + row * 0.12 + rng.randf_range(-0.05, 0.05)
			b.push_tint(fringe.darkened(0.14 * row + rng.randf_range(0.0, 0.15)))
			b.sphere("skin", Vector3(cos(a) * rr, y + rng.randf_range(-0.02, 0.02), sin(a) * rr + 0.05), Vector3(rng.randf_range(0.1, 0.14), rng.randf_range(0.035, 0.055), rng.randf_range(0.1, 0.13)), 3, 7)
			b.pop_tint()
	b.push_tint(fringe.darkened(0.35))
	b.push(Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0.05)))
	b.lathe("skin", [Vector2(0.0, -0.04), Vector2(0.45, -0.02), Vector2(0.66, 0.08), Vector2(0.7, 0.3)], 24, true)
	b.pop()
	b.pop_tint()
	b.push_tint(black)
	b.sphere("skin", Vector3(0, 0.44, 0.0), Vector3(0.3, 0.05, 0.25), 6, 12)
	b.pop_tint()
	parts.append(_part("Body", b, sc))
	# the face patch on the dome's front (following the dome): orange blobs in a starburst, veins into the cracks,
	# pores, the mouth
	var hp := Vector3(0, 0.95, -0.6)
	var h := _pk(hp)
	var fc := Vector2(PI * 1.5, 0.3)   # patch centre: azimuth, height over the dome base
	for i in 40:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var uu := fc.x + cos(a) * r * 0.55
		var vv := clampf(fc.y + sin(a) * r * 0.3, 0.04, 0.6)
		var rr := _dome_r(prof, vv)
		var n := Vector3(cos(uu), 0.35, sin(uu)).normalized()
		var p := base + Vector3(cos(uu) * rr, vv, sin(uu) * rr)
		h.push(Transform3D(Basis.looking_at(-n, Vector3.UP), p))
		h.push_tint(face.darkened(rng.randf_range(0.0, 0.18)))
		h.sphere("skin", Vector3.ZERO, Vector3(rng.randf_range(0.07, 0.12) * (1.2 - r * 0.6), rng.randf_range(0.06, 0.1) * (1.2 - r * 0.6), 0.025), 4, 8)
		h.pop_tint()
		h.pop()
	h.push_tint(face.darkened(0.08))
	for v in 9:
		var a := TAU * v / 9.0 + 0.3
		var pts := []
		for q in 4:
			var t := 0.3 + q * 0.25
			var uu := fc.x + cos(a) * t * 0.62 + sin(q * 1.7 + v) * 0.04
			var vv := clampf(fc.y + sin(a) * t * 0.36, 0.03, 0.66)
			var rr := _dome_r(prof, vv) + 0.012
			pts.append(base + Vector3(cos(uu) * rr, vv, sin(uu) * rr))
		h.tube("skin", pts, [0.03, 0.022, 0.014, 0.004], 4, false)
	h.pop_tint()
	h.push_tint(Color(0.22, 0.1, 0.03))
	for i in 18:
		var uu := fc.x + rng.randf_range(-0.36, 0.36)
		var vv := rng.randf_range(0.12, 0.5)
		var rr := _dome_r(prof, vv) + 0.03
		h.sphere("skin", base + Vector3(cos(uu) * rr, vv, sin(uu) * rr), Vector3.ONE * rng.randf_range(0.012, 0.02), 3, 5)
	h.pop_tint()
	var mz := -(_dome_r(prof, 0.12) + 0.03)
	h.push_tint(face.darkened(0.3))
	h.box("skin", Vector3(0, 0.83, mz + 0.01), Vector3(0.15, 0.3, 0.05), 0.03)   # lips
	h.pop_tint()
	h.push_tint(Color(0.08, 0.03, 0.02))
	h.box("skin", Vector3(0, 0.83, mz - 0.01), Vector3(0.1, 0.26, 0.05), 0.03)
	h.pop_tint()
	h.push_tint(Color(0.92, 0.88, 0.75))
	for i in 6:
		for xs2 in [-1.0, 1.0]:
			h.box("skin", Vector3(xs2 * 0.035, 0.73 + i * 0.035, mz - 0.04), Vector3(0.025, 0.012, 0.012))
	h.pop_tint()
	for xs in [-1.0, 1.0]:
		h.push_tint(Color(0.05, 0.04, 0.02))
		h.sphere("plastic", Vector3(xs * 0.14, 1.08, -(_dome_r(prof, 0.36) + 0.03) + 0.02), Vector3.ONE * 0.025, 5, 10)
		h.pop_tint()
	parts.append(_part("Head", h, hp))
	var jp := Vector3(0, 0.7, -0.62)
	var j := _pk(jp)
	j.push_tint(face.darkened(0.15))
	j.sphere("skin", Vector3(0, 0.68, -0.6), Vector3(0.14, 0.05, 0.08), 8, 14)
	j.pop_tint()
	j.push_tint(Color(0.92, 0.88, 0.75))
	for xs in [-1.0, 1.0]:
		j.tube("skin", [Vector3(xs * 0.09, 0.7, -0.66), Vector3(xs * 0.1, 0.64, -0.69), Vector3(xs * 0.07, 0.6, -0.68)], [0.02, 0.014, 0.003], 5, false)
	j.pop_tint()
	parts.append(_part("Jaw", j, jp, "Head"))
	# six thin knobbly legs straggling down and out
	for i in 6:
		var side := -1.0 if i < 3 else 1.0
		var root := Vector3(side * (0.2 + (i % 3) * 0.12), 0.45, -0.25 + (i % 3) * 0.25)
		var t := _pk(root)
		var out := side * (0.12 + (i % 3) * 0.06)
		var pts := [root, root + Vector3(out * 0.6, -0.12, -0.03), root + Vector3(out * 1.1, -0.26, 0.02), root + Vector3(out * 1.3, -0.36, -0.02), root + Vector3(out * 1.5, -0.45, 0.0)]
		t.push_tint(Color(0.42, 0.22, 0.08))
		t.tube("organic", pts, [0.03, 0.024, 0.02, 0.014, 0.005], 6, true)
		t.pop_tint()
		t.push_tint(Color(0.62, 0.36, 0.12))
		for q in [1, 2, 3]:
			t.sphere("organic", pts[q], Vector3.ONE * (0.03 - q * 0.004), 3, 6)
		t.pop_tint()
		parts.append(_part("Tent%d" % i, t, root))
	f.push_tint(Kit.DIRT)
	f.push(Transform3D(Basis.IDENTITY, base))
	f.lathe("skin", [Vector2(0.725, 0.0), Vector2(0.71, 0.08)], 28, true)
	f.pop()
	f.pop_tint()
	return {"idle_style": 0, "visibility_end": 120.0, "parts": parts, "detail_extras": [Kit.fine(f, "TORTUE", 40.0)]}


# =====================================================================================================
# VERS (M2_00 creature, id 7): the sprite's sand worm rising from a dirt cloud (0.56 x 0.9 m): a dirt mound with
# clods, the segmented worm body curving up out of it (Stalk: sways), the head with a ring mouth of teeth (Jaw)
# and bristles; slime sheen, dust.
static func vers(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var body_c := Color(0.78, 0.42, 0.07)
	var f := Kit.kit()
	var parts := []
	k.push_tint(Color(0.45, 0.33, 0.22))
	k.lathe("rock", [Vector2(0.2, 0.0), Vector2(0.15, 0.03), Vector2(0.1, 0.06), Vector2(0.06, 0.07)], 16, true)
	k.pop_tint()
	for i in 10:
		var ang := rng.randf() * TAU
		var r := rng.randf_range(0.1, 0.22)
		f.push_tint(Color(0.4, 0.3, 0.2).darkened(rng.randf() * 0.3))
		Kit.rock(f, rng, "rock", Vector3(cos(ang) * r, 0.05, sin(ang) * r), Vector3.ONE * rng.randf_range(0.02, 0.04), 3, 5)
		f.pop_tint()
	var root := Vector3(0, 0.1, 0)
	var w := _pk(root)
	var pts := []
	var rad := []
	for i in 9:
		var t := float(i) / 8.0
		pts.append(Vector3(sin(t * 2.0) * 0.04, 0.04 + t * 0.72, -sin(t * 1.4) * 0.03))
		rad.append(lerpf(0.1, 0.19, t * t * 0.4 + t * 0.6))   # NPC model pass: the frame's column widens upward
	w.push_tint(body_c)
	w.tube("organic", pts, rad, 10, false)
	w.pop_tint()
	w.push_tint(Color(0.32, 0.13, 0.04))
	for i in 8:
		var p: Vector3 = pts[i]
		w.push(Transform3D(Basis.IDENTITY, p))
		w.lathe("organic", [Vector2(float(rad[i]) * 1.02, -0.01), Vector2(float(rad[i]) * 1.08, 0.0), Vector2(float(rad[i]) * 1.02, 0.01)], 10, true)
		w.pop()
	w.pop_tint()
	# NPC model pass (2026-10-08): the frame is a bristling column, so bristles all along it, longer near the top
	# NPC pass 3 (2026-10-11): the frame is a fuzzy mottled orange-brown column with pale specks: a dense coat of
	# short bristles (orange / dark brown / a few pale tips), mottles on the hide, a smaller flat mound
	for i in 380:
		var si := rng.randi_range(0, 8)
		var p: Vector3 = pts[si] + Vector3(0, rng.randf_range(-0.04, 0.04), 0)
		var ang := rng.randf() * TAU
		var ln := lerpf(0.03, 0.07, float(si) / 8.0) * rng.randf_range(0.6, 1.3)
		var d := Vector3(cos(ang), rng.randf_range(-0.3, 0.6), sin(ang)).normalized()
		var roll := rng.randf()
		var col := Color(0.96, 0.6, 0.12) if roll < 0.45 else (Color(0.35, 0.14, 0.04) if roll < 0.9 else Color(0.95, 0.92, 0.85))
		w.push_tint(col.darkened(rng.randf() * 0.25))
		w.rod("organic", p + d * float(rad[si]) * 0.9, p + d * (float(rad[si]) + ln), 0.012, 3, true, 0.002)
		w.pop_tint()
	for i in 40:
		var si := rng.randi_range(0, 8)
		var ang := rng.randf() * TAU
		var p: Vector3 = pts[si] + Vector3(cos(ang), 0, sin(ang)) * float(rad[si]) * 0.97
		w.push_tint(Color(0.92, 0.55, 0.1) if i % 2 else Color(0.3, 0.12, 0.04))
		w.sphere("organic", p, Vector3(0.03, 0.025, 0.03), 3, 5)
		w.pop_tint()
	var head: Vector3 = pts[8]
	w.push_tint(body_c.lightened(0.05))
	w.push(Transform3D(Basis.IDENTITY, head))
	w.lathe("organic", [Vector2(0.19, 0.0), Vector2(0.21, 0.04), Vector2(0.13, 0.08)], 16, true)
	w.pop()
	w.pop_tint()
	w.push_tint(Color(0.15, 0.04, 0.03))
	w.disc("organic", head + Vector3(0, 0.068, 0), 0.1, 10, true)
	w.pop_tint()
	w.push_tint(Color(0.9, 0.85, 0.7))
	for i in 10:
		var ang := TAU * i / 10.0
		w.tri("chitin", head + Vector3(cos(ang) * 0.105, 0.07, sin(ang) * 0.105), head + Vector3(cos(ang + 0.3) * 0.105, 0.07, sin(ang + 0.3) * 0.105), head + Vector3(cos(ang + 0.15) * 0.05, 0.11, sin(ang + 0.15) * 0.05))
	w.pop_tint()
	parts.append(_part("Stalk1", w, root))
	var ch := _pk(head)
	ch.push_tint(Color(0.8, 0.9, 0.3))
	ch.sphere("laser", head + Vector3(0, 0.1, 0), Vector3.ONE * 0.12, 6, 13)
	ch.pop_tint()
	parts.append(_part("Charge", ch, head, "", true))
	return {"idle_style": 0, "visibility_end": 120.0, "parts": parts, "detail_extras": [Kit.fine(f, "VERS", 35.0)]}


# =====================================================================================================
# YODA (M4_00 Being, id 37, the hermit): the sprite's levitating monk (1.46 x 1.48 m): crossed legs on a worn
# cushion, a pot belly under a white bib with the blue disc, round arms resting on the knees, the pointed onion
# head with closed eyes, ochre skin; sparkles of light floating round him (Glow), a faint aura.
static func yoda(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	# NPC pass 3 (2026-10-11), after the close frame (1.44 x 1.49 m): a fat golden monk sitting cross-legged, his legs
	# wrapped in worn brown cloth (1.4 m across, to 0.48 m), the bare feet showing in the middle; heavy arms down the
	# sides to the hands on the knees; a tan apron with blue straps over the shoulders and a big blue disc; a pale
	# stole spread out flat behind the shoulders like short wings; the onion-pointed head with small pointed ears,
	# heavy lids, a double chin; a cloud of specks (dust and sparks) round him. Detail: cloth folds and patches,
	# stitching, skin creases, a frayed apron edge.
	var skin := Color(0.88, 0.55, 0.12)
	var cloth := Color(0.38, 0.24, 0.13)
	var f := Kit.kit()
	var parts := []
	var bc := Vector3(0, 0.45, 0)
	var b := _pk(bc)
	# the wrapped crossed legs: a wide rounded lump of brown cloth with folds and pale worn highlights
	b.push_tint(cloth)
	b.sphere("cloth", Vector3(0, 0.2, 0.02), Vector3(0.68, 0.2, 0.42), 10, 24)
	for xs in [-1.0, 1.0]:
		b.tube("cloth", [Vector3(xs * 0.05, 0.26, 0.05), Vector3(xs * 0.5, 0.26, -0.08), Vector3(xs * 0.4, 0.22, -0.3), Vector3(-xs * 0.12, 0.2, -0.33)], [0.15, 0.14, 0.12, 0.09], 14, true)
	b.pop_tint()
	b.push_tint(cloth.lerp(Color(0.85, 0.75, 0.6), 0.5))
	for i in 10:
		var xs := -1.0 if i % 2 else 1.0
		var x := xs * rng.randf_range(0.15, 0.55)
		b.tube("cloth", [Vector3(x, 0.38, -0.2), Vector3(x + xs * 0.06, 0.3, -0.38), Vector3(x + xs * 0.1, 0.18, -0.42)], [0.008, 0.01, 0.006], 4, false)
	b.pop_tint()
	b.push_tint(cloth.darkened(0.35))
	b.box("cloth", Vector3(0.32, 0.3, -0.39), Vector3(0.12, 0.08, 0.02), 0.01)   # a patch
	b.pop_tint()
	b.push_tint(skin.darkened(0.1))
	for xs in [-1.0, 1.0]:
		b.sphere("skin", Vector3(-xs * 0.12, 0.08, -0.4), Vector3(0.1, 0.055, 0.07), 6, 12)   # the feet
	b.pop_tint()
	# body: the fat belly and chest
	b.push_tint(skin)
	b.sphere("skin", Vector3(0, 0.62, 0.0), Vector3(0.38, 0.38, 0.3), 15, 22)
	b.sphere("skin", Vector3(0, 0.86, 0.02), Vector3(0.4, 0.14, 0.26), 8, 18)   # shoulders
	b.pop_tint()
	# the tan apron with the blue disc, blue straps over the shoulders
	b.push_tint(Color(0.82, 0.68, 0.46))
	b.push(PropKit.plane_xf(Vector3(0, 0.66, -0.3), Vector3.RIGHT, Vector3(0, 0.1, -1).normalized()))
	b.poly("cloth", [Vector3(-0.2, 0.28, 0.02), Vector3(-0.27, 0.05, 0.02), Vector3(-0.29, -0.22, 0.02), Vector3(0.0, -0.3, 0.02), Vector3(0.29, -0.22, 0.02), Vector3(0.27, 0.05, 0.02), Vector3(0.2, 0.28, 0.02)])
	b.pop_tint()
	b.push_tint(Color(0.1, 0.2, 0.85))
	PropKit.ring(b, "cloth", 0.0, -0.06, 0.0, 0.14, 0.028, 18)
	b.pop_tint()
	b.push_tint(Color(0.55, 0.45, 0.3))
	for i in 9:
		b.box("cloth", Vector3(-0.24 + i * 0.06, -0.255 + absf(i - 4) * 0.008, 0.024), Vector3(0.012, 0.02, 0.004))
	b.pop_tint()
	b.pop()
	b.push_tint(Color(0.1, 0.18, 0.8))
	for xs in [-1.0, 1.0]:
		b.tube("cloth", [Vector3(xs * 0.14, 1.0, -0.02), Vector3(xs * 0.2, 0.97, -0.24), Vector3(xs * 0.3, 0.72, -0.33), Vector3(xs * 0.32, 0.44, -0.3)], [0.035, 0.035, 0.035, 0.035], 6, true)
	b.pop_tint()
	# the pale stole spread flat behind the shoulders
	b.push_tint(Color(0.93, 0.9, 0.84))
	for xs in [-1.0, 1.0]:
		b.push(Transform3D(Basis(Vector3.BACK, xs * 0.06), Vector3(xs * 0.4, 0.92, 0.02)))
		b.box("cloth", Vector3(xs * 0.02, 0, 0), Vector3(0.36, 0.06, 0.2), 0.025)
		b.box("cloth", Vector3(xs * 0.08, -0.04, 0.0), Vector3(0.2, 0.05, 0.2), 0.02)
		b.pop()
	b.pop_tint()
	parts.append(_part("Body", b, bc))
	# head: the onion point, heavy lids, small pointed ears, a double chin
	var hp := Vector3(0, 1.0, -0.02)
	var h := _pk(hp)
	h.push_tint(skin)
	h.push(Transform3D(Basis.IDENTITY, hp))
	h.lathe("skin", [Vector2(0.0, -0.02), Vector2(0.17, 0.03), Vector2(0.2, 0.15), Vector2(0.15, 0.25), Vector2(0.06, 0.34), Vector2(0.0, 0.38)], 20, true)
	h.pop()
	h.pop_tint()
	_head(h, hp + Vector3(0, 0.14, -0.02), 0.19, skin, Color(0, 0, 0), true)
	h.push_tint(skin.darkened(0.08))
	h.sphere("skin", hp + Vector3(0, 0.0, -0.14), Vector3(0.13, 0.05, 0.08), 6, 12)   # double chin
	h.pop_tint()
	for xs in [-1.0, 1.0]:
		h.push_tint(skin.darkened(0.05))
		h.tube("skin", [hp + Vector3(xs * 0.16, 0.16, 0.0), hp + Vector3(xs * 0.23, 0.2, 0.02), hp + Vector3(xs * 0.28, 0.26, 0.03)], [0.045, 0.025, 0.004], 7, false)
		h.pop_tint()
	parts.append(_part("Head", h, hp))
	# heavy arms down the sides to the hands on the knees
	for xs in [-1.0, 1.0]:
		var sh := Vector3(xs * 0.36, 0.86, 0.0)
		var a := _pk(sh)
		a.push_tint(skin)
		a.tube("skin", [sh, sh + Vector3(xs * 0.14, -0.2, -0.04), sh + Vector3(xs * 0.24, -0.4, -0.12)], [0.11, 0.1, 0.085], 12, true)
		a.sphere("skin", sh + Vector3(xs * 0.27, -0.44, -0.15), Vector3(0.08, 0.055, 0.08), 6, 12)
		a.pop_tint()
		a.push_tint(skin.darkened(0.25))
		a.tube("skin", [sh + Vector3(xs * 0.1, -0.16, -0.12), sh + Vector3(xs * 0.14, -0.18, -0.11)], [0.006, 0.006], 4, false)
		a.pop_tint()
		parts.append(_part("ArmL" if xs < 0 else "ArmR", a, sh))
	# specks (Glow: pale sparks; dark dust motes) and the aura (Charge during the wind-up)
	var g := _pk(bc)
	for i in 34:
		var ang := rng.randf() * TAU
		var r := rng.randf_range(0.3, 0.75)
		var p := Vector3(cos(ang) * r, rng.randf_range(0.75, 1.45), sin(ang) * r * 0.6)
		var dark := i % 3 == 0
		g.push_tint(Color(0.3, 0.16, 0.06) if dark else Color(1.0, 0.92, 0.75))
		g.sphere("plastic" if dark else "glow", p, Vector3.ONE * rng.randf_range(0.008, 0.016), 3, 6)
		g.pop_tint()
	parts.append(_part("Glow", g, bc, "", true))
	var ch := _pk(bc)
	ch.push_tint(Color(1.0, 0.8, 0.4))
	ch.sphere("laser", bc + Vector3(0, 0.3, 0), Vector3(0.8, 0.9, 0.6), 10, 20)
	ch.pop_tint()
	parts.append(_part("Charge", ch, bc, "", true))
	return {"idle_style": 1, "visibility_end": 120.0, "parts": parts, "detail_extras": [Kit.fine(f, "YODA", 40.0)]}


# ----------------------------------------------------------------------------------------- polygon Beings

## A rig part node (MeshInstance3D at `pivot`, the kit drawing in model space) with an animation role.
static func _rig_part(p: MeshKit, file: String, name: String, pivot: Vector3, role: String, phase := 0.0) -> MeshInstance3D:
	var mi := Kit.mesh_node(p, file, name, 120.0, true, false)
	mi.position = pivot
	mi.set_meta("role", role)
	mi.set_meta("phase", phase)
	return mi


# =====================================================================================================
# ROBOT1 (M2_00 / M4_01 Beings id 38, M1_01's warden 641): the original's squat sentry: a skirted base wedge
# (0 .. 0.5 m, 1.25 m wide at the front), the body box (0.5 .. 0.81 m), the sensor head (to 1.0 m) and two
# green-tipped barrels pointing forward at 1.0 m: tracked skirts with road wheels, armour plates, the sensor
# head turning with its twin guns (role gun), a red eye band (glow), vents, hazard stripes, mud and rust.
static func robot1(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M2_00"
	# NPC model pass (2026-10-08): the original's livery (M2_00): an off-white body over near-black base sides, the
	# red striped sensor bar on blue posts with green barrel tips
	var armour := Kit.mpal(14, L, 0.45).lerp(Color(0.86, 0.88, 0.86), 0.7)
	var dark := Color(0.1, 0.11, 0.12)
	var f := Kit.kit()
	k.push_tint(Kit.DIRT)
	k.disc("grimy", Vector3(0, 0.004, 0), 0.6, 14, true)
	k.pop_tint()
	var rig := Node3D.new()
	rig.name = "Rig"
	# body part: (NPC pass 3, 2026-10-11) the original's wedge exactly: a white top, near-black front / back faces
	# sloping in to the narrow bottom, dark teal side faces (the keel seen from the side); no tracks: skid rails
	# and hover pads along the bottom edge, seams, rivets, a hatch, worn edges
	var b := _pk(Vector3.ZERO)
	var bt := [Vector3(-0.5, 0.0, -0.1), Vector3(0.5, 0.0, -0.1), Vector3(0.5, 0.0, 0.3), Vector3(-0.5, 0.0, 0.3)]
	var tp := [Vector3(-0.625, 0.438, -0.188), Vector3(0.625, 0.438, -0.188), Vector3(0.438, 0.5, 0.438), Vector3(-0.438, 0.5, 0.438)]
	var bcn := Vector3(0, 0.25, 0.1)
	var side_c := Color(0.06, 0.3, 0.27)
	b.push_tint(dark)
	b.tri_out("hull", bt[0], bt[1], tp[1], bcn)
	b.tri_out("hull", bt[0], tp[1], tp[0], bcn)
	b.tri_out("hull", bt[2], bt[3], tp[3], bcn)
	b.tri_out("hull", bt[2], tp[3], tp[2], bcn)
	b.tri_out("hull", bt[0], bt[2], bt[1], bcn)
	b.tri_out("hull", bt[0], bt[3], bt[2], bcn)
	b.pop_tint()
	b.push_tint(side_c)
	b.tri_out("hull", bt[1], bt[2], tp[2], bcn)
	b.tri_out("hull", bt[1], tp[2], tp[1], bcn)
	b.tri_out("hull", bt[3], bt[0], tp[0], bcn)
	b.tri_out("hull", bt[3], tp[0], tp[3], bcn)
	b.pop_tint()
	# worn pale edges along the top rim, rivet rows down the front corners, a hatch on the front face
	b.push_tint(armour.darkened(0.25))
	for i in 4:
		b.rod("steel", tp[i] + Vector3(0, -0.006, 0), tp[(i + 1) % 4] + Vector3(0, -0.006, 0), 0.012, 4)
	b.pop_tint()
	for xs in [-1.0, 1.0]:
		var c0: Vector3 = bt[0] if xs < 0 else bt[1]
		var c1: Vector3 = tp[0] if xs < 0 else tp[1]
		K.rivets(b, c0.lerp(c1, 0.1) + Vector3(-xs * 0.05, 0, -0.01), c0.lerp(c1, 0.9) + Vector3(-xs * 0.05, 0, -0.01), 5, 0.014, Color(0.25, 0.25, 0.25))
		# skid rails and hover pads along the bottom
		b.push_tint(Kit.GUNMETAL)
		b.box("steel", Vector3(xs * 0.42, 0.03, 0.1), Vector3(0.06, 0.05, 0.46), 0.01)
		b.pop_tint()
		b.push_tint(EMIT)
		b.cyl("glow_soft", Vector3(xs * 0.42, 0.003, 0.1), 0.035, 0.035, 0.006, 8)
		b.pop_tint()
	b.push(PropKit.plane_xf(Vector3(0, 0.24, -0.15), Vector3.RIGHT, Vector3(0, -0.2, -1).normalized()))
	b.push_tint(Color(0.16, 0.17, 0.18))
	b.box("hull", Vector3(0.3, 0.05, 0.004), Vector3(0.22, 0.16, 0.008), 0.004)
	b.pop_tint()
	b.pop()
	# (NPC fix 2026-10-09) the original's low box: white top over the black sides, nothing on it but the posts
	var top := [Vector3(-0.625, 0.438, -0.188), Vector3(0.625, 0.438, -0.188), Vector3(0.438, 0.5, 0.438), Vector3(-0.438, 0.5, 0.438)]
	var lift := Vector3(0, 0.006, 0)
	b.push_tint(armour)
	b.tri_out("hull", top[0] + lift, top[1] + lift, top[2] + lift, Vector3(0, 0.2, 0.1))
	b.tri_out("hull", top[0] + lift, top[2] + lift, top[3] + lift, Vector3(0, 0.2, 0.1))
	b.pop_tint()
	b.push(PropKit.plane_xf(Vector3(0, 0.26, -0.155), Vector3.RIGHT, Vector3(0, -0.2, -1).normalized()))
	PropKit.grille(b, 0.0, 0.0, 0.5, 0.1, 0.0)
	PropKit.stripes(b, -0.45, 0.1, 0.9, 0.05, 0.003)
	b.pop()
	rig.add_child(_rig_part(b, "robot1_body.res", "Body", Vector3.ZERO, "body"))
	# head + barrels (gun)
	var hp := Vector3(0, 0.81, 0.15)
	var h := _pk(hp)
	# (NPC fix 2026-10-09) the original's sensor bar on bare blue posts over the box (open gap under it): a dark
	# bar carrying the red stripes (Eye), teal cone caps at its ends
	h.push_tint(Color(0.3, 0.04, 0.03))
	h.box("hull", Vector3(0, 0.92, -0.07), Vector3(0.56, 0.17, 0.11), 0.01)
	h.pop_tint()
	# (pass 3) the original's teal end fairings: flat triangles sloping from the post tops up to the bar ends
	h.push_tint(Color(0.12, 0.62, 0.55))
	for xs in [-1.0, 1.0]:
		var pa := Vector3(xs * 0.335, 0.86, -0.1)
		var pb := Vector3(xs * 0.28, 1.0, -0.12)
		var pc := Vector3(xs * 0.28, 0.84, -0.02)
		var pd := Vector3(xs * 0.28, 0.84, -0.13)
		K.slab(h, "hull", [pa, pb, pc] if xs > 0 else [pa, pc, pb], 0.02)
		K.slab(h, "hull", [pa, pd, pb] if xs > 0 else [pa, pb, pd], 0.02)
	h.pop_tint()
	K.rivets(h, Vector3(-0.26, 1.005, -0.07), Vector3(0.26, 1.005, -0.07), 8, 0.012, Color(0.3, 0.1, 0.08))
	h.push_tint(Color(0.18, 0.34, 1.0))
	for xs in [-1.0, 1.0]:
		h.rod("paint", Vector3(xs * 0.34, 0.47, -0.12), Vector3(xs * 0.33, 0.9, -0.1), 0.022, 6)
	h.pop_tint()
	for xs in [-1.0, 1.0]:
		h.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(xs * 0.312, 1.0, -0.1)))
		h.push_tint(dark)
		h.cyl("steel", Vector3.ZERO, 0.035, 0.03, 0.4, 10)
		h.pop_tint()
		h.push_tint(Color(0.3, 1.0, 0.35))
		h.disc("glow", Vector3(0, 0.401, 0), 0.02, 8, true)
		h.pop_tint()
		h.pop()
	rig.add_child(_rig_part(h, "robot1_head.res", "Head", hp, "gun"))
	var g := _pk(hp)
	g.push_tint(Color(0.08, 0.02, 0.02))
	g.box("hull", Vector3(0, 0.92, -0.132), Vector3(0.56, 0.15, 0.012))
	g.pop_tint()
	g.push_tint(Color(1.0, 0.12, 0.08))
	for i in 3:
		g.box("glow", Vector3(0, 0.87 + i * 0.05, -0.14), Vector3(0.52, 0.026, 0.01))
	g.pop_tint()
	var gmi := _rig_part(g, "robot1_eye.res", "Eye", hp, "glow")
	rig.get_child(1).add_child(gmi)
	gmi.position = Vector3.ZERO
	f.push(PropKit.plane_xf(Vector3(0.0, 0.25, 0.3), Vector3.LEFT, Vector3(0, 0.1, 1).normalized()))
	PropKit.digits(f, "38", 0.0, 0.05, 0.08, PropKit.STENCIL, 0.003)
	Kit.weather(f, rng, 0.8, 0.4, dark, 0.004, 0.8)
	f.pop()
	return {"visibility_end": 120.0, "metas": {"being": true, "anim_scale": 1.0}, "detail_extras": [rig, Kit.fine(f, "ROBOT1", 40.0)]}


# =====================================================================================================
# ROBOT2 (M2_00 / M4_01 Beings, id 39): the original's hovering tent drone: a point at the bottom, a skirt out
# to 1.62 x 1.5 m at 0.31 m, the roof to a ridge at 1.19 m and a gun forward along the ridge to z -0.94: an
# armoured hover drone: plated skirt with an amber hover emitter under the point, roof armour with vents, the
# ridge gun (role gun), red sensor slits (glow), antenna, scorches.
static func robot2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M2_00"
	# NPC model pass (2026-10-08): the original's M2_00 teal kept saturated, its red striped front roof face and the
	# blue bar along the ridge
	var armour := Kit.mpal(9, L, 0.45).lerp(Color(0.38, 0.4, 0.4), 0.15)
	var light_c := Kit.mpal(10, L, 0.45).lerp(Color(0.45, 0.46, 0.45), 0.15)
	var f := Kit.kit()
	k.push_tint(Kit.DIRT)
	k.disc("grimy", Vector3(0, -0.03, 0), 0.5, 14, true)
	k.pop_tint()
	var rig := Node3D.new()
	rig.name = "Rig"
	var b := _pk(Vector3.ZERO)
	var ctr := Vector3(0, 0.5, 0)
	var sk := [Vector3(0.812, 0.312, -0.75), Vector3(0.812, 0.312, 0.75), Vector3(-0.812, 0.312, 0.75), Vector3(-0.812, 0.312, -0.75)]
	var rf := [Vector3(0.375, 0.5, -0.625), Vector3(0.375, 0.5, 0.625), Vector3(-0.375, 0.5, 0.625), Vector3(-0.375, 0.5, -0.625)]
	b.push_tint(armour.darkened(0.15))
	for i in 4:
		b.tri_out("hull", Vector3(0, 0.0, 0), sk[i], sk[(i + 1) % 4], ctr)
	b.pop_tint()
	b.push_tint(light_c)
	for i in 4:
		var j := (i + 1) % 4
		b.tri_out("hull", sk[i], sk[j], rf[j], ctr)
		b.tri_out("hull", sk[i], rf[j], rf[i], ctr)
	b.pop_tint()
	b.push_tint(armour)
	var r0 := Vector3(0, 1.188, -0.312)
	var r1 := Vector3(0, 1.188, 0.312)
	b.tri_out("hull", rf[0], rf[1], r1, ctr)
	b.tri_out("hull", rf[0], r1, r0, ctr)
	b.tri_out("hull", rf[2], rf[3], r0, ctr)
	b.tri_out("hull", rf[2], r0, r1, ctr)
	b.tri_out("hull", rf[3], rf[0], r0, ctr)
	b.tri_out("hull", rf[1], rf[2], r1, ctr)
	b.pop_tint()
	# red stripes over the front roof face (rf[3] - rf[0] - ridge r0), black between
	var fn: Vector3 = (rf[0] - r0).cross(rf[3] - r0).normalized()
	if fn.z > 0.0:
		fn = -fn
	for i in 4:
		var t0 := 0.1 + i * 0.2
		var t1 := t0 + 0.12
		var a0: Vector3 = rf[3].lerp(r0, t0) + fn * 0.006
		var a1: Vector3 = rf[0].lerp(r0, t0) + fn * 0.006
		var c1: Vector3 = rf[0].lerp(r0, t1) + fn * 0.006
		var c0: Vector3 = rf[3].lerp(r0, t1) + fn * 0.006
		b.push_tint(Color(0.85, 0.08, 0.05))
		b.tri_out("paint", a0, a1, c1, ctr)
		b.tri_out("paint", a0, c1, c0, ctr)
		b.pop_tint()
	b.push_tint(Color(0.12, 0.2, 0.85))
	b.rod("paint", r0 + Vector3(0, 0.03, 0.02), r1 + Vector3(0, 0.03, 0), 0.02, 6)
	b.pop_tint()
	Formec._emitter(b, Vector3(0, 0.04, 0), 0.12, EMIT, Kit.GUNMETAL)
	# (pass 3) rivets along the skirt and roof edges, a seam band round the skirt
	for i in 4:
		var j := (i + 1) % 4
		K.rivets(b, sk[i].lerp(sk[j], 0.05) + Vector3(0, 0.012, 0), sk[i].lerp(sk[j], 0.95) + Vector3(0, 0.012, 0), 9, 0.014, Color(0.2, 0.24, 0.24))
		K.rivets(b, rf[i].lerp(rf[j], 0.05) + Vector3(0, 0.01, 0), rf[i].lerp(rf[j], 0.95) + Vector3(0, 0.01, 0), 6, 0.012, Color(0.2, 0.24, 0.24))
	for xs in [-1.0, 1.0]:
		b.push(PropKit.plane_xf(Vector3(xs * 0.6, 0.42, 0), Vector3(0, 0, xs), Vector3(xs, 0.6, 0).normalized()))
		PropKit.grille(b, 0.0, 0.0, 0.6, 0.08, 0.0)
		b.pop()
	b.push_tint(Kit.GUNMETAL)
	b.rod("steel", Vector3(0.1, 1.15, 0.25), Vector3(0.14, 1.45, 0.3), 0.006, 4)
	b.pop_tint()
	rig.add_child(_rig_part(b, "robot2_body.res", "Body", Vector3.ZERO, "body"))
	var gp := Vector3(0, 1.19, -0.3)
	var g := _pk(gp)
	g.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 1.19, -0.3)))
	# (NPC pass 3) the original's blue bar out along the ridge: a slim blue barrel, dark clamps and muzzle
	g.push_tint(Color(0.12, 0.2, 0.85))
	g.cyl("paint", Vector3.ZERO, 0.03, 0.026, 0.64, 10)
	g.pop_tint()
	g.push_tint(Kit.GUNMETAL.darkened(0.2))
	for ci in 3:
		g.cyl("steel", Vector3(0, 0.05 + ci * 0.2, 0), 0.038, 0.038, 0.03, 10)
	g.cyl("steel", Vector3(0, 0.6, 0), 0.034, 0.034, 0.05, 10)
	g.pop_tint()
	g.push_tint(Color(1.0, 0.3, 0.15))
	g.disc("glow", Vector3(0, 0.641, 0), 0.025, 8, true)
	g.pop_tint()
	g.pop()
	rig.add_child(_rig_part(g, "robot2_gun.res", "Gun", gp, "gun"))
	var e := _pk(Vector3.ZERO)
	e.push_tint(Color(1.0, 0.12, 0.08))
	for xs in [-1.0, 1.0]:
		e.box("glow", Vector3(xs * 0.07, 0.85, -0.475), Vector3(0.08, 0.022, 0.01))
	e.pop_tint()
	rig.add_child(_rig_part(e, "robot2_eyes.res", "Eyes", Vector3.ZERO, "glow"))
	var hv := _pk(Vector3(0, 0.0, 0))
	hv.push_tint(EMIT)
	hv.disc("formec_hover", Vector3(0, -0.01, 0), 0.2, 12, false)
	hv.pop_tint()
	rig.add_child(_rig_part(hv, "robot2_hover.res", "Hover", Vector3.ZERO, "hover"))
	f.push(PropKit.plane_xf(Vector3(0, 0.85, -0.42), Vector3.RIGHT, Vector3(0, 0.55, -1).normalized()))
	PropKit.scorch(f, 0.2, -0.05, 0.08, rng, Kit.SOOT, 0.002)
	PropKit.digits(f, "39", -0.2, -0.05, 0.06, PropKit.STENCIL, 0.003)
	f.pop()
	return {"visibility_end": 120.0, "metas": {"being": true, "anim_scale": 1.0}, "detail_extras": [rig, Kit.fine(f, "ROBOT2", 40.0)]}


# =====================================================================================================
# TOUREL02 (M1_00 Beings, id 43: gun turrets, 0.62 m up on their posts): the original's tapered housing (0.62 m
# square at 0.19 m to a 0.25 m ridge at 0.81 m) with the red sensor face to the front and two side rails (x
# +-0.5): a turret on a mounting plate with side rails: armoured housing (turns: role gun) with a red sensor
# lens and a twin barrel under it, cooling fins, a mast plate below, cables, soot from the muzzles.
static func tourel02(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M1_00"
	var armour := Kit.mpal(9, L, 0.45).lerp(Color(0.38, 0.36, 0.4), 0.45)
	var f := Kit.kit()
	# mounting plate and the side rails (the original's lines), a post down to the ground (0.62 m)
	k.push_tint(Kit.GUNMETAL)
	k.box("grimy", Vector3(0, 0.17, 0), Vector3(1.0, 0.04, 0.9), 0.01)
	k.cyl("grime_steel", Vector3(0, -0.625, 0), 0.12, 0.1, 0.8, 10)
	k.pop_tint()
	k.push_tint(Color(0.18, 0.34, 1.0))
	for xs in [-1.0, 1.0]:
		k.box("paint", Vector3(xs * 0.5, 0.2, 0), Vector3(0.05, 0.05, 0.88), 0.01)
	k.pop_tint()
	var rig := Node3D.new()
	rig.name = "Rig"
	var hp := Vector3(0, 0.19, 0)
	var h := _pk(hp)
	# (NPC fix 2026-10-09) the original's livery per face: the bright red front face, teal sides and back
	var hb := [Vector3(-0.312, 0.19, -0.312), Vector3(0.312, 0.19, -0.312), Vector3(0.312, 0.19, 0.312), Vector3(-0.312, 0.19, 0.312)]
	var ht := [Vector3(-0.125, 0.81, -0.02), Vector3(0.125, 0.81, -0.02), Vector3(0.125, 0.81, 0.02), Vector3(-0.125, 0.81, 0.02)]
	var hc := Vector3(0, 0.4, 0)
	var face_cols := [Color(1.0, 0.16, 0.1), Color(0.1, 0.5, 0.42), Color(0.16, 0.66, 0.58), Color(0.1, 0.5, 0.42)]
	for i in 4:
		var j := (i + 1) % 4
		h.push_tint(face_cols[i])
		h.tri_out("hull", hb[i], hb[j], ht[j], hc)
		h.tri_out("hull", hb[i], ht[j], ht[i], hc)
		h.pop_tint()
	h.push_tint(armour.darkened(0.3))
	h.tri_out("hull", hb[0], hb[1], hb[2], hc)
	h.tri_out("hull", hb[0], hb[2], hb[3], hc)
	h.tri_out("hull", ht[0], ht[1], ht[2], hc)
	h.tri_out("hull", ht[0], ht[2], ht[3], hc)
	h.pop_tint()
	h.push_tint(Color(0.85, 0.1, 0.08))
	h.push(PropKit.plane_xf(Vector3(0, 0.5, -0.17), Vector3.RIGHT, Vector3(0, 0.45, -1).normalized()))
	h.sphere("glow", Vector3(0, 0.03, 0.02), Vector3(0.07, 0.07, 0.03), 4, 10)
	h.pop()
	h.pop_tint()
	for xs in [-1.0, 1.0]:
		h.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(xs * 0.08, 0.3, -0.25)))
		h.push_tint(Kit.GUNMETAL.darkened(0.25))
		h.cyl("steel", Vector3.ZERO, 0.03, 0.025, 0.3, 8)
		h.pop_tint()
		h.pop()
		h.push(PropKit.plane_xf(Vector3(xs * 0.22, 0.45, 0.0), Vector3(0, 0, xs), Vector3(xs, 0.33, 0).normalized()))
		PropKit.fins(h, 0.0, 0.0, 0.35, 0.18, 6, 0.03)
		h.pop()
	# (NPC pass 3) rivets down the housing's edges and round its base, a seam band, a worn top cap
	for i in 4:
		K.rivets(h, hb[i].lerp(ht[i], 0.08), hb[i].lerp(ht[i], 0.9), 6, 0.012, Color(0.22, 0.22, 0.22))
		K.rivets(h, hb[i].lerp(hb[(i + 1) % 4], 0.1) + Vector3(0, 0.015, 0), hb[i].lerp(hb[(i + 1) % 4], 0.9) + Vector3(0, 0.015, 0), 5, 0.012, Color(0.22, 0.22, 0.22))
	h.push_tint(Color(0.12, 0.12, 0.12))
	for i in 4:
		var j := (i + 1) % 4
		var m0: Vector3 = hb[i].lerp(ht[i], 0.55)
		var m1: Vector3 = hb[j].lerp(ht[j], 0.55)
		h.rod("steel", m0, m1, 0.007, 4)
	h.pop_tint()
	rig.add_child(_rig_part(h, "tourel02_head.res", "Head", hp, "gun"))
	var g := _pk(hp)
	g.push_tint(Color(1.0, 0.3, 0.15))
	for xs in [-1.0, 1.0]:
		g.sphere("glow_soft", Vector3(xs * 0.08, 0.3, -0.56), Vector3.ONE * 0.02, 3, 6)
	g.pop_tint()
	var gmi := _rig_part(g, "tourel02_muzzle.res", "Muzzle", Vector3.ZERO, "glow")
	rig.get_child(0).add_child(gmi)
	Kit.cable(f, Vector3(0.1, 0.17, 0.4), Vector3(0.05, -0.6, 0.12), 0.012, 0.05)
	f.push(PropKit.plane_xf(Vector3(0, 0.45, 0.17), Vector3.LEFT, Vector3(0, 0.45, 1).normalized()))
	PropKit.digits(f, "43", 0.0, 0.0, 0.07, PropKit.STENCIL, 0.003)
	PropKit.scorch(f, 0.0, -0.1, 0.1, rng, Kit.SOOT, 0.002)
	f.pop()
	return {"visibility_end": 120.0, "metas": {"being": true, "anim_scale": 0.6, "death_axis": Vector3.RIGHT, "death_angle": 0.5},
		"detail_extras": [rig, Kit.fine(f, "TOUREL02", 40.0)]}
