extends RefCounted
## AGE art group 4: architecture, structures, doors / gates (door-art rigs) (art/README.md "AGE art
## (group 4)"). Same contract as the props: the original's shape, footprint and proportions, the blockout as
## the root (= collision), gritty and dirty, colours from the original's palette indices (muted).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Kit := preload("res://scripts/art/age/age_g4_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const Props := preload("res://scripts/art/age/models_age_g4_props.gd")

const MODELS := {
	"PLAF": "plaf",
	"PLATINT": "platint",
	"PONT00": "pont00",
	"PONT01": "pont01",
	"PORCEL01": "porcel01",
	"PORCEL02": "porcel02",
	"PORTAIL1": "portail1",
	"PORTAIL2": "portail2",
	"PORTIC": "portic",
	"PRISON": "prison",
	"RESERVE": "reserve",
	"TECHTOUR": "techtour",
	"TENTE": "tente",
	"TOUR": "tour",
	"TUNNEL": "tunnel",
	"TUNNEL1": "tunnel1",
	"TUNNEL2": "tunnel2",
	"USINE": "usine",
	"VIADUC": "viaduc",
}


# ----------------------------------------------------------------------------------------------- helpers

## Plane frame on a vertical wall: base edge a -> b (y = a.y), outward normal n; X along the wall, Y up, +Z out.
## The origin is the middle of the base edge.
static func _wall_xf(a: Vector3, b: Vector3, n: Vector3) -> Transform3D:
	return PropKit.plane_xf((a + b) * 0.5, b - a, n)


## Weathering of a wall area w x h (origin at the base centre, plane frame, in material key `key` / colour
## `col`): dirt rising from the ground, runs from the top, soot / damp smudges, cracks, a patch, scratches.
static func _weather(k: MeshKit, rng: RandomNumberGenerator, key: String, col: Color, w: float, h: float, z := 0.004, amount := 1.0, ground := true) -> void:
	if ground:
		ArchKit.base_stain(k, rng, key, col, ArchKit.SAND, -w * 0.5 + 0.02, w * 0.5 - 0.02, minf(0.5, h * 0.3), z, 0.7)
	ArchKit.streaks(k, rng, key, col, ArchKit.RUST if rng.randf() < 0.5 else ArchKit.WATER, -w * 0.45, w * 0.45, h - 0.03, minf(h * 0.6, 2.0), maxi(1, int(w * 0.8 * amount)), z + 0.002, 0.6)
	for i in int(maxf(1.0, w * h * 0.12 * amount)):
		ArchKit.smudge(k, rng, key, col, ArchKit.SOOT if rng.randf() < 0.5 else ArchKit.DIRT, rng.randf_range(-w * 0.4, w * 0.4), rng.randf_range(h * 0.2, h * 0.85), rng.randf_range(0.2, 0.6), rng.randf_range(0.15, 0.45), z + 0.001, 0.5)
	for i in int(maxf(1.0, w * 0.3 * amount)):
		ArchKit.crack(k, rng, rng.randf_range(-w * 0.4, w * 0.4), rng.randf_range(0.1, h * 0.8), rng.randf_range(0.3, 0.9), rng.randf_range(-2.0, 2.0), z + 0.003)


## A part mesh (door-art rig / Being part) from kit `p`, node at `pos`, saved as <file>.
static func _part(p: MeshKit, file: String, node_name: String, pos: Vector3, morph: Dictionary) -> MeshInstance3D:
	var mi := Kit.mesh_node(p, file, node_name, 220.0, true, false)
	mi.position = pos
	mi.set_meta("morph", morph)
	return mi


