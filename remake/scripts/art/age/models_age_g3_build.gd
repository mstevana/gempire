extends RefCounted
## AGE art group 3: buildings, structures and props placed in the levels (GARNIS, GARRAGE, GOD01, MAIPAR, MAGNET,
## MIRADOR, MEDIBL00, PANADMI, PASSVERT / PASSVE01, GRILLE01 / GRILLE02, GUIDE, LAZFIX, LOSANGE, MONTAGNE).
## The original polygons are kept as thick weathered slabs (age_g3_arch.gd `faces()`: exact shape, footprint
## and proportions), then each model gets its own fittings. Planet 1 (Shade, the city) is a mauve-grey,
## soot-stained concrete and steel city; planet 4's rocks are sun-bleached tan sandstone.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const K := preload("res://scripts/art/age/age_g3_kit.gd")
const A := preload("res://scripts/art/age/age_g3_arch.gd")
const B := preload("res://scripts/art/age/age_g3_build.gd")

const MODELS := {
	"GARNIS": "garnis",
	"GARRAGE": "garrage",
	"GOD01": "god01",
	"MAIPAR": "maipar",
	"MAGNET": "magnet",
	"MIRADOR": "mirador",
	"MEDIBL00": "medibl00",
	"PANADMI": "panadmi",
	"PASSVERT": "passvert",
	"PASSVE01": "passve01",
	"GRILLE01": "grille01",
	"GRILLE02": "grille02",
	"GUIDE": "guide",
	"LAZFIX": "lazfix",
	"LOSANGE": "losange",
	"MONTAGNE": "montagne",
}

## Planet 1 concrete / paint: the original's mauve ramp, weathered.
static func cc(i: int) -> Color:
	return K.ac(i).lerp(Color(0.46, 0.44, 0.42), 0.45)


static func city_cols() -> Dictionary:
	return {9: ["grime_concrete", cc(9)], 10: ["grime_concrete", cc(10)], 11: ["grime_concrete", cc(11)],
		12: ["grime_concrete", cc(12)], 13: ["grime_concrete", cc(13)], 14: ["grime_concrete", cc(14)],
		15: ["grime_panel", Color(0.66, 0.65, 0.62)], 3: ["grime_panel", Color(0.2, 0.27, 0.42)],
		1: ["grime_panel", Color(0.5, 0.15, 0.11)], 8: ["grime_steel", Color(0.12, 0.12, 0.12)],
		-1: ["grime_concrete", Color(0.45, 0.43, 0.41)]}


## A fine-detail kit (small parts: Detail/Fine, no shadow, short range).
static func fine_kit() -> MeshKit:
	return MeshKit.new()


## Wall-space push for a face of `faces()` info (its frame).
static func on_face(k: MeshKit, fd: Dictionary) -> Rect2:
	k.push(fd.xf)
	return fd.rect


## A steel door in wall space (bottom centre at (x, y)), with frame, kick plate, keypad, lamp above.
static func door(k: MeshKit, f: MeshKit, rng: RandomNumberGenerator, x: float, y: float, w: float, h: float, col: Color) -> void:
	k.push_tint(Color(0.15, 0.15, 0.16))
	k.box("grime_steel", Vector3(x, y + h * 0.5, 0.0), Vector3(w + 0.24, h + 0.12, 0.1), 0.02)
	k.pop_tint()
	k.push_tint(col)
	k.box("grime_panel", Vector3(x - w * 0.25, y + h * 0.5 - 0.03, 0.04), Vector3(w * 0.5 - 0.02, h - 0.06, 0.06), 0.01)
	k.box("grime_panel", Vector3(x + w * 0.25, y + h * 0.5 - 0.03, 0.04), Vector3(w * 0.5 - 0.02, h - 0.06, 0.06), 0.01)
	k.pop_tint()
	k.push(Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.075)))
	K.hazard(k, x - w * 0.5 + 0.02, y + 0.02, w - 0.04, 0.18, 0.0)
	ArchKit.streaks(k, rng, "grime_panel", col, ArchKit.RUST, x - w * 0.4, x + w * 0.4, y + h - 0.1, h * 0.5, 3, 0.002)
	k.pop()
	ArchKit.keypad(f, x + w * 0.5 + 0.25, y + 1.2, 0.05)
	ArchKit.lamp(k, x, y + h + 0.25, 0.05, rng.randi_range(0, 1))


## A barred window in wall space (centre x, y): frame, dusty amber glass (lit inside or dark), bars, sill streaks.
static func window(k: MeshKit, rng: RandomNumberGenerator, x: float, y: float, w: float, h: float, lit := true) -> void:
	k.push_tint(Color(0.16, 0.16, 0.17))
	k.box("grime_steel", Vector3(x, y + h * 0.5 + 0.04, 0.03), Vector3(w + 0.12, 0.08, 0.08))
	k.box("grime_steel", Vector3(x, y - h * 0.5 - 0.05, 0.05), Vector3(w + 0.2, 0.06, 0.12))
	k.box("grime_steel", Vector3(x - w * 0.5 - 0.04, y, 0.03), Vector3(0.08, h, 0.08))
	k.box("grime_steel", Vector3(x + w * 0.5 + 0.04, y, 0.03), Vector3(0.08, h, 0.08))
	for i in 3:
		k.box("grime_steel", Vector3(x - w * 0.5 + w * (i + 1) / 4.0, y, 0.06), Vector3(0.025, h, 0.025))
	k.pop_tint()
	k.push_tint(Color(0.9, 0.65, 0.35) if lit else Color(0.2, 0.18, 0.15))
	k.quad("glow_soft" if lit else "grimy_glass", Vector3(x - w * 0.5, y - h * 0.5, 0.01), Vector3(x + w * 0.5, y - h * 0.5, 0.01), Vector3(x + w * 0.5, y + h * 0.5, 0.01), Vector3(x - w * 0.5, y + h * 0.5, 0.01))
	k.pop_tint()
	k.push_tint(Color(0.35, 0.3, 0.22))
	k.quad("grimy_glass", Vector3(x - w * 0.5, y - h * 0.5, 0.02), Vector3(x + w * 0.5, y - h * 0.5, 0.02), Vector3(x + w * 0.5, y + h * 0.5, 0.02), Vector3(x - w * 0.5, y + h * 0.5, 0.02))
	k.pop_tint()


## Roof kit at model-space centre c: vent stacks, an HVAC box, an antenna with a red light.
static func roof_kit(k: MeshKit, rng: RandomNumberGenerator, c: Vector3, sx: float, sz: float) -> void:
	ArchKit.vent_stack(k, c + Vector3(-sx * 0.3, 0, sz * 0.25), 0.12, 0.7)
	ArchKit.vent_stack(k, c + Vector3(sx * 0.2, 0, -sz * 0.3), 0.09, 0.5)
	Parts.hvac(k, c + Vector3(sx * 0.15, 0.3, sz * 0.15), Vector3(1.1, 0.6, 0.8), Color(0.45, 0.44, 0.42))
	Parts.antenna(k, c + Vector3(-sx * 0.35, 0, -sz * 0.3), 1.8)
	k.push_tint(Color(1.0, 0.15, 0.1))
	k.sphere("glow_blink", c + Vector3(-sx * 0.35, 1.85, -sz * 0.3), Vector3.ONE * 0.05, 3, 6)
	k.pop_tint()
	ArchKit.debris(k, rng, c, minf(sx, sz) * 0.4, 6)


