extends RefCounted
## Imperial architecture (planet 1 arrival compound, and imperial buildings shared by all planets):
## house side-wall linings (MURH, drawn by the houses), laser-fence pylons and beams, prefab habitat modules, the arrival hall.
## Style: precast concrete + painted steel, hazard markings, bolted panels, service pipes, lamps.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const Decor := preload("res://scripts/art/models_decor.gd")

const MODELS := {
	"MURH": "murh",
	"MURINVIS": "murinvis",
	"FILASER": "filaser",
	"FILASER1": "filaser1",
	"FILROUGE": "filrouge",
	"FILVERT": "filvert",
	"FIL": "fil",
	"LIEN": "lien",
	"MAISON": "maison",
	"MAISNEW": "maisnew",
	"MAIMAIRE": "maimaire",
	"MAIRH": "mairh",
	"OBELISQU": "obelisqu",
	"PLATER": "plater",
	"PLATEF": "platef",
}

const U := 1.0 / 16.0


# =====================================================================================================
# MURH: the inner lining face of a planet 1 house side wall, not a free-standing wall. The original draws each
# MAISON / MAISNEW side wall as two one-sided faces: the house's own outer face and a MURH (id 100) one unit inside
# it, leaning with it, facing the room (all 20 MURH of the game are those 10 houses' side walls, MONDE1 only).
# The remake's house art already draws both faces of its side walls (battered shell slab, windows, weathering
# outside, the room inside), so MURH draws nothing in the remake looks: the old art here was a 6.4 m perimeter
# wall panel (buttresses, waler beams and spray marks in the room, its front with lamps and a sign proud of the
# house outside, over the house's windows), i.e. a perimeter wall running through every house (2026-10-03).
# The root keeps the original face as its collision hull (solid at load) and the classic look still draws it.
# tests/test_logic.gd (_wall_art_cover) checks that every MURH lies on a side wall of a house whose art covers it.
static func murh(_k: MeshKit, _rng: RandomNumberGenerator) -> Dictionary:
	return {"lods": false, "no_shadow": true}


# =====================================================================================================
# MURINVIS: laser-fence junction pylon (planet 1). Diamond footprint 3.1 m, emitters at the 4 tips at 0.94 m.
static func murinvis(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := ArchKit.kit()
	_pylon_imperial(k, rng)
	_pylon_weather(k, f, rng)
	return {"visibility_end": 160.0, "detail_extras": ArchKit.extras(k, f, rng, 55.0)}


## Pylon detail pass: streaks under the cap, dirt on the column, hazard pictograms, a unit number, loose cables
## to two emitters, sand piled against the column and along the arm rails.
static func _pylon_weather(k: MeshKit, f: MeshKit, rng: RandomNumberGenerator) -> void:
	var col := Color(0.62, 0.6, 0.55)
	for i in 4:
		var fr := Transform3D(Basis(Vector3.UP, i * PI / 2), Vector3(0, 0, 0.212))
		k.push(fr)
		f.push(fr)
		ArchKit.streaks(k, rng, "paint_panel", col, ArchKit.RUST, -0.17, 0.17, 1.1, 0.55, 2, 0.004, 0.85)
		k.push(Transform3D(Basis.IDENTITY, Vector3(0, 0.21, 0)))
		ArchKit.base_stain(k, rng, "paint_panel", col, ArchKit.DIRT, -0.2, 0.2, 0.25, 0.008, 0.85)
		k.pop()
		if i % 2 == 0:
			ArchKit.hazard_sign(f, 0.0, 0.78, 0.13, 0.02)
		else:
			ArchKit.stencil_digits(f, str(3 + i), -0.04, 0.72, 0.13, 0.02)
		k.pop()
		f.pop()
		var a := i * PI / 2
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		ArchKit.sand_drift(k, rng, d * 0.27 - side * 0.25, d * 0.27 + side * 0.25, d, 0.35, 0.2)
		ArchKit.sand_drift(k, rng, d * 0.45 + side * 0.12, d * 1.35 + side * 0.12, side, 0.3, 0.1)
	for i in [0, 2]:
		var a := float(i) * PI / 2
		var d := Vector3(cos(a), 0, sin(a))
		ArchKit.cable(f, Vector3(0, 1.0, 0) + d * 0.22, d * 1.42 + Vector3(0, 0.8, 0), 0.25, 0.014)
	ArchKit.cable(f, Vector3(0.1, 0.25, 0.22), Vector3(0.9, 0.03, 0.6), 0.0, 0.016, Color(0.3, 0.12, 0.08))


static func _pylon_imperial(k: MeshKit, rng: RandomNumberGenerator) -> void:
	var tip := 1.5
	var beam_h := 0.9375
	# concrete footing (a diamond pad) with bevel
	k.push_tint(Parts.CONCRETE.darkened(0.1))
	k.push(Transform3D(Basis(Vector3.UP, PI / 4), Vector3.ZERO))
	k.box("concrete", Vector3(0, 0.05, 0), Vector3(0.9, 0.14, 0.9), 0.03)
	k.pop()
	k.pop_tint()
	# arms along the 4 axes: low ground rails + emitter posts
	for i in 4:
		var a := i * PI / 2
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		k.push_tint(Parts.CONCRETE.darkened(0.14))
		k.beam("concrete", d * 0.35 + Vector3(0, 0.04, 0), d * (tip + 0.08) + Vector3(0, 0.04, 0), 0.22, 0.1, 0.02)
		k.pop_tint()
		# cable tray along the rail
		k.push_tint(Parts.RUBBER)
		k.rod("rubber", d * 0.3 + side * 0.06 + Vector3(0, 0.11, 0), d * (tip - 0.1) + side * 0.06 + Vector3(0, 0.11, 0), 0.022, 6)
		k.pop_tint()
		# emitter post
		var p := d * tip
		k.push_tint(Parts.DARK_STEEL)
		k.box("paint", p + Vector3(0, 0.12, 0), Vector3(0.24, 0.1, 0.24), 0.02)
		k.box("paint", p + Vector3(0, beam_h * 0.5 + 0.06, 0), Vector3(0.1, beam_h, 0.1), 0.015)
		k.pop_tint()
		k.push_tint(Parts.HAZARD)
		k.box("paint", p + Vector3(0, 0.45, 0), Vector3(0.11, 0.12, 0.11), 0.01)
		k.pop_tint()
		# emitter head facing outward along d
		k.push(Transform3D(Basis(Vector3.UP, -a), p + Vector3(0, beam_h, 0)))
		k.push_tint(Color(0.3, 0.31, 0.33))
		k.box("steel", Vector3(0.02, 0, 0), Vector3(0.2, 0.16, 0.16), 0.025)
		k.pop_tint()
		k.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(0.12, 0, 0)))
		k.push_tint(Parts.DARK_STEEL)
		k.cyl("steel", Vector3(0, -0.02, 0), 0.06, 0.045, 0.06, 12)
		k.pop_tint()
		k.push_tint(Color(1.0, 0.35, 0.25))
		k.disc("glow", Vector3(0, 0.041, 0), 0.035, 10, true)
		k.pop_tint()
		k.pop()
		k.pop()
	# central capacitor column
	k.push_tint(Color(0.62, 0.6, 0.55))
	k.box("paint_panel", Vector3(0, 0.62, 0), Vector3(0.42, 1.0, 0.42), 0.04)
	k.pop_tint()
	k.push_tint(Parts.DARK_STEEL)
	k.box("paint", Vector3(0, 1.16, 0), Vector3(0.5, 0.08, 0.5), 0.02)
	k.box("paint", Vector3(0, 0.16, 0), Vector3(0.5, 0.1, 0.5), 0.02)
	k.pop_tint()
	for i in 4:
		k.push(Transform3D(Basis(Vector3.UP, i * PI / 2), Vector3.ZERO))
		k.push(Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.212)))
		Parts.vent(k, 0.0, 0.5, 0.24, 0.3)
		Parts.hazard_strip(k, -0.2, 0.9, 0.4, 0.08, 0.004, 0.08)
		k.pop()
		k.pop()
	# insulator stack + beacon
	for i in 4:
		k.push_tint(Color(0.55, 0.3, 0.2))
		k.cyl("plastic", Vector3(0, 1.2 + i * 0.06, 0), 0.09, 0.07, 0.04, 12)
		k.pop_tint()
	k.push_tint(Parts.STEEL)
	k.cyl("steel", Vector3(0, 1.2, 0), 0.03, 0.03, 0.3, 8)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.15, 0.08))
	k.sphere("glow", Vector3(0, 1.52, 0), Vector3.ONE * 0.05, 5, 10)
	k.pop_tint()
	ArchKit.rubble(k, Vector3.ZERO, 1.4, 6, rng)  # Detail/Scatter, clipped per placement (scatter_clip.gd)


# =====================================================================================================
# Laser fence beams: FILASER (9.5 m), FILASER1/FILROUGE/FILVERT (6.4 m), at 0.94 m.
static func _beam(k: MeshKit, half: float, h: float, col: Color, width := 0.07) -> void:
	k.push_tint(col)
	var a := Vector3(-half, h, 0)
	var b := Vector3(half, h, 0)
	for i in 3:
		var ang := i * PI / 3.0
		var off := Vector3(0, cos(ang), sin(ang)) * width
		k.quad("laser", a - off, b - off, b + off, a + off)
	k.pop_tint()


static func filaser(k: MeshKit, _rng: RandomNumberGenerator) -> Dictionary:
	_beam(k, 4.75, 0.9375, Color(1.0, 0.3, 0.22))
	return {"lods": false, "no_shadow": true, "visibility_end": 180.0}


static func filaser1(k: MeshKit, _rng: RandomNumberGenerator) -> Dictionary:
	_beam(k, 3.1875, 0.9375, Color(1.0, 0.3, 0.22))
	return {"lods": false, "no_shadow": true, "visibility_end": 180.0}


static func filrouge(k: MeshKit, _rng: RandomNumberGenerator) -> Dictionary:
	_beam(k, 3.1875, 0.9375, Color(1.0, 0.12, 0.05), 0.09)
	return {"lods": false, "no_shadow": true, "visibility_end": 180.0}


static func filvert(k: MeshKit, _rng: RandomNumberGenerator) -> Dictionary:
	_beam(k, 3.125, 0.9375, Color(0.25, 1.0, 0.35))
	return {"lods": false, "no_shadow": true, "visibility_end": 180.0}


static func fil(k: MeshKit, _rng: RandomNumberGenerator) -> Dictionary:
	_beam(k, 1.625, 5.0, Color(0.5, 0.8, 1.0), 0.05)
	return {"lods": false, "no_shadow": true, "visibility_end": 180.0}


