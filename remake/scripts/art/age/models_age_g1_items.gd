extends RefCounted
## AGE art pass, group 1: items and small signs. The nine badges (BADGAMIN, BADGE, BADGKUKR, BADGMEDI, BADGPARR,
## BADGPONT, BADGRACH, BADGTECH, BADGTOUR: the original flat emblems in the XY plane, 0.5 .. 0.75 m, also used as
## gate signs in M1_00), the cell numbers CEL01..CEL06 (line digits over the prison doors, M1_01), ACCELER
## (particle accelerator), ANCRE (grapnel), BOMBE (the bomb). Every remake keeps the original's origin, axes,
## scale and outline; the badges are die-cut on the original's convex outline with the original emblem raised in
## enamel on both faces, then scuffed, chipped and grimy (pickups stay readable at a glance).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const K := preload("res://scripts/art/age/age_g1_kit.gd")

const MODELS := {
	"BADGAMIN": "badge_card", "BADGE": "badge_card", "BADGKUKR": "badge_card", "BADGMEDI": "badge_card",
	"BADGPARR": "badge_card", "BADGPONT": "badge_card", "BADGRACH": "badge_card", "BADGTECH": "badge_card",
	"BADGTOUR": "badge_card",
	"CEL01": "cell_number", "CEL02": "cell_number", "CEL03": "cell_number", "CEL04": "cell_number",
	"CEL05": "cell_number", "CEL06": "cell_number",
	"ACCELER": "acceler",
	"ANCRE": "ancre",
	"BOMBE": "bombe",
}


static func _fine(k: MeshKit) -> MeshKit:
	var f := MeshKit.new()
	f.key_map = k.key_map
	f.grade = k.grade
	return f


## A 2D polygon (XY, metres) extruded along Z between z0 and z1 (caps both sides, sides), edge alpha on the sides.
static func _extrude(k: MeshKit, key: String, poly: PackedVector2Array, z0: float, z1: float, caps := true) -> void:
	var p := poly
	if Geometry2D.is_polygon_clockwise(p):
		p = p.duplicate()
		p.reverse()
	var n := p.size()
	for i in n:
		var a := p[i]
		var b := p[(i + 1) % n]
		# CCW polygon seen from +Z: outward side normal = (b - a) rotated -90 degrees
		k.tri(key, Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), 1.0)
		k.tri(key, Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1), 1.0)
	if not caps:
		return
	var idx := Geometry2D.triangulate_polygon(p)
	for i in range(0, idx.size(), 3):
		var A := p[idx[i]]
		var B := p[idx[i + 1]]
		var C := p[idx[i + 2]]
		k.tri(key, Vector3(A.x, A.y, z1), Vector3(B.x, B.y, z1), Vector3(C.x, C.y, z1))   # faces +Z (CCW)
		k.tri(key, Vector3(A.x, A.y, z0), Vector3(C.x, C.y, z0), Vector3(B.x, B.y, z0))   # faces -Z


static func _xy(v: Vector3) -> Vector2:
	return Vector2(v.x, v.y)


