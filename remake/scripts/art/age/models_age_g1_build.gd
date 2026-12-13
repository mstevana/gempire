extends RefCounted
## AGE art pass, group 1: buildings and structures (BARRAGE, ADMINI, BAR, CASINO, BUNKER, BLINDAG, BETON00, BETON01,
## CASE01, CASE02, ANTENN, 4X4, BORNE, BALANCE). Built on the original faces (`AgeG1Kit.shell`): same origin, axes,
## scale and footprint; the root keeps the original model (collision, F2 classic look). "Gritty and dirty":
## weathered concrete and paint, rust / water / soot runs, dirt rising from the ground, patched panels, cables,
## failing lamps, muted colours. Small parts in a Fine mesh (no shadow, short range).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const K := preload("res://scripts/art/age/age_g1_kit.gd")
const B := preload("res://scripts/art/age/age_g1_build.gd")

const MODELS := {
	"BARRAGE": "barrage",
	"ADMINI": "admini",
	"BAR": "bar",
	"CASINO": "casino",
	"BUNKER": "bunker",
	"BLINDAG": "blindag",
	"BETON00": "beton00",
	"BETON01": "beton01",
	"CASE01": "case01",
	"CASE02": "case02",
	"ANTENN": "antenn",
	"4X4": "hover4x4",
	"BORNE": "borne",
	"BALANCE": "balance",
}


## Dresses the original faces of `m`: `style_of.call(fi, colour, pts, inside)` returns {key, tint, panel ("" none),
## pitch, weather (opts for AgeG1Kit.weather; absent = none), both, skip}. Returns [{fi, pts, in, col, key, tint}].
static func _dress(k: MeshKit, f: MeshKit, rng: RandomNumberGenerator, m: Model3D, style_of: Callable) -> Array:
	var out := []
	for fi in m.faces.size():
		var pts := K.face_pts(m, fi)
		if pts.size() < 3:
			continue
		var ins := K.auto_in(m, pts)
		var st: Dictionary = style_of.call(fi, m.face_colors[fi], pts, ins)
		if st.get("skip", false):
			continue
		var key: String = st.get("key", "grime_paint")
		var tint: Color = st.get("tint", Color(0.5, 0.5, 0.5))
		k.push_tint(tint)
		K.face(k, key, pts, ins, st.get("both", false))
		k.pop_tint()
		if st.has("weather"):
			K.weather(k, rng, key, pts, ins, tint, st.weather)
		if String(st.get("panel", "")) != "":
			K.panelize(k, rng, key, pts, ins, tint, st.panel, f, float(st.get("pitch", 1.0)))
		out.append({"fi": fi, "pts": pts, "in": ins, "col": m.face_colors[fi], "key": key, "tint": tint})
	return out


## The face record of original face fi from `_dress`'s result (or {}).
static func _face(faces: Array, fi: int) -> Dictionary:
	for r in faces:
		if int(r.fi) == fi:
			return r
	return {}


## Pushes the plane frame of a dressed face (+Z out, +Y up the face) on k (and f if given); returns its 2D outline.
static func _on(k: MeshKit, rec: Dictionary, f: MeshKit = null) -> PackedVector2Array:
	var fr := K.frame(rec.pts, rec["in"])
	k.push(fr[0])
	if f:
		f.push(fr[0])
	return fr[1]


static func _off(k: MeshKit, f: MeshKit = null) -> void:
	k.pop()
	if f:
		f.pop()


static func _fine(k: MeshKit) -> MeshKit:
	var f := MeshKit.new()
	f.key_map = k.key_map
	f.grade = k.grade
	return f


# =====================================================================================================
# BARRAGE: road checkpoint (M1_00 x4, M2_00 x4): a concrete gatehouse 6.25 m square, 2.5 m high, battered flanks,
# a 3.1 m x 2.2 m passage along Z with steel portal fronts (the badge emblems the level places at both mouths say
# which badge opens it). Remake: cast concrete flanks with formwork seams, steel-plated portals with hazard jambs,
# a raised boom barrier folded against the left pillar, floodlights (one failing), a camera, a keypad, roof kit.
static func barrage(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := _fine(k)
	var m := K.model("BARRAGE")
	var P := 1
	var inside := Vector3(0, 1.0, 0)   # inside the solid flanks? the passage is hollow: use per-face inside points
	var conc := K.tone(P, 14, 0.55, K.CONCRETE, 0.55)
	var portal := K.tone(P, 8, 0.35, Color(0.32, 0.3, 0.33), 0.35)
	var roof := K.tone(P, 15, 0.5, K.CONCRETE, 0.5)
	var u := Model3D.unit_scale
	# faces, each with the inside point that orients it (flanks / portals face out, passage faces face the passage)
	for fi in m.faces.size():
		var pts := K.face_pts(m, fi)
		if pts.size() < 3:
			continue
		var c := K.centroid(pts)
		var col := m.face_colors[fi]
		var inner := absf(c.x) < 27 * u and c.y < 36 * u   # passage walls / ceiling
		var ins := Vector3(signf(c.x) * 38 * u, 1.0, 0) if inner else Vector3(0, 1.0, 0)
		if inner and absf(c.x) < 1 * u:
			ins = Vector3(0, 2.4, 0)   # ceiling: faces down
		var key := "grime_concrete"
		var tint := conc
		if col == 8 or col == 14:
			key = "grime_panel"
			tint = (portal if col == 8 else portal.lerp(K.tone(P, 14, 0.4), 0.35)).lerp(Color(0.34, 0.35, 0.36), 0.5)
		elif col == 15:
			tint = roof
		elif col == 11 or col == 13:
			tint = K.tone(P, col, 0.6, Color(0.66, 0.63, 0.58), 0.6)
		elif inner:
			tint = conc.darkened(0.2)
		k.push_tint(tint)
		K.face(k, key, pts, ins)
		k.pop_tint()
		var opts := {"runs": 4 if not inner else 2, "blotches": 3, "cracks": 2 if key == "grime_concrete" else 0,
			"scuffs": 5 if inner else 2, "spray": 2 if (col == 11 or col == 13) else 0,
			"run_col": K.RUST if key == "grime_panel" else K.WATER}
		if col == 15 or col == 10:
			opts = {"runs": 0, "blotches": 4, "dirt": 0.0}
		K.weather(k, rng, key, pts, ins, tint, opts)
		if not (col == 15 or col == 10):
			K.panelize(k, rng, key, pts, ins, tint, "plates" if key == "grime_panel" else "formwork", f)
	# portal steel frames: angle trims round both openings and along the roof edges
	for zs: float in [-1.0, 1.0]:
		var z := 50 * u * zs
		var pz := z + zs * 0.03
		var fr := [Vector3(-25 * u, 0, pz), Vector3(-25 * u, 35 * u, pz), Vector3(25 * u, 35 * u, pz), Vector3(25 * u, 0, pz)]
		k.push_tint(K.GUNMETAL)
		for i in 3:
			k.color.a = 1.0
			k.beam("grime_steel", fr[i], fr[i + 1], 0.12, 0.08, 0.02, Vector3(0, 0, zs))
		k.color.a = 0.0
		k.pop_tint()
		# hazard chevrons on both jambs and under the lintel
		for xs: float in [-1.0, 1.0]:
			var x := xs * 27.6 * u
			k.push(K.up_xf(Vector3(x, 0, z + zs * 0.004), Vector3(0, 0, zs)))
			K.vstripes(k, -0.11, 0.05, 0.22, 1.9, 0.002, 0.16)
			k.pop()
		k.push(K.up_xf(Vector3(0, 36.6 * u, z + zs * 0.004), Vector3(0, 0, zs)))
		PropKit.stripes(k, -1.4, -0.08, 2.8, 0.16, 0.002, K.HAZARD, Color(0.06, 0.06, 0.06), 0.16)
		k.pop()
		# stencilled checkpoint number + warning plate on the lintel (fine kit)
		f.push(K.up_xf(Vector3(0, 37.5 * u, z + zs * 0.01), Vector3(0, 0, zs)))
		PropKit.digits(f, "3%d" % (2 if zs < 0 else 9), 0.9, 0.05, 0.13, PropKit.STENCIL, 0.003)
		PropKit.warning(f, -0.9, 0.05, 0.16, 0.003)
		f.pop()
		# floodlights over the portal (the -Z one flickers, a +Z one is dead)
		for xs: float in [-1.0, 1.0]:
			var lp := Vector3(xs * 16 * u, 39.2 * u, z + zs * 0.02)
			k.push(K.up_xf(lp, Vector3(0, -0.5, zs).normalized()))
			K.lamp(k, 0, 0, 0, (1 if zs < 0 and xs > 0 else (2 if zs > 0 and xs < 0 else 0)), Color(1.0, 0.86, 0.62), 1.2)
			k.pop()
		# floor marks in the mouth: tyre-black, oil and a worn stop line
		k.push_tint(Color(0.05, 0.05, 0.05))
		k.quad("matte", Vector3(-1.4, 0.006, z - zs * 0.6), Vector3(1.4, 0.006, z - zs * 0.6), Vector3(1.4, 0.006, z - zs * 0.75), Vector3(-1.4, 0.006, z - zs * 0.75))
		k.pop_tint()
	# tyre tracks and oil through the passage (ground decals, inside the footprint)
	for xs: float in [-0.55, 0.55]:
		K.tracks(k, rng, Vector3(xs, 0, 3.0), Vector3(xs, 0, -3.0), 0.3)
	for i in 4:
		k.push(PropKit.plane_xf(Vector3(rng.randf_range(-0.9, 0.9), 0.008, rng.randf_range(-2.6, 2.6)), Vector3.RIGHT, Vector3.UP))
		PropKit.blotch(k, "matte", 0, 0, rng.randf_range(0.15, 0.4), rng, K.OIL, 0.0)
		k.pop()
	# boom barrier, raised, folded against the left pillar's -Z face (red / white, counterweight, hinge drum)
	var hz := -50 * u - 0.14
	var hinge := Vector3(-33 * u, 0.95, hz)
	k.push_tint(K.GUNMETAL)
	k.box("grime_steel", Vector3(-33 * u, 0.5, hz + 0.06), Vector3(0.36, 1.0, 0.14), 0.02)   # wall bracket post
	k.cyl("grime_steel", hinge + Vector3(0, -0.1, -0.08), 0.13, 0.13, 0.2, 12)
	k.pop_tint()
	var tip := hinge + Vector3(-0.35, 2.6, 0)   # leaning outwards over the flank
	var dir := (tip - hinge).normalized()
	for i in 8:
		var a := hinge + dir * (0.15 + 0.32 * i)
		var b2 := hinge + dir * (0.15 + 0.32 * (i + 1))
		k.push_tint(Color(0.8, 0.08, 0.05) if i % 2 == 0 else Color(0.95, 0.93, 0.86))
		k.color.a = 1.0
		k.beam("paint", a, b2, 0.09, 0.07, 0.015, Vector3(0, 0, 1))
		k.pop_tint()
	k.color.a = 0.0
	k.push_tint(Color(0.2, 0.2, 0.2))
	k.box("grime_steel", hinge - dir * 0.3 + Vector3(0, 0, -0.04), Vector3(0.22, 0.3, 0.14), 0.02)   # counterweight
	k.pop_tint()
	PropKit.cable(f, hinge + Vector3(0.1, -0.2, 0.02), Vector3(-25 * u - 0.1, 0.25, hz + 0.1), 0.012, 0.15)
	# keypad / badge reader on the left jamb inside the -Z mouth, with conduit
	var kz := -50 * u + 0.35
	f.push(PropKit.plane_xf(Vector3(-25 * u + 0.004, 0.0, kz), Vector3(0, 0, -1), Vector3(1, 0, 0)))
	f.push_tint(K.GUNMETAL)
	f.box("grimy", Vector3(0, 1.25, 0.04), Vector3(0.22, 0.32, 0.08), 0.01)
	f.pop_tint()
	PropKit.keypad(f, 0, 1.2, 3, 3, 0.045, rng, 0.08)
	PropKit.led(f, 0.06, 1.36, Color(1.0, 0.2, 0.1), 0.014, 0.08, "glow_blink")
	f.push_tint(Color(0.3, 0.31, 0.29))
	f.rod("grime_steel", Vector3(0, 1.08, 0.03), Vector3(0, 0.0, 0.03), 0.018, 6)
	f.pop_tint()
	f.pop()
	# security camera on a bracket at the roof's -Z left corner
	var cam := Vector3(-30 * u + 0.25, 40 * u + 0.05, -50 * u + 0.3)
	k.push_tint(K.GUNMETAL)
	k.rod("grime_steel", cam, cam + Vector3(0, 0.45, 0), 0.03, 6)
	k.box("grimy", cam + Vector3(0, 0.5, -0.12), Vector3(0.14, 0.12, 0.3), 0.02)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.15, 0.1))
	k.sphere("glow_blink", cam + Vector3(0.05, 0.53, -0.27), Vector3.ONE * 0.012, 3, 6)
	k.pop_tint()
	k.sphere("grimy_glass", cam + Vector3(0, 0.5, -0.275), Vector3(0.04, 0.04, 0.02), 3, 8)
	# roof: parapet kerb, vent stacks, an aerial, sand in the corners, a cable run to the camera
	var ry := 40 * u
	k.push_tint(conc.darkened(0.1))
	for zs: float in [-1.0, 1.0]:
		k.box("grime_concrete", Vector3(0, ry + 0.09, zs * (50 * u - 0.1)), Vector3(60 * u, 0.18, 0.2), 0.03)
	k.pop_tint()
	ArchKit.vent_stack(k, Vector3(0.9, ry, 1.2), 0.12, 0.55)
	ArchKit.vent_stack(k, Vector3(1.1, ry, -1.6), 0.09, 0.4)
	Parts.antenna(k, Vector3(-1.4, ry, 2.2), 1.6)
	Parts.hvac(k, Vector3(-0.6, ry + 0.3, 0.6), Vector3(0.9, 0.6, 0.7), Color(0.45, 0.46, 0.44))
	ArchKit.cable(f, Vector3(-0.4, ry + 0.45, 0.25), cam + Vector3(0.05, 0.1, 0.05), 0.15)
	k.push_tint(ArchKit.GROUND.darkened(0.25))
	for c2: Vector3 in [Vector3(-1.6, ry, -2.9), Vector3(1.5, ry, 2.8)]:
		k.push(PropKit.plane_xf(c2 + Vector3(0, 0.005, 0), Vector3.RIGHT, Vector3.UP))
		PropKit.blotch(k, "matte", 0, 0, 0.5, rng, K.DIRT, 0.0)
		k.pop()
	k.pop_tint()
	# bolt rows on the portal plates (fine)
	for zs: float in [-1.0, 1.0]:
		var z2 := zs * (50 * u + 0.012)
		for xs: float in [-1.0, 1.0]:
			PropKit.bolt_row(f, Vector3(xs * 38 * u, 0.25, z2), Vector3(xs * 38 * u, 2.0, z2), 6)
	# sandbag walls along the outer feet of both flanks, a drain pipe down the +X flank, a notice plate
	K.sandbags(k, rng, Vector3(-3.25, 0, -2.4), Vector3(-3.25, 0, 0.4), 2)
	K.sandbags(k, rng, Vector3(3.25, 0, 2.6), Vector3(3.25, 0, 0.9), 3)
	K.downpipe(k, Vector3(30 * u + 0.12, 40 * u - 0.02, 2.2), Vector3(50 * u - 0.05, 0.0, 2.2), Vector3(1, 0, 0))
	var side_n := Vector3(40, 20, 0).normalized()
	f.push(K.up_xf(Vector3(40 * u, 1.1, -1.0) + side_n * 0.02, side_n))
	f.push_tint(Color(0.55, 0.52, 0.42))
	f.box("grimy", Vector3(0, 0, 0.01), Vector3(0.5, 0.35, 0.02), 0.005)
	f.pop_tint()
	PropKit.warning(f, -0.12, 0.0, 0.18, 0.022)
	PropKit.digits(f, "08", 0.12, 0.0, 0.12, Color(0.1, 0.1, 0.1), 0.022)
	f.pop()
	# rubble / sand at the flanks' feet
	ArchKit.debris(f, rng, Vector3(-3.4, 0, -2.0), 0.6, 6)
	ArchKit.debris(f, rng, Vector3(3.4, 0, 1.6), 0.6, 5)
	var lights := [K.omni(Vector3(16 * u, 2.2, -50 * u - 0.6), Color(1.0, 0.82, 0.6), 0.5, 5.5),
		K.omni(Vector3(16 * u, 2.2, 50 * u + 0.6), Color(1.0, 0.82, 0.6), 0.5, 5.5)]
	return {"fine": f, "visibility_end": 300.0, "extras": lights}