# =====================================================================================================
# GARNIS (id 311, Shade): the garrison: battered side walls (7.5 m apart, footprint z -4.06 .. 2.44), a low front
# wall (2.19 m), above it a V-shaped gallery running front to back under a flat roof deck at 5 m, a blue steel
# fascia and a parapet band to 6.56 m. The original leaves the back open (never seen from behind there):
# the remake closes it. Remake: soot-stained mauve concrete, a steel door and barred windows in the front wall,
# the gallery's sloped ceiling with lit gun slits and a lamp line, conduits, patched fascia, a roof kit.
static func garnis(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var md := A.model("GARNIS")
	var f := fine_kit()
	var info := A.faces(k, md, rng, {"col": city_cols(), "t": 0.25, "trim": Color(0.3, 0.29, 0.3), "fine": f})
	var con := cc(12)
	# the back the original leaves open: a battered back wall and the parapet's back
	k.push_tint(con.darkened(0.1))
	K.slab(k, "grime_concrete", [Vector3(-3.75, 0, -4.06), Vector3(3.75, 0, -4.06), Vector3(3.75, 5.0, -3.12), Vector3(-3.75, 5.0, -3.12)], 0.25)
	K.slab(k, "grime_concrete", [Vector3(-3.75, 5.0, -3.12), Vector3(3.75, 5.0, -3.12), Vector3(3.75, 6.56, -4.06), Vector3(-3.75, 6.56, -4.06)], 0.2)
	# the gallery's back wall (closes the V under the deck)
	K.slab(k, "grime_concrete", [Vector3(0, 2.19, -2.06), Vector3(-3.6, 4.95, -3.05), Vector3(3.6, 4.95, -3.05)], 0.2)
	k.pop_tint()
	# front wall (face 0): door + windows
	var fr: Dictionary = info[0]
	k.push(fr.xf)
	f.push(fr.xf)
	var r: Rect2 = fr.rect
	door(k, f, rng, 0.0, r.position.y, 1.5, 1.85, Color(0.33, 0.31, 0.3))
	for x in [-2.5, 2.5]:
		window(k, rng, x, r.position.y + 1.3, 1.0, 0.55, rng.randf() < 0.6)
	ArchKit.graffiti(k, rng, -1.4, r.position.y + 0.8, 0.9, 0.5, 0.02, 2)
	k.pop()
	f.pop()
	# gallery: lamp strip along the bottom line, gun slits in the sloped ceiling
	k.push_tint(Color(0.12, 0.12, 0.12))
	k.box("grime_steel", Vector3(0, 2.3, 0.2), Vector3(0.18, 0.12, 4.3))
	k.pop_tint()
	k.push_tint(Color(1.0, 0.75, 0.45))
	for z in [-1.5, -0.3, 0.9, 2.0]:
		k.box("glow_flicker" if z < 0.0 else "glow", Vector3(0, 2.38, z), Vector3(0.1, 0.03, 0.5))
	k.pop_tint()
	for s in [-1.0, 1.0]:
		for z in [-1.8, -0.6, 0.6]:
			# on the slope from (0, 2.19) to (3.75 s, 5): slit 60 % up
			var p := Vector3(s * 2.25, 3.88, z - 0.35)
			k.push_tint(Color(0.1, 0.1, 0.1))
			k.box("grime_steel", p, Vector3(0.7, 0.12, 0.35), 0.01)
			k.pop_tint()
			k.push_tint(Color(1.0, 0.5, 0.25))
			k.box("glow_soft", p + Vector3(0, -0.05, 0), Vector3(0.55, 0.03, 0.22))
			k.pop_tint()
		ArchKit.conduit(k, [Vector3(s * 0.4, 2.5, 2.3), Vector3(s * 0.4, 2.5, -1.9)], 0.04)
	# fascia (the blue band) rivets, the top band's stencils
	K.rivets(f, Vector3(-3.6, 5.1, 1.62), Vector3(3.6, 5.1, 1.62), 24, 0.03)
	K.rivets(f, Vector3(-3.6, 5.85, 2.38), Vector3(3.6, 5.85, 2.38), 24, 0.03)
	k.push(PropKit.plane_xf(Vector3(0, 6.25, 2.44), Vector3.RIGHT, Vector3.BACK))
	ArchKit.stencil_chevrons(k, -2.2, 0.0, 0.25, 4, 1.0, 0.01)
	ArchKit.stencil_chevrons(k, 2.2, 0.0, 0.25, 4, -1.0, 0.01)
	ArchKit.stencil_digits(k, "311", -0.4, -0.15, 0.32, 0.01)
	k.pop()
	# roof deck kit (deck at 5 m between z -3.12 and 1.5) and parapet lamps
	roof_kit(k, rng, Vector3(0, 5.0, -0.8), 6.0, 3.6)
	ArchKit.solar(k, Vector3(2.2, 5.0, -2.3), 1.4, 0.9, 0.4, 0.0)
	# side walls: lamps, cable bundles; dust at the base all round
	for s in [-1.0, 1.0]:
		k.push(PropKit.plane_xf(Vector3(s * 3.75, 0, -0.8), Vector3(0, 0, -s), Vector3(s, 0, 0)))
		ArchKit.lamp(k, 0.0, 3.2, 0.0, rng.randi_range(0, 2))
		ArchKit.hazard_sign(k, 1.6, 1.6, 0.4, 0.01)
		k.pop()
		ArchKit.cable_bundle(f, rng, Vector3(s * 3.82, 4.6, 1.0), Vector3(s * 3.82, 4.4, -2.6), 3, 0.35)
	ArchKit.debris(k, rng, Vector3(0, 0, 3.6), 2.5, 10, [[-1.0, 2.4, 1.0, 4.4]])
	for c in [Vector3(-3.6, 0, 2.6), Vector3(3.6, 0, 2.6), Vector3(3.9, 0, -4.0)]:
		K.dust(k, rng, c, 1.2)
	return {"visibility_end": 600.0, "fine": f, "fine_end": 70.0}


# =====================================================================================================
# GARRAGE (id 342): the vehicle shelter: a roof tray 6.25 x 12.5 m (underside 2.5 m, rim 3.12 m) on four splayed
# A-frame legs whose feet stand at x +-3.75. Remake: corrugated roof on a steel frame, purlins and failing strip
# lights under it, I-beam A-legs on concrete footings, an oil-stained floor pad with worn bay marks, barrels,
# a tyre, crates.
static func garrage(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var md := A.model("GARRAGE")
	var f := fine_kit()
	var cols := city_cols()
	cols[217] = ["grime_steel", Color(0.13, 0.12, 0.12)]
	var info := A.faces(k, md, rng, {"col": cols, "t": 0.08, "fine": f, "strut": 0.0, "dress": false, "skip": [5, 6, 7, 8, 9, 10, 11, 12]})
	# corrugated roof sheets on top (the tray's open top in the original)
	k.push_tint(Color(0.38, 0.36, 0.35))
	for i in 26:
		var x := -3.0 + i * 0.24
		k.box("grime_steel", Vector3(x, 3.1, 0), Vector3(0.12, 0.04, 12.4))
		k.box("grime_steel", Vector3(x + 0.12, 3.07, 0), Vector3(0.12, 0.02, 12.4))
	k.pop_tint()
	for i in 5:
		k.push(PropKit.plane_xf(Vector3(rng.randf_range(-2.5, 2.5), 3.135, rng.randf_range(-5.5, 5.5)), Vector3.RIGHT, Vector3.UP))
		PropKit.blotch(k, "matte", 0, 0, rng.randf_range(0.4, 1.0), rng, K.RUST, 0.0)
		k.pop()
	# frame under the roof: perimeter channel, purlins, strip lights (some flicker, one dead), cable tray
	k.push_tint(Color(0.22, 0.22, 0.23))
	for s in [-1.0, 1.0]:
		k.beam("grime_steel", Vector3(s * 2.45, 2.42, -6.2), Vector3(s * 2.45, 2.42, 6.2), 0.16, 0.14, 0.01)
	for i in 9:
		var z := -6.0 + i * 1.5
		k.beam("grime_steel", Vector3(-2.45, 2.4, z), Vector3(2.45, 2.4, z), 0.1, 0.12, 0.01)
	k.pop_tint()
	for i in 4:
		var z := -4.5 + i * 3.0
		var key := "glow" if i != 2 else "glow_flicker"
		k.push_tint(Color(0.2, 0.2, 0.2))
		k.box("grime_steel", Vector3(0, 2.33, z), Vector3(0.18, 0.08, 1.3), 0.01)
		k.pop_tint()
		k.push_tint(Color(0.9, 0.95, 1.0) if i != 3 else Color(0.15, 0.15, 0.15))
		k.box(key if i != 3 else "grimy_glass", Vector3(0, 2.285, z), Vector3(0.12, 0.02, 1.2))
		k.pop_tint()
	ArchKit.cable_tray(f, rng, Vector3(1.6, 2.32, -6.0), Vector3(1.6, 2.32, 6.0), 0.22)
	# A-frame legs: I-beams along the original's lines, gusset plates, concrete footings with base plates
	for zs in [-1.0, 1.0]:
		for xs in [-1.0, 1.0]:
			var foot := Vector3(xs * 3.75, 0.0, zs * 6.25)
			for top in [Vector3(xs * 3.12, 3.12, zs * 6.25), Vector3(xs * 2.5, 2.5, zs * 6.25)]:
				k.push_tint(Color(0.3, 0.29, 0.28))
				k.beam("grime_steel", foot + Vector3(0, 0.3, 0), top, 0.14, 0.12, 0.01, Vector3(0, 0, 1))
				k.pop_tint()
			k.push_tint(Color(0.3, 0.29, 0.28))
			k.beam("grime_steel", foot.lerp(Vector3(xs * 3.12, 3.12, zs * 6.25), 0.45), foot.lerp(Vector3(xs * 2.5, 2.5, zs * 6.25), 0.6), 0.08, 0.06, 0.005)
			k.pop_tint()
			k.push_tint(Color(0.48, 0.46, 0.43))
			k.box("grime_concrete", foot + Vector3(0, 0.15, 0), Vector3(0.6, 0.3, 0.6), 0.04)
			k.pop_tint()
			k.push_tint(Color(0.22, 0.2, 0.18))
			k.box("grime_steel", foot + Vector3(0, 0.32, 0), Vector3(0.4, 0.04, 0.4), 0.005)
			k.pop_tint()
			K.rivets(f, foot + Vector3(-0.15, 0.35, -0.15), foot + Vector3(0.15, 0.35, 0.15), 2, 0.04)
			k.push(PropKit.plane_xf(foot + Vector3(0, 0.3, zs * 0.3), Vector3(xs, 0, 0), Vector3(0, 0, zs)))
			PropKit.streak(k, 0.0, 0.0, 0.2, 0.28, K.RUST, 0.003, "matte")
			k.pop()
	# floor pad with oil stains and worn bay lines
	k.push_tint(Color(0.36, 0.35, 0.33))
	k.box("grime_concrete", Vector3(0, 0.02, 0), Vector3(5.6, 0.04, 12.0), 0.02)
	k.pop_tint()
	k.push(PropKit.plane_xf(Vector3(0, 0.042, 0), Vector3.RIGHT, Vector3.UP))
	for x in [-2.3, 2.3]:
		k.push_tint(PropKit.mute(Parts.HAZARD, 0.5))
		k.quad("matte", Vector3(x - 0.06, -5.6, 0), Vector3(x + 0.06, -5.6, 0), Vector3(x + 0.06, 5.6, 0), Vector3(x - 0.06, 5.6, 0))
		k.pop_tint()
	for i in 5:
		PropKit.blotch(k, "matte", rng.randf_range(-1.5, 1.5), rng.randf_range(-4.5, 4.5), rng.randf_range(0.4, 1.0), rng, PropKit.OIL, 0.002)
	k.pop()
	# clutter: barrels, a tyre, crates
	for p in [Vector3(-2.0, 0, -5.4), Vector3(-1.5, 0, -5.6), Vector3(-1.8, 0, -4.9)]:
		k.push_tint(Color(0.45, 0.2, 0.12) if rng.randf() < 0.5 else Color(0.25, 0.32, 0.25))
		k.cyl("grimy", p + Vector3(0, 0.04, 0), 0.28, 0.28, 0.85, 12)
		k.pop_tint()
		k.push_tint(Color(0.2, 0.2, 0.2))
		for y in [0.25, 0.65]:
			k.cyl("grimy", p + Vector3(0, y, 0), 0.29, 0.29, 0.03, 12, false)
		k.pop_tint()
	k.push_tint(Color(0.08, 0.08, 0.08))
	k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(1.6, 0.15, 4.8)))
	k.lathe("rubber", [Vector2(0.2, -0.12), Vector2(0.36, -0.12), Vector2(0.4, 0.0), Vector2(0.36, 0.12), Vector2(0.2, 0.12), Vector2(0.2, -0.12)], 14, false)
	k.pop()
	k.pop_tint()
	ArchKit.crate(k, rng, Vector3(2.0, 0, 4.0), Vector3(0.8, 0.6, 0.6), 0.3)
	ArchKit.crate(k, rng, Vector3(2.1, 0.6, 4.05), Vector3(0.6, 0.4, 0.5), -0.2)
	ArchKit.debris(k, rng, Vector3(0, 0, 0), 5.0, 14, [[-1.6, -6.0, 1.6, 6.0]])
	return {"visibility_end": 600.0, "fine": f, "fine_end": 70.0}