# =====================================================================================================
# Badges: a card / plaque die-cut on the original's convex outline (grown 2.5 cm, rounded), 2.6 cm thick, its
# rim in the outline's colour; every filled original polygon is raised 4 mm in enamel on both faces, every line a
# raised enamel bar; a clip ring at the top, chipped enamel, scratches, grime in the corners.
static func badge_card(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var name := String(rng.get_meta("model", "BADGE"))
	var m := K.model(name)
	var P := 1
	k.key_map = {"paint": "grime_paint"}
	k.grade = 0.15
	var f := _fine(k)
	var pts2 := PackedVector2Array()
	for v in m.vertices:
		pts2.append(_xy(v * Model3D.unit_scale))
	var hull := Geometry2D.convex_hull(pts2)
	var hull_area := absf(_area(hull))
	# plate / rim colours from the original: a big filled face spanning the outline = the plate colour,
	# outline lines (both ends on the hull) = the rim colour
	var plate_col := Color(0.24, 0.25, 0.26)
	var rim_col := Color(0.32, 0.32, 0.33)
	var plate_face := -1
	for fi in m.faces.size():
		var f2: PackedInt32Array = m.faces[fi]
		if f2.size() >= 3:
			var poly := PackedVector2Array()
			for i in f2:
				poly.append(pts2[i])
			if absf(_area(poly)) > hull_area * 0.7:
				plate_face = fi
				plate_col = K.tone(P, m.face_colors[fi], 0.25)
		elif f2.size() == 2 and _on_hull(hull, pts2[f2[0]]) and _on_hull(hull, pts2[f2[1]]) and _on_hull(hull, (pts2[f2[0]] + pts2[f2[1]]) * 0.5):
			rim_col = K.tone(P, m.face_colors[fi], 0.2)
	if plate_col.get_luminance() < 0.06:
		plate_col = Color(0.1, 0.1, 0.11)
	var grown: Array = Geometry2D.offset_polygon(hull, 0.025, Geometry2D.JOIN_ROUND)
	var outline: PackedVector2Array = grown[0] if not grown.is_empty() else hull
	var t := 0.013
	# rim (outer band) and the plate inset
	k.push_tint(rim_col)
	_extrude(k, "plastic", outline, -t, t)
	k.pop_tint()
	var inner: Array = Geometry2D.offset_polygon(hull, 0.008, Geometry2D.JOIN_ROUND)
	if not inner.is_empty():
		k.push_tint(plate_col)
		_extrude(k, "plastic", inner[0], -t - 0.0025, t + 0.0025)
		k.pop_tint()
	# emblem: filled faces raised, lines as bars, on both faces
	var z_front := -t - 0.0025
	var layer := 0
	for fi in m.faces.size():
		var f3: PackedInt32Array = m.faces[fi]
		var col := K.pc(P, m.face_colors[fi]).lerp(Color(0.5, 0.48, 0.45), 0.12)
		if fi == plate_face:
			continue
		if f3.size() >= 3:
			var poly2 := PackedVector2Array()
			for i in f3:
				poly2.append(pts2[i])
			var sh: Array = Geometry2D.offset_polygon(poly2, -0.004, Geometry2D.JOIN_MITER)
			if sh.is_empty():
				continue
			layer += 1
			var dz := 0.003 + layer * 0.0012
			k.push_tint(col)
			_extrude(k, "plastic", sh[0], z_front - dz, z_front + 0.0005)
			_extrude(k, "plastic", sh[0], -z_front - 0.0005, -z_front + dz)
			k.pop_tint()
		elif f3.size() == 2:
			var a := pts2[f3[0]]
			var b := pts2[f3[1]]
			if _on_hull(hull, a) and _on_hull(hull, b) and _on_hull(hull, (a + b) * 0.5):
				continue   # outline: the rim
			layer += 1
			var dz2 := 0.004 + layer * 0.0012
			k.push_tint(col)
			for s: float in [-1.0, 1.0]:
				var zc := s * (t + 0.0025 + dz2 * 0.5)
				k.color.a = 1.0
				k.beam("plastic", Vector3(a.x, a.y, zc), Vector3(b.x, b.y, zc), 0.032, dz2, 0.004, Vector3(0, 0, 1))
			k.color.a = 0.0
			k.pop_tint()
	# embossed border line just inside the rim (both faces) and, on the back, a chip and a serial strip
	var border: Array = Geometry2D.offset_polygon(hull, -0.012, Geometry2D.JOIN_ROUND)
	if not border.is_empty():
		var bp: PackedVector2Array = border[0]
		for s3: float in [-1.0, 1.0]:
			var zz := s3 * (t + 0.0035)
			k.push_tint(rim_col.lerp(plate_col, 0.4))
			for i in bp.size():
				var a3 := bp[i]
				var b3 := bp[(i + 1) % bp.size()]
				k.beam("plastic", Vector3(a3.x, a3.y, zz), Vector3(b3.x, b3.y, zz), 0.006, 0.002, 0.0, Vector3(0, 0, 1))
			k.pop_tint()
	var bb2 := _bbox(hull)
	var chip := Vector2(bb2.position.x + bb2.size.x * 0.25, bb2.position.y + bb2.size.y * 0.25)
	if Geometry2D.is_point_in_polygon(chip, hull):
		k.push_tint(Color(0.75, 0.62, 0.3))
		k.box("steel", Vector3(-chip.x, chip.y, t + 0.004), Vector3(0.05, 0.04, 0.003), 0.002)
		k.pop_tint()
	f.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, bb2.position.y + bb2.size.y * 0.12, t + 0.006)))
	PropKit.digits(f, "%03d" % (abs(hash(name)) % 1000), 0.0, 0.0, 0.035, Color(0.8, 0.78, 0.7), 0.0, "plastic")
	f.pop()
	# clip ring at the top edge and a hole
	var top := Vector2(0, -INF)
	for p in outline:
		if p.y > top.y:
			top = p
	k.push_tint(Color(0.55, 0.55, 0.52))
	k.push(Transform3D(Basis.IDENTITY, Vector3(top.x, top.y + 0.035, 0)))
	k.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	PropKit.ring(k, "steel", 0, 0, 0.022, 0.034, 0.0, 12)
	k.pop()
	k.cyl("steel", Vector3(0, -0.03, 0), 0.008, 0.008, 0.02, 6)
	k.pop()
	k.pop_tint()
	# wear: chipped enamel and scuffs on both faces, grime along the lower rim
	for s2: float in [-1.0, 1.0]:
		var zs := s2 * (t + 0.006)
		f.push(Transform3D(Basis(Vector3.UP, 0.0 if s2 < 0 else PI), Vector3(0, 0, zs)))
		for i in 4:
			var p2 := _inside(hull, rng)
			PropKit.blotch(f, "plastic", p2.x * (1 if s2 < 0 else -1), p2.y, rng.randf_range(0.008, 0.02), rng, plate_col.lerp(Color(0.55, 0.55, 0.53), 0.5), -0.0045 if s2 < 0 else -0.0045)
		var bb := _bbox(hull)
		PropKit.scratches(f, rng, bb.get_center().x, bb.get_center().y, bb.size.x * 0.8, bb.size.y * 0.8, 6, -0.0045, Color(0.7, 0.7, 0.68), 0.0025)
		f.pop()
	return {"fine": f, "fine_end": 18.0, "visibility_end": 90.0, "no_shadow": false}


