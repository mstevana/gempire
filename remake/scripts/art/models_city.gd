extends RefCounted
## Tiph-Ether, the alien city (planet 2): battered adobe/stucco ramparts on dressed-stone footings, fluted
## pilasters, carved glyph friezes with luminous inlay, glazed ceramic caps and finials, tall shingled spires.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")
const Arch := preload("res://scripts/art/models_arch.gd")

const MODELS := {
	"MURH2": "murh2",
	"MURM2": "murm2",
	"HOME2": "home2",
	"BETON": "beton",
	"DECOBASE": "decobase",
}

const INLAY := Color(0.35, 1.0, 0.85)
const BRONZE := Color(0.55, 0.42, 0.25)
const STONE := Color(0.58, 0.52, 0.46)
const VERDIGRIS_STAIN := Color(0.22, 0.36, 0.3)


## Irregular dressed-stone course in wall space: blocks from u0..u1, v0..v1, protruding to z0..z1.
static func _stone_course(k: MeshKit, rng: RandomNumberGenerator, u0: float, u1: float, v0: float, v1: float, z0: float, z1: float, col := STONE) -> void:
	var rows := maxi(1, int(round((v1 - v0) / 0.32)))
	var rh := (v1 - v0) / rows
	for r in rows:
		var u := u0
		var off := rng.randf_range(0.0, 0.4) if r % 2 == 1 else 0.0
		var first := true
		while u < u1 - 0.01:
			var w := rng.randf_range(0.45, 0.9)
			if first and off > 0.0:
				w = off + 0.2
			first = false
			var ue := minf(u + w, u1)
			var y0 := v0 + r * rh
			var zf := z1 + rng.randf_range(-0.015, 0.02)
			k.push_tint(col.darkened(rng.randf_range(0.0, 0.18)).lerp(Color(0.6, 0.5, 0.4), rng.randf() * 0.15))
			k.box("rock", Vector3((u + ue) * 0.5, y0 + rh * 0.5, (z0 + zf) * 0.5), Vector3(ue - u - 0.025, rh - 0.025, zf - z0), 0.03)
			k.pop_tint()
			u = ue
	# mortar bed behind the blocks
	k.push_tint(Color(0.42, 0.38, 0.34))
	k.box("concrete", Vector3((u0 + u1) * 0.5, (v0 + v1) * 0.5, (z0 + z1) * 0.5 - 0.02), Vector3(u1 - u0, v1 - v0, z1 - z0 - 0.02), 0.0)
	k.pop_tint()


## Carved glyph frieze: raised procedural symbols (discs, crescents, chevrons, lozenges) with an inlay line.
static func _glyph_frieze(k: MeshKit, rng: RandomNumberGenerator, u0: float, u1: float, v: float, z: float, col: Color, hgt := 0.3) -> void:
	k.push_tint(col.darkened(0.12))
	k.box("stucco", Vector3((u0 + u1) * 0.5, v, z + 0.02), Vector3(u1 - u0, hgt + 0.1, 0.04), 0.015)
	k.box("stucco", Vector3((u0 + u1) * 0.5, v + hgt * 0.5 + 0.07, z + 0.04), Vector3(u1 - u0, 0.05, 0.08), 0.015)
	k.box("stucco", Vector3((u0 + u1) * 0.5, v - hgt * 0.5 - 0.07, z + 0.04), Vector3(u1 - u0, 0.05, 0.08), 0.015)
	k.pop_tint()
	var n := int((u1 - u0) / 0.42)
	var step := (u1 - u0) / n
	for i in n:
		var cu := u0 + (i + 0.5) * step
		var kind := rng.randi() % 4
		k.push_tint(col.lightened(0.05))
		k.push(Transform3D(Basis.IDENTITY, Vector3(cu, v, z + 0.04)))
		match kind:
			0:
				k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
				k.cyl("stucco", Vector3.ZERO, hgt * 0.36, hgt * 0.3, 0.03, 12)
				k.pop()
			1:
				for s in [-1.0, 1.0]:
					k.beam("stucco", Vector3(s * hgt * 0.35, -hgt * 0.35, 0.015), Vector3(0, hgt * 0.35, 0.015), 0.05, 0.03, 0.008, Vector3.BACK)
			2:
				k.push(Transform3D(Basis(Vector3.BACK, PI / 4), Vector3.ZERO))
				k.box("stucco", Vector3(0, 0, 0.015), Vector3(hgt * 0.5, hgt * 0.5, 0.03), 0.01)
				k.pop()
			_:
				k.box("stucco", Vector3(0, hgt * 0.2, 0.015), Vector3(hgt * 0.7, 0.05, 0.03), 0.01)
				k.box("stucco", Vector3(0, -hgt * 0.2, 0.015), Vector3(hgt * 0.7, 0.05, 0.03), 0.01)
				k.box("stucco", Vector3(0, 0, 0.015), Vector3(0.05, hgt * 0.6, 0.03), 0.01)
		k.pop()
		k.pop_tint()
	k.push_tint(INLAY)
	k.box("glow_soft", Vector3((u0 + u1) * 0.5, v - hgt * 0.5 - 0.02, z + 0.041), Vector3(u1 - u0, 0.015, 0.005))
	k.pop_tint()