# =====================================================================================================
# GOD01 (id 302): the idol: two splayed three-sided legs (feet 1.25 m wide at x +-1.9 .. 3.1) meeting at 3.12 m and
# a flat yoke (arms) out to +-2.5 m at 3.75 m. Remake: a weathered cast-bronze idol: faceted legs on stone
# plinths, a hip boss and a masked face where they meet, the yoke as outstretched arms ending in open hands,
# verdigris and soot runs, offering bowls with candle glows, wax, scraps and spray marks at the feet.
static func god01(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var md := A.model("GOD01")
	var f := fine_kit()
	var bronze := [Color(0.3, 0.2, 0.12), Color(0.4, 0.27, 0.14), Color(0.5, 0.34, 0.17)]
	var cols := {5: ["grimy", bronze[0]], 6: ["grimy", bronze[1]], 7: ["grimy", bronze[2]]}
	var info := A.faces(k, md, rng, {"col": cols, "t": 0.12, "fine": f, "graffiti": false})
	# verdigris runs on every leg face
	for fi in info.size():
		var fd: Dictionary = info[fi]
		if fd.is_empty() or fd.kind == "line":
			continue
		var r: Rect2 = on_face(k, fd)
		for i in 3:
			PropKit.streak(k, rng.randf_range(r.position.x * 0.4, r.end.x * 0.4), r.end.y * 0.5, rng.randf_range(0.06, 0.15), r.size.y * rng.randf_range(0.3, 0.6), ArchKit.VERDIGRIS, 0.004, "matte")
		k.pop()
	# plinths under the feet
	for s in [-1.0, 1.0]:
		k.push_tint(Color(0.4, 0.38, 0.35))
		k.box("rock", Vector3(s * 2.5, 0.12, 0), Vector3(1.7, 0.24, 1.6), 0.05)
		k.box("rock", Vector3(s * 2.5, 0.29, 0), Vector3(1.5, 0.1, 1.4), 0.03)
		k.pop_tint()
	# hip boss and mask at the apex (0, 3.12)
	k.push_tint(bronze[1])
	k.sphere("grimy", Vector3(0, 3.1, 0), Vector3(0.42, 0.36, 0.3), 6, 10)
	k.pop_tint()
	k.push(Transform3D(Basis.IDENTITY, Vector3(0, 3.35, -0.18)))
	k.push_tint(bronze[2])
	k.sphere("grimy", Vector3(0, 0.0, 0), Vector3(0.3, 0.36, 0.14), 6, 10)
	k.pop_tint()
	k.push_tint(Color(0.05, 0.04, 0.03))
	for s in [-1.0, 1.0]:
		k.sphere("matte", Vector3(s * 0.11, 0.06, -0.12), Vector3(0.07, 0.035, 0.03), 3, 6)
	k.box("matte", Vector3(0, -0.15, -0.12), Vector3(0.14, 0.03, 0.03))
	k.pop_tint()
	k.push_tint(Color(0.35, 0.85, 0.75))
	for s in [-1.0, 1.0]:
		k.sphere("glow_soft", Vector3(s * 0.11, 0.06, -0.13), Vector3(0.025, 0.012, 0.01), 2, 6)
	k.pop_tint()
	k.pop()
	# yoke arms: tapered beams under the flat original yoke, open hands at the ends
	for s in [-1.0, 1.0]:
		k.push_tint(bronze[0])
		k.beam("grimy", Vector3(0, 3.3, 0), Vector3(s * 2.3, 3.7, 0), 0.22, 0.18, 0.03)
		k.pop_tint()
		k.push(Transform3D(Basis(Vector3.BACK, s * 0.25), Vector3(s * 2.45, 3.72, 0)))
		k.push_tint(bronze[1])
		k.box("grimy", Vector3(0, 0, 0), Vector3(0.18, 0.08, 0.26), 0.02)
		for j in 4:
			k.beam("grimy", Vector3(s * 0.05, 0.02, -0.1 + j * 0.065), Vector3(s * 0.05, 0.22, -0.1 + j * 0.065), 0.04, 0.04, 0.01)
		k.pop_tint()
		k.pop()
		# glyph bands on the legs
		k.push_tint(Color(0.3, 0.65, 0.6))
		k.box("glow_soft", Vector3(s * 1.2, 1.6, -0.18), Vector3(0.05, 0.6, 0.02))
		k.pop_tint()
	# offerings: bowls with candles, wax, scraps
	for p in [Vector3(-0.6, 0, -1.0), Vector3(0.5, 0, -1.2), Vector3(0.0, 0, -0.6)]:
		k.push(Transform3D(Basis.IDENTITY, p))
		k.push_tint(Color(0.3, 0.28, 0.25))
		k.lathe("grimy", [Vector2(0.0, 0.0), Vector2(0.14, 0.02), Vector2(0.18, 0.1), Vector2(0.16, 0.11)], 10, true)
		k.pop_tint()
		k.push_tint(Color(0.82, 0.78, 0.65))
		k.cyl("plastic", Vector3(0, 0.0, 0), 0.03, 0.025, 0.18, 6)
		k.pop_tint()
		k.push_tint(Color(1.0, 0.65, 0.3))
		k.sphere("glow_flicker", Vector3(0, 0.21, 0), Vector3(0.015, 0.03, 0.015), 3, 6)
		k.pop_tint()
		k.pop()
	ArchKit.debris(k, rng, Vector3(0, 0, -0.9), 1.8, 10)
	k.push(PropKit.plane_xf(Vector3(-2.5, 0.2, -0.81), Vector3.RIGHT, Vector3.FORWARD))
	ArchKit.graffiti(k, rng, 0.0, 0.0, 1.2, 0.25, 0.0, 1)
	k.pop()
	K.dust(k, rng, Vector3(2.5, 0, 0), 1.3)
	K.dust(k, rng, Vector3(-2.5, 0, 0), 1.3)
	return {"visibility_end": 500.0, "fine": f}


# =====================================================================================================
# MAIPAR (id 305): a parliament-like hall: a central block (4.6 m wide, 5 m high, its front sloping back from
# 3.12 m), two lower wings sloping down to the ground at x +-5.62 with red-painted slopes, a flat back wall
# (z = 2.31). Remake: mauve concrete with red enamel panels on the wing slopes, a lit portal with a canopy,
# window bands, banners, roof kit, grime, cables.
static func maipar(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var md := A.model("MAIPAR")
	var f := fine_kit()
	var info := A.faces(k, md, rng, {"col": city_cols(), "t": 0.25, "trim": Color(0.3, 0.29, 0.3), "fine": f})
	# central front: the slope from (+-2.31, 3.12, -0.44) up to (+-2.31, 5, 0); below it the original is open
	# (the hall's front): a recessed portal wall at z = -0.44 with a door and a window band
	k.push_tint(cc(13).darkened(0.15))
	K.slab(k, "grime_concrete", [Vector3(-2.31, 0, -0.44), Vector3(2.31, 0, -0.44), Vector3(2.31, 3.12, -0.44), Vector3(-2.31, 3.12, -0.44)], 0.2)
	k.pop_tint()
	k.push(PropKit.plane_xf(Vector3(0, 0, -0.45), Vector3.LEFT, Vector3.FORWARD))
	f.push(PropKit.plane_xf(Vector3(0, 0, -0.45), Vector3.LEFT, Vector3.FORWARD))
	door(k, f, rng, 0.0, 0.0, 1.6, 2.2, Color(0.35, 0.2, 0.15))
	for x in [-1.55, 1.55]:
		window(k, rng, x, 1.6, 0.6, 1.4, true)
	k.pop()
	f.pop()
	# canopy over the portal
	k.push_tint(Color(0.25, 0.24, 0.25))
	k.box("grime_steel", Vector3(0, 2.75, -1.0), Vector3(2.4, 0.08, 1.1), 0.01)
	for s in [-1.0, 1.0]:
		k.rod("grime_steel", Vector3(s * 1.1, 2.75, -1.5), Vector3(s * 1.1, 3.1, -0.46), 0.02, 6)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.8, 0.55))
	k.box("glow", Vector3(0, 2.7, -1.0), Vector3(1.8, 0.02, 0.06))
	k.pop_tint()
	# banners on the central front slope
	for s in [-1.0, 1.0]:
		k.push(PropKit.plane_xf(Vector3(s * 1.3, 4.05, -0.23), Vector3.RIGHT, Vector3(0, 0.23, -1).normalized()))
		k.push_tint(Color(0.45, 0.12, 0.1))
		k.quad("cloth", Vector3(-0.35, -0.8, 0.03), Vector3(0.35, -0.8, 0.03), Vector3(0.35, 0.8, 0.03), Vector3(-0.35, 0.8, 0.03))
		k.pop_tint()
		k.push_tint(Color(0.7, 0.6, 0.3))
		PropKit.ring(k, "cloth", 0.0, 0.2, 0.12, 0.17, 0.035, 12)
		k.pop_tint()
		k.pop()
	roof_kit(k, rng, Vector3(0, 5.0, 1.2), 3.5, 1.8)
	# wings: lamps, cables
	for s in [-1.0, 1.0]:
		k.push(PropKit.plane_xf(Vector3(s * 3.5, 0, 2.32), Vector3(-s, 0, 0), Vector3(0, 0, 1)))
		ArchKit.lamp(k, 0.0, 2.2, 0.0, rng.randi_range(0, 2))
		k.pop()
		ArchKit.cable_bundle(f, rng, Vector3(s * 2.35, 4.7, 2.36), Vector3(s * 5.0, 0.6, 2.36), 3, 0.4)
	for c in [Vector3(-5.2, 0, 2.6), Vector3(5.2, 0, 2.6), Vector3(0, 0, -1.6)]:
		K.dust(k, rng, c, 1.4)
	ArchKit.debris(k, rng, Vector3(0, 0, -2.0), 3.0, 8, [[-1.0, -2.6, 1.0, -0.6]])
	return {"visibility_end": 600.0, "fine": f, "fine_end": 70.0}