static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		var q := p[(i + 1) % p.size()]
		a += p[i].x * q.y - q.x * p[i].y
	return a * 0.5


static func _on_hull(hull: PackedVector2Array, p: Vector2) -> bool:
	for i in hull.size():
		var a := hull[i]
		var b := hull[(i + 1) % hull.size()]
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < 0.004:
			return true
	return false


static func _bbox(p: PackedVector2Array) -> Rect2:
	var r := Rect2(p[0], Vector2.ZERO)
	for q in p:
		r = r.expand(q)
	return r


static func _inside(hull: PackedVector2Array, rng: RandomNumberGenerator) -> Vector2:
	var bb := _bbox(hull)
	for i in 20:
		var p := Vector2(rng.randf_range(bb.position.x, bb.end.x), rng.randf_range(bb.position.y, bb.end.y))
		if Geometry2D.is_point_in_polygon(p, hull):
			return p
	return bb.get_center()


# =====================================================================================================
# CEL01..CEL06: the prison's cell numbers (M1_01, 0.63 m tall, 2.5 m up over the doors): the original line digits
# (EGA blue) as chunky bent steel bars in chipped blue enamel, on stand-off studs, rust at the bends and studs.
static func cell_number(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var name := String(rng.get_meta("model", "CEL01"))
	var m := K.model(name)
	ArchKit.grit(k)
	var blue := Color(0.16, 0.3, 0.78)
	var f := _fine(k)
	var ends := {}
	for fi in m.faces.size():
		var fc: PackedInt32Array = m.faces[fi]
		if fc.size() != 2:
			continue
		var a := m.vertices[fc[0]] * Model3D.unit_scale
		var b := m.vertices[fc[1]] * Model3D.unit_scale
		k.push_tint(blue)
		k.color.a = 1.0
		var d := (b - a).normalized()
		k.beam("plastic", a - d * 0.022, b + d * 0.022, 0.05, 0.035, 0.008, Vector3(0, 0, 1))
		k.color.a = 0.0
		k.pop_tint()
		for p: Vector3 in [a, b]:
			var key := "%d,%d" % [roundi(p.x * 100), roundi(p.y * 100)]
			ends[key] = p
		# chipped paint and a rust run along the bar's front face
		f.push(K.up_xf((a + b) * 0.5 + Vector3(0, 0, -0.019), Vector3(0, 0, -1)))
		var l := a.distance_to(b)
		for i in 2:
			var tt := rng.randf_range(-0.4, 0.4) * l
			var along := d
			PropKit.blotch(f, "grime_paint", tt * (-along.x), tt * along.y, rng.randf_range(0.008, 0.016), rng, Color(0.45, 0.43, 0.4), 0.0)
		f.pop()
	# studs at the bar ends (bends) holding it off the wall, rust there
	for key2 in ends:
		var p2: Vector3 = ends[key2]
		k.push_tint(Color(0.3, 0.2, 0.12))
		k.rod("rust", p2 + Vector3(0, 0, 0.017), p2 + Vector3(0, 0, 0.07), 0.012, 6)
		k.pop_tint()
		f.push(K.up_xf(p2 + Vector3(0, 0, -0.0185), Vector3(0, 0, -1)))
		PropKit.blotch(f, "rust", 0, 0, 0.014, rng, K.RUST, 0.0)
		f.pop()
	return {"fine": f, "fine_end": 30.0, "visibility_end": 120.0}


# =====================================================================================================
# ACCELER: the accelerator (item): three square coil frames growing along +X on a beam rail (the original's three
# red diamonds and blue line). Remake: copper-wound coils in bolted steel yokes, a glass beam tube with a pale
# glowing core through them, end caps, a power cable and status LEDs; tarnish and grime.
static func acceler(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var m := K.model("ACCELER")
	k.key_map = {"paint": "grime_paint", "steel": "grime_steel"}
	k.grade = 0.15
	var f := _fine(k)
	var u := Model3D.unit_scale
	var red := K.tone(1, 1, 0.35, Color(0.55, 0.15, 0.1), 0.3)
	var copper := Color(0.62, 0.36, 0.2)
	for fi: int in [0, 1, 2]:
		var pts := K.face_pts(m, fi)
		var c := K.centroid(pts)
		var r: float = (pts[0] - c).length()
		# yoke: four bevelled bars on the diamond's edges, coils wound on them
		for i in 4:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[(i + 1) % 4]
			k.push_tint(red)
			k.color.a = 1.0
			k.beam("paint", a, b, r * 0.22, r * 0.3, 0.006, Vector3(1, 0, 0))
			k.color.a = 0.0
			k.pop_tint()
			k.push_tint(copper)
			var n := 6
			for j in n:
				var p := a.lerp(b, (j + 0.5) / n)
				k.push(Transform3D(Basis.looking_at((b - a).normalized(), Vector3(1, 0, 0)), p))
				k.box("steel", Vector3.ZERO, Vector3(r * 0.34, r * 0.36, r * 0.07), 0.003)
				k.pop()
			k.pop_tint()
		f.push_tint(Parts.STEEL)
		for p2 in pts:
			f.sphere("steel", p2, Vector3.ONE * r * 0.09, 3, 6)
		f.pop_tint()
	# beam tube along the axis with a glowing core, end caps
	var a2 := K.vtx(m, 12) + Vector3(-0.06, 0, 0)
	var b2 := K.vtx(m, 13) + Vector3(0.06, 0, 0)
	k.push_tint(Color(0.85, 0.95, 1.0))
	k.rod("glow_soft", a2, b2, 0.012, 8)
	k.pop_tint()
	k.push_tint(Color(0.6, 0.7, 0.75))
	k.rod("grimy_glass", a2, b2, 0.028, 10)
	k.pop_tint()
	k.push_tint(K.GUNMETAL)
	k.rod("steel", a2 - Vector3(0.04, 0, 0), a2 + Vector3(0.02, 0, 0), 0.04, 10)
	k.rod("steel", b2 - Vector3(0.02, 0, 0), b2 + Vector3(0.05, 0, 0), 0.045, 10)
	k.pop_tint()
	PropKit.cable(f, b2 + Vector3(0.05, 0, 0), Vector3(b2.x + 0.15, 0.01, 0.12), 0.01, 0.03)
	f.push(K.up_xf(b2 + Vector3(0.051, 0, 0), Vector3(1, 0, 0)))
	PropKit.led(f, -0.015, 0.015, Color(0.2, 1.0, 0.3), 0.008, 0.0, "glow_blink")
	PropKit.led(f, 0.015, 0.015, Color(1.0, 0.3, 0.1), 0.008, 0.0)
	f.pop()
	return {"fine": f, "fine_end": 20.0, "visibility_end": 90.0}


# =====================================================================================================
# ANCRE: the grapnel (item): a pyramidal crown 0.63 m high on three arms that run out and hook down to the ground.
# Remake: a forged iron grapnel: shank with a ring eye at the top, three curved arms with spade flukes, a rope
# tied to the eye, heavy rust, mud on the flukes.
static func ancre(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var m := K.model("ANCRE")
	ArchKit.grit(k)
	var f := _fine(k)
	var iron := Color(0.27, 0.22, 0.18)
	var apex := K.vtx(m, 0)
	var crown := (K.vtx(m, 1) + K.vtx(m, 2) + K.vtx(m, 3)) / 3.0
	# shank (a tapered rod from the crown to the eye), the crown pyramid faces as forged plates
	k.push_tint(iron)
	for fi: int in [0, 1, 2]:
		var pts := K.face_pts(m, fi)
		var n := K.out_normal(pts, crown + Vector3(0, -0.05, 0))
		K.face(k, "rust", K.offset(pts, crown, 0.0), crown + Vector3(0, -0.05, 0), false)
		K.face(k, "rust", K.offset(pts, crown, -0.05), crown + Vector3(0, -0.05, 0) + n * 0.2, false)
		K.trims(k, "rust", pts, crown + Vector3(0, -0.05, 0), 0.05, iron.darkened(0.15), false)
		f.push(K.frame(pts, crown + Vector3(0, -0.05, 0))[0])
		PropKit.scratches(f, rng, 0, 0, 0.5, 0.3, 4, 0.004, Color(0.4, 0.36, 0.32))
		PropKit.blotch(f, "rust", rng.randf_range(-0.2, 0.2), rng.randf_range(-0.1, 0.1), 0.1, rng, K.RUST.lightened(0.1), 0.004)
		f.pop()
	k.rod("rust", crown, apex + Vector3(0, 0.02, 0), 0.04, 8, true, 0.03)
	k.pop_tint()
	k.push_tint(iron.darkened(0.1))
	k.push(Transform3D(Basis(Vector3.UP, 0.3), apex + Vector3(0, 0.09, 0)))
	k.lathe("rust", [Vector2(0.06, -0.012), Vector2(0.07, 0.0), Vector2(0.06, 0.012)], 12, true)
	k.pop()
	k.pop_tint()
	# arms: base corner -> outer point -> hook end (the original's lines), as curved tapering tubes + flukes
	var arms := [[1, 4, 7], [2, 5, 8], [3, 6, 9]]
	for arm in arms:
		var a := K.vtx(m, int(arm[0]))
		var b := K.vtx(m, int(arm[1]))
		var c := K.vtx(m, int(arm[2]))
		var pts2 := []
		var rad := []
		for i in 9:
			var t := i / 8.0
			var p := a.lerp(b, t).lerp(b.lerp(c, t), t)   # quadratic curve through the bend
			pts2.append(p)
			rad.append(lerpf(0.035, 0.02, t))
		k.push_tint(iron)
		k.tube("rust", pts2, rad, 8, true)
		k.pop_tint()
		# spade fluke at the hook end, facing inwards
		var dirv := (c - b).normalized()
		var side := dirv.cross(Vector3.UP).normalized()
		k.push_tint(iron.lerp(Color(0.3, 0.25, 0.18), 0.4))
		var tip := c
		var q0 := tip - dirv * 0.16 + side * 0.07
		var q1 := tip - dirv * 0.16 - side * 0.07
		K.face(k, "rust", [tip, q0, q1], tip + Vector3(0, 0.05, 0) + (crown - tip).normalized() * 0.02, true)
		k.pop_tint()
		f.push(PropKit.plane_xf(Vector3(c.x, 0.004, c.z), Vector3.RIGHT, Vector3.UP))
		PropKit.blotch(f, "matte", 0, 0, 0.09, rng, Color(0.25, 0.2, 0.14), 0.0)
		f.pop()
	# rope from the eye, a loose coil on the ground
	var rope := []
	var rr := []
	for i in 22:
		var t2 := i / 21.0
		var ang := t2 * TAU * 2.2
		if t2 < 0.3:
			rope.append(apex.lerp(Vector3(0.05, 0.05, -0.25), t2 / 0.3) + Vector3(0, 0.09, 0) * (1.0 - t2 / 0.3))
		else:
			rope.append(Vector3(0.05 + cos(ang) * 0.12, 0.02, -0.38 + sin(ang) * 0.12))
		rr.append(0.012)
	k.push_tint(Color(0.5, 0.43, 0.3))
	k.tube("cloth", rope, rr, 5, true)
	k.pop_tint()
	return {"fine": f, "fine_end": 25.0, "visibility_end": 100.0}


# =====================================================================================================
# BOMBE: the bomb (item, floating 0.3 m up): a square base plate, four red petals splayed out of it and a red
# crown under a whip antenna. Remake: an improvised device: armoured red petal plates bolted round a dark steel
# core canister, a purple base plate, a crown cap with wire bundles, a timer display, a blinking arming light on
# the antenna, warning stencils, scorched and scratched paint.
static func bombe(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var m := K.model("BOMBE")
	k.key_map = {"paint": "grime_paint", "steel": "grime_steel"}
	k.grade = 0.12
	var f := _fine(k)
	var u := Model3D.unit_scale
	var red := K.tone(1, 1, 0.3, Color(0.6, 0.12, 0.08), 0.25)
	var core_c := Vector3(0, 8 * u, 0)
	# core canister inside the petals
	k.push_tint(Color(0.2, 0.2, 0.21))
	k.cyl("steel", Vector3(0, 5 * u, 0), 0.16, 0.16, 6 * u, 10)
	k.pop_tint()
	for fi in m.faces.size():
		var pts := K.face_pts(m, fi)
		if pts.size() < 3:
			continue
		var col := m.face_colors[fi]
		var tint := red if col == 1 else K.tone(1, col, 0.3)
		k.push_tint(tint)
		var c := K.centroid(pts)
		var n := K.normal(pts)
		if n.dot(c - core_c) < 0.0:
			n = -n
		var thick := []
		for p in pts:
			thick.append(p)
		K.face(k, "paint", pts, c - n, true)
		K.trims(k, "paint", pts, c - n * 0.2, 0.018, tint.darkened(0.25), false)
		k.pop_tint()
		f.push(K.up_xf(c + n * 0.012, n) if absf(n.y) < 0.9 else PropKit.plane_xf(c + n * 0.012, Vector3.RIGHT, n))
		PropKit.scratches(f, rng, 0, 0, 0.12, 0.08, 3, 0.0)
		if fi == 1:
			PropKit.screen(f, "screen_worn_amber", 0.0, 0.0, 0.08, 0.04, 0.0)
		elif fi == 3:
			PropKit.warning(f, 0.0, 0.0, 0.07, 0.0)
		f.pop()
	# wire bundles from the crown into the core, the antenna with a blinking light
	for i in 3:
		var a := Vector3(cos(i * 2.1) * 0.06, 10.5 * u, sin(i * 2.1) * 0.06)
		var b := Vector3(cos(i * 2.1 + 0.6) * 0.17, 7.0 * u, sin(i * 2.1 + 0.6) * 0.17)
		PropKit.cable(f, a, b, 0.006, 0.02, [Color(0.6, 0.1, 0.1), Color(0.1, 0.3, 0.6), Color(0.7, 0.6, 0.1)][i])
	var ant0 := K.vtx(m, 22)
	var ant1 := K.vtx(m, 21)
	k.push_tint(Color(0.2, 0.2, 0.2))
	k.rod("steel", ant0, ant1, 0.006, 5, true, 0.003)
	k.cyl("steel", ant0 - Vector3(0, 0.02, 0), 0.02, 0.02, 0.03, 8)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.15, 0.08))
	k.sphere("glow_blink", ant1, Vector3.ONE * 0.014, 3, 6)
	k.pop_tint()
	return {"fine": f, "fine_end": 25.0, "visibility_end": 100.0}