# =====================================================================================================
# ADMINI: the city's administration block (M1_00, 12.5 x 9.4 m, 3.75 m): battered concrete walls, a recessed
# entrance cut into the front whose roof planes fall into it like a funnel. Remake: brutalist cast concrete with
# lift joints, slit windows with bars, steel-clad roof funnel with solar arrays, a double door in the recess, a
# lit plaque, cameras, an aerial mast and dish, downpipes, cables, worn spray marks and the usual grime.
static func admini(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := _fine(k)
	var m := K.model("ADMINI")
	var P := 1
	var u := Model3D.unit_scale
	var conc := Color(0.6, 0.58, 0.54)
	var style := func(fi: int, col: int, pts: Array, ins: Vector3) -> Dictionary:
		var n := K.out_normal(pts, ins)
		if n.y > 0.35:   # roof funnel planes: standing-seam steel cladding
			var t := K.tone(P, col, 0.45, Color(0.36, 0.37, 0.38), 0.6)
			return {"key": "grime_panel", "tint": t, "panel": "plates", "pitch": 0.9,
				"weather": {"runs": 0, "blotches": 4, "dirt": 0.0, "blotch_cols": [K.RUST, K.DIRT, K.WATER]}}
		var inner := absf(K.centroid(pts).x) < 31 * u and K.centroid(pts).z > -51 * u and K.centroid(pts).y < 36 * u and K.centroid(pts).z < 1 * u
		var tc := K.tone(P, col, 0.62, conc, 0.62)
		if inner:
			tc = K.tone(P, col, 0.5, Color(0.55, 0.53, 0.49), 0.5).darkened(0.08)
		return {"key": "grime_concrete", "tint": tc, "panel": "formwork", "pitch": 1.1,
			"weather": {"runs": 6, "blotches": 3, "cracks": 3, "spray": (2 if not inner else 1), "scuffs": 3}}
	var faces := _dress(k, f, rng, m, style)
	# --- recess back wall (face 8: z = 0, x +-25, y 0..35): double door + lamp, intercom, plaque
	var back := _face(faces, 8)
	if not back.is_empty():
		var poly := _on(k, back, f)
		var yb := K.ybounds(poly)
		k.push(Transform3D(Basis.IDENTITY, Vector3(0, yb.x, 0)))
		K.door(k, rng, 0.0, 1.5, 1.85, Color(0.32, 0.36, 0.38), 2, 1)
		k.pop()
		f.push(Transform3D(Basis.IDENTITY, Vector3(0, yb.x, 0)))
		ArchKit.keypad(f, 1.02, 1.25, 0.0)
		PropKit.warning(f, -1.05, 1.5, 0.16, 0.004)
		f.pop()
		_off(k, f)
	# --- recess side walls: notice boards (blank sheets), a bench, a camera
	for fi: int in [7, 10]:
		var rec := _face(faces, fi)
		if rec.is_empty():
			continue
		var poly2 := _on(k, rec, f)
		var yb2 := K.ybounds(poly2)
		var y0 := yb2.x
		k.push_tint(Color(0.34, 0.27, 0.18))
		k.box("grimy", Vector3(0, y0 + 1.35, 0.03), Vector3(1.1, 0.7, 0.04), 0.01)
		k.pop_tint()
		for i in 5:
			f.push_tint(Color(0.82, 0.8, 0.7).lerp(Color(0.7, 0.62, 0.42), rng.randf()))
			var px := rng.randf_range(-0.42, 0.42)
			var py := y0 + 1.35 + rng.randf_range(-0.2, 0.2)
			f.push(Transform3D(Basis(Vector3(0, 0, 1), rng.randf_range(-0.15, 0.15)), Vector3(px, py, 0.055 + i * 0.002)))
			f.quad("matte", Vector3(-0.1, -0.13, 0), Vector3(0.1, -0.13, 0), Vector3(0.1, 0.13, 0), Vector3(-0.1, 0.13, 0), -1.0, false)
			f.pop()
			f.pop_tint()
		k.push_tint(Color(0.3, 0.3, 0.29))
		k.box("grime_steel", Vector3(0.0, y0 + 0.42, 0.25), Vector3(1.4, 0.06, 0.38), 0.01)
		for xs: float in [-0.6, 0.6]:
			k.box("grime_steel", Vector3(xs, y0 + 0.2, 0.25), Vector3(0.05, 0.4, 0.34), 0.008)
		k.pop_tint()
		_off(k, f)
	# --- outer walls: slit windows with bars on the vertical fronts and the battered flanks
	for rec in faces:
		var n := K.out_normal(rec.pts, rec["in"])
		if n.y > 0.35 or rec.fi in [7, 8, 10]:
			continue
		var poly3 := _on(k, rec, f)
		var yb3 := K.ybounds(poly3)
		var lo := 1e9
		var hi := -1e9
		for p in poly3:
			lo = minf(lo, p.x)
			hi = maxf(hi, p.x)
		var wy := yb3.x + 1.55
		var x := lo + 0.9
		var placed := 0
		while x < hi - 0.9:
			if K.fits(poly3, x - 0.55, wy - 0.4, x + 0.55, wy + 0.4):
				K.window(k, x, wy, 0.8, 0.42, Color(0.22, 0.23, 0.24), 1, true, rng.randf() < 0.6)
				placed += 1
				x += 2.1
			else:
				x += 0.4
		_off(k, f)
	# --- downpipes at the front corners, cable bundle and a junction box on the left front
	for xs: float in [-1.0, 1.0]:
		K.downpipe(k, Vector3(xs * 68 * u, 58 * u, -50 * u - 0.07), Vector3(xs * 68 * u, 0.0, -50 * u - 0.07), Vector3(0, 0, -1))
	f.push(K.up_xf(Vector3(-80 * u, 0, -50 * u - 0.01), Vector3(0, 0, -1)))
	Parts.junction_box(f, 0.0, 1.2)
	ArchKit.cable_bundle(f, rng, Vector3(0.1, 1.45, 0.12), Vector3(1.6, 2.3, 0.08), 3, 0.18)
	f.pop()
	# --- plaque over the recess on the right front (lit strip, an emblem: no text)
	f.push(K.up_xf(Vector3(48 * u, 1.9, -50 * u - 0.012), Vector3(0, 0, -1)))
	f.push_tint(Color(0.42, 0.4, 0.34))
	f.box("grimy", Vector3(0, 0, 0.015), Vector3(0.9, 0.45, 0.03), 0.006)
	f.pop_tint()
	f.push_tint(Color(0.85, 0.75, 0.45))
	f.box("glow_soft", Vector3(0, -0.15, 0.033), Vector3(0.7, 0.04, 0.006))
	f.pop_tint()
	f.push_tint(Color(0.3, 0.12, 0.1))
	PropKit.ring(f, "grimy", 0.0, 0.05, 0.08, 0.13, 0.034)
	f.pop_tint()
	f.pop()
	# --- cameras at the recess mouth corners
	for xs: float in [-1.0, 1.0]:
		var cp := Vector3(xs * 33 * u, 33 * u, -50 * u - 0.05)
		k.push_tint(K.GUNMETAL)
		k.box("grime_steel", cp + Vector3(0, 0, -0.08), Vector3(0.06, 0.06, 0.18), 0.01)
		k.box("grimy", cp + Vector3(-xs * 0.05, -0.06, -0.22), Vector3(0.12, 0.1, 0.26), 0.02)
		k.pop_tint()
		k.sphere("grimy_glass", cp + Vector3(-xs * 0.08, -0.06, -0.36), Vector3(0.035, 0.035, 0.02), 3, 8)
	# --- roof: solar arrays on the side funnel planes, aerial mast + dish at the back corner, a flagpole stub
	for fi: int in [5, 9]:
		var rec2 := _face(faces, fi)
		if rec2.is_empty():
			continue
		var poly4 := _on(k, rec2)
		var c4 := Vector2.ZERO
		for p in poly4:
			c4 += p
		c4 /= poly4.size()
		for i in 3:
			var py := c4.y + (i - 1) * 0.75
			var sp := K.span_at(poly4, py)
			if sp.y - sp.x < 1.6:
				continue
			var sw := minf(2.4, sp.y - sp.x - 0.8)
			k.push_tint(Color(0.05, 0.07, 0.12))
			k.box("grime_panel", Vector3((sp.x + sp.y) * 0.5, py, 0.08), Vector3(sw, 0.6, 0.03), 0.004)
			k.pop_tint()
			k.push_tint(Color(0.4, 0.42, 0.44))
			for j in range(1, int(sw / 0.3)):
				k.box("grime_steel", Vector3((sp.x + sp.y) * 0.5 - sw * 0.5 + j * 0.3, py, 0.097), Vector3(0.012, 0.58, 0.004))
			k.box("grime_steel", Vector3((sp.x + sp.y) * 0.5, py, 0.097), Vector3(sw, 0.012, 0.004))
			k.pop_tint()
			k.push_tint(Color(0.55, 0.56, 0.55))
			k.box("grime_steel", Vector3((sp.x + sp.y) * 0.5, py, 0.04), Vector3(minf(2.5, sp.y - sp.x - 0.7), 0.66, 0.05), 0.006)
			k.pop_tint()
		_off(k)
	var mast := Vector3(66 * u, 60 * u, 17 * u)
	Parts.antenna(k, mast, 2.4)
	k.push_tint(Color(0.6, 0.6, 0.58))
	k.push(Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, -0.9), mast + Vector3(-0.9, 0.5, 0.0)))
	k.lathe("grime_paint", [Vector2(0.0, 0.0), Vector2(0.35, 0.06), Vector2(0.55, 0.18)], 16, true)
	k.rod("grime_steel", Vector3.ZERO, Vector3(0, 0.45, 0), 0.015, 5)
	k.pop()
	k.rod("grime_steel", mast + Vector3(-0.9, 0.0, 0.0), mast + Vector3(-0.9, 0.5, 0.0), 0.035, 6)
	k.pop_tint()
	ArchKit.cable(f, mast + Vector3(0, 0.4, 0), Vector3(68 * u, 58 * u, -50 * u - 0.07), 0.6)
	# --- ground: debris and dirt along the battered feet
	ArchKit.debris(f, rng, Vector3(-6.0, 0, 2.0), 0.7, 6)
	ArchKit.debris(f, rng, Vector3(5.8, 0, -1.5), 0.6, 5)
	var lights := [K.omni(Vector3(0, 2.0, -0.9), Color(1.0, 0.78, 0.5), 0.7, 4.5)]
	return {"fine": f, "visibility_end": 400.0, "extras": lights}