# =====================================================================================================
# LIEN: cable barrier between two posts 6.25 m apart, with a hanging warning pennant (EGA 6 / cables EGA 4).
static func lien(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var hw := 3.125
	var top := 1.5
	for s in [-1.0, 1.0]:
		var x: float = s * hw
		k.push_tint(Parts.CONCRETE.darkened(0.1))
		k.cyl("concrete", Vector3(x, 0, 0), 0.16, 0.13, 0.12, 10)
		k.pop_tint()
		k.push_tint(Parts.HAZARD)
		k.cyl("paint", Vector3(x, 0.1, 0), 0.05, 0.045, top - 0.1, 10)
		k.pop_tint()
		for j in 4:
			k.push_tint(Parts.RUBBER)
			k.cyl("paint", Vector3(x, 0.2 + j * 0.35, 0), 0.052, 0.052, 0.14, 10, true)
			k.pop_tint()
		k.push_tint(Parts.DARK_STEEL)
		k.sphere("steel", Vector3(x, top + 0.02, 0), Vector3(0.07, 0.05, 0.07), 4, 10)
		k.pop_tint()
		k.push_tint(Color(1.0, 0.5, 0.1))
		k.sphere("glow_soft", Vector3(x, top + 0.09, 0), Vector3.ONE * 0.03, 4, 8)
		k.pop_tint()
	# sagging cables (EGA 4 red)
	var red := Parts.ega(4).lightened(0.1)
	k.push_tint(red)
	for hh in [top - 0.05, 0.75]:
		var pts := []
		var rad := []
		for i in 13:
			var t := float(i) / 12.0
			var x := lerpf(-hw, hw, t)
			pts.append(Vector3(x, hh - sin(PI * t) * 0.18, -0.02))
			rad.append(0.012)
		k.tube("rubber", pts, rad, 6, false)
	k.pop_tint()
	# triangular pennant (EGA 6) hanging from the upper cable, with a stencilled stripe
	var brown := Parts.ega(6).lightened(0.15)
	k.push_tint(brown)
	var apex := Vector3(0, 0.45, -0.12)
	var l := Vector3(-2.1, top - 0.2, -0.04)
	var r := Vector3(2.1, top - 0.2, -0.04)
	var n := 8
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var a0 := l.lerp(r, t0) + Vector3(0, -sin(PI * t0) * 0.1, 0)
		var a1 := l.lerp(r, t1) + Vector3(0, -sin(PI * t1) * 0.1, 0)
		k.tri("cloth", a0, a1, apex)
		k.tri("cloth", a0, apex, a1)
	k.pop_tint()
	k.push_tint(Parts.HAZARD)
	k.tri("cloth", Vector3(-0.5, 1.02, -0.095), Vector3(0.5, 1.02, -0.095), Vector3(0, 0.75, -0.105))
	k.pop_tint()
	ArchKit.rubble(k, Vector3(0, 0, 0), 3.0, 6, rng)  # Detail/Scatter: clipped per placement (it fell in house 82 and the hall)
	# detail pass: sand heaped round the post feet, a hazard plate wired to each post
	var f := ArchKit.kit()
	for sx in [-1.0, 1.0]:
		k.push_tint(ArchKit.GROUND.darkened(rng.randf_range(0.0, 0.1)))
		k.push(Transform3D(Basis.IDENTITY, Vector3(sx * hw, -0.02, 0)))
		k.lathe("sand", [Vector2(0.55, 0.0), Vector2(0.35, 0.06), Vector2(0.2, 0.14), Vector2(0.14, 0.2)], 9, true)
		k.pop()
		k.pop_tint()
		f.push(Transform3D(Basis.IDENTITY, Vector3(sx * hw, 0, -0.055)))
		f.push(Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
		f.push_tint(Color(0.75, 0.72, 0.62))
		f.box("paint", Vector3(0, 1.1, -0.006), Vector3(0.22, 0.2, 0.012), 0.004)
		f.pop_tint()
		ArchKit.hazard_sign(f, 0.0, 1.1, 0.15, 0.002)
		f.pop()
		f.push_tint(Parts.DARK_STEEL)
		f.rod("steel", Vector3(-0.1, 1.2, 0.0), Vector3(-0.04, 1.24, 0.05), 0.004, 3)
		f.rod("steel", Vector3(0.1, 1.2, 0.0), Vector3(0.04, 1.24, 0.05), 0.004, 3)
		f.pop_tint()
		f.pop()
	return {"visibility_end": 150.0, "detail_extras": ArchKit.extras(k, f, rng, 45.0)}


# =====================================================================================================
# Houses: 6.9 x 6.6 m habitat modules, battered walls, a door opening 2 m wide in the -Z wall.
# Shared shell with an interior; `roof` selects the roof type.

## Draws a hollow battered-wall shell. Outer bottom half-extents (bx, bz0..bz1), outer top half-extents at `h`.
## The front wall (-Z) has a door gap of half-width `dw` and height `dh`.
static func _shell(k: MeshKit, bx: float, bz0: float, bz1: float, tx: float, tz0: float, tz1: float, h: float, dw: float, dh: float,
		wall_col: Color, side_col: Color, t := 0.1, tri_door := false) -> void:
	# corners (bottom/top) outer
	var ob := [Vector3(-bx, 0, bz0), Vector3(bx, 0, bz0), Vector3(bx, 0, bz1), Vector3(-bx, 0, bz1)]
	var ot := [Vector3(-tx, h, tz0), Vector3(tx, h, tz0), Vector3(tx, h, tz1), Vector3(-tx, h, tz1)]
	var cols := [wall_col, side_col, wall_col.darkened(0.05), side_col]
	for i in 4:
		var j := (i + 1) % 4
		var a: Vector3 = ob[i]
		var b: Vector3 = ob[j]
		var c: Vector3 = ot[j]
		var d: Vector3 = ot[i]
		k.push_tint(cols[i])
		if i == 0 and tri_door:
			# front wall with a pointed (triangular) door gap
			var apex := Vector3(0, dh, a.z + (d.z - a.z) * dh / h)
			Parts.slab(k, "paint_panel", a, Vector3(-dw, 0, a.z), apex, d, -t)
			Parts.slab(k, "paint_panel", Vector3(dw, 0, a.z), b, c, apex, -t)
			Parts.slab(k, "paint_panel", apex - Vector3(0.001, 0, 0), apex + Vector3(0.001, 0, 0), c, d, -t)
		elif i == 0:
			# front wall with a door gap: three slabs (left, right, lintel)
			var gl := Vector3(-dw, 0, a.z)
			var gr := Vector3(dw, 0, a.z)
			var ltop := d.lerp(c, (tx - dw) / (2.0 * tx))
			var rtop := d.lerp(c, (tx + dw) / (2.0 * tx))
			Parts.slab(k, "paint_panel", a, gl, ltop + Vector3(0, 0, 0), d, -t)
			Parts.slab(k, "paint_panel", gr, b, c, rtop, -t)
			var zl := a.z + (d.z - a.z) * dh / h
			var xl := lerpf(a.x, d.x, dh / h)
			Parts.slab(k, "paint_panel", Vector3(-dw, dh, zl), Vector3(dw, dh, zl), rtop, ltop, -t)
		else:
			Parts.slab(k, "paint_panel", a, b, c, d, -t)
		k.pop_tint()


static func _door_frame(k: MeshKit, z: float, dw: float, dh: float, depth: float) -> void:
	k.push_tint(Parts.DARK_STEEL)
	k.box("paint", Vector3(-dw - 0.06, dh * 0.5, z + depth * 0.5), Vector3(0.14, dh + 0.1, depth + 0.1), 0.02)
	k.box("paint", Vector3(dw + 0.06, dh * 0.5, z + depth * 0.5), Vector3(0.14, dh + 0.1, depth + 0.1), 0.02)
	k.box("paint", Vector3(0, dh + 0.07, z + depth * 0.5), Vector3(dw * 2 + 0.26, 0.16, depth + 0.1), 0.02)
	k.pop_tint()
	k.push(Transform3D(Basis.IDENTITY, Vector3(0, 0, z - 0.051)))
	k.push(Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	Parts.hazard_strip(k, -dw - 0.13, dh + 0.0, dw * 2 + 0.26, 0.14, 0.0, 0.14)
	k.pop()
	k.pop()
	# threshold plate
	k.push_tint(Parts.STEEL)
	k.box("steel", Vector3(0, 0.015, z + depth * 0.5), Vector3(dw * 2, 0.03, depth + 0.3), 0.005)
	k.pop_tint()


static func _interior(k: MeshKit, hx: float, z0: float, z1: float, h: float, floor_col := Color(0.35, 0.34, 0.33)) -> void:
	# floor slab + ceiling with a light panel
	k.push_tint(floor_col)
	k.box("concrete", Vector3(0, 0.02, (z0 + z1) * 0.5), Vector3(hx * 2, 0.04, z1 - z0), 0.0)
	k.pop_tint()
	k.push_tint(Color(0.55, 0.55, 0.53))
	k.box("paint_panel", Vector3(0, h + 0.03, (z0 + z1) * 0.5), Vector3(hx * 2, 0.06, z1 - z0), 0.0)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.92, 0.8))
	k.box("glow_soft", Vector3(0, h - 0.01, (z0 + z1) * 0.5), Vector3(1.4, 0.03, 0.5), 0.0)
	k.pop_tint()
	# a bunk, a locker and a console against the back wall
	k.push_tint(Color(0.45, 0.47, 0.48))
	k.box("paint", Vector3(-hx + 0.55, 0.3, z1 - 1.1), Vector3(0.9, 0.12, 2.0), 0.02)
	k.box("paint", Vector3(hx - 0.35, 0.6, z1 - 0.4), Vector3(0.6, 1.2, 0.5), 0.02)
	k.box("paint", Vector3(0.6, 0.45, z1 - 0.35), Vector3(1.2, 0.9, 0.5), 0.02)
	k.pop_tint()
	k.push_tint(Color(0.3, 0.35, 0.55))
	k.box("cloth", Vector3(-hx + 0.55, 0.42, z1 - 1.1), Vector3(0.84, 0.12, 1.94), 0.04)
	k.pop_tint()
	k.panel("screen", Vector3(0.15, 0.95, z1 - 0.12), Vector3(0.9, 0, 0), Vector3(0, 0.5, 0.0))


static func _house_trim(k: MeshKit, bx: float, bz0: float, bz1: float, tx: float, tz0: float, tz1: float, h: float, dw: float, rng: RandomNumberGenerator) -> void:
	# concrete plinth around the base
	k.push_tint(Parts.CONCRETE.darkened(0.05))
	k.box("concrete", Vector3(-(bx + dw) * 0.5 - 0.02, 0.13, bz0 - 0.02), Vector3(bx - dw - 0.1, 0.3, 0.2), 0.02)
	k.box("concrete", Vector3((bx + dw) * 0.5 + 0.02, 0.13, bz0 - 0.02), Vector3(bx - dw - 0.1, 0.3, 0.2), 0.02)
	k.box("concrete", Vector3(0, 0.13, bz1 + 0.02), Vector3(bx * 2 + 0.2, 0.3, 0.2), 0.02)
	k.box("concrete", Vector3(-bx - 0.02, 0.13, (bz0 + bz1) * 0.5), Vector3(0.2, 0.3, bz1 - bz0 + 0.2), 0.02)
	k.box("concrete", Vector3(bx + 0.02, 0.13, (bz0 + bz1) * 0.5), Vector3(0.2, 0.3, bz1 - bz0 + 0.2), 0.02)
	k.pop_tint()
	# steel corner posts following the batter
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var bz := bz0 if c.y < 0 else bz1
		var tz := tz0 if c.y < 0 else tz1
		k.push_tint(Parts.DARK_STEEL)
		k.beam("paint", Vector3(c.x * (bx + 0.02), 0, bz + c.y * 0.02), Vector3(c.x * (tx + 0.02), h, tz + c.y * 0.02), 0.2, 0.2, 0.025)
		k.pop_tint()
	# eave band
	k.push_tint(Parts.DARK_STEEL.lightened(0.08))
	k.box("paint", Vector3(0, h - 0.08, tz0 - 0.02), Vector3(tx * 2 + 0.3, 0.2, 0.16), 0.02)
	k.box("paint", Vector3(0, h - 0.08, tz1 + 0.02), Vector3(tx * 2 + 0.3, 0.2, 0.16), 0.02)
	k.box("paint", Vector3(-tx - 0.02, h - 0.08, (tz0 + tz1) * 0.5), Vector3(0.16, 0.2, tz1 - tz0 + 0.3), 0.02)
	k.box("paint", Vector3(tx + 0.02, h - 0.08, (tz0 + tz1) * 0.5), Vector3(0.16, 0.2, tz1 - tz0 + 0.3), 0.02)
	k.pop_tint()
	# loose debris outside only (the scatter used to fall inside the house too), the door approach kept clear
	ArchKit.ground_debris(k, rng, Vector3(0, 0, (bz0 + bz1) * 0.5), maxf(bx, bz1) + 1.8, 12, [[-bx - 0.2, bz0 - 0.2, bx + 0.2, bz1 + 0.2], [-1.4, bz0 - 2.5, 1.4, bz0]])


## Window on a battered side wall: `side` = +1 (+X wall) / -1 (-X wall), at depth z along the wall.
static func _side_window(k: MeshKit, side: float, bx: float, tx: float, h: float, z: float, y: float, w: float, wh: float) -> void:
	var xb := side * bx
	var xt := side * tx
	var x := lerpf(xb, xt, y / h)
	var slope := (tx - bx) / h
	var tr := Parts.wall_xf(Vector3(xb, 0, z + side * w * 0.5), Vector3(xb, 0, z - side * w * 0.5), Vector3(xb + side * slope, 1.0, z + side * w * 0.5))
	# wall_xf origin at the bottom-left of the window span, wall-space y goes up the batter
	k.push(tr * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.06)))
	Parts.window(k, w * 0.5, y, w, wh, Parts.DARK_STEEL, 1, true, true)
	k.pop()


static func _front_window(k: MeshKit, zb: float, zt: float, h: float, x: float, y: float, w: float, wh: float, back := false) -> void:
	var z := zb
	var s := -1.0 if not back else 1.0
	var slope := (zt - zb) / h
	var tr := Parts.wall_xf(Vector3(x - s * w * 0.5, 0, z), Vector3(x + s * w * 0.5, 0, z), Vector3(x - s * w * 0.5, 1.0, z + slope))
	k.push(tr * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.06)))
	Parts.window(k, w * 0.5, y, w, wh, Parts.DARK_STEEL, 1, true, true)
	k.pop()


# ---- detail pass helpers (2026-10-03) ----------------------------------------------------------------------

## Outer wall frames of a battered house shell (wall space: x along the wall left to right seen from outside,
## y up the wall, +z out): [front (-Z), +X side, back (+Z), -X side], each [Transform3D, length].
static func _house_frames(bx: float, bz0: float, bz1: float, tx: float, tz0: float, tz1: float, h: float) -> Array:
	return [
		[Parts.wall_xf(Vector3(bx, 0, bz0), Vector3(-bx, 0, bz0), Vector3(tx, h, tz0)), 2.0 * bx],
		[Parts.wall_xf(Vector3(bx, 0, bz1), Vector3(bx, 0, bz0), Vector3(tx, h, tz1)), bz1 - bz0],
		[Parts.wall_xf(Vector3(-bx, 0, bz1), Vector3(bx, 0, bz1), Vector3(-tx, h, tz1)), 2.0 * bx],
		[Parts.wall_xf(Vector3(-bx, 0, bz0), Vector3(-bx, 0, bz1), Vector3(-tx, h, tz0)), bz1 - bz0],
	]