# =====================================================================================================
# MAGNET (ids 332, 426): a magnetic lift: two pylons at x +-3.12 (foot plates 0.94 m high, triangular arms leaning
# in to +-1.88 at 2.19 m) and between them, floating, the electromagnet head (a hexagonal plate at 2.19 .. 2.81 m
# with dark red pole faces underneath down to 1.56 m). Remake: concrete-and-steel pylon feet, lattice arms with
# copper field coils at their tips, the head as a heavy coil drum with a ribbed shell and glowing red pole
# shoes, arcs of cable between, hazard stripes and scorch marks.
static func magnet(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var md := A.model("MAGNET")
	var f := fine_kit()
	var cols := {5: ["grime_panel", Color(0.38, 0.22, 0.12)], 6: ["grime_panel", Color(0.47, 0.3, 0.15)], 7: ["grime_panel", Color(0.55, 0.38, 0.18)],
		212: ["grimy", Color(0.4, 0.08, 0.06)], 213: ["grimy", Color(0.32, 0.06, 0.05)]}
	var info := A.faces(k, md, rng, {"col": cols, "t": 0.12, "fine": f, "graffiti": false})
	for s in [-1.0, 1.0]:
		# foot block under the pylon plate
		k.push_tint(Color(0.42, 0.4, 0.38))
		k.box("grime_concrete", Vector3(s * 3.2, 0.2, 0), Vector3(0.7, 0.4, 2.0), 0.04)
		k.pop_tint()
		k.push(PropKit.plane_xf(Vector3(s * 3.56, 0.2, 0), Vector3(0, 0, s), Vector3(s, 0, 0)))
		K.hazard(k, -0.95, -0.15, 1.9, 0.12, 0.0)
		k.pop()
		# lattice arm along the triangle (0.94 -> tip at +-1.88, 2.19)
		k.push_tint(Color(0.25, 0.24, 0.23))
		var tip := Vector3(s * 1.88, 2.19, 0)
		for z in [-0.5, 0.5]:
			k.beam("grime_steel", Vector3(s * 3.12, 0.94, z * 1.6), tip + Vector3(s * 0.15, 0, z * 0.3), 0.1, 0.1, 0.01)
		for i in 4:
			var t0 := i / 4.0
			var t1 := (i + 1) / 4.0
			var a := Vector3(s * 3.12, 0.94, -0.8).lerp(tip + Vector3(s * 0.15, 0, -0.15), t0)
			var b := Vector3(s * 3.12, 0.94, 0.8).lerp(tip + Vector3(s * 0.15, 0, 0.15), t1)
			k.beam("grime_steel", a, b, 0.04, 0.04)
		k.pop_tint()
		# field coil at the tip
		k.push(Transform3D(Basis(Vector3.BACK, PI / 2), tip + Vector3(s * 0.05, 0, 0)))
		k.push_tint(Color(0.55, 0.3, 0.15))
		for i in 5:
			k.cyl("steel", Vector3(0, -0.2 + i * 0.08, 0), 0.24, 0.24, 0.06, 14)
		k.pop_tint()
		k.push_tint(Color(0.15, 0.15, 0.15))
		k.cyl("grime_steel", Vector3(0, -0.24, 0), 0.27, 0.27, 0.04, 14)
		k.cyl("grime_steel", Vector3(0, 0.2, 0), 0.27, 0.27, 0.04, 14)
		k.pop_tint()
		k.pop()
		k.push_tint(Color(0.45, 0.7, 1.0))
		k.sphere("glow_soft", tip + Vector3(-s * 0.3, 0, 0), Vector3(0.08, 0.08, 0.08), 3, 6)
		k.pop_tint()
		ArchKit.cable_bundle(f, rng, Vector3(s * 3.1, 0.5, 0.7), tip + Vector3(0, -0.1, 0.25), 2, 0.3)
	# the head: coil drum around the hexagon, ribbed shell, pole shoes glowing red underneath
	k.push_tint(Color(0.2, 0.2, 0.21))
	k.cyl("grime_steel", Vector3(0, 2.25, 0), 1.0, 1.0, 0.5, 6)
	k.pop_tint()
	k.push_tint(Color(0.5, 0.28, 0.14))
	for i in 3:
		k.cyl("steel", Vector3(0, 2.32 + i * 0.13, 0), 1.03, 1.03, 0.07, 6, false)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.25, 0.1))
	k.cyl("glow_soft", Vector3(0, 1.62, 0), 0.08, 0.35, 0.03, 10)
	k.pop_tint()
	k.push_tint(Color(0.3, 0.3, 0.3))
	for i in 3:
		var a := i * TAU / 3.0
		k.rod("grime_steel", Vector3(cos(a) * 0.7, 2.8, sin(a) * 0.7), Vector3(0, 3.05, 0), 0.03, 6)
	k.box("grime_steel", Vector3(0, 3.07, 0), Vector3(0.2, 0.1, 0.2), 0.02)
	k.pop_tint()
	k.push(PropKit.plane_xf(Vector3(0, 2.4, -1.01), Vector3.RIGHT, Vector3.FORWARD))
	K.hazard(k, -0.5, -0.12, 1.0, 0.1, 0.0)
	PropKit.scorch(k, 0.3, 0.1, 0.2, rng)
	k.pop()
	K.dust(k, rng, Vector3(3.2, 0, 0), 1.3)
	K.dust(k, rng, Vector3(-3.2, 0, 0), 1.3)
	return {"visibility_end": 500.0, "fine": f}