## A row of small lamp bulbs along a -> b (chaser lights): lit / flickering / dead at random, sockets in steel.
static func _bulbs(k: MeshKit, rng: RandomNumberGenerator, a: Vector3, b: Vector3, step: float, col: Color, r := 0.035) -> void:
	var n := maxi(1, int(a.distance_to(b) / step))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		k.push_tint(K.GUNMETAL)
		k.cyl("grime_steel", p - Vector3(0, r * 0.9, 0), r * 0.7, r * 0.7, r * 0.6, 6)
		k.pop_tint()
		var roll := rng.randf()
		if roll < 0.12:
			k.push_tint(Color(0.2, 0.19, 0.17))
			k.sphere("grimy_glass", p, Vector3.ONE * r, 3, 6)
		else:
			k.push_tint(col)
			k.sphere("glow_flicker" if roll < 0.3 else "glow", p, Vector3.ONE * r, 3, 6)
		k.pop_tint()


## A neon tube along a 2D polyline in the current plane frame (z out), with stand-off clips.
static func _neon(k: MeshKit, pts2: Array, z: float, col: Color, key := "glow", r := 0.022) -> void:
	var pts := []
	var radii := []
	for p in pts2:
		pts.append(Vector3(p.x, p.y, z))
		radii.append(r)
	k.push_tint(col)
	k.tube(key, pts, radii, 6, true)
	k.pop_tint()
	k.push_tint(K.GUNMETAL)
	for p in pts2:
		k.box("grime_steel", Vector3(p.x, p.y, z * 0.5), Vector3(0.02, 0.02, z), 0.0)
	k.pop_tint()


## A round porthole in the current plane frame at (x, y), radius r: steel ring, lit or dark glass.
static func _porthole(k: MeshKit, x: float, y: float, r: float, lit: bool) -> void:
	k.push_tint(K.GUNMETAL)
	PropKit.ring(k, "grime_steel", x, y, r, r * 1.35, 0.03, 14)
	k.pop_tint()
	k.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, y, 0.02)))
	k.push_tint(Color(0.9, 0.68, 0.42) if lit else Color(0.1, 0.09, 0.08))
	k.disc("glow_soft" if lit else "grimy_glass", Vector3.ZERO, r, 12, true)
	k.pop_tint()
	k.pop()


# =====================================================================================================
# BAR: the cantina (M1_00, and the M3_00 band): a 4.5 m block whose upper storey flares out to 9 m like a
# mushroom, a band at 3.9 .. 4.3 m, a tapering top to 7.75 m. Remake: rendered block (door with a neon frame,
# barred windows, torn posters, crates, bins), ribbed flare underside with downlights, the band as a neon sign
# ring (pink / cyan tubes, dead and flickering segments), panelled upper slopes with portholes, a roof cap with
# fans and a dish. The original's internal diagonal planes (seen only through the painter's order) are not drawn.
static func bar(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := _fine(k)
	var m := K.model("BAR")
	var P := 1
	var u := Model3D.unit_scale
	var style := func(fi: int, col: int, pts: Array, ins: Vector3) -> Dictionary:
		if fi >= 16:
			return {"skip": true}
		var c := K.centroid(pts)
		var n := K.out_normal(pts, ins)
		if c.y < 32 * u:
			return {"key": "grime_stucco", "tint": K.tone(P, col, 0.45, Color(0.62, 0.5, 0.4), 0.35), "panel": "blocks", "pitch": 1.0,
				"weather": {"runs": 4, "blotches": 3, "cracks": 2, "spray": 2, "scuffs": 3}}
		if col == 208:
			return {"key": "grime_panel", "tint": Color(0.3, 0.07, 0.06), "weather": {"runs": 0, "blotches": 2, "dirt": 0.0}}
		if n.y < -0.2:
			return {"key": "grime_panel", "tint": K.tone(P, col, 0.5, Color(0.36, 0.33, 0.36), 0.5), "panel": "plates", "pitch": 1.2,
				"weather": {"runs": 0, "blotches": 3, "dirt": 0.0, "blotch_cols": [K.SOOT, K.WATER]}}
		return {"key": "grime_panel", "tint": K.tone(P, col, 0.5, Color(0.42, 0.36, 0.42), 0.45), "panel": "plates", "pitch": 1.0,
			"weather": {"runs": 6, "blotches": 3, "dirt": 0.0, "run_col": K.RUST}}
	var faces := _dress(k, f, rng, m, style)
	# roof cap over the open top (the original never shows it): slab, fans, dish, aerial
	var top := 124 * u
	k.push_tint(Color(0.38, 0.36, 0.36))
	k.box("grime_concrete", Vector3(0, top + 0.06, 0), Vector3(88 * u + 0.1, 0.12, 88 * u + 0.1), 0.03)
	k.pop_tint()
	Parts.hvac(k, Vector3(-1.2, top + 0.12, 0.8), Vector3(1.0, 0.55, 0.8), Color(0.42, 0.42, 0.4))
	Parts.hvac(k, Vector3(1.0, top + 0.12, 1.2), Vector3(0.8, 0.5, 0.7), Color(0.4, 0.38, 0.36))
	ArchKit.vent_stack(k, Vector3(1.4, top + 0.12, -1.3), 0.12, 0.7)
	Parts.antenna(k, Vector3(-2.0, top + 0.12, -2.0), 2.0)
	k.push_tint(Color(0.58, 0.58, 0.56))
	k.push(Transform3D(Basis(Vector3.UP, 2.4) * Basis(Vector3.RIGHT, -1.0), Vector3(0.3, top + 0.7, -1.4)))
	k.lathe("grime_paint", [Vector2(0.0, 0.0), Vector2(0.45, 0.08), Vector2(0.7, 0.22)], 18, true)
	k.rod("grime_steel", Vector3.ZERO, Vector3(0, 0.55, 0), 0.015, 5)
	k.pop()
	k.rod("grime_steel", Vector3(0.3, top + 0.1, -1.4), Vector3(0.3, top + 0.7, -1.4), 0.04, 6)
	k.pop_tint()
	# the band: neon tubes (pink and cyan) along each of its vertical faces, some dead or flickering
	for rec in faces:
		if int(rec.col) != 208:
			continue
		var n2 := K.out_normal(rec.pts, rec["in"])
		if absf(n2.y) > 0.5:
			continue
		var poly := _on(k, rec)
		var yb := K.ybounds(poly)
		var sp := K.span_at(poly, (yb.x + yb.y) * 0.5)
		var x := sp.x + 0.25
		var seg := 0
		while x < sp.y - 0.6:
			var w := rng.randf_range(0.5, 1.1)
			var col2 := Color(1.0, 0.25, 0.6) if seg % 3 != 2 else Color(0.25, 0.85, 1.0)
			var roll := rng.randf()
			var ym := (yb.x + yb.y) * 0.5
			var shape := [Vector2(x, ym)]
			if seg % 2 == 0:
				shape = [Vector2(x, ym - 0.12), Vector2(x + w * 0.3, ym + 0.12), Vector2(x + w * 0.6, ym - 0.12), Vector2(x + w, ym + 0.12)]
			else:
				shape = [Vector2(x, ym), Vector2(x + w, ym)]
			if roll < 0.15:
				_neon(k, shape, 0.06, Color(0.22, 0.2, 0.22), "grimy_glass", 0.018)
			else:
				_neon(k, shape, 0.06, col2, "glow_flicker" if roll < 0.3 else "glow", 0.02)
			x += w + 0.25
			seg += 1
		_off(k)
	# base block: front door (-Z), barred windows, posters
	var front := Vector3(0, 0, -36 * u - 0.005)
	k.push(K.up_xf(front, Vector3(0, 0, -1)))
	f.push(K.up_xf(front, Vector3(0, 0, -1)))
	K.door(k, rng, 0.0, 1.1, 1.75, Color(0.36, 0.2, 0.16), 1, 0)
	_neon(k, [Vector2(-0.7, 0.05), Vector2(-0.7, 1.95), Vector2(0.7, 1.95), Vector2(0.7, 0.05)], 0.07, Color(1.0, 0.3, 0.55), "glow_flicker", 0.018)
	for xs: float in [-1.5, 1.5]:
		K.window(k, xs, 1.25, 0.7, 0.5, Color(0.2, 0.18, 0.18), 1, true, true)
	var pcols := [Color(0.75, 0.3, 0.2), Color(0.25, 0.45, 0.6), Color(0.8, 0.7, 0.35), Color(0.55, 0.55, 0.5)]
	var pxs := [-1.85, -1.0, 1.0, 1.8]
	for i in 4:
		f.push_tint((pcols[i] as Color).lerp(Color(0.5, 0.48, 0.44), 0.4))
		f.push(Transform3D(Basis(Vector3(0, 0, 1), rng.randf_range(-0.08, 0.08)), Vector3(float(pxs[i]), 0.55 + rng.randf() * 0.2, 0.012 + i * 0.002)))
		f.quad("matte", Vector3(-0.17, -0.24, 0), Vector3(0.17, -0.24, 0), Vector3(0.17, 0.2, 0), Vector3(0.05, 0.24, 0), -1.0, false)
		f.pop()
		f.pop_tint()
	f.pop()
	k.pop()
	# back door (+Z), crates on the +X side, bins and bags on the -X side
	k.push(K.up_xf(Vector3(0.6, 0, 36 * u + 0.005), Vector3(0, 0, 1)))
	K.door(k, rng, 0.0, 0.9, 1.7, Color(0.3, 0.32, 0.3), 1, 2)
	k.pop()
	for i in 3:
		ArchKit.crate(k, rng, Vector3(36 * u + 0.35, 0, -1.2 + i * 0.7), Vector3(0.6, 0.5 + 0.1 * (i % 2), 0.6), rng.randf_range(-0.2, 0.2))
	ArchKit.crate(k, rng, Vector3(36 * u + 0.35, 0.55, -0.85), Vector3(0.5, 0.4, 0.5), 0.3)
	for i in 2:
		var bp := Vector3(-36 * u - 0.35, 0, 1.0 + i * 0.75)
		k.push_tint(Color(0.22, 0.3, 0.24).lerp(Color(0.3, 0.25, 0.2), float(i)))
		k.cyl("grime_steel", bp, 0.3, 0.3, 0.9, 14)
		k.pop_tint()
		k.push_tint(Color(0.1, 0.1, 0.1))
		k.cyl("rubber", bp + Vector3(0, 0.9, 0), 0.32, 0.31, 0.05, 14)
		k.pop_tint()
	for i in 4:
		k.push_tint(Color(0.07, 0.07, 0.08))
		k.sphere("rubber", Vector3(-36 * u - 0.3 + rng.randf_range(-0.2, 0.2), 0.18, -0.5 - i * 0.45), Vector3(0.28, 0.22, 0.25), 4, 7)
		k.pop_tint()
	# flare underside: radial ribs and downlights (two dead)
	var uy := 31 * u
	for a in 8:
		var ang := a * TAU / 8 + TAU / 16
		var dirv := Vector3(cos(ang), 0, sin(ang))
		var s := 36 * u / maxf(absf(dirv.x), absf(dirv.z)) * 0.98
		var p0 := Vector3(dirv.x * s, uy, dirv.z * s)
		var p1 := Vector3(p0.x * 1.9, 61 * u, p0.z * 1.9)
		k.push_tint(K.GUNMETAL)
		k.color.a = 1.0
		k.beam("grime_steel", p0 + Vector3(0, -0.04, 0), p1 + Vector3(0, -0.04, 0), 0.08, 0.1, 0.02)
		k.color.a = 0.0
		k.pop_tint()
	for xs: float in [-1.0, 1.0]:
		for zs: float in [-1.0, 1.0]:
			var lp := Vector3(xs * 52 * u, 41 * u - 0.12, zs * 52 * u)
			k.push_tint(Color(1.0, 0.85, 0.6) if xs * zs > 0 else Color(0.25, 0.24, 0.22))
			k.sphere("glow" if xs * zs > 0 else "grimy_glass", lp, Vector3(0.09, 0.04, 0.09), 3, 8)
			k.pop_tint()
	# upper slopes: a ring of portholes
	for rec in faces:
		var c2 := K.centroid(rec.pts)
		var n3 := K.out_normal(rec.pts, rec["in"])
		if c2.y < 70 * u or n3.y < 0.0 or int(rec.col) == 208:
			continue
		var poly2 := _on(k, rec, f)
		var yb2 := K.ybounds(poly2)
		var yy := yb2.x + (yb2.y - yb2.x) * 0.38
		var sp2 := K.span_at(poly2, yy)
		for i in 4:
			var x2 := lerpf(sp2.x + 0.8, sp2.y - 0.8, (i + 0.5) / 4.0)
			_porthole(k, x2, yy, 0.17, rng.randf() < 0.6)
			ArchKit.streak(k, rng, rec.key, rec.tint, K.RUST, x2, yy - 0.25, 0.7, 0.12, 0.024, 0.7)
		_off(k, f)
	var lights := [K.omni(Vector3(0, 2.1, -36 * u - 0.6), Color(1.0, 0.35, 0.6), 0.8, 4.0),
		K.omni(Vector3(0, 2.4, 0), Color(1.0, 0.82, 0.6), 0.35, 6.0)]
	return {"fine": f, "visibility_end": 450.0, "extras": lights}


## A thick slab built on a planar polygon (both faces offset +-t/2 along its normal, side walls, bevel trims).
static func _slab(k: MeshKit, key: String, pts: Array, t: float, trim := Color(-1, 0, 0)) -> void:
	var n := K.normal(pts)
	var a := []
	var b := []
	for p in pts:
		a.append(p + n * t * 0.5)
		b.append(p - n * t * 0.5)
	var c := K.centroid(pts)
	K.face(k, key, a, c - n, false)
	K.face(k, key, b, c + n, false)
	for i in pts.size():
		var j := (i + 1) % pts.size()
		var q := [a[i], a[j], b[j], b[i]]
		K.face(k, key, q, c, false)
	if trim.r >= 0.0:
		k.push_tint(trim)
		for i in pts.size():
			var j := (i + 1) % pts.size()
			k.color.a = 1.0
			k.beam(key, (a[i] + b[i]) * 0.5, (a[j] + b[j]) * 0.5, t * 1.15, t * 1.15, t * 0.3, n)
		k.color.a = 0.0
		k.pop_tint()


## Bullet / shrapnel pocks on the current plane frame: dark craters with a bright chipped rim.
static func _pocks(k: MeshKit, rng: RandomNumberGenerator, poly: PackedVector2Array, n: int, z: float, rim := Color(0.62, 0.6, 0.56)) -> void:
	for i in n:
		var p := K.inside_pt(poly, rng, 0.08)
		if p == Vector2.INF:
			continue
		var r := rng.randf_range(0.01, 0.025)
		k.push_tint(rim)
		PropKit.ring(k, "matte", p.x, p.y, r, r * 1.5, z, 8)
		k.pop_tint()
		k.push_tint(Color(0.12, 0.11, 0.1))
		k.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(p.x, p.y, z + 0.001)))
		k.disc("matte", Vector3.ZERO, r, 8, true)
		k.pop()
		k.pop_tint()