## Weathering of one outer wall in its frame: dirt rising above the plinth (`y0`), water streaks from the eave,
## rust / grime streaks under the window sills (`windows`: Rect2 in wall space), a few soot smudges.
## `skip`: wall-space u spans (Vector2) with nothing on them (the door).
static func _wall_weather(k: MeshKit, rng: RandomNumberGenerator, len: float, h: float, col: Color, key: String, windows: Array, skip: Array = [], y0 := 0.28, z := 0.004) -> void:
	var spans := [[0.3, len - 0.3]]
	for sk: Vector2 in skip:
		var nsp := []
		for sp in spans:
			if sk.x >= sp[1] or sk.y <= sp[0]:
				nsp.append(sp)
				continue
			if sk.x > sp[0] + 0.2:
				nsp.append([sp[0], sk.x])
			if sk.y < sp[1] - 0.2:
				nsp.append([sk.y, sp[1]])
		spans = nsp
	for sp in spans:
		k.push(Transform3D(Basis.IDENTITY, Vector3(0, y0, 0)))
		ArchKit.base_stain(k, rng, key, col, ArchKit.DIRT, sp[0], sp[1], 0.8, z, 0.8)
		k.pop()
		ArchKit.streaks(k, rng, key, col, ArchKit.WATER, sp[0], sp[1], h - 0.18, 1.6, maxi(1, int((sp[1] - sp[0]) / 0.7)), z + ArchKit.LAYER, 0.65)
	for w: Rect2 in windows:
		ArchKit.streaks(k, rng, key, col, ArchKit.RUST, w.position.x + 0.08, w.end.x - 0.08, w.position.y - 0.02, 0.9, 3, z + 2.0 * ArchKit.LAYER, 0.8)
	for i in 2:
		var sp: Array = spans[rng.randi() % spans.size()]
		ArchKit.smudge(k, rng, key, col, ArchKit.SOOT, rng.randf_range(sp[0], sp[1]), rng.randf_range(0.9, h - 0.8), rng.randf_range(0.25, 0.5), rng.randf_range(0.2, 0.4), z + 3.0 * ArchKit.LAYER, 0.5)


## Wall-mounted air-conditioning box on brackets (wall space) with a condensate stain under it.
static func _ac_unit(k: MeshKit, f: MeshKit, rng: RandomNumberGenerator, u: float, y: float, wall: Color, key: String) -> void:
	k.push_tint(Color(0.52, 0.53, 0.5))
	k.box("paint_panel", Vector3(u, y, 0.3), Vector3(0.9, 0.55, 0.5), 0.03)
	k.pop_tint()
	k.push(Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.55)))
	Parts.vent(k, u - 0.15, y, 0.5, 0.36, Parts.DARK_STEEL)
	k.pop()
	k.push_tint(Parts.DARK_STEEL)
	for s in [-0.35, 0.35]:
		k.beam("steel", Vector3(u + s, y - 0.28, 0.02), Vector3(u + s, y - 0.28, 0.5), 0.04, 0.04, 0.005)
		k.beam("steel", Vector3(u + s, y - 0.7, 0.02), Vector3(u + s, y - 0.3, 0.45), 0.03, 0.03, 0.004)
	k.pop_tint()
	f.push_tint(Color(0.22, 0.22, 0.2))
	f.tube("rubber", [Vector3(u + 0.38, y - 0.25, 0.3), Vector3(u + 0.38, y - 0.4, 0.2), Vector3(u + 0.4, y - 0.62, 0.08)], [0.012, 0.012, 0.012], 5, false)
	f.pop_tint()
	ArchKit.streak(k, rng, key, wall, ArchKit.WATER, u + 0.4, y - 0.62, 1.1, 0.14, 0.006, 0.9)
	ArchKit.smudge(k, rng, key, wall, ArchKit.SOOT, u + 0.15, y + 0.42, 0.45, 0.22, 0.01, 0.55)


## Roof kit of a flat roof at height `y` (half-extents hx, hz): perimeter railing, solar panels, a tank, vent
## stacks, a hatch, lying cable runs and sand gathered in the lee of the plant.
static func _flat_roof_kit(k: MeshKit, f: MeshKit, rng: RandomNumberGenerator, y: float, hx: float, hz: float) -> void:
	ArchKit.railing(k, [Vector3(-hx, y, -hz), Vector3(hx, y, -hz), Vector3(hx, y, hz), Vector3(-hx, y, hz), Vector3(-hx, y, -hz)], 0.9)
	ArchKit.solar(k, Vector3(-1.3, y, -1.75), 2.0, 1.0, 0.45, 0.0, 3)
	ArchKit.tank(k, rng, Vector3(1.55, y, -1.35), 0.45, 0.8)
	ArchKit.vent_stack(k, Vector3(0.4, y, 1.7), 0.06, 0.5)
	ArchKit.vent_stack(k, Vector3(0.95, y, 2.45), 0.045, 0.35)
	k.push_tint(Color(0.4, 0.42, 0.4))
	k.box("paint", Vector3(0.6, y + 0.08, -0.1), Vector3(0.8, 0.16, 0.8), 0.02)
	k.pop_tint()
	f.push_tint(Parts.STEEL)
	f.rod("steel", Vector3(0.45, y + 0.2, -0.45), Vector3(0.75, y + 0.2, -0.45), 0.012, 5)
	f.pop_tint()
	ArchKit.cable(f, Vector3(-0.9, y + 0.03, 1.0), Vector3(2.3, y + 0.03, 2.25), 0.0, 0.016)
	ArchKit.cable(f, Vector3(-0.3, y + 0.03, -1.3), Vector3(1.1, y + 0.03, -1.35), 0.0, 0.014, Color(0.3, 0.12, 0.08))
	ArchKit.sand_drift(k, rng, Vector3(-0.9, y, 0.72), Vector3(-2.1, y, 0.72), Vector3(0, 0, -1), 0.5, 0.15)
	ArchKit.sand_drift(k, rng, Vector3(hx - 0.05, y, -hz + 0.3), Vector3(hx - 0.05, y, hz - 0.3), Vector3(-1, 0, 0), 0.45, 0.12)


## Interior dressing of a habitat module (fine kit): floor seams, wall lining, shelves, a table set, crates,
## ceiling lights (one failing), a rug, loose cables. Floor top 0.04, ceiling underside at `ch`, door gap at z0.
static func _house_interior_detail(f: MeshKit, rng: RandomNumberGenerator, hx: float, z0: float, z1: float, ch: float) -> void:
	# floor tile seams
	f.push_tint(Color(0.16, 0.16, 0.16))
	var nx := int(hx * 2 / 0.8)
	for i in range(1, nx):
		var x := -hx + i * hx * 2 / nx
		f.box("matte", Vector3(x, 0.041, (z0 + z1) * 0.5), Vector3(0.012, 0.003, z1 - z0), 0.0)
	var nz := int((z1 - z0) / 0.8)
	for i in range(1, nz):
		var z := z0 + i * (z1 - z0) / nz
		f.box("matte", Vector3(0, 0.0415, z), Vector3(hx * 2, 0.003, 0.012), 0.0)
	f.pop_tint()
	# lining panels on the lower side walls (battered walls: kept clear of the wall face)
	for sx in [-1.0, 1.0]:
		f.push_tint(Color(0.34, 0.36, 0.35))
		f.box("paint_panel", Vector3(sx * (hx + 0.32), 0.52, (z0 + z1) * 0.5), Vector3(0.05, 0.96, z1 - z0 - 0.3), 0.01)
		f.pop_tint()
		f.push_tint(Parts.DARK_STEEL)
		f.box("paint", Vector3(sx * (hx + 0.29), 1.02, (z0 + z1) * 0.5), Vector3(0.06, 0.05, z1 - z0 - 0.3), 0.008)
		f.pop_tint()
	ArchKit.conduit(f, [Vector3(-hx - 0.12, ch - 0.25, z0 + 0.3), Vector3(-hx - 0.12, ch - 0.25, z1 - 0.3), Vector3(hx + 0.1, ch - 0.25, z1 - 0.3)], 0.025)
	ArchKit.shelf(f, rng, Vector3(-hx + 0.25, 0.04, z0 + 1.35), 1.4, 1.75, 0.4, PI / 2)
	# (no table and stools: "no tables or chairs in buildings", user decision 2026-10-03)
	ArchKit.crate(f, rng, Vector3(-hx + 0.4, 0.04, z0 + 0.42), Vector3(0.62, 0.5, 0.6), 0.1)
	ArchKit.crate(f, rng, Vector3(-hx + 0.42, 0.54, z0 + 0.4), Vector3(0.5, 0.38, 0.48), -0.2)
	ArchKit.crate(f, rng, Vector3(hx - 0.4, 0.04, z0 + 0.4), Vector3(0.55, 0.45, 0.55), 0.3)
	ArchKit.ceiling_light(f, Vector3(0, ch, z0 + 1.5), 1.1, 1)
	ArchKit.ceiling_light(f, Vector3(0, ch, z1 - 1.4), 1.1, 0)
	ArchKit.rug(f, Vector3(0.1, 0.04, (z0 + z1) * 0.5 + 0.3), 1.8, 1.2, Color(0.42, 0.22, 0.17), 0.08)
	ArchKit.cable(f, Vector3(0.9, 0.05, z1 - 0.4), Vector3(hx - 0.1, 0.05, z1 - 1.2), 0.0, 0.014)
	ArchKit.debris(f, rng, Vector3(0, 0.04, (z0 + z1) * 0.5), hx, 6, [[-1.3, z0 - 1.0, 1.3, z1]])


static func _room_light(name: String, p: Vector3, col := Color(1.0, 0.86, 0.66), energy := 0.7, rng_ := 5.5) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = name
	l.position = p
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng_
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 30.0
	l.distance_fade_length = 10.0
	return l


## Door keypad, house number and walk-in chevrons on a house front (front frame, door centred at u = ud, half-width dw).
static func _front_fittings(f: MeshKit, ud: float, dw: float, number: String) -> void:
	ArchKit.keypad(f, ud + dw + 0.32, 1.12, 0.0)
	ArchKit.stencil_digits(f, number, ud - dw - 0.75, 1.5, 0.22, 0.006)