## Teardrop finial (glazed ceramic + bronze collar).
static func _finial(k: MeshKit, p: Vector3, s: float, col: Color) -> void:
	k.push_tint(BRONZE)
	k.cyl("steel", p, 0.09 * s, 0.07 * s, 0.08 * s, 10)
	k.pop_tint()
	k.push_tint(col)
	k.push(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.08 * s, 0)))
	k.lathe("chitin", [Vector2(0.06 * s, 0), Vector2(0.12 * s, 0.08 * s), Vector2(0.13 * s, 0.16 * s), Vector2(0.09 * s, 0.28 * s),
		Vector2(0.035 * s, 0.4 * s), Vector2(0.0, 0.5 * s)], 12, true)
	k.pop()
	k.pop_tint()


# =====================================================================================================
# MURH2: like MURH on planet 1, not a free-standing rampart but the inner lining face of a planet 2 house side
# wall: the original draws each side wall of the 13 HOME2 and of the planet 2 MAISON / MAISNEW (171, 176, 182) as the
# house's own outer face plus an MURH2 (id 260) one unit inside it, facing the room (all 32 MURH2 of MONDE2 are
# those 16 houses' side walls). The remake's house art already draws both faces of those walls (HOME2: battered
# stucco slabs 12 cm thick with the room inside; MAISON / MAISNEW: see `murh`), so MURH2 draws nothing in the
# remake looks (2026-10-03). Its old art was a 6.4 m rampart panel 0.2..0.4 m thick (stone footing, pilasters,
# frieze, lattice niches) with sand drifts on both sides, so every planet 2 house had sand, stone courses and a
# frieze in its room. The root keeps the original face (collision, solid at load) and the classic look draws it.
# tests/test_logic.gd (_wall_art_cover) checks that every MURH2 lies in its house's art.
static func murh2(_k: MeshKit, _rng: RandomNumberGenerator) -> Dictionary:
	return {"lods": false, "no_shadow": true}


## Patch where the plaster has fallen off: a darker rim and the dressed stones underneath (wall space, z = 0 face).
static func _plaster_scar(k: MeshKit, rng: RandomNumberGenerator, u: float, y: float, w: float, h: float, col: Color) -> void:
	ArchKit.smudge(k, rng, "stucco", col, ArchKit.DIRT, u, y, w * 0.75, h * 0.8, 0.004, 0.6)
	k.push_tint(Color(0.42, 0.38, 0.34))
	k.box("concrete", Vector3(u, y, 0.008), Vector3(w * 0.9, h * 0.85, 0.004), 0.0)
	k.pop_tint()
	var rows := 3
	for r in rows:
		var x := u - w * 0.42 + (0.08 if r % 2 == 1 else 0.0)
		while x < u + w * 0.38:
			var bw := rng.randf_range(0.12, 0.2)
			k.push_tint(STONE.darkened(rng.randf_range(0.05, 0.25)))
			k.box("rock", Vector3(x + bw * 0.5, y - h * 0.38 + (r + 0.5) * h * 0.76 / rows, 0.018), Vector3(bw - 0.018, h * 0.76 / rows - 0.02, 0.02), 0.006)
			k.pop_tint()
			x += bw


# =====================================================================================================
# MURM2: city laser-fence pylon: dark basalt diamond plinth, ceramic spire, four curved bronze arms.
static func murm2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var tip := 1.5
	var beam_h := 0.9375
	var basalt := Parts.ega(6).lerp(Color(0.2, 0.18, 0.17), 0.6)
	ArchKit.grit(k)
	# diamond plinth (EGA 6 base plate)
	k.push_tint(basalt)
	k.push(Transform3D(Basis(Vector3.UP, PI / 4), Vector3.ZERO))
	k.box("rock", Vector3(0, 0.08, 0), Vector3(1.0, 0.18, 1.0), 0.05)
	k.box("rock", Vector3(0, 0.22, 0), Vector3(0.7, 0.12, 0.7), 0.04)
	k.pop()
	k.pop_tint()
	# spire (EGA 8 grey ceramic) with a luminous core crystal
	var grey := Parts.ega(8).lerp(Color(0.5, 0.48, 0.46), 0.3)
	k.push_tint(grey)
	k.lathe("chitin", [Vector2(0.24, 0.28), Vector2(0.2, 0.5), Vector2(0.13, 0.9), Vector2(0.16, 1.05), Vector2(0.1, 1.3), Vector2(0.02, 1.62)], 8, false)
	k.pop_tint()
	k.push_tint(INLAY)
	k.sphere("glow", Vector3(0, 1.08, 0), Vector3(0.1, 0.14, 0.1), 5, 8)
	k.pop_tint()
	for i in 4:
		var a := i * PI / 2
		var d := Vector3(cos(a), 0, sin(a))
		# curved bronze arm from the spire to the emitter
		var pts := []
		var rad := []
		for j in 9:
			var t := float(j) / 8.0
			var r := lerpf(0.18, tip, t)
			var y := lerpf(0.55, beam_h, t) + sin(t * PI) * 0.35
			pts.append(d * r + Vector3(0, y, 0))
			rad.append(lerpf(0.05, 0.03, t))
		k.push_tint(BRONZE)
		k.tube("steel", pts, rad, 8, false)
		k.pop_tint()
		# emitter orb in a claw
		var p := d * tip + Vector3(0, beam_h, 0)
		k.push_tint(grey.darkened(0.2))
		k.sphere("chitin", p, Vector3.ONE * 0.09, 6, 10)
		k.pop_tint()
		k.push_tint(Color(1.0, 0.4, 0.3))
		k.sphere("glow", p + d * 0.07, Vector3.ONE * 0.045, 4, 8)
		k.pop_tint()
		# support leg
		k.push_tint(basalt.lightened(0.1))
		k.cyl("rock", d * tip, 0.12, 0.05, beam_h - 0.08, 8)
		k.pop_tint()
	ArchKit.rubble(k, Vector3.ZERO, 1.5, 6, rng, Color(0.42, 0.33, 0.3))
	# detail pass: dust heaped round the plinth, verdigris runs on the arms' feet
	k.push_tint(ArchKit.GROUND.darkened(0.05))
	k.lathe("sand", [Vector2(1.0, -0.03), Vector2(0.82, 0.06), Vector2(0.7, 0.13), Vector2(0.62, 0.17)], 10, true)
	k.pop_tint()
	for i in 4:
		var a := i * PI / 2
		var d := Vector3(cos(a), 0, sin(a))
		k.push_tint(ArchKit.GROUND.darkened(0.1))
		k.push(Transform3D(Basis.IDENTITY, d * 1.5 + Vector3(0, -0.02, 0)))
		k.lathe("sand", [Vector2(0.32, 0.0), Vector2(0.2, 0.06), Vector2(0.12, 0.1)], 8, true)
		k.pop()
		k.pop_tint()
	return {"visibility_end": 160.0, "detail_extras": [ArchKit.ground(k, rng), ArchKit.scatter(k, rng)].filter(func(n): return n != null)}