# =====================================================================================================
# PLAF (M1_01, the prison block's ceiling panels, 10 x 7.5 m, 5 m up, seen from below): the original's one
# face (a gradient ramp) = a cast ceiling slab seen from underneath: a waffle of ribs and two deep beams,
# strip lights in cages (one flickering, one dead), a ventilation duct with grilles, a sprinkler / cable run,
# conduit and hanging wires, water stains and rust drips, soot over the lights. Everything hangs below y 0.
static func plaf(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M1_01"
	var slab := Kit.mpal(210, L, 0.5).lerp(Color(0.42, 0.4, 0.38), 0.55)
	var f := Kit.kit()
	# the soffit (faces down) and its edge band
	k.push_tint(slab)
	k.quad("concrete", Vector3(-5, -0.002, -3.75), Vector3(5, -0.002, -3.75), Vector3(5, -0.002, 3.75), Vector3(-5, -0.002, 3.75), -1.0)
	k.pop_tint()
	# ribs (waffle) along X and Z, two deep beams along X
	k.push_tint(slab.darkened(0.08))
	for i in 7:
		var x := -4.5 + i * 1.5
		k.box("concrete", Vector3(x, -0.07, 0), Vector3(0.14, 0.14, 7.5), 0.01)
	for i in 5:
		var z := -3.0 + i * 1.5
		k.box("concrete", Vector3(0, -0.07, z), Vector3(10.0, 0.13, 0.12), 0.01)
	k.pop_tint()
	k.push_tint(slab.darkened(0.15))
	for z in [-3.62, 3.62]:
		k.box("concrete", Vector3(0, -0.22, z), Vector3(10.0, 0.44, 0.26), 0.02)
	k.pop_tint()
	# strip lights in cages along the middle bays (one flickering, one dead)
	for i in 4:
		var x := -3.75 + i * 2.5
		var state := 0 if i != 1 else 1
		if i == 3:
			state = 2
		k.push_tint(Kit.GUNMETAL)
		k.box("grimy", Vector3(x, -0.17, 0.75), Vector3(1.2, 0.06, 0.16), 0.01)
		k.pop_tint()
		k.push_tint(Color(0.85, 0.9, 1.0) if state != 2 else Color(0.15, 0.15, 0.14))
		k.box("glow" if state == 0 else ("glow_flicker" if state == 1 else "plastic"), Vector3(x, -0.205, 0.75), Vector3(1.1, 0.012, 0.1))
		k.pop_tint()
		f.push_tint(Kit.GUNMETAL.darkened(0.2))
		for j in 6:
			f.rod("steel", Vector3(x - 0.55 + j * 0.22, -0.215, 0.68), Vector3(x - 0.55 + j * 0.22, -0.215, 0.82), 0.004, 4)
		f.pop_tint()
		f.push(PropKit.plane_xf(Vector3(x, -0.003, 0.75), Vector3.RIGHT, Vector3.DOWN))
		ArchKit.smudge(f, rng, "concrete", slab, ArchKit.SOOT, 0.0, 0.0, 0.8, 0.25, 0.002, 0.6)
		f.pop()
	# ventilation duct along X with grilles, hangers
	k.push_tint(Color(0.45, 0.46, 0.44))
	k.box("steel", Vector3(0, -0.3, -1.6), Vector3(10.0, 0.32, 0.5), 0.01)
	k.pop_tint()
	for i in 5:
		var x := -4.0 + i * 2.0
		f.push(PropKit.plane_xf(Vector3(x, -0.461, -1.6), Vector3.RIGHT, Vector3.DOWN))
		PropKit.grille(f, 0.0, 0.0, 0.35, 0.25, 0.0)
		f.pop()
		f.push_tint(Kit.GUNMETAL)
		f.rod("steel", Vector3(x + 0.6, -0.15, -1.85), Vector3(x + 0.6, -0.0, -1.85), 0.008, 4)
		f.rod("steel", Vector3(x + 0.6, -0.15, -1.35), Vector3(x + 0.6, -0.0, -1.35), 0.008, 4)
		f.pop_tint()
	# pipe + conduit runs, a sagging cable bundle
	Parts.pipe(k, [Vector3(-5, -0.18, 2.4), Vector3(5, -0.18, 2.4)], 0.06, Color(0.4, 0.3, 0.22), "steel", true)
	Parts.pipe(k, [Vector3(-5, -0.16, 2.65), Vector3(5, -0.16, 2.65)], 0.035, Color(0.5, 0.48, 0.42), "steel", true)
	ArchKit.cable_bundle(f, rng, Vector3(-4.8, -0.12, -2.6), Vector3(4.8, -0.12, -2.4), 3, 0.25)
	# water stains and rust drips on the soffit between the ribs
	f.push(PropKit.plane_xf(Vector3(0, -0.004, 0), Vector3.RIGHT, Vector3.DOWN))
	for i in 9:
		ArchKit.smudge(f, rng, "concrete", slab, ArchKit.WATER if i % 3 else ArchKit.RUST, rng.randf_range(-4.5, 4.5), rng.randf_range(-3.3, 3.3), rng.randf_range(0.3, 0.8), rng.randf_range(0.2, 0.6), 0.001, 0.55)
	f.pop()
	for i in 6:
		var p := Vector3(rng.randf_range(-4.5, 4.5), -0.15, rng.randf_range(-3.0, 3.0))
		f.push_tint(Kit.RUST)
		f.sphere("rust", p, Vector3(0.01, 0.025, 0.01), 2, 4)
		f.pop_tint()
	return {"visibility_end": 180.0, "no_shadow": true, "detail_extras": [Kit.fine(f, "PLAF", 45.0)]}


# =====================================================================================================
# PLATINT (M2_00, the floor plate of the craft bunker under the REPERE target, 2.5 x 2.5 m, top at 0.875 m in
# model space): a steel landing plate: chequer plate with a painted landing circle and chevrons, bolted rim,
# recessed edge lights, a drainage grille, scorch from the lift jets, oil, scuffs.
static func platint(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M2_00"
	var steel := Kit.mpal(10, L, 0.55).lerp(Color(0.38, 0.39, 0.38), 0.6)
	var f := Kit.kit()
	var y := 0.875
	var c := Vector3(0, y, -0.938)
	k.push_tint(steel)
	k.box("steel", c - Vector3(0, 0.05, 0), Vector3(2.5, 0.1, 2.5), 0.01)
	k.pop_tint()
	k.push_tint(Kit.GUNMETAL)
	for e in [[Vector3(-1.25, y, -2.188), Vector3(1.25, y, -2.188)], [Vector3(1.25, y, -2.188), Vector3(1.25, y, 0.312)], [Vector3(1.25, y, 0.312), Vector3(-1.25, y, 0.312)], [Vector3(-1.25, y, 0.312), Vector3(-1.25, y, -2.188)]]:
		k.beam("grimy", e[0], e[1], 0.08, 0.03, 0.005)
	k.pop_tint()
	f.push(PropKit.plane_xf(c + Vector3(0, 0.002, 0), Vector3.RIGHT, Vector3.UP))
	# chequer: rows of tiny raised diamonds
	f.push_tint(steel.lightened(0.08))
	for i in 12:
		for j in 12:
			f.box("steel", Vector3(-1.05 + i * 0.19, -1.05 + j * 0.19, 0.002), Vector3(0.06, 0.02, 0.003))
	f.pop_tint()
	f.push_tint(PropKit.mute(Parts.HAZARD, 0.4))
	PropKit.ring(f, "grimy", 0.0, 0.0, 0.62, 0.7, 0.004, 28)
	f.pop_tint()
	PropKit.stripes(f, -1.15, 1.02, 2.3, 0.1, 0.005)
	PropKit.stripes(f, -1.15, -1.12, 2.3, 0.1, 0.005)
	PropKit.scorch(f, 0.0, 0.0, 0.55, rng, Kit.SOOT, 0.006)
	PropKit.blotch(f, "grimy", 0.5, -0.4, 0.15, rng, Kit.OIL, 0.007)
	PropKit.scratches(f, rng, 0.0, 0.0, 2.0, 2.0, 10, 0.007)
	PropKit.grille(f, -0.85, -0.85, 0.3, 0.2, 0.0)
	f.pop()
	for i in 8:
		var a := TAU * i / 8.0
		Kit.lamp(f, c + Vector3(cos(a) * 1.12, 0.004, sin(a) * 1.12), Vector3.UP, Color(1.0, 0.6, 0.2) if i % 2 else Color(0.5, 0.8, 1.0), 0.03, "glow_blink")
	PropKit.bolt_row(f, Vector3(-1.2, y + 0.015, -2.15), Vector3(1.2, y + 0.015, -2.15), 10, 0.018)
	PropKit.bolt_row(f, Vector3(-1.2, y + 0.015, 0.27), Vector3(1.2, y + 0.015, 0.27), 10, 0.018)
	return {"visibility_end": 120.0, "detail_extras": [Kit.fine(f, "PLATINT", 40.0)]}


# =====================================================================================================
# PONT00 (M1_00 x3, M2_00, M4_00; id 716, never solid): an OVERPASS the player drives under. The original
# (12 vertices) is an inverted wedge: the deck 6.25 x 8.75 m at 2.19 m (top face 7), its two long sloped faces
# (9 / 10, coplanar with 1 / 2 / 5 / 6) running from the deck's z ends straight down to a 1.25 m ground line
# along x at z 0 (y = |z| / 2), the x ends closed by the faces 0 / 3 / 7 / 8 (a "wine glass": 1.25 m at the
# ground, 3.75 m at 0.62 m, 6.25 m at the deck). Every placement has the deck along a tag-10 road whose gap it
# fills (100 x 140 units) and the ground line along the tag-3 road that crosses there (with a PONT01 at each
# deck end): the deck carries one road over the other, and the player (fixed height, eye 0.94 m) drives under
# it. = a steel-and-concrete OVERPASS on one clear span (the V pier of 2026-10-04 stood in the channel the
# player drives along and was driven through, no collision: removed 2026-10-08, "bridge not solid underneath"):
# the deck slab (road, kerbs, railings, lamp posts, scuppers, expansion joints), four I-girders along z (bottom
# 1.45 m, above the FORMEC's 1.24 m), cross-frames and two diaphragms, end transoms under the deck ends carried
# by bearing brackets bolted to the deck-side columns of the PONT01 lift towers (always at +-84 units), nothing
# below 1.45 m over the deck's footprint; under-deck sodium lamps in cages (one flickering) + a light, clearance
# plates and hazard stripes facing the channel below, a drain pipe along the outer girder, rust runs, water stains
# and efflorescence, soot, bolts. The original's wedge stays in F2 (never solid, id 716).
## Weathering of a thin band w x h (a slab edge, a plinth face; plane frame, origin at the base centre): runs
## from the top edge, soot / damp smudges kept inside the band (no cracks: _weather's are taller than a band).
static func _band_weather(k: MeshKit, rng: RandomNumberGenerator, key: String, col: Color, w: float, h: float, z: float) -> void:
	ArchKit.streaks(k, rng, key, col, ArchKit.WATER, -w * 0.47, w * 0.47, h - 0.01, h * 0.9, maxi(2, int(w * 1.2)), z + 0.002, 0.55)
	ArchKit.streaks(k, rng, key, col, ArchKit.RUST, -w * 0.47, w * 0.47, h - 0.01, h * 0.7, maxi(1, int(w * 0.5)), z + 0.0025, 0.5)
	for i in maxi(1, int(w * 0.8)):
		var ry := h * rng.randf_range(0.18, 0.32)
		ArchKit.smudge(k, rng, key, col, ArchKit.SOOT if rng.randf() < 0.5 else ArchKit.DIRT, rng.randf_range(-w * 0.45, w * 0.45), h * 0.5, rng.randf_range(0.15, 0.4), ry, z + 0.001, 0.45)


static func pont00(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M1_00"
	var conc := Kit.mpal(5, L, 0.6).lerp(Parts.CONCRETE, 0.6)
	var conc2 := Kit.mpal(4, L, 0.6).lerp(Parts.CONCRETE.darkened(0.15), 0.6)
	var road := Kit.mpal(7, L, 0.6).lerp(Color(0.3, 0.29, 0.27), 0.7)
	var steel := Kit.mpal(6, L, 0.5).lerp(Color(0.34, 0.3, 0.27), 0.55)
	var rust := Kit.RUST.lerp(steel, 0.35)
	var f := Kit.kit()
	const TOP := 2.1875          # deck top (original y 35)
	const SLAB := 0.28
	var sb := TOP - SLAB          # slab soffit 1.9075
	const GB := 1.45             # girder bottom (the FORMEC's top is 1.24 m)
	const ZL := 2.9              # the intermediate diaphragms
	const ZX := 4.15             # the end transoms (0.3 thick)
	const ZT := 4.0              # girder ends (at the transoms)
	var gxs := [-2.4, -0.8, 0.8, 2.4]

	# ---- deck slab, road, kerbs, joints
	k.push_tint(conc)
	k.box("concrete", Vector3(0, TOP - SLAB * 0.5, 0), Vector3(6.25, SLAB, 8.75), 0.03)
	k.pop_tint()
	k.push_tint(road)
	k.box("concrete", Vector3(0, TOP + 0.005, 0), Vector3(5.3, 0.01, 8.75), 0.0)
	k.pop_tint()
	for xs in [-1.0, 1.0]:
		k.push_tint(conc.lightened(0.04))
		k.box("concrete", Vector3(xs * 2.9, TOP + 0.08, 0), Vector3(0.45, 0.16, 8.75), 0.02)
		k.pop_tint()
		# drip fascia under the slab edge
		k.push_tint(conc2)
		k.box("concrete", Vector3(xs * 3.05, sb - 0.06, 0), Vector3(0.15, 0.12, 8.75), 0.01)
		k.pop_tint()
	k.push_tint(Kit.GUNMETAL)
	for zs in [-1.0, 1.0]:
		k.box("steel", Vector3(0, TOP + 0.012, zs * 4.25), Vector3(5.3, 0.012, 0.12), 0.0)
	k.pop_tint()

	# ---- girders: one clear span (bottom 1.45 m, above the FORMEC: nothing stands in the channel under the
	# deck, user report 2026-10-08), from end transom to end transom
	for gx in gxs:
		k.push_tint(steel)
		k.box("steel", Vector3(gx, (GB + sb) * 0.5, 0), Vector3(0.03, sb - GB, ZT * 2.0), 0.0)
		k.box("steel", Vector3(gx, sb - 0.015, 0), Vector3(0.3, 0.03, ZT * 2.0), 0.005)
		k.box("steel", Vector3(gx, GB + 0.02, 0), Vector3(0.32, 0.04, ZT * 2.0), 0.005)
		k.pop_tint()
		# web stiffeners
		k.push_tint(steel.darkened(0.08))
		var zz := -ZT + 0.3
		while zz < ZT - 0.2:
			for s in [-1.0, 1.0]:
				k.box("steel", Vector3(gx + s * 0.06, (GB + sb) * 0.5, zz), Vector3(0.09, sb - GB - 0.02, 0.015), 0.0)
			zz += 0.7
		k.pop_tint()
	# end transoms under the deck ends, carried by bearing brackets bolted to the deck-side columns of the
	# PONT01 lift towers (x +-3.85, 84 units from here less 0.42 m: their face at z +-4.67..4.79): the span
	# rests on the lift towers, all above 1.45 m
	for zs in [-1.0, 1.0]:
		k.push_tint(steel.darkened(0.1))
		k.box("steel", Vector3(0, (GB + sb) * 0.5, zs * ZX), Vector3(6.6, sb - GB, 0.3), 0.01)
		k.pop_tint()
		for xs in [-1.0, 1.0]:
			k.push_tint(steel.darkened(0.18))
			var b0 := Vector3(xs * 3.2, GB + 0.2, zs * ZX)
			var b1 := Vector3(xs * 3.85, GB + 0.2, zs * 4.66)
			k.beam("steel", b0, b1, 0.2, 0.3, 0.01)
			k.beam("steel", Vector3(xs * 3.2, sb - 0.04, zs * ZX), Vector3(xs * 3.85, GB + 0.32, zs * 4.66), 0.12, 0.12, 0.005)   # strut
			k.box("steel", Vector3(xs * 3.85, GB + 0.22, zs * 4.735), Vector3(0.3, 0.46, 0.12), 0.01)   # bearing block on the column
			k.pop_tint()
			PropKit.bolt_row(f, Vector3(xs * 3.74, GB + 0.06, zs * 4.67), Vector3(xs * 3.74, GB + 0.4, zs * 4.67), 4, 0.016)
			PropKit.bolt_row(f, Vector3(xs * 3.96, GB + 0.06, zs * 4.67), Vector3(xs * 3.96, GB + 0.4, zs * 4.67), 4, 0.016)
	# cross-frames between the girders (X bracing, angle bars) and two intermediate diaphragms
	k.push_tint(steel.darkened(0.15))
	for i in gxs.size() - 1:
		var x0: float = gxs[i]
		var x1: float = gxs[i + 1]
		for zc in [-2.0, 0.0, 2.0]:
			k.beam("steel", Vector3(x0, sb - 0.05, zc), Vector3(x1, GB + 0.08, zc), 0.05, 0.05, 0.0, Vector3.FORWARD)
			k.beam("steel", Vector3(x0, GB + 0.08, zc), Vector3(x1, sb - 0.05, zc), 0.05, 0.05, 0.0, Vector3.FORWARD)
			k.beam("steel", Vector3(x0, GB + 0.08, zc), Vector3(x1, GB + 0.08, zc), 0.06, 0.06, 0.0)
	for zs in [-1.0, 1.0]:
		k.box("steel", Vector3(0, GB + 0.13, zs * ZL), Vector3(5.1, 0.26, 0.3), 0.02)
	k.pop_tint()

	# ---- railings and lamp posts on the deck
	for xs in [-1.0, 1.0]:
		ArchKit.railing(k, [Vector3(xs * 3.02, TOP + 0.16, -4.3), Vector3(xs * 3.02, TOP + 0.16, 4.3)], 1.0, Kit.mpal(6, L, 0.5).lerp(Kit.RUST, 0.3))
		for zs in [-1.0, 1.0]:
			var p := Vector3(xs * 2.95, TOP + 0.16, zs * 3.6)
			k.push_tint(Kit.GUNMETAL)
			k.cyl("steel", p, 0.07, 0.05, 1.7, 8)
			k.box("steel", p + Vector3(0, 0.03, 0), Vector3(0.22, 0.06, 0.22), 0.01)
			k.beam("steel", p + Vector3(0, 1.65, 0), p + Vector3(-xs * 0.55, 1.72, 0), 0.06, 0.06, 0.01)
			k.pop_tint()
			Kit.lamp(f, p + Vector3(-xs * 0.55, 1.68, 0), Vector3.DOWN, Parts.WARM_LIGHT, 0.12, "glow" if (xs + zs) != 0.0 else "glow_flicker")
	# scuppers through the kerbs, a drain pipe from one along the outer girder to the bank
	for xs in [-1.0, 1.0]:
		for zs in [-1.0, 1.0]:
			k.push_tint(Kit.GUNMETAL.darkened(0.3))
			k.rod("steel", Vector3(xs * 2.55, sb + 0.02, zs * 1.6), Vector3(xs * 2.55, sb - 0.25, zs * 1.6), 0.05, 8)
			k.pop_tint()
	Parts.pipe(k, [Vector3(2.55, sb - 0.25, 1.6), Vector3(2.55, GB + 0.12, 2.1), Vector3(2.55, GB + 0.12, ZX - 0.2), Vector3(2.55, GB + 0.12, ZX + 0.16)], 0.055, Color(0.3, 0.27, 0.23), "steel", true)

	# ---- under-deck sodium lamps in cages (one flickering) + the light under the span
	for p in [Vector3(-0.8, GB - 0.04, 1.1), Vector3(0.8, GB - 0.04, -1.1), Vector3(-0.8, GB - 0.04, -1.1), Vector3(0.8, GB - 0.04, 1.1)]:
		k.push_tint(Kit.GUNMETAL.darkened(0.2))
		k.box("steel", p + Vector3(0, 0.02, 0), Vector3(0.34, 0.04, 0.16), 0.005)
		for s in [-1.0, 1.0]:
			f.rod("steel", p + Vector3(s * 0.15, 0.0, -0.07), p + Vector3(s * 0.15, -0.09, -0.07), 0.006, 4)
			f.rod("steel", p + Vector3(s * 0.15, 0.0, 0.07), p + Vector3(s * 0.15, -0.09, 0.07), 0.006, 4)
		f.rod("steel", p + Vector3(-0.15, -0.09, 0), p + Vector3(0.15, -0.09, 0), 0.006, 4)
		k.pop_tint()
		Kit.lamp(f, p + Vector3(0, -0.01, 0), Vector3.DOWN, Color(1.0, 0.62, 0.25), 0.08, "glow_flicker" if p.x > 0 and p.z > 0 else "glow")
	var light := Kit.light(Vector3(0, 0.95, 0), Color(1.0, 0.66, 0.32), 1.0, 6.5, 80.0)

	# ---- clearance plates and hazard stripes on the outer girders' faces (the road below runs along x)
	for xs in [-1.0, 1.0]:
		f.push(PropKit.plane_xf(Vector3(xs * 2.58, GB + 0.12, 0), Vector3(0, 0, -xs), Vector3(xs, 0, 0)))
		PropKit.stripes(f, -2.6, -0.06, 5.2, 0.1, 0.004)
		f.push_tint(Color(0.82, 0.78, 0.66))
		f.box("grimy", Vector3(0, 0.27, 0.006), Vector3(0.62, 0.22, 0.01))
		f.pop_tint()
		PropKit.digits(f, "1 4", 0.0, 0.27, 0.14, Color(0.08, 0.07, 0.06), 0.013)
		f.push_tint(Color(0.08, 0.07, 0.06))
		f.box("grimy", Vector3(0.0, 0.205, 0.013), Vector3(0.022, 0.022, 0.002))
		f.pop_tint()
		f.pop()
	# ---- weathering: girder webs (rust runs, bolt splices), slab fascia (water / efflorescence), legs, plinth
	for gx in gxs:
		for s in [-1.0, 1.0]:
			f.push(PropKit.plane_xf(Vector3(gx + s * 0.017, GB, 0), Vector3(0, 0, -s), Vector3(s, 0, 0)))
			for i in 7:
				PropKit.streak(f, rng.randf_range(-2.6, 2.6), sb - GB - 0.04, rng.randf_range(0.04, 0.12), rng.randf_range(0.15, 0.4), rust.lerp(Kit.SOOT, rng.randf() * 0.4), 0.002)
			for j in 5:   # short ones, kept on the web (one 5 m patch let 2.5 m scratches hang in the air)
				PropKit.scratches(f, rng, -2.8 + j * 1.4, 0.24, 0.6, 0.12, 1, 0.003)
			f.pop()
		for zs in [-1.4, 1.4]:
			PropKit.bolt_row(f, Vector3(gx + 0.02, GB + 0.06, zs), Vector3(gx + 0.02, sb - 0.05, zs), 6, 0.014)
			PropKit.bolt_row(f, Vector3(gx - 0.02, GB + 0.06, zs), Vector3(gx - 0.02, sb - 0.05, zs), 6, 0.014)
	for xs in [-1.0, 1.0]:
		f.push(PropKit.plane_xf(Vector3(xs * 3.13, sb, 0), Vector3(0, 0, -xs), Vector3(xs, 0, 0)))
		_band_weather(f, rng, "concrete", conc, 8.6, SLAB, 0.003)
		ArchKit.stencil_digits(f, "0" + str(rng.randi_range(10, 99)), 3.2, SLAB * 0.5, 0.12, 0.006)
		for i in 6:
			PropKit.streak(f, rng.randf_range(-4.0, 4.0), SLAB - 0.02, rng.randf_range(0.06, 0.18), rng.randf_range(0.12, 0.26), Color(0.78, 0.76, 0.7) if i % 3 == 0 else Kit.RUST, 0.004, "concrete")
		f.pop()
		# soffit water stains / efflorescence seen from below
		f.push(PropKit.plane_xf(Vector3(xs * 1.6, sb - 0.002, 0), Vector3.RIGHT, Vector3.DOWN))
		for i in 4:
			PropKit.blotch(f, "concrete", rng.randf_range(-0.6, 0.6), rng.randf_range(-3.5, 3.5), rng.randf_range(0.15, 0.4), rng, Color(0.25, 0.24, 0.22) if i % 2 else Color(0.7, 0.68, 0.62), 0.001)
		f.pop()
	return {"visibility_end": 250.0, "detail_extras": [Kit.fine(f, "PONT00", 70.0)], "extras": [light]}


# =====================================================================================================
# PONT01 (M1_00 x6, M2_00 x2, M4_00 x2: one at each deck end of every PONT00, id 605, never solid): a LIFT. The
# original (9 vertices) is a flat quad on the ground (5 x 1.88 m, its z ends 1 unit short of the deck's end) and
# two A-shaped line pairs at its x sides, from the quad's corners up to (+-3.125, 1.56 m) at mid-length. Its
# behaviour script (id 605, labels 1 / 2) moves it 35 units up or down (= the deck top, 2.19 m); the level script
# raises BOTH lifts of a bridge when the player enters the zone on one of them and makes that one carry the
# player (ACTOR_ATTACH id 1): the player rides up, drives over the deck (zone 109: leaving it sideways = falling
# into the acid, survival -200) and the other lift brings them down; the channel under the deck is acid (zone
# contact "CAREFUL ACID!", the tag-3 polygon). = a road LIFT ABUTMENT: the moving part is the platform (a slab of
# the deck's road, asphalt between steel-edged kerbs, flush with the road at rest and with the deck when up,
# hazard lips, slot drains, low rails) with the original's A-lines as its two steel hoist frames (lifting eye +
# amber beacons at the apex, a guide outrigger running in the tower); the static part (meta lift_follow 0: it
# stays on the ground while the root rides) stands outside the drivable road (|x| >= 3.63 m; the road grid there
# ends at +-3.4..3.56 m): a concrete pier wall on each side with a two-column steel guide tower, a crosshead with
# the sheaves, the counterweights (lift_follow -1) and the hoist cables (lift_cable), a winch cabinet, signal
# lights, a floodlight (+ a light), lamp posts, a ladder, a downpipe and gullies, the pit frame and pit floor seen
# when the platform is up; rust, water and efflorescence streaks, cracks, soot, graffiti, sand and debris.
# Symmetric in z (the deck lies on +z for one lift of a pair and on -z for the other; lamp posts and ladders are
# point-symmetric).
static func pont01(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M1_00"
	var conc := Kit.mpal(5, L, 0.6).lerp(Parts.CONCRETE, 0.6)
	var conc2 := Kit.mpal(4, L, 0.6).lerp(Parts.CONCRETE.darkened(0.15), 0.6)
	var road := Kit.mpal(7, L, 0.6).lerp(Color(0.3, 0.29, 0.27), 0.7)
	var steel := Kit.mpal(6, L, 0.5).lerp(Color(0.34, 0.3, 0.27), 0.55)
	var rust := Kit.RUST.lerp(steel, 0.35)
	var f := Kit.kit()
	const PX := 2.5              # platform half width (the original quad's x)
	const PZ := 0.84             # platform half length (the quad's 0.94 less the deck-end gap)
	const AY := 0.012            # asphalt top (the ground road at rest, the deck top when raised)
	const RISE := 35.0 / 16.0    # the behaviour script's travel (2.19 m)
	var apex := 1.5625           # the original's line apex (y 25)
	# ======================================================== moving: the platform (Detail, Detail/Fine)
	# slab, asphalt, kerbs, end angles with hazard lips
	k.push_tint(conc2)
	k.box("concrete", Vector3(0, -0.17, 0), Vector3(PX * 2.0, 0.36, PZ * 2.0), 0.02)
	k.pop_tint()
	k.push_tint(road)
	k.box("concrete", Vector3(0, AY - 0.005, 0), Vector3(4.6, 0.01, PZ * 2.0 - 0.06), 0.0)
	k.pop_tint()
	for xs in [-1.0, 1.0]:
		k.push_tint(conc.lightened(0.04))
		k.box("concrete", Vector3(xs * 2.4, 0.06, 0), Vector3(0.2, 0.1, PZ * 2.0), 0.015)
		k.pop_tint()
		k.push_tint(Kit.GUNMETAL)
		k.box("steel", Vector3(xs * 2.3, 0.06, 0), Vector3(0.012, 0.1, PZ * 2.0), 0.0)
		k.pop_tint()
	k.push_tint(Kit.GUNMETAL.darkened(0.1))
	for zs in [-1.0, 1.0]:
		k.box("steel", Vector3(0, AY - 0.02, zs * (PZ - 0.03)), Vector3(4.6, 0.045, 0.06), 0.004)
		k.box("steel", Vector3(0, -0.17, zs * (PZ + 0.004)), Vector3(PX * 2.0, 0.34, 0.012), 0.0)
	k.pop_tint()
	for zs in [-1.0, 1.0]:
		f.push(PropKit.plane_xf(Vector3(0, AY + 0.004, zs * (PZ - 0.03)), Vector3.RIGHT, Vector3.UP))
		PropKit.stripes(f, -2.28, -0.025, 4.56, 0.05, 0.001)
		f.pop()
		# slot drains across the platform
		f.push_tint(Color(0.05, 0.05, 0.05))
		f.box("grimy", Vector3(0, AY + 0.001, zs * 0.62), Vector3(3.8, 0.003, 0.09))
		f.pop_tint()
		f.push_tint(Kit.GUNMETAL.darkened(0.25))
		for i in 25:
			f.box("steel", Vector3(-1.86 + i * 0.155, AY + 0.003, zs * 0.62), Vector3(0.02, 0.004, 0.09))
		f.pop_tint()
	# lane paint (worn) continuing the deck's road, oil, soot, tyre scuffs
	f.push(PropKit.plane_xf(Vector3(0, AY + 0.002, 0), Vector3.RIGHT, Vector3.UP))
	f.push_tint(Color(0.66, 0.62, 0.5))
	for xs in [-1.0, 1.0]:
		f.box("grimy", Vector3(xs * 2.12, 0, 0), Vector3(0.08, 1.4, 0.002))
	f.box("grimy", Vector3(0, 0.2, 0), Vector3(0.1, 0.5, 0.002))
	f.pop_tint()
	for i in 5:
		PropKit.blotch(f, "grimy", rng.randf_range(-1.8, 1.8), rng.randf_range(-0.5, 0.5), rng.randf_range(0.12, 0.35), rng, Kit.OIL if i % 2 else Kit.SOOT, 0.001 + i * 0.0003)
	PropKit.scratches(f, rng, 0.0, 0.0, 4.2, 1.3, 6, 0.003, Color(0.36, 0.35, 0.33))
	f.pop()
	# underside (seen when the platform is up): cross girders, edge beams, stains
	k.push_tint(steel)
	for zc in [-0.66, 0.0, 0.66]:
		k.box("steel", Vector3(0, -0.43, zc), Vector3(PX * 2.0 - 0.1, 0.14, 0.1), 0.004)
	for xs in [-1.0, 1.0]:
		k.box("steel", Vector3(xs * 2.36, -0.43, 0), Vector3(0.12, 0.14, PZ * 2.0 - 0.04), 0.004)
	k.pop_tint()
	f.push(PropKit.plane_xf(Vector3(0, -0.36, 0), Vector3.RIGHT, Vector3.DOWN))
	for i in 4:
		PropKit.blotch(f, "concrete", rng.randf_range(-2.0, 2.0), rng.randf_range(-0.6, 0.6), rng.randf_range(0.15, 0.35), rng, Color(0.2, 0.19, 0.17) if i % 2 else Color(0.66, 0.64, 0.58), 0.001)
	f.pop()
	# the two hoist frames (the original's A-lines): box legs from the kerbs to the apex, a tie, gussets,
	# the lifting eye, amber beacons, the guide outrigger with its roller shoes in the tower
	var legs := []
	for xs in [-1.0, 1.0]:
		var top := Vector3(xs * 3.1, apex - 0.03, 0)
		for zs in [-1.0, 1.0]:
			var foot := Vector3(xs * 2.48, 0.11, zs * 0.78)
			legs.append([foot, top, xs, zs])
			k.push_tint(steel.darkened(0.05))
			k.beam("steel", foot, top, 0.1, 0.12, 0.01)
			k.pop_tint()
			k.push_tint(steel.darkened(0.2))
			k.box("steel", foot + Vector3(0, -0.04, 0), Vector3(0.24, 0.02, 0.22), 0.004)
			k.beam("steel", foot + Vector3(0, -0.03, 0), foot.lerp(top, 0.14), 0.02, 0.18, 0.0, Vector3(0, 0, 1))
			k.pop_tint()
			PropKit.bolt_row(f, foot + Vector3(-0.09, -0.025, -0.08), foot + Vector3(-0.09, -0.025, 0.08), 3, 0.014)
			PropKit.bolt_row(f, foot + Vector3(0.09, -0.025, -0.08), foot + Vector3(0.09, -0.025, 0.08), 3, 0.014)
		var ta: Vector3 = (legs[legs.size() - 2][0] as Vector3).lerp(top, 0.42)
		var tb: Vector3 = (legs[legs.size() - 1][0] as Vector3).lerp(top, 0.42)
		k.push_tint(steel.darkened(0.12))
		k.beam("steel", ta, tb, 0.07, 0.08, 0.005)
		k.box("steel", Vector3(xs * 3.125, apex, 0), Vector3(0.18, 0.15, 0.24), 0.012)
		# guide outrigger and roller shoes
		k.beam("steel", Vector3(xs * 3.2, apex, 0), Vector3(xs * 3.68, apex, 0), 0.1, 0.12, 0.006)
		k.box("steel", Vector3(xs * 3.68, apex, 0), Vector3(0.06, 0.14, 0.62), 0.006)
		k.pop_tint()
		k.push_tint(Kit.GUNMETAL.darkened(0.2))
		for zs in [-1.0, 1.0]:
			k.box("steel", Vector3(xs * 3.715, apex, zs * 0.27), Vector3(0.05, 0.16, 0.08), 0.008)
		k.pop_tint()
		# lifting eye + shackle, beacons
		f.push_tint(Kit.GUNMETAL)
		f.box("steel", Vector3(xs * 3.125, apex + 0.12, 0), Vector3(0.03, 0.12, 0.1), 0.004)
		f.rod("steel", Vector3(xs * 3.125, apex + 0.14, -0.06), Vector3(xs * 3.125, apex + 0.14, 0.06), 0.02, 6)
		f.pop_tint()
		Kit.lamp(f, Vector3(xs * 3.125, apex + 0.075, 0.13), Vector3.BACK, Color(1.0, 0.55, 0.12), 0.035, "glow_blink")
		Kit.lamp(f, Vector3(xs * 3.125, apex + 0.075, -0.13), Vector3.FORWARD, Color(1.0, 0.55, 0.12), 0.035, "glow_blink")
		# load plate on the tie
		var tin := Vector3(-xs, 0, 0)
		f.push(PropKit.plane_xf((ta + tb) * 0.5 + tin * 0.045, Vector3.UP.cross(tin), tin))
		f.push_tint(Color(0.8, 0.76, 0.62))
		f.box("grimy", Vector3(0, 0.0, 0.002), Vector3(0.26, 0.14, 0.004))
		f.pop_tint()
		PropKit.digits(f, "60", 0.0, 0.0, 0.09, Color(0.08, 0.07, 0.06), 0.005)
		f.pop()
		# low side rail inside the frame (top 0.79 m, below the eye)
		ArchKit.railing(k, [Vector3(xs * 2.4, 0.11, -PZ + 0.06), Vector3(xs * 2.4, 0.11, PZ - 0.06)], 0.68, Kit.mpal(6, L, 0.5).lerp(Kit.RUST, 0.3))
	# rust runs on the frame legs, kerb face numbers, grit along the kerbs
	for l in legs:
		var a: Vector3 = l[0]
		var b: Vector3 = l[1]
		var side := Vector3(-l[2], 0, 0)
		f.push(PropKit.plane_xf((a + b) * 0.5 + side * 0.052, (b - a).normalized(), side))
		for i in 3:
			PropKit.streak(f, rng.randf_range(-0.6, 0.6), 0.02, 0.03, rng.randf_range(0.2, 0.5), rust, 0.002)
		f.pop()
	for xs in [-1.0, 1.0]:
		var kin := Vector3(-xs, 0, 0)
		f.push(PropKit.plane_xf(Vector3(xs * 2.295, 0.012, 0), Vector3.UP.cross(kin), kin))
		ArchKit.stencil_digits(f, "0" + str(rng.randi_range(10, 99)), 0.0, 0.05, 0.05, 0.004)
		f.pop()
		ArchKit.sand_drift(f, rng, Vector3(xs * 2.28, AY, -PZ + 0.08), Vector3(xs * 2.28, AY, PZ - 0.08), kin, 0.12, 0.025, Kit.DUST)

	# ======================================================== static: the abutment (lift_follow 0)
	var s := Kit.kit()
	var sf := Kit.kit()
	const WX0 := 3.66            # pier wall inner face (outside the road grid; coping 3.63)
	const WX1 := 4.4
	const WH := 0.6
	const CX := 3.85             # guide tower columns
	const CZ := 0.42
	const CTOP := 4.42
	var shy := 4.3               # sheave centres
	# pit frame and pit floor (under the platform at rest, seen when it is up)
	s.push_tint(Color(0.1, 0.1, 0.1))
	s.box("concrete", Vector3(0, 0.004, 0), Vector3(PX * 2.0, 0.002, PZ * 2.0), 0.0)
	s.pop_tint()
	s.push_tint(Kit.GUNMETAL.darkened(0.15))
	for zs in [-1.0, 1.0]:
		s.box("steel", Vector3(0, 0.004, zs * (PZ + 0.025)), Vector3(PX * 2.0 + 0.1, 0.008, 0.04), 0.0)
	for xs in [-1.0, 1.0]:
		s.box("steel", Vector3(xs * (PX + 0.025), 0.004, 0), Vector3(0.04, 0.008, PZ * 2.0), 0.0)
	s.pop_tint()
	sf.push(PropKit.plane_xf(Vector3(0, 0.0058, 0), Vector3.RIGHT, Vector3.UP))
	for i in 5:
		PropKit.blotch(sf, "grimy", rng.randf_range(-2.0, 2.0), rng.randf_range(-0.6, 0.6), rng.randf_range(0.15, 0.4), rng, Color(0.18, 0.2, 0.16) if i % 2 else Kit.OIL, 0.0005 + i * 0.0002)
	sf.pop()
	sf.push_tint(Kit.GUNMETAL.darkened(0.3))
	sf.box("steel", Vector3(0, 0.0065, 0), Vector3(0.5, 0.002, 0.5))
	sf.pop_tint()
	for xs in [-1.0, 1.0]:
		var inner := Vector3(-xs, 0, 0)
		var outer := Vector3(xs, 0, 0)
		# the pier wall (coping, board marks)
		s.push_tint(conc)
		s.box("concrete", Vector3(xs * (WX0 + WX1) * 0.5, WH * 0.5, 0), Vector3(WX1 - WX0, WH, 1.9), 0.03)
		s.pop_tint()
		s.push_tint(conc.lightened(0.06))
		s.box("concrete", Vector3(xs * (WX0 + WX1) * 0.5, WH + 0.03, 0), Vector3(WX1 - WX0 + 0.06, 0.06, 1.96), 0.015)
		s.pop_tint()
		s.push_tint(conc.darkened(0.06))
		for yb in [0.2, 0.4]:
			s.box("concrete", Vector3(xs * (WX0 - 0.002), yb, 0), Vector3(0.006, 0.012, 1.86), 0.0)
		s.pop_tint()
		# tower: two box columns, base plates, guide channels, outer-face X bracing, crosshead, the inner arm
		s.push_tint(steel)
		for zs in [-1.0, 1.0]:
			s.box("steel", Vector3(xs * CX, (WH + CTOP) * 0.5 + 0.03, zs * CZ), Vector3(0.2, CTOP - WH - 0.06, 0.2), 0.01)
		s.pop_tint()
		s.push_tint(Kit.GUNMETAL.darkened(0.1))
		for zs in [-1.0, 1.0]:
			s.box("steel", Vector3(xs * CX, WH + 0.08, zs * CZ), Vector3(0.36, 0.04, 0.36), 0.006)
			s.box("steel", Vector3(xs * (CX - 0.11), (WH + CTOP) * 0.5 + 0.1, zs * (CZ - 0.12)), Vector3(0.02, CTOP - WH - 0.4, 0.05), 0.0)
		s.pop_tint()
		for zs in [-1.0, 1.0]:
			PropKit.bolt_row(sf, Vector3(xs * (CX - 0.15), WH + 0.105, zs * CZ - 0.14), Vector3(xs * (CX - 0.15), WH + 0.105, zs * CZ + 0.14), 3, 0.016)
			PropKit.bolt_row(sf, Vector3(xs * (CX + 0.15), WH + 0.105, zs * CZ - 0.14), Vector3(xs * (CX + 0.15), WH + 0.105, zs * CZ + 0.14), 3, 0.016)
		s.push_tint(steel.darkened(0.15))
		var yb2 := WH + 0.15
		while yb2 < CTOP - 0.5:
			var yt := minf(yb2 + 1.1, CTOP - 0.2)
			s.beam("steel", Vector3(xs * (CX + 0.11), yb2, -CZ), Vector3(xs * (CX + 0.11), yt, CZ), 0.04, 0.05, 0.0, Vector3.RIGHT)
			s.beam("steel", Vector3(xs * (CX + 0.11), yb2, CZ), Vector3(xs * (CX + 0.11), yt, -CZ), 0.04, 0.05, 0.0, Vector3.RIGHT)
			s.box("steel", Vector3(xs * (CX + 0.11), yt, 0), Vector3(0.04, 0.06, CZ * 2.0), 0.0)
			yb2 = yt
		s.box("steel", Vector3(xs * CX, CTOP + 0.08, 0), Vector3(0.26, 0.16, CZ * 2.0 + 0.3), 0.012)
		s.beam("steel", Vector3(xs * (CX - 0.1), CTOP + 0.08, 0), Vector3(xs * 3.0, CTOP + 0.08, 0), 0.16, 0.14, 0.008)
		s.beam("steel", Vector3(xs * CX, CTOP - 0.25, 0), Vector3(xs * 3.4, CTOP, 0), 0.06, 0.06, 0.0)
		s.pop_tint()
		# sheaves (inner over the platform's lifting eye, outer over the counterweight), hangers, the cable run
		s.push_tint(Kit.GUNMETAL)
		for sx in [3.125, CX]:
			s.rod("steel", Vector3(xs * sx, shy, -0.05), Vector3(xs * sx, shy, 0.05), 0.16, 14)
			for zs in [-1.0, 1.0]:
				s.box("steel", Vector3(xs * sx, (shy + CTOP) * 0.5, zs * 0.075), Vector3(0.12, CTOP - shy + 0.1, 0.012), 0.0)
		s.pop_tint()
		s.push_tint(Color(0.1, 0.1, 0.1))
		s.rod("rubber", Vector3(xs * 3.125, shy + 0.16, 0), Vector3(xs * CX, shy + 0.16, 0), 0.014, 5)
		s.pop_tint()
		# winch cabinet on the wall (vents, door seam, number, warning lamp, conduit up the tower)
		s.push_tint(Kit.mpal(6, L, 0.5).lerp(Color(0.32, 0.36, 0.3), 0.5))
		s.box("paint", Vector3(xs * 4.21, WH + 0.06 + 0.3, 0), Vector3(0.3, 0.6, 0.66), 0.012)
		s.pop_tint()
		sf.push(PropKit.plane_xf(Vector3(xs * 4.361, WH + 0.06, 0), Vector3.UP.cross(outer), outer))
		sf.push_tint(Color(0.08, 0.08, 0.08))
		for i in 5:
			sf.box("grimy", Vector3(0, 0.38 + i * 0.035, 0.002), Vector3(0.36, 0.012, 0.004))
		sf.box("grimy", Vector3(0.05, 0.3, 0.002), Vector3(0.006, 0.56, 0.004))
		sf.pop_tint()
		PropKit.scratches(sf, rng, 0.0, 0.2, 0.5, 0.3, 4, 0.004)
		ArchKit.stencil_digits(sf, str(rng.randi_range(2, 9)), -0.18, 0.12, 0.06, 0.005)
		sf.pop()
		Kit.lamp(sf, Vector3(xs * 4.21, WH + 0.72, 0), Vector3.UP, Color(1.0, 0.3, 0.15), 0.025, "glow_blink" if xs > 0 else "glow")
		Parts.pipe(s, [Vector3(xs * 4.21, WH + 0.2, 0.33), Vector3(xs * 4.21, WH + 0.2, 0.5), Vector3(xs * 3.97, WH + 0.2, 0.5), Vector3(xs * 3.97, CTOP - 0.1, 0.5)], 0.025, Color(0.2, 0.2, 0.2), "steel", true)
		# ladder up the outer face of one column (+z on one side, -z on the other: point-symmetric)
		var lz: float = 0.42 * xs
		sf.push_tint(steel.darkened(0.2))
		for zz in [lz - 0.16, lz + 0.16]:
			sf.rod("steel", Vector3(xs * 4.03, WH + 0.06, zz), Vector3(xs * 4.03, CTOP - 0.1, zz), 0.012, 5)
		var ry := WH + 0.3
		while ry < CTOP - 0.1:
			sf.rod("steel", Vector3(xs * 4.03, ry, lz - 0.16), Vector3(xs * 4.03, ry, lz + 0.16), 0.009, 5)
			ry += 0.28
		sf.pop_tint()
		# signals facing both road directions (red over green: the lift is down, green lit) on the columns
		for zs in [-1.0, 1.0]:
			var sp := Vector3(xs * CX, 2.2, zs * (CZ + 0.105))
			sf.push_tint(Kit.GUNMETAL.darkened(0.3))
			sf.box("steel", sp + Vector3(0, 0.0, zs * 0.03), Vector3(0.14, 0.3, 0.06), 0.008)
			sf.pop_tint()
			Kit.lamp(sf, sp + Vector3(0, 0.07, zs * 0.065), Vector3(0, 0, zs), Color(0.45, 0.08, 0.06), 0.04, "grimy")
			Kit.lamp(sf, sp + Vector3(0, -0.07, zs * 0.065), Vector3(0, 0, zs), Color(0.3, 1.0, 0.45), 0.04, "glow")
		# floodlight under the arm over the platform
		sf.push_tint(Kit.GUNMETAL.darkened(0.2))
		sf.box("steel", Vector3(xs * 3.4, CTOP - 0.04, 0.0), Vector3(0.26, 0.08, 0.2), 0.01)
		sf.pop_tint()
		Kit.lamp(sf, Vector3(xs * 3.4, CTOP - 0.09, 0.0), Vector3.DOWN, Parts.WARM_LIGHT, 0.08, "glow_flicker" if xs > 0 else "glow")
		# lamp post (the deck's) on a wall corner, point-symmetric
		var lp := Vector3(xs * 4.2, WH + 0.06, -0.78 * xs)
		s.push_tint(Kit.GUNMETAL)
		s.cyl("steel", lp, 0.06, 0.045, 1.9, 8)
		s.box("steel", lp + Vector3(0, 0.03, 0), Vector3(0.2, 0.06, 0.2), 0.01)
		s.beam("steel", lp + Vector3(0, 1.85, 0), lp + Vector3(-xs * 0.5, 1.92, 0), 0.05, 0.05, 0.01)
		s.pop_tint()
		Kit.lamp(sf, lp + Vector3(-xs * 0.5, 1.88, 0), Vector3.DOWN, Parts.WARM_LIGHT, 0.1, "glow")
		# downpipe from the crosshead gutter to a gully at the wall's outer foot
		Parts.pipe(s, [Vector3(xs * 3.97, CTOP + 0.06, -0.62), Vector3(xs * 3.97, WH + 0.1, -0.62), Vector3(xs * 4.47, WH - 0.1, -0.62), Vector3(xs * 4.47, 0.04, -0.62)], 0.04, Color(0.26, 0.24, 0.21), "steel", true)
		sf.push_tint(Kit.GUNMETAL.darkened(0.3))
		sf.box("steel", Vector3(xs * 4.6, 0.006, -0.62), Vector3(0.3, 0.008, 0.3), 0.0)
		sf.pop_tint()
		# weathering: inner (road) face with hazard panels and graffiti, outer face, z ends, rust from the columns
		sf.push(PropKit.plane_xf(Vector3(xs * (WX0 - 0.001), 0, 0), Vector3.UP.cross(inner), inner))
		_weather(sf, rng, "concrete", conc, 1.9, WH, 0.003, 1.2)
		for i in 4:
			PropKit.streak(sf, rng.randf_range(-0.8, 0.8), WH - 0.02, rng.randf_range(0.03, 0.08), rng.randf_range(0.2, 0.45), Color(0.78, 0.76, 0.7) if i % 2 else Kit.RUST, 0.006, "concrete")
		PropKit.stripes(sf, -0.95, 0.05, 0.3, 0.45, 0.007)
		PropKit.stripes(sf, 0.65, 0.05, 0.3, 0.45, 0.007)
		ArchKit.graffiti(sf, rng, 0.0, 0.32, 0.8, 0.3, 0.008, 2)
		sf.pop()
		sf.push(PropKit.plane_xf(Vector3(xs * (WX1 + 0.001), 0, 0), Vector3.UP.cross(outer), outer))
		_weather(sf, rng, "concrete", conc, 1.9, WH, 0.003, 1.0)
		ArchKit.graffiti(sf, rng, -0.2, 0.3, 1.2, 0.35, 0.007, 3)
		sf.pop()
		for zs in [-1.0, 1.0]:
			var n := Vector3(0, 0, zs)
			sf.push(PropKit.plane_xf(Vector3(xs * (WX0 + WX1) * 0.5, 0, zs * 0.951), Vector3.UP.cross(n), n))
			ArchKit.streaks(sf, rng, "concrete", conc, ArchKit.WATER, -0.3, 0.3, WH - 0.01, WH * 0.8, 3, 0.003, 0.55)
			ArchKit.streaks(sf, rng, "concrete", conc, ArchKit.RUST, -0.25, 0.25, WH - 0.01, WH * 0.6, 1, 0.0035, 0.5)
			ArchKit.base_stain(sf, rng, "concrete", conc, ArchKit.SAND, -0.3, 0.3, 0.18, 0.004, 0.7)
			sf.pop()
			sf.push(PropKit.plane_xf(Vector3(xs * (WX0 - 0.001), 0, zs * CZ), Vector3.UP.cross(inner), inner))
			for i in 2:
				PropKit.streak(sf, rng.randf_range(-0.1, 0.1), WH + 0.05, 0.04, rng.randf_range(0.25, 0.5), Kit.RUST, 0.008)
			sf.pop()
			sf.push(PropKit.plane_xf(Vector3(xs * (CX - 0.101), WH + 0.1, zs * CZ), Vector3.UP.cross(inner), inner))
			for i in 3:
				PropKit.streak(sf, rng.randf_range(-0.07, 0.07), CTOP - WH - 0.2, rng.randf_range(0.02, 0.05), rng.randf_range(0.4, 1.4), rust.lerp(Kit.SOOT, rng.randf() * 0.4), 0.002)
			sf.pop()
		# sand and debris at the outer foot
		ArchKit.sand_drift(sf, rng, Vector3(xs * WX1, 0, -0.9), Vector3(xs * WX1, 0, 0.9), outer, 0.45, 0.1, Kit.DUST)
		ArchKit.debris(sf, rng, Vector3(xs * 4.75, 0, 0), 0.45, 5)
		Kit.skirt(sf, rng, Vector3(xs * (WX0 + WX1) * 0.5, 0, 0), 0.6, 1.15, Kit.DUST, 0.3)
	# hoist cables: the platform's (anchored under the inner sheaves, shortening as it rises) and the
	# counterweights' (under the outer sheaves, lengthening); counterweights between the columns (lift_follow -1)
	var cab_top := shy - 0.16
	var cab_len := cab_top - (apex + 0.16)
	var cw_h := 0.6
	var cw_top := cab_top - 0.24
	var pc := Kit.part_kit(Vector3(0, cab_top, 0))
	var cc := Kit.part_kit(Vector3(0, cab_top, 0))
	var cw := Kit.kit()
	for xs in [-1.0, 1.0]:
		pc.push_tint(Color(0.12, 0.12, 0.12))
		cc.push_tint(Color(0.12, 0.12, 0.12))
		for dz in [-0.03, 0.03]:
			pc.rod("rubber", Vector3(xs * 3.125, cab_top, dz), Vector3(xs * 3.125, cab_top - cab_len, dz), 0.012, 5)
			cc.rod("rubber", Vector3(xs * CX, cab_top, dz), Vector3(xs * CX, cw_top, dz), 0.012, 5)
		pc.pop_tint()
		cc.pop_tint()
		cw.push_tint(conc2.darkened(0.1))
		cw.box("concrete", Vector3(xs * CX, cw_top - cw_h * 0.5, 0), Vector3(0.16, cw_h, 0.56), 0.01)
		cw.pop_tint()
		cw.push_tint(Kit.GUNMETAL.darkened(0.15))
		cw.box("steel", Vector3(xs * CX, cw_top - 0.02, 0), Vector3(0.2, 0.04, 0.62), 0.004)
		cw.box("steel", Vector3(xs * CX, cw_top - cw_h + 0.02, 0), Vector3(0.2, 0.04, 0.62), 0.004)
		for zs in [-1.0, 1.0]:
			cw.box("steel", Vector3(xs * CX, cw_top - cw_h * 0.5, zs * 0.3), Vector3(0.2, cw_h, 0.03), 0.0)
		cw.rod("steel", Vector3(xs * CX, cw_top, 0), Vector3(xs * CX, cw_top + 0.06, 0), 0.025, 6)
		cw.pop_tint()
		var cin := Vector3(-xs, 0, 0)
		cw.push(PropKit.plane_xf(Vector3(xs * (CX - 0.081), cw_top - cw_h * 0.5, 0), Vector3.UP.cross(cin), cin))
		PropKit.stripes(cw, -0.26, -0.25, 0.52, 0.5, 0.002)
		cw.pop()
	var light := Kit.light(Vector3(0, 3.6, 0), Color(1.0, 0.72, 0.42), 0.8, 6.0, 70.0)
	var abut := Kit.mesh_node(s, "pont01_abutment.res", "Abutment", 220.0, true, true)
	abut.set_meta("lift_follow", 0.0)
	abut.add_child(light)
	var abut_f := Kit.mesh_node(sf, "pont01_abutment_fine.res", "AbutmentFine", 60.0, false, true)
	abut_f.set_meta("lift_follow", 0.0)
	var cws := Kit.mesh_node(cw, "pont01_counterweights.res", "Counterweights", 120.0, true, false)
	cws.set_meta("lift_follow", -1.0)
	var pcab := Kit.mesh_node(pc, "pont01_cables.res", "Cables", 90.0, false, false)
	pcab.position = Vector3(0, cab_top, 0)
	pcab.set_meta("lift_cable", [cab_len, -1.0])
	var ccab := Kit.mesh_node(cc, "pont01_cw_cables.res", "CounterweightCables", 90.0, false, false)
	ccab.position = Vector3(0, cab_top, 0)
	ccab.set_meta("lift_cable", [cab_top - cw_top, 1.0])
	return {"visibility_end": 220.0, "metas": {"lift": true, "lift_travel": RISE},
		"detail_extras": [Kit.fine(f, "PONT01", 60.0), abut, abut_f, cws, pcab, ccab]}


# =====================================================================================================
# PORCEL01 -> PORCEL02 (M1_01, the prison cell doors; morph: the door rises into a 0.19 m strip under the
# lintel at 2.0 .. 2.19 m): a barred cell gate on a 2.62 x 2.19 m frame: steel jambs with guide channels, a
# lintel housing, the gate (vertical bars, cross straps, a hatch plate with a food slot, a number plate)
# telescoping up into the housing as the original's face shrinks; scuffs, rust, grime on both sides.
static func _porcel(k: MeshKit, rng: RandomNumberGenerator, model: String, rest: float) -> Dictionary:
	var L := "M1_01"
	var bars := Kit.mpal(9, L, 0.5).lerp(Color(0.3, 0.27, 0.3), 0.55)
	var frame := Kit.mpal(8, L, 0.3).lerp(Kit.GUNMETAL, 0.6)
	var f := Kit.kit()
	# jambs + lintel housing (static)
	k.push_tint(frame)
	for xs in [-1.0, 1.0]:
		k.box("grimy", Vector3(xs * 1.25, 1.095, 0), Vector3(0.12, 2.19, 0.22), 0.01)
		k.box("grimy", Vector3(xs * 1.19, 1.0, 0), Vector3(0.03, 2.0, 0.08), 0.004)
	k.box("grimy", Vector3(0, 2.095, 0), Vector3(2.62, 0.19, 0.24), 0.012)
	k.pop_tint()
	PropKit.bolt_row(f, Vector3(-1.2, 2.1, -0.125), Vector3(1.2, 2.1, -0.125), 9, 0.016)
	PropKit.bolt_row(f, Vector3(-1.2, 2.1, 0.125), Vector3(1.2, 2.1, 0.125), 9, 0.016)
	Kit.lamp(f, Vector3(0.95, 2.1, -0.125), Vector3.FORWARD, Color(1.0, 0.25, 0.15), 0.025, "glow_blink")
	f.push(PropKit.plane_xf(Vector3(0, 2.0, -0.121), Vector3.LEFT, Vector3.FORWARD))
	PropKit.stripes(f, -1.2, 0.02, 2.4, 0.12, 0.002)
	f.pop()
	# the gate (moving part, origin at the top 2.0 m): bars, straps, a hatch plate, a number
	var g := Kit.kit()
	# the original's face is one solid double-sided plate (colour 9): an opaque steel plate fills the gate, the
	# bars and straps bolted on its corridor face (audit 2026-10-08: bars alone left the cell see-through)
	g.push_tint(bars.darkened(0.25))
	g.box("grimy", Vector3(0, -1.0, 0.04), Vector3(2.3, 2.0, 0.03), 0.004)
	g.pop_tint()
	PropKit.bolt_row(g, Vector3(-1.1, -1.95, 0.057), Vector3(1.1, -1.95, 0.057), 12, 0.012)
	PropKit.bolt_row(g, Vector3(-1.1, -0.05, 0.057), Vector3(1.1, -0.05, 0.057), 12, 0.012)
	g.push(PropKit.plane_xf(Vector3(0, -1.0, 0.056), Vector3.RIGHT, Vector3.BACK))
	PropKit.scratches(g, rng, 0.0, 0.0, 2.0, 1.6, 10, 0.002)
	g.pop()
	g.push_tint(bars)
	for i in 13:
		var x := -1.12 + i * (2.24 / 12.0)
		g.cyl("grimy", Vector3(x, -2.0, 0), 0.022, 0.022, 2.0, 6)
	for y in [-1.9, -1.2, -0.45, -0.1]:
		g.box("grimy", Vector3(0, y, 0), Vector3(2.3, 0.06, 0.05), 0.006)
	g.pop_tint()
	g.push_tint(bars.darkened(0.15))
	g.box("grimy", Vector3(0, -0.95, 0), Vector3(0.6, 0.4, 0.035), 0.008)
	g.pop_tint()
	g.push_tint(Color(0.06, 0.06, 0.06))
	g.box("rubber", Vector3(0, -1.0, 0), Vector3(0.36, 0.05, 0.04))
	g.pop_tint()
	g.push(PropKit.plane_xf(Vector3(0, -0.8, -0.019), Vector3.LEFT, Vector3.FORWARD))
	PropKit.digits(g, str(rng.randi_range(10, 49)), 0.0, 0.0, 0.07, PropKit.STENCIL, 0.002)
	PropKit.scratches(g, rng, 0.0, -0.15, 0.5, 0.3, 5, 0.002)
	g.pop()
	g.push_tint(Kit.RUST)
	for i in 6:
		g.sphere("rust", Vector3(rng.randf_range(-1.1, 1.1), rng.randf_range(-1.9, -0.2), 0.0), Vector3(0.03, 0.05, 0.03), 2, 5)
	g.pop_tint()
	var gate := _part(g, model.to_lower() + "_gate.res", "Gate", Vector3(0, 2.0, 0), {"scale": Vector3(1, 0.04, 1), "ease": -1.4})
	# floor guide, grime on the floor at the threshold
	k.push_tint(Kit.GUNMETAL.darkened(0.2))
	k.box("steel", Vector3(0, 0.01, 0), Vector3(2.5, 0.02, 0.12), 0.003)
	k.pop_tint()
	Kit.skirt(f, rng, Vector3(0, 0, 0), 1.2, 0.2, Kit.DIRT, 0.2)
	return {"visibility_end": 120.0, "morph_mode": "art", "metas": {"morph_pair": ["PORCEL01", "PORCEL02"], "morph_rest": rest},
		"detail_extras": [Kit.fine(f, model, 40.0), gate]}


static func porcel01(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _porcel(k, rng, "PORCEL01", 0.0)


static func porcel02(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _porcel(k, rng, "PORCEL02", 1.0)


# =====================================================================================================
# PORTAIL1 -> PORTAIL2 (M1_00, the barrier gates by the PIGEON plates; morph: the original's two wedge leaves
# draw up into two spikes over the outer posts: apex (+-1.56, 1.88) -> (+-3.12, 3.12), inner foot (+-0.31, 0) ->
# (+-2.5, 0), outer peak down onto the post): a pair of bascule barrier leaves: a fixed hinge housing at each outer
# end (counterweight block, hydraulic ram, hazard plates), and the leaf: a tapered steel box girder with hazard
# stripes, warning lamps, a rubber buffer at the inner foot; it folds in and rises (x 0.46, y 1.67 about the hinge,
# the original's own affine morph) as the gate opens, the tips 3.1 m up over x = +-50 (audit 2026-10-08: the
# earlier 34-degree turn left two low wedges leaning inward).
static func _portail(k: MeshKit, rng: RandomNumberGenerator, model: String, rest: float) -> Dictionary:
	var L := "M1_00"
	var arm_col := Kit.mpal(12, L, 0.45).lerp(Color(0.45, 0.4, 0.45), 0.4)
	var house := Kit.mpal(11, L, 0.45).lerp(Kit.GUNMETAL, 0.45)
	var f := Kit.kit()
	var parts := []
	for xs in [-1.0, 1.0]:
		var hinge := Vector3(xs * 4.375, 0.0, 0.0)
		# hinge housing: a wedge block (the original's outer faces) with the counterweight and the ram
		k.push_tint(house)
		Parts.hexa(k, "hull", [Vector3(xs * 4.6, 0, -0.65), Vector3(xs * 3.6, 0, -0.65), Vector3(xs * 3.6, 0, 0.65), Vector3(xs * 4.6, 0, 0.65),
			Vector3(xs * 4.6, 1.15, -0.45), Vector3(xs * 3.9, 0.85, -0.45), Vector3(xs * 3.9, 0.85, 0.45), Vector3(xs * 4.6, 1.15, 0.45)], 1.0)
		k.pop_tint()
		k.push_tint(Parts.CONCRETE.darkened(0.3))
		k.box("concrete", Vector3(xs * 4.1, 0.06, 0), Vector3(1.3, 0.12, 1.5), 0.02)
		k.pop_tint()
		k.push_tint(Kit.GUNMETAL.darkened(0.1))
		k.rod("steel", Vector3(xs * 3.75, 0.5, 0.35), Vector3(xs * 3.2, 1.0, 0.35), 0.06, 10)
		k.rod("steel", Vector3(xs * 3.75, 0.5, -0.35), Vector3(xs * 3.2, 1.0, -0.35), 0.06, 10)
		k.pop_tint()
		f.push(_wall_xf(Vector3(xs * 3.6, 0, xs * -0.651), Vector3(xs * 4.6, 0, xs * -0.651), Vector3(0, 0, -1)))
		PropKit.warning(f, 0.0, 0.6, 0.22, 0.004)
		_weather(f, rng, "hull", house, 0.9, 1.0, 0.004, 0.6)
		f.pop()
		f.push(_wall_xf(Vector3(xs * 4.6, 0, 0.651), Vector3(xs * 3.6, 0, 0.651), Vector3(0, 0, 1)))
		ArchKit.stencil_digits(f, "0" + str(4 if xs < 0 else 5), 0.0, 0.5, 0.18, 0.005)
		_weather(f, rng, "hull", house, 0.9, 1.0, 0.004, 0.6)
		f.pop()
		# the arm: built about the hinge, in its closed pose (pointing at the original's apex)
		var a := Kit.kit()
		var d := Vector3(-xs * 2.81, 1.875, 0.0)  # hinge -> closed apex
		var dirn := d.normalized()
		var lng := 4.0
		var up := Vector3(-dirn.y, dirn.x, 0)
		if up.y < 0.0:
			up = -up
		var tipp := dirn * lng
		# the original's wedge leaf: hinge foot -> apex -> inner foot (4.06 m out on the ground), thick at the
		# hinge (z +-0.6), thinning to the apex ridge (+-0.12)
		var apx := d
		var foot := Vector3(-xs * 4.06, 0.0, 0.0)
		a.push_tint(arm_col)
		Parts.hexa(a, "hull", [Vector3(0, 0, -0.6), foot + Vector3(0, 0.0, -0.3), foot + Vector3(0, 0, 0.3), Vector3(0, 0, 0.6),
			Vector3(0, 0.9, -0.45), apx + Vector3(0, 0, -0.12), apx + Vector3(0, 0, 0.12), Vector3(0, 0.9, 0.45)], 1.0)
		a.pop_tint()
		a.push_tint(arm_col.darkened(0.25))
		a.beam("grimy", Vector3(0, 0.9, 0), apx, 0.16, 0.2, 0.02, Vector3(0, 0, 1))
		a.beam("grimy", apx, foot + Vector3(0, 0.05, 0), 0.14, 0.18, 0.02, Vector3(0, 0, 1))
		a.pop_tint()
		# hazard stripes along both flanks, lamps on top, rubber buffer at the tip
		for zs in [-1.0, 1.0]:
			a.push(PropKit.plane_xf(foot * 0.5 + Vector3(0, 0.45, zs * 0.47), Vector3(-xs, 0, 0), Vector3(0, 0.25, zs).normalized()))
			PropKit.stripes(a, -1.5, -0.05, 3.0, 0.14, 0.004, Parts.HAZARD, Color(0.08, 0.08, 0.08), 0.2)
			PropKit.scratches(a, rng, 0.0, 0.0, 3.0, 0.2, 6, 0.006)
			a.pop()
		for i in 3:
			var p := Vector3(0, 0.9, 0).lerp(apx, 0.3 + i * 0.3) + Vector3(0, 0.1, 0)
			Kit.lamp(a, p, Vector3.UP, Color(1.0, 0.3, 0.12), 0.04, "glow_blink")
		a.push_tint(Color(0.1, 0.1, 0.1))
		a.box("rubber", foot + Vector3(xs * 0.1, 0.1, 0), Vector3(0.2, 0.2, 0.62), 0.04)
		a.pop_tint()
		a.push_tint(Kit.GUNMETAL)
		a.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), up * 0.25))
		a.cyl("steel", Vector3(0, -0.4, 0), 0.2, 0.2, 0.8, 14)
		a.pop()
		a.pop_tint()
		parts.append(_part(a, "%s_arm_%s.res" % [model.to_lower(), "l" if xs < 0 else "r"], "ArmL" if xs < 0 else "ArmR", hinge, {"scale": Vector3(0.46, 1.667, 1.0), "ease": -1.5}))
	# ground: dirt and oil between the housings (no striped rail: the original has none)
	f.push(PropKit.plane_xf(Vector3(0, 0.018, 0), Vector3.RIGHT, Vector3.UP))
	PropKit.blotch(f, "grimy", 0.3, 0.0, 0.3, rng, Kit.OIL, 0.003)
	f.pop()
	for xs in [-1.0, 1.0]:
		ArchKit.sand_drift(f, rng, Vector3(xs * 3.6, 0, -0.65), Vector3(xs * 4.6, 0, -0.65), Vector3(0, 0, -1), 0.4, 0.15, Kit.DUST)
	parts.push_front(Kit.fine(f, model, 60.0))
	return {"visibility_end": 260.0, "morph_mode": "art", "metas": {"morph_pair": ["PORTAIL1", "PORTAIL2"], "morph_rest": rest},
		"detail_extras": parts}


static func portail1(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _portail(k, rng, "PORTAIL1", 0.0)


static func portail2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _portail(k, rng, "PORTAIL2", 1.0)


# =====================================================================================================
# PORTIC (M2_00, a portico over a road): the original's two raked lines from the side plinths (+-3.44, 0.62)
# to the apex at 2.5 m, a third line to (0, 1.88, 0.62) and two sloped plates at the feet (7) = a steel
# A-frame gantry: lattice legs on sloped concrete footings with anchor bolts, a cross-head at the apex,
# a hanging signal lantern on a chain (the third line), cable runs, banners of faded cloth, rust, grime.
static func portic(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M2_00"
	var steel := Kit.mpal(5, L, 0.45).lerp(Color(0.35, 0.26, 0.2), 0.45)
	var foot := Kit.mpal(7, L, 0.55).lerp(Parts.CONCRETE, 0.55)
	var f := Kit.kit()
	var apex := Vector3(0, 2.5, 0)
	for xs in [-1.0, 1.0]:
		# sloped footing plates (the original's quads from (+-3.12, 0, +-1.88) up to (+-3.44, 0.62, +-1.25))
		var q := [Vector3(xs * 3.125, 0, -1.875), Vector3(xs * 3.125, 0, 1.875), Vector3(xs * 3.438, 0.625, 1.25), Vector3(xs * 3.438, 0.625, -1.25)]
		k.push_tint(foot)
		Parts.hexa(k, "concrete", [q[0], Vector3(xs * 3.7, 0, -1.875), Vector3(xs * 3.7, 0, 1.875), q[1], q[3], Vector3(xs * 3.7, 0.625, -1.25), Vector3(xs * 3.7, 0.625, 1.25), q[2]], 1.0)
		k.pop_tint()
		PropKit.bolt_row(f, Vector3(xs * 3.5, 0.64, -1.0), Vector3(xs * 3.5, 0.64, 1.0), 5, 0.03)
		# lattice leg: two chords + zigzag
		var base := Vector3(xs * 3.438, 0.625, 0)
		k.push_tint(steel)
		for zs in [-1.0, 1.0]:
			k.beam("grime_steel", base + Vector3(0, 0, zs * 0.22), apex + Vector3(xs * 0.18, -0.05, zs * 0.12), 0.08, 0.08, 0.01)
		k.pop_tint()
		k.push_tint(steel.darkened(0.2))
		for i in 8:
			var t0 := i / 8.0
			var t1 := (i + 1) / 8.0
			var zs := 1.0 if i % 2 == 0 else -1.0
			var pa: Vector3 = base.lerp(apex + Vector3(xs * 0.18, -0.05, 0), t0) + Vector3(0, 0, zs * lerpf(0.22, 0.12, t0))
			var pb: Vector3 = base.lerp(apex + Vector3(xs * 0.18, -0.05, 0), t1) + Vector3(0, 0, -zs * lerpf(0.22, 0.12, t1))
			k.rod("grime_steel", pa, pb, 0.02, 5)
		k.pop_tint()
		f.push(PropKit.plane_xf(Vector3(xs * 3.55, 0.3, -1.6), Vector3(0, 0, 1), Vector3(xs, 0.5, 0).normalized()))
		_weather(f, rng, "concrete", foot, 2.5, 0.5, 0.004, 0.5)
		f.pop()
	# cross-head at the apex, a lantern on its chain (the third line to (0, 1.88, 0.62))
	k.push_tint(Kit.GUNMETAL)
	k.box("grimy", apex + Vector3(0, -0.02, 0), Vector3(0.6, 0.22, 0.5), 0.03)
	k.box("grimy", apex + Vector3(0, -0.05, 0.3), Vector3(0.14, 0.1, 0.25), 0.01)
	k.pop_tint()
	for i in 6:
		var p := apex.lerp(Vector3(0, 1.95, 0.6), (i + 0.5) / 6.0)
		f.push_tint(Kit.GUNMETAL.lightened(0.1))
		f.push(Transform3D(Basis(Vector3.FORWARD, (i % 2) * PI / 2), p))
		f.lathe("steel", [Vector2(0.03, -0.035), Vector2(0.04, 0.0), Vector2(0.03, 0.035)], 6, true)
		f.pop()
		f.pop_tint()
	var lan := Vector3(0, 1.82, 0.625)
	k.push_tint(Kit.GUNMETAL.darkened(0.2))
	k.cyl("grimy", lan + Vector3(0, -0.02, 0), 0.12, 0.08, 0.1, 8)
	k.cyl("grimy", lan + Vector3(0, -0.3, 0), 0.1, 0.12, 0.06, 8)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.65, 0.3))
	k.cyl("glow_flicker", lan + Vector3(0, -0.25, 0), 0.07, 0.07, 0.2, 8)
	k.pop_tint()
	k.cyl("grimy_glass", lan + Vector3(0, -0.26, 0), 0.09, 0.09, 0.24, 8)
	# faded banners on the legs, cable along one leg
	for xs in [-1.0, 1.0]:
		var p0 := Vector3(xs * 2.5, 1.35, 0.0)
		var col := Color(0.55, 0.2, 0.15) if xs < 0 else Color(0.25, 0.35, 0.3)
		f.push_tint(PropKit.mute(col, 0.4))
		f.quad("cloth", p0 + Vector3(0, 0.5, -0.25), p0 + Vector3(0, 0.5, 0.25), p0 + Vector3(-xs * 0.05, -0.4, 0.22), p0 + Vector3(-xs * 0.05, -0.38, -0.24), -1.0)
		f.quad("cloth", p0 + Vector3(0, 0.5, 0.25), p0 + Vector3(0, 0.5, -0.25), p0 + Vector3(-xs * 0.05, -0.38, -0.24), p0 + Vector3(-xs * 0.05, -0.4, 0.22), -1.0)
		f.pop_tint()
	ArchKit.cable_bundle(f, rng, Vector3(-3.3, 0.7, 0.25), apex + Vector3(-0.2, -0.1, 0.2), 2, 0.1)
	var light := Kit.light(lan + Vector3(0, -0.45, 0), Color(1.0, 0.65, 0.35), 0.8, 4.0, 60.0)
	return {"visibility_end": 200.0, "detail_extras": [Kit.fine(f, "PORTIC", 60.0)], "extras": [light]}


# =====================================================================================================
# PRISON (M1_00, the prison block, 14.4 x 9.4 m): the original's battered walls (base 7.19 / top 6.56, front
# z -5, back +4.38), the 3.4 x 2.19 m gateway on the +Z face (6), and the mono-pitch roof slab (3.12 -> 4.38 m)
# overhanging into an entrance canopy to z 7.5 = a forbidding concrete cell block: board-marked concrete with
# horizontal joints, slit windows with bars, a barred gate in the gateway with a guard lamp and keypad, the
# canopy on steel struts with floodlights, razor wire along the roof edge, cameras, warning plates, soot from
# vents, rust runs, dirt and sand banked against the walls.
static func prison(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M1_00"
	var wall := Kit.mpal(11, L, 0.6).lerp(Parts.CONCRETE.darkened(0.1), 0.6)
	var wall2 := Kit.mpal(12, L, 0.6).lerp(Parts.CONCRETE, 0.6)
	var roofc := Kit.mpal(14, L, 0.6).lerp(Color(0.35, 0.34, 0.33), 0.6)
	var under := Kit.mpal(9, L, 0.5).lerp(Color(0.25, 0.24, 0.25), 0.6)
	var f := Kit.kit()
	var B := [Vector3(-7.188, 0, -5.0), Vector3(7.188, 0, -5.0), Vector3(7.188, 0, 4.375), Vector3(-7.188, 0, 4.375)]
	var T := [Vector3(-6.562, 3.125, -4.375), Vector3(6.562, 3.125, -4.375), Vector3(6.562, 3.125, 4.375), Vector3(-6.562, 3.125, 4.375)]
	var ctr := Vector3(0, 1.5, 0)
	# walls (front, sides) as battered slabs; the +Z face around the gateway
	var faces := [[0, 1], [1, 2], [3, 0]]
	for fc in faces:
		var a: Vector3 = B[fc[0]]
		var b: Vector3 = B[fc[1]]
		var c: Vector3 = T[fc[1]]
		var d: Vector3 = T[fc[0]]
		k.push_tint(wall if fc[0] != 1 else wall2)
		k.tri_out("concrete", a, b, c, ctr, 0.0)
		k.tri_out("concrete", a, c, d, ctr, 0.0)
		k.pop_tint()
	# +Z face: wall with the gateway (x +-1.69, up to 2.19)
	k.push_tint(wall2)
	var zf := 4.375
	k.quad("concrete", Vector3(-7.188, 0, zf), Vector3(-1.688, 0, zf), Vector3(-1.688, 3.125, zf), Vector3(-6.562, 3.125, zf), -1.0, false)
	k.quad("concrete", Vector3(1.688, 0, zf), Vector3(7.188, 0, zf), Vector3(6.562, 3.125, zf), Vector3(1.688, 3.125, zf), -1.0, false)
	k.quad("concrete", Vector3(-1.688, 2.188, zf), Vector3(1.688, 2.188, zf), Vector3(1.688, 3.125, zf), Vector3(-1.688, 3.125, zf), -1.0, false)
	k.pop_tint()
	# gateway reveal (a short passage into the dark) and the barred gate
	k.push_tint(under.darkened(0.3))
	k.box("concrete", Vector3(0, 1.094, zf - 0.6), Vector3(3.375, 2.19, 0.05), 0.0)
	k.pop_tint()
	k.push_tint(wall.darkened(0.2))
	for xs in [-1.0, 1.0]:
		k.box("concrete", Vector3(xs * 1.72, 1.094, zf - 0.3), Vector3(0.06, 2.19, 0.6), 0.0)
	k.box("concrete", Vector3(0, 2.22, zf - 0.3), Vector3(3.44, 0.06, 0.6), 0.0)
	k.pop_tint()
	k.push_tint(Kit.GUNMETAL.darkened(0.1))
	for i in 15:
		k.cyl("grimy", Vector3(-1.55 + i * 0.22, 0, zf - 0.15), 0.025, 0.025, 2.17, 6)
	for y in [0.15, 1.0, 1.9]:
		k.box("grimy", Vector3(0, y, zf - 0.15), Vector3(3.3, 0.08, 0.06), 0.01)
	k.pop_tint()
	# roof: mono-pitch slab (the original's 12..17), its underside, fascia
	var R := [Vector3(-8.438, 3.125, -4.375), Vector3(8.438, 3.125, -4.375), Vector3(8.438, 4.375, 7.5), Vector3(-8.438, 4.375, 7.5)]
	k.push_tint(roofc)
	k.quad("concrete", R[0], R[3], R[2], R[1], -1.0, false)
	k.pop_tint()
	k.push_tint(under)
	k.quad("concrete", Vector3(-8.438, 3.0, -4.375), Vector3(8.438, 3.0, -4.375), Vector3(8.438, 3.125, 7.5), Vector3(-8.438, 3.125, 7.5), -1.0, false)
	k.pop_tint()
	k.push_tint(roofc.darkened(0.15))
	for xs in [-1.0, 1.0]:
		k.tri_out("concrete", Vector3(xs * 8.438, 3.0, -4.375), Vector3(xs * 8.438, 4.375, 7.5), Vector3(xs * 8.438, 3.125, 7.5), Vector3(0, 3.5, 2), 0.0)
		k.tri_out("concrete", Vector3(xs * 8.438, 3.0, -4.375), Vector3(xs * 8.438, 3.125, -4.375), Vector3(xs * 8.438, 4.375, 7.5), Vector3(0, 3.5, 2), 0.0)
	k.box("concrete", Vector3(0, 3.75, 7.5), Vector3(16.876, 1.25, 0.12), 0.02)
	k.box("concrete", Vector3(0, 3.06, -4.375), Vector3(16.876, 0.14, 0.12), 0.02)
	k.pop_tint()
	# canopy struts, floodlights under the canopy and on the corners
	for xs in [-1.0, 1.0]:
		for zz in [5.5, 7.2]:
			k.push_tint(Kit.GUNMETAL)
			k.beam("grime_steel", Vector3(xs * 3.0, 0, zz), Vector3(xs * 3.0, 3.1 + (zz + 4.375) / 11.875 * 1.25 - 0.05, zz), 0.16, 0.16, 0.02)
			k.pop_tint()
		Kit.lamp(f, Vector3(xs * 2.0, 3.6, 6.0), Vector3.DOWN, Color(1.0, 0.92, 0.75), 0.18, "glow" if xs < 0 else "glow_flicker")
		for zz in [-4.4, 4.4]:
			Kit.lamp(f, Vector3(xs * 7.0, 2.9, zz + signf(zz) * 0.05), Vector3(0, -0.4, signf(zz)).normalized(), Color(1.0, 0.95, 0.85), 0.12, "glow")
	# slit windows with bars on the walls (front / sides) and the +Z face
	for fc in faces:
		var a: Vector3 = B[fc[0]]
		var b: Vector3 = B[fc[1]]
		var c: Vector3 = T[fc[1]]
		var d: Vector3 = T[fc[0]]
		var n: Vector3 = (b - a).cross(d - a).normalized()
		if n.dot((a + c) * 0.5 - ctr) < 0.0:
			n = -n
		var mid_lo: Vector3 = (a + b) * 0.5
		var mid_hi: Vector3 = (c + d) * 0.5
		var upv := (mid_hi - mid_lo).normalized()
		var w := a.distance_to(b)
		var xf := Transform3D(Basis((b - a).normalized(), upv, n), mid_lo)
		if n.dot((b - a).normalized().cross(upv)) < 0.0:
			xf = Transform3D(Basis((a - b).normalized(), upv, n), mid_lo)
		var cnt := int(w / 2.4)
		for i in cnt:
			var x := -w * 0.5 + (i + 0.5) * w / cnt
			k.push(xf)
			k.push_tint(Color(0.04, 0.04, 0.05))
			PropKit.flat(k, "concrete", x - 0.12, 1.9, x + 0.12, 2.6, 0.004)
			k.pop_tint()
			k.push_tint(Kit.GUNMETAL)
			for bi in 3:
				k.box("grimy", Vector3(x - 0.08 + bi * 0.08, 2.25, 0.02), Vector3(0.025, 0.72, 0.025))
			k.box("concrete", Vector3(x, 1.86, 0.05), Vector3(0.36, 0.06, 0.1), 0.01)
			k.pop_tint()
			k.pop()
			f.push(xf)
			ArchKit.streak(f, rng, "concrete", wall, ArchKit.RUST, x, 1.83, rng.randf_range(0.5, 1.2), 0.18, 0.006, 0.6)
			f.pop()
		f.push(xf)
		_weather(f, rng, "concrete", wall, w * 0.95, mid_lo.distance_to(mid_hi), 0.004, 1.2)
		# horizontal board joints
		f.push_tint(wall.darkened(0.25))
		for j in 3:
			PropKit.flat(f, "concrete", -w * 0.48, 0.8 + j * 0.8, w * 0.48, 0.81 + j * 0.8, 0.003)
		f.pop_tint()
		f.pop()
	# +Z face details: plate, keypad, guard lamp, camera, graffiti
	f.push(PropKit.plane_xf(Vector3(0, 0, zf + 0.002), Vector3.RIGHT, Vector3.BACK))
	ArchKit.keypad(f, 2.2, 1.2, 0.0)
	ArchKit.lamp(f, 0.0, 2.5, 0.0, 0)
	ArchKit.hazard_sign(f, -2.6, 1.6, 0.35, 0.004)
	ArchKit.stencil_digits(f, "07", 2.6, 2.4, 0.3, 0.004)
	ArchKit.graffiti(f, rng, -4.5, 1.1, 1.8, 0.8, 0.005, 2)
	_weather(f, rng, "concrete", wall2, 13.5, 2.9, 0.004, 1.0)
	f.pop()
	for xs in [-1.0, 1.0]:
		var cam := Vector3(xs * 6.4, 2.95, 4.45)
		f.push_tint(Color(0.55, 0.55, 0.52))
		f.box("grimy", cam + Vector3(0, -0.08, 0.15), Vector3(0.12, 0.12, 0.3), 0.02)
		f.pop_tint()
		Kit.lamp(f, cam + Vector3(0, -0.08, 0.31), Vector3.BACK, Color(1.0, 0.2, 0.1), 0.012, "glow_blink")
	# razor wire along the roof's low back edge and the sides, vent stacks on the roof
	for i in 30:
		var x := -8.2 + i * 0.565
		var c0 := Vector3(x, 3.32, -4.25)
		f.push_tint(Color(0.45, 0.45, 0.43))
		f.push(Transform3D(Basis(Vector3.RIGHT, 0.0), c0))
		f.lathe("steel", [Vector2(0.17, -0.01), Vector2(0.18, 0.0), Vector2(0.17, 0.01)], 8, true)
		f.pop()
		f.pop_tint()
	for i in 3:
		var p := Vector3(-5.0 + i * 5.0, 3.15 + (i * 0.3), -1.0 + i * 1.2)
		ArchKit.vent_stack(k, p + Vector3(0, (p.z + 4.375) / 11.875 * 1.25, 0), 0.18, 0.7)
	# sand banked against the walls, debris
	for fc in faces:
		var a: Vector3 = B[fc[0]]
		var b: Vector3 = B[fc[1]]
		var n: Vector3 = ((a + b) * 0.5).normalized()
		n.y = 0
		ArchKit.sand_drift(f, rng, a, b, n.normalized(), 0.8, 0.35, Kit.DUST)
	ArchKit.debris(f, rng, Vector3(0, 0, 6.0), 3.0, 14, [])
	var light := Kit.light(Vector3(0, 3.0, 6.2), Color(1.0, 0.9, 0.75), 1.2, 7.0, 80.0)
	return {"visibility_end": 400.0, "detail_extras": [Kit.fine(f, "PRISON", 70.0)], "extras": [light]}


# =====================================================================================================
# RESERVE (M4_00, a reservoir tank on stilts, 3.75 m wide, 5 m tall): the original's hopper (0.62 m square at
# 1.88 m -> 3.75 m at 3.12 m), the box tank (3.12 .. 4.38 m), its bevelled lid to 5 m, and four legs from the
# corners at 1.56 m out = a riveted steel water tank: welded panels with rivet rows, rust blooms and runs, the
# hopper's outlet valve and pipe down to the ground, legs with cross bracing and footings, a ladder and a
# catwalk with a railing, a hatch and vent on the lid, a level gauge, dripping stains on the ground.
static func reserve(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M4_00"
	var cols := [Kit.mpal(4, L, 0.45), Kit.mpal(5, L, 0.45), Kit.mpal(6, L, 0.45), Kit.mpal(7, L, 0.45)]
	var steel := Color(0.45, 0.4, 0.33)
	var f := Kit.kit()
	var tank_c := Vector3(0, 3.75, 0)
	# box tank shell
	k.push_tint((cols[1] as Color).lerp(steel, 0.45))
	k.box("paint_panel", tank_c, Vector3(3.75, 1.25, 3.75), 0.03)
	k.pop_tint()
	# hopper (frustum 3.75 -> 0.62 square) and lid bevel (3.75 -> 2.5 at 5 m)
	var hop := [Vector3(-1.875, 3.125, -1.875), Vector3(1.875, 3.125, -1.875), Vector3(1.875, 3.125, 1.875), Vector3(-1.875, 3.125, 1.875)]
	var hb := [Vector3(-0.312, 1.875, -0.312), Vector3(0.312, 1.875, -0.312), Vector3(0.312, 1.875, 0.312), Vector3(-0.312, 1.875, 0.312)]
	var lid := [Vector3(-1.25, 5.0, -1.25), Vector3(1.25, 5.0, -1.25), Vector3(1.25, 5.0, 1.25), Vector3(-1.25, 5.0, 1.25)]
	for i in 4:
		var j := (i + 1) % 4
		k.push_tint((cols[(i + 2) % 4] as Color).lerp(steel, 0.4))
		k.tri_out("paint_panel", hop[i], hop[j], hb[j], Vector3(0, 3.0, 0), 0.0)
		k.tri_out("paint_panel", hop[i], hb[j], hb[i], Vector3(0, 3.0, 0), 0.0)
		k.tri_out("paint_panel", (hop[i] as Vector3) + Vector3(0, 1.25, 0), (hop[j] as Vector3) + Vector3(0, 1.25, 0), lid[j], Vector3(0, 4.0, 0), 0.0)
		k.tri_out("paint_panel", (hop[i] as Vector3) + Vector3(0, 1.25, 0), lid[j], lid[i], Vector3(0, 4.0, 0), 0.0)
		k.pop_tint()
	k.push_tint((cols[0] as Color).lerp(steel, 0.4))
	k.poly("paint_panel", [lid[0], lid[3], lid[2], lid[1]])
	k.pop_tint()
	# rivet rows on the tank band
	for i in 4:
		var a := TAU * i / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		for y in [3.18, 3.75, 4.32]:
			PropKit.bolt_row(f, d * 1.885 + side * 1.8 + Vector3(0, y, 0), d * 1.885 - side * 1.8 + Vector3(0, y, 0), 16, 0.022)
		f.push(PropKit.plane_xf(d * 1.877 + Vector3(0, 3.125, 0), side, d))
		for s in 4:
			ArchKit.streak(f, rng, "paint_panel", steel, ArchKit.RUST, rng.randf_range(-1.6, 1.6), 1.2, rng.randf_range(0.6, 1.5), 0.2, 0.004, 0.7)
		PropKit.blotch(f, "rust", rng.randf_range(-1.2, 1.2), rng.randf_range(0.3, 0.9), 0.2, rng, Kit.RUST, 0.005)
		if i == 0:
			ArchKit.stencil_digits(f, "R4", 0.0, 0.62, 0.45, 0.006)
			PropKit.gauge(f, 1.2, 0.62, 0.12, rng, 0.0)
		f.pop()
	# outlet valve and pipe from the hopper to the ground
	k.push_tint(Kit.GUNMETAL)
	k.cyl("steel", Vector3(0, 1.55, 0), 0.12, 0.12, 0.32, 10)
	k.pop_tint()
	k.push_tint(Color(0.55, 0.12, 0.08))
	k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 1.7, 0.0)))
	k.cyl("steel", Vector3(0, -0.15, 0), 0.18, 0.18, 0.04, 10)
	k.pop()
	k.pop_tint()
	Parts.pipe(k, [Vector3(0, 1.55, 0), Vector3(0, 0.6, 0), Vector3(0.6, 0.3, 0), Vector3(0.9, 0.05, 0)], 0.09, Color(0.4, 0.3, 0.22), "steel", true)
	# legs (the original's 4 lines) with bracing and footings
	var legs := [Vector3(1.562, 0, -1.562), Vector3(1.562, 0, 1.562), Vector3(-1.562, 0, -1.562), Vector3(-1.562, 0, 1.562)]
	var tops := [Vector3(1.875, 3.125, -1.875), Vector3(1.875, 3.125, 1.875), Vector3(-1.875, 3.125, -1.875), Vector3(-1.875, 3.125, 1.875)]
	k.push_tint(steel.darkened(0.3))
	for i in 4:
		k.beam("grime_steel", legs[i], tops[i], 0.14, 0.14, 0.01)
	var order := [0, 1, 3, 2]
	for i in 4:
		var a: int = order[i]
		var b: int = order[(i + 1) % 4]
		var la: Vector3 = legs[a]
		var lb: Vector3 = legs[b]
		var ta: Vector3 = tops[a]
		var tb: Vector3 = tops[b]
		k.rod("grime_steel", la.lerp(ta, 0.1), lb.lerp(tb, 0.55), 0.03, 5)
		k.rod("grime_steel", lb.lerp(tb, 0.1), la.lerp(ta, 0.55), 0.03, 5)
		k.beam("grime_steel", la.lerp(ta, 0.6), lb.lerp(tb, 0.6), 0.08, 0.08, 0.008)
	k.pop_tint()
	for l in legs:
		k.push_tint(Parts.CONCRETE.darkened(0.3))
		k.box("concrete", (l as Vector3) + Vector3(0, 0.1, 0), Vector3(0.5, 0.2, 0.5), 0.03)
		k.pop_tint()
		PropKit.bolt_row(f, (l as Vector3) + Vector3(-0.18, 0.21, -0.18), (l as Vector3) + Vector3(0.18, 0.21, 0.18), 2, 0.03)
	# ladder up one leg face to a catwalk around the tank, railing, lid hatch and vent
	var lad := Vector3(1.6, 0, 0.0)
	f.push_tint(Kit.GUNMETAL)
	for zs in [-0.22, 0.22]:
		f.rod("steel", lad + Vector3(0, 0.3, zs), Vector3(1.95, 3.1, zs), 0.02, 5)
	for i in 14:
		var t := (i + 0.5) / 14.0
		var p := (lad + Vector3(0, 0.3, 0)).lerp(Vector3(1.95, 3.1, 0), t)
		f.rod("steel", p + Vector3(0, 0, -0.22), p + Vector3(0, 0, 0.22), 0.012, 4)
	f.pop_tint()
	k.push_tint(Kit.GUNMETAL.lightened(0.05))
	k.box("grime_steel", Vector3(0, 3.1, 0), Vector3(4.4, 0.05, 4.4), 0.005)
	k.pop_tint()
	ArchKit.railing(k, [Vector3(-2.15, 3.12, -2.15), Vector3(2.15, 3.12, -2.15), Vector3(2.15, 3.12, 2.15), Vector3(-2.15, 3.12, 2.15), Vector3(-2.15, 3.12, -2.15)], 0.9, Kit.mpal(7, L, 0.5))
	k.push_tint(Kit.GUNMETAL)
	k.cyl("steel", Vector3(0.5, 5.0, 0.3), 0.3, 0.3, 0.1, 12)
	k.pop_tint()
	ArchKit.vent_stack(k, Vector3(-0.5, 5.0, -0.4), 0.12, 0.5)
	# drips and a damp patch on the ground under the outlet
	f.push(PropKit.plane_xf(Vector3(0.9, 0.006, 0), Vector3.RIGHT, Vector3.UP))
	PropKit.blotch(f, "grimy", 0.0, 0.0, 0.6, rng, Color(0.2, 0.17, 0.13), 0.0)
	f.pop()
	Kit.skirt(f, rng, Vector3.ZERO, 2.0, 2.0, Kit.DUST, 0.4)
	return {"visibility_end": 350.0, "detail_extras": [Kit.fine(f, "RESERVE", 70.0)]}


# =====================================================================================================
# TECHTOUR (M4_00, the tech tower, 11.25 x 12.5 m, 12.5 m tall): the original's stepped "tree": a base hall
# (1.88 m) with a 2.5 m gate on the -Z face, an armoured frustum to a 3 m square at 6.25 m, a ledge out to
# 5.25 m and the spire to 12.5 m = a fortified communications tower: panelled armour with seams and rivets,
# a blast gate with hazard frame and lamps, vents and louvres on the hall, a window band on the frustum, a
# gallery on the ledge with railings and dishes, the spire with antenna mast and a red beacon, cable runs,
# soot from the vents, rust runs, sand drifts.
static func techtour(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M4_00"
	var hall := Kit.mpal(13, L, 0.5).lerp(Color(0.5, 0.45, 0.38), 0.45)
	var armour := Kit.mpal(12, L, 0.5).lerp(Color(0.45, 0.4, 0.34), 0.45)
	var spire := Kit.mpal(11, L, 0.5).lerp(Color(0.4, 0.36, 0.3), 0.45)
	var dark := Kit.mpal(10, L, 0.5).darkened(0.2)
	var f := Kit.kit()
	# base hall
	k.push_tint(hall)
	k.box("paint_panel", Vector3(0, 0.9375, 0), Vector3(11.25, 1.875, 12.5), 0.04)
	k.pop_tint()
	# gate on -Z (x +-1.25, to 1.875): recess, blast door, hazard frame
	k.push_tint(Color(0.06, 0.06, 0.06))
	k.box("grimy", Vector3(0, 0.9, -6.25), Vector3(2.5, 1.8, 0.02), 0.0)
	k.pop_tint()
	k.push_tint(dark)
	k.box("hull", Vector3(0, 0.88, -6.27), Vector3(2.4, 1.74, 0.06), 0.01)
	k.pop_tint()
	f.push(PropKit.plane_xf(Vector3(0, 0, -6.31), Vector3.LEFT, Vector3.FORWARD))
	PropKit.stripes(f, -1.35, 1.78, 2.7, 0.1, 0.004)
	for xs in [-1.0, 1.0]:
		PropKit.stripes(f, xs * 1.3 - 0.05, 0.0, 0.1, 1.78, 0.004)
		ArchKit.lamp(f, xs * 1.8, 1.5, 0.0, 0 if xs < 0 else 2)
	ArchKit.keypad(f, 2.0, 1.0, 0.0)
	ArchKit.stencil_digits(f, "12", 0.0, 1.2, 0.3, 0.07)
	f.pop()
	# hall walls: vents / louvres, conduits, weathering, sand
	for i in 4:
		var a := TAU * i / 4.0 - PI * 0.5
		var d := Vector3(cos(a), 0, sin(a))
		d = Vector3(roundf(d.x), 0, roundf(d.z))
		var half := 5.625 if absf(d.x) > 0.5 else 6.25
		var wl := 12.5 if absf(d.x) > 0.5 else 11.25
		var xf := PropKit.plane_xf(d * (half + 0.002), Vector3(-d.z, 0, d.x), d)
		f.push(xf)
		for v in 3:
			var x := -wl * 0.35 + v * wl * 0.35
			if i == 0 and absf(x) < 2.0:
				continue
			PropKit.grille(f, x, 1.2, 1.0, 0.4, 0.0)
			ArchKit.smudge(f, rng, "paint_panel", hall, ArchKit.SOOT, x, 1.6, 0.6, 0.25, 0.002, 0.7)
		_weather(f, rng, "paint_panel", hall, wl * 0.95, 1.85, 0.004, 1.0)
		f.pop()
		ArchKit.sand_drift(f, rng, d * half + Vector3(-d.z, 0, d.x) * wl * 0.45, d * half - Vector3(-d.z, 0, d.x) * wl * 0.45, d, 0.9, 0.4, Kit.DUST)
	# frustum 1.875 -> 6.25 (5.625 x 6.25 -> 3 x 3): armour faces + seams + a window band
	var lo := [Vector3(-5.625, 1.875, -6.25), Vector3(5.625, 1.875, -6.25), Vector3(5.625, 1.875, 6.25), Vector3(-5.625, 1.875, 6.25)]
	var hi := [Vector3(-3, 6.25, -3), Vector3(3, 6.25, -3), Vector3(3, 6.25, 3), Vector3(-3, 6.25, 3)]
	var c1 := Vector3(0, 3.5, 0)
	for i in 4:
		var j := (i + 1) % 4
		k.push_tint(armour.darkened(0.04 * i))
		k.tri_out("paint_panel", lo[i], lo[j], hi[j], c1, 0.0)
		k.tri_out("paint_panel", lo[i], hi[j], hi[i], c1, 0.0)
		k.pop_tint()
		var a: Vector3 = lo[i]
		var b: Vector3 = lo[j]
		var n := (b - a).cross((hi[i] as Vector3) - a).normalized()
		if n.dot((a + b) * 0.5 - c1) < 0.0:
			n = -n
		# window band at 2/3 height
		var wa: Vector3 = (lo[i] as Vector3).lerp(hi[i], 0.62)
		var wb: Vector3 = (lo[j] as Vector3).lerp(hi[j], 0.62)
		var wa2: Vector3 = (lo[i] as Vector3).lerp(hi[i], 0.72)
		var wb2: Vector3 = (lo[j] as Vector3).lerp(hi[j], 0.72)
		k.push_tint(Color(0.9, 0.7, 0.35))
		k.quad("window", wa.lerp(wb, 0.12) + n * 0.01, wb.lerp(wa, 0.12) + n * 0.01, wb2.lerp(wa2, 0.12) + n * 0.01, wa2.lerp(wb2, 0.12) + n * 0.01, -1.0)
		k.pop_tint()
		k.push_tint(Kit.GUNMETAL)
		k.beam("grimy", wa.lerp(wb, 0.1) + n * 0.03, wb.lerp(wa, 0.1) + n * 0.03, 0.08, 0.06, 0.01, n)
		k.beam("grimy", wa2.lerp(wb2, 0.1) + n * 0.03, wb2.lerp(wa2, 0.1) + n * 0.03, 0.08, 0.06, 0.01, n)
		k.pop_tint()
		# seams / rivets up the face
		for s in 4:
			var t := 0.2 + s * 0.2
			PropKit.bolt_row(f, (lo[i] as Vector3).lerp(lo[j], t) + n * 0.01, (hi[i] as Vector3).lerp(hi[j], t) + n * 0.01, 10, 0.03)
		f.push(PropKit.plane_xf((a + b) * 0.5 + n * 0.006, b - a, n))
		_weather(f, rng, "paint_panel", armour, a.distance_to(b) * 0.85, 2.8, 0.004, 0.8, false)
		f.pop()
	# ledge at 6.25: deck ring out to 5.25 m with a railing, lights, dishes
	k.push_tint(dark)
	k.box("grime_steel", Vector3(0, 6.2, 0), Vector3(10.5, 0.12, 10.5), 0.02)
	k.pop_tint()
	k.push_tint(Kit.GUNMETAL)
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		var d := Vector3(cos(a), 0, sin(a)) * 1.414
		k.beam("grime_steel", d * 2.0 + Vector3(0, 4.9, 0), d * 3.5 + Vector3(0, 6.14, 0), 0.14, 0.14, 0.01)
	k.pop_tint()
	ArchKit.railing(k, [Vector3(-5.2, 6.26, -5.2), Vector3(5.2, 6.26, -5.2), Vector3(5.2, 6.26, 5.2), Vector3(-5.2, 6.26, 5.2), Vector3(-5.2, 6.26, -5.2)], 1.0, Kit.mpal(7, L, 0.5))
	for i in 2:
		var p := Vector3(-3.8 + i * 7.6, 6.26, 3.8 - i * 7.6)
		k.push_tint(Color(0.6, 0.58, 0.55))
		k.cyl("grime_steel", p, 0.08, 0.08, 0.9, 8)
		k.push(Transform3D(Basis(Vector3.RIGHT, -0.8) * Basis(Vector3.UP, i * PI), p + Vector3(0, 0.9, 0)))
		k.lathe("grimy", [Vector2(0.0, 0.0), Vector2(0.4, 0.1), Vector2(0.65, 0.28)], 16, true)
		k.pop()
		k.pop_tint()
	# spire 6.25 -> 12.5 from the 5.25 square
	var sb := [Vector3(-5.25, 6.25, -5.25), Vector3(5.25, 6.25, -5.25), Vector3(5.25, 6.25, 5.25), Vector3(-5.25, 6.25, 5.25)]
	var apex := Vector3(0, 12.5, 0)
	for i in 4:
		var j := (i + 1) % 4
		k.push_tint(spire.darkened(0.04 * i))
		k.tri_out("paint_panel", sb[i], sb[j], apex, Vector3(0, 8, 0), 0.0)
		k.pop_tint()
		var a: Vector3 = sb[i]
		var b: Vector3 = sb[j]
		var n := (b - a).cross(apex - a).normalized()
		if n.dot((a + b + apex) / 3.0 - Vector3(0, 8, 0)) < 0.0:
			n = -n
		for s in 3:
			var t := 0.25 + s * 0.25
			PropKit.bolt_row(f, a.lerp(b, t) + n * 0.01, apex.lerp(a.lerp(b, t), 0.08) + n * 0.01, 12, 0.03)
		k.push_tint(Kit.GUNMETAL.darkened(0.1))
		k.beam("grime_steel", a + n * 0.03, apex + n * 0.03, 0.12, 0.08, 0.01, n)
		k.pop_tint()
		f.push(PropKit.plane_xf((a + b) * 0.5 + n * 0.005 + Vector3(0, 0.0, 0), b - a, n))
		ArchKit.streaks(f, rng, "paint_panel", spire, ArchKit.RUST, -3.0, 3.0, 4.5, 2.5, 5, 0.004, 0.6)
		f.pop()
	# antenna mast and beacon at the apex
	k.push_tint(Kit.GUNMETAL)
	k.cyl("steel", apex - Vector3(0, 0.4, 0), 0.12, 0.05, 0.9, 8)
	k.rod("steel", apex + Vector3(-0.3, 0.3, 0), apex + Vector3(0.3, 0.3, 0), 0.02, 4)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.15, 0.1))
	k.sphere("glow_blink", apex + Vector3(0, 0.55, 0), Vector3.ONE * 0.08, 3, 8)
	k.pop_tint()
	# cable runs from the hall to the ledge
	ArchKit.cable_bundle(f, rng, Vector3(4.5, 1.9, -5.0), Vector3(2.6, 6.1, -2.6), 3, 0.15)
	ArchKit.debris(f, rng, Vector3(0, 0, -8.0), 3.0, 12, [])
	var light := Kit.light(Vector3(0, 2.2, -7.0), Color(1.0, 0.85, 0.6), 1.0, 6.0, 90.0)
	return {"visibility_end": 600.0, "detail_extras": [Kit.fine(f, "TECHTOUR", 90.0)], "extras": [light]}


# =====================================================================================================
# TENTE (M2_00, three tents, 7.5 x 6.25 m, ridge 2.81 m): the original's ridge (shorter at the front, -3.12),
# roof slopes to the 1.25 m eaves, the side walls raking out to the ground (+-1.88), the front with its door
# (z +-0.62 up to 1.25) and the four guy lines = a patched canvas field tent: canvas sagging between frame
# poles, patches and seams, a rolled-up door flap, ridge pole ends, guy ropes to pegs, sandbags along the
# foot, a lantern, crates and a water can by the door, dust on the canvas, mud at the hem.
static func tente(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M2_00"
	var can1 := Kit.mpal(11, L, 0.6).lerp(Color(0.5, 0.48, 0.38), 0.6)
	var can2 := Kit.mpal(10, L, 0.6).lerp(Color(0.42, 0.4, 0.32), 0.6)
	var can3 := Kit.mpal(13, L, 0.6).lerp(Color(0.55, 0.52, 0.42), 0.6)
	var f := Kit.kit()
	var rf := Vector3(-3.125, 2.812, 0)
	var rb := Vector3(3.75, 2.812, 0)
	var e := [Vector3(-3.75, 1.25, -2.188), Vector3(3.75, 1.25, -2.188), Vector3(3.75, 1.25, 2.188), Vector3(-3.75, 1.25, 2.188)]
	var g := [Vector3(-3.75, 0, -1.875), Vector3(3.75, 0, -1.875), Vector3(3.75, 0, 1.875), Vector3(-3.75, 0, 1.875)]
	var ctr := Vector3(0.2, 1.2, 0)
	# canvas panels as a sagging grid (both sides so the inside is closed too)
	var sheet := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, sag: float, nu: int, nv: int) -> void:
		for i in nu:
			for j in nv:
				var u0 := float(i) / nu
				var u1 := float(i + 1) / nu
				var v0 := float(j) / nv
				var v1 := float(j + 1) / nv
				var P := func(u: float, v: float) -> Vector3:
					var p: Vector3 = a.lerp(b, u).lerp(d.lerp(c, u), v)
					var s := sin(u * PI) * sin(v * PI) * sag
					return p + (p - ctr).normalized() * -s
				var tint := col.darkened(rng.randf_range(0.0, 0.08))
				if rng.randf() < 0.06:
					tint = col.lerp(Color(0.3, 0.3, 0.25), 0.4)
				k.push_tint(tint)
				k.quad("cloth", P.call(u0, v0), P.call(u1, v0), P.call(u1, v1), P.call(u0, v1), -1.0)
				k.quad("cloth", P.call(u0, v0), P.call(u0, v1), P.call(u1, v1), P.call(u1, v0), -1.0)
				k.pop_tint()
	sheet.call(e[0], e[1], rb, rf, can1, 0.12, 5, 3)
	sheet.call(e[3], e[2], rb, rf, can1.darkened(0.05), 0.12, 5, 3)
	sheet.call(g[0], g[1], e[1], e[0], can2, 0.06, 5, 2)
	sheet.call(g[3], g[2], e[2], e[3], can2.darkened(0.05), 0.06, 5, 2)
	sheet.call(g[1], g[2], e[2], e[1], can3, 0.04, 3, 1)
	k.push_tint(can3)
	k.tri("cloth", e[1], e[2], rb)
	k.tri("cloth", e[1], rb, e[2])
	k.tri("cloth", e[0], rf, e[3])
	k.tri("cloth", e[0], e[3], rf)
	k.pop_tint()
	# front wall panels beside the door (z +-0.62), the door hole dark, the flap rolled up
	for zs in [-1.0, 1.0]:
		sheet.call(g[0] if zs < 0 else g[3], Vector3(-3.75, 0, zs * 0.625), Vector3(-3.75, 1.25, zs * 0.625), e[0] if zs < 0 else e[3], can3, 0.03, 2, 2)
	k.push_tint(Color(0.04, 0.04, 0.035))
	k.quad("cloth", Vector3(-3.6, 0.0, -0.625), Vector3(-3.6, 0.0, 0.625), Vector3(-3.6, 1.25, 0.625), Vector3(-3.6, 1.25, -0.625), -1.0)
	k.pop_tint()
	k.push_tint(can3.darkened(0.15))
	k.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(-3.78, 1.18, 0)))
	k.cyl("cloth", Vector3(0, -0.66, 0), 0.08, 0.08, 1.32, 8)
	k.pop()
	k.pop_tint()
	# frame poles: ridge pole, the front / back uprights, eave poles
	k.push_tint(Color(0.32, 0.26, 0.2))
	k.rod("organic", rf + Vector3(-0.2, 0.03, 0), rb + Vector3(0.2, 0.03, 0), 0.04, 6)
	k.rod("organic", Vector3(-3.3, 0, 0), rf, 0.04, 6)
	k.rod("organic", Vector3(3.75, 0, 0), rb, 0.04, 6)
	for zs in [-1.0, 1.0]:
		k.rod("organic", Vector3(-3.85, 1.25, zs * 2.19), Vector3(3.85, 1.25, zs * 2.19), 0.025, 5)
	k.pop_tint()
	# guy ropes from the eave corners to pegs (the original's 4 lines), plus mid ones
	for i in 4:
		var a: Vector3 = e[i]
		var peg := Vector3(a.x, 0, signf(a.z) * 3.125)
		Kit.cable(f, a, peg, 0.008, 0.02, Color(0.55, 0.5, 0.4))
		f.push_tint(Color(0.3, 0.25, 0.18))
		f.box("organic", peg + Vector3(0, 0.05, 0), Vector3(0.04, 0.12, 0.04), 0.005)
		f.pop_tint()
	for xs in [-1.5, 0.0, 1.5]:
		for zs in [-1.0, 1.0]:
			Kit.cable(f, Vector3(xs, 1.25, zs * 2.19), Vector3(xs, 0, zs * 3.0), 0.007, 0.02, Color(0.55, 0.5, 0.4))
	# patches and seams on the roof, dust, mud at the hem
	for zs in [-1.0, 1.0]:
		var a: Vector3 = e[0] if zs < 0 else e[3]
		var b: Vector3 = e[1] if zs < 0 else e[2]
		var n := (b - a).cross(rf - a).normalized()
		if n.dot((a + rb) * 0.5 - ctr) < 0.0:
			n = -n
		f.push(PropKit.plane_xf((a + b) * 0.5 + (rf - a) * 0.5 + n * 0.02, b - a, n))
		for i in 4:
			PropKit.patch(f, rng.randf_range(-3.0, 3.0), rng.randf_range(-0.5, 0.5), rng.randf_range(0.3, 0.7), rng.randf_range(0.2, 0.5), can2.lerp(Color(0.5, 0.4, 0.3), 0.4), 0.0, "cloth", 0)
		for i in 5:
			PropKit.blotch(f, "cloth", rng.randf_range(-3.2, 3.2), rng.randf_range(-0.6, 0.6), rng.randf_range(0.2, 0.5), rng, Kit.DUST.darkened(0.2), 0.016)
		f.pop()
		var w0: Vector3 = g[0] if zs < 0 else g[3]
		var w1: Vector3 = g[1] if zs < 0 else g[2]
		var nw := Vector3(0, 0.3, zs).normalized()
		f.push(PropKit.plane_xf((w0 + w1) * 0.5 + nw * 0.02 + Vector3(0, 0.0, 0), w1 - w0, nw))
		ArchKit.base_stain(f, rng, "cloth", can2, ArchKit.DIRT, -3.6, 3.6, 0.35, 0.0, 0.8)
		f.pop()
		# sandbags along the foot
		for i in 9:
			var p: Vector3 = w0.lerp(w1, (i + 0.5) / 9.0) + Vector3(0, 0.08, zs * 0.12)
			f.push_tint(Color(0.55, 0.48, 0.35).darkened(rng.randf() * 0.2))
			f.sphere("cloth", p, Vector3(0.3, 0.09, 0.16), 4, 8)
			f.pop_tint()
	# by the door: crates, a water can, a lantern on the front pole
	ArchKit.crate(f, rng, Vector3(-4.3, 0.2, 1.2), Vector3(0.5, 0.4, 0.4), 0.3)
	ArchKit.crate(f, rng, Vector3(-4.25, 0.6, 1.2), Vector3(0.4, 0.3, 0.35), -0.2)
	f.push_tint(Color(0.3, 0.33, 0.25))
	f.box("grimy", Vector3(-4.1, 0.25, -1.1), Vector3(0.3, 0.5, 0.18), 0.03)
	f.pop_tint()
	Kit.lamp(f, Vector3(-3.4, 1.9, 0.0), Vector3.DOWN, Color(1.0, 0.7, 0.35), 0.06, "glow_flicker")
	Kit.skirt(f, rng, Vector3(-4.2, 0, 0), 1.0, 1.4, Kit.DIRT, 0.3)
	return {"visibility_end": 250.0, "detail_extras": [Kit.fine(f, "TENTE", 60.0)]}