# MAISON: habitat module with a flat overhanging roof slab (EGA 9 walls / 10 sides / 8 roof / 11 roof edge).
static func maison(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var bx := 3.4375
	var tx := 3.125
	var bz0 := -3.125
	var bz1 := 3.4375
	var tz0 := -3.125
	var tz1 := 3.125
	var h := 3.4375
	var walls := Parts.ega(9).lerp(Color(0.6, 0.62, 0.66), 0.35)
	var sides := Parts.ega(10).lerp(Color(0.6, 0.6, 0.55), 0.35)
	ArchKit.grit(k)
	var f := ArchKit.kit()
	_shell(k, bx, bz0, bz1, tx, tz0, tz1, h, 1.0, 2.0, walls, sides)
	_house_trim(k, bx, bz0, bz1, tx, tz0, tz1, h, 1.0, rng)
	_door_frame(k, bz0 - 0.03, 1.0, 2.0, 0.28)
	_interior(k, tx - 0.25, bz0 + 0.25, bz1 - 0.3, h - 0.25)
	# windows on both sides and at the back
	for s in [-1.0, 1.0]:
		_side_window(k, s, bx, tx, h, -0.9, 1.55, 1.1, 0.9)
		_side_window(k, s, bx, tx, h, 1.5, 1.55, 1.1, 0.9)
	_front_window(k, bz1, tz1, h, 0.0, 1.6, 1.6, 0.8, true)
	_front_window(k, bz0, tz0, h, -2.2, 1.55, 0.8, 0.8)
	_front_window(k, bz0, tz0, h, 2.2, 1.55, 0.8, 0.8)
	# roof: tapered overhanging slab 3.44..4.69 m (hull top at 4.69)
	var rc := Parts.ega(8).lightened(0.1)
	k.push_tint(rc)
	Parts.hexa(k, "paint_panel", [Vector3(-3.2, h, -3.2), Vector3(3.2, h, -3.2), Vector3(3.2, h, 3.2), Vector3(-3.2, h, 3.2),
		Vector3(-3.44, 4.45, -3.2), Vector3(3.44, 4.45, -3.2), Vector3(3.44, 4.45, 3.2), Vector3(-3.44, 4.45, 3.2)], 0.0)
	k.pop_tint()
	k.push_tint(Parts.ega(11).lerp(Color(0.5, 0.55, 0.55), 0.4))
	k.box("paint", Vector3(0, 4.52, 0), Vector3(6.9, 0.14, 6.44), 0.03)
	k.pop_tint()
	k.push_tint(Parts.ega(8))
	k.box("paint_panel", Vector3(0, 4.6, 0), Vector3(6.6, 0.06, 6.1), 0.0)
	k.pop_tint()
	# rooftop kit
	Parts.hvac(k, Vector3(-1.5, 4.63, 1.2), Vector3(1.2, 0.55, 0.9))
	Parts.antenna(k, Vector3(2.4, 4.63, 2.3), 2.2)
	Parts.pipe(k, [Vector3(3.3, 0.4, 2.0), Vector3(3.3, 4.3, 2.0), Vector3(3.0, 4.66, 2.0), Vector3(1.8, 4.66, 2.0)], 0.05, Color(0.45, 0.46, 0.44))
	# door canopy (kept below 2.15 m: the original's door signs hang above it)
	k.push_tint(Parts.DARK_STEEL)
	k.box("paint", Vector3(0, 2.12, -3.5), Vector3(2.5, 0.06, 0.75), 0.02)
	k.beam("steel", Vector3(-1.15, 2.12, -3.85), Vector3(-1.15, 2.0, -3.15), 0.04, 0.04)
	k.beam("steel", Vector3(1.15, 2.12, -3.85), Vector3(1.15, 2.0, -3.15), 0.04, 0.04)
	k.pop_tint()
	k.push_tint(Parts.WARM_LIGHT)
	k.box("glow", Vector3(0, 2.08, -3.45), Vector3(0.8, 0.02, 0.1), 0.0)
	k.pop_tint()
	var fr := Parts.wall_xf(Vector3(3.3, 0, -3.14), Vector3(-3.3, 0, -3.14), Vector3(3.3, 1, -3.14))
	k.push(fr)
	Parts.sign_plate(k, 1.8, 2.3, 0.6, 0.3, Color(0.85, 0.8, 0.6), Color(0.3, 0.9, 1.0))
	Parts.junction_box(k, 5.3, 0.9)
	k.pop()
	# ---- detail pass (2026-10-03): weathered walls, fittings, roof kit, sand, interior ----
	var frames := _house_frames(bx, bz0, bz1, tx, tz0, tz1, h)
	var wcols := [walls, sides, walls.darkened(0.05), sides]
	var wins := [
		[Rect2(0.74, 1.05, 1.0, 1.0), Rect2(5.14, 1.05, 1.0, 1.0)],         # front: u = bx - x
		[Rect2(1.33, 1.04, 1.22, 1.06), Rect2(3.73, 1.04, 1.22, 1.06)],     # +X: u = bz1 - z
		[Rect2(2.58, 1.14, 1.72, 0.96)],                                     # back: u = x + bx
		[Rect2(1.62, 1.04, 1.22, 1.06), Rect2(4.02, 1.04, 1.22, 1.06)],     # -X: u = z - bz0
	]
	for i in 4:
		var wxf: Transform3D = frames[i][0]
		k.push(wxf)
		f.push(wxf)
		_wall_weather(k, rng, frames[i][1], h, wcols[i], "paint_panel", wins[i], [Vector2(bx - 1.3, bx + 1.3)] if i == 0 else [])
		match i:
			0:
				ArchKit.keypad(f, bx + 1.45, 1.12, 0.0)
				ArchKit.stencil_digits(f, "04", 1.82, 0.58, 0.22, 0.02)
				ArchKit.hazard_sign(f, bx - 1.5, 1.6, 0.2, 0.02)
			1:
				ArchKit.lamp(k, 3.14, 2.45, 0.0, 2)
				ArchKit.graffiti(k, rng, 3.14, 1.15, 0.9, 0.8, 0.02, 2)
				ArchKit.patch(k, rng, 5.6, 1.6, 0.5, 0.8, 0.0)
				ArchKit.cable_bundle(f, rng, Vector3(0.5, h - 0.5, 0.12), Vector3(3.0, h - 0.5, 0.12), 3, 0.25)
			2:
				ArchKit.graffiti(k, rng, 1.35, 1.5, 1.6, 1.1, 0.02, 3)
				ArchKit.patch(k, rng, 5.4, 2.35, 0.7, 0.6, 0.0)
				ArchKit.rust_under(k, rng, "paint_panel", wcols[i], 5.4, 2.03, 0.6, 0.018, 0.8)
				ArchKit.cable_bundle(f, rng, Vector3(4.5, h - 0.5, 0.12), Vector3(6.4, h - 0.5, 0.12), 2, 0.2)
			3:
				_ac_unit(k, f, rng, 3.43, 2.55, wcols[i], "paint_panel")
				ArchKit.patch(k, rng, 0.9, 1.6, 0.5, 0.7, 0.0)
				ArchKit.conduit(k, [Vector3(5.8, 0.3, 0.05), Vector3(5.8, h - 0.35, 0.05), Vector3(3.9, h - 0.35, 0.05), Vector3(3.9, 2.86, 0.05)], 0.022)
				ArchKit.stencil_chevrons(f, 5.2, 0.62, 0.18, 3, 1.0, 0.02)
		k.pop()
		f.pop()
	_flat_roof_kit(k, f, rng, 4.63, 3.2, 2.95)
	ArchKit.drifts_around(k, rng, -bx - 0.13, bx + 0.13, bz0 - 0.13, bz1 + 0.13, 0.7, 0.3, [[0, bx + 0.13 - 1.3, bx + 0.13 + 1.3]])
	_house_interior_detail(f, rng, tx - 0.25, bz0 + 0.25, bz1 - 0.3, h - 0.25)
	return {"visibility_end": 400.0, "detail_extras": ArchKit.extras(k, f, rng, 60.0),
		"extras": [_room_light("RoomLight", Vector3(0, h - 0.7, 0.3))]}


# MAISNEW: the same module with a four-sided pyramid roof peaking at 5.6 m over the front half.
static func maisnew(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var bx := 3.4375
	var tx := 3.125
	var bz := 3.125
	var h := 3.4375
	var walls := Parts.ega(9).lerp(Color(0.6, 0.62, 0.66), 0.35)
	var sides := Parts.ega(10).lerp(Color(0.6, 0.6, 0.55), 0.35)
	ArchKit.grit(k)
	var f := ArchKit.kit()
	_shell(k, bx, -bz, bz, tx, -bz, bz, h, 0.94, 1.88, walls, sides, 0.1, true)
	_house_trim(k, bx, -bz, bz, tx, -bz, bz, h, 0.94, rng)
	# A-frame door surround
	k.push_tint(Parts.DARK_STEEL)
	k.beam("paint", Vector3(-1.06, 0, -bz - 0.08), Vector3(0, 2.02, -bz - 0.08), 0.16, 0.36, 0.02, Vector3.FORWARD)
	k.beam("paint", Vector3(1.06, 0, -bz - 0.08), Vector3(0, 2.02, -bz - 0.08), 0.16, 0.36, 0.02, Vector3.FORWARD)
	k.pop_tint()
	k.push_tint(Parts.STEEL)
	k.box("steel", Vector3(0, 0.015, -bz + 0.05), Vector3(1.8, 0.03, 0.5), 0.005)
	k.pop_tint()
	_interior(k, tx - 0.25, -bz + 0.25, bz - 0.3, h - 0.25)
	for s in [-1.0, 1.0]:
		_side_window(k, s, bx, tx, h, 0.0, 1.55, 1.4, 0.9)
	_front_window(k, bz, bz, h, -1.4, 1.6, 1.0, 0.8, true)
	_front_window(k, bz, bz, h, 1.4, 1.6, 1.0, 0.8, true)
	# pyramid roof: apex (0, 5.62, -3.125), EGA 9/8/8/5 facets -> standing-seam metal sheets
	var apex := Vector3(0, 5.625, -3.125)
	var eave := [Vector3(-3.35, h, -3.3), Vector3(3.35, h, -3.3), Vector3(3.35, h, 3.35), Vector3(-3.35, h, 3.35)]
	var fcols := [Parts.ega(5).lerp(Color(0.5, 0.45, 0.5), 0.3), Parts.ega(8), Parts.ega(9).lerp(Color(0.5, 0.5, 0.55), 0.4), Parts.ega(8)]
	for i in 4:
		var a: Vector3 = eave[i]
		var b: Vector3 = eave[(i + 1) % 4]
		k.push_tint(fcols[i])
		k.tri_out("paint_panel", a, b, apex, Vector3(0, 3.0, 0))
		# thickness underside
		k.tri_out("paint", a + Vector3(0, -0.12, 0), b + Vector3(0, -0.12, 0), apex + Vector3(0, -0.12, 0), Vector3(0, 7.0, -3.0))
		k.pop_tint()
		# standing seams: ribs from the eave to the apex
		k.push_tint(fcols[i].lightened(0.1))
		for j in range(1, 7):
			var p := a.lerp(b, j / 7.0)
			k.beam("steel", p + Vector3(0, 0.02, 0), apex.lerp(p, 0.04) + Vector3(0, 0.02, 0), 0.03, 0.04)
		k.pop_tint()
		k.push_tint(Parts.DARK_STEEL)
		k.beam("paint", a + Vector3(0, 0.03, 0), apex + Vector3(0, 0.05, 0), 0.1, 0.08, 0.01)
		k.pop_tint()
	k.push_tint(Parts.DARK_STEEL)
	k.box("paint", Vector3(0, h + 0.1, 0), Vector3(7.0, 0.2, 6.9), 0.03)
	k.pop_tint()
	# skylight on the long back slope, antenna on the apex
	Parts.antenna(k, apex + Vector3(0, 0.02, 0.05), 1.4)
	k.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -bz - 0.01)))
	Parts.wall_lamp(k, 0.0, 2.45, Parts.WARM_LIGHT)
	Parts.sign_plate(k, -1.9, 2.2, 0.6, 0.3, Color(0.85, 0.8, 0.6), Color(0.3, 0.9, 1.0))
	k.pop()
	# ---- detail pass (2026-10-03): weathered walls, fittings, gutters, roof kit, sand, interior ----
	var frames := _house_frames(bx, -bz, bz, tx, -bz, bz, h)
	var wcols := [walls, sides, walls.darkened(0.05), sides]
	var wins := [[], [Rect2(2.35, 1.04, 1.55, 1.06)], [Rect2(1.48, 1.14, 1.12, 0.96), Rect2(4.28, 1.14, 1.12, 0.96)], [Rect2(2.35, 1.04, 1.55, 1.06)]]
	for i in 4:
		var wxf: Transform3D = frames[i][0]
		k.push(wxf)
		f.push(wxf)
		_wall_weather(k, rng, frames[i][1], h, wcols[i], "paint_panel", wins[i], [Vector2(bx - 1.3, bx + 1.3)] if i == 0 else [])
		match i:
			0:
				ArchKit.keypad(f, bx + 1.4, 1.05, 0.0)
				ArchKit.stencil_digits(f, "12", 1.3, 1.25, 0.24, 0.02)
				ArchKit.graffiti(k, rng, 5.7, 1.0, 0.9, 0.7, 0.02, 1)
			1:
				ArchKit.graffiti(k, rng, 5.0, 1.3, 1.0, 0.9, 0.02, 2)
				ArchKit.patch(k, rng, 1.0, 1.7, 0.55, 0.75, 0.0)
				ArchKit.lamp(k, 4.6, 2.5, 0.0, 1, Parts.WARM_LIGHT)
			2:
				ArchKit.patch(k, rng, 3.44, 1.6, 0.6, 0.55, 0.0)
				ArchKit.cable_bundle(f, rng, Vector3(0.5, h - 0.5, 0.12), Vector3(3.0, h - 0.5, 0.12), 3, 0.25)
			3:
				_ac_unit(k, f, rng, 1.2, 2.5, wcols[i], "paint_panel")
				ArchKit.conduit(k, [Vector3(0.45, 0.3, 0.05), Vector3(0.45, 2.95, 0.05), Vector3(1.0, 2.95, 0.05), Vector3(1.0, 2.82, 0.05)], 0.022)
				ArchKit.stencil_chevrons(f, 5.2, 0.62, 0.18, 3, -1.0, 0.02)
		k.pop()
		f.pop()
	# gutters on the eave sides and back, downpipes at the back corners
	k.push_tint(Color(0.3, 0.31, 0.3))
	for sx in [-1.0, 1.0]:
		k.box("steel", Vector3(sx * 3.6, h + 0.05, 0.05), Vector3(0.12, 0.1, 7.0), 0.01)
		Parts.pipe(k, [Vector3(sx * 3.62, h, 3.56), Vector3(sx * 3.62, 0.25, 3.56), Vector3(sx * 3.62, 0.08, 3.85)], 0.05, Color(0.3, 0.31, 0.3), "steel", false)
	k.box("steel", Vector3(0, h + 0.05, 3.56), Vector3(7.3, 0.1, 0.12), 0.01)
	k.pop_tint()
	# roof: vent stacks through the back slope, a solar panel on it, a mismatched patch of sheets, streaks
	for v in [[1.2, 1.4, 0.06, 0.55], [-1.5, 2.2, 0.045, 0.4]]:
		var vy := h + (3.35 - float(v[1])) * (5.625 - h) / 6.475
		ArchKit.vent_stack(k, Vector3(v[0], vy - 0.06, v[1]), v[2], v[3])
	var bf := Parts.wall_xf(eave[3], eave[2], apex)
	k.push(bf)
	k.push_tint(Parts.DARK_STEEL)
	for sx in [-0.95, 0.95]:
		for sy in [-0.6, 0.6]:
			k.box("steel", Vector3(3.35 + sx, 2.1 + sy, 0.06), Vector3(0.05, 0.05, 0.08), 0.0)
	k.box("steel", Vector3(3.35, 2.1, 0.1), Vector3(2.2, 1.45, 0.03), 0.006)
	k.pop_tint()
	for i in 6:
		for j in 4:
			k.push_tint(Color(0.07, 0.1, 0.2).lerp(Color(0.3, 0.26, 0.2), 0.3 if (i + j) % 4 == 0 else 0.1))
			k.box("plastic", Vector3(3.35 - 1.05 + (i + 0.5) * 0.35, 2.1 - 0.68 + (j + 0.5) * 0.34, 0.12), Vector3(0.33, 0.32, 0.012), 0.0)
			k.pop_tint()
	for st in 6:
		var yy := rng.randf_range(1.4, 2.6)
		var m := 3.35 * yy / 6.84 + 0.2
		ArchKit.streak(k, rng, "paint_panel", fcols[2], ArchKit.RUST, rng.randf_range(m, 6.7 - m), yy, 1.3, 0.2, 0.004, 0.6)
	k.pop()
	var sf := Parts.wall_xf(eave[0], eave[3], apex)
	k.push(sf)
	ArchKit.patch(k, rng, 3.0, 1.1, 1.3, 0.9, 0.065, Color(0.42, 0.36, 0.3))
	for st in 5:
		var yy := rng.randf_range(1.2, 2.4)
		ArchKit.streak(k, rng, "paint_panel", fcols[3], ArchKit.WATER, rng.randf_range(0.3, 6.65 * (1.0 - yy / 4.0) - 0.3), yy, 1.1, 0.25, 0.004, 0.7)
	k.pop()
	ArchKit.drifts_around(k, rng, -bx - 0.13, bx + 0.13, -bz - 0.13, bz + 0.13, 0.7, 0.3, [[0, bx + 0.13 - 1.3, bx + 0.13 + 1.3]])
	_house_interior_detail(f, rng, tx - 0.25, -bz + 0.25, bz - 0.3, h - 0.25)
	return {"visibility_end": 400.0, "detail_extras": ArchKit.extras(k, f, rng, 60.0),
		"extras": [_room_light("RoomLight", Vector3(0, h - 0.7, 0.2))]}