# =====================================================================================================
# MIRADOR (id 602): a lookout tripod: a low three-sided base (feet 0.94 m out, top 0.31 m), three legs (the
# original's lines) up to a triangular nest at 1.88 m whose underside comes to a point at 1.56 m. Remake: a
# cast foot with bolts, steel legs with braces, a riveted sensor nest with a rotating searchlight / camera,
# antenna and a blinking light.
static func mirador(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var md := A.model("MIRADOR")
	var f := fine_kit()
	var cols := {4: ["grime_panel", Color(0.3, 0.17, 0.09)], 5: ["grime_panel", Color(0.4, 0.24, 0.11)], 6: ["grime_panel", Color(0.5, 0.31, 0.13)],
		7: ["grime_concrete", Color(0.55, 0.45, 0.32)], 14: ["grime_steel", Color(0.35, 0.34, 0.34)]}
	A.faces(k, md, rng, {"col": cols, "t": 0.06, "strut": 0.045, "fine": f, "graffiti": false})
	var top := [Vector3(0.62, 1.88, 0.62), Vector3(-0.62, 1.88, 0.62), Vector3(0.0, 1.88, -0.62)]
	# braces between the legs, rim on the nest
	k.push_tint(Color(0.3, 0.3, 0.3))
	for i in 3:
		var a: Vector3 = Vector3(0, 0.31, 0).lerp(top[i], 0.55)
		var b: Vector3 = Vector3(0, 0.31, 0).lerp(top[(i + 1) % 3], 0.55)
		k.beam("grime_steel", a, b, 0.03, 0.03)
		k.beam("grime_steel", top[i] + Vector3(0, 0.08, 0), top[(i + 1) % 3] + Vector3(0, 0.08, 0), 0.05, 0.12, 0.01)
	k.pop_tint()
	# rotating sensor head (static pose) with a lamp
	k.push(Transform3D(Basis(Vector3.UP, 0.6), Vector3(0, 1.95, 0.1)))
	k.push_tint(Color(0.2, 0.2, 0.21))
	k.cyl("grime_steel", Vector3.ZERO, 0.12, 0.1, 0.1, 10)
	k.box("grime_panel", Vector3(0, 0.2, 0), Vector3(0.28, 0.2, 0.3), 0.02)
	k.pop_tint()
	k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.2, -0.16)))
	k.push_tint(Color(0.15, 0.15, 0.15))
	k.lathe("grime_steel", [Vector2(0.08, 0.0), Vector2(0.1, 0.06)], 10, true)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.92, 0.75))
	k.disc("glow", Vector3(0, 0.055, 0), 0.08, 10, true)
	k.pop_tint()
	k.pop()
	k.pop()
	Parts.antenna(k, top[1] + Vector3(0.1, 0.1, -0.1), 0.9)
	k.push_tint(Color(1.0, 0.2, 0.1))
	k.sphere("glow_blink", top[0] + Vector3(-0.1, 0.18, -0.1), Vector3.ONE * 0.03, 3, 6)
	k.pop_tint()
	K.rivets(f, Vector3(-0.5, 0.33, 0.5), Vector3(0.5, 0.33, 0.5), 5, 0.025)
	ArchKit.cable(f, Vector3(0.05, 0.3, 0.05), top[0] + Vector3(-0.05, 0, -0.05), 0.04)
	K.dust(k, rng, Vector3.ZERO, 1.2)
	return {"visibility_end": 400.0, "fine": f, "fine_end": 50.0}