# =====================================================================================================
# HOME2: city dwelling, 6.9 x 6.25 m base, walls to 3.44 m and a steep shingled spire to 12.5 m.
# Pointed door in the -Z wall. Facet colours EGA 2 / 1 alternate; walls 9 (front/back), 10 (sides), 11 (back).
static func home2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var bx := 3.4375
	var tx := 3.125
	var bz := 3.125
	var h := 3.4375
	var front := Parts.ega(9).lerp(Color(0.75, 0.72, 0.66), 0.5)
	var side := Parts.ega(10).lerp(Color(0.75, 0.72, 0.62), 0.5)
	var back := Parts.ega(11).lerp(Color(0.75, 0.72, 0.66), 0.5)
	ArchKit.grit(k)
	var fk := ArchKit.kit()
	# walls: slabs (inward thickness), pointed door gap
	var ob := [Vector3(-bx, 0, -bz), Vector3(bx, 0, -bz), Vector3(bx, 0, bz), Vector3(-bx, 0, bz)]
	var ot := [Vector3(-tx, h, -bz), Vector3(tx, h, -bz), Vector3(tx, h, bz), Vector3(-tx, h, bz)]
	var cols := [front, side, back, side]
	for i in 4:
		var j := (i + 1) % 4
		k.push_tint(cols[i])
		if i == 0:
			var apex := Vector3(0, 1.875, -bz)
			Parts.slab(k, "stucco", ob[0], Vector3(-0.94, 0, -bz), apex, ot[0], -0.12)
			Parts.slab(k, "stucco", Vector3(0.94, 0, -bz), ob[1], ot[1], apex, -0.12)
			Parts.slab(k, "stucco", apex - Vector3(0.001, 0, 0), apex + Vector3(0.001, 0, 0), ot[1], ot[0], -0.12)
		else:
			Parts.slab(k, "stucco", ob[i], ob[j], ot[j], ot[i], -0.12)
		k.pop_tint()
	# pointed-arch door surround with a glyph keystone
	k.push_tint(STONE)
	for s in [-1.0, 1.0]:
		k.beam("rock", Vector3(s * 1.12, 0, -bz - 0.06), Vector3(0, 2.15, -bz - 0.06), 0.2, 0.2, 0.03, Vector3.FORWARD)
	k.pop_tint()
	k.push_tint(Parts.ega(3))
	k.sphere("chitin", Vector3(0, 2.2, -bz - 0.12), Vector3(0.14, 0.18, 0.08), 5, 10)
	k.pop_tint()
	k.push_tint(STONE.darkened(0.2))
	k.box("rock", Vector3(0, 0.02, -bz + 0.1), Vector3(1.7, 0.04, 0.6), 0.01)
	k.pop_tint()
	# stone footing band all round + rounded corner buttresses
	for i in 4:
		var a: Vector3 = ob[i]
		var b: Vector3 = ob[(i + 1) % 4]
		var xf := Parts.wall_xf(a, b, a + Vector3(0, 1, 0))
		k.push(xf)
		var len := a.distance_to(b)
		if i == 0:
			_stone_course(k, rng, 0.0, bx - 1.25, 0.0, 0.5, -0.02, 0.1)
			_stone_course(k, rng, bx + 1.25, len, 0.0, 0.5, -0.02, 0.1)
		else:
			_stone_course(k, rng, 0.0, len, 0.0, 0.5, -0.02, 0.1)
			# (round windows: drawn by the detail pass below, flush with the battered wall; they used to stand
			# 16..36 cm off the wall face)
		k.pop()
	for c in ob:
		k.push_tint(side.darkened(0.08))
		var cc := c as Vector3
		k.cyl("stucco", cc * Vector3(0.99, 0, 0.99), 0.32, 0.24, h + 0.1, 12)
		k.pop_tint()
		_finial(k, cc * Vector3(0.93, 0, 0.99) + Vector3(0, h + 0.1, 0), 0.9, Parts.ega(3).lerp(Color(0.2, 0.4, 0.4), 0.3))
	# eave cornice
	k.push_tint(front.darkened(0.15))
	k.box("stucco", Vector3(0, h + 0.05, 0), Vector3(tx * 2 + 0.5, 0.18, bz * 2 + 0.5), 0.05)
	k.pop_tint()
	# shingled spire: overlapping courses, facet colours alternate EGA 2 / 1
	var apex_y := 12.5
	var courses := 22
	var base_h := h + 0.14
	var hx := tx + 0.2
	var hz := bz + 0.2
	var fcols := [Parts.ega(2).lerp(Color(0.45, 0.58, 0.42), 0.55), Parts.ega(1).lerp(Color(0.4, 0.46, 0.62), 0.55)]
	for c in courses:
		var t0 := float(c) / courses
		var t1 := float(c + 1) / courses
		var s0 := pow(1.0 - t0, 1.12)
		var s1 := pow(1.0 - t1, 1.12)
		var y0 := lerpf(base_h, apex_y, t0)
		var y1 := lerpf(base_h, apex_y, t1) + 0.06
		var lip := 0.16 * s0 + 0.03
		for f in 4:
			var col: Color = fcols[f % 2]
			k.push_tint(col.darkened(rng.randf_range(0.0, 0.1)).lightened(0.12 if c % 5 == 2 else 0.0))
			var corners0 := [Vector3(-hx * s0 - lip, y0, -hz * s0 - lip), Vector3(hx * s0 + lip, y0, -hz * s0 - lip), Vector3(hx * s0 + lip, y0, hz * s0 + lip), Vector3(-hx * s0 - lip, y0, hz * s0 + lip)]
			var corners1 := [Vector3(-hx * s1, y1, -hz * s1), Vector3(hx * s1, y1, -hz * s1), Vector3(hx * s1, y1, hz * s1), Vector3(-hx * s1, y1, hz * s1)]
			var a: Vector3 = corners0[f]
			var b: Vector3 = corners0[(f + 1) % 4]
			var cc: Vector3 = corners1[(f + 1) % 4]
			var d: Vector3 = corners1[f]
			if s1 < 0.002:
				k.tri_out("chitin", a, b, cc, Vector3(0, y0 - 1.0, 0), 1.0)
			else:
				Parts.slab(k, "chitin", a, b, cc, d, 0.07, 1.0)
			k.pop_tint()
	# hip ridges and bands
	for f in 4:
		var sx := -1.0 if f == 0 or f == 3 else 1.0
		var sz := -1.0 if f < 2 else 1.0
		k.push_tint(BRONZE)
		k.beam("steel", Vector3(sx * (hx + 0.06), base_h, sz * (hz + 0.06)), Vector3(0, apex_y, 0), 0.08, 0.08, 0.02)
		k.pop_tint()
	for band_t in [0.3, 0.62]:
		var s := pow(1.0 - band_t, 1.12)
		var y := lerpf(base_h, apex_y, band_t)
		k.push_tint(BRONZE)
		k.box("steel", Vector3(0, y, 0), Vector3(hx * 2 * s + 0.22, 0.1, hz * 2 * s + 0.22), 0.02)
		k.pop_tint()
		k.push_tint(INLAY)
		k.box("glow_soft", Vector3(0, y + 0.06, 0), Vector3(hx * 2 * s + 0.12, 0.02, hz * 2 * s + 0.12))
		k.pop_tint()
	# spire tip: bronze rod + glowing orb
	k.push_tint(BRONZE)
	k.rod("steel", Vector3(0, apex_y - 0.3, 0), Vector3(0, apex_y + 0.9, 0), 0.05, 8, true, 0.015)
	k.pop_tint()
	k.push_tint(INLAY)
	k.sphere("glow", Vector3(0, apex_y + 0.5, 0), Vector3.ONE * 0.13, 6, 10)
	k.pop_tint()
	# interior: floor, warm lantern
	k.push_tint(Color(0.45, 0.36, 0.3))
	k.box("rock", Vector3(0, 0.02, 0), Vector3(2 * tx - 0.5, 0.04, 2 * bz - 0.6), 0.0)
	k.pop_tint()
	k.push_tint(side.darkened(0.3))
	k.box("stucco", Vector3(0, h - 0.02, 0), Vector3(2 * tx - 0.5, 0.05, 2 * bz - 0.6), 0.0)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.7, 0.4))
	k.sphere("glow_soft", Vector3(0, h - 0.5, 0.5), Vector3.ONE * 0.18, 6, 10)
	k.pop_tint()
	# (the low stone table and its three cushions were removed: "no tables or chairs in buildings", user
	# decision 2026-10-03)
	_home2_detail(k, fk, rng, bx, tx, bz, h, [front, side, back, side])
	return {"visibility_end": 600.0, "detail_extras": ArchKit.extras(k, fk, rng, 60.0),
		"extras": [Arch._room_light("RoomLight", Vector3(0, h - 0.8, 0.4), Color(1.0, 0.72, 0.45), 0.75)]}