# =====================================================================================================
# MAIMAIRE: the 12.5 m arrival hall / teleport station (every planet; the player starts inside it).
# Walls 5 m + a hipped roof to 6.9 m; a 2.5 x 3.1 m gate in the -Z wall (GRPORTE sits in it).
# MAIRH (a separate model) supplies the inner side walls at x = +-6.2.
static func maimaire(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var s := 6.25
	var h := 5.0
	var t := 0.3
	var green := Parts.ega(2).lerp(Color(0.42, 0.46, 0.4), 0.45)
	var blue := Parts.ega(1).lerp(Color(0.35, 0.38, 0.48), 0.45)
	var red := Parts.ega(4).lerp(Color(0.5, 0.38, 0.34), 0.35)
	ArchKit.grit(k)
	var f := ArchKit.kit()
	# outer walls (thick slabs going inward)
	k.push_tint(red)
	Parts.slab(k, "paint_panel", Vector3(-s, 0, -s), Vector3(-1.25, 0, -s), Vector3(-1.25, h, -s), Vector3(-s, h, -s), -t)
	Parts.slab(k, "paint_panel", Vector3(1.25, 0, -s), Vector3(s, 0, -s), Vector3(s, h, -s), Vector3(1.25, h, -s), -t)
	Parts.slab(k, "paint_panel", Vector3(-1.25, 3.125, -s), Vector3(1.25, 3.125, -s), Vector3(1.25, h, -s), Vector3(-1.25, h, -s), -t)
	k.pop_tint()
	k.push_tint(green)
	Parts.slab(k, "paint_panel", Vector3(s, 0, -s), Vector3(s, 0, s), Vector3(s, h, s), Vector3(s, h, -s), -t)
	Parts.slab(k, "paint_panel", Vector3(-s, 0, s), Vector3(-s, 0, -s), Vector3(-s, h, -s), Vector3(-s, h, s), -t)
	k.pop_tint()
	k.push_tint(blue)
	Parts.slab(k, "paint_panel", Vector3(s, 0, s), Vector3(-s, 0, s), Vector3(-s, h, s), Vector3(s, h, s), -t)
	k.pop_tint()
	# exterior structure: buttress pilasters, plinth, cornice
	for side in 4:
		k.push(Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3.ZERO))
		for i in 5:
			var x := -s + 0.2 + i * (2 * s - 0.4) / 4.0
			if side == 0 and absf(x) < 2.0:
				continue
			k.push_tint(Parts.CONCRETE)
			Parts.hexa(k, "concrete", [Vector3(x - 0.25, 0, -s - 0.5), Vector3(x + 0.25, 0, -s - 0.5), Vector3(x + 0.25, 0, -s), Vector3(x - 0.25, 0, -s),
				Vector3(x - 0.2, h - 0.3, -s - 0.12), Vector3(x + 0.2, h - 0.3, -s - 0.12), Vector3(x + 0.2, h - 0.3, -s), Vector3(x - 0.2, h - 0.3, -s)], 1.0)
			k.pop_tint()
		k.push_tint(Parts.CONCRETE.darkened(0.1))
		k.box("concrete", Vector3(0, 0.25, -s - 0.12), Vector3(2 * s + 0.24, 0.5, 0.24) if side != 0 else Vector3(0.1, 0.1, 0.1), 0.03)
		k.pop_tint()
		k.push_tint(Parts.DARK_STEEL.lightened(0.05))
		k.box("paint", Vector3(0, h - 0.12, -s - 0.1), Vector3(2 * s + 0.4, 0.28, 0.22), 0.03)
		k.pop_tint()
		# clerestory windows
		for i in 4:
			var x := -s + 1.55 + i * (2 * s - 3.1) / 3.0
			if side == 0 and absf(x) < 2.0:
				continue
			k.push(Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0, -s - 0.06)))
			Parts.window(k, 0.0, 3.8, 1.1, 0.7, Parts.DARK_STEEL, 1, true, false)
			k.pop()
		k.pop()
	# gate surround with hazard chevrons and a lit sign
	k.push_tint(Parts.DARK_STEEL)
	k.box("paint", Vector3(-1.45, 1.6, -s - 0.12), Vector3(0.4, 3.3, 0.5), 0.03)
	k.box("paint", Vector3(1.45, 1.6, -s - 0.12), Vector3(0.4, 3.3, 0.5), 0.03)
	k.box("paint", Vector3(0, 3.35, -s - 0.12), Vector3(3.3, 0.45, 0.5), 0.03)
	k.pop_tint()
	k.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -s - 0.375)))
	Parts.hazard_strip(k, -1.6, 3.18, 3.2, 0.3, 0.0, 0.25)
	Parts.sign_plate(k, 0.0, 4.2, 2.4, 0.5, Color(0.8, 0.78, 0.7), Color(0.4, 0.9, 1.0))
	Parts.wall_lamp(k, -2.4, 3.6, Parts.WARM_LIGHT)
	Parts.wall_lamp(k, 2.4, 3.6, Parts.WARM_LIGHT)
	k.pop()
	# hipped roof: eaves at 5 m, ridge plateau at 6.9 m (EGA 3 / 2 / 4 facets, 8 top)
	var e := [Vector3(-s - 0.25, h, -s - 0.25), Vector3(s + 0.25, h, -s - 0.25), Vector3(s + 0.25, h, s + 0.25), Vector3(-s - 0.25, h, s + 0.25)]
	var top := [Vector3(-5.625, 6.875, -5.625), Vector3(5.625, 6.875, -5.625), Vector3(5.625, 6.875, 5.625), Vector3(-5.625, 6.875, 5.625)]
	var rcols := [Parts.ega(2), Parts.ega(3), Parts.ega(4), Parts.ega(3)]
	for i in 4:
		var j := (i + 1) % 4
		k.push_tint((rcols[i] as Color).lerp(Color(0.4, 0.4, 0.4), 0.45))
		Parts.hexa(k, "paint_panel", [e[i], e[j], e[j] + Vector3(0, -0.15, 0), e[i] + Vector3(0, -0.15, 0), top[i], top[j], top[j] + Vector3(0, -0.15, 0), top[i] + Vector3(0, -0.15, 0)], 0.0)
		k.pop_tint()
	k.push_tint(Parts.ega(8))
	k.box("paint_panel", Vector3(0, 6.86, 0), Vector3(11.25, 0.06, 11.25), 0.0)
	k.pop_tint()
	# roof plant: dish, hvac, beacon mast
	Parts.hvac(k, Vector3(-3.0, 6.89, 2.5), Vector3(1.6, 0.7, 1.2))
	Parts.hvac(k, Vector3(-3.0, 6.89, 0.5), Vector3(1.6, 0.7, 1.2))
	Parts.antenna(k, Vector3(4.0, 6.89, 4.0), 3.5)
	_dish(k, Vector3(3.0, 6.89, -3.0), 1.3)
	# interior: floor, ceiling beams, lights, wall panelling
	k.push_tint(Color(0.3, 0.31, 0.33))
	k.box("concrete", Vector3(0, 0.02, 0), Vector3(2 * s - 0.6, 0.04, 2 * s - 0.6), 0.0)
	k.pop_tint()
	k.push_tint(Color(0.5, 0.5, 0.49))
	k.box("paint_panel", Vector3(0, h - 0.02, 0), Vector3(2 * s - 0.6, 0.06, 2 * s - 0.6), 0.0)
	k.pop_tint()
	for i in 5:
		var z := -s + 1.3 + i * (2 * s - 2.6) / 4.0
		k.push_tint(Parts.DARK_STEEL)
		k.box("paint", Vector3(0, h - 0.3, z), Vector3(2 * s - 0.6, 0.5, 0.25), 0.02)
		k.pop_tint()
		if i < 4:
			k.push_tint(Color(0.95, 0.97, 1.0))
			k.box("glow_flicker" if i == 2 else "glow_soft", Vector3(0, h - 0.07, z + (2 * s - 2.6) / 8.0), Vector3(3.0, 0.03, 0.35), 0.0)
			k.pop_tint()
	# interior wall panelling (dado + light strips)
	for side in 4:
		k.push(Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3.ZERO))
		k.push_tint(Color(0.38, 0.4, 0.42))
		if side != 0:
			k.box("paint_panel", Vector3(0, 0.6, -s + t + 0.03), Vector3(2 * s - 0.7, 1.2, 0.06), 0.01)
		else:
			k.box("paint_panel", Vector3(-3.7, 0.6, -s + t + 0.03), Vector3(4.4, 1.2, 0.06), 0.01)
			k.box("paint_panel", Vector3(3.7, 0.6, -s + t + 0.03), Vector3(4.4, 1.2, 0.06), 0.01)
		k.pop_tint()
		k.push_tint(Parts.COLD_LIGHT)
		if side != 0:
			k.box("glow_soft", Vector3(0, 1.25, -s + t + 0.04), Vector3(2 * s - 0.9, 0.03, 0.04), 0.0)
		k.pop_tint()
		k.pop()
	# centre of the hall: the original MAIMAIRE.3D has nothing on the floor here (its only extra is an
	# unused vertex hanging at (0, 67, -18) = 4.19 m up, 1.1 m towards the gate), so the remake hangs a
	# pendant lamp there and paints a walkway to the gate on the floor. (A glowing ring pad used to sit
	# here; players took it for the exit teleporter, removed 2026-10-02.)
	var lamp := Vector3(0, 67.0 / 16.0, -18.0 / 16.0)
	k.push_tint(Parts.DARK_STEEL)
	k.rod("steel", Vector3(lamp.x, h - 0.55, lamp.z), lamp + Vector3(0, 0.25, 0), 0.015, 6)
	k.box("paint", Vector3(lamp.x, h - 0.56, lamp.z), Vector3(0.3, 0.04, 0.3), 0.01)
	k.pop_tint()
	k.push(Transform3D(Basis.IDENTITY, lamp))
	k.push_tint(Color(0.36, 0.4, 0.38))
	k.lathe("paint", [Vector2(0.03, 0.26), Vector2(0.12, 0.22), Vector2(0.38, 0.02), Vector2(0.42, 0.0)], 20, true, 0.0, TAU, false)
	k.lathe("paint", [Vector2(0.4, -0.005), Vector2(0.36, 0.015), Vector2(0.11, 0.205), Vector2(0.025, 0.24)], 20, true, 0.0, TAU, false)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.96, 0.88))
	k.disc("glow_soft", Vector3(0, 0.03, 0), 0.34, 20, false)
	k.pop_tint()
	k.pop()
	# painted walkway from the gate to the back consoles: two worn yellow edge lines + a dark drain grate
	k.push_tint(Color(0.5, 0.44, 0.24))
	for x in [-1.3, 1.3]:
		k.box("paint", Vector3(x, 0.042, -0.4), Vector3(0.1, 0.004, 2 * s - 2 * t - 2.2), 0.0)
	k.pop_tint()
	k.push_tint(Color(0.17, 0.17, 0.18))
	k.box("steel", Vector3(0, 0.042, 1.2), Vector3(0.9, 0.006, 0.9), 0.0)
	k.pop_tint()
	k.push_tint(Color(0.3, 0.3, 0.31))
	for i in 7:
		k.box("steel", Vector3(0, 0.047, 1.2 - 0.39 + i * 0.13), Vector3(0.84, 0.006, 0.05), 0.0)
	k.pop_tint()
	# control consoles against the back wall
	for x in [-3.5, 3.5]:
		k.push_tint(Color(0.45, 0.47, 0.5))
		k.box("paint", Vector3(x, 0.5, s - t - 0.45), Vector3(1.8, 1.0, 0.7), 0.03)
		k.pop_tint()
		k.push_tint(Parts.DARK_STEEL)
		k.push(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(x, 1.02, s - t - 0.55)))
		k.box("paint", Vector3.ZERO, Vector3(1.8, 0.06, 0.6), 0.02)
		k.pop()
		k.pop_tint()
		k.push(Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0, s - t - 0.02)))
		k.panel("screen", Vector3(-0.75, 1.3, 0), Vector3(1.5, 0, 0), Vector3(0, 0.9, 0))
		k.pop()
	# rubble outside only (front apron)
	ArchKit.rubble(k, Vector3(0, 0, -s - 2.0), 1.8, 10, rng)
	_hall_detail(k, f, rng, s, h, t, [red, green, blue, green])
	var extras := []
	for z in [-2.5, 2.5]:
		var l := OmniLight3D.new()
		l.name = "HallLight%d" % (extras.size() + 1)
		l.position = Vector3(0, h - 0.8, z)
		l.light_color = Color(0.85, 0.92, 1.0)
		l.light_energy = 1.3
		l.omni_range = 9.0
		l.omni_attenuation = 1.2
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 60.0
		l.distance_fade_length = 20.0
		extras.append(l)
	var pend := OmniLight3D.new()
	pend.name = "PendantLight"
	pend.position = Vector3(0, 67.0 / 16.0 - 0.15, -18.0 / 16.0)
	pend.light_color = Color(1.0, 0.94, 0.84)
	pend.light_energy = 0.7
	pend.omni_range = 6.0
	pend.distance_fade_enabled = true
	pend.distance_fade_begin = 40.0
	pend.distance_fade_length = 15.0
	extras.append(pend)
	return {"visibility_end": 600.0, "extras": extras, "detail_extras": ArchKit.extras(k, f, rng, 70.0)}