# =====================================================================================================
# TOUR (M2_00, the lookout tower the level starts on; the original draws only its top, 4.38 .. 7.5 m): the
# deck (x -3.12 .. -0.62, z +-1.25), the boarding ramp sloping up to 5 m at x 3.12 and the peaked roof to 7.5 m
# = a timber-and-steel lookout: plank deck on joists with a railing, the roof on corner posts (pitched, patched
# sheet), a searchlight, a signal mast, the boarding ramp with side rails, and four braced legs down to
# concrete footings (thin, under the deck's footprint), rust, rot, bird mess.
static func tour(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M2_00"
	var wood := Kit.mpal(9, L, 0.5).lerp(Color(0.38, 0.3, 0.22), 0.6)
	var roofc := Kit.mpal(14, L, 0.5).lerp(Color(0.5, 0.5, 0.48), 0.5)
	var steel := Kit.mpal(8, L, 0.3).lerp(Kit.GUNMETAL, 0.6)
	var f := Kit.kit()
	var y := 4.375
	# deck: joists + planks
	k.push_tint(steel)
	k.box("grime_steel", Vector3(-1.875, y - 0.12, 0), Vector3(2.5, 0.2, 2.5), 0.01)
	k.pop_tint()
	for i in 12:
		var x := -3.05 + i * 0.21
		k.push_tint(wood.darkened(rng.randf_range(0.0, 0.3)))
		k.box("organic", Vector3(x, y - 0.0, 0), Vector3(0.19, 0.04, 2.48), 0.005)
		k.pop_tint()
	# legs to the ground with bracing, footings
	k.push_tint(steel)
	var lg := [Vector3(-3.0, 0, -1.15), Vector3(-0.75, 0, -1.15), Vector3(-0.75, 0, 1.15), Vector3(-3.0, 0, 1.15)]
	for i in 4:
		var a: Vector3 = lg[i]
		k.beam("grime_steel", a + Vector3(signf(a.x + 1.875) * 0.3, 0, signf(a.z) * 0.3), Vector3(a.x, y - 0.22, a.z), 0.14, 0.14, 0.01)
		var b: Vector3 = lg[(i + 1) % 4]
		for t in [0.25, 0.6]:
			k.rod("grime_steel", a.lerp(Vector3(a.x, y, a.z), t), b.lerp(Vector3(b.x, y, b.z), t + 0.3), 0.03, 4)
	k.pop_tint()
	for a in lg:
		k.push_tint(Parts.CONCRETE.darkened(0.3))
		k.box("concrete", (a as Vector3) + Vector3(signf((a as Vector3).x + 1.875) * 0.3, 0.1, signf((a as Vector3).z) * 0.3), Vector3(0.5, 0.2, 0.5), 0.03)
		k.pop_tint()
	# railing on the deck's -X half, roof posts and the pitched roof (apex (-0.375, 7.5))
	ArchKit.railing(k, [Vector3(-0.65, y, -1.2), Vector3(-3.1, y, -1.2), Vector3(-3.1, y, 1.2), Vector3(-0.65, y, 1.2)], 1.0, Kit.mpal(7, L, 0.5))
	var posts := [Vector3(-3.0, y, -1.06), Vector3(-1.125, y, -1.06), Vector3(-1.125, y, 1.06), Vector3(-3.0, y, 1.06)]
	k.push_tint(wood.darkened(0.2))
	for p in posts:
		k.beam("organic", p, (p as Vector3) + Vector3(0, 0.62 if (p as Vector3).x > -2 else 0.1, 0) + Vector3(0, 0.0, 0), 0.1, 0.1, 0.01)
	k.pop_tint()
	var apex := Vector3(-0.375, 7.5, 0)
	var rim := [Vector3(-3.125, 4.5, -0.938), Vector3(-1.125, 5.0, -1.062), Vector3(-1.125, 5.0, 1.062), Vector3(-3.125, 4.5, 0.938)]
	k.push_tint(steel)
	k.beam("grime_steel", posts[0], rim[0], 0.08, 0.08, 0.01)
	k.beam("grime_steel", posts[3], rim[3], 0.08, 0.08, 0.01)
	k.pop_tint()
	for i in 4:
		var j := (i + 1) % 4
		k.push_tint(roofc.darkened(0.05 * i))
		k.tri("grimy", rim[i], rim[j], apex)
		k.tri("grimy", rim[j], rim[i], apex)
		k.pop_tint()
		k.push_tint(Kit.GUNMETAL)
		k.rod("grime_steel", rim[i], apex, 0.035, 5)
		k.pop_tint()
	for i in 4:
		var j := (i + 1) % 4
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[j]
		var n := (b - a).cross(apex - a).normalized()
		if n.dot((a + b + apex) / 3.0 - Vector3(-1.8, 5.0, 0)) < 0.0:
			n = -n
		f.push(PropKit.plane_xf((a + b) * 0.5 + (apex - (a + b) * 0.5) * 0.35 + n * 0.01, b - a, n))
		ArchKit.streaks(f, rng, "grimy", roofc, ArchKit.RUST, -0.8, 0.8, 0.9, 1.0, 3, 0.002, 0.7)
		PropKit.patch(f, rng.randf_range(-0.4, 0.4), rng.randf_range(-0.3, 0.3), 0.4, 0.3, roofc.lerp(Color(0.5, 0.35, 0.25), 0.5), 0.0, "grimy", 2)
		f.pop()
	# boarding ramp to x 3.12 (the original's beak: 0.69 m wide at the end, rising to 5 m)
	var r0 := Vector3(-0.625, y, 0)
	var r1 := Vector3(3.125, 5.0, 0)
	k.push_tint(wood)
	Parts.hexa(k, "organic", [r0 + Vector3(0, -0.06, -1.06), r1 + Vector3(0, -0.06, -0.69), r1 + Vector3(0, -0.06, 0.69), r0 + Vector3(0, -0.06, 1.06),
		r0 + Vector3(0, 0.02, -1.06), r1 + Vector3(0, 0.02, -0.69), r1 + Vector3(0, 0.02, 0.69), r0 + Vector3(0, 0.02, 1.06)], 1.0)
	k.pop_tint()
	for i in 14:
		var t := (i + 0.5) / 14.0
		var p := r0.lerp(r1, t) + Vector3(0, 0.03, 0)
		f.push_tint(wood.darkened(0.25))
		f.box("organic", p, Vector3(0.04, 0.015, lerpf(2.0, 1.3, t)), 0.002)
		f.pop_tint()
	for zs in [-1.0, 1.0]:
		ArchKit.railing(k, [r0 + Vector3(0, 0, zs * 1.0), r1 + Vector3(0, 0, zs * 0.65)], 0.9, Kit.mpal(7, L, 0.5))
	# (no post under the ramp's end: user decision 2026-10-04, only the braced legs under the deck)
	# searchlight, signal mast through the apex
	k.push_tint(Kit.GUNMETAL)
	k.push(Transform3D(Basis(Vector3.BACK, -1.2), Vector3(-1.4, y + 1.05, 0.5)))
	k.cyl("grimy", Vector3(0, -0.15, 0), 0.16, 0.18, 0.35, 12)
	k.pop()
	k.rod("steel", apex, apex + Vector3(0, 0.5, 0), 0.03, 6)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.95, 0.85))
	k.push(Transform3D(Basis(Vector3.BACK, -1.2), Vector3(-1.4, y + 1.05, 0.5)))
	k.disc("glow", Vector3(0, 0.205, 0), 0.15, 12, true)
	k.pop()
	k.pop_tint()
	k.push_tint(Color(1.0, 0.2, 0.1))
	k.sphere("glow_blink", apex + Vector3(0, 0.52, 0), Vector3.ONE * 0.05, 3, 6)
	k.pop_tint()
	# bird mess / dirt on the deck, rot on planks
	f.push(PropKit.plane_xf(Vector3(-1.875, y + 0.022, 0), Vector3.RIGHT, Vector3.UP))
	for i in 8:
		PropKit.blotch(f, "organic", rng.randf_range(-1.1, 1.1), rng.randf_range(-1.1, 1.1), rng.randf_range(0.05, 0.2), rng, Color(0.75, 0.72, 0.62) if i % 2 else Color(0.2, 0.18, 0.12), 0.001)
	f.pop()
	Kit.skirt(f, rng, Vector3(-1.875, 0, 0), 1.6, 1.6, Kit.DUST, 0.4)
	return {"visibility_end": 450.0, "detail_extras": [Kit.fine(f, "TOUR", 70.0)]}