## HOME2 detail pass (2026-10-03): stone footing outside, round windows set into the wall (bronze frame, cross
## bars, drip mould, sill), weathered plaster (dirt, streaks, cracks, scars down to the stone), unreadable glyph
## marks, colony retrofit (conduit, junction box, air conditioner, a cable up to the spire, a failing lantern, a
## keypad), sand drifts, and the room: rug, shelf, pots, sacks, a lantern chain, debris.
static func _home2_detail(k: MeshKit, f: MeshKit, rng: RandomNumberGenerator, bx: float, tx: float, bz: float, h: float, cols: Array) -> void:
	var frames := Arch._house_frames(bx, -bz, bz, tx, -bz, bz, h)
	for i in 4:
		var wxf: Transform3D = frames[i][0]
		var len: float = frames[i][1]
		var col: Color = cols[i]
		k.push(wxf)
		f.push(wxf)
		if i == 0:
			_stone_course(k, rng, 0.25, bx - 1.25, 0.0, 0.55, 0.0, 0.09)
			_stone_course(k, rng, bx + 1.25, len - 0.25, 0.0, 0.55, 0.0, 0.09)
		else:
			_stone_course(k, rng, 0.25, len - 0.25, 0.0, 0.55, 0.0, 0.09)
		var wins := []
		if i != 0:
			for wx in [len * 0.3, len * 0.7]:
				_porthole(k, f, rng, wx, 2.0, col)
				wins.append(Rect2(wx - 0.4, 1.55, 0.8, 0.9))
		Arch._wall_weather(k, rng, len, h, col, "stucco", wins, [Vector2(bx - 1.3, bx + 1.3)] if i == 0 else [], 0.55)
		for c in 2:
			ArchKit.crack(f, rng, rng.randf_range(0.6, len - 0.6), rng.randf_range(0.9, h - 0.4), rng.randf_range(0.4, 0.9), rng.randf_range(-PI, PI), 0.02)
		match i:
			0:
				ArchKit.lamp(k, bx + 1.5, 2.15, 0.0, 1, Color(1.0, 0.7, 0.4))
				ArchKit.keypad(f, bx - 1.45, 1.1, 0.0, Color(0.3, 1.0, 0.8))
				_plaster_scar(k, rng, 0.9, 2.4, 0.6, 0.4, col)
			1:
				ArchKit.conduit(k, [Vector3(5.6, 0.6, 0.05), Vector3(5.6, h - 0.35, 0.05), Vector3(0.6, h - 0.35, 0.05)], 0.02, Color(0.36, 0.36, 0.33))
				k.push(Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0)))
				Parts.junction_box(k, 5.6, 1.0, Color(0.45, 0.47, 0.42))
				k.pop()
				ArchKit.graffiti(k, rng, 3.1, 1.0, 1.2, 0.6, 0.024, 2)
			2:
				Arch._ac_unit(k, f, rng, 3.44, 2.65, col, "stucco")
				_plaster_scar(k, rng, 5.6, 1.1, 0.55, 0.4, col)
				ArchKit.graffiti(k, rng, 1.2, 1.0, 1.0, 0.6, 0.024, 1)
			3:
				_plaster_scar(k, rng, 3.2, 2.7, 0.7, 0.45, col)
				ArchKit.graffiti(k, rng, 3.3, 1.05, 1.3, 0.6, 0.024, 2)
		k.pop()
		f.pop()
	# a cable from the conduit up to the spire band, an aerial on the cornice
	ArchKit.cable(f, Vector3(tx - 0.1, h - 0.3, 2.6), Vector3(1.6, h + 3.6, 1.5), 0.3, 0.014)
	Parts.antenna(k, Vector3(-tx + 0.1, h + 0.14, bz - 0.25), 1.6)
	ArchKit.drifts_around(k, rng, -bx - 0.13, bx + 0.13, -bz - 0.13, bz + 0.13, 0.7, 0.32, [[0, bx + 0.13 - 1.3, bx + 0.13 + 1.3]])
	# ---- room (fine kit): door gap at the front
	ArchKit.rug(f, Vector3(0, 0.04, 0.8), 2.8, 2.3, Color(0.45, 0.2, 0.22), 0.05)
	ArchKit.shelf(f, rng, Vector3(-tx + 0.55, 0.04, -1.2), 1.2, 1.55, 0.35, PI / 2)
	for p in [[2.3, -2.3, 0.22, 0.45], [2.55, -1.95, 0.16, 0.32], [2.0, -2.5, 0.13, 0.26]]:
		f.push_tint(Color(0.55, 0.3, 0.2).lerp(Color(0.3, 0.4, 0.35), rng.randf()))
		var r: float = p[2]
		var hh: float = p[3]
		f.push(Transform3D(Basis.IDENTITY, Vector3(p[0], 0.04, p[1])))
		f.lathe("chitin", [Vector2(r * 0.5, 0.0), Vector2(r, hh * 0.35), Vector2(r * 0.85, hh * 0.8), Vector2(r * 0.45, hh), Vector2(r * 0.55, hh * 1.08)], 10, true)
		f.pop()
		f.pop_tint()
	for p in [Vector3(2.45, 0.04, -1.2), Vector3(2.5, 0.04, -0.75), Vector3(2.4, 0.3, -1.0)]:
		f.push_tint(Color(0.52, 0.45, 0.32))
		f.sphere("cloth", p + Vector3(0, 0.18, 0), Vector3(0.22, 0.2, 0.2), 4, 8)
		f.pop_tint()
	f.push_tint(BRONZE.darkened(0.3))
	f.rod("steel", Vector3(0, h - 0.02, 0.5), Vector3(0, h - 0.32, 0.5), 0.008, 4)
	f.pop_tint()
	ArchKit.debris(f, rng, Vector3(0, 0.04, 0), 2.5, 5, [[-1.4, -3.2, 1.4, 2.2]])