## MAIMAIRE detail pass (2026-10-03): weathered outer walls (dirt over the plinth, streaks from the cornice and
## sills, patches, spray marks, conduits, cable bundles, stencils, failing lamps), sand drifts, a roof kit, and
## the hall interior: hazard band and chevrons round the gate, stencilled bay numbers, lockers (no bench), notice boards,
## pipes and cable trays, crates in the corners, oil stains. `cols` = outer wall colours per side (front, -X, back, +X).
static func _hall_detail(k: MeshKit, f: MeshKit, rng: RandomNumberGenerator, s: float, h: float, t: float, cols: Array) -> void:
	# ---- outside: per wall, frame with +z out of the wall (u = -x of the side frame; bays between buttresses)
	for side in 4:
		var col: Color = cols[side]
		var fr := Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3.ZERO) * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -s))
		k.push(fr)
		f.push(fr)
		var bays := [Vector2(-5.8, -3.3), Vector2(-2.75, -0.3), Vector2(0.3, 2.75), Vector2(3.3, 5.8)]
		if side == 0:
			bays = [Vector2(-5.8, -3.3), Vector2(-2.75, -2.0), Vector2(2.0, 2.75), Vector2(3.3, 5.8)]
		var y0 := 0.5 if side != 0 else 0.0
		for b: Vector2 in bays:
			k.push(Transform3D(Basis.IDENTITY, Vector3(0, y0, 0)))
			ArchKit.base_stain(k, rng, "paint_panel", col, ArchKit.DIRT, b.x, b.y, 1.3, 0.004, 0.85)
			k.pop()
			ArchKit.streaks(k, rng, "paint_panel", col, ArchKit.WATER, b.x, b.y, h - 0.28, 2.4, maxi(1, int((b.y - b.x) / 0.6)), 0.008, 0.7)
		for u in [-4.7, -1.57, 1.57, 4.7]:
			if side == 0 and absf(u) < 2.0:
				continue
			ArchKit.streaks(k, rng, "paint_panel", col, ArchKit.RUST, u - 0.5, u + 0.5, 3.33, 1.1, 3, 0.012, 0.8)
		match side:
			0:
				ArchKit.graffiti(k, rng, -4.55, 1.35, 1.8, 1.0, 0.02, 3)
				ArchKit.stencil_digits(f, "01", 3.75, 2.0, 0.5, 0.02)
				ArchKit.hazard_sign(f, -2.38, 1.7, 0.3, 0.02)
				ArchKit.stencil_chevrons(f, -2.38, 0.85, 0.24, 2, 1.0, 0.02)
				ArchKit.stencil_chevrons(f, 2.38, 0.85, 0.24, 2, -1.0, 0.02)
				ArchKit.lamp(k, -4.55, 2.75, 0.0, 1)
				ArchKit.lamp(k, 4.55, 2.75, 0.0, 2)
				ArchKit.cable_bundle(f, rng, Vector3(3.45, h - 0.5, 0.2), Vector3(5.65, h - 0.5, 0.2), 3, 0.3)
				ArchKit.conduit(k, [Vector3(2.4, 3.3, 0.06), Vector3(2.4, 4.45, 0.06), Vector3(5.7, 4.45, 0.06)], 0.025)
			1, 3:
				ArchKit.graffiti(k, rng, -1.5 if side == 1 else 1.5, 1.7, 2.0, 1.0, 0.02, 2)
				ArchKit.patch(k, rng, 4.5 if side == 1 else -4.5, 2.2, 1.0, 0.8, 0.0)
				ArchKit.rust_under(k, rng, "paint_panel", col, 4.5 if side == 1 else -4.5, 1.78, 0.9, 0.016, 1.0)
				k.push(Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0)))
				Parts.junction_box(k, 1.5 if side == 1 else -1.5, 1.3)
				k.pop()
				ArchKit.conduit(k, [Vector3(1.4 if side == 1 else -1.6, 1.55, 0.06), Vector3(1.4 if side == 1 else -1.6, 2.65, 0.06), Vector3(2.6 if side == 1 else -0.45, 2.65, 0.06)], 0.022)
				if side == 3:
					_ac_unit(k, f, rng, -4.55, 2.6, col, "paint_panel")
				ArchKit.stencil_digits(f, "02" if side == 1 else "03", -4.9 if side == 1 else 4.0, 2.3, 0.45, 0.02)
				ArchKit.cable_bundle(f, rng, Vector3(-2.65, h - 0.5, 0.2), Vector3(-0.4, h - 0.5, 0.2), 3, 0.3)
			2:
				ArchKit.stencil_digits(f, "07", -4.9, 1.9, 0.6, 0.02)
				ArchKit.graffiti(k, rng, 1.5, 1.6, 2.0, 1.1, 0.02, 3)
				ArchKit.patch(k, rng, -1.5, 1.4, 0.9, 0.7, 0.0)
				ArchKit.lamp(k, 1.5, 3.0, 0.0, 0)
				ArchKit.cable_bundle(f, rng, Vector3(0.4, h - 0.5, 0.2), Vector3(2.65, h - 0.5, 0.2), 4, 0.3)
		k.pop()
		f.pop()
		# sand blown against the plinth / buttresses (side frame: wall face at z = -s, out = -Z)
		k.push(Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3.ZERO))
		var spans := [Vector2(-6.0, -1.9), Vector2(1.9, 6.0)] if side == 0 else [Vector2(-6.0, 6.0)]
		for sp: Vector2 in spans:
			var u := sp.x
			while u < sp.y - 0.5:
				var l := minf(rng.randf_range(1.5, 3.0), sp.y - u)
				ArchKit.sand_drift(k, rng, Vector3(u + l, 0, -s - 0.25), Vector3(u, 0, -s - 0.25), Vector3(0, 0, -1), rng.randf_range(0.8, 1.2), rng.randf_range(0.35, 0.5))
				u += l + rng.randf_range(0.2, 0.7)
		k.pop()
	# ---- roof kit on the plateau (top at 6.89)
	var ry := 6.89
	ArchKit.railing(k, [Vector3(-5.45, ry, -5.45), Vector3(5.45, ry, -5.45), Vector3(5.45, ry, 5.45), Vector3(-5.45, ry, 5.45), Vector3(-5.45, ry, -5.45)], 1.0)
	ArchKit.solar(k, Vector3(1.0, ry, 1.5), 2.6, 1.2, 0.45, 0.0, 5)
	ArchKit.solar(k, Vector3(1.0, ry, 3.4), 2.6, 1.2, 0.45, 0.0, -1)
	ArchKit.tank(k, rng, Vector3(-3.4, ry, -3.0), 0.7, 1.2)
	ArchKit.vent_stack(k, Vector3(0.0, ry, -1.0), 0.08, 0.7)
	ArchKit.vent_stack(k, Vector3(-0.7, ry, -1.8), 0.06, 0.5)
	ArchKit.vent_stack(k, Vector3(-1.2, ry, 4.4), 0.06, 0.5)
	k.push_tint(Color(0.4, 0.42, 0.4))
	k.box("paint", Vector3(-0.9, ry + 0.1, 2.2), Vector3(0.9, 0.2, 0.9), 0.02)
	k.pop_tint()
	for p in [Vector3(-2.1, ry, 1.5), Vector3(0.2, ry, -0.4), Vector3(2.4, ry, -2.5)]:
		k.push_tint(Parts.DARK_STEEL)
		k.rod("steel", p, p + Vector3(0, 0.25, 0), 0.02, 5)
		k.pop_tint()
	ArchKit.cable_tray(f, rng, Vector3(-2.1, ry + 0.27, 1.5), Vector3(0.2, ry + 0.27, -0.4))
	ArchKit.cable_tray(f, rng, Vector3(0.2, ry + 0.27, -0.4), Vector3(2.4, ry + 0.27, -2.5))
	ArchKit.sand_drift(k, rng, Vector3(-2.2, ry, -0.12), Vector3(-3.8, ry, -0.12), Vector3(0, 0, -1), 0.7, 0.2)
	ArchKit.sand_drift(k, rng, Vector3(5.4, ry, -5.0), Vector3(5.4, ry, 5.0), Vector3(-1, 0, 0), 0.6, 0.15)
	ArchKit.sand_drift(k, rng, Vector3(-5.0, ry, 5.4), Vector3(5.0, ry, 5.4), Vector3(0, 0, -1), 0.6, 0.15)
	# ---- inside: frames on the inner wall faces, +z into the hall, u = x seen from inside
	for side in 4:
		var fr := Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -s + t))
		f.push(fr)
		# water / soot streaks down the upper wall from the ceiling, scuffed dado
		var wcol: Color = cols[side]
		var spans := [Vector2(-5.8, -1.9), Vector2(1.9, 5.8)] if side == 0 else [Vector2(-5.8, 5.8)]
		for sp: Vector2 in spans:
			ArchKit.streaks(f, rng, "paint_panel", wcol, ArchKit.WATER, sp.x, sp.y, h - 0.62, 2.2, int((sp.y - sp.x) / 0.55), 0.004, 0.7)
			ArchKit.smudge(f, rng, "paint_panel", wcol, ArchKit.SOOT, rng.randf_range(sp.x + 0.5, sp.y - 0.5), rng.randf_range(2.0, 3.5), 0.6, 0.4, 0.008, 0.45)
			ArchKit.base_stain(f, rng, "paint_panel", Color(0.38, 0.4, 0.42), ArchKit.DIRT, sp.x + 0.1, sp.y - 0.1, 0.55, 0.064, 0.75)
		match side:
			0:
				# hazard band over the gate, chevrons towards it, bay number, lamps, keypad and its conduit
				f.push(Transform3D(Basis(Vector3.UP, 0.0), Vector3(0, 0, 0.004)))
				Parts.hazard_strip(f, -1.7, 3.34, 3.4, 0.22, 0.0, 0.25)
				f.pop()
				ArchKit.stencil_chevrons(f, -2.6, 1.75, 0.3, 3, 1.0, 0.004)
				ArchKit.stencil_chevrons(f, 2.6, 1.75, 0.3, 3, -1.0, 0.004)
				ArchKit.stencil_digits(f, "01", -4.2, 2.3, 0.7, 0.004)
				ArchKit.lamp(f, -2.1, 3.45, 0.0, 0, Color(1.0, 0.62, 0.2))
				ArchKit.lamp(f, 2.1, 3.45, 0.0, 1, Color(1.0, 0.62, 0.2))
				ArchKit.keypad(f, 1.85, 1.45, 0.0, Color(0.2, 1.0, 0.3))
				ArchKit.conduit(f, [Vector3(1.95, 1.6, 0.05), Vector3(1.95, 4.35, 0.05), Vector3(5.6, 4.35, 0.05)], 0.022)
				ArchKit.crate(f, rng, Vector3(-5.0, 0.04, 0.55), Vector3(0.75, 0.6, 0.7), 0.1)
				ArchKit.crate(f, rng, Vector3(-5.05, 0.64, 0.55), Vector3(0.6, 0.5, 0.6), -0.15)
				ArchKit.crate(f, rng, Vector3(-4.2, 0.04, 0.5), Vector3(0.6, 0.45, 0.6), 0.3)
				ArchKit.crate(f, rng, Vector3(5.0, 0.04, 0.55), Vector3(0.8, 0.55, 0.7), -0.05)
			1, 3:
				ArchKit.lockers(f, rng, Vector3(1.6, 0.04, 0.32), 5, PI)
				# (the bench in front of the lockers was removed: no tables or chairs in buildings, 2026-10-03)
				# notice board with blank, curling sheets
				f.push_tint(Color(0.35, 0.28, 0.2))
				f.box("paint", Vector3(-2.4, 1.95, 0.075), Vector3(1.1, 0.7, 0.03), 0.008)
				f.pop_tint()
				for i in 5:
					f.push(Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12)), Vector3(-2.75 + i * 0.18, 1.95 + rng.randf_range(-0.15, 0.15), 0.092 + i * 0.002)))
					f.push_tint(Color(0.8, 0.78, 0.68).darkened(rng.randf_range(0.0, 0.3)))
					f.box("cloth", Vector3.ZERO, Vector3(0.21, 0.29, 0.002), 0.0)
					f.pop_tint()
					f.pop()
				ArchKit.stencil_digits(f, "02" if side == 1 else "03", -4.9, 2.4, 0.55, 0.004)
				ArchKit.hazard_sign(f, -0.9, 1.8, 0.28, 0.004)
				# extinguisher on a bracket
				f.push_tint(Color(0.55, 0.12, 0.08))
				f.cyl("paint", Vector3(-0.9, 0.08, 0.2), 0.09, 0.09, 0.5, 10)
				f.pop_tint()
				f.push_tint(Parts.DARK_STEEL)
				f.cyl("steel", Vector3(-0.9, 0.58, 0.2), 0.03, 0.02, 0.08, 6)
				f.box("steel", Vector3(-0.9, 0.4, 0.1), Vector3(0.12, 0.05, 0.12), 0.004)
				f.pop_tint()
				Parts.pipe(f, [Vector3(-5.9, 3.65, 0.14), Vector3(5.9, 3.65, 0.14)], 0.06, Color(0.42, 0.44, 0.42))
				Parts.pipe(f, [Vector3(-5.9, 3.9, 0.12), Vector3(5.9, 3.9, 0.12)], 0.04, Color(0.5, 0.32, 0.2))
				ArchKit.streaks(f, rng, "paint_panel", Color(0.45, 0.47, 0.48), ArchKit.RUST, -5.5, 5.5, 3.58, 1.0, 9, 0.004, 0.7)
			2:
				ArchKit.stencil_digits(f, "07", -0.42, 3.0, 0.7, 0.004)
				Parts.pipe(f, [Vector3(-5.9, 3.95, 0.14), Vector3(5.9, 3.95, 0.14)], 0.06, Color(0.42, 0.44, 0.42))
				for sx in [-3.5, 3.5]:
					ArchKit.cable(f, Vector3(sx - 0.2, 2.3, 0.08), Vector3(sx - 0.25, 4.6, 0.1), 0.0, 0.02)
					ArchKit.cable(f, Vector3(sx + 0.1, 2.3, 0.08), Vector3(sx + 0.2, 4.6, 0.1), 0.0, 0.016, Color(0.3, 0.12, 0.08))
				ArchKit.crate(f, rng, Vector3(-5.2, 0.04, 0.5), Vector3(0.7, 0.6, 0.7), 0.15)
				ArchKit.crate(f, rng, Vector3(5.2, 0.04, 0.5), Vector3(0.7, 0.5, 0.6), -0.1)
				ArchKit.crate(f, rng, Vector3(5.15, 0.54, 0.5), Vector3(0.55, 0.45, 0.5), 0.2)
		f.pop()
	# cable trays and hanging cables under the ceiling beams
	for z in [-3.7, 3.7]:
		ArchKit.cable_tray(f, rng, Vector3(-5.6, h - 0.62, z), Vector3(5.6, h - 0.62, z), 0.3)
		f.push_tint(Parts.DARK_STEEL)
		for x in [-4.5, -1.5, 1.5, 4.5]:
			for dz in [-0.15, 0.15]:
				f.rod("steel", Vector3(x, h - 0.62, z + dz), Vector3(x, h - 0.05, z + dz), 0.008, 4)
		f.pop_tint()
	for i in 4:
		var z0 := -s + 1.3 + i * (2 * s - 2.6) / 4.0
		var z1 := z0 + (2 * s - 2.6) / 4.0
		ArchKit.cable(f, Vector3(-4.8 + i * 0.4, h - 0.56, z0), Vector3(-4.8 + i * 0.4, h - 0.56, z1), 0.45, 0.014)
	# oil / dirt stains on the floor, off the walkway (floor frame: wall y -> -z)
	k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.0405, 0)))
	var fl := Color(0.3, 0.31, 0.33)
	for p in [Vector2(-3.2, 2.2), Vector2(3.4, -1.6), Vector2(-4.4, -2.8), Vector2(4.2, 3.0), Vector2(-2.6, -4.4), Vector2(2.5, 4.6)]:
		ArchKit.smudge(k, rng, "concrete", fl, ArchKit.SOOT, p.x, p.y, rng.randf_range(0.4, 0.9), rng.randf_range(0.3, 0.7), 0.0, 0.7)
	k.pop()
	ArchKit.debris(f, rng, Vector3(0, 0.04, 0), 5.4, 10, [[-2.0, -6.0, 2.0, 6.0]])