# =====================================================================================================
# CASINO: the casino's marquee (M1_00 and the M3_00 band): a U-shaped canopy hung 1.9 .. 3.1 m up, open at the
# front between its wings. Remake: steel-decked canopy, its slanted fascias a sign with chaser bulbs along both
# edges (dead and flickering ones; no neon glyphs, user 2026-10-04), the inner fascias mirrored panels with
# a neon line, a soffit with recessed downlights, water stains and soot; warm light spilling below.
static func casino(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := _fine(k)
	var m := K.model("CASINO")
	var P := 1
	var u := Model3D.unit_scale
	var style := func(fi: int, col: int, pts: Array, ins: Vector3) -> Dictionary:
		var n := K.out_normal(pts, ins)
		if n.y > 0.8:   # deck
			return {"key": "grime_panel", "tint": K.tone(P, col, 0.55, Color(0.4, 0.36, 0.32), 0.55), "panel": "plates", "pitch": 0.8,
				"weather": {"runs": 0, "blotches": 4, "dirt": 0.0, "blotch_cols": [K.RUST, K.WATER, K.SOOT]}}
		if n.y < -0.3:   # soffit
			return {"key": "grime_panel", "tint": K.tone(P, col, 0.55, Color(0.3, 0.28, 0.3), 0.55), "panel": "plates", "pitch": 0.7,
				"weather": {"runs": 0, "blotches": 4, "dirt": 0.0, "blotch_cols": [K.SOOT, K.WATER]}}
		return {"key": "grime_paint", "tint": K.tone(P, col, 0.35, Color(0.5, 0.25, 0.12), 0.2),
			"weather": {"runs": 5, "blotches": 0, "dirt": 0.0, "run_col": K.RUST}}   # no dark blotches: they read as marks (user)
	var faces := _dress(k, f, rng, m, style)
	for rec in faces:
		var n2 := K.out_normal(rec.pts, rec["in"])
		if absf(n2.y) > 0.8:
			continue
		var poly := _on(k, rec, f)
		var yb := K.ybounds(poly)
		var outer := n2.y > 0.05 or absf(n2.y) < 0.05 and absf(K.centroid(rec.pts).x) > 50 * u
		# bulbs along the top and bottom edges of the fascia
		for e: float in [yb.y - 0.07, yb.x + 0.07]:
			var sp := K.span_at(poly, e)
			if sp.y - sp.x > 0.3:
				_bulbs(k, rng, Vector3(sp.x + 0.08, e, 0.045), Vector3(sp.y - 0.08, e, 0.045), 0.18, Color(1.0, 0.8, 0.45), 0.03)
		# (no neon glyphs on the fascias: user decision 2026-10-04, they read as letters)
		var ym := (yb.x + yb.y) * 0.5
		var sp2 := K.span_at(poly, ym)
		if not outer:
			k.push_tint(Color(0.25, 0.26, 0.28))
			PropKit.flat(k, "grimy_glass", sp2.x + 0.1, yb.x + 0.12, sp2.y - 0.1, yb.y - 0.12, 0.012)
			k.pop_tint()
		_off(k, f)
	# soffit downlights (a few dead) and cables hanging between them
	var lp := []
	for xs: float in [-62.0, 62.0]:
		for zs: float in [-20.0, 0.0, 20.0]:
			lp.append(Vector3(xs * u, 33 * u - 0.03, zs * u))
	for zs2: float in [33.0]:
		for xs2: float in [-30.0, 0.0, 30.0]:
			lp.append(Vector3(xs2 * u, 33 * u - 0.03, zs2 * u))
	for i in lp.size():
		var p: Vector3 = lp[i]
		var dead := i % 4 == 3
		k.push_tint(K.GUNMETAL)
		k.cyl("grime_steel", p + Vector3(0, -0.02, 0), 0.11, 0.11, 0.05, 10)
		k.pop_tint()
		k.push_tint(Color(1.0, 0.85, 0.6) if not dead else Color(0.2, 0.19, 0.18))
		k.disc("glow" if not dead else "grimy_glass", p + Vector3(0, -0.025, 0), 0.08, 10, false)
		k.pop_tint()
	ArchKit.cable(f, Vector3(-62 * u, 34 * u, 20 * u), Vector3(-30 * u, 34 * u, 33 * u), 0.35)
	ArchKit.cable(f, Vector3(30 * u, 34 * u, 33 * u), Vector3(62 * u, 34 * u, 0), 0.25)
	# hung from cables (user decision 2026-10-04; the original floats with no supports): a steel mast beyond each
	# wing tip on a concrete footing with guy wires, hangers from the mast heads to the deck's top corners, and a
	# catenary between the heads with drop hangers to the middle section
	var top := []
	for v in m.vertices:
		if v.y * u > 3.0:
			top.append(v * u)
	var mh := 7.5
	var heads := []
	for sx: float in [-1.0, 1.0]:
		var base := Vector3(sx * 7.1, 0, 0)
		var head := base + Vector3(0, mh, 0)
		heads.append(head)
		k.push_tint(K.GUNMETAL.lerp(K.RUST, 0.25))
		k.beam("grime_steel", base, head, 0.22, 0.22, 0.01)
		for h in [1.5, 3.2, 4.9, 6.6]:   # rung collars and a climbing ladder stub
			k.box("grime_steel", base + Vector3(0, h, 0), Vector3(0.3, 0.06, 0.3), 0.005)
		k.box("grime_steel", head + Vector3(0, 0.05, 0), Vector3(0.9, 0.12, 0.3), 0.01)   # cross-head
		k.pop_tint()
		k.push_tint(Parts.CONCRETE.darkened(0.3))
		k.box("concrete", base + Vector3(0, 0.12, 0), Vector3(0.8, 0.24, 0.8), 0.03)
		k.pop_tint()
		k.push_tint(Color(1.0, 0.25, 0.1))
		k.sphere("glow_blink", head + Vector3(0, 0.2, 0), Vector3.ONE * 0.06, 3, 6)   # aircraft warning lamp
		k.pop_tint()
		for gz: float in [-1.0, 1.0]:   # guy wires out to ground anchors
			var anchor := base + Vector3(sx * 2.2, 0, gz * 2.2)
			ArchKit.cable(f, head + Vector3(0, -0.3, 0), anchor, 0.05, 0.01)
			k.push_tint(Parts.CONCRETE.darkened(0.35))
			k.box("concrete", anchor + Vector3(0, 0.06, 0), Vector3(0.3, 0.12, 0.3), 0.02)
			k.pop_tint()
		for p in top:   # hangers to this side's top corners
			if signf(p.x) == sx and absf(p.x) > 2.0:
				ArchKit.cable(f, head + Vector3(-sx * 0.3, 0, 0), p, 0.15, 0.014)
	var sag := 1.6
	ArchKit.cable(f, heads[0], heads[1], sag, 0.018)
	for p in top:   # drop hangers from the catenary to the middle section
		if absf(p.x) <= 2.0:
			var h0: Vector3 = heads[0]
			var h1: Vector3 = heads[1]
			var t: float = (p.x - h0.x) / (h1.x - h0.x)
			var on: Vector3 = h0.lerp(h1, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0)
			ArchKit.cable(f, Vector3(on.x, on.y, 0), p, 0.0, 0.01)
	var lights := [K.omni(Vector3(-62 * u, 1.6, 0), Color(1.0, 0.75, 0.45), 0.6, 4.5),
		K.omni(Vector3(62 * u, 1.6, 0), Color(1.0, 0.75, 0.45), 0.6, 4.5)]
	return {"fine": f, "visibility_end": 400.0, "extras": lights}


# =====================================================================================================
# BUNKER: the general's watchtower (M2_00): a tapering concrete tower 7.5 m high on a flared skirt, raised 1.25 m
# on four splayed fin legs. Remake: cast concrete with lift joints, firing slits with steel visors and soot, a
# steel underside with a hatch and a ladder down a leg, the fins as thick buttresses on steel shoes, a roof cap
# with a parapet, sandbags, a searchlight, an aerial and a dish.
static func bunker(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := _fine(k)
	var m := K.model("BUNKER")
	var P := 2
	var u := Model3D.unit_scale
	var conc := Color(0.55, 0.53, 0.5)
	var style := func(fi: int, col: int, pts: Array, ins: Vector3) -> Dictionary:
		if fi >= 9:
			return {"skip": true}   # legs: built as buttresses below
		var n := K.out_normal(pts, ins)
		if fi == 8:
			return {"key": "grime_panel", "tint": Color(0.3, 0.3, 0.3), "panel": "plates", "weather": {"runs": 0, "blotches": 3, "dirt": 0.0}}
		if n.y < 0.0:   # flared skirt underside
			return {"key": "grime_panel", "tint": K.tone(P, col, 0.5, Color(0.36, 0.38, 0.38), 0.55), "panel": "plates", "pitch": 0.9,
				"weather": {"runs": 0, "blotches": 3, "dirt": 0.0, "blotch_cols": [K.RUST, K.SOOT]}}
		return {"key": "grime_concrete", "tint": K.tone(P, col, 0.6, conc, 0.6), "panel": "formwork", "pitch": 1.2,
			"weather": {"runs": 7, "blotches": 4, "cracks": 3, "dirt": 0.0, "spray": 1}}
	var faces := _dress(k, f, rng, m, style)
	# legs: each corner's two triangles as concrete buttress slabs with steel shoes
	for fi in range(9, m.faces.size()):
		var pts := K.face_pts(m, fi)
		k.push_tint(K.tone(P, m.face_colors[fi], 0.6, conc, 0.6).darkened(0.05))
		_slab(k, "grime_concrete", pts, 0.22, conc.darkened(0.25))
		k.pop_tint()
	for xs: float in [-1.0, 1.0]:
		for zs: float in [-1.0, 1.0]:
			var g := Vector3(xs * 70 * u, 0, zs * 70 * u)
			k.push_tint(K.GUNMETAL)
			k.box("grime_steel", g + Vector3(-xs * 0.2, 0.06, -zs * 0.2), Vector3(0.75, 0.12, 0.75), 0.02)
			k.pop_tint()
			PropKit.bolt_row(f, g + Vector3(-xs * 0.5, 0.125, -zs * 0.05), g + Vector3(-xs * 0.05, 0.125, -zs * 0.5), 3, 0.02)
			ArchKit.debris(f, rng, g + Vector3(-xs * 0.4, 0, -zs * 0.4), 0.5, 4)
	# firing slits with steel visors on the four upper faces, soot above them
	for fi: int in [3, 4, 5, 6]:
		var rec := _face(faces, fi)
		if rec.is_empty():
			continue
		var poly := _on(k, rec, f)
		var yb := K.ybounds(poly)
		var yy := yb.x + (yb.y - yb.x) * 0.62
		var sp := K.span_at(poly, yy)
		var w := minf(1.4, (sp.y - sp.x) * 0.5)
		k.push_tint(Color(0.03, 0.03, 0.03))
		PropKit.flat(k, "matte", -w * 0.5, yy - 0.09, w * 0.5, yy + 0.09, 0.022)
		k.pop_tint()
		k.push_tint(K.GUNMETAL)
		k.color.a = 1.0
		k.box("grime_steel", Vector3(0, yy + 0.14, 0.12), Vector3(w + 0.25, 0.05, 0.25), 0.01)
		k.box("grime_steel", Vector3(0, yy - 0.12, 0.05), Vector3(w + 0.2, 0.04, 0.1), 0.01)
		k.color.a = 0.0
		k.pop_tint()
		ArchKit.smudge(k, rng, rec.key, rec.tint, K.SOOT, 0, yy + 0.45, w * 0.6, 0.35, 0.024, 0.8)
		_pocks(f, rng, poly, 6, 0.026, Color(0.5, 0.48, 0.45))
		_off(k, f)
	# underside: hatch and a ladder from it down to the ground along the -X -Z leg
	var hy := 20 * u
	k.push_tint(Color(0.24, 0.25, 0.25))
	k.box("grime_steel", Vector3(-0.8, hy - 0.04, -0.8), Vector3(0.8, 0.06, 0.8), 0.01)
	k.pop_tint()
	k.push_tint(Color(0.55, 0.45, 0.15))
	k.box("grime_steel", Vector3(-0.8, hy - 0.075, -0.8), Vector3(0.7, 0.01, 0.06), 0.0)
	k.pop_tint()
	var lad := Vector3(-0.8, 0, -1.25)
	k.push_tint(Color(0.35, 0.33, 0.3))
	for xs2: float in [-0.22, 0.22]:
		k.rod("grime_steel", lad + Vector3(xs2, 0, 0), lad + Vector3(xs2, hy, 0.35), 0.022, 6)
	for i in 5:
		var t := (i + 0.6) / 5.5
		k.rod("grime_steel", lad + Vector3(-0.22, hy * t, 0.35 * t), lad + Vector3(0.22, hy * t, 0.35 * t), 0.014, 5)
	k.pop_tint()
	# roof cap: slab, parapet, sandbags, searchlight, aerial, dish
	var ty := 120 * u
	k.push_tint(conc.darkened(0.12))
	k.box("grime_concrete", Vector3(0, ty + 0.05, 0), Vector3(40 * u + 0.1, 0.1, 40 * u + 0.1), 0.02)
	for s: float in [-1.0, 1.0]:
		k.box("grime_concrete", Vector3(s * (20 * u - 0.05), ty + 0.3, 0), Vector3(0.12, 0.5, 40 * u), 0.02)
		k.box("grime_concrete", Vector3(0, ty + 0.3, s * (20 * u - 0.05)), Vector3(40 * u, 0.5, 0.12), 0.02)
	k.pop_tint()
	k.push(Transform3D(Basis.IDENTITY, Vector3(0, ty + 0.1, 0)))
	K.sandbags(k, rng, Vector3(-0.9, 0, -1.0), Vector3(0.9, 0, -1.0), 2)
	k.pop()
	var sl := Vector3(0.6, ty + 0.1, 0.6)
	k.push_tint(K.GUNMETAL)
	k.cyl("grime_steel", sl, 0.15, 0.12, 0.35, 10)
	k.push(Transform3D(Basis(Vector3.UP, -2.4) * Basis(Vector3.RIGHT, -0.25), sl + Vector3(0, 0.55, 0)))
	k.cyl("grime_steel", Vector3(0, 0, -0.18), 0.2, 0.22, 0.36, 14)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.95, 0.8))
	k.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.18, 0.0)))
	k.disc("glow", Vector3(0, -0.2, 0), 0.19, 14, true)
	k.pop()
	k.pop_tint()
	k.pop()
	Parts.antenna(k, Vector3(-1.0, ty + 0.1, 0.9), 2.2)
	var lights := [K.omni(Vector3(0, 0.9, 0), Color(1.0, 0.8, 0.55), 0.4, 3.5)]
	return {"fine": f, "visibility_end": 500.0, "extras": lights}