## Round window set into a battered wall (wall space, +z out, wall face at z = 0): bronze frame ring, glass with
## the window shader (UV-mapped so the interior parallax works), cross bars, a drip mould and a stone sill.
static func _porthole(k: MeshKit, f: MeshKit, rng: RandomNumberGenerator, u: float, y: float, wall: Color) -> void:
	var r := 0.36
	var old := k.color
	k.color = Color(rng.randf(), rng.randf(), 0.0, 1.0)
	var segs := 18
	for j in segs:
		var a0 := TAU * j / segs
		var a1 := TAU * (j + 1) / segs
		var p0 := Vector3(u + cos(a0) * r, y + sin(a0) * r, 0.012)
		var p1 := Vector3(u + cos(a1) * r, y + sin(a1) * r, 0.012)
		k.tri("window", Vector3(u, y, 0.012), p0, p1, -1.0, Vector2(0.5, 0.5), Vector2(0.5 + cos(a0) * 0.5, 0.5 - sin(a0) * 0.5), Vector2(0.5 + cos(a1) * 0.5, 0.5 - sin(a1) * 0.5))
	k.color = old
	k.push_tint(BRONZE)
	k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(u, y, -0.02)))
	k.lathe("steel", [Vector2(r - 0.01, 0.0), Vector2(r + 0.1, 0.0), Vector2(r + 0.1, 0.06), Vector2(r + 0.05, 0.1), Vector2(r, 0.1), Vector2(r - 0.01, 0.04)], 18, false)
	k.pop()
	k.rod("steel", Vector3(u - r, y, 0.05), Vector3(u + r, y, 0.05), 0.014, 5)
	k.rod("steel", Vector3(u, y - r, 0.05), Vector3(u, y + r, 0.05), 0.014, 5)
	k.pop_tint()
	# drip mould (half ring of stone over the window) and sill
	var pts := []
	var rad := []
	for j in 9:
		var a := PI * j / 8.0
		pts.append(Vector3(u + cos(a) * (r + 0.15), y + sin(a) * (r + 0.15), 0.035))
		rad.append(0.035)
	k.push_tint(STONE)
	k.tube("rock", pts, rad, 6, true)
	k.box("rock", Vector3(u, y - r - 0.13, 0.06), Vector3(0.6, 0.06, 0.14), 0.015)
	k.pop_tint()
	ArchKit.streaks(k, rng, "stucco", wall, VERDIGRIS_STAIN, u - 0.25, u + 0.25, y - r - 0.16, 0.9, 2, 0.02, 0.7)