static func _dish(k: MeshKit, base: Vector3, r: float) -> void:
	k.push_tint(Parts.DARK_STEEL)
	k.cyl("paint", base, 0.2, 0.15, 0.5, 10)
	k.pop_tint()
	k.push(Transform3D(Basis(Vector3.RIGHT, 0.7) * Basis(Vector3.UP, 0.5), base + Vector3(0, 0.7, 0)))
	k.push_tint(Color(0.82, 0.82, 0.8))
	var prof := []
	for i in 7:
		var t := float(i) / 6.0
		prof.append(Vector2(r * t, r * 0.3 * t * t))
	k.lathe("paint", prof, 20, true)
	var prof2 := []
	for i in range(6, -1, -1):
		var t := float(i) / 6.0
		prof2.append(Vector2(r * t, r * 0.3 * t * t - 0.03))
	k.lathe("paint", prof2, 20, true)
	k.pop_tint()
	k.push_tint(Parts.STEEL)
	for i in 3:
		var a := i * TAU / 3
		k.rod("steel", Vector3(cos(a) * r * 0.9, r * 0.27, sin(a) * r * 0.9), Vector3(0, r * 0.75, 0), 0.012, 5)
	k.sphere("steel", Vector3(0, r * 0.75, 0), Vector3.ONE * 0.06, 4, 8)
	k.pop_tint()
	k.pop()


# MAIRH: 12.5 x 5 m interior liner wall of the arrival hall (a plane at x = 0; both faces visible).
static func mairh(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var hz := 6.25
	var h := 5.0
	k.push_tint(Color(0.5, 0.52, 0.5))
	k.box("paint_panel", Vector3(0, h * 0.5, 0), Vector3(0.12, h, 2 * hz), 0.0)
	k.pop_tint()
	for side in [-1.0, 1.0]:
		k.push(Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3(side * 0.06, 0, 0)))
		# wall-space: x along the wall (hz..-hz), z out
		k.push_tint(Color(0.36, 0.38, 0.4))
		k.box("paint_panel", Vector3(0, 0.6, 0.03), Vector3(2 * hz - 0.7, 1.2, 0.06), 0.01)
		k.pop_tint()
		k.push_tint(Parts.ega(2).lerp(Color(0.5, 0.52, 0.5), 0.5))
		for i in 5:
			var x := -hz + 1.35 + i * (2 * hz - 2.7) / 4.0
			k.box("paint_panel", Vector3(x, 2.9, 0.03), Vector3(2.0, 2.8, 0.05), 0.01)
		k.pop_tint()
		k.push_tint(Parts.DARK_STEEL)
		for i in 6:
			var x := -hz + 0.35 + i * (2 * hz - 0.7) / 5.0
			k.box("paint", Vector3(x, h * 0.5, 0.07), Vector3(0.22, h, 0.12), 0.02)
		k.pop_tint()
		k.push_tint(Parts.COLD_LIGHT)
		k.box("glow_soft", Vector3(0, 1.25, 0.065), Vector3(2 * hz - 0.9, 0.03, 0.04), 0.0)
		k.pop_tint()
		Parts.pipe(k, [Vector3(-hz, 4.5, 0.2), Vector3(hz, 4.5, 0.2)], 0.06, Color(0.45, 0.47, 0.45))
		Parts.pipe(k, [Vector3(-hz, 4.3, 0.2), Vector3(hz, 4.3, 0.2)], 0.04, Color(0.6, 0.35, 0.2))
		k.pop()
	return {"visibility_end": 300.0}