# =====================================================================================================
# BLINDAG: armour blast walls (M2_00, 6.25 x 1.25 m, 1.25 m high) with a low culvert under the middle. Remake:
# welded steel armour plate (seams, weld beads, rivet rows), the culvert with a rusty grating, a top capping rail
# with a coil of razor wire, bullet pocks, scorches, rust blooms and dirt.
static func blindag(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := _fine(k)
	var m := K.model("BLINDAG")
	var P := 2
	var u := Model3D.unit_scale
	var steel := Color(0.36, 0.37, 0.36)
	var style := func(fi: int, col: int, pts: Array, ins: Vector3) -> Dictionary:
		var t := K.tone(P, col, 0.55, steel, 0.65)
		if col == 8 or col == 10:
			t = t.darkened(0.3)
		return {"key": "grime_panel", "tint": t, "panel": "plates", "pitch": 0.75,
			"weather": {"runs": 5, "blotches": 4, "scuffs": 3, "run_col": K.RUST, "blotch_cols": [K.RUST, K.RUST, K.SOOT, K.DIRT]}}
	var faces := _dress(k, f, rng, m, style)
	for rec in faces:
		var poly := _on(k, rec, f)
		_pocks(f, rng, poly, 5, 0.026, Color(0.48, 0.47, 0.45))
		if rng.randf() < 0.5:
			var p := K.inside_pt(poly, rng, 0.3)
			if p != Vector2.INF:
				PropKit.scorch(k, p.x, p.y, 0.3, rng, K.SOOT, 0.03)
		_off(k, f)
	# top cap: rolled rail, razor wire coil on posts
	var ty := 20 * u
	k.push_tint(Color(0.3, 0.3, 0.29))
	k.box("grime_steel", Vector3(0, ty + 0.04, 0), Vector3(100 * u + 0.06, 0.08, 20 * u + 0.06), 0.02)
	k.pop_tint()
	k.push_tint(Color(0.3, 0.28, 0.25))
	for i in 7:
		var x := lerpf(-2.9, 2.9, i / 6.0)
		k.rod("grime_steel", Vector3(x, ty + 0.08, 0), Vector3(x, ty + 0.45, 0), 0.015, 5)
	var coil := []
	var rad := []
	for i in 160:
		var t := float(i) / 159.0
		var a := t * TAU * 24.0
		coil.append(Vector3(lerpf(-3.0, 3.0, t), ty + 0.32 + sin(a) * 0.16, cos(a) * 0.16))
		rad.append(0.004)
	k.tube("grime_steel", coil, rad, 3, false)
	k.pop_tint()
	# culvert grating (visual; collision is the original's)
	k.push_tint(Color(0.32, 0.18, 0.1))
	for i in 7:
		var x2 := lerpf(-0.55, 0.55, i / 6.0)
		k.rod("rust", Vector3(x2, 0.0, -10 * u + 0.08), Vector3(x2, 14 * u, -10 * u + 0.08), 0.014, 5)
	k.rod("rust", Vector3(-0.62, 0.45, -10 * u + 0.08), Vector3(0.62, 0.45, -10 * u + 0.08), 0.016, 5)
	k.pop_tint()
	ArchKit.debris(f, rng, Vector3(0, 0, 0), 0.5, 5)
	K.sandbags(k, rng, Vector3(-2.6, 0, -10 * u - 0.2), Vector3(-1.5, 0, -10 * u - 0.2), 2)
	return {"fine": f, "visibility_end": 300.0}


# =====================================================================================================
# BETON00: concrete bow-tie barrier (M2_00): two splayed pylons joined by a bar, open above and below it.
# Remake: precast concrete with lift joints and chamfer trims, rebar stubs and spalled corners, lifting eyes,
# a steel angle on the bar, rust runs, graffiti, pocks.
static func beton00(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := _fine(k)
	var m := K.model("BETON00")
	var P := 2
	var u := Model3D.unit_scale
	var conc := Color(0.58, 0.56, 0.52)
	var style := func(fi: int, col: int, pts: Array, ins: Vector3) -> Dictionary:
		return {"key": "grime_concrete", "tint": K.tone(P, col, 0.6, conc, 0.62), "panel": "formwork", "pitch": 0.9,
			"weather": {"runs": 4, "blotches": 3, "cracks": 2, "spray": (1 if fi in [9, 11] else 0), "run_col": K.RUST}}
	var faces := _dress(k, f, rng, m, style)
	for rec in faces:
		var poly := _on(k, rec, f)
		_pocks(f, rng, poly, 4, 0.026, Color(0.5, 0.48, 0.45))
		_off(k, f)
	# steel angle along the bar's front and back top edges
	for zs: float in [-1.0, 1.0]:
		k.push_tint(K.GUNMETAL)
		k.color.a = 1.0
		k.beam("grime_steel", Vector3(-20 * u, 35 * u, zs * 10 * u), Vector3(20 * u, 35 * u, zs * 10 * u), 0.07, 0.07, 0.01)
		k.beam("grime_steel", Vector3(-20 * u, 25 * u, zs * 10 * u), Vector3(20 * u, 25 * u, zs * 10 * u), 0.07, 0.07, 0.01)
		k.color.a = 0.0
		k.pop_tint()
	# lifting eyes on the pylon tops, rebar stubs out of a spalled corner
	for xs: float in [-1.0, 1.0]:
		for zs2: float in [-0.3, 0.3]:
			var e := Vector3(xs * 52 * u, 60 * u - 0.02, zs2)
			k.push_tint(Color(0.35, 0.22, 0.12))
			k.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), e + Vector3(0, 0.06, 0)))
			PropKit.ring(k, "rust", 0, 0, 0.04, 0.07, 0.0, 10)
			k.pop()
			k.pop_tint()
	k.push_tint(Color(0.3, 0.17, 0.09))
	for i in 4:
		var b := Vector3(-55 * u + 0.15 + i * 0.12, 60 * u - 0.05, -10 * u + 0.1)
		k.rod("rust", b, b + Vector3(rng.randf_range(-0.1, 0.1), 0.25, rng.randf_range(-0.15, 0.05)), 0.012, 5)
	k.pop_tint()
	ArchKit.debris(f, rng, Vector3(-2.6, 0, -0.9), 0.5, 5)
	ArchKit.debris(f, rng, Vector3(0, 0, 0.9), 0.6, 4)
	return {"fine": f, "visibility_end": 300.0}