# =====================================================================================================
# BETON: 4.4 m precast concrete barrier (a triangular prism, ridge 1.9 m) - EGA 2 / 3 / 1 faces.
static func beton(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var hx := 2.1875
	var hz := 1.25
	var h := 1.875
	var conc := Parts.CONCRETE.lerp(Parts.ega(2), 0.12)
	ArchKit.grit(k)
	var fk := ArchKit.kit()
	k.push_tint(conc)
	# main prism with chamfered ridge and end faces
	var c := 0.08
	var sect := [Vector2(-hz, 0), Vector2(hz, 0), Vector2(c * 1.3, h - c), Vector2(-c * 1.3, h - c)]
	for f in 4:
		var a: Vector2 = sect[f]
		var b: Vector2 = sect[(f + 1) % 4]
		k.quad("concrete", Vector3(-hx, a.y, a.x), Vector3(hx, a.y, a.x), Vector3(hx, b.y, b.x), Vector3(-hx, b.y, b.x), -1.0, false)
	k.pop_tint()
	for s in [-1.0, 1.0]:
		k.push_tint(conc.darkened(0.05))
		var pts := []
		for p in sect:
			pts.append(Vector3(s * hx, (p as Vector2).y, (p as Vector2).x))
		if s > 0:
			pts.reverse()
		k.poly("concrete", pts, 1.0)
		k.pop_tint()
	# painted band (EGA 3) across both slopes
	for s in [-1.0, 1.0]:
		var n := Vector3(0, hz, s * (h - c)).normalized()
		var a0 := Vector3(0, 0.55, s * lerpf(hz, c * 1.3, 0.55 / (h - c)))
		var a1 := Vector3(0, 0.85, s * lerpf(hz, c * 1.3, 0.85 / (h - c)))
		k.push_tint(Parts.ega(3).lerp(Color(0.3, 0.45, 0.45), 0.3))
		var q := [Vector3(-hx, a0.y, a0.z) + n * 0.006, Vector3(hx, a0.y, a0.z) + n * 0.006, Vector3(hx, a1.y, a1.z) + n * 0.006, Vector3(-hx, a1.y, a1.z) + n * 0.006]
		if s < 0:
			q.reverse()
		k.poly("paint", q)
		k.pop_tint()
	# lifting eyes on the ridge
	for x in [-1.3, 1.3]:
		k.push_tint(Parts.STEEL.darkened(0.2))
		k.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(x, h - 0.02, 0)))
		k.lathe("rust", [Vector2(0.09, -0.02), Vector2(0.09, 0.02)], 10, false)
		k.pop()
		k.pop_tint()
	# hazard chevrons on the ends
	for s in [-1.0, 1.0]:
		k.push(Transform3D(Basis(Vector3.UP, s * PI / 2), Vector3(s * (hx + 0.004), 0, 0)))
		Parts.hazard_strip(k, -0.7, 0.15, 1.4, 0.18, 0.0, 0.2)
		k.pop()
	ArchKit.rubble(k, Vector3.ZERO, 2.8, 12, rng, Color(0.5, 0.45, 0.4))
	# detail pass: rust bleeding from the lifting eyes, cracks, spray marks, a spalled corner with rebar
	for side in [-1.0, 1.0]:
		var fr := Parts.wall_xf(Vector3(side * hx, 0, side * -hz), Vector3(-side * hx, 0, side * -hz), Vector3(side * hx, h - c, side * -c * 1.3))
		k.push(fr)
		fk.push(fr)
		var sl := Vector2(hz - c * 1.3, h - c).length()
		ArchKit.streaks(k, rng, "concrete", conc, ArchKit.RUST, hx - 1.3 - 0.15, hx - 1.3 + 0.15, sl - 0.05, 1.2, 2, 0.004, 0.85)
		ArchKit.streaks(k, rng, "concrete", conc, ArchKit.RUST, hx + 1.3 - 0.15, hx + 1.3 + 0.15, sl - 0.05, 1.0, 2, 0.004, 0.85)
		ArchKit.streaks(k, rng, "concrete", conc, ArchKit.WATER, 0.4, 2 * hx - 0.4, sl - 0.1, 1.5, 6, 0.008, 0.6)
		ArchKit.crack(fk, rng, rng.randf_range(0.8, 3.4), sl - 0.1, rng.randf_range(0.6, 1.1), -PI / 2 + rng.randf_range(-0.4, 0.4), 0.014)
		ArchKit.crack(fk, rng, rng.randf_range(0.5, 3.8), 0.2, rng.randf_range(0.4, 0.7), PI / 2 + rng.randf_range(-0.5, 0.5), 0.014)
		ArchKit.graffiti(k, rng, hx + side * 0.9, 1.45, 1.4, 0.45, 0.02, 2)
		k.pop()
		fk.pop()
	# spalled corner: a chunk knocked off the ridge end, bent rebar sticking out
	k.push_tint(conc.darkened(0.25))
	k.box("rock", Vector3(hx - 0.12, h - 0.25, 0.0), Vector3(0.22, 0.2, 0.3), 0.04)
	k.pop_tint()
	fk.push_tint(Color(0.35, 0.22, 0.14))
	fk.tube("rust", [Vector3(hx - 0.1, h - 0.2, -0.06), Vector3(hx + 0.06, h - 0.12, -0.08), Vector3(hx + 0.12, h + 0.05, -0.15)], [0.012, 0.012, 0.012], 5, true)
	fk.tube("rust", [Vector3(hx - 0.1, h - 0.22, 0.07), Vector3(hx + 0.08, h - 0.2, 0.1), Vector3(hx + 0.18, h - 0.1, 0.2)], [0.012, 0.012, 0.012], 5, true)
	fk.pop_tint()
	return {"visibility_end": 220.0, "detail_extras": ArchKit.extras(k, fk, rng, 50.0)}