# =====================================================================================================
# MEDIBL00 (id 420): the medical post: a pedestal (1.25 m wide at 1.25 m, 0.62 m deep) carrying an arm that
# rises back to a tapered scanner head reaching 3.44 m out (its point dark red underneath). Remake: a battered
# white-and-mauve medical kiosk: pedestal with a dusty screen, a green cross, a hose to the head; the arm a
# ribbed boom; the head a scanner with an emitter window glowing pale green underneath and a red tip lamp.
static func medibl00(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var md := A.model("MEDIBL00")
	var f := fine_kit()
	var cols := {8: ["grime_steel", Color(0.15, 0.15, 0.15)], 9: ["grime_panel", Color(0.5, 0.47, 0.5)], 10: ["grime_panel", Color(0.55, 0.52, 0.55)],
		11: ["grime_panel", Color(0.6, 0.58, 0.6)], 12: ["grime_panel", Color(0.68, 0.66, 0.67)], 13: ["grime_panel", Color(0.75, 0.74, 0.73)],
		14: ["grime_panel", Color(0.8, 0.79, 0.77)], 209: ["grimy", Color(0.45, 0.1, 0.08)]}
	var info := A.faces(k, md, rng, {"col": cols, "t": 0.06, "fine": f, "graffiti": false})
	# screen + green cross on the pedestal's front (the face toward -Z at the base: (0,0,-0.31)..(0,1.56,-0.31))
	k.push(PropKit.plane_xf(Vector3(0, 0.95, -0.12), Vector3(-1, 0, 0), Vector3(0, 0.2, -1).normalized()))
	PropKit.screen(k, "screen_worn", 0.0, 0.0, 0.32, 0.22, 0.0)
	k.pop()
	for s in [-1.0, 1.0]:
		k.push(PropKit.plane_xf(Vector3(s * 0.33, 1.0, 0.3), Vector3(0, 0, -s), Vector3(s, 0, 0.2).normalized()))
		k.push_tint(Color(0.25, 0.7, 0.3))
		PropKit.flat(k, "glow_soft", -0.05, -0.15, 0.05, 0.15, 0.01)
		PropKit.flat(k, "glow_soft", -0.15, -0.05, 0.15, 0.05, 0.012)
		k.pop_tint()
		k.pop()
	# hose from the pedestal up to the head
	PropKit.hose(k, [Vector3(0.3, 1.2, 0.35), Vector3(0.45, 1.8, 0.9), Vector3(0.35, 2.0, 1.8), Vector3(0.1, 2.0, 2.6)], 0.035)
	# emitter under the head and a red tip lamp
	k.push_tint(Color(0.55, 1.0, 0.65))
	k.quad("glow_soft", Vector3(-0.35, 1.85, 1.75), Vector3(0.35, 1.85, 1.75), Vector3(0.15, 2.0, 2.9), Vector3(-0.15, 2.0, 2.9))
	k.pop_tint()
	k.push_tint(Color(1.0, 0.15, 0.1))
	k.sphere("glow_blink", Vector3(0, 2.26, 3.38), Vector3.ONE * 0.05, 3, 6)
	k.pop_tint()
	# a base plate, bolts, dust
	k.push_tint(Color(0.3, 0.3, 0.3))
	k.box("grime_steel", Vector3(0, 0.03, 0), Vector3(0.9, 0.06, 0.9), 0.01)
	k.pop_tint()
	K.rivets(f, Vector3(-0.38, 0.07, -0.38), Vector3(0.38, 0.07, -0.38), 4, 0.03)
	K.dust(k, rng, Vector3.ZERO, 0.9)
	return {"visibility_end": 300.0, "fine": f, "fine_end": 40.0}


# =====================================================================================================
# PANADMI (id 722): an administration floor plate: a big dark red triangle (1.25 m) and three small triangles
# (white, green, blue) flat on the ground. Remake: a steel floor plate set in a concrete collar, its red
# enamel worn through to the metal along the footpath, the three small triangles as recessed indicator lamps.
static func panadmi(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var md := A.model("PANADMI")
	var big := [Vector3(0.62, 0.0, 0.25), Vector3(-0.62, 0.0, 0.25), Vector3(0.0, 0.0, -0.38)]
	var c: Vector3 = (big[0] + big[1] + big[2]) / 3.0
	# collar
	k.push_tint(Color(0.42, 0.41, 0.4))
	var outer := []
	for p in big:
		outer.append(c + (p - c) * 1.25)
	for i in 3:
		var a: Vector3 = outer[i]
		var b: Vector3 = outer[(i + 1) % 3]
		k.beam("grime_concrete", a + Vector3(0, 0.015, 0), b + Vector3(0, 0.015, 0), 0.12, 0.03, 0.01)
	k.pop_tint()
	k.push_tint(Color(0.42, 0.1, 0.08))
	K.slab(k, "grime_panel", [big[0] + Vector3(0, 0.025, 0), big[2] + Vector3(0, 0.025, 0), big[1] + Vector3(0, 0.025, 0)], 0.025)
	k.pop_tint()
	k.push(PropKit.plane_xf(c + Vector3(0, 0.027, 0), Vector3.RIGHT, Vector3.UP))
	PropKit.scratches(k, rng, 0.0, 0.0, 0.7, 0.4, 10, 0.0, Color(0.55, 0.52, 0.5))
	PropKit.blotch(k, "matte", 0.1, -0.05, 0.18, rng, K.GRIME, 0.001)
	ArchKit.stencil_chevrons(k, 0.0, 0.08, 0.1, 3, 1.0, 0.0)
	k.pop()
	K.rivets(k, big[0] + Vector3(0, 0.03, -0.04), big[1] + Vector3(0, 0.03, -0.04), 8, 0.02)
	# indicator lamps (the small triangles): white, green, blue
	var lamps := [[[Vector3(0.19, 0, 0.44), Vector3(0.0, 0, 0.62), Vector3(-0.19, 0, 0.44)], Color(0.95, 0.95, 0.9)],
		[[Vector3(0.56, 0, -0.31), Vector3(0.31, 0, -0.25), Vector3(0.5, 0, -0.06)], Color(0.3, 1.0, 0.4)],
		[[Vector3(-0.56, 0, -0.31), Vector3(-0.5, 0, -0.06), Vector3(-0.31, 0, -0.25)], Color(0.3, 0.5, 1.0)]]
	for l in lamps:
		var pts: Array = l[0]
		var lc: Vector3 = (pts[0] + pts[1] + pts[2]) / 3.0
		k.push_tint(Color(0.15, 0.15, 0.15))
		for i in 3:
			k.beam("grime_steel", pts[i] + (pts[i] - lc) * 0.25 + Vector3(0, 0.015, 0), pts[(i + 1) % 3] + (pts[(i + 1) % 3] - lc) * 0.25 + Vector3(0, 0.015, 0), 0.03, 0.03)
		k.pop_tint()
		k.push_tint(l[1])
		k.tri_out("glow_soft", pts[0] + Vector3(0, 0.02, 0), pts[1] + Vector3(0, 0.02, 0), pts[2] + Vector3(0, 0.02, 0), lc)
		k.pop_tint()
	# cable channel to the plate
	k.push_tint(Color(0.2, 0.2, 0.2))
	k.box("grime_steel", Vector3(0.0, 0.012, 0.9), Vector3(0.1, 0.024, 0.6))
	k.pop_tint()
	return {"visibility_end": 120.0, "no_shadow": true}


# =====================================================================================================
# PASSVERT / PASSVE01 (ids 430, 925 / 926): a footbridge / barrier set in the road that morphs (op 28, PASSVERT ->
# PASSVE01) from flat on the ground (5 x 3.75 m, a central strip 1.25 m wide) into a raised peaked ramp (ridge
# 1.88 m, shoulders at x +-2.5 / 1.25 m, feet at x +-3.12). Remake (door-art mode): a hinged deck: the
# central ridge plate rises on a hydraulic ram, two wing decks swing up from the outer hinges, gable plates
# fold up at both ends; hazard edging, worn treads, a warning beacon that lights while raised.
static func _pass(k: MeshKit, rng: RandomNumberGenerator, raised: bool) -> Dictionary:
	var parts := []
	var deck := Color(0.42, 0.3, 0.16)
	var wing := Color(0.5, 0.36, 0.18)
	# fixed frame: a sunken pit rim around the footprint
	k.push_tint(Color(0.25, 0.24, 0.23))
	for s in [-1.0, 1.0]:
		k.beam("grime_steel", Vector3(-3.15, 0.02, s * 1.9), Vector3(3.15, 0.02, s * 1.9), 0.12, 0.04, 0.005)
		k.beam("grime_steel", Vector3(s * 3.15, 0.02, -1.9), Vector3(s * 3.15, 0.02, 1.9), 0.12, 0.04, 0.005)
	k.pop_tint()
	k.push(PropKit.plane_xf(Vector3(0, 0.042, 1.9), Vector3.RIGHT, Vector3.UP))
	K.hazard(k, -3.1, -0.05, 6.2, 0.1, 0.0)
	k.pop()
	# wing decks (hinged at the outer edges, x +-2.5 closed; open: rotate up ~31 deg, move out 0.62, stretch)
	for s in [-1.0, 1.0]:
		var piv := Vector3(s * 2.5, 0.03, 0)
		var wk := B.part_kit(piv)
		wk.push_tint(wing)
		wk.box("grime_panel", Vector3(s * 1.56, 0.03, 0), Vector3(1.88, 0.06, 3.7), 0.01)
		wk.pop_tint()
		wk.push_tint(Color(0.18, 0.18, 0.18))
		for i in 6:
			wk.box("grime_steel", Vector3(s * (0.8 + i * 0.3), 0.07, 0), Vector3(0.05, 0.02, 3.5))
		wk.pop_tint()
		wk.push(PropKit.plane_xf(Vector3(s * 1.56, 0.062, 0), Vector3.RIGHT, Vector3.UP))
		PropKit.scratches(wk, rng, 0, 0, 1.6, 3.2, 8, 0.0)
		PropKit.blotch(wk, "matte", 0.2, 0.5, 0.3, rng, PropKit.OIL, 0.001)
		wk.pop()
		parts.append({"name": "Wing%s" % ("L" if s < 0 else "R"), "kit": wk, "pivot": piv,
			"morph": {"rot": Vector3(0, 0, -s * 0.54), "move": Vector3(s * 0.62, 0, 0), "scale": Vector3(1.46, 1, 1)}})
	# ridge plate (centre strip) on a ram: rises to 1.88
	var rk := B.part_kit(Vector3(0, 0.03, 0))
	rk.push_tint(deck)
	rk.box("grime_panel", Vector3(0, 0.04, 0), Vector3(1.24, 0.08, 3.74), 0.01)
	rk.pop_tint()
	rk.push(PropKit.plane_xf(Vector3(0, 0.082, 0), Vector3.RIGHT, Vector3.UP))
	K.hazard(rk, -0.6, -1.85, 1.2, 0.12, 0.0)
	K.hazard(rk, -0.6, 1.73, 1.2, 0.12, 0.0)
	rk.pop()
	rk.push_tint(Color(1.0, 0.5, 0.15))
	rk.sphere("glow_blink", Vector3(0, 0.1, -1.7), Vector3(0.05, 0.03, 0.05), 3, 6)
	rk.pop_tint()
	parts.append({"name": "Ridge", "kit": rk, "pivot": Vector3(0, 0.03, 0), "morph": {"move": Vector3(0, 1.82, 0)}})
	var ram := B.part_kit(Vector3(0, 0.0, 0))
	ram.push_tint(Parts.STEEL.darkened(0.1))
	ram.cyl("steel", Vector3(0, 0.0, 0), 0.09, 0.09, 1.0, 10)
	ram.pop_tint()
	parts.append({"name": "Ram", "kit": ram, "pivot": Vector3(0, -0.98, 0), "morph": {"move": Vector3(0, 0.9, 0)}})
	# gable plates at both ends fold up with the deck
	for zs in [-1.0, 1.0]:
		var gk := B.part_kit(Vector3(0, 0.0, zs * 1.88))
		gk.push_tint(Color(0.3, 0.2, 0.1))
		K.sheet(gk, "grime_panel", [Vector3(-3.0, 0.0, zs * 1.88), Vector3(3.0, 0.0, zs * 1.88), Vector3(0.0, 1.85, zs * 1.88)], 0.04)
		gk.pop_tint()
		parts.append({"name": "Gable%d" % int(zs + 1), "kit": gk, "pivot": Vector3(0, 0.0, zs * 1.88), "morph": {"scale": Vector3(1, 1, 1)}, "role": "morph_glow"})
	K.dust(k, rng, Vector3(3.4, 0, 0), 0.8)
	K.dust(k, rng, Vector3(-3.4, 0, 0), 0.8)
	return {"visibility_end": 300.0, "parts": parts, "morph_mode": "static",
		"metas": {"morph_pair": ["PASSVERT", "PASSVE01"], "morph_rest": 1.0 if raised else 0.0}}


static func passvert(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _pass(k, rng, false)


static func passve01(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _pass(k, rng, true)


# =====================================================================================================
# GRILLE01 / GRILLE02 (ids 415, 913 / 914): a bar grille 3.1 x 2.2 m: two rails (y 0.62 / 1.56 m, x -1.56..1.56) and
# four bars (x -0.94, -0.31, 0.31, 0.94, 0..2.19 m), lines only. The scripts morph GRILLE01 -> GRILLE02 (op 28;
# label 1 = open, frame 31; label 2 = closed, frame 0) and GRILLE02 is the OPEN gate: its bars stand at the ends
# (x -1.56 twice, +1.56 twice) and both rails at the top (2.19 m), i.e. the bars slide apart into the end posts and
# the rails rise into a lintel (colour 14 -> 15). Remake (door-art mode): a heavy barred gate in a rusted frame (end
# posts with a lock box, concrete feet); the four bars slide into the posts and the two welded rails rise into
# the lintel, all with the original's motion; a green LED lights as it opens (the colour change). Both scenes
# are built closed and posed by `morph_rest` (GRILLE02 at t = 1 = open). Fix 2026-10-13 (user report "the
# 'access forbidden without pass' gates look closed even when open"): GRILLE02 was read as the same shape in
# another colour and drawn as the closed bars with an energised field between them.
static func _grille(k: MeshKit, rng: RandomNumberGenerator, on: bool) -> Dictionary:
	var f := fine_kit()
	var steel := Color(0.3, 0.28, 0.27)
	var parts := []
	# fixed frame: the end posts (the bars' housings) on concrete feet, a lock box through the right post
	k.push_tint(steel)
	for s in [-1.0, 1.0]:
		k.box("grime_steel", Vector3(s * 1.5, 1.1, 0), Vector3(0.14, 2.2, 0.14), 0.01)
		k.box("grime_concrete", Vector3(s * 1.5, 0.08, 0), Vector3(0.32, 0.16, 0.32), 0.02)
		k.box("grime_steel", Vector3(s * 1.5, 2.22, 0), Vector3(0.2, 0.05, 0.2), 0.005)
	k.pop_tint()
	k.push_tint(Color(0.2, 0.2, 0.2))
	k.box("grime_steel", Vector3(1.5, 1.1, 0), Vector3(0.22, 0.32, 0.3), 0.01)
	k.pop_tint()
	for n: Vector3 in [Vector3.FORWARD, Vector3.BACK]:
		var u := Vector3.RIGHT if n.z < 0.0 else Vector3.LEFT
		f.push(PropKit.plane_xf(Vector3(1.5, 1.2, n.z * 0.151), u, n))
		PropKit.led(f, 0.0, 0.0, Color(1.0, 0.2, 0.1), 0.02, 0.0)
		f.pop()
		for s in [-1.0, 1.0]:
			k.push(PropKit.plane_xf(Vector3(s * 1.5, 0.75, n.z * 0.071), u, n))
			PropKit.streak(k, 0.0, 0.2, 0.05, 0.9, K.RUST, 0.0, "matte")
			k.pop()
	# green LEDs: light as the gate opens (role morph_glow: they grow with the morph)
	for n: Vector3 in [Vector3.FORWARD, Vector3.BACK]:
		var piv := Vector3(1.5, 1.04, n.z * 0.151)
		var lk := B.part_kit(piv)
		lk.push(PropKit.plane_xf(piv, Vector3.RIGHT if n.z < 0.0 else Vector3.LEFT, n))
		PropKit.led(lk, 0.0, 0.0, Color(0.3, 1.0, 0.4), 0.02, 0.0)
		lk.pop()
		parts.append({"name": "LedOpen%s" % ("F" if n.z < 0.0 else "B"), "kit": lk, "pivot": piv, "role": "morph_glow", "no_shadow": true})
	# rails: rise to the top (the original's y 0.62 / 1.56 -> 2.19 m), stacked into a lintel under the post caps
	for y in [0.62, 1.56]:
		var rk := B.part_kit(Vector3(0, y, 0))
		rk.push_tint(steel)
		rk.beam("grime_steel", Vector3(-1.5, y, 0), Vector3(1.5, y, 0), 0.1, 0.06, 0.01)
		rk.pop_tint()
		parts.append({"name": "Rail%d" % int(y * 100), "kit": rk, "pivot": Vector3(0, y, 0),
			"morph": {"move": Vector3(0, (2.08 if y < 1.0 else 2.15) - y, 0)}})
	# bars: slide apart into the end posts (the original's x -0.94 / -0.31 -> -1.56, 0.31 / 0.94 -> +1.56)
	for x in [-0.94, -0.31, 0.31, 0.94]:
		var bk := B.part_kit(Vector3(x, 0, 0))
		bk.push_tint(steel)
		bk.rod("grime_steel", Vector3(x, 0.02, 0), Vector3(x, 2.17, 0), 0.035, 8)
		bk.cyl("grime_steel", Vector3(x, 2.13, 0), 0.05, 0.02, 0.08, 8)
		bk.pop_tint()
		bk.push(PropKit.plane_xf(Vector3(x, 1.0, -0.036), Vector3.RIGHT, Vector3.FORWARD))
		PropKit.streak(bk, 0.0, 0.5, 0.03, 0.6, K.RUST, 0.0, "matte")
		bk.pop()
		parts.append({"name": "Bar%d" % int((x + 1.0) * 100), "kit": bk, "pivot": Vector3(x, 0, 0),
			"morph": {"move": Vector3(signf(x) * 1.5 - x, 0, 0)}})
	K.dust(k, rng, Vector3(0, 0, 0.4), 0.5)
	return {"visibility_end": 300.0, "fine": f, "fine_end": 40.0, "parts": parts, "morph_mode": "static",
		"metas": {"morph_pair": ["GRILLE01", "GRILLE02"], "morph_rest": 1.0 if on else 0.0}}


static func grille01(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _grille(k, rng, false)


static func grille02(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _grille(k, rng, true)


# =====================================================================================================
# GUIDE (ids 634..639): a 1.25 m faceted guide beacon (top point 0.62 m, wings at 0.31 m, under-point 0.19 m),
# floating 6 m over the roads in Shade. Remake: an armoured drone beacon: faceted shell with edge light strips,
# a blinking top light, a lens ring, a downward thruster glow and a whip antenna.
static func guide(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var md := A.model("GUIDE")
	var f := fine_kit()
	var cols := {10: ["hull", Color(0.3, 0.29, 0.31)], 11: ["hull", Color(0.36, 0.35, 0.37)], 12: ["hull", Color(0.42, 0.41, 0.43)],
		13: ["hull", Color(0.48, 0.47, 0.49)], 14: ["hull", Color(0.55, 0.54, 0.55)]}
	A.faces(k, md, rng, {"col": cols, "t": 0.04, "dress": false})
	var v: PackedVector3Array = md.v
	k.push_tint(Color(1.0, 0.7, 0.3))
	for e in [[0, 3], [0, 4], [3, 1], [4, 1], [3, 2], [4, 2]]:
		k.beam("glow_soft", v[e[0]].lerp(v[e[1]], 0.1), v[e[0]].lerp(v[e[1]], 0.9), 0.025, 0.025)
	k.pop_tint()
	k.push_tint(Color(0.2, 0.9, 1.0))
	k.sphere("glow_blink", v[0] + Vector3(0, 0.04, 0), Vector3.ONE * 0.05, 3, 8)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.5, 0.2))
	k.disc("glow_soft", Vector3(0, 0.16, 0), 0.12, 10, false)
	k.pop_tint()
	Parts.antenna(f, Vector3(0.2, 0.42, 0.1), 0.45)
	k.push(PropKit.plane_xf(Vector3(0.25, 0.36, -0.2), Vector3.RIGHT, Vector3(0.35, 0.6, -0.7).normalized()))
	PropKit.digits(k, "63", 0.0, 0.0, 0.06, PropKit.STENCIL_Y, 0.004)
	PropKit.scorch(k, 0.1, -0.1, 0.06, rng)
	k.pop()
	return {"visibility_end": 400.0, "fine": f, "fine_end": 40.0}


# =====================================================================================================
# LAZFIX (id 200): a fixed laser: a three-sided body (back corners +-0.5 m at 0.44 m, nose at z -0.38, top point
# 0.62 m, standing on its lower point) and a rectangular frame 0.5 x 0.25 m in front of the nose (z -0.69): the
# beam aperture. Remake: an armoured laser emplacement on a short post: faceted housing, cooling fins, the
# frame as a lens hood with a red emitter glow, cables to a ground box.
static func lazfix(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var md := A.model("LAZFIX")
	var f := fine_kit()
	var cols := {8: ["hull", Color(0.12, 0.12, 0.13)], 10: ["hull", Color(0.32, 0.3, 0.33)], 11: ["hull", Color(0.38, 0.36, 0.39)],
		12: ["hull", Color(0.44, 0.42, 0.45)], 13: ["hull", Color(0.5, 0.48, 0.5)], 14: ["hull", Color(0.56, 0.54, 0.56)],
		211: ["grime_steel", Color(0.25, 0.08, 0.06)]}
	A.faces(k, md, rng, {"col": cols, "t": 0.05, "strut": 0.03, "dress": false})
	# lens hood: the frame as a box tunnel, red emitter inside
	k.push_tint(Color(0.18, 0.17, 0.17))
	for e in [[Vector3(-0.25, 0.31, -0.69), Vector3(0.25, 0.31, -0.69)], [Vector3(-0.25, 0.56, -0.69), Vector3(0.25, 0.56, -0.69)]]:
		k.beam("grime_steel", e[0], e[1], 0.03, 0.2, 0.005, Vector3.FORWARD)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.15, 0.08))
	k.box("glow", Vector3(0, 0.44, -0.62), Vector3(0.36, 0.14, 0.02))
	k.pop_tint()
	k.push_tint(Color(0.15, 0.15, 0.15))
	k.rod("grime_steel", Vector3(0, 0.44, -0.38), Vector3(0, 0.44, -0.62), 0.06, 8)
	k.pop_tint()
	# post under the lower point, ground box, cables
	k.push_tint(Color(0.3, 0.3, 0.3))
	k.cyl("grime_steel", Vector3(0, 0.0, 0.19), 0.12, 0.08, 0.12, 10)
	k.box("grime_panel", Vector3(0.45, 0.12, 0.45), Vector3(0.25, 0.24, 0.2), 0.01)
	k.pop_tint()
	ArchKit.cable(f, Vector3(0.4, 0.2, 0.4), Vector3(0.1, 0.35, 0.3), 0.06)
	PropKit.led(f, 0.45, 0.16, Color(1.0, 0.3, 0.1), 0.015, 0.0)
	# fins on the back
	k.push(PropKit.plane_xf(Vector3(0, 0.44, 0.5), Vector3.RIGHT, Vector3.BACK))
	PropKit.fins(k, 0.0, 0.0, 0.7, 0.08, 10, 0.03)
	k.pop()
	K.dust(k, rng, Vector3(0, 0, 0.2), 0.6)
	return {"visibility_end": 300.0, "fine": f, "fine_end": 35.0}


# =====================================================================================================
# LOSANGE (id 425): a floating diamond (0.44 .. 1.88 m, 0.88 m wide; one face dark red). Remake: a hovering
# crystal held in a slowly turning gimbal ring of bronze, glowing faintly inside, chipped facets, a dark red
# cracked face, motes.
static func losange(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var md := A.model("LOSANGE")
	var cols := {11: ["chitin", Color(0.45, 0.36, 0.55)], 13: ["chitin", Color(0.58, 0.5, 0.68)], 209: ["chitin", Color(0.4, 0.08, 0.08)]}
	A.faces(k, md, rng, {"col": cols, "t": 0.06, "dress": false})
	k.push_tint(Color(0.85, 0.6, 1.0))
	k.sphere("glow_soft", Vector3(0, 1.25, 0), Vector3(0.12, 0.25, 0.12), 4, 8)
	k.pop_tint()
	var rk := B.part_kit(Vector3(0, 1.25, 0))
	rk.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 1.25, 0)))
	rk.push_tint(Color(0.45, 0.32, 0.16))
	rk.lathe("grimy", [Vector2(0.56, -0.03), Vector2(0.6, 0.0), Vector2(0.56, 0.03)], 20, false)
	rk.pop_tint()
	rk.pop()
	rk.push_tint(Color(0.3, 0.3, 0.3))
	rk.rod("grime_steel", Vector3(0.44, 1.25, 0), Vector3(0.56, 1.25, 0), 0.015, 5)
	rk.rod("grime_steel", Vector3(-0.44, 1.25, 0), Vector3(-0.56, 1.25, 0), 0.015, 5)
	rk.pop_tint()
	var parts := [{"name": "Gimbal", "kit": rk, "pivot": Vector3(0, 1.25, 0), "role": "spin", "phase": 0.0}]
	return {"visibility_end": 300.0, "parts": parts, "being": "prop"}


# =====================================================================================================
# MONTAGNE (M4_00, 26 of them): a desert rock mound 8.1 x 4.4 x 7.5 m of ten faces. Remake: weathered sandstone
# following the faces (subdivided, noise-displaced up to 0.2 m out so the collision stays inside the rock's
# look), strata bands, fallen boulders and scree at the foot, a little dry scrub.
static func montagne(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var md := A.model("MONTAGNE")
	var tan := [Color(0.55, 0.42, 0.28), Color(0.62, 0.5, 0.34), Color(0.48, 0.36, 0.24)]
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.35
	for fi in md.f.size():
		var pts := A.face_points(md, fi)
		if pts.size() < 3:
			continue
		var n := A.normal_of(pts)
		var c := Vector3.ZERO
		for p in pts:
			c += p
		c /= pts.size()
		if n.dot(c - md.centre) < 0.0:
			n = -n
			pts.reverse()
		for ti in range(1, pts.size() - 1):
			_rock_tri(k, noise, pts[0], pts[ti], pts[ti + 1], n, 4, tan)
	# boulders and scree around the foot
	for i in 14:
		var a := rng.randf() * TAU
		var r := rng.randf_range(4.0, 5.2)
		var p := Vector3(cos(a) * r + 0.3, 0, sin(a) * r * 0.95)
		var s := rng.randf_range(0.25, 0.8)
		k.push_tint(tan[i % 3].darkened(rng.randf_range(0.0, 0.2)))
		k.sphere("rock", p + Vector3(0, s * 0.35, 0), Vector3(s, s * 0.7, s * 0.9), 4, 6)
		k.pop_tint()
	for i in 6:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a) * 4.6, 0, sin(a) * 4.3)
		k.push_tint(Color(0.45, 0.4, 0.25))
		for j in 5:
			var d := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
			k.rod("organic", p, p + d + Vector3(0, rng.randf_range(0.2, 0.45), 0), 0.012, 4, true, 0.002)
		k.pop_tint()
	return {"visibility_end": 900.0}


static func _rock_tri(k: MeshKit, noise: FastNoiseLite, a: Vector3, b: Vector3, c: Vector3, n: Vector3, sub: int, tans: Array) -> void:
	var P := func(u: float, v: float) -> Vector3:
		var p: Vector3 = a + (b - a) * u + (c - a) * v
		var d := (noise.get_noise_3dv(p) * 0.5 + 0.5) * 0.2
		if p.y < 0.05:
			d = 0.02
		return p + n * d
	for i in sub:
		for j in sub - i:
			var u0 := float(i) / sub
			var v0 := float(j) / sub
			var s := 1.0 / sub
			var p0: Vector3 = P.call(u0, v0)
			var p1: Vector3 = P.call(u0 + s, v0)
			var p2: Vector3 = P.call(u0, v0 + s)
			var band := int(floor(((p0.y + p1.y + p2.y) / 3.0) * 2.4)) % 3
			k.push_tint(tans[band])
			k.tri_out("rock", p0, p1, p2, (p0 + p1 + p2) / 3.0 - n)
			if j < sub - i - 1:
				var p3: Vector3 = P.call(u0 + s, v0 + s)
				k.tri_out("rock", p1, p3, p2, (p1 + p2 + p3) / 3.0 - n)
			k.pop_tint()