# =====================================================================================================
# BETON01: a leaning concrete wedge (M1_00, M2_00; scripted: these slide) 2.2 x 2.5 m, 1.9 m high. Remake:
# precast wedge with an armoured steel nose along the overhanging edge, hazard stripes, skid runners, lifting
# eyes, scraped and chipped edges, rust runs, scuffs from sliding.
static func beton01(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := _fine(k)
	var m := K.model("BETON01")
	var P := 1
	var u := Model3D.unit_scale
	var conc := Color(0.57, 0.55, 0.51)
	var style := func(fi: int, col: int, pts: Array, ins: Vector3) -> Dictionary:
		return {"key": "grime_concrete", "tint": K.tone(P, col, 0.6, conc, 0.65), "panel": "formwork", "pitch": 0.8,
			"weather": {"runs": 3, "blotches": 3, "cracks": 2, "scuffs": 5, "run_col": K.RUST}}
	var faces := _dress(k, f, rng, m, style)
	# armoured nose along the top edge (15, 30, +-20) and the overhang face's bottom edge
	k.push_tint(Color(0.3, 0.3, 0.3))
	k.color.a = 1.0
	k.beam("grime_steel", Vector3(15 * u, 30 * u, -20 * u), Vector3(15 * u, 30 * u, 20 * u), 0.12, 0.12, 0.02)
	k.beam("grime_steel", Vector3(0, 0.03, -20 * u), Vector3(0, 0.03, 20 * u), 0.1, 0.06, 0.01)
	k.beam("grime_steel", Vector3(-20 * u, 0.03, -20 * u), Vector3(-20 * u, 0.03, 20 * u), 0.1, 0.06, 0.01)
	k.color.a = 0.0
	k.pop_tint()
	# hazard band on the overhanging face (face 1: x 0 -> 15 as y rises)
	var rec := _face(faces, 1)
	if not rec.is_empty():
		var poly := _on(k, rec, f)
		var yb := K.ybounds(poly)
		var sp := K.span_at(poly, yb.y - 0.3)
		PropKit.stripes(k, sp.x + 0.1, yb.y - 0.45, sp.y - sp.x - 0.2, 0.3, 0.026, K.HAZARD, Color(0.06, 0.06, 0.06), 0.18)
		PropKit.digits(f, "421", 0.0, yb.x + 0.5, 0.18, PropKit.STENCIL_Y, 0.03)
		_off(k, f)
	for zs: float in [-0.6, 0.6]:
		var e := Vector3(10 * u, 23 * u, zs)
		k.push_tint(Color(0.35, 0.22, 0.12))
		k.push(Transform3D(Basis(Vector3.FORWARD, -0.5) * Basis(Vector3.RIGHT, PI * 0.5), e + Vector3(0.05, 0.05, 0)))
		PropKit.ring(k, "rust", 0, 0, 0.04, 0.07, 0.0, 10)
		k.pop()
		k.pop_tint()
	K.tracks(k, rng, Vector3(-1.4, 0, -0.9), Vector3(0.6, 0, -0.9), 0.08, Color(0.35, 0.33, 0.3))
	K.tracks(k, rng, Vector3(-1.4, 0, 0.9), Vector3(0.6, 0, 0.9), 0.08, Color(0.35, 0.33, 0.3))
	return {"fine": f, "visibility_end": 260.0}


## Corrugated sheet on a face plane frame: ridges (thin rods) every `pitch` across the face's outline, along Y.
static func _corrugate(k: MeshKit, poly: PackedVector2Array, key: String, col: Color, pitch := 0.12, z := 0.012) -> void:
	var lo := INF
	var hi := -INF
	for p in poly:
		lo = minf(lo, p.x)
		hi = maxf(hi, p.x)
	k.push_tint(col)
	var x := lo + pitch * 0.5
	while x < hi:
		var s := K.vspan_at(poly, x)
		if s.y - s.x > 0.05:
			k.rod(key, Vector3(x, s.x + 0.01, z), Vector3(x, s.y - 0.01, z), 0.014, 4, false)
		x += pitch
	k.pop_tint()


# =====================================================================================================
# CASE01: island hut (M4_00 x3): 8.75 x 6.25 m, 2.5 m walls, a hipped roof whose front slope runs on over a
# porch to 2.5 m in front of the door. Remake: sun-bleached plank walls on corner posts, a plank door, shuttered
# windows, a rusty corrugated tin roof with a ridge cap, porch posts, a hanging lantern, barrels, crates, a net,
# oars, sand piled against the walls.
static func case01(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := _fine(k)
	var m := K.model("CASE01")
	var P := 4
	var u := Model3D.unit_scale
	var wood := Color(0.55, 0.4, 0.26)
	var roof := Color(0.42, 0.3, 0.22)
	var style := func(fi: int, col: int, pts: Array, ins: Vector3) -> Dictionary:
		var n := K.out_normal(pts, ins)
		if fi >= 7:   # roof and porch ceiling: tin
			return {"key": "rust", "tint": K.tone(P, col, 0.5, roof, 0.6), "both": fi == 7,
				"weather": {"runs": 0, "blotches": 5, "dirt": 0.0, "blotch_cols": [K.RUST, K.DIRT, Color(0.5, 0.48, 0.44)]}}
		if fi == 0:   # the door face: drawn by the door below
			return {"key": "grimy", "tint": K.tone(P, col, 0.5, wood, 0.6).darkened(0.2)}
		return {"key": "grimy", "tint": K.tone(P, col, 0.55, wood, 0.65), "panel": "planks", "pitch": 1.0,
			"weather": {"runs": 4, "blotches": 3, "scuffs": 2, "dirt": 1.0, "dirt_col": Color(0.42, 0.38, 0.3)}}
	var faces := _dress(k, f, rng, m, style)
	# corrugation on the roof slopes
	for fi in range(8, 12):
		var rec := _face(faces, fi)
		if rec.is_empty():
			continue
		var poly := _on(k, rec)
		_corrugate(k, poly, "rust", rec.tint.darkened(0.1), 0.13, 0.012)
		_off(k)
	# corner posts, porch posts, ridge cap
	k.push_tint(Color(0.3, 0.24, 0.18))
	for xs: float in [-1.0, 1.0]:
		for zs: float in [-1.0, 1.0]:
			k.box("organic", Vector3(xs * (70 * u - 0.04), 1.25, zs * (50 * u - 0.04)), Vector3(0.14, 2.5, 0.14), 0.02)
		k.box("organic", Vector3(xs * (70 * u - 0.12), 1.25, -90 * u + 0.12), Vector3(0.16, 2.5, 0.16), 0.03)
		k.beam("organic", Vector3(xs * (70 * u - 0.12), 2.0, -90 * u + 0.12), Vector3(xs * (70 * u - 0.12), 2.42, -90 * u + 0.6), 0.08, 0.08, 0.01)
	k.beam("organic", Vector3(-70 * u, 40 * u - 0.08, -90 * u + 0.12), Vector3(70 * u, 40 * u - 0.08, -90 * u + 0.12), 0.14, 0.14, 0.02)
	k.pop_tint()
	# door, windows with shutters
	var door := _face(faces, 0)
	if not door.is_empty():
		var poly2 := _on(k, door, f)
		var yb := K.ybounds(poly2)
		k.push_tint(Color(0.36, 0.28, 0.2))
		for i in 6:
			k.box("organic", Vector3(-1.1 + 0.37 * i + 0.18, (yb.x + yb.y) * 0.5, 0.025), Vector3(0.34, yb.y - yb.x - 0.04, 0.04), 0.008)
		k.box("organic", Vector3(0, yb.x + 0.5, 0.06), Vector3(2.4, 0.12, 0.04), 0.01)
		k.box("organic", Vector3(0, yb.y - 0.4, 0.06), Vector3(2.4, 0.12, 0.04), 0.01)
		k.pop_tint()
		k.push_tint(Color(0.3, 0.2, 0.12))
		k.box("rust", Vector3(0.9, (yb.x + yb.y) * 0.5, 0.09), Vector3(0.05, 0.25, 0.04), 0.01)
		k.pop_tint()
		_off(k, f)
	for fi2: int in [4, 5, 6]:
		var rec2 := _face(faces, fi2)
		if rec2.is_empty():
			continue
		var poly3 := _on(k, rec2, f)
		var yb3 := K.ybounds(poly3)
		var sp := K.span_at(poly3, yb3.x + 1.4)
		for xw: float in [-0.25, 0.25]:
			var cx := lerpf(sp.x, sp.y, 0.5 + xw)
			k.push_tint(Color(0.12, 0.1, 0.08))
			PropKit.flat(k, "matte", cx - 0.4, yb3.x + 1.05, cx + 0.4, yb3.x + 1.75, 0.022)
			k.pop_tint()
			k.push_tint(Color(0.38, 0.42, 0.36).lerp(Color(0.45, 0.35, 0.25), rng.randf()))
			for sd: float in [-1.0, 1.0]:
				k.push(Transform3D(Basis(Vector3.UP, sd * rng.randf_range(0.5, 1.2)), Vector3(cx + sd * 0.42, yb3.x + 1.4, 0.04)))
				for j in 4:
					k.box("organic", Vector3(-sd * (0.05 + j * 0.1), 0, 0.02), Vector3(0.09, 0.7, 0.03), 0.006)
				k.pop()
			k.pop_tint()
		_off(k, f)
	# lantern hanging in the porch, barrels, crates, a fishing net over the rail, oars
	var lan := Vector3(0.0, 40 * u - 0.45, -70 * u)
	k.push_tint(Color(0.2, 0.18, 0.15))
	k.rod("rust", lan + Vector3(0, 0.45, 0), lan + Vector3(0, 0.12, 0), 0.006, 4)
	k.cyl("rust", lan + Vector3(0, -0.12, 0), 0.08, 0.06, 0.24, 8)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.7, 0.35))
	k.sphere("glow_flicker", lan, Vector3(0.05, 0.08, 0.05), 3, 6)
	k.pop_tint()
	for i in 3:
		var bp := Vector3(70 * u + 0.4, 0, -0.6 + i * 0.65)
		k.push(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), bp))
		k.push_tint(Color(0.36, 0.26, 0.17).lerp(Color(0.3, 0.3, 0.28), rng.randf()))
		k.lathe("organic", [Vector2(0.24, 0.0), Vector2(0.29, 0.42), Vector2(0.24, 0.85)], 14, true, 0.0, TAU, true)
		k.pop_tint()
		k.push_tint(Color(0.2, 0.15, 0.12))
		for hy: float in [0.15, 0.7]:
			k.cyl("rust", Vector3(0, hy, 0), 0.272, 0.272, 0.04, 14, false)
		k.pop_tint()
		k.pop()
	ArchKit.crate(k, rng, Vector3(-70 * u - 0.45, 0, -1.4), Vector3(0.7, 0.55, 0.6), 0.2)
	ArchKit.crate(k, rng, Vector3(-70 * u - 0.4, 0.55, -1.35), Vector3(0.5, 0.4, 0.45), -0.3)
	# fishing net draped on the porch beam
	k.push_tint(Color(0.45, 0.42, 0.33))
	for i in 9:
		var x := lerpf(-2.6, -0.8, i / 8.0)
		var pts := []
		var rr := []
		for j in 6:
			pts.append(Vector3(x + sin(j * 1.3 + i) * 0.04, 40 * u - 0.15 - j * 0.22, -90 * u + 0.16 + sin(j * 0.9) * 0.03))
			rr.append(0.006)
		k.tube("cloth", pts, rr, 3, false)
	for j in 5:
		k.rod("cloth", Vector3(-2.6, 40 * u - 0.3 - j * 0.24, -90 * u + 0.16), Vector3(-0.8, 40 * u - 0.32 - j * 0.24, -90 * u + 0.16), 0.006, 3)
	k.pop_tint()
	for i in 2:
		k.push_tint(Color(0.4, 0.3, 0.2))
		var ob := Vector3(70 * u - 0.6 - i * 0.25, 0, -50 * u - 0.12)
		k.beam("organic", ob, ob + Vector3(0.15, 2.1, -0.25), 0.05, 0.03, 0.01)
		k.box("organic", ob + Vector3(0.12, 1.8, -0.21), Vector3(0.16, 0.5, 0.03), 0.01)
		k.pop_tint()
	ArchKit.debris(f, rng, Vector3(-4.6, 0, 2.5), 0.6, 5)
	var lights := [K.omni(lan + Vector3(0, -0.2, 0), Color(1.0, 0.7, 0.4), 0.5, 4.0, 30.0)]
	return {"fine": f, "visibility_end": 350.0, "extras": lights}