# =====================================================================================================
# DECOBASE: 5 m three-sided city monument spire (EGA 12 / 13 / 15 faces): glazed ceramic with bronze bands.
static func decobase(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var c0 := Vector3(0.62, 0, -0.62)
	var c1 := Vector3(-0.62, 0, 0.62)
	var c2 := Vector3(0.62, 0, 0.62)
	var ctr := (c0 + c1 + c2) / 3.0
	var corners := [c0, c1, c2]
	var cols := [Parts.ega(12), Parts.ega(13), Parts.ega(15)]
	var levels := [0.0, 0.5, 0.62, 2.3, 2.42, 5.0]
	var scales := [1.05, 1.0, 0.86, 0.5, 0.46, 0.0]
	for li in levels.size() - 1:
		for f in 3:
			var a: Vector3 = corners[f]
			var b: Vector3 = corners[(f + 1) % 3]
			var s0: float = scales[li]
			var s1: float = scales[li + 1]
			var A := ctr.lerp(a, s0) + Vector3(0, levels[li], 0)
			var B := ctr.lerp(b, s0) + Vector3(0, levels[li], 0)
			var C := ctr.lerp(b, s1) + Vector3(0, levels[li + 1], 0)
			var D := ctr.lerp(a, s1) + Vector3(0, levels[li + 1], 0)
			var band := li == 1 or li == 3
			var col: Color = BRONZE if band else (cols[f] as Color).lerp(Color(0.6, 0.55, 0.5), 0.35)
			k.push_tint(col)
			var key := "steel" if band else "chitin"
			var mid := Vector3(ctr.x, (float(levels[li]) + float(levels[li + 1])) * 0.5, ctr.z)
			if s1 > 0.0:
				k.tri_out(key, A, B, C, mid, 1.0 if band else -1.0)
				k.tri_out(key, A, C, D, mid, 1.0 if band else -1.0)
			else:
				k.tri_out(key, A, B, C, mid)
			k.pop_tint()
	k.push_tint(INLAY)
	k.sphere("glow", ctr + Vector3(0, 2.36, 0), Vector3.ONE * 0.12, 5, 8)
	k.pop_tint()
	k.push_tint(STONE.darkened(0.2))
	k.cyl("rock", ctr, 1.1, 1.0, 0.1, 6)
	k.pop_tint()
	ArchKit.rubble(k, ctr, 1.6, 6, rng, Color(0.45, 0.35, 0.32))
	# leftover detail pass (2026-10-03): dust and grime rising up the glazed faces, verdigris and rust runs from
	# the bronze bands, crazed / chipped glaze, hairline cracks, a sand skirt round the plinth (Detail/Ground),
	# the inlay orb's socket sooty (decals clipped to each face, 2..5 mm off it)
	var Decor := load("res://scripts/art/models_decor.gd")
	var f := ArchKit.kit()
	for li in [0, 2, 4]:
		for fi in 3:
			var a: Vector3 = corners[fi]
			var b: Vector3 = corners[(fi + 1) % 3]
			var s0: float = scales[li]
			var s1: float = scales[li + 1]
			var A := ctr.lerp(a, s0) + Vector3(0, levels[li], 0)
			var B := ctr.lerp(b, s0) + Vector3(0, levels[li], 0)
			var C := ctr.lerp(b, s1) + Vector3(0, levels[li + 1], 0)
			var D := ctr.lerp(a, s1) + Vector3(0, levels[li + 1], 0)
			var pts := [A, B, C, D] if s1 > 0.0 else [A, B, C]
			var n := (B - A).cross(C - A).normalized()
			if n.dot((A + C) * 0.5 - Vector3(ctr.x, (float(levels[li]) + float(levels[li + 1])) * 0.5, ctr.z)) < 0.0:
				n = -n
			var col: Color = (cols[fi] as Color).lerp(Color(0.6, 0.55, 0.5), 0.35)
			var xf: Transform3D = Decor._cap_frame(pts, n)
			var poly: PackedVector2Array = Decor._cap_poly(xf, pts)
			var bb := Rect2(poly[0], Vector2.ZERO)
			for q in poly:
				bb = bb.expand(q)
			k.push(xf)
			f.push(xf)
			var dc := Vector2(bb.get_center().x, bb.position.y)
			Decor._decal(k, "chitin", poly, Decor._blob(rng, dc, bb.size.x * 0.75, minf(bb.size.y * 0.7, 0.8), 14), col.lerp(ArchKit.SAND.darkened(0.3), 0.7), 0.002, col, dc)
			for si in rng.randi_range(2, 4):
				var top := Vector2(rng.randf_range(bb.position.x + bb.size.x * 0.2, bb.end.x - bb.size.x * 0.2), bb.end.y + 0.02)
				var stain: Color = VERDIGRIS_STAIN if si % 2 == 0 else Color(0.2, 0.14, 0.1)
				Decor._decal(k, "chitin", poly, Decor._run(top, rng.randf_range(0.05, 0.1), bb.size.y * rng.randf_range(0.3, 0.75), rng), col.lerp(stain, 0.7), 0.0035, col, top - Vector2(0, 0.05))
			for si in rng.randi_range(3, 7):
				var p := Vector2(rng.randf_range(bb.position.x, bb.end.x), rng.randf_range(bb.position.y, bb.end.y))
				var r := rng.randf_range(0.015, 0.045)
				Decor._decal(f, "rock", poly, Decor._blob(rng, p, r * 1.4, r, 7), STONE.darkened(0.15), 0.004)
			if bb.size.y > 0.5:
				var cp := Vector2(rng.randf_range(bb.position.x * 0.4, bb.end.x * 0.4), bb.end.y + 0.02)
				var ang := -PI * 0.5 + rng.randf_range(-0.4, 0.4)
				var left := PackedVector2Array()
				var right := PackedVector2Array()
				for ci in 6:
					var d := Vector2(cos(ang), sin(ang))
					var wdt := lerpf(0.01, 0.003, ci / 5.0)
					left.append(cp + Vector2(-d.y, d.x) * wdt)
					right.append(cp - Vector2(-d.y, d.x) * wdt)
					cp += d * rng.randf_range(0.05, 0.11)
					ang += rng.randf_range(-0.5, 0.5)
				right.reverse()
				Decor._decal(f, "matte", poly, left + right, Color(0.12, 0.09, 0.08), 0.005)
			k.pop()
			f.pop()
	# verdigris bloom on the bronze bands
	for li in [1, 3]:
		var y: float = (float(levels[li]) + float(levels[li + 1])) * 0.5
		for fi in 3:
			var a: Vector3 = corners[fi]
			var b: Vector3 = corners[(fi + 1) % 3]
			var s: float = (float(scales[li]) + float(scales[li + 1])) * 0.5
			for vi in 3:
				var p := ctr.lerp(ctr.lerp(a, s).lerp(ctr.lerp(b, s), rng.randf_range(0.2, 0.8)), 1.004) + Vector3(0, y, 0)
				f.push_tint(ArchKit.VERDIGRIS)
				f.sphere("matte", p, Vector3(0.06, 0.035, 0.06), 3, 6)
				f.pop_tint()
	k.push_tint(ArchKit.GROUND.darkened(0.05))
	k.push(Transform3D(Basis.IDENTITY, ctr))
	k.lathe("sand", [Vector2(1.5, -0.03), Vector2(1.2, 0.06), Vector2(1.06, 0.12), Vector2(1.0, 0.14)], 12, true)
	k.pop()
	k.pop_tint()
	return {"visibility_end": 400.0, "detail_extras": ArchKit.extras(k, f, rng, 50.0)}