# =====================================================================================================
# OBELISQU: 4.4 m three-sided monolith (faces EGA 11 / 9 / 10). A dark basalt blade with a luminous
# inlaid seam and a metal collar - the compound's landmark beacons.
static func obelisqu(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var base := [Vector3(0.75, 0, 0.125), Vector3(0.125, 0, -0.625), Vector3(-0.75, 0, 0.125), Vector3(-0.125, 0, -0.625),
		Vector3(-0.625, 0, 0.5), Vector3(0.625, 0, 0.5)]
	# the original is three fins meeting at the top; we make a solid tri-lobed spire from 3 corner points
	var c0 := Vector3(0.44, 0, -0.25)
	var c1 := Vector3(-0.44, 0, -0.25)
	var c2 := Vector3(0.0, 0, 0.5)
	var ctr := (c0 + c1 + c2) / 3.0
	var cols := [Parts.ega(11), Parts.ega(9), Parts.ega(10)]
	var tip := Vector3(0.0, 4.375, 0.0)
	var levels := [0.0, 0.35, 0.45, 1.44, 1.6, 3.9, 4.375]
	var scales := [1.12, 1.1, 0.96, 0.8, 0.74, 0.22, 0.0]
	var corners := [c0, c1, c2]
	for li in levels.size() - 1:
		var y0: float = levels[li]
		var y1: float = levels[li + 1]
		var s0: float = scales[li]
		var s1: float = scales[li + 1]
		for f in 3:
			var a: Vector3 = corners[f]
			var b: Vector3 = corners[(f + 1) % 3]
			var A := ctr.lerp(a, s0) * Vector3(1, 0, 1) + Vector3(0, y0, 0)
			var B := ctr.lerp(b, s0) * Vector3(1, 0, 1) + Vector3(0, y0, 0)
			var C := ctr.lerp(b, s1) * Vector3(1, 0, 1) + Vector3(0, y1, 0)
			var D := ctr.lerp(a, s1) * Vector3(1, 0, 1) + Vector3(0, y1, 0)
			var key := "rock"
			var col: Color = (cols[f] as Color).lerp(Color(0.25, 0.245, 0.235), 0.7)
			if li == 1 or li == 3:
				key = "steel"
				col = Color(0.4, 0.38, 0.34)
			k.push_tint(col)
			if s1 > 0.0:
				k.tri_out(key, A, B, C, Vector3(ctr.x, (y0 + y1) * 0.5, ctr.z), 1.0 if key == "steel" else -1.0)
				k.tri_out(key, A, C, D, Vector3(ctr.x, (y0 + y1) * 0.5, ctr.z), 1.0 if key == "steel" else -1.0)
			else:
				k.tri_out(key, A, B, C, Vector3(ctr.x, y0, ctr.z))
			k.pop_tint()
	# luminous seams running up each face (EGA face colours); leftover detail pass: the seams fail in places (dead
	# dark segments, one flickering stretch)
	for f in 3:
		var a: Vector3 = corners[f]
		var b: Vector3 = corners[(f + 1) % 3]
		var m := (a + b) * 0.5
		var n := (m - ctr).normalized()
		var p0 := ctr.lerp(m, 0.8) * Vector3(1, 0, 1) + Vector3(0, 1.62, 0) + n * 0.012
		var p1 := ctr.lerp(m, 0.24) * Vector3(1, 0, 1) + Vector3(0, 3.88, 0) + n * 0.012
		var side := n.cross(Vector3.UP).normalized() * 0.025
		var segs := 6
		for si in segs:
			var t0 := float(si) / segs
			var t1 := float(si + 1) / segs
			var w0 := lerpf(1.0, 0.5, t0)
			var w1 := lerpf(1.0, 0.5, t1)
			var q0 := p0.lerp(p1, t0)
			var q1 := p0.lerp(p1, t1)
			var key := "glow_soft"
			var c: Color = (cols[f] as Color).lightened(0.2)
			if (si + f * 2) % 5 == 3:
				key = "matte"
				c = Color(0.1, 0.11, 0.1)
			elif f == 1 and si == 2:
				key = "glow_flicker"
			k.push_tint(c)
			k.quad(key, q0 - side * w0, q0 + side * w0, q1 + side * w1, q1 - side * w1)
			k.pop_tint()
	# stepped base
	k.push_tint(Parts.CONCRETE.darkened(0.25))
	k.cyl("concrete", Vector3(0, 0, 0), 1.0, 0.95, 0.12, 6)
	k.pop_tint()
	ArchKit.rubble(k, Vector3.ZERO, 1.4, 8, rng)
	# detail pass: wind-blown sand skirt round the base, a corroded plaque with a glyph and a unit number
	k.push_tint(ArchKit.GROUND.darkened(0.05))
	k.lathe("sand", [Vector2(1.45, -0.03), Vector2(1.1, 0.07), Vector2(0.92, 0.16), Vector2(0.86, 0.2)], 12, true)
	k.pop_tint()
	var f := ArchKit.kit()
	var pn := (Vector3(0, 0, -0.25) - ctr).normalized()
	f.push(Transform3D(Basis(Vector3.UP, atan2(pn.x, pn.z)), ctr.lerp(Vector3(0, 0, -0.25), 0.93)))
	f.push_tint(Color(0.4, 0.36, 0.3))
	f.box("steel", Vector3(0, 0.75, 0.01), Vector3(0.36, 0.26, 0.02), 0.006)
	f.pop_tint()
	ArchKit.stencil_digits(f, "153", -0.13, 0.66, 0.1, 0.022, Color(0.25, 0.55, 0.5))
	f.pop()
	# leftover detail pass (2026-10-03): weathered stone faces: rust runs from the steel bands, water and dust
	# streaks from the tip, lichen and dirt rising from the base, cracks and spalled pits (decals clipped to each
	# face, 2..5 mm off it)
	for li in [0, 2, 4]:
		var y0: float = levels[li]
		var y1: float = levels[li + 1]
		var s0: float = scales[li]
		var s1: float = scales[li + 1]
		for fi in 3:
			var a: Vector3 = corners[fi]
			var b: Vector3 = corners[(fi + 1) % 3]
			var A := ctr.lerp(a, s0) * Vector3(1, 0, 1) + Vector3(0, y0, 0)
			var B := ctr.lerp(b, s0) * Vector3(1, 0, 1) + Vector3(0, y0, 0)
			var C := ctr.lerp(b, s1) * Vector3(1, 0, 1) + Vector3(0, y1, 0)
			var D := ctr.lerp(a, s1) * Vector3(1, 0, 1) + Vector3(0, y1, 0)
			var n := (B - A).cross(C - A).normalized()
			if n.dot((A + C) * 0.5 - Vector3(ctr.x, (y0 + y1) * 0.5, ctr.z)) < 0.0:
				n = -n
			var col: Color = (cols[fi] as Color).lerp(Color(0.25, 0.245, 0.235), 0.7)
			var pts := [A, B, C, D]
			var xf := Decor._cap_frame(pts, n)
			var poly := Decor._cap_poly(xf, pts)
			var bb := Rect2(poly[0], Vector2.ZERO)
			for q in poly:
				bb = bb.expand(q)
			k.push(xf)
			f.push(xf)
			# dirt / lichen rising from the foot of the face
			var dc := Vector2(bb.get_center().x, bb.position.y)
			Decor._decal(k, "rock", poly, Decor._blob(rng, dc, bb.size.x * 0.7, minf(bb.size.y * 0.6, 0.9), 14), col.lerp(Color(0.3, 0.33, 0.22), 0.6), 0.002, col, dc)
			# runs from the band / ledge above
			for si in rng.randi_range(2, 4):
				var x := rng.randf_range(bb.position.x + bb.size.x * 0.2, bb.end.x - bb.size.x * 0.2)
				var top := Vector2(x, bb.end.y + 0.02)
				var stain: Color = ArchKit.RUST if li < 4 and si % 2 == 0 else Color(0.12, 0.11, 0.1)
				Decor._decal(k, "rock", poly, Decor._run(top, rng.randf_range(0.05, 0.12), bb.size.y * rng.randf_range(0.35, 0.8), rng), col.lerp(stain, 0.65), 0.0035, col, top - Vector2(0, 0.05))
			# pale lichen rosettes and spalled pits
			for si in rng.randi_range(2, 5):
				var p := Vector2(rng.randf_range(bb.position.x, bb.end.x), rng.randf_range(bb.position.y, bb.position.y + bb.size.y * 0.5))
				var r := rng.randf_range(0.03, 0.08)
				Decor._decal(f, "matte", poly, Decor._blob(rng, p, r, r, 8), Color(0.52, 0.55, 0.42), 0.004)
			for si in rng.randi_range(1, 3):
				var p := Vector2(rng.randf_range(bb.position.x, bb.end.x), rng.randf_range(bb.position.y, bb.end.y))
				var r := rng.randf_range(0.02, 0.06)
				Decor._decal(f, "rock", poly, Decor._blob(rng, p, r, r * 0.8, 7), col.darkened(0.45), 0.0045)
			if bb.size.y > 0.8:
				# a hairline crack running down from the upper edge (clipped to the face)
				var cp := Vector2(rng.randf_range(bb.position.x * 0.4, bb.end.x * 0.4), bb.end.y + 0.02)
				var ang := -PI * 0.5 + rng.randf_range(-0.3, 0.3)
				var left := PackedVector2Array()
				var right := PackedVector2Array()
				for ci in 7:
					var d := Vector2(cos(ang), sin(ang))
					var wdt := lerpf(0.012, 0.003, ci / 6.0)
					left.append(cp + Vector2(-d.y, d.x) * wdt)
					right.append(cp - Vector2(-d.y, d.x) * wdt)
					cp += d * rng.randf_range(0.06, 0.12)
					ang += rng.randf_range(-0.5, 0.5)
				right.reverse()
				Decor._decal(f, "matte", poly, left + right, Color(0.07, 0.065, 0.06), 0.005)
			k.pop()
			f.pop()
	return {"visibility_end": 400.0, "detail_extras": ArchKit.extras(k, f, rng, 40.0)}


# =====================================================================================================
# PLATER (6.25 m) / PLATEF (3.1 m): flat floor plates -> bolted anti-slip steel deck on a concrete bed.
static func _plate(k: MeshKit, hs: float, rng: RandomNumberGenerator) -> MeshKit:
	var f := ArchKit.kit()
	k.push_tint(Parts.CONCRETE.darkened(0.15))
	k.box("concrete", Vector3(0, 0.0, 0), Vector3(hs * 2 + 0.2, 0.06, hs * 2 + 0.2), 0.02)
	k.pop_tint()
	var n := int(round(hs * 2 / 1.56))
	var cell := hs * 2 / n
	var lifted := Vector2i(rng.randi() % n, rng.randi() % n)
	for i in n:
		for j in n:
			var c := Vector3(-hs + (i + 0.5) * cell, 0.04, -hs + (j + 0.5) * cell)
			# one deck plate sprung at a corner (its bolts gone), a few in a mismatched paint
			var tilt := Transform3D.IDENTITY
			if Vector2i(i, j) == lifted:
				tilt = Transform3D(Basis(Vector3(1, 0, -1).normalized(), 0.012), Vector3.ZERO)
			k.push(Transform3D(tilt.basis, c))
			var pcol := Color(0.42, 0.43, 0.44).darkened(rng.randf() * 0.12)
			if rng.randf() < 0.18:
				pcol = [Color(0.4, 0.38, 0.3), Color(0.33, 0.37, 0.36), Color(0.45, 0.36, 0.3)][rng.randi() % 3]
			k.push_tint(pcol)
			k.box("paint_panel", Vector3.ZERO, Vector3(cell - 0.03, 0.03, cell - 0.03), 0.008)
			k.pop_tint()
			# diamond tread
			k.push_tint(Color(0.5, 0.5, 0.5))
			for a in 5:
				for b in 5:
					var p := Vector3((a - 2) * cell / 5.2, 0.017, (b - 2) * cell / 5.2)
					k.push(Transform3D(Basis(Vector3.UP, PI / 4 if (a + b) % 2 == 0 else -PI / 4), p))
					k.box("steel", Vector3.ZERO, Vector3(0.1, 0.008, 0.025))
					k.pop()
			k.pop_tint()
			# countersunk bolts in the plate corners (some missing)
			f.push(Transform3D(tilt.basis, c))
			f.push_tint(Parts.STEEL.darkened(0.3))
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					if Vector2i(i, j) == lifted and sx > 0.0 or rng.randf() < 0.12:
						continue
					f.cyl("steel", Vector3(sx * (cell * 0.5 - 0.06), 0.015, sz * (cell * 0.5 - 0.06)), 0.018, 0.016, 0.006, 6)
			f.pop_tint()
			f.pop()
			k.pop()
	# hazard border on all four sides, worn through to the steel in places
	var y := 0.063
	k.push(PropKit.plane_xf(Vector3(0, y, 0), Vector3.RIGHT, Vector3.UP))
	f.push(PropKit.plane_xf(Vector3(0, y, 0), Vector3.RIGHT, Vector3.UP))
	var bw := 0.16
	PropKit.stripes(k, -hs, -hs, hs * 2, bw, 0.0, Parts.HAZARD, Color(0.07, 0.07, 0.07), 0.16)
	PropKit.stripes(k, -hs, hs - bw, hs * 2, bw, 0.0, Parts.HAZARD, Color(0.07, 0.07, 0.07), 0.16)
	k.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3.ZERO))
	PropKit.stripes(k, -hs + bw, -hs, hs * 2 - bw * 2, bw, 0.0, Parts.HAZARD, Color(0.07, 0.07, 0.07), 0.16)
	PropKit.stripes(k, -hs + bw, hs - bw, hs * 2 - bw * 2, bw, 0.0, Parts.HAZARD, Color(0.07, 0.07, 0.07), 0.16)
	k.pop()
	for i in int(hs * 10):
		var side := rng.randi() % 4
		var u := rng.randf_range(-hs, hs)
		var v := -hs + rng.randf_range(0.02, bw - 0.02)
		var p := [Vector2(u, v), Vector2(-v, u), Vector2(u, -v), Vector2(v, u)][side] as Vector2
		PropKit.blotch(k, "steel", p.x, p.y, rng.randf_range(0.02, 0.06), rng, Color(0.4, 0.39, 0.37), 0.0035)
	# warning markings in two corners: a lightning triangle and a stencilled unit number, and a stencilled band of
	# chevrons pointing at the plate on both open sides
	var ms := clampf(hs * 0.16, 0.3, 0.55)
	for s in [-1.0, 1.0]:
		var mc := Vector2(s * (hs - bw - ms * 0.75), s * (hs - bw - ms * 0.7))
		k.push(Transform3D(Basis(Vector3.BACK, PI if s < 0.0 else 0.0), Vector3(mc.x, mc.y, 0.0)))
		PropKit.warning(k, 0.0, 0.0, ms, 0.002)
		PropKit.digits(k, "%d" % (220 + int(hs * 10) + (1 if s > 0 else 0)), 0.0, -ms * 0.62, ms * 0.22, PropKit.mute(Parts.HAZARD, 0.4), 0.002)
		k.pop()
	# electrical burns: scorch blooms with a bluish heat ring, the deck's fault lines
	for i in int(hs * 2.5):
		var p := Vector2(rng.randf_range(-hs + 0.4, hs - 0.4), rng.randf_range(-hs + 0.4, hs - 0.4))
		var r := rng.randf_range(0.12, 0.35)
		PropKit.blotch(k, "soot", p.x, p.y, r * 1.25, rng, Color(0.3, 0.31, 0.36), 0.004, 1.0)
		PropKit.scorch(k, p.x, p.y, r, rng, PropKit.SOOT.lerp(Color(0.3, 0.3, 0.3), 0.35), 0.0045)
		ArchKit.ribbon(f, "matte", [p, p + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * r * 2.2], 0.012, 0.0055, Color(0.04, 0.04, 0.05))
	# rust blooms along the seams, oil stains, boot / trolley scuffs
	for i in int(hs * 4):
		var u := -hs + rng.randi_range(1, n - 1) * cell if n > 1 else 0.0
		var v := rng.randf_range(-hs + 0.2, hs - 0.2)
		var p := Vector2(u, v) if rng.randf() < 0.5 else Vector2(v, u)
		PropKit.blotch(k, "grimy", p.x, p.y, rng.randf_range(0.04, 0.12), rng, ArchKit.RUST, 0.005, 1.0)
	for i in int(hs * 1.5):
		PropKit.blotch(k, "grimy", rng.randf_range(-hs + 0.3, hs - 0.3), rng.randf_range(-hs + 0.3, hs - 0.3), rng.randf_range(0.1, 0.25), rng, PropKit.OIL, 0.0058, 0.7)
	for i in int(hs * 8):
		PropKit.scratches(f, rng, rng.randf_range(-hs + 0.4, hs - 0.4), rng.randf_range(-hs + 0.4, hs - 0.4), 0.5, 0.3, 3, 0.006, Color(0.5, 0.49, 0.46), 0.004)
	k.pop()
	f.pop()
	# wind-blown sand lapping over the concrete bed on two sides (planet soil colour: Detail/Ground)
	var e := hs + 0.1
	ArchKit.sand_drift(k, rng, Vector3(-e + 0.3, 0, e + 0.02), Vector3(e - 0.3, 0, e + 0.02), Vector3(0, 0, 1), 0.5, 0.05)
	ArchKit.sand_drift(k, rng, Vector3(e + 0.02, 0, e - 0.3), Vector3(e + 0.02, 0, -e + 0.6), Vector3(1, 0, 0), 0.4, 0.045)
	return f


static func plater(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := _plate(k, 3.125, rng)
	return {"visibility_end": 200.0, "detail_extras": ArchKit.extras(k, f, rng, 60.0)}


static func platef(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := _plate(k, 1.5625, rng)
	return {"visibility_end": 160.0, "detail_extras": ArchKit.extras(k, f, rng, 50.0)}