# =====================================================================================================
# CASE02: island stall (M4_00 x3): an open-topped plank shack (no roof face in the original) with a sloped
# counter and an awning at the front (-Z) and a door at the back. Remake: plank walls, a counter with goods
# (jars, sacks, a scale, fish on hooks), a corrugated awning, rafters over the open top with a torn tarp,
# a lantern, barrels and crates.
static func case02(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := _fine(k)
	var m := K.model("CASE02")
	var P := 4
	var u := Model3D.unit_scale
	var wood := Color(0.5, 0.42, 0.32)
	var style := func(fi: int, col: int, pts: Array, ins: Vector3) -> Dictionary:
		if fi == 2:   # awning: tin
			return {"key": "rust", "tint": K.tone(P, col, 0.5, Color(0.45, 0.32, 0.24), 0.6), "both": true,
				"weather": {"runs": 0, "blotches": 4, "dirt": 0.0}}
		return {"key": "grimy", "tint": K.tone(P, col, 0.55, wood, 0.65), "panel": "planks", "both": true,
			"weather": {"runs": 3, "blotches": 3, "scuffs": 2, "dirt": 1.0, "dirt_col": Color(0.42, 0.38, 0.3)}}
	var faces := _dress(k, f, rng, m, style)
	var aw := _face(faces, 2)
	if not aw.is_empty():
		var poly := _on(k, aw)
		_corrugate(k, poly, "rust", aw.tint.darkened(0.1), 0.13, 0.012)
		_off(k)
	# rafters across the open top and a torn tarp over the back half
	k.push_tint(Color(0.32, 0.25, 0.18))
	for i in 5:
		var z := lerpf(-38 * u, 48 * u, i / 4.0)
		k.beam("organic", Vector3(-50 * u, 35 * u - 0.06, z), Vector3(50 * u, 35 * u - 0.06, z), 0.1, 0.1, 0.015)
	k.beam("organic", Vector3(0, 35 * u - 0.02, -38 * u), Vector3(0, 35 * u - 0.02, 48 * u), 0.09, 0.08, 0.015)
	k.pop_tint()
	k.push_tint(Color(0.38, 0.42, 0.36))
	var nx := 10
	var nz := 6
	for i in nx:
		for j in nz:
			if rng.randf() < 0.12:
				continue   # holes
			var x0 := lerpf(-3.0, 3.0, float(i) / nx)
			var x1 := lerpf(-3.0, 3.0, float(i + 1) / nx)
			var z0 := lerpf(0.4, 3.0, float(j) / nz)
			var z1 := lerpf(0.4, 3.0, float(j + 1) / nz)
			var sag := func(x: float, z: float) -> float:
				return 35 * u + 0.02 - 0.18 * sin(clampf((x + 3.0) / 6.0, 0, 1) * PI * 4.0) ** 2 * 0.5
			var a := Vector3(x0, sag.call(x0, z0), z0)
			var b := Vector3(x1, sag.call(x1, z0), z0)
			var c := Vector3(x1, sag.call(x1, z1), z1)
			var d := Vector3(x0, sag.call(x0, z1), z1)
			k.quad("cloth", a, d, c, b)
			k.quad("cloth", a, b, c, d)
	k.pop_tint()
	# counter goods: jars, sacks, a hanging scale, fish on hooks
	var cy := 10 * u + 0.02
	for i in 6:
		var jp := Vector3(-2.4 + i * 0.8 + rng.randf_range(-0.15, 0.15), cy, -40 * u - 0.1)
		k.push_tint(Color(0.5, 0.3, 0.18).lerp(Color(0.3, 0.38, 0.32), rng.randf()))
		k.push(Transform3D(Basis.IDENTITY, jp))
		k.lathe("grimy", [Vector2(0.07, 0.0), Vector2(0.11, 0.08), Vector2(0.09, 0.2), Vector2(0.05, 0.24)], 10, true, 0.0, TAU, true)
		k.pop()
		k.pop_tint()
	for i in 3:
		k.push_tint(Color(0.5, 0.45, 0.33))
		k.sphere("cloth", Vector3(-1.5 + i * 1.3, 0.25, 35 * u), Vector3(0.28, 0.25, 0.22), 4, 8)
		k.pop_tint()
	for i in 5:
		var hp := Vector3(-1.6 + i * 0.35, 33 * u - 0.05, -45 * u)
		k.push_tint(Color(0.3, 0.28, 0.25))
		k.rod("rust", hp, hp + Vector3(0, -0.25, 0), 0.005, 3)
		k.pop_tint()
		k.push_tint(Color(0.55, 0.6, 0.62).lerp(Color(0.6, 0.45, 0.4), rng.randf()))
		k.sphere("skin", hp + Vector3(0, -0.45, 0), Vector3(0.05, 0.2, 0.03), 4, 6)
		k.pop_tint()
	var lan := Vector3(1.6, 33 * u - 0.3, -45 * u)
	k.push_tint(Color(1.0, 0.7, 0.35))
	k.sphere("glow_flicker", lan, Vector3(0.05, 0.08, 0.05), 3, 6)
	k.pop_tint()
	k.push_tint(Color(0.2, 0.18, 0.15))
	k.rod("rust", lan + Vector3(0, 0.3, 0), lan + Vector3(0, 0.08, 0), 0.005, 4)
	k.pop_tint()
	ArchKit.crate(k, rng, Vector3(50 * u + 0.4, 0, 1.0), Vector3(0.6, 0.5, 0.6), 0.1)
	ArchKit.crate(k, rng, Vector3(-50 * u - 0.4, 0, 2.0), Vector3(0.55, 0.45, 0.55), -0.2)
	# back door
	var dr := _face(faces, 8)
	if not dr.is_empty():
		var poly2 := _on(k, dr, f)
		var yb := K.ybounds(poly2)
		k.push_tint(Color(0.34, 0.26, 0.19))
		for i in 5:
			k.box("organic", Vector3(-0.8 + 0.38 * i + 0.11, (yb.x + yb.y) * 0.5, 0.025), Vector3(0.34, yb.y - yb.x - 0.03, 0.04), 0.008)
		k.pop_tint()
		_off(k, f)
	ArchKit.debris(f, rng, Vector3(3.6, 0, -2.5), 0.5, 5)
	var lights := [K.omni(lan + Vector3(0, -0.2, 0), Color(1.0, 0.7, 0.4), 0.45, 3.5, 30.0)]
	return {"fine": f, "visibility_end": 320.0, "extras": lights}


# =====================================================================================================
# ANTENN: relay masts of the island (M4_00 x4): a pyramidal head with two flat wings 1.6 .. 2.2 m up on a pole,
# braced by a V of struts from the wing tips to a ground anchor. Remake: faded fibreglass radome, panel antennas
# in steel frames, a lattice pole, tubular struts with turnbuckles to a concrete anchor block, guy wires, an
# equipment box with a solar panel, a blinking beacon, rust, salt and bird droppings.
static func antenn(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := _fine(k)
	var m := K.model("ANTENN")
	var P := 4
	var u := Model3D.unit_scale
	var style := func(fi: int, col: int, pts: Array, ins: Vector3) -> Dictionary:
		if fi == 6 or fi == 7:   # the wings: panel antennas
			return {"key": "grime_panel", "tint": K.tone(P, col, 0.5, Color(0.45, 0.46, 0.44), 0.55), "both": true, "panel": "plates", "pitch": 0.35,
				"weather": {"runs": 0, "blotches": 2, "dirt": 0.0, "blotch_cols": [K.RUST, Color(0.8, 0.8, 0.76)]}}
		return {"key": "grime_paint", "tint": K.tone(P, col, 0.55, Color(0.72, 0.7, 0.64), 0.6),
			"weather": {"runs": 3, "blotches": 3, "dirt": 0.0, "run_col": K.RUST, "blotch_cols": [Color(0.85, 0.85, 0.8), K.RUST]}}
	var faces := _dress(k, f, rng, m, style)
	# wing frames
	for fi: int in [6, 7]:
		var pts := K.face_pts(m, fi)
		K.trims(k, "grime_steel", pts, K.centroid(pts) + Vector3(0, 0, 0.1), 0.04, Color(0.3, 0.3, 0.29), false)
	# lattice pole: 3 legs + diagonal braces from the anchor to the head base
	var top := 25 * u
	k.push_tint(Color(0.38, 0.36, 0.33))
	var legs := []
	for i in 3:
		var a := i * TAU / 3.0 + 0.3
		legs.append(Vector3(cos(a), 0, sin(a)) * 0.12)
	for i in 3:
		k.rod("grime_steel", legs[i] + Vector3(0, 0.15, 0), legs[i] * 0.6 + Vector3(0, top, 0), 0.018, 5)
	for j in 6:
		var y0 := 0.15 + j * (top - 0.15) / 6.0
		var y1 := 0.15 + (j + 1) * (top - 0.15) / 6.0
		for i in 3:
			var a0: Vector3 = legs[i] * lerpf(1.0, 0.6, y0 / top) + Vector3(0, y0, 0)
			var b1: Vector3 = legs[(i + 1) % 3] * lerpf(1.0, 0.6, y1 / top) + Vector3(0, y1, 0)
			k.rod("grime_steel", a0, b1, 0.007, 4)
	k.pop_tint()
	# V struts from the wing tips to the anchor, with turnbuckles
	k.push_tint(Color(0.34, 0.3, 0.26))
	for xs: float in [-1.0, 1.0]:
		var tip := Vector3(xs * 20 * u, 30 * u, 0)
		k.rod("grime_steel", tip, Vector3(xs * 0.08, 0.12, 0), 0.025, 6)
		var mid := tip.lerp(Vector3(0, 0.12, 0), 0.6)
		k.cyl("rust", mid - Vector3(0, 0.06, 0), 0.04, 0.04, 0.12, 6)
	k.pop_tint()
	k.push_tint(Color(0.5, 0.48, 0.44))
	k.box("grime_concrete", Vector3(0, 0.07, 0), Vector3(0.6, 0.14, 0.6), 0.03)
	k.pop_tint()
	# guy wires to pegs (inside the original footprint's reach)
	for zs: float in [-1.0, 1.0]:
		var peg := Vector3(0, 0.0, zs * 0.95)
		k.push_tint(Color(0.3, 0.28, 0.25))
		k.rod("grime_steel", peg + Vector3(0, -0.02, 0), peg + Vector3(0, 0.12, 0), 0.02, 5)
		k.rod("grime_steel", peg + Vector3(0, 0.1, 0), Vector3(0, top - 0.1, 0), 0.004, 3)
		k.pop_tint()
	# equipment box + solar panel on the pole, beacon on the apex
	var bx := Vector3(0.0, 0.85, -0.2)
	k.push_tint(Color(0.55, 0.55, 0.5))
	k.box("grime_panel", bx, Vector3(0.3, 0.4, 0.18), 0.015)
	k.pop_tint()
	f.push(K.up_xf(bx + Vector3(0, 0, -0.091), Vector3(0, 0, -1)))
	PropKit.warning(f, 0.0, 0.05, 0.1, 0.002)
	PropKit.led(f, 0.08, -0.12, Color(0.2, 1.0, 0.3), 0.012, 0.002, "glow_blink")
	f.pop()
	k.push_tint(Color(0.06, 0.08, 0.12))
	k.push(Transform3D(Basis(Vector3.RIGHT, -0.6), Vector3(0, 1.2, 0.18)))
	k.box("grime_panel", Vector3.ZERO, Vector3(0.45, 0.02, 0.32), 0.004)
	k.pop()
	k.pop_tint()
	k.push_tint(Color(1.0, 0.15, 0.08))
	k.sphere("glow_blink", Vector3(0, 35 * u + 0.06, 0), Vector3.ONE * 0.04, 4, 8)
	k.pop_tint()
	k.push_tint(K.GUNMETAL)
	k.cyl("grime_steel", Vector3(0, 35 * u - 0.01, 0), 0.03, 0.03, 0.04, 8)
	k.pop_tint()
	return {"fine": f, "visibility_end": 260.0}


# =====================================================================================================
# 4X4: the hover sled of the fortress area (M2_00, flying 3.25 m up): a flat lens-shaped hull 3.75 x 3.1 m with
# raised side gunwales. Remake: plated deck with non-slip treads, tie-down rails, strapped cargo, a driver's
# console and seat, armoured gunwales with nav lights, a belly with four glowing lift fans in grilled wells,
# landing skids, soot from the fans, rust and dents.
static func hover4x4(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := _fine(k)
	var m := K.model("4X4")
	var P := 2
	var u := Model3D.unit_scale
	var style := func(fi: int, col: int, pts: Array, ins: Vector3) -> Dictionary:
		var t := K.tone(P, col, 0.45, Color(0.4, 0.42, 0.38), 0.5)
		return {"key": "hull", "tint": t, "both": (m.face_flags[fi] & 3) != 1, "panel": "plates", "pitch": 0.6,
			"weather": {"runs": 2, "blotches": 4, "dirt": 0.0, "scuffs": 3, "run_col": K.RUST, "blotch_cols": [K.RUST, K.SOOT, K.OIL]}}
	var faces := _dress(k, f, rng, m, style)
	var dy := 1 * u
	# deck: tread plates, tie-down rails, strapped cargo, console + seat at the front (-Z)
	k.push_tint(Color(0.22, 0.22, 0.21))
	for i in 5:
		var z := lerpf(-1.2, 1.2, i / 4.0)
		k.box("grime_steel", Vector3(0, dy + 0.012, z), Vector3(2.2, 0.02, 0.25), 0.004)
	for xs: float in [-1.0, 1.0]:
		k.rod("grime_steel", Vector3(xs * 1.15, dy + 0.06, -1.4), Vector3(xs * 1.15, dy + 0.06, 1.4), 0.018, 5)
	k.pop_tint()
	ArchKit.crate(k, rng, Vector3(-0.5, dy, 0.6), Vector3(0.8, 0.5, 0.6), 0.1)
	ArchKit.crate(k, rng, Vector3(0.5, dy, 0.8), Vector3(0.6, 0.45, 0.6), -0.15)
	k.push_tint(Color(0.55, 0.45, 0.15))
	k.box("cloth", Vector3(0, dy + 0.52, 0.7), Vector3(1.9, 0.02, 0.05), 0.0)
	k.pop_tint()
	k.push_tint(Color(0.3, 0.31, 0.3))
	k.box("hull", Vector3(0, dy + 0.3, -1.3), Vector3(1.0, 0.6, 0.3), 0.04)
	k.pop_tint()
	f.push(K.up_xf(Vector3(0, dy + 0.3, -1.15), Vector3(0, 0.4, 1)))
	PropKit.screen(f, "screen_worn_amber", -0.2, 0.08, 0.3, 0.16, 0.0)
	PropKit.keypad(f, 0.22, 0.06, 3, 2, 0.04, rng, 0.0)
	f.pop()
	k.push_tint(Color(0.14, 0.13, 0.12))
	k.box("rubber", Vector3(0, dy + 0.25, -0.75), Vector3(0.55, 0.12, 0.5), 0.04)
	k.box("rubber", Vector3(0, dy + 0.55, -0.55), Vector3(0.55, 0.5, 0.1), 0.04)
	k.pop_tint()
	k.push_tint(Color(0.2, 0.2, 0.2))
	k.rod("grime_steel", Vector3(0, dy + 0.6, -1.3), Vector3(0, dy + 0.9, -1.2), 0.012, 5)
	k.cyl("grime_steel", Vector3(0, dy + 0.88, -1.2), 0.12, 0.12, 0.03, 10)
	k.pop_tint()
	# belly: four lift fans (4x4) in grilled wells, a glow behind the bars, skids
	var by := -2 * u - 0.005
	for xs: float in [-1.0, 1.0]:
		for zs: float in [-1.0, 1.0]:
			var c := Vector3(xs * 0.75, by, zs * 0.65)
			k.push_tint(Color(0.12, 0.12, 0.12))
			k.cyl("soot", c + Vector3(0, -0.05, 0), 0.42, 0.42, 0.05, 18)
			k.pop_tint()
			k.push_tint(Color(1.0, 0.55, 0.2))
			k.disc("formec_emitter", c + Vector3(0, -0.052, 0), 0.34, 18, false)
			k.pop_tint()
			k.push_tint(K.GUNMETAL)
			for j in 5:
				var zz := lerpf(-0.3, 0.3, j / 4.0)
				k.box("grime_steel", c + Vector3(0, -0.07, zz), Vector3(0.7, 0.02, 0.025))
			k.cyl("grime_steel", c + Vector3(0, -0.09, 0), 0.08, 0.08, 0.03, 10)
			k.pop_tint()
	k.push_tint(Color(0.25, 0.24, 0.23))
	for xs2: float in [-1.0, 1.0]:
		k.beam("grime_steel", Vector3(xs2 * 1.2, by - 0.28, -1.1), Vector3(xs2 * 1.2, by - 0.28, 1.1), 0.08, 0.06, 0.01)
		for zs2: float in [-0.7, 0.7]:
			k.beam("grime_steel", Vector3(xs2 * 1.15, by, zs2), Vector3(xs2 * 1.2, by - 0.27, zs2), 0.05, 0.05, 0.01)
	k.pop_tint()
	# nav lights on the gunwale tips (red port -X, green starboard +X), white strobe aft
	k.push_tint(Color(1.0, 0.15, 0.1))
	k.sphere("glow_blink", Vector3(-30 * u - 0.02, 4 * u, 0.3), Vector3.ONE * 0.04, 3, 6)
	k.pop_tint()
	k.push_tint(Color(0.2, 1.0, 0.3))
	k.sphere("glow_blink", Vector3(30 * u + 0.02, 4 * u, 0.3), Vector3.ONE * 0.04, 3, 6)
	k.pop_tint()
	k.push_tint(Color(1.0, 1.0, 0.95))
	k.sphere("glow_blink", Vector3(0, dy + 0.05, 25 * u - 0.05), Vector3.ONE * 0.035, 3, 6)
	k.pop_tint()
	var light := SpotLight3D.new()
	light.position = Vector3(0, by - 0.1, 0)
	light.rotation_degrees = Vector3(-90, 0, 0)
	light.light_color = Color(1.0, 0.6, 0.3)
	light.light_energy = 3.0
	light.spot_range = 8.0
	light.spot_angle = 50.0
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 60.0
	light.distance_fade_length = 20.0
	return {"fine": f, "visibility_end": 300.0, "extras": [light]}


# =====================================================================================================
# BORNE (AGE): information kiosks of the fortress area (M2_00): a double wedge 0.94 m high standing on its point:
# a ridged canopy over a V-shaped lower body, open on the +-X sides where a red diamond display shows.
# Remake: steel canopy with a drip edge, a V-shaped lower housing on a foot plate, a central display block with
# red diamond screens on both open sides, a keypad, cables into the ground, scuffs and rust.
static func borne(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := _fine(k)
	var m := K.model("BORNE")
	var P := 2
	var u := Model3D.unit_scale
	var style := func(fi: int, col: int, pts: Array, ins: Vector3) -> Dictionary:
		if fi == 2:
			return {"skip": true}   # the display plane: built below
		return {"key": "hull", "tint": K.tone(P, col, 0.45, Color(0.38, 0.4, 0.4), 0.5), "both": true,
			"weather": {"runs": 2, "blotches": 2, "dirt": 0.0, "scuffs": 3, "run_col": K.RUST}}
	var faces := _dress(k, f, rng, m, style)
	for rec in faces:
		K.trims(k, "grime_steel", rec.pts, rec["in"], 0.025, K.GUNMETAL, false)
	# central display block between the wedges, red diamond screens facing +-X
	k.push_tint(Color(0.18, 0.18, 0.19))
	k.box("grime_steel", Vector3(0, 6.5 * u, 0), Vector3(0.12, 7 * u, 14 * u), 0.01)
	k.pop_tint()
	for xs: float in [-1.0, 1.0]:
		var c := Vector3(xs * 0.062, 6.5 * u, 0)
		var dpts := [c + Vector3(0, 3.5 * u, 0), c + Vector3(0, 0, 7 * u * 0.92), c + Vector3(0, -3.5 * u, 0), c + Vector3(0, 0, -7 * u * 0.92)]
		k.push_tint(Color(1.0, 0.18, 0.12))
		K.face(k, "glow_soft", dpts, c - Vector3(xs, 0, 0))
		k.pop_tint()
		f.push(K.up_xf(c + Vector3(xs * 0.004, 0, 0), Vector3(xs, 0, 0)))
		PropKit.keypad(f, 0.0, -0.18, 3, 2, 0.035, rng, 0.0)
		f.pop()
	# foot plate and cables
	k.push_tint(Color(0.3, 0.3, 0.3))
	k.cyl("grime_steel", Vector3(0, 0, 0), 0.16, 0.12, 0.05, 10)
	k.pop_tint()
	PropKit.cable(f, Vector3(0.05, 0.03, 0.05), Vector3(0.6, 0.0, 0.4), 0.015, 0.02)
	PropKit.ground_dirt(f, Vector3.ZERO, 0.6, rng)
	var light := K.omni(Vector3(0, 0.45, 0), Color(1.0, 0.25, 0.15), 0.25, 1.6, 25.0)
	return {"fine": f, "visibility_end": 200.0, "extras": [light]}


# =====================================================================================================
# BALANCE (AGE): a pyramid hanging 1.9 m up in the fortress area (M2_00), its apex pointing forward (-Z) and a
# red square base behind. Remake: an armoured sentry probe: faceted plated nose with a sensor eye at the apex,
# a red-hot thruster grille in the base plate, stabiliser fins, antenna whips, scorch round the exhaust.
static func balance(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := _fine(k)
	var m := K.model("BALANCE")
	var P := 2
	var u := Model3D.unit_scale
	var style := func(fi: int, col: int, pts: Array, ins: Vector3) -> Dictionary:
		if fi == 4:   # the base: thruster plate
			return {"key": "soot", "tint": Color(0.18, 0.16, 0.15)}
		return {"key": "hull", "tint": K.tone(P, col, 0.45, Color(0.42, 0.44, 0.42), 0.45), "panel": "plates", "pitch": 0.25,
			"weather": {"runs": 1, "blotches": 2, "dirt": 0.0, "scuffs": 2, "run_col": K.RUST}}
	var faces := _dress(k, f, rng, m, style)
	for rec in faces:
		K.trims(k, "grime_steel", rec.pts, rec["in"], 0.02, K.GUNMETAL, false)
	# thruster grille glowing in the base (z = 0.625)
	var bz := 10 * u + 0.004
	k.push_tint(Color(1.0, 0.25, 0.08))
	k.quad("formec_emitter", Vector3(-0.22, -0.22, bz), Vector3(0.22, -0.22, bz), Vector3(0.22, 0.22, bz), Vector3(-0.22, 0.22, bz))
	k.pop_tint()
	k.push_tint(K.GUNMETAL)
	for i in 6:
		var y := lerpf(-0.2, 0.2, i / 5.0)
		k.box("grime_steel", Vector3(0, y, bz + 0.015), Vector3(0.46, 0.02, 0.03))
	k.pop_tint()
	# sensor eye at the apex
	k.push_tint(Color(1.0, 0.2, 0.1))
	k.sphere("glow", Vector3(0, 0, 0.02), Vector3.ONE * 0.035, 4, 8)
	k.pop_tint()
	k.sphere("grimy_glass", Vector3(0, 0, 0.015), Vector3.ONE * 0.05, 4, 8)
	# fins and whips
	k.push_tint(Color(0.3, 0.31, 0.3))
	for xs: float in [-1.0, 1.0]:
		k.beam("hull", Vector3(xs * 0.3, 0, 0.45), Vector3(xs * 0.48, 0, 0.62), 0.03, 0.2, 0.01)
	k.rod("grime_steel", Vector3(0.15, 0.3, 0.5), Vector3(0.22, 0.7, 0.62), 0.006, 4)
	k.rod("grime_steel", Vector3(-0.12, 0.3, 0.55), Vector3(-0.15, 0.55, 0.66), 0.005, 4)
	k.pop_tint()
	var light := K.omni(Vector3(0, 0, 0.9), Color(1.0, 0.35, 0.15), 0.4, 2.5, 30.0)
	return {"fine": f, "visibility_end": 220.0, "extras": [light]}