# =====================================================================================================
# TUNNEL -> TUNNEL1 (M2_00, the two portals of the fortress tunnel; morph: the two door leaves filling the
# 2.75 x 1.62 m passage slide aside to 0.19 m strips): a concrete portal 5 x 3.12 m (the facade on +Z, the
# flanks), the passage lined in steel, two armoured sliding leaves (moving parts) that slide into wall pockets,
# a hazard frame, lamps over the opening, a sign panel, cameras, soot and rust streaks, sand at the foot.
static func _tunnel(k: MeshKit, rng: RandomNumberGenerator, model: String, rest: float) -> Dictionary:
	var L := "M2_00"
	var conc := Kit.mpal(14, L, 0.6).lerp(Parts.CONCRETE, 0.55)
	var side := Kit.mpal(12, L, 0.6).lerp(Parts.CONCRETE.darkened(0.15), 0.55)
	var lining := Kit.mpal(9, L, 0.5).lerp(Color(0.3, 0.3, 0.3), 0.6)
	var leaf_c := Kit.mpal(11, L, 0.5).lerp(Color(0.38, 0.4, 0.38), 0.5)
	var f := Kit.kit()
	var z0 := 0.562
	# facade (+Z) around the opening, the flanks, the roof
	k.push_tint(conc)
	k.box("concrete", Vector3(-1.9375, 1.5625, 0), Vector3(1.125, 3.125, 1.124), 0.03)
	k.box("concrete", Vector3(1.9375, 1.5625, 0), Vector3(1.125, 3.125, 1.124), 0.03)
	k.box("concrete", Vector3(0, 2.375, 0), Vector3(2.75, 1.5, 1.124), 0.03)
	k.pop_tint()
	k.push_tint(side)
	for xs in [-1.0, 1.0]:
		k.box("concrete", Vector3(xs * 2.42, 1.56, 0), Vector3(0.16, 3.125, 1.2), 0.03)
	k.box("concrete", Vector3(0, 3.18, 0), Vector3(5.2, 0.14, 1.25), 0.03)
	k.pop_tint()
	# passage lining (ceiling at 1.62, walls) and the floor plate
	k.push_tint(lining)
	k.box("grime_steel", Vector3(0, 1.64, 0), Vector3(2.75, 0.04, 1.12), 0.0)
	for xs in [-1.0, 1.0]:
		k.box("grime_steel", Vector3(xs * 1.36, 0.81, 0), Vector3(0.03, 1.62, 1.12), 0.0)
	k.pop_tint()
	k.push_tint(Kit.GUNMETAL.darkened(0.2))
	k.box("steel", Vector3(0, 0.01, 0), Vector3(2.75, 0.02, 1.12), 0.0)
	k.box("steel", Vector3(0, 0.03, 0.25), Vector3(2.7, 0.03, 0.1), 0.004)
	k.pop_tint()
	# hazard frame and lamps on the facade, sign panel, cameras
	f.push(PropKit.plane_xf(Vector3(0, 0, z0 + 0.002), Vector3.RIGHT, Vector3.BACK))
	PropKit.stripes(f, -1.5, 1.62, 3.0, 0.12, 0.003)
	for xs in [-1.0, 1.0]:
		PropKit.stripes(f, xs * 1.44 - 0.06, 0.0, 0.12, 1.62, 0.003)
		ArchKit.lamp(f, xs * 1.0, 2.0, 0.0, 0 if xs < 0 else 1)
	k.push(PropKit.plane_xf(Vector3(0, 0, z0 + 0.002), Vector3.RIGHT, Vector3.BACK))
	k.push_tint(Color(0.08, 0.08, 0.08))
	k.box("grimy", Vector3(0, 2.65, 0.03), Vector3(1.6, 0.4, 0.06), 0.01)
	k.pop_tint()
	k.pop()
	ArchKit.stencil_digits(f, "T2", 0.0, 2.65, 0.26, 0.07, PropKit.STENCIL_Y)
	_weather(f, rng, "concrete", conc, 4.9, 3.1, 0.004, 1.0)
	ArchKit.graffiti(f, rng, -1.9, 1.0, 0.8, 0.6, 0.006, 1)
	f.pop()
	for xs in [-1.0, 1.0]:
		f.push(PropKit.plane_xf(Vector3(xs * 2.5, 0, 0), Vector3(0, 0, -xs), Vector3(xs, 0, 0)))
		_weather(f, rng, "concrete", side, 1.1, 3.1, 0.004, 0.6)
		f.pop()
		f.push_tint(Color(0.55, 0.55, 0.52))
		f.box("grimy", Vector3(xs * 2.2, 3.0, z0 + 0.15), Vector3(0.12, 0.12, 0.3), 0.02)
		f.pop_tint()
		ArchKit.sand_drift(f, rng, Vector3(xs * 2.5, 0, z0), Vector3(xs * 1.4, 0, z0), Vector3(0, 0, 1), 0.5, 0.25, Kit.DUST)
	# the leaves (moving parts): origin at the jamb, slide into the wall pockets by 1.19 m
	var parts := [Kit.fine(f, model, 60.0)]
	for xs in [-1.0, 1.0]:
		var p := Kit.kit()
		p.push_tint(leaf_c)
		p.box("hull", Vector3(-xs * 0.6875, 0.81, 0), Vector3(1.375, 1.6, 0.12), 0.01)
		p.pop_tint()
		p.push_tint(leaf_c.darkened(0.2))
		for r in 4:
			p.box("grimy", Vector3(-xs * 0.6875, 0.2 + r * 0.4, 0.07), Vector3(1.3, 0.08, 0.025), 0.005)
		p.pop_tint()
		p.push(PropKit.plane_xf(Vector3(-xs * 0.6875, 0, 0.083), Vector3.RIGHT, Vector3.BACK))
		PropKit.stripes(p, -0.65, 1.3, 1.3, 0.15, 0.004, Parts.HAZARD, Color(0.08, 0.08, 0.08), 0.15)
		PropKit.scratches(p, rng, 0.0, 0.7, 1.2, 1.2, 8, 0.005)
		ArchKit.handle(p, -xs * 0.55, 0.6, 1.0, 0.0)
		p.pop()
		p.push_tint(Kit.RUST)
		for r in 3:
			p.sphere("rust", Vector3(-xs * rng.randf_range(0.2, 1.2), rng.randf_range(0.1, 1.4), 0.07), Vector3(0.05, 0.08, 0.01), 2, 5)
		p.pop_tint()
		parts.append(_part(p, "%s_leaf_%s.res" % [model.to_lower(), "l" if xs < 0 else "r"], "LeafL" if xs < 0 else "LeafR", Vector3(xs * 1.375, 0, 0.25), {"move": Vector3(xs * 1.19, 0, 0), "ease": -1.4}))
	var light := Kit.light(Vector3(0, 1.4, z0 + 0.8), Color(1.0, 0.85, 0.6), 0.6, 4.0, 60.0)
	return {"visibility_end": 300.0, "morph_mode": "art", "metas": {"morph_pair": ["TUNNEL", "TUNNEL1"], "morph_rest": rest},
		"detail_extras": parts, "extras": [light]}


static func tunnel(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _tunnel(k, rng, "TUNNEL", 0.0)


static func tunnel1(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _tunnel(k, rng, "TUNNEL1", 1.0)


# =====================================================================================================
# TUNNEL2 (M2_00, the tunnel body between the portals, 5 x 5 x 3.12 m, passage 2.75 x 1.62 m): a cast tunnel
# block: outer concrete with formwork joints and sand on the roof edges, inside a steel-lined passage with
# ceiling lamps in cages (one dead), cable trays, conduit, wet floor stains and a centre drain.
static func tunnel2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M2_00"
	var conc := Kit.mpal(12, L, 0.6).lerp(Parts.CONCRETE.darkened(0.1), 0.55)
	var lining := Kit.mpal(9, L, 0.5).lerp(Color(0.3, 0.3, 0.3), 0.6)
	var f := Kit.kit()
	# outer walls (the original's x +-2.5 faces) and roof slab; the passage (x +-1.375, y 0 .. 1.625)
	k.push_tint(conc)
	for xs in [-1.0, 1.0]:
		k.box("concrete", Vector3(xs * 1.9375, 1.5625, 0), Vector3(1.125, 3.125, 5.0), 0.04)
	k.box("concrete", Vector3(0, 2.375, 0), Vector3(2.75, 1.5, 5.0), 0.04)
	k.pop_tint()
	k.push_tint(lining)
	k.box("grime_steel", Vector3(0, 1.6, 0), Vector3(2.75, 0.05, 5.0), 0.0)
	for xs in [-1.0, 1.0]:
		k.box("grime_steel", Vector3(xs * 1.36, 0.81, 0), Vector3(0.03, 1.62, 5.0), 0.0)
	k.pop_tint()
	# ribs inside, lamps, cable trays, conduit
	for i in 5:
		var z := -2.0 + i * 1.0
		k.push_tint(Kit.GUNMETAL)
		k.box("steel", Vector3(0, 1.56, z), Vector3(2.7, 0.06, 0.1), 0.005)
		for xs in [-1.0, 1.0]:
			k.box("steel", Vector3(xs * 1.33, 0.8, z), Vector3(0.05, 1.6, 0.1), 0.005)
		k.pop_tint()
		Kit.lamp(f, Vector3(0, 1.57, z + 0.5), Vector3.DOWN, Color(0.9, 0.95, 1.0) if i != 3 else Color(0.1, 0.1, 0.1), 0.07, "glow" if i != 1 else "glow_flicker")
	for xs in [-1.0, 1.0]:
		ArchKit.cable_tray(f, rng, Vector3(xs * 1.25, 1.35, -2.45), Vector3(xs * 1.25, 1.35, 2.45), 0.15)
	ArchKit.conduit(f, [Vector3(-1.32, 0.3, -2.5), Vector3(-1.32, 0.3, 2.5)], 0.03)
	f.push(PropKit.plane_xf(Vector3(0, 0.004, 0), Vector3.RIGHT, Vector3.UP))
	for i in 6:
		PropKit.blotch(f, "grimy", rng.randf_range(-1.0, 1.0), rng.randf_range(-2.2, 2.2), rng.randf_range(0.2, 0.5), rng, Color(0.12, 0.11, 0.1), 0.0)
	PropKit.grille(f, 0.0, 0.0, 0.25, 4.6, 0.0)
	f.pop()
	# outside: formwork joints and weathering on the long walls, sand on the roof
	for xs in [-1.0, 1.0]:
		f.push(PropKit.plane_xf(Vector3(xs * 2.5, 0, 0), Vector3(0, 0, -xs), Vector3(xs, 0, 0)))
		_weather(f, rng, "concrete", conc, 4.9, 3.1, 0.004, 1.0)
		f.push_tint(conc.darkened(0.25))
		for j in 3:
			PropKit.flat(f, "concrete", -2.45, 0.8 + j * 0.8, 2.45, 0.812 + j * 0.8, 0.003)
		f.pop_tint()
		f.pop()
		ArchKit.sand_drift(f, rng, Vector3(xs * 2.5, 0, -2.4), Vector3(xs * 2.5, 0, 2.4), Vector3(xs, 0, 0), 0.8, 0.4, Kit.DUST)
	f.push(PropKit.plane_xf(Vector3(0, 3.127, 0), Vector3.RIGHT, Vector3.UP))
	for i in 4:
		PropKit.blotch(f, "concrete", rng.randf_range(-2.0, 2.0), rng.randf_range(-2.0, 2.0), rng.randf_range(0.4, 0.9), rng, Kit.DUST, 0.0)
	f.pop()
	return {"visibility_end": 250.0, "detail_extras": [Kit.fine(f, "TUNNEL2", 60.0)]}


# =====================================================================================================
# USINE (M1_00, the factory, 11.25 m wide, 7.5 m tall): the original's two halls (x -5.62 .. -1.56 and 1.56 ..
# 5.62, z -4.38 .. 0, 7.5 m) with the recessed wall between them, the left lean-to (roof 5.62 -> 2.19 m over
# z 0 .. 2.38), the right annex (5 m) and the chimney (2.5 -> 8.1 m at x -2.5, z 3.3) = a grimy works: brick
# and sheet-clad halls with high window bands (some panes broken), roof monitors, a roller door in the court,
# the lean-to's corrugated roof, the annex with a loading door and AC units, the smokestack with bands and
# soot, pipes between the halls, steam vents, conduits, ladders, sand and junk.
static func usine(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M1_00"
	var brick := Kit.mpal(4, L, 0.4).lerp(Color(0.58, 0.38, 0.3), 0.6)
	var clad := Kit.mpal(6, L, 0.4).lerp(Color(0.6, 0.52, 0.42), 0.55)
	var lean := Kit.mpal(7, L, 0.4).lerp(Color(0.62, 0.56, 0.44), 0.5)
	var annex := Kit.mpal(5, L, 0.4).lerp(Color(0.55, 0.46, 0.38), 0.55)
	var f := Kit.kit()
	# halls
	for xs in [-1.0, 1.0]:
		var cx: float = xs * 3.594
		k.push_tint(brick if xs < 0 else clad)
		k.box("paint_panel" if xs > 0 else "concrete", Vector3(cx, 3.75, -2.1875), Vector3(4.06, 7.5, 4.375), 0.04)
		k.pop_tint()
		# parapet and roof monitor
		k.push_tint(Kit.GUNMETAL.lerp(brick, 0.3))
		k.box("grimy", Vector3(cx, 7.55, -2.1875), Vector3(4.12, 0.12, 4.43), 0.01)
		k.box("paint", Vector3(cx, 7.9, -2.1875), Vector3(1.6, 0.7, 3.0), 0.02)
		k.pop_tint()
		k.push_tint(Color(0.7, 0.6, 0.4))
		k.quad("window", Vector3(cx - 0.8, 7.62, -0.69), Vector3(cx + 0.8, 7.62, -0.69), Vector3(cx + 0.8, 8.15, -0.69), Vector3(cx - 0.8, 8.15, -0.69), -1.0)
		k.pop_tint()
		# window bands on the front (+Z) and outer side
		for row in 2:
			var y0 := 3.0 + row * 2.4
			f.push(PropKit.plane_xf(Vector3(cx, 0, 0.002), Vector3.RIGHT, Vector3.BACK))
			Parts.window(f, -1.0, y0 + 0.6, 1.2, 1.0, Parts.DARK_STEEL, 2, true, false)
			Parts.window(f, 1.0, y0 + 0.6, 1.2, 1.0, Parts.DARK_STEEL, 2, true, false)
			f.pop()
		f.push(PropKit.plane_xf(Vector3(cx, 0, 0.002), Vector3.RIGHT, Vector3.BACK))
		_weather(f, rng, "concrete" if xs < 0 else "paint_panel", brick if xs < 0 else clad, 4.0, 7.4, 0.006, 1.2)
		f.pop()
		f.push(PropKit.plane_xf(Vector3(xs * 5.627, 0, -2.1875), Vector3(0, 0, -xs), Vector3(xs, 0, 0)))
		for w in 3:
			Parts.window(f, -1.4 + w * 1.4, 5.8, 0.9, 1.2, Parts.DARK_STEEL, 1, true, false)
		_weather(f, rng, "concrete" if xs < 0 else "paint_panel", brick if xs < 0 else clad, 4.3, 7.4, 0.006, 1.2)
		ArchKit.stencil_digits(f, "0" + str(3 if xs < 0 else 4), 1.4, 4.0, 0.5, 0.008)
		f.pop()
		ArchKit.sand_drift(f, rng, Vector3(xs * 5.625, 0, -4.3), Vector3(xs * 5.625, 0, -0.1), Vector3(xs, 0, 0), 1.0, 0.45, Kit.DUST)
		f.push(PropKit.plane_xf(Vector3(cx, 0, -4.377), Vector3.LEFT, Vector3.FORWARD))
		_weather(f, rng, "concrete" if xs < 0 else "paint_panel", brick if xs < 0 else clad, 4.0, 7.4, 0.006, 1.0)
		f.pop()
	# court wall (z 0, x +-1.56) with a roller door
	k.push_tint(clad.darkened(0.15))
	k.box("paint_panel", Vector3(0, 3.75, -0.1), Vector3(3.125, 7.5, 0.2), 0.02)
	k.pop_tint()
	k.push_tint(Color(0.4, 0.38, 0.32))
	for i in 18:
		k.box("grime_steel", Vector3(0, 0.1 + i * 0.18, 0.02), Vector3(2.6, 0.16, 0.04), 0.01)
	k.pop_tint()
	f.push(PropKit.plane_xf(Vector3(0, 0, 0.045), Vector3.RIGHT, Vector3.BACK))
	PropKit.stripes(f, -1.3, 3.3, 2.6, 0.15, 0.003)
	ArchKit.graffiti(f, rng, 0.2, 1.4, 1.8, 0.8, 0.004, 2)
	f.pop()
	# left lean-to (roof from the hall at 5.62 m down to 2.19 m at z 2.38) on posts, corrugated
	var lt := [Vector3(-4.688, 5.625, 0.0), Vector3(-1.562, 5.625, 0.0), Vector3(-1.562, 2.188, 2.375), Vector3(-4.688, 2.188, 2.375)]
	for i in 16:
		var t0 := i / 16.0
		var t1 := (i + 1) / 16.0
		var a: Vector3 = (lt[0] as Vector3).lerp(lt[1], t0)
		var b: Vector3 = (lt[0] as Vector3).lerp(lt[1], t1)
		var c: Vector3 = (lt[3] as Vector3).lerp(lt[2], t1)
		var d: Vector3 = (lt[3] as Vector3).lerp(lt[2], t0)
		var m := (a + b) * 0.5 + Vector3(0, 0.05, 0.0)
		var m2 := (c + d) * 0.5 + Vector3(0, 0.05, 0.0)
		k.push_tint(lean.darkened(0.15 if i % 5 == 2 else 0.0))
		k.quad("grimy", a, m, m2, d, -1.0, false)
		k.quad("grimy", m, b, c, m2, -1.0, false)
		k.quad("grimy", a, d, m2, m, -1.0, false)
		k.quad("grimy", m, m2, c, b, -1.0, false)
		k.pop_tint()
	k.push_tint(Kit.GUNMETAL)
	for x in [-4.6, -3.1, -1.65]:
		k.beam("grime_steel", Vector3(x, 0, 2.3), Vector3(x, 2.19, 2.3), 0.12, 0.12, 0.01)
	k.pop_tint()
	# right annex (1.56 .. 4.69, z 0 .. 2.38, 5 m) with a loading door and AC units
	k.push_tint(annex)
	k.box("concrete", Vector3(3.125, 2.5, 1.1875), Vector3(3.125, 5.0, 2.375), 0.03)
	k.pop_tint()
	f.push(PropKit.plane_xf(Vector3(3.125, 0, 2.377), Vector3.RIGHT, Vector3.BACK))
	k.push(PropKit.plane_xf(Vector3(3.125, 0, 2.377), Vector3.RIGHT, Vector3.BACK))
	k.push_tint(Color(0.35, 0.33, 0.3))
	k.box("grime_steel", Vector3(0.0, 1.2, 0.03), Vector3(2.0, 2.4, 0.06), 0.01)
	k.pop_tint()
	k.pop()
	PropKit.stripes(f, -1.0, 2.4, 2.0, 0.12, 0.07)
	ArchKit.lamp(f, 0.0, 3.0, 0.0, 2)
	_weather(f, rng, "concrete", annex, 3.0, 4.9, 0.004, 1.0)
	f.pop()
	Parts.hvac(k, Vector3(3.6, 5.3, 1.2), Vector3(1.0, 0.6, 0.8))
	Parts.hvac(k, Vector3(2.4, 5.3, 1.4), Vector3(0.8, 0.5, 0.7))
	# chimney (x -2.5, z 3.31: 2.5 -> 8.12 m) on a brick base, bands, soot at the top
	var ch := Vector3(-2.5, 0, 3.312)
	k.push_tint(brick.darkened(0.1))
	k.box("concrete", ch + Vector3(0, 1.25, 0), Vector3(1.0, 2.5, 1.0), 0.03)
	k.pop_tint()
	k.push_tint(Color(0.32, 0.28, 0.25))
	k.cyl("concrete", ch + Vector3(0, 2.5, 0), 0.38, 0.28, 5.62, 14)
	k.pop_tint()
	k.push_tint(Kit.GUNMETAL)
	for i in 4:
		k.cyl("steel", ch + Vector3(0, 3.3 + i * 1.3, 0), 0.4 - i * 0.022, 0.4 - i * 0.022, 0.08, 14)
	k.pop_tint()
	k.push_tint(Kit.SOOT)
	k.cyl("soot", ch + Vector3(0, 7.4, 0), 0.3, 0.29, 0.73, 14)
	k.pop_tint()
	for i in 12:
		f.push_tint(Kit.GUNMETAL)
		var y := 2.6 + i * 0.45
		f.rod("steel", ch + Vector3(0.3, y, -0.2), ch + Vector3(0.3, y, 0.2), 0.012, 4)
		f.pop_tint()
	# pipes between the halls over the court, steam vent, conduits
	Parts.pipe(k, [Vector3(-1.6, 6.3, -1.5), Vector3(1.6, 6.3, -1.5)], 0.18, Color(0.4, 0.33, 0.25), "steel", true)
	Parts.pipe(k, [Vector3(-1.6, 5.8, -0.6), Vector3(1.6, 5.8, -0.6)], 0.1, Color(0.5, 0.48, 0.44), "steel", true)
	ArchKit.vent_stack(k, Vector3(-4.0, 7.5, -3.5), 0.2, 1.0)
	ArchKit.vent_stack(k, Vector3(4.5, 7.5, -1.0), 0.25, 0.8)
	ArchKit.cable_bundle(f, rng, Vector3(-1.6, 4.5, 0.05), Vector3(1.6, 4.8, 0.05), 3, 0.3)
	# junk in the court and around: drums, crates, debris
	for i in 4:
		var p := Vector3(rng.randf_range(-5.0, 5.0), 0, rng.randf_range(2.6, 4.0))
		if p.distance_to(ch) < 1.0:
			continue
		f.push_tint(Color(0.35, 0.25, 0.18).darkened(rng.randf() * 0.3))
		f.cyl("rust", p, 0.3, 0.3, 0.9, 10)
		f.pop_tint()
	ArchKit.crate(f, rng, Vector3(4.8, 0.3, 3.0), Vector3(0.7, 0.6, 0.6), 0.4)
	ArchKit.debris(f, rng, Vector3(0, 0, 2.5), 4.5, 16, [])
	return {"visibility_end": 500.0, "detail_extras": [Kit.fine(f, "USINE", 80.0)]}


# =====================================================================================================
# VIADUC (M1_00 x11, M2_00 x6, M3_00: flyover ramps, often two back to back = a hump with a GUIDE beacon over
# it): the original is only its top surface, three flat quads (the slope from 5 m wide on the ground at x 2.19 up
# to 1.25 m at x 0.94, a steeper piece to 1.88 m at x -0.94, the 2.5 m wide flat top to x -2.19; colours 14 /
# 13 / 11, pale) and the overhead line (a sagging gradient wire 3.4 .. 4.1 m along the centre). Since
# 2026-10-11 (user report "the lift platform ... looks like a mound": the first art filled the space under the
# plates with a dark concrete body down to the ground) = an OPEN STEEL RAMP: thin pale steel deck plates whose
# top is exactly the original's quads (anti-slip bars, seams, bolt rows, hazard lips at the ground toe and the
# top end), two edge stringers, cross girders under the bends, nothing below them (no trestles or struts: user
# decision 2026-10-13), so the ground shows through underneath, a toe plate on the ground, a fascia at the top
# end, a low pipe rail along both edges, the trolley wire on two cantilever masts; rust runs, scuffs, oil.
static func viaduc(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M1_00"
	var plate := Kit.mpal(14, L, 0.6).lerp(Color(0.5, 0.49, 0.47), 0.55)
	var plate2 := Kit.mpal(13, L, 0.6).lerp(Color(0.46, 0.45, 0.43), 0.55)
	var plate3 := Kit.mpal(11, L, 0.6).lerp(Color(0.42, 0.41, 0.4), 0.55)
	var steel := Kit.mpal(6, L, 0.5).lerp(Color(0.33, 0.3, 0.27), 0.55)
	var rust := Kit.RUST.lerp(steel, 0.35)
	var f := Kit.kit()
	const T := 0.05       # deck plate thickness (below the original's top surface)
	const SD := 0.2       # stringer depth
	var P := [[Vector3(2.188, 0, -2.5), Vector3(2.188, 0, 2.5)], [Vector3(0.938, 1.25, -1.875), Vector3(0.938, 1.25, 1.875)],
		[Vector3(-0.938, 1.875, -1.25), Vector3(-0.938, 1.875, 1.25)], [Vector3(-2.188, 1.875, -1.25), Vector3(-2.188, 1.875, 1.25)]]
	var cols := [plate, plate2, plate3]
	# ---- deck plates: top = the original quad, a thin slab under it (sides + underside)
	for i in 3:
		var a0: Vector3 = P[i][0]
		var a1: Vector3 = P[i][1]
		var b0: Vector3 = P[i + 1][0]
		var b1: Vector3 = P[i + 1][1]
		var d := Vector3(0, -T, 0)
		k.push_tint(cols[i])
		k.quad("steel", a0, a1, b1, b0, -1.0, false)
		k.pop_tint()
		k.push_tint((cols[i] as Color).darkened(0.35))
		k.quad("steel", a0 + d, b0 + d, b1 + d, a1 + d, -1.0, false)
		k.quad("steel", a0, b0, b0 + d, a0 + d, -1.0, false)
		k.quad("steel", a1, a1 + d, b1 + d, b1, -1.0, false)
		k.pop_tint()
	# slope normals of the three plates (up)
	var dn := []
	for i in 3:
		var a: Vector3 = (P[i][0] as Vector3).lerp(P[i][1], 0.5)
		var b: Vector3 = (P[i + 1][0] as Vector3).lerp(P[i + 1][1], 0.5)
		var n := (b - a).cross(Vector3(0, 0, 1)).normalized()
		if n.y < 0.0:
			n = -n
		dn.append(n)
	# ---- edge stringers along both sides (under the plate edges, following the bends)
	for zs in [0, 1]:
		var sg := -1.0 if zs == 0 else 1.0
		for i in 3:
			var a: Vector3 = P[i][zs]
			var b: Vector3 = P[i + 1][zs]
			if i == 0:
				a = a.lerp(b, 0.16)   # the stringer starts where it clears the ground
			var n: Vector3 = dn[i]
			var off := -n * (T + SD * 0.5) + Vector3(0, 0, -sg * 0.09)
			k.push_tint(steel)
			k.beam("steel", a + off, b + off, 0.1, SD, 0.006, n)
			k.pop_tint()
			# rust runs on the stringer's outer web
			var mid := (a + b) * 0.5 + off + Vector3(0, 0, sg * 0.051)
			f.push(PropKit.plane_xf(mid, (b - a).normalized() * -sg, Vector3(0, 0, sg)))
			for j in 3:
				PropKit.streak(f, rng.randf_range(-0.4, 0.4) * a.distance_to(b), SD * 0.45, rng.randf_range(0.02, 0.04), rng.randf_range(0.1, 0.18), rust, 0.002)
			f.pop()
			PropKit.bolt_row(f, a + off + Vector3(0, 0, sg * 0.052) + n * 0.06, b + off + Vector3(0, 0, sg * 0.052) + n * 0.06, maxi(2, int(a.distance_to(b) / 0.3)), 0.012)
	# ---- cross girders under the bends and the top end, mid-span cross members
	k.push_tint(steel.darkened(0.08))
	for i in [1, 2, 3]:
		var a: Vector3 = P[i][0]
		var b: Vector3 = P[i][1]
		k.box("steel", Vector3(a.x + (0.07 if i == 3 else 0.0), a.y - T - 0.09, 0), Vector3(0.14, 0.18, absf(b.z - a.z) - 0.1), 0.006)
	for i in 2:
		var a: Vector3 = (P[i][0] as Vector3).lerp(P[i + 1][0], 0.5)
		var b: Vector3 = (P[i][1] as Vector3).lerp(P[i + 1][1], 0.5)
		k.box("steel", Vector3(a.x, a.y - T - 0.07, 0), Vector3(0.1, 0.12, absf(b.z - a.z) - 0.12), 0.004)
	k.pop_tint()
	# ---- toe plate on the ground and the top-end fascia
	k.push_tint(Kit.GUNMETAL.darkened(0.05))
	k.box("steel", Vector3(2.188 + 0.12, 0.006, 0), Vector3(0.26, 0.012, 5.0), 0.0)
	k.box("steel", Vector3(-2.188 + 0.012, 1.875 - 0.13, 0), Vector3(0.024, 0.26, 2.5), 0.0)
	k.pop_tint()
	f.push(PropKit.plane_xf(Vector3(2.188 + 0.12, 0.0125, 0), Vector3(0, 0, 1), Vector3.UP))
	PropKit.stripes(f, -2.45, -0.1, 4.9, 0.2, 0.001)
	f.pop()
	f.push(PropKit.plane_xf(Vector3(-2.188 - 0.001, 1.875 - 0.13, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)))
	PropKit.stripes(f, -1.2, -0.1, 2.4, 0.2, 0.002)
	ArchKit.stencil_digits(f, "0" + str(rng.randi_range(10, 99)), 0.0, -0.06, 0.06, 0.004)
	f.pop()
	# ---- deck surface detail: anti-slip bars across the slopes, a centre seam with bolts, scuffs, oil, grit
	for i in 3:
		var a: Vector3 = (P[i][0] as Vector3).lerp(P[i][1], 0.5)
		var b: Vector3 = (P[i + 1][0] as Vector3).lerp(P[i + 1][1], 0.5)
		var n: Vector3 = dn[i]
		var len := a.distance_to(b)
		var along := (b - a).normalized()
		var w0: float = absf((P[i][1] as Vector3).z - (P[i][0] as Vector3).z)
		var w1: float = absf((P[i + 1][1] as Vector3).z - (P[i + 1][0] as Vector3).z)
		if i < 2:
			var nb := int(len / 0.22)
			f.push_tint((cols[i] as Color).darkened(0.18))
			for j in nb:
				var t := (j + 0.5) / nb
				var p := a.lerp(b, t) + n * 0.008
				var w := lerpf(w0, w1, t) - 0.5
				f.beam("steel", p - Vector3(0, 0, w * 0.5), p + Vector3(0, 0, w * 0.5), 0.03, 0.016, 0.0, n)
			f.pop_tint()
		f.push_tint((cols[i] as Color).darkened(0.4))
		f.beam("steel", a + n * 0.003, b + n * 0.003, 0.012, 0.004, 0.0, n)
		f.pop_tint()
		PropKit.bolt_row(f, a + n * 0.006 + Vector3(0, 0, 0.05), b + n * 0.006 + Vector3(0, 0, 0.05), maxi(2, int(len / 0.25)), 0.012)
		f.push(PropKit.plane_xf((a + b) * 0.5 + n * 0.006, Vector3(0, 0, 1), n))
		PropKit.blotch(f, "grimy", rng.randf_range(-0.5, 0.5), rng.randf_range(-0.3, 0.3) * len, rng.randf_range(0.15, 0.3), rng, Kit.OIL, 0.001)
		PropKit.scratches(f, rng, 0.0, 0.0, minf(w0, w1) * 0.7, len * 0.9, 6, 0.002, Color(0.62, 0.6, 0.56))
		for sgz in [-1.0, 1.0]:
			PropKit.streak(f, sgz * (minf(w0, w1) * 0.5 - 0.2), len * 0.45, 0.08, len * 0.9, Kit.DUST.darkened(0.2), 0.0015)
		f.pop()
	# hazard lips where the slope leaves the ground and at the top end
	f.push(PropKit.plane_xf(Vector3(2.12, 0.068, 0) + dn[0] * 0.004, Vector3(0, 0, 1), dn[0]))
	PropKit.stripes(f, -2.3, -0.06, 4.6, 0.12, 0.002)
	f.pop()
	f.push(PropKit.plane_xf(Vector3(-2.1, 1.875 + 0.004, 0), Vector3(0, 0, 1), Vector3.UP))
	PropKit.stripes(f, -1.15, -0.06, 2.3, 0.12, 0.001)
	f.pop()
	# ---- low pipe rail along both edges
	for zs in [0, 1]:
		var sg := -1.0 if zs == 0 else 1.0
		var pts := []
		for i in 4:
			pts.append((P[i][zs] as Vector3) + Vector3(0, 0, -sg * 0.06))
		pts[0] = (pts[0] as Vector3).lerp(pts[1], 0.25)
		ArchKit.railing(k, pts, 0.8, Kit.mpal(6, L, 0.5).lerp(Kit.RUST, 0.25))
	# ---- the overhead wire (the original's line points at z 0) on two cantilever masts
	var wire := [Vector3(2.188, 4.062, 0), Vector3(0.938, 3.438, 0), Vector3(-0.938, 4.062, 0), Vector3(-2.188, 4.062, 0)]
	var wp := []
	var wr := []
	for i in 3:
		for s in 6:
			var t := s / 6.0
			var p: Vector3 = (wire[i] as Vector3).lerp(wire[i + 1], t)
			wp.append(p)
			wr.append(0.012)
	wp.append(wire[3])
	wr.append(0.012)
	f.push_tint(Color(0.45, 0.32, 0.2))
	f.tube("steel", wp, wr, 5, false)
	f.pop_tint()
	for x in [2.1, -2.1]:
		var top: Vector3 = Vector3(x, 4.25, 0)
		var base := Vector3(x, 0.0 if x > 0 else 1.875, -2.4 if x > 0 else -1.3)
		k.push_tint(Kit.GUNMETAL)
		k.cyl("grime_steel", base, 0.07, 0.05, top.y - base.y + 0.1, 8)
		k.beam("grime_steel", Vector3(x, 4.3, base.z), Vector3(x, 4.3, 0.1), 0.06, 0.08, 0.01)
		k.pop_tint()
		k.push_tint(Color(0.6, 0.45, 0.3))
		k.cyl("plastic", Vector3(x, 4.1, 0.0), 0.04, 0.04, 0.18, 8)
		k.pop_tint()
	# grit at the toe
	Kit.skirt(f, rng, Vector3(2.35, 0, 0), 0.25, 2.6, Kit.DUST, 0.3)
	return {"visibility_end": 300.0, "detail_extras": [Kit.fine(f, "VIADUC", 60.0)]}
