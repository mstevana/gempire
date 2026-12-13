extends RefCounted
## Doors, gates and every other model the original changes shape with a morph (op 28 morph_setup,
## WorldObj.set_morph_frame). "Door-art mode": each replacement carries the rig script
## scripts/art/morph_art.gd; the static part of the model is `Detail`, the moving parts are MeshInstance3D
## children of Detail posed from the morph t (0 = source model, 1 = destination model). The root keeps the
## blockout hull, which set_morph_frame rewrites per frame, so collision is still exactly the original's.
##
## Each pair builds twice from the same method: the source model's scene rests at t = 0, the destination
## model's scene (the store template the morph reads its target from) rests at t = 1.
## Motions follow the original morph but move like real mechanisms (rotations about hinges instead of the
## original's straight-line vertex blend; telescoping or folding where the original shrinks a face).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const Mats := preload("res://scripts/art/materials.gd")
const ArtBuilder := preload("res://scripts/art/art_builder.gd")
const City := preload("res://scripts/art/models_city.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")

const MORPH_SCRIPT := "res://scripts/art/morph_art.gd"
const U := 1.0 / 16.0

## source model -> destination model of every op-28 morph in MONDE1/2/4 (the flora morphs are handled by
## models_flora.gd: those replacements are static and sway in the shader instead).
const PAIRS := {
	"PORTE": "PORTE01", "PORTE3": "PORTE4", "GRPORTE": "GRPORTE1", "PORTAI01": "PORTAI02",
	"BLIND01": "BLIND02", "MEDIBL01": "MEDIBL02", "TABLE": "TABLE01", "MUR": "MURA",
	"BALANCE": "BALANC01", "PONT00": "PONT01", "GENER01": "GENER02", "PLANCA02": "PLANCA01",
}

## the planet-4 plants that morph (rigs built by models_flora.gd)
const FLORA_PAIRS := {"GRASS": "GRASS1", "PLANT": "PLANT1", "PLANTE": "PLANTE1", "VERDUR": "VERDUR1", "ANEMONE": "ANEMONE1"}

const MODELS := {
	"PORTE": "porte", "PORTE01": "porte",
	"PORTE3": "porte3", "PORTE4": "porte3",
	"GRPORTE": "grporte", "GRPORTE1": "grporte",
	"PORTAI01": "portai", "PORTAI02": "portai",
	"BLIND01": "blind", "BLIND02": "blind",
	"MEDIBL01": "medibl", "MEDIBL02": "medibl",
	"TABLE": "table", "TABLE01": "table",
	"MUR": "mur", "MURA": "mur",
	"BALANCE": "balance", "BALANC01": "balance",
	"PONT00": "pont", "PONT01": "pont",
	"GENER01": "gener", "GENER02": "gener",
	"PLANCA02": "planca", "PLANCA01": "planca",
}


# ----------------------------------------------------------------------------------------- rig helpers

static func _src_of(model: String) -> String:
	if PAIRS.has(model):
		return model
	for s in PAIRS:
		if PAIRS[s] == model:
			return s
	return model


## Save options for a rigged model: parts go under Detail, the root gets the rig script and its metas.
## `pair` = [src, dst] when the pair isn't in PAIRS (models_flora.gd uses this too).
static func _rig(rng: RandomNumberGenerator, parts: Array, opts := {}, pair: Array = []) -> Dictionary:
	var model := String(rng.get_meta("model"))
	if pair.is_empty():
		var s := _src_of(model)
		pair = [s, PAIRS[s]]
	var o := {"detail_extras": parts, "script": MORPH_SCRIPT,
		"metas": {"morph_pair": pair, "morph_rest": 0.0 if model == pair[0] else 1.0}}
	o.merge(opts)
	return o


## A moving part: its own mesh (art/meshes/<file>.res, shared by the pair) + a motion spec (morph_art.gd).
static func _part(name: String, k: MeshKit, spec: Dictionary, file: String, glow := false, lods := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	# lods = false for parts built squashed and stretched by the rig (a LOD made at the squashed size would
	# collapse folds that the stretch makes big)
	var mesh := k.commit(Mats.all(), lods and not glow)
	ArtBuilder.save_mesh(mesh, file + ".res")
	mi.mesh = mesh
	mi.set_meta("morph", spec)
	if glow:
		mi.set_meta("glow", true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A transform-only node of the rig (for two-stage motions: the child moves inside it).
static func _pivot(name: String, spec: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.set_meta("morph", spec)
	return n


## Convex plate: polygon `pts` (Vector2 in the XY plane) extruded from z0 to z1.
static func _plate(k: MeshKit, key: String, pts: Array, z0: float, z1: float, e := -1.0) -> void:
	var n := pts.size()
	var c := Vector3.ZERO
	for p in pts:
		c += Vector3(p.x, p.y, (z0 + z1) * 0.5)
	c /= n
	for i in range(1, n - 1):
		k.tri_out(key, _v(pts[0], z0), _v(pts[i], z0), _v(pts[i + 1], z0), c, e)
		k.tri_out(key, _v(pts[0], z1), _v(pts[i], z1), _v(pts[i + 1], z1), c, e)
	for i in n:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		k.tri_out(key, _v(a, z0), _v(b, z0), _v(b, z1), c, 1.0)
		k.tri_out(key, _v(a, z0), _v(b, z1), _v(a, z1), c, 1.0)


static func _v(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)


## Ribs parallel to the edge a->b (2D, XY plane), at distances `ds` inside the polygon, on the face at z.
static func _ribs(k: MeshKit, key: String, poly: Array, a: Vector2, b: Vector2, ds: Array, z: float, w: float, d: float) -> void:
	var e := (b - a).normalized()
	var n := Vector2(-e.y, e.x)
	var c := Vector2.ZERO
	for p in poly:
		c += p
	c /= poly.size()
	if n.dot(c - a) < 0.0:
		n = -n
	for dist in ds:
		var p0: Vector2 = a + n * float(dist) - e * 10.0
		var p1: Vector2 = a + n * float(dist) + e * 10.0
		for seg in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([p0, p1]), PackedVector2Array(poly)):
			if seg.size() < 2 or seg[0].distance_to(seg[seg.size() - 1]) < 0.05:
				continue
			var s0: Vector2 = seg[0] + e * 0.015 * signf((seg[seg.size() - 1] - seg[0]).dot(e))
			var s1: Vector2 = seg[seg.size() - 1] - e * 0.015 * signf((seg[seg.size() - 1] - seg[0]).dot(e))
			k.beam(key, _v(s0, z), _v(s1, z), w, d, 0.004, Vector3.FORWARD)


# =====================================================================================================
# GRPORTE: the 2.9 x 3.3 m arrival-hall gate (MAIMAIRE). Cyan (EGA 3) steel frame, green (EGA 2) curtain
# that the original shrinks up to a 19 cm strip under the lintel. Remade as a stacking slat shutter: the
# slats rise as one curtain; each one tips flat as it reaches the housing and stacks inside it.
static func grporte(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := ArchKit.kit()
	var frame_col := Parts.ega(3).lerp(Color(0.42, 0.47, 0.48), 0.35)
	var door_col := Parts.ega(2).lerp(Color(0.38, 0.44, 0.36), 0.3)
	var W := 23 * U
	var IW := 18 * U
	var H := 53 * U
	var D := 5 * U
	var HB := 2.55          # bottom of the shutter housing
	var zc := -0.2          # curtain plane
	# posts + lintel (blockout faces: EGA 3)
	k.push_tint(frame_col)
	for s: float in [-1.0, 1.0]:
		k.box("paint_panel", Vector3(s * (W + IW) * 0.5, H * 0.5, -D * 0.5), Vector3(W - IW, H, D), 0.02)
		# base shoe
		k.push_tint(Parts.DARK_STEEL)
		k.box("paint", Vector3(s * (W + IW) * 0.5, 0.12, -D * 0.5), Vector3(W - IW + 0.06, 0.24, D + 0.06), 0.015)
		k.pop_tint()
	k.box("paint_panel", Vector3(0, (H + 3.0) * 0.5, -D * 0.5), Vector3(2 * IW + 0.02, H - 3.0, D), 0.02)
	k.pop_tint()
	# shutter housing: the green strip the original keeps under the lintel when open
	k.push_tint(door_col.darkened(0.12))
	k.box("paint_panel", Vector3(0, (HB + 3.0) * 0.5, -0.19), Vector3(2 * IW, 3.0 - HB, 0.38), 0.02)
	k.pop_tint()
	k.push_tint(Parts.DARK_STEEL)
	k.box("paint", Vector3(0, HB + 0.02, -0.19), Vector3(2 * IW, 0.04, 0.4), 0.01)
	k.pop_tint()
	k.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.381)))
	Parts.hazard_strip(k, -IW + 0.05, HB + 0.07, 2 * IW - 0.1, 0.1, 0.0, 0.15)
	Parts.bolts(k, Vector3(-IW + 0.08, 2.92, 0.0), Vector3(IW - 0.08, 2.92, 0.0), 12, 0.012)
	k.pop()
	# guide channels on the inner post faces (the slats run between the flanges)
	k.push_tint(Parts.DARK_STEEL)
	for s: float in [-1.0, 1.0]:
		k.box("steel", Vector3(s * (IW - 0.035), HB * 0.5, zc - 0.03), Vector3(0.07, HB, 0.012), 0.003)
		k.box("steel", Vector3(s * (IW - 0.035), HB * 0.5, zc + 0.03), Vector3(0.07, HB, 0.012), 0.003)
		k.box("steel", Vector3(s * (IW - 0.004), HB * 0.5, zc), Vector3(0.008, HB, 0.07), 0.0)
	k.pop_tint()
	# front face of the frame: bolt rows, lamps, a card reader
	k.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -D - 0.001)))
	for s: float in [-1.0, 1.0]:
		var x := s * (W + IW) * 0.5
		Parts.bolts(k, Vector3(x, 0.3, -0.012), Vector3(x, 3.1, -0.012), 10, 0.013)
	Parts.wall_lamp(k, -(W + IW) * 0.5, 3.18, Color(1.0, 0.62, 0.15))
	Parts.wall_lamp(k, (W + IW) * 0.5, 3.18, Color(1.0, 0.62, 0.15))
	Parts.sign_plate(k, (W + IW) * 0.5, 1.3, 0.18, 0.26, Color(0.25, 0.26, 0.28), Color(0.2, 1.0, 0.4))
	# detail pass (2026-10-03): dirt up the posts, rust from the bolts, soot over the lamps, keypad + conduit,
	# a stencilled bay number on the lintel
	for sx: float in [-1.0, 1.0]:
		var x := sx * (W + IW) * 0.5
		k.push(Transform3D(Basis.IDENTITY, Vector3(0, 0.24, 0)))
		ArchKit.base_stain(k, rng, "paint_panel", frame_col, ArchKit.DIRT, x - 0.15, x + 0.15, 0.7, 0.003, 0.85)
		k.pop()
		ArchKit.streaks(k, rng, "paint_panel", frame_col, ArchKit.RUST, x - 0.12, x + 0.12, 2.95, 1.4, 2, 0.007, 0.8)
		ArchKit.smudge(k, rng, "paint_panel", frame_col, ArchKit.SOOT, x, 3.28, 0.18, 0.1, 0.011, 0.7)
	k.pop()
	f.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -D - 0.001)))
	ArchKit.keypad(f, -(W + IW) * 0.5, 1.25, 0.0)
	ArchKit.conduit(f, [Vector3(-(W + IW) * 0.5 + 0.1, 1.1, 0.03), Vector3(-(W + IW) * 0.5 + 0.1, 0.1, 0.03)], 0.016, Color(0.25, 0.26, 0.26))
	ArchKit.stencil_digits(f, "01", -0.26, 3.05, 0.2, 0.005)
	f.pop()
	# threshold plate
	k.push_tint(Parts.STEEL)
	k.box("steel", Vector3(0, 0.012, -0.15), Vector3(2 * IW, 0.024, 0.5), 0.004)
	k.pop_tint()

	# slats (top = 0)
	var parts := []
	var n := 11
	var y0 := 1 * U
	var h := (HB - y0) / n
	var ys_top := 2.95
	var gap := 0.026
	var far := (ys_top - (n - 1) * gap) - (y0 + h * 0.5)   # distance the bottom slat travels
	for i in n:
		var yc := HB - (i + 0.5) * h
		var dist := (ys_top - i * gap) - yc
		var ti := dist / far
		var tr0 := maxf(ti - 0.12 / far, 0.0)
		var sk := ArchKit.kit()
		sk.push_tint(door_col.darkened(rng.randf_range(0.0, 0.06)))
		sk.box("paint", Vector3(0, yc, zc), Vector3(2 * IW - 0.03, h - 0.008, 0.03), 0.006)
		sk.pop_tint()
		sk.push_tint(door_col.darkened(0.18))
		for r in [-0.25, 0.25]:
			sk.box("paint", Vector3(0, yc + r * h, zc - 0.019), Vector3(2 * IW - 0.12, 0.025, 0.012), 0.004)
		sk.pop_tint()
		if rng.randf() < 0.45:
			# grime / scuffs on the slat face (front = -Z)
			sk.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, zc - 0.019)))
			ArchKit.smudge(sk, rng, "paint", door_col, ArchKit.SOOT, rng.randf_range(-0.8, 0.8), yc, rng.randf_range(0.2, 0.4), h * 0.4, 0.0, 0.6)
			sk.pop()
		if i == 5:
			# vision slots
			for j in 3:
				sk.push_tint(Color(0.05, 0.06, 0.06))
				sk.box("glass", Vector3(-0.5 + j * 0.5, yc, zc - 0.016), Vector3(0.28, h * 0.35, 0.006), 0.0)
				sk.pop_tint()
		if i == n - 1:
			sk.push_tint(Parts.STEEL)
			sk.box("steel", Vector3(0, y0 + 0.02, zc), Vector3(2 * IW - 0.03, 0.04, 0.05), 0.006)
			sk.box("steel", Vector3(0, y0 + 0.12, zc - 0.035), Vector3(0.3, 0.03, 0.03), 0.006)
			sk.pop_tint()
			sk.push_tint(Parts.RUBBER)
			sk.box("rubber", Vector3(0, y0 * 0.5, zc), Vector3(2 * IW - 0.05, y0, 0.04), 0.004)
			sk.pop_tint()
			sk.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, zc - 0.026)))
			Parts.hazard_strip(sk, -IW + 0.1, y0 + 0.045, 2 * IW - 0.2, 0.09, 0.0, 0.14)
			sk.pop()
		var slat := _part("Plate", sk, {"pivot": Vector3(0, yc, zc), "axis": Vector3.RIGHT, "angle": -PI * 0.5,
			"span": Vector2(tr0, ti)}, "grporte_slat%d" % i)
		var carrier := _pivot("Slat%d" % i, {"move": Vector3(0, dist, 0), "span": Vector2(0, ti)})
		carrier.add_child(slat)
		parts.append(carrier)
	parts.append(ArchKit.fine(f, rng, 60.0))
	return _rig(rng, parts, {"visibility_end": 300.0})


# =====================================================================================================
# PORTE3: 2.25 x 2.19 m house door (MAISON). Light-red posts (EGA 12), magenta lintel (13) and four yellow
# (14) triangular leaves meeting in the middle; opening, each leaf folds back into its edge of the frame
# (the original shrinks each triangle onto its base). Leaves are pleated so the fold reads.
static func porte3(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := ArchKit.kit()
	var OW := 18 * U
	var IW := 15 * U
	var IH := 30 * U
	var H := 35 * U
	var D := 4 * U
	var post_col := Parts.ega(12).lerp(Color(0.5, 0.42, 0.4), 0.35)
	var lint_col := Parts.ega(13).lerp(Color(0.52, 0.46, 0.52), 0.4)
	k.push_tint(post_col)
	for s: float in [-1.0, 1.0]:
		k.box("paint_panel", Vector3(s * (OW + IW) * 0.5, IH * 0.5, -D * 0.5), Vector3(OW - IW, IH, D), 0.015)
	k.pop_tint()
	k.push_tint(lint_col)
	k.box("paint_panel", Vector3(0, (IH + H) * 0.5, -D * 0.5), Vector3(2 * OW, H - IH, D), 0.015)
	k.pop_tint()
	# rubber lining of the opening and the leaf seat
	k.push_tint(Parts.RUBBER)
	for s: float in [-1.0, 1.0]:
		k.box("rubber", Vector3(s * (IW - 0.012), IH * 0.5, -0.12), Vector3(0.024, IH, 0.14), 0.0)
	k.box("rubber", Vector3(0, IH - 0.012, -0.12), Vector3(2 * IW, 0.024, 0.14), 0.0)
	k.pop_tint()
	k.push_tint(Parts.STEEL)
	k.box("steel", Vector3(0, 0.01, -0.12), Vector3(2 * OW, 0.02, 0.34), 0.004)
	k.pop_tint()
	# front: bolts, a status lamp, a keypad
	k.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -D - 0.001)))
	for s: float in [-1.0, 1.0]:
		Parts.bolts(k, Vector3(s * (OW + IW) * 0.5, 0.15, -0.012), Vector3(s * (OW + IW) * 0.5, IH - 0.1, -0.012), 7, 0.011)
	Parts.bolts(k, Vector3(-OW + 0.1, (IH + H) * 0.5, -0.012), Vector3(OW - 0.1, (IH + H) * 0.5, -0.012), 9, 0.011)
	k.push_tint(Color(0.2, 0.21, 0.22))
	k.box("plastic", Vector3(-(OW + IW) * 0.5, 1.15, 0.015), Vector3(0.09, 0.16, 0.03), 0.006)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.5, 0.15))
	k.box("glow_soft", Vector3(-(OW + IW) * 0.5, 1.19, 0.031), Vector3(0.05, 0.03, 0.004), 0.0)
	k.pop_tint()
	k.push_tint(Color(0.3, 1.0, 0.4))
	k.box("glow", Vector3(0, (IH + H) * 0.5 + 0.04, 0.012), Vector3(0.3, 0.025, 0.012), 0.0)
	k.pop_tint()
	# detail pass (2026-10-03): dirt up the posts, rust under the lintel bolts, a scuffed lintel, the keypad's cable
	for sx: float in [-1.0, 1.0]:
		var x := sx * (OW + IW) * 0.5
		ArchKit.base_stain(k, rng, "paint_panel", post_col, ArchKit.DIRT, x - 0.09, x + 0.09, 0.6, 0.005, 0.85)
		ArchKit.streaks(k, rng, "paint_panel", post_col, ArchKit.RUST, x - 0.07, x + 0.07, IH - 0.05, 0.9, 1, 0.009, 0.75)
	ArchKit.streaks(k, rng, "paint_panel", lint_col, ArchKit.WATER, -OW + 0.15, OW - 0.15, H - 0.04, 0.25, 6, 0.005, 0.7)
	k.pop()
	f.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -D - 0.001)))
	f.push_tint(Color(0.07, 0.07, 0.075))
	f.tube("rubber", [Vector3(-(OW + IW) * 0.5, 1.07, 0.012), Vector3(-(OW + IW) * 0.5 + 0.03, 0.8, 0.014), Vector3(-(OW + IW) * 0.5 + 0.04, 0.02, 0.014)], [0.008, 0.008, 0.008], 5, false)
	f.pop_tint()
	f.pop()

	var leaf_col := Parts.ega(14).lerp(Color(0.7, 0.6, 0.35), 0.25)
	# [polygon (U), base edge a, b (U), scale pivot, scale, z]
	var leaves := [
		["Bottom", [Vector2(-15, 0), Vector2(15, 0), Vector2(0, 16)], Vector2(-15, 0), Vector2(15, 0), Vector3(0, 0, 0), Vector3(1, 0.03, 1), -0.2],
		["Top", [Vector2(0, 14), Vector2(-15, 30), Vector2(15, 30)], Vector2(-15, 30), Vector2(15, 30), Vector3(0, IH, 0), Vector3(1, 0.03, 1), -0.2],
		["Right", [Vector2(15, 30), Vector2(15, 0), Vector2(-1, 15)], Vector2(15, 0), Vector2(15, 30), Vector3(IW, 0, 0), Vector3(0.03, 1, 1), -0.155],
		["Left", [Vector2(1, 15), Vector2(-15, 0), Vector2(-15, 30)], Vector2(-15, 0), Vector2(-15, 30), Vector3(-IW, 0, 0), Vector3(0.03, 1, 1), -0.155],
	]
	var parts := []
	for L in leaves:
		var poly := []
		for p in L[1]:
			poly.append(p * U)
		var z: float = L[6]
		var lk := ArchKit.kit()
		lk.push_tint(leaf_col)
		_plate(lk, "paint", poly, z - 0.022, z + 0.022)
		lk.pop_tint()
		# pleats (alternating dark / yellow ribs parallel to the base) and a dark tip band
		var a: Vector2 = L[2] * U
		var b: Vector2 = L[3] * U
		var ds := []
		for j in 7:
			ds.append(0.07 + j * 0.12)
		for j in ds.size():
			lk.push_tint(Parts.RUBBER if j % 2 == 0 else leaf_col.darkened(0.15))
			_ribs(lk, "paint", poly, a, b, [ds[j]], z - 0.028, 0.035, 0.012)
			lk.pop_tint()
		var cen := Vector2.ZERO
		for p in poly:
			cen += p
		cen /= poly.size()
		lk.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, z - 0.026)))
		ArchKit.smudge(lk, rng, "paint", leaf_col, ArchKit.DIRT, -cen.x, cen.y, 0.22, 0.18, 0.0, 0.55)
		lk.pop()
		var pv: Vector3 = L[4]
		pv.z = z
		parts.append(_part(L[0], lk, {"pivot": pv, "scale": L[5], "ease": 0.8}, "porte3_%s" % String(L[0]).to_lower()))
	parts.append(ArchKit.fine(f, rng, 50.0))
	return _rig(rng, parts, {"visibility_end": 250.0})


# =====================================================================================================
# PORTE: 2.25 x 2.06 m triangular house door (MAISNEW, customs). Three kite-shaped leaves (light blue 9 at
# the bottom, light cyan 11 at the sides) meet in the middle; the original grows a cyan (3) triangle from the
# centre until only a thin band of each leaf is left. Remade as a triangular iris: each pleated leaf folds
# into its edge of an A-frame, a cyan light line runs round the opening.
static func porte(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := ArchKit.kit()
	var D := 3 * U
	var B0 := Vector2(-18, 0) * U
	var B1 := Vector2(18, 0) * U
	var A := Vector2(0, 33) * U
	var frame_col := Parts.DARK_STEEL.lerp(Parts.ega(3), 0.3)
	var jw := 3.2 * U
	# A-frame jambs along the two slanted edges + a threshold
	k.push_tint(frame_col)
	for e in [[B0, A], [B1, A]]:
		var p0: Vector2 = e[0]
		var p1: Vector2 = e[1]
		var dir := (p1 - p0).normalized()
		var inn := Vector2(-dir.y, dir.x)
		if inn.dot(Vector2(0, 0.6) - p0) < 0.0:
			inn = -inn
		var a := p0 + inn * jw * 0.5
		var b := p1 + inn * jw * 0.5
		k.beam("paint_panel", _v(a - dir * 0.05, -D * 0.5), _v(b + dir * 0.1, -D * 0.5), jw, D, 0.012, Vector3.FORWARD)
	k.pop_tint()
	k.push_tint(Parts.DARK_STEEL)
	k.box("paint", Vector3(0, 0.02, -D * 0.5), Vector3(2 * 18 * U, 0.04, D + 0.06), 0.006)
	k.box("paint", Vector3(0, A.y + 0.02, -D * 0.5), Vector3(0.22, 0.12, D + 0.04), 0.01)
	k.pop_tint()
	# cyan light line round the opening (EGA 3: the original's opening colour)
	k.push_tint(Color(0.25, 0.95, 1.0))
	for e in [[B0, A], [B1, A]]:
		var p0: Vector2 = e[0]
		var p1: Vector2 = e[1]
		var dir := (p1 - p0).normalized()
		var inn := Vector2(-dir.y, dir.x)
		if inn.dot(Vector2(0, 0.6) - p0) < 0.0:
			inn = -inn
		k.beam("glow_soft", _v(p0 + inn * (jw + 0.004) + dir * 0.05, -D - 0.004), _v(p1 + inn * (jw + 0.004) - dir * 0.42, -D - 0.004), 0.02, 0.008, 0.0, Vector3.FORWARD)
	k.pop_tint()
	# bolts on the jambs
	for e in [[B0, A], [B1, A]]:
		var p0: Vector2 = e[0]
		var p1: Vector2 = e[1]
		var dir := (p1 - p0).normalized()
		var inn := Vector2(-dir.y, dir.x)
		if inn.dot(Vector2(0, 0.6) - p0) < 0.0:
			inn = -inn
		k.push_tint(Parts.STEEL)
		for j in 7:
			var p := p0.lerp(p1, (j + 0.5) / 7.0) + inn * jw * 0.5
			k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), _v(p, -D - 0.012)))
			k.cyl("steel", Vector3.ZERO, 0.011, 0.009, 0.012, 6, true, false)
			k.pop()
		k.pop_tint()

	var blue := Parts.ega(9).lerp(Color(0.5, 0.55, 0.62), 0.15)
	var cyan := Parts.ega(11).lerp(Color(0.55, 0.62, 0.62), 0.12)
	var z := -0.1
	var el := Vector2(18, 33).normalized()
	var er := Vector2(-18, 33).normalized()
	# [name, polygon (U), base edge a, b, colour, pivot, frame, scale, z offset]
	var leaves := [
		["Bottom", [Vector2(-18, 0), Vector2(18, 0), Vector2(1, 14), Vector2(-1, 14)], Vector2(-18, 0), Vector2(18, 0), blue,
			Vector3(0, 0, z), Basis.IDENTITY, Vector3(1, 0.04, 1), 0.0],
		["Left", [Vector2(-1, 14), Vector2(0, 16), Vector2(0, 33), Vector2(-18, 0)], Vector2(-18, 0), Vector2(0, 33), cyan,
			Vector3(B0.x, B0.y, z), Basis(Vector3(el.x, el.y, 0), Vector3(el.y, -el.x, 0), Vector3(0, 0, 1)), Vector3(1, 0.04, 1), 0.012],
		["Right", [Vector2(0, 33), Vector2(18, 0), Vector2(1, 14), Vector2(0, 16)], Vector2(18, 0), Vector2(0, 33), cyan,
			Vector3(B1.x, B1.y, z), Basis(Vector3(er.x, er.y, 0), Vector3(er.y, -er.x, 0), Vector3(0, 0, 1)), Vector3(1, 0.04, 1), 0.024],
	]
	var parts := []
	for L in leaves:
		var poly := []
		for p in L[1]:
			poly.append(p * U)
		var zz: float = z + float(L[8])
		var lk := ArchKit.kit()
		lk.push_tint(L[4])
		_plate(lk, "paint_panel", poly, zz - 0.012, zz + 0.012)
		lk.pop_tint()
		var ds := []
		for j in 6:
			ds.append(0.1 + j * 0.13)
		for j in ds.size():
			lk.push_tint((L[4] as Color).darkened(0.25) if j % 2 == 0 else Parts.DARK_STEEL)
			_ribs(lk, "paint", poly, L[2] * U, L[3] * U, [ds[j]], zz - 0.018, 0.03, 0.01)
			lk.pop_tint()
		# dark seal strips along the inner edges (where the leaves meet)
		lk.push_tint(Parts.RUBBER)
		for i in poly.size():
			var ea: Vector2 = poly[i]
			var eb: Vector2 = poly[(i + 1) % poly.size()]
			var base_a: Vector2 = L[2] * U
			var base_b: Vector2 = L[3] * U
			if (ea.is_equal_approx(base_a) and eb.is_equal_approx(base_b)) or (ea.is_equal_approx(base_b) and eb.is_equal_approx(base_a)):
				continue
			if ea.distance_to(eb) < 0.05:
				continue
			var c := Vector2.ZERO
			for p in poly:
				c += p
			c /= poly.size()
			var ea2 := ea.lerp(c, 0.04)
			var eb2 := eb.lerp(c, 0.04)
			lk.beam("rubber", _v(ea2, zz - 0.016), _v(eb2, zz - 0.016), 0.03, 0.012, 0.004, Vector3.FORWARD)
		lk.pop_tint()
		var pv: Vector3 = L[5]
		pv.z = zz
		parts.append(_part(L[0], lk, {"pivot": pv, "frame": L[6], "scale": L[7], "ease": 0.8}, "porte_%s" % String(L[0]).to_lower()))
	# lock hub where the three leaves meet (the original's small cyan triangle), gone once they start folding
	var hk := ArchKit.kit()
	hk.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 15 * U, z - 0.02)))
	hk.push_tint(Parts.DARK_STEEL)
	hk.cyl("steel", Vector3.ZERO, 0.075, 0.06, 0.03, 3)
	hk.pop_tint()
	hk.pop()
	var hub := _part("Hub", hk, {"show": Vector2(0.0, 0.06)}, "porte_hub")
	var gk := ArchKit.kit()
	gk.push_tint(Color(0.25, 0.95, 1.0))
	gk.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 15 * U, z - 0.051)))
	gk.cyl("glow", Vector3.ZERO, 0.03, 0.02, 0.006, 3)
	gk.pop()
	gk.pop_tint()
	hub.add_child(_part("Lens", gk, {}, "porte_lens", true))
	parts.append(hub)
	# detail pass (2026-10-03): dirt up the jamb feet, a worn hazard band on the threshold
	f.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.044, -D * 0.5)))
	Parts.hazard_strip(f, -0.9, -0.05, 1.8, 0.1, 0.0, 0.14)
	f.pop()
	parts.append(ArchKit.fine(f, rng, 50.0))
	return _rig(rng, parts, {"visibility_end": 250.0})


# =====================================================================================================
# PORTAI01: Tiph-Ether double gate, two 2.7 x 1.9 m leaves (red top 4, cyan faces 11 / 10, blue and brown
# edges) that swing 90 degrees out (-Z) about hinges at x = +-3 m. Bronze frames, jade glazed panels,
# glyph medallions with teal inlay, red glazed copings with finials.
static func portai(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var jade := Parts.ega(11).lerp(Color(0.3, 0.55, 0.5), 0.45)
	var jade_b := Parts.ega(10).lerp(Color(0.35, 0.55, 0.4), 0.45)
	var red := Parts.ega(4).lerp(Color(0.55, 0.25, 0.2), 0.25)
	var H := 30 * U
	# hinge pins and stone footings (static)
	for s: float in [-1.0, 1.0]:
		k.push_tint(City.STONE)
		k.box("rock", Vector3(s * 3.02, 0.06, 0), Vector3(0.3, 0.12, 0.3), 0.02)
		k.pop_tint()
		k.push_tint(City.BRONZE)
		k.rod("steel", Vector3(s * 3.0, 0.1, 0), Vector3(s * 3.0, H + 0.08, 0), 0.035, 10)
		k.sphere("steel", Vector3(s * 3.0, H + 0.1, 0), Vector3.ONE * 0.05, 5, 10)
		k.pop_tint()
	var parts := []
	for s: float in [-1.0, 1.0]:
		var lk := ArchKit.kit()
		var x0 := s * 7 * U
		var x1 := s * 2.96
		var xa := minf(x0, x1)
		var xb := maxf(x0, x1)
		var w := xb - xa
		# bronze frame: stiles, rails
		lk.push_tint(City.BRONZE)
		lk.box("steel", Vector3(xa + 0.06, H * 0.5, 0), Vector3(0.12, H - 0.02, 0.2), 0.015)
		lk.box("steel", Vector3(xb - 0.06, H * 0.5, 0), Vector3(0.12, H - 0.02, 0.2), 0.015)
		for y in [0.1, 0.95, H - 0.14]:
			lk.box("steel", Vector3((xa + xb) * 0.5, y, 0), Vector3(w - 0.1, 0.12, 0.18), 0.015)
		lk.pop_tint()
		# jade glazed panels (two tiers) both faces
		for tier in [[0.16, 0.89], [1.01, H - 0.2]]:
			var n := 3
			for i in n:
				var u0 := xa + 0.12 + i * (w - 0.24) / n
				var u1 := u0 + (w - 0.24) / n
				lk.push_tint(jade.darkened(rng.randf_range(0.0, 0.1)))
				lk.box("chitin", Vector3((u0 + u1) * 0.5, (tier[0] + tier[1]) * 0.5, -0.02), Vector3(u1 - u0 - 0.03, tier[1] - tier[0] - 0.03, 0.08), 0.02)
				lk.pop_tint()
				lk.push_tint(jade_b.darkened(rng.randf_range(0.0, 0.1)))
				lk.box("chitin", Vector3((u0 + u1) * 0.5, (tier[0] + tier[1]) * 0.5, 0.03), Vector3(u1 - u0 - 0.03, tier[1] - tier[0] - 0.03, 0.06), 0.02)
				lk.pop_tint()
				# raised boss with a teal glyph ring on the front
				var cy: float = (tier[0] + tier[1]) * 0.5
				lk.push_tint(City.BRONZE)
				lk.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3((u0 + u1) * 0.5, cy, -0.06)))
				lk.cyl("steel", Vector3.ZERO, 0.1, 0.07, 0.04, 14)
				lk.pop()
				lk.pop_tint()
				lk.push_tint(City.INLAY)
				lk.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3((u0 + u1) * 0.5, cy, -0.101)))
				for j in 8:
					var a := j * TAU / 8.0
					lk.box("glow_soft", Vector3(cos(a) * 0.06, 0.0, sin(a) * 0.06), Vector3(0.018, 0.004, 0.018), 0.0)
				lk.pop()
				lk.pop_tint()
		# studs along the rails
		lk.push_tint(City.BRONZE.lightened(0.1))
		for y in [0.1, 0.95, H - 0.14]:
			for i in 9:
				var p := Vector3(xa + 0.2 + i * (w - 0.4) / 8.0, y, -0.095)
				lk.sphere("steel", p, Vector3(0.022, 0.022, 0.012), 3, 6)
		lk.pop_tint()
		# red glazed coping with finials (the original's red top face)
		lk.push_tint(red)
		lk.box("chitin", Vector3((xa + xb) * 0.5, H + 0.02, 0), Vector3(w + 0.02, 0.07, 0.26), 0.025)
		lk.pop_tint()
		for i in 4:
			City._finial(lk, Vector3(xa + 0.3 + i * (w - 0.6) / 3.0, H + 0.05, 0), 0.5, red.lightened(0.1))
		# hinge knuckles at the outer end, lock plate at the inner end
		lk.push_tint(City.BRONZE)
		for y in [0.3, 1.0, 1.6]:
			lk.cyl("steel", Vector3(s * 3.0, y - 0.08, 0), 0.06, 0.06, 0.16, 10)
		lk.box("steel", Vector3(x0 + s * 0.05, 0.95, -0.11), Vector3(0.14, 0.3, 0.03), 0.01)
		lk.pop_tint()
		parts.append(_part("LeafR" if s > 0 else "LeafL", lk, {"pivot": Vector3(s * 3.0, 0, 0), "axis": Vector3.UP,
			"angle": -s * PI * 0.5, "ease": 1.2}, "portai_leaf_%s" % ("r" if s > 0 else "l")))
	# detail pass (2026-10-03): dust heaped round the hinge footings (outside the leaves' sweep)
	for s: float in [-1.0, 1.0]:
		k.push_tint(ArchKit.GROUND.darkened(0.08))
		k.push(Transform3D(Basis.IDENTITY, Vector3(s * 3.2, -0.02, 0.0)))
		k.lathe("sand", [Vector2(0.45, 0.0), Vector2(0.3, 0.07), Vector2(0.2, 0.13)], 9, true)
		k.pop()
		k.pop_tint()
	var g := ArchKit.ground(k, rng)
	if g:
		parts.append(g)
	return _rig(rng, parts, {"visibility_end": 300.0})


# =====================================================================================================
# MUR: 6.25 m Tiph-Ether sliding wall (magenta 13 front, yellow 14 back, light red 12 top, brown 6 ends).
# The original morphs it into a 3.75 m wall turned 90 degrees (MURA): the left end walks to the centre while
# the right end swings to -Z. Remade as two telescoping sections: the right one (a slimmer sleeve) slides
# into the left one while both ends follow the original's path.
static func mur(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var front := Parts.ega(13).lerp(Color(0.62, 0.52, 0.55), 0.5)
	var back := Parts.ega(14).lerp(Color(0.66, 0.58, 0.46), 0.5)
	var top := Parts.ega(12).lerp(Color(0.6, 0.4, 0.35), 0.3)
	var ends := Parts.ega(6)
	var L := 50 * U
	var H := 35 * U
	var Lp := Vector3(-L, 0, 0)
	var Rp := Vector3(L, 0, 0)
	var seg := [Lp, Vector3.ZERO, Rp, Vector3(0, 0, -60 * U)]
	# static: guide rails in the ground along both paths
	k.push_tint(Parts.DARK_STEEL)
	k.box("steel", Vector3(-L * 0.5, 0.008, 0), Vector3(L, 0.016, 0.08), 0.0)
	k.beam("steel", Rp + Vector3(0, 0.008, 0), Vector3(0, 0.008, -60 * U), 0.08, 0.016, 0.0)
	k.pop_tint()
	var parts := []
	# section A: outer, anchored at the left end, local +X towards the right end, local -Z = model front
	var a := ArchKit.kit()
	a.push_tint(City.STONE)
	a.box("rock", Vector3(L * 0.5, 0.16, 0), Vector3(L, 0.32, 0.25), 0.02)
	a.pop_tint()
	a.push_tint(ends.lerp(Color(0.5, 0.42, 0.34), 0.4))
	a.box("stucco", Vector3(L * 0.5, (0.32 + H - 0.12) * 0.5, 0), Vector3(L, H - 0.44, 0.23), 0.015)
	a.pop_tint()
	a.push_tint(front)
	a.box("stucco", Vector3(L * 0.5, (0.34 + H - 0.14) * 0.5, -0.118), Vector3(L - 0.02, H - 0.48, 0.012), 0.0)
	a.pop_tint()
	a.push_tint(back)
	a.box("stucco", Vector3(L * 0.5, (0.34 + H - 0.14) * 0.5, 0.118), Vector3(L - 0.02, H - 0.48, 0.012), 0.0)
	a.pop_tint()
	a.push_tint(top)
	a.box("chitin", Vector3(L * 0.5, H - 0.06, 0), Vector3(L, 0.12, 0.25), 0.03)
	a.pop_tint()
	# front: glyph frieze + pilasters; back: panel ribs
	a.push(Transform3D(Basis(Vector3.UP, PI), Vector3(L, 0, -0.124)))
	City._glyph_frieze(a, rng, 0.15, L - 0.15, H - 0.42, -0.02, front, 0.22)
	a.pop()
	a.push_tint(front.darkened(0.12))
	for x in [0.06, L * 0.5, L - 0.06]:
		a.box("stucco", Vector3(x, (0.32 + H - 0.6) * 0.5, -0.12), Vector3(0.12, H - 0.9, 0.012), 0.005)
		a.box("stucco", Vector3(x, (0.32 + H - 0.6) * 0.5, 0.12), Vector3(0.12, H - 0.9, 0.012), 0.005)
	a.pop_tint()
	a.push_tint(City.BRONZE)
	a.box("steel", Vector3(0.02, H * 0.5, 0), Vector3(0.04, H - 0.02, 0.26), 0.01)
	a.pop_tint()
	a.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.131)))
	ArchKit.base_stain(a, rng, "stucco", front, ArchKit.DIRT, -L + 0.1, -0.1, 0.9, 0.0, 0.75)
	ArchKit.graffiti(a, rng, -L * 0.25, 1.15, 1.0, 0.6, 0.004, 2)
	a.pop()
	a.push(Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.131)))
	ArchKit.base_stain(a, rng, "stucco", back, ArchKit.DIRT, 0.1, L - 0.1, 0.9, 0.0, 0.75)
	ArchKit.graffiti(a, rng, L * 0.7, 1.2, 1.0, 0.6, 0.004, 1)
	a.pop()
	parts.append(_part("SectionA", a, {"seg": seg, "anchor": 0}, "mur_a"))
	# section B: inner sleeve (inset 1 cm), anchored at the right end, local +X towards the left end
	# (it is turned 180 degrees, so its local +Z is the model front)
	var b := ArchKit.kit()
	b.push_tint(City.STONE.darkened(0.05))
	b.box("rock", Vector3(L * 0.5, 0.16, 0), Vector3(L, 0.3, 0.228), 0.02)
	b.pop_tint()
	b.push_tint(ends.lerp(Color(0.5, 0.42, 0.34), 0.4))
	b.box("stucco", Vector3(L * 0.5, (0.3 + H - 0.14) * 0.5, 0), Vector3(L, H - 0.44, 0.21), 0.015)
	b.pop_tint()
	b.push_tint(front.darkened(0.04))
	b.box("stucco", Vector3(L * 0.5, (0.32 + H - 0.16) * 0.5, 0.107), Vector3(L - 0.02, H - 0.48, 0.01), 0.0)
	b.pop_tint()
	b.push_tint(back.darkened(0.04))
	b.box("stucco", Vector3(L * 0.5, (0.32 + H - 0.16) * 0.5, -0.107), Vector3(L - 0.02, H - 0.48, 0.01), 0.0)
	b.pop_tint()
	b.push_tint(top.darkened(0.05))
	b.box("chitin", Vector3(L * 0.5, H - 0.075, 0), Vector3(L, 0.12, 0.228), 0.03)
	b.pop_tint()
	for i in 5:
		var x := 0.35 + i * (L - 0.7) / 4.0
		b.push_tint(front.darkened(0.16))
		b.box("stucco", Vector3(x, H * 0.5, 0.111), Vector3(0.05, H - 0.9, 0.006), 0.0)
		b.pop_tint()
		b.push_tint(back.darkened(0.16))
		b.box("stucco", Vector3(x, H * 0.5, -0.111), Vector3(0.05, H - 0.9, 0.006), 0.0)
		b.pop_tint()
	b.push_tint(City.BRONZE)
	b.box("steel", Vector3(0.02, H * 0.5, 0), Vector3(0.04, H - 0.03, 0.235), 0.01)
	b.pop_tint()
	b.push(Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.119)))
	ArchKit.base_stain(b, rng, "stucco", front.darkened(0.04), ArchKit.DIRT, 0.1, L - 0.1, 0.8, 0.0, 0.75)
	ArchKit.graffiti(b, rng, L * 0.45, 1.1, 1.0, 0.6, 0.004, 1)
	b.pop()
	parts.append(_part("SectionB", b, {"seg": seg, "anchor": 1}, "mur_b"))
	return _rig(rng, parts, {"visibility_end": 350.0})


# =====================================================================================================
# BALANCE: Tiph-Ether bellows pump. A bronze beam pivots on a stand at 2.66 m (dark 8 lines); its left end
# drives a pleated bellows (the blue / cyan / brown box that the original squashes from 1.9 to 0.94 m), its
# right end carries a stone counterweight. The morph tips the beam 28 degrees.
static func balance(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var pivot := Vector3(0, 42.5 * U, 0)
	var dark := Parts.ega(8).lerp(City.BRONZE, 0.5)
	# stand: stone footing + two bronze A-frames either side of the beam
	k.push_tint(City.STONE)
	k.box("rock", Vector3(0, 0.1, 0), Vector3(0.9, 0.2, 0.7), 0.03)
	k.box("rock", Vector3(-30 * U, 0.03, 0), Vector3(1.0, 0.06, 0.95), 0.015)
	k.pop_tint()
	k.push_tint(dark)
	for z in [-0.12, 0.12]:
		k.beam("steel", Vector3(-0.35, 0.2, z), pivot + Vector3(0, 0.05, z), 0.07, 0.04, 0.01)
		k.beam("steel", Vector3(0.35, 0.2, z), pivot + Vector3(0, 0.05, z), 0.07, 0.04, 0.01)
		k.beam("steel", Vector3(-0.22, 1.0, z), Vector3(0.22, 1.0, z), 0.05, 0.03, 0.008)
	k.pop_tint()
	k.push_tint(City.BRONZE)
	k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), pivot + Vector3(0, 0, 0.16)))
	k.cyl("steel", Vector3.ZERO, 0.06, 0.06, 0.32, 12)
	k.pop()
	k.pop_tint()
	City._finial(k, pivot + Vector3(0, 0.12, 0.12), 0.35, Parts.ega(11))
	City._finial(k, pivot + Vector3(0, 0.12, -0.12), 0.35, Parts.ega(11))
	# bellows guides (static rods at the bellows corners)
	k.push_tint(City.BRONZE)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.rod("steel", Vector3(-30 * U + sx * 0.44, 0.06, sz * 0.42), Vector3(-30 * U + sx * 0.44, 31 * U, sz * 0.42), 0.015, 6)
	k.pop_tint()
	var parts := []
	# beam
	var bk := ArchKit.kit()
	var el := Vector3(-30 * U, 50 * U, 0)
	var er := Vector3(30 * U, 35 * U, 0)
	bk.push_tint(dark)
	bk.beam("steel", el, er, 0.2, 0.09, 0.012, Vector3.BACK)
	bk.pop_tint()
	bk.push_tint(City.BRONZE)
	bk.beam("steel", el + Vector3(0, 0.1, 0), er + Vector3(0, 0.1, 0), 0.03, 0.14, 0.005, Vector3.BACK)
	bk.beam("steel", el - Vector3(0, 0.1, 0), er - Vector3(0, 0.1, 0), 0.03, 0.14, 0.005, Vector3.BACK)
	for p in [el, er, pivot]:
		bk.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), p + Vector3(0, 0, 0.08)))
		bk.cyl("steel", Vector3.ZERO, 0.075, 0.075, 0.16, 12)
		bk.pop()
	bk.pop_tint()
	bk.push_tint(City.INLAY)
	bk.beam("glow_soft", el.lerp(er, 0.15) + Vector3(0, 0, -0.047), el.lerp(er, 0.42) + Vector3(0, 0, -0.047), 0.03, 0.004, 0.0, Vector3.BACK)
	bk.beam("glow_soft", el.lerp(er, 0.58) + Vector3(0, 0, -0.047), el.lerp(er, 0.85) + Vector3(0, 0, -0.047), 0.03, 0.004, 0.0, Vector3.BACK)
	bk.pop_tint()
	parts.append(_part("Beam", bk, {"pivot": pivot, "axis": Vector3.BACK, "angle": 2.0 * atan(15.0 / 60.0)}, "balance_beam"))
	# push rod (left end down 15 units)
	var rk := ArchKit.kit()
	rk.push_tint(City.BRONZE)
	rk.rod("steel", Vector3(-30 * U, 30 * U, 0), el, 0.03, 8)
	rk.box("steel", el - Vector3(0, 0.06, 0), Vector3(0.08, 0.14, 0.2), 0.01)
	rk.pop_tint()
	parts.append(_part("Rod", rk, {"move": Vector3(0, -15 * U, 0)}, "balance_rod"))
	# bellows body (pleats squash with the original's box) and its top plate (moves with the rod)
	var wk := ArchKit.kit()
	var bx := -30 * U
	var hb := 30 * U - 0.05
	var n := 9
	for i in n:
		var y0 := 0.06 + i * (hb - 0.06) / n
		var y1 := 0.06 + (i + 1) * (hb - 0.06) / n
		var col: Color = Parts.ega(9).lerp(Color(0.4, 0.42, 0.5), 0.4) if i % 2 == 0 else Parts.ega(11).lerp(Color(0.45, 0.5, 0.5), 0.4)
		wk.push_tint(col)
		Parts.hexa(wk, "cloth", [Vector3(bx - 0.36, y0, -0.36), Vector3(bx + 0.36, y0, -0.36), Vector3(bx + 0.36, y0, 0.36), Vector3(bx - 0.36, y0, 0.36),
			Vector3(bx - 0.3, (y0 + y1) * 0.5, -0.3), Vector3(bx + 0.3, (y0 + y1) * 0.5, -0.3), Vector3(bx + 0.3, (y0 + y1) * 0.5, 0.3), Vector3(bx - 0.3, (y0 + y1) * 0.5, 0.3)])
		Parts.hexa(wk, "cloth", [Vector3(bx - 0.3, (y0 + y1) * 0.5, -0.3), Vector3(bx + 0.3, (y0 + y1) * 0.5, -0.3), Vector3(bx + 0.3, (y0 + y1) * 0.5, 0.3), Vector3(bx - 0.3, (y0 + y1) * 0.5, 0.3),
			Vector3(bx - 0.36, y1, -0.36), Vector3(bx + 0.36, y1, -0.36), Vector3(bx + 0.36, y1, 0.36), Vector3(bx - 0.36, y1, 0.36)])
		wk.pop_tint()
		wk.push_tint(Parts.ega(6).lerp(City.BRONZE, 0.4))
		wk.box("steel", Vector3(bx, y1, 0), Vector3(0.76, 0.02, 0.76), 0.004)
		wk.pop_tint()
	wk.push_tint(Parts.ega(6).lerp(City.BRONZE, 0.3))
	wk.box("steel", Vector3(bx, 0.07, 0), Vector3(0.8, 0.04, 0.8), 0.01)
	wk.pop_tint()
	parts.append(_part("Bellows", wk, {"pivot": Vector3(bx, 0.06, 0), "scale": Vector3(1, (15 * U - 0.11) / (hb - 0.06), 1)}, "balance_bellows"))
	var tk := ArchKit.kit()
	tk.push_tint(Parts.ega(6).lerp(City.BRONZE, 0.5))
	tk.box("steel", Vector3(bx, hb + 0.025, 0), Vector3(0.8, 0.05, 0.8), 0.012)
	tk.pop_tint()
	parts.append(_part("Plate", tk, {"move": Vector3(0, -15 * U, 0)}, "balance_plate"))
	# counterweight (right end up 15 units)
	var ck := ArchKit.kit()
	ck.push_tint(Parts.DARK_STEEL)
	for i in 5:
		var y := er.y - 0.05 - i * 0.075
		ck.push(Transform3D(Basis(Vector3.UP, i * PI / 2), Vector3(er.x, y, 0)))
		ck.box("steel", Vector3.ZERO, Vector3(0.02, 0.08, 0.05), 0.006)
		ck.pop()
	ck.pop_tint()
	ck.push_tint(City.STONE.darkened(0.1))
	ck.push(Transform3D(Basis.IDENTITY, Vector3(er.x, er.y - 0.62, 0)))
	ck.lathe("rock", [Vector2(0.02, -0.02), Vector2(0.16, 0.0), Vector2(0.22, 0.12), Vector2(0.2, 0.22), Vector2(0.08, 0.26), Vector2(0.03, 0.3)], 12, true)
	ck.pop()
	ck.pop_tint()
	parts.append(_part("Weight", ck, {"move": Vector3(0, 15 * U, 0)}, "balance_weight"))
	return _rig(rng, parts, {"visibility_end": 250.0})


# =====================================================================================================
# PONT00: Tiph-Ether drawbridge, 6.5 m wide and long (magenta 5). Raised 39 degrees (PONT00) it lowers onto
# the ground (PONT01) about its hinge at z = 0. Stone deck slabs in a bronze frame with low parapets; the
# original face is a triangle, the art is the whole deck.
static func pont(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var ang := atan2(65.0, 79.0)
	var W := 52 * U
	var Ln := 104 * U
	var plum := Parts.ega(5).lerp(Color(0.45, 0.4, 0.42), 0.45)
	# hinge sill (static)
	k.push_tint(City.STONE)
	k.box("rock", Vector3(0, 0.12, -0.3), Vector3(2 * W + 0.4, 0.24, 0.6), 0.03)
	for s: float in [-1.0, 1.0]:
		k.box("rock", Vector3(s * (W + 0.1), 0.45, -0.25), Vector3(0.35, 0.9, 0.5), 0.03)
	k.pop_tint()
	for s: float in [-1.0, 1.0]:
		City._finial(k, Vector3(s * (W + 0.1), 0.9, -0.25), 0.8, Parts.ega(5))
	k.push_tint(City.BRONZE)
	for i in 5:
		var x := -W + 0.3 + i * (2 * W - 0.6) / 4.0
		k.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(x - 0.2, 0.06, -0.02)))
		k.cyl("steel", Vector3.ZERO, 0.07, 0.07, 0.4, 10)
		k.pop()
	k.pop_tint()
	# deck, built raised (the morph lowers it)
	var dk := ArchKit.kit()
	dk.push(Transform3D(Basis(Vector3.RIGHT, -ang), Vector3.ZERO))
	dk.push_tint(City.BRONZE)
	for s: float in [-1.0, 1.0]:
		dk.box("steel", Vector3(s * (W - 0.09), -0.06, Ln * 0.5), Vector3(0.18, 0.32, Ln), 0.02)
	for i in 7:
		dk.box("steel", Vector3(0, -0.14, 0.3 + i * (Ln - 0.6) / 6.0), Vector3(2 * W - 0.2, 0.16, 0.12), 0.01)
	dk.pop_tint()
	var nsl := 14
	for i in nsl:
		var z0 := 0.05 + i * (Ln - 0.1) / nsl
		var z1 := z0 + (Ln - 0.1) / nsl - 0.03
		dk.push_tint(plum.darkened(rng.randf_range(0.0, 0.15)).lerp(City.STONE, rng.randf() * 0.2))
		dk.box("rock", Vector3(0, 0.03, (z0 + z1) * 0.5), Vector3(2 * W - 0.36, 0.1, z1 - z0), 0.015)
		dk.pop_tint()
	dk.push_tint(City.BRONZE.darkened(0.1))
	for x in [-W * 0.5, 0.0, W * 0.5]:
		dk.box("steel", Vector3(x, 0.085, Ln * 0.5), Vector3(0.08, 0.012, Ln - 0.1), 0.003)
	dk.box("steel", Vector3(0, 0.02, Ln - 0.05), Vector3(2 * W, 0.2, 0.1), 0.01)
	dk.pop_tint()
	# parapets: posts + rail
	for s: float in [-1.0, 1.0]:
		dk.push_tint(City.BRONZE)
		for i in 7:
			var z := 0.2 + i * (Ln - 0.4) / 6.0
			dk.box("steel", Vector3(s * (W - 0.09), 0.35, z), Vector3(0.07, 0.5, 0.07), 0.01)
		dk.box("steel", Vector3(s * (W - 0.09), 0.62, Ln * 0.5), Vector3(0.1, 0.06, Ln - 0.3), 0.012)
		dk.pop_tint()
		dk.push_tint(City.INLAY)
		dk.box("glow_soft", Vector3(s * (W - 0.09 - s * 0.052), 0.62, Ln * 0.5), Vector3(0.006, 0.02, Ln - 0.5), 0.0)
		dk.pop_tint()
	# leftover detail pass (2026-10-03): a worn walking path down the middle of the slats, dust and grit
	# collected along the parapets, rot-dark and split slats, verdigris on the bronze, scuffs; on the sill:
	# cracked and moss-stained stones, sand banked against it (the deck parts move with the deck)
	dk.push(PropKit.plane_xf(Vector3(0, 0.081, 0), Vector3.RIGHT, Vector3.UP))
	var path := Vector2(0.0, -Ln * 0.5)
	dk.push_tint(plum.lerp(Color(0.66, 0.6, 0.55), 0.2))
	for i in 10:
		var z0 := -0.15 - i * (Ln - 0.3) / 10.0
		var z1 := z0 - (Ln - 0.3) / 10.0
		var w0 := 0.42 + 0.1 * sin(i * 1.7)
		var w1 := 0.42 + 0.1 * sin((i + 1) * 1.7)
		dk.quad("rock", Vector3(-w1, z1, 0.0), Vector3(w1, z1, 0.0), Vector3(w0, z0, 0.0), Vector3(-w0, z0, 0.0), -1.0, false)
	dk.pop_tint()
	for s: float in [-1.0, 1.0]:
		for i in 6:
			var p := Vector2(s * (W - 0.32 - rng.randf_range(0.0, 0.12)), -rng.randf_range(0.3, Ln - 0.3))
			PropKit.blotch(dk, "rock", p.x, p.y, rng.randf_range(0.1, 0.25), rng, ArchKit.SAND.darkened(0.25), 0.002, 2.2)
	PropKit.scratches(dk, rng, 0.0, -Ln * 0.5, 2 * W - 0.6, Ln - 0.4, 14, 0.003, plum.lightened(0.25), 0.006)
	dk.pop()
	for i: int in [3, 9]:
		var z0 := 0.05 + i * (Ln - 0.1) / nsl
		var z1 := z0 + (Ln - 0.1) / nsl - 0.03
		dk.push_tint(plum.darkened(0.45))
		dk.box("rock", Vector3(0, 0.0805, (z0 + z1) * 0.5), Vector3(2 * W - 0.4, 0.003, z1 - z0 - 0.02), 0.0)
		dk.pop_tint()
	dk.push_tint(Color(0.05, 0.04, 0.04))
	dk.box("rock", Vector3(0.3, 0.0815, 0.05 + 6 * (Ln - 0.1) / nsl + 0.08), Vector3(0.9, 0.003, 0.012), 0.0)
	dk.pop_tint()
	dk.push_tint(ArchKit.VERDIGRIS)
	for s: float in [-1.0, 1.0]:
		for i in 7:
			var z := 0.2 + i * (Ln - 0.4) / 6.0
			dk.box("matte", Vector3(s * (W - 0.09), 0.14, z), Vector3(0.074, 0.08, 0.074), 0.0)
	dk.pop_tint()
	dk.pop()
	var f := ArchKit.kit()
	f.push(PropKit.plane_xf(Vector3(0, 0.12, -0.6005), Vector3.LEFT, Vector3.FORWARD))
	for i in 5:
		var p := Vector2(rng.randf_range(-W, W), rng.randf_range(-0.08, 0.08))
		PropKit.blotch(f, "rock", p.x, p.y, rng.randf_range(0.05, 0.12), rng, Color(0.28, 0.33, 0.22), 0.0, 0.6)
	f.pop()
	f.push(PropKit.plane_xf(Vector3(0, 0.2405, -0.3), Vector3.RIGHT, Vector3.UP))
	for i in 3:
		ArchKit.ribbon(f, "matte", [Vector2(rng.randf_range(-W, W), 0.25), Vector2(rng.randf_range(-W, W), 0.05), Vector2(rng.randf_range(-W, W), -0.25)], 0.01, 0.0, Color(0.1, 0.09, 0.08))
	f.pop()
	ArchKit.sand_drift(k, rng, Vector3(W + 0.25, 0, -0.62), Vector3(-W - 0.25, 0, -0.62), Vector3(0, 0, -1), 0.6, 0.16)
	ArchKit.ground_debris(k, rng, Vector3(0, 0, -1.1), 1.2, 6)
	var parts := [_part("Deck", dk, {"pivot": Vector3.ZERO, "axis": Vector3.RIGHT, "angle": ang, "ease": 1.4}, "pont_deck"), ArchKit.fine(f, rng, 60.0)]
	var g := ArchKit.ground(k, rng)
	if g:
		parts.append(g)
	var sc := ArchKit.scatter(k, rng)  # loose debris, clipped per placement (scatter_clip.gd)
	if sc:
		parts.append(sc)
	return _rig(rng, parts, {"visibility_end": 350.0})


# =====================================================================================================
# GENER01: Tiph-Ether force-field generator, 1 m housing (red 12 / magenta 13 sides, dark 8 top) with a
# mast (blue 9) and a cross-shaped emitter head (brown 6) at 0.94 m that retracts to 0.56 m when switched off.
static func gener(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := ArchKit.kit()
	var h := 7 * U
	var s := 8 * U
	var sa := Parts.ega(12).lerp(Color(0.55, 0.42, 0.38), 0.4)
	var sb := Parts.ega(13).lerp(Color(0.55, 0.45, 0.52), 0.4)
	k.push_tint(City.STONE.darkened(0.1))
	k.box("rock", Vector3(0, 0.03, 0), Vector3(2 * s + 0.06, 0.06, 2 * s + 0.06), 0.015)
	k.pop_tint()
	# hum glow behind the vent louvres (its own part: off with the field, hidden while FX-tinted)
	var hum := MeshKit.new()
	# housing: alternate glazed side panels in bronze corner posts
	for i in 4:
		k.push(Transform3D(Basis(Vector3.UP, i * PI / 2), Vector3.ZERO))
		f.push(Transform3D(Basis(Vector3.UP, i * PI / 2), Vector3.ZERO))
		hum.push(Transform3D(Basis(Vector3.UP, i * PI / 2), Vector3.ZERO))
		var pc: Color = sa if i % 2 == 0 else sb
		k.push_tint(pc)
		k.box("chitin", Vector3(0, (0.06 + h) * 0.5, -s + 0.04), Vector3(2 * s - 0.1, h - 0.08, 0.06), 0.015)
		k.pop_tint()
		var vf := Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -s + 0.005))
		k.push(vf)
		f.push(vf)
		hum.push(vf)
		Parts.vent(k, 0.0, 0.2, 0.5, 0.14, City.BRONZE)
		# detail pass (2026-10-03): cooling-fin blocks either side of the vent (or the coolant risers on one face),
		# soot breathed out of the vent, rust / verdigris runs, dust on the glaze, scuffs, a stencilled unit number,
		# a pressure gauge and a status strip
		if i == 1:
			for x in [-0.36, 0.36]:
				Parts.pipe(f, [Vector3(x, h + 0.035, -0.06), Vector3(x, h + 0.035, 0.05), Vector3(x, 0.09, 0.05), Vector3(x, 0.03, 0.085)], 0.026, Color(0.4, 0.33, 0.24), "steel", false)
				f.push_tint(City.BRONZE.darkened(0.2))
				f.cyl("steel", Vector3(x, 0.14, 0.05), 0.04, 0.04, 0.03, 10)
				f.cyl("steel", Vector3(x, 0.32, 0.05), 0.04, 0.04, 0.03, 10)
				f.pop_tint()
		else:
			for x in [-0.36, 0.36]:
				PropKit.fins(k, x, 0.22, 0.11, 0.26, 7, 0.032, 0.0, City.BRONZE.darkened(0.25), "steel")
		hum.push_tint(Color(0.35, 1.0, 0.85))
		hum.panel("glow_hum", Vector3(-0.25, 0.2 - 0.07, 0.042), Vector3(0.5, 0, 0), Vector3(0, 0.14, 0))
		hum.pop_tint()
		PropKit.blotch(k, "matte", 0.0, 0.33, 0.17, rng, PropKit.SOOT.lerp(pc, 0.6), 0.0045, 0.4)
		PropKit.streak(f, -0.2, 0.13, 0.05, 0.06, ArchKit.RUST, 0.004, "grime_paint")
		PropKit.streak(f, 0.18, 0.13, 0.04, 0.06, Color(0.25, 0.4, 0.34), 0.004, "grime_paint")
		PropKit.scratches(f, rng, 0.0, 0.25, 0.8, 0.3, 6, 0.0045, Color(0.6, 0.55, 0.5))
		if i == 0:
			PropKit.gauge(f, 0.0, 0.36, 0.045, rng, 0.004)
		elif i == 2:
			PropKit.led(f, -0.06, 0.37, Color(0.3, 1.0, 0.85), 0.016, 0.004)
			PropKit.led(f, 0.0, 0.37, Color(1.0, 0.65, 0.15), 0.016, 0.004, "glow_flicker")
			PropKit.led(f, 0.06, 0.37, Color(0.2, 0.08, 0.06), 0.016, 0.004, "plastic")
		elif i == 3:
			PropKit.digits(f, "%d" % (rng.randi_range(2, 9)), 0.0, 0.37, 0.05, Color(0.75, 0.7, 0.58), 0.005)
		k.pop()
		f.pop()
		hum.pop()
		# dusty glaze: a dirt band rising from the base slab
		k.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.06, -s + 0.008)))
		ArchKit.base_stain(k, rng, "chitin", pc, ArchKit.SAND, -s + 0.07, s - 0.07, 0.1, 0.0, 0.8)
		k.pop()
		k.pop()
		f.pop()
		hum.pop()
	k.push_tint(City.BRONZE)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box("steel", Vector3(sx * (s - 0.03), (0.06 + h) * 0.5, sz * (s - 0.03)), Vector3(0.07, h - 0.05, 0.07), 0.012)
	k.pop_tint()
	# verdigris blooming on the corner posts, rust on the anchor bolts
	k.push_tint(ArchKit.VERDIGRIS)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box("matte", Vector3(sx * (s - 0.03), 0.12, sz * (s - 0.03)), Vector3(0.074, 0.1, 0.074), 0.0)
	k.pop_tint()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			f.push_tint(ArchKit.RUST)
			f.cyl("steel", Vector3(sx * (s + 0.0), 0.06, sz * (s - 0.12)), 0.016, 0.014, 0.018, 6)
			f.pop_tint()
	k.push_tint(Parts.ega(8))
	k.box("paint", Vector3(0, h - 0.02, 0), Vector3(2 * s, 0.05, 2 * s), 0.015)
	k.pop_tint()
	# core window on top + mast sleeve
	k.push_tint(City.INLAY)
	for i in 4:
		var a := i * PI / 2 + PI / 4
		k.box("glow_soft", Vector3(cos(a) * 0.3, h + 0.006, sin(a) * 0.3), Vector3(0.1, 0.01, 0.1), 0.0)
	k.pop_tint()
	k.push_tint(City.BRONZE)
	k.cyl("steel", Vector3(0, h, 0), 0.09, 0.06, 0.08, 12)
	k.cyl("steel", Vector3(0, h, 0), 0.05, 0.05, 0.2, 10)
	k.pop_tint()
	# top: soot round the sleeve, scuffs, bolts round the hatch, a cable bundle off the edge into the ground
	f.push(PropKit.plane_xf(Vector3(0, h + 0.006, 0), Vector3.RIGHT, Vector3.UP))
	PropKit.blotch(f, "soot", 0.0, 0.0, 0.2, rng, PropKit.SOOT, 0.0, 1.0)
	PropKit.scratches(f, rng, 0.0, 0.0, 0.8, 0.8, 8, 0.001, Color(0.4, 0.38, 0.35))
	for i in 8:
		var a := TAU * i / 8.0
		f.push_tint(Parts.STEEL.darkened(0.3))
		f.box("steel", Vector3(cos(a) * 0.15, sin(a) * 0.15, 0.006), Vector3(0.016, 0.016, 0.01))
		f.pop_tint()
	f.pop()
	ArchKit.cable_bundle(f, rng, Vector3(-s + 0.05, h + 0.03, 0.2), Vector3(-s - 0.08, 0.02, 0.32), 3, 0.06)
	PropKit.ground_dirt(k, Vector3.ZERO, 0.75, rng, Color(0.42, 0.36, 0.3))
	# hum ring round the mast sleeve
	hum.push_tint(Color(0.35, 1.0, 0.85))
	hum.cyl("glow_hum", Vector3(0, h + 0.075, 0), 0.096, 0.07, 0.012, 14)
	hum.pop_tint()
	var drop := Vector3(0, -6 * U, 0)
	var mk := ArchKit.kit()
	mk.push_tint(Parts.ega(9).lerp(Parts.STEEL, 0.5))
	mk.rod("steel", Vector3(0, 0.12, 0), Vector3(0, 15 * U, 0), 0.032, 8)
	mk.pop_tint()
	# mast: insulator collars, a rust run, a cable taped along it
	mk.push_tint(Color(0.5, 0.28, 0.18))
	for y in [0.42, 0.62, 0.8]:
		mk.cyl("plastic", Vector3(0, y, 0), 0.05, 0.042, 0.035, 10)
	mk.pop_tint()
	ArchKit.cable(mk, Vector3(0.036, 0.15, 0.0), Vector3(0.036, 0.88, 0.0), 0.0, 0.008)
	var cross := Parts.ega(6).lerp(City.BRONZE, 0.3)
	mk.push_tint(cross)
	mk.rod("steel", Vector3(-5 * U, 15 * U, 0), Vector3(5 * U, 15 * U, 0), 0.022, 8)
	mk.rod("steel", Vector3(0, 15 * U, -5 * U), Vector3(0, 15 * U, 5 * U), 0.022, 8)
	mk.sphere("steel", Vector3(0, 15 * U, 0), Vector3.ONE * 0.045, 5, 10)
	for d in [Vector3(5, 0, 0), Vector3(-5, 0, 0), Vector3(0, 0, 5), Vector3(0, 0, -5)]:
		mk.sphere("chitin", Vector3(0, 15, 0) * U + d * U, Vector3.ONE * 0.04, 5, 8)
	mk.pop_tint()
	mk.push_tint(PropKit.SOOT)
	for d in [Vector3(5, 0, 0), Vector3(-5, 0, 0), Vector3(0, 0, 5), Vector3(0, 0, -5)]:
		mk.rod("soot", Vector3(0, 15 * U, 0) + d * U * 0.45, Vector3(0, 15 * U, 0) + d * U * 0.7, 0.024, 8)
	mk.pop_tint()
	var head := _part("Mast", mk, {"move": drop, "ease": 0.7}, "gener_mast")
	var gk := ArchKit.kit()
	gk.push_tint(Color(0.4, 1.0, 0.9))
	for d in [Vector3(5, 0, 0), Vector3(-5, 0, 0), Vector3(0, 0, 5), Vector3(0, 0, -5)]:
		gk.sphere("glow", Vector3(0, 15, 0) * U + d * U + Vector3(0, 0.03, 0), Vector3.ONE * 0.022, 4, 8)
	gk.pop_tint()
	head.add_child(_part("Emitters", gk, {"show": Vector2(0.0, 0.5)}, "gener_emitters", true))
	var parts := [head, _part("Hum", hum, {"show": Vector2(0.0, 0.5)}, "gener_hum", true), ArchKit.fine(f, rng, 45.0)]
	return _rig(rng, parts, {"visibility_end": 200.0})


# =====================================================================================================
# TABLE: 0.6 m card reader (id 807). The original is a double pyramid on its tip: four coloured lower faces
# (EGA 10 / 14 / 11 / 13, one per access card) and a brown (6) hood; accepting a card it flattens to 12 cm
# and disappears. Remade as a lathe-turned reader: coloured card slots on the four lower faces, a bronze hood
# with a sensor eye; it retracts into its floor ring.
static func table(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := ArchKit.kit()
	var r := 5 * U
	var ym := 5 * U
	var top := 14 * U
	# static floor ring: a scuffed steel collar on a bolted foot flange, a worn hazard band round it, amber marker
	# lamps (two dead), a dirt film on the ground and the reader's cables running off into the ground
	k.push_tint(Parts.DARK_STEEL)
	k.cyl("steel", Vector3(0, 0.0, 0), 0.26, 0.24, 0.05, 20)
	k.pop_tint()
	k.push_tint(Parts.DARK_STEEL.darkened(0.25))
	k.cyl("steel", Vector3(0, 0.0, 0), 0.285, 0.278, 0.016, 20)
	k.pop_tint()
	for i in 16:
		k.push_tint(PropKit.mute(Parts.HAZARD, 0.45) if i % 2 == 0 else Color(0.08, 0.08, 0.08))
		k.lathe("paint", [Vector2(0.2632, 0.02), Vector2(0.2552, 0.042)], 2, true, TAU * i / 16.0, TAU * (i + 1) / 16.0)
		k.pop_tint()
	k.push(Transform3D(Basis.IDENTITY, Vector3(0, 0.051, 0)))
	for i in 12:
		var a := i * TAU / 12.0
		var dead := i == 3 or i == 8
		k.push_tint(Color(0.14, 0.12, 0.1) if dead else Color(1.0, 0.75, 0.3))
		k.box("plastic" if dead else "glow_soft", Vector3(cos(a) * 0.2, 0.0, sin(a) * 0.2), Vector3(0.03, 0.004, 0.03), 0.0)
		k.pop_tint()
	k.pop()
	PropKit.ground_dirt(k, Vector3.ZERO, 0.37, rng, Color(0.46, 0.41, 0.34))
	for i in 8:
		var a := i * TAU / 8.0 + 0.2
		f.push_tint(Parts.STEEL.darkened(0.35))
		f.cyl("steel", Vector3(cos(a) * 0.27, 0.016, sin(a) * 0.27), 0.011, 0.009, 0.01, 6)
		f.pop_tint()
	ArchKit.cable(f, Vector3(0.27, 0.014, 0.1), Vector3(0.42, 0.0, 0.17), 0.0, 0.012)
	ArchKit.cable(f, Vector3(0.265, 0.012, 0.14), Vector3(0.36, -0.002, 0.3), 0.0, 0.009, Color(0.3, 0.12, 0.08))
	f.push(PropKit.plane_xf(Vector3(0, 0.05, 0), Vector3.RIGHT, Vector3.UP))
	PropKit.scratches(f, rng, 0.0, 0.0, 0.36, 0.36, 7, 0.003, Color(0.5, 0.49, 0.46))
	f.pop()
	# lower body: four faces (the square is rotated 45 degrees: corners at +-x / +-z... the original's
	# square corners are at (+-5, +-5), faces point along the diagonals)
	var corners := [Vector3(r, ym, r), Vector3(-r, ym, r), Vector3(-r, ym, -r), Vector3(r, ym, -r)]
	var face_cols := [Parts.ega(13), Parts.ega(11), Parts.ega(14), Parts.ega(10)]
	var lk := ArchKit.kit()
	var tip := Vector3(0, 0.02, 0)
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		lk.push_tint(Parts.DARK_STEEL.lerp(face_cols[i], 0.25))
		lk.tri_out("paint", tip, a, b, Vector3(0, ym * 0.6, 0))
		lk.pop_tint()
		# card slot: coloured bezel + glowing slit on the face
		var c := (tip + a + b) / 3.0
		var n := (a - tip).cross(b - tip).normalized()
		if n.dot(c - Vector3(0, ym * 0.6, 0)) < 0.0:
			n = -n
		var u := (b - a).normalized()
		var v := n.cross(u).normalized()
		lk.push(Transform3D(Basis(u, v, n), c + n * 0.004 + v * 0.02))
		lk.push_tint(PropKit.mute(face_cols[i], 0.3))
		lk.box("plastic", Vector3.ZERO, Vector3(0.16, 0.07, 0.012), 0.004)
		lk.pop_tint()
		lk.push_tint(Color(0.02, 0.02, 0.02))
		lk.box("rubber", Vector3(0, 0, 0.006), Vector3(0.12, 0.012, 0.004), 0.0)
		lk.pop_tint()
		lk.push_tint((face_cols[i] as Color).lightened(0.3))
		lk.box("glow_soft", Vector3(0, -0.024, 0.006), Vector3(0.1, 0.006, 0.004), 0.0)
		lk.pop_tint()
		lk.pop()
		# detail pass (2026-10-03): ready / fault LEDs beside the slot (one reader shows a fault), a stencilled slot
		# number, scuffs where cards are fumbled in, bezel screws, oily grime run down to the tip
		lk.push(PropKit.face_xf(c, a, b, n, (a + b) * 0.5))
		PropKit.led(lk, -0.118, -0.02, Color(0.3, 1.0, 0.35), 0.014, 0.0)
		if i == 2:
			PropKit.led(lk, 0.118, -0.02, Color(1.0, 0.22, 0.1), 0.014, 0.0, "glow_flicker")
		else:
			PropKit.led(lk, 0.118, -0.02, Color(0.22, 0.07, 0.05), 0.014, 0.0, "plastic")
		# (the stencilled number above the slot is the reader's gate number, added per instance at load:
		# table_gate_meshes / CardGates, 2026-10-03; the per-face 1..4 slot numbers it replaces read as gates)
		PropKit.scratches(lk, rng, 0.0, -0.02, 0.24, 0.11, 7, 0.0032, Color(0.52, 0.5, 0.46))
		PropKit.streak(lk, rng.randf_range(-0.02, 0.02), -0.065, 0.07, 0.11, PropKit.OIL, 0.003)
		PropKit.bolt_row(lk, Vector3(-0.1, 0.022, 0.006), Vector3(0.1, 0.022, 0.006), 2, 0.012)
		lk.pop()
	lk.push_tint(City.BRONZE)
	for i in 4:
		lk.beam("steel", tip, corners[i], 0.018, 0.018, 0.004)
	lk.pop_tint()
	var parts := []
	parts.append(_part("Base", lk, {"pivot": Vector3.ZERO, "scale": Vector3(1, 2.0 / 5.0, 1)}, "table_base"))
	# hood: brown pyramid with a bronze rim and a sensor eye
	var hk := ArchKit.kit()
	var apex := Vector3(0, top, 0)
	var hood := Parts.ega(6).lerp(Color(0.4, 0.3, 0.2), 0.3)
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		hk.push_tint(hood)
		hk.tri_out("paint_panel", a, b, apex, Vector3(0, ym + 0.1, 0))
		hk.pop_tint()
		# detail pass: rust runs from the apex fittings, dirt along the lower edge, scuffs, a bolt row on the rim,
		# soot round the sensor eye, a bolted repair plate on one face
		var c := (a + b + apex) / 3.0
		var n := (b - a).cross(apex - a).normalized()
		if n.dot(c - Vector3(0, ym + 0.1, 0)) < 0.0:
			n = -n
		hk.push(PropKit.face_xf(c, a, b, n, apex))
		for sx in [-0.035, 0.03]:
			PropKit.streak(hk, sx + rng.randf_range(-0.01, 0.01), 0.3, 0.035, rng.randf_range(0.28, 0.45), ArchKit.RUST, 0.003, "grime_paint")
		hk.push(Transform3D(Basis.IDENTITY, Vector3(0, -0.214, 0.0)))
		ArchKit.base_stain(hk, rng, "paint_panel", hood, ArchKit.DIRT, -0.24, 0.24, 0.11, 0.0025, 0.75)
		hk.pop()
		PropKit.blotch(hk, "grime_paint", 0.0, 0.37, 0.024, rng, PropKit.SOOT, 0.004)
		PropKit.scratches(hk, rng, 0.0, -0.05, 0.3, 0.2, 5, 0.0035, Color(0.42, 0.36, 0.3))
		PropKit.bolt_row(hk, Vector3(-0.24, -0.19, 0.004), Vector3(0.24, -0.19, 0.004), 5, 0.014)
		if i == 1:
			PropKit.patch(hk, 0.07, 0.02, 0.12, 0.09, PropKit.mute(Color(0.42, 0.4, 0.32), 0.3), 0.0, "grime_paint", 4)
		hk.pop()
	hk.push_tint(City.BRONZE)
	for i in 4:
		hk.beam("steel", corners[i], corners[(i + 1) % 4], 0.025, 0.025, 0.005)
		hk.beam("steel", corners[i], apex, 0.012, 0.012, 0.003)
	hk.sphere("steel", apex, Vector3.ONE * 0.035, 4, 8)
	hk.pop_tint()
	hk.push_tint(Color(1.0, 0.25, 0.15))
	hk.sphere("glow", apex + Vector3(0, 0.03, 0), Vector3.ONE * 0.02, 4, 8)
	hk.pop_tint()
	parts.append(_part("Hood", hk, {"pivot": Vector3(0, ym, 0), "scale": Vector3(1, 0.02, 1), "move": Vector3(0, -3 * U, 0)}, "table_hood"))
	parts.append(ArchKit.fine(f, rng, 40.0))
	return _rig(rng, parts, {"visibility_end": 120.0})


## Remake QoL (access cards named by gate, 2026-10-03): the gate number `text` stencilled on one reader, as two
## meshes in the frames of the rig's parts: [Base mesh (small, above each card slot), Hood mesh (large, on each
## hood face)]. Same face geometry as `table` above; CardGates adds them under Detail/Base and Detail/Hood so
## they retract with the reader and vanish with the art in the classic look. Built at load, not baked.
static func table_gate_meshes(text: String) -> Array:
	var r := 5 * U
	var ym := 5 * U
	var top := 14 * U
	var corners := [Vector3(r, ym, r), Vector3(-r, ym, r), Vector3(-r, ym, -r), Vector3(r, ym, -r)]
	var tip := Vector3(0, 0.02, 0)
	var apex := Vector3(0, top, 0)
	var bk := ArchKit.kit()
	var hk := ArchKit.kit()
	var h_base := 0.05 if text.length() < 2 else 0.04
	var h_hood := 0.13 if text.length() < 2 else 0.1
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		# lower face (card slot): number above the slot
		var c := (tip + a + b) / 3.0
		var n := (a - tip).cross(b - tip).normalized()
		if n.dot(c - Vector3(0, ym * 0.6, 0)) < 0.0:
			n = -n
		bk.push(PropKit.face_xf(c, a, b, n, (a + b) * 0.5))
		PropKit.digits(bk, text, 0.0, 0.075, h_base, PropKit.STENCIL, 0.0035)
		bk.pop()
		# hood face: large stencil below the repair plate, readable from the approach
		c = (a + b + apex) / 3.0
		n = (b - a).cross(apex - a).normalized()
		if n.dot(c - Vector3(0, ym + 0.1, 0)) < 0.0:
			n = -n
		hk.push(PropKit.face_xf(c, a, b, n, apex))
		PropKit.digits(hk, text, -0.02, -0.095, h_hood, PropKit.STENCIL_Y, 0.0045)
		hk.pop()
	return [bk.commit(Mats.all()), hk.commit(Mats.all())]


# =====================================================================================================
# MEDIBL01: the 5 x 2.2 m medi-bloc, the service bay of every planet (id 206: walk in, zone 110 on planet 1,
# "SOUHAITEZ-VOUS UNE REVISION COMPLETE? O/N" -> "REVISION EFFECTUEE", every stat refilled). The original is a
# carved room, not a block (MEDIBL01.3D): a white (15) shell open at the model's +Z end (the original's -z), with
# 3-unit side walls whose brown (6) inner faces stand at x = +-37, grey (8) chamfers from their tops (y 25) up
# to the roof edge (x +-40, y 35), a double-sided back wall and roof and no floor. The service (ANIM_GOTO label 1:
# morph MEDIBL01 -> MEDIBL02) moves the inner faces in to x = +-22 (a 2.75 m bay), the chamfers following
# (magenta 13 in the destination model); leaving the zone (label 2) opens it again.
# Remade (user request 2026-10-05, "carved inside as the original"): a thin shell, roof and back wall round the
# original's open interior, a steel deck; each brown inner face is a heavy service wall (built-in scanner slot,
# treatment head, umbilical port, vent, screen) that slides in on floor rails with a pleated bellows behind it,
# and a pleated rubber hood above it is the chamfer (a `strut` part: fixed at the roof edge, its foot rides the
# wall top, so it stays on the original's line). Magenta treatment lamps light while the walls are in. All
# motions are linear in t, like the original's vertex blend (= the collision hull at every frame).
const MB_X := 40.0 / 16.0       # outer half width
const MB_XE := 37.0 / 16.0      # inner faces, MEDIBL01
const MB_XC := 22.0 / 16.0      # inner faces, MEDIBL02
const MB_Z := 20.0 / 16.0       # half depth: back wall at -Z, open at +Z
const MB_H := 35.0 / 16.0       # roof
const MB_HW := 25.0 / 16.0      # top of the inner faces
const MB_SK := 0.06             # shell skin
const MB_PT := 0.08             # service wall thickness
const MB_BZ := -MB_Z + 0.07     # back wall, inner face
const MB_RF := MB_H - 0.08      # ceiling (roof underside)
const MB_TREAT := Color(1.0, 0.42, 0.92)   # treatment lamps (the destination model's magenta 13)


static func medibl(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	k.key_map["plastic"] = "grime_paint"   # chipped, grimy enamel instead of clean plastic
	var f := ArchKit.kit()
	var white := Parts.ega(15).lerp(Color(0.78, 0.8, 0.8), 0.3)
	var brown := Parts.ega(6).lerp(Color(0.45, 0.35, 0.28), 0.3)
	var grey := Parts.ega(8)
	var frame_col := Parts.DARK_STEEL.lerp(grey, 0.5)
	var X := MB_X
	var XE := MB_XE
	var XC := MB_XC
	var XS := MB_X - MB_SK
	var Z := MB_Z
	var H := MB_H
	var HW := MB_HW
	var BZ := MB_BZ
	var RF := MB_RF

	# ---- shell: side skins, back wall, roof slab with a small drip edge
	k.push_tint(white)
	for s: float in [-1.0, 1.0]:
		k.box_mm("plastic", Vector3(s * XS, 0, -Z), Vector3(s * X, RF, Z), 0.015)
	k.box_mm("plastic", Vector3(-XS, 0, -Z), Vector3(XS, RF, BZ), 0.015)
	k.box_mm("plastic", Vector3(-X - 0.03, RF, -Z - 0.03), Vector3(X + 0.03, H, Z + 0.03), 0.02)
	k.pop_tint()
	# open end: steel jambs over the skins' edges and a shallow lintel angle under the roof edge
	k.push_tint(frame_col)
	for s: float in [-1.0, 1.0]:
		k.box_mm("paint", Vector3(s * (XE + MB_PT + 0.004), 0, Z - 0.06), Vector3(s * (X + 0.012), RF, Z + 0.012), 0.01)
	k.box_mm("paint", Vector3(-X - 0.012, RF - 0.07, Z - 0.06), Vector3(X + 0.012, RF, Z + 0.012), 0.01)
	k.pop_tint()
	# outer kick strip (brown, the old plinth) round the three closed sides
	k.push_tint(brown)
	for s: float in [-1.0, 1.0]:
		k.box_mm("paint_panel", Vector3(s * (X - 0.01), 0, -Z - 0.012), Vector3(s * (X + 0.014), 0.16, Z - 0.06), 0.006)
	k.box_mm("paint_panel", Vector3(-X - 0.014, 0, -Z - 0.014), Vector3(X + 0.014, 0.16, -Z + 0.01), 0.006)
	k.pop_tint()
	# jamb fronts: worn hazard stripes, a cyan guide strip (one flickering), bolts
	f.push(Transform3D(Basis.IDENTITY, Vector3(0, 0, Z + 0.012)))
	for s: float in [-1.0, 1.0]:
		var jx0 := minf(s * (XE + MB_PT + 0.01), s * (X + 0.006))
		var jw := X + 0.006 - (XE + MB_PT + 0.01)
		PropKit.stripes(f, jx0, 0.04, jw, 1.05, 0.003)
		f.push_tint(Color(0.3, 0.9, 1.0))
		f.box("glow_soft" if s < 0 else "glow_flicker", Vector3(jx0 + jw * 0.5, 1.6, 0.004), Vector3(0.03, 0.55, 0.006), 0.0)
		f.pop_tint()
		PropKit.bolt_row(f, Vector3(jx0 + jw * 0.5, 1.2, 0.002), Vector3(jx0 + jw * 0.5, RF - 0.12, 0.002), 4, 0.014)
		PropKit.blotch(f, "grimy", jx0 + jw * 0.5, 0.25, 0.08, rng, PropKit.DIRT, 0.006, 2.2)
	PropKit.stripes(f, -1.0, RF - 0.06, 2.0, 0.05, 0.003)
	f.pop()

	# ---- floor: steel deck, guide rails for the walls, worn markings
	k.push_tint(Parts.DARK_STEEL.lerp(Parts.STEEL, 0.35))
	k.box_mm("steel", Vector3(-XS, 0, BZ), Vector3(XS, 0.02, Z), 0.004)
	k.pop_tint()
	k.push_tint(Parts.STEEL.darkened(0.2))
	for s: float in [-1.0, 1.0]:
		for rz: float in [BZ + 0.14, Z - 0.14]:
			k.box_mm("steel", Vector3(s * (XC - 0.06), 0.02, rz - 0.025), Vector3(s * XS, 0.045, rz + 0.025), 0.004)
	k.pop_tint()
	var floor_xf := PropKit.plane_xf(Vector3(0, 0.02, 0), Vector3.RIGHT, Vector3.UP)   # local (x, y) = model (x, -z)
	f.push(floor_xf)
	for s: float in [-1.0, 1.0]:
		# "keep clear" band over the walls' travel, between the rails
		PropKit.stripes(f, minf(s * (XC - 0.03), s * (XE - 0.02)), -(Z - 0.22), XE - XC + 0.01, (Z - 0.22) - (BZ + 0.22), 0.002,
			PropKit.mute(Parts.HAZARD, 0.2), Color(0.12, 0.12, 0.11), 0.16)
	# stand-here box (faded yellow outline), chevrons in from the open end, a drain grille, oil and boot scuffs
	f.push_tint(PropKit.mute(Parts.HAZARD, 0.45))
	for e: Array in [[-0.62, -0.62, 0.62, -0.58], [-0.62, 0.58, 0.62, 0.62], [-0.62, -0.62, -0.58, 0.62], [0.58, -0.62, 0.62, 0.62]]:
		PropKit.flat(f, "grimy", e[0], e[1] - 0.15, e[2], e[3] - 0.15, 0.003)
	f.pop_tint()
	ArchKit.stencil_chevrons(f, 0.0, -(Z - 0.35), 0.16, 3, -PI / 2, 0.003, PropKit.mute(Parts.HAZARD, 0.45))
	PropKit.grille(f, 0.0, 0.25, 0.42, 0.3, 0.0, PropKit.GUNMETAL, 0.06)
	PropKit.blotch(f, "grimy", -0.35, -0.3, 0.22, rng, PropKit.OIL, 0.004, 0.7)
	PropKit.blotch(f, "grimy", 0.45, 0.4, 0.14, rng, PropKit.OIL, 0.0045, 0.6)
	PropKit.blotch(f, "grimy", 0.1, 0.62, 0.3, rng, Color(0.28, 0.12, 0.09), 0.0035, 0.5)   # dried spill
	PropKit.scratches(f, rng, 0.0, -0.2, 1.2, 1.0, 9, 0.005, Color(0.36, 0.36, 0.35), 0.003)
	PropKit.blotch(f, "grimy", 0.0, -(Z - 0.15), 0.45, rng, PropKit.DIRT, 0.0055, 0.35)  # sand tracked in
	f.pop()

	# ---- back wall, inside (frame: x = model x, y up, +z into the bay). The equipment stays within
	# |x| < 1.3 below the wall tops, so it is clear of the service walls when they are in.
	var bw := Transform3D(Basis.IDENTITY, Vector3(0, 0, BZ))
	k.push(bw)
	f.push(bw)
	k.push_tint(white.darkened(0.1))
	k.box("plastic", Vector3(0, 1.02, 0.012), Vector3(2.3, 1.12, 0.024), 0.01)        # inset service panel
	k.pop_tint()
	# medical cross light box above it (one bar failing)
	k.push_tint(Color(0.2, 0.2, 0.21))
	k.box("paint", Vector3(0, 1.82, 0.03), Vector3(0.5, 0.42, 0.06), 0.01)
	k.pop_tint()
	k.push_tint(Color(0.75, 0.14, 0.1))
	k.box("glow_soft", Vector3(0, 1.82, 0.062), Vector3(0.34, 0.1, 0.006), 0.0)
	k.box("glow_flicker", Vector3(0, 1.82, 0.064), Vector3(0.1, 0.34, 0.006), 0.0)
	k.pop_tint()
	PropKit.screen(k, "screen_worn", 0.0, 1.2, 0.66, 0.38, 0.024)
	for i in 6:
		var dead := i == 4
		PropKit.led(f, -0.25 + i * 0.1, 0.9, Color(0.2, 0.08, 0.06) if dead else [Color(0.2, 1.0, 0.3), Color(1.0, 0.7, 0.1), Color(0.2, 0.8, 1.0)][i % 3],
			0.02, 0.024, "rubber" if dead else "glow")
	ArchKit.keypad(f, 0.52, 1.0, 0.024)
	PropKit.gauge(f, -0.55, 1.3, 0.06, rng, 0.024)
	PropKit.gauge(f, -0.55, 1.12, 0.045, rng, 0.024)
	PropKit.digits(f, "206", -0.82, 1.5, 0.09, Color(0.32, 0.3, 0.28), 0.03)
	PropKit.bolt_row(f, Vector3(-1.1, 1.55, 0.026), Vector3(1.1, 1.55, 0.026), 8, 0.014)
	PropKit.bolt_row(f, Vector3(-1.1, 0.49, 0.026), Vector3(1.1, 0.49, 0.026), 8, 0.014)
	# umbilical ports either side: oxygen (blue corrugated hose to a nozzle holster), charge (heavy cable to a plug)
	for s: float in [-1.0, 1.0]:
		var px := s * 0.92
		var hx := s * 0.7
		var col := Color(0.2, 0.32, 0.5) if s < 0 else Color(0.62, 0.36, 0.12)
		k.push_tint(Color(0.18, 0.19, 0.2))
		k.box("paint", Vector3(px, 1.12, 0.045), Vector3(0.2, 0.26, 0.05), 0.01)
		k.pop_tint()
		k.push_tint(Parts.STEEL.darkened(0.15))
		k.rod("steel", Vector3(px, 1.08, 0.07), Vector3(px, 1.08, 0.11), 0.045, 12)
		k.pop_tint()
		PropKit.hose(k, [Vector3(px, 1.08, 0.11), Vector3(px + s * 0.02, 0.8, 0.12), Vector3(px - s * 0.06, 0.58, 0.11),
			Vector3(hx + s * 0.04, 0.62, 0.1), Vector3(hx, 0.84, 0.08)], 0.026 if s > 0 else 0.022, col)
		k.push_tint(Color(0.14, 0.14, 0.15))
		k.box("paint", Vector3(hx, 0.92, 0.05), Vector3(0.09, 0.16, 0.06), 0.008)     # holster
		k.pop_tint()
		k.push_tint(Parts.HAZARD.darkened(0.2) if s > 0 else Color(0.25, 0.42, 0.6))
		k.box("plastic", Vector3(hx, 0.98, 0.09), Vector3(0.07, 0.12, 0.05), 0.01)     # plug / nozzle grip
		k.pop_tint()
		PropKit.led(f, px + s * 0.07, 1.22, Color(0.2, 1.0, 0.3) if s < 0 else Color(1.0, 0.25, 0.1), 0.018, 0.07)
		if s > 0:
			PropKit.bolt_icon(f, "grimy", px, 1.2, 0.06, 0.071)
		else:
			PropKit.ring(f, "grimy", px, 1.2, 0.02, 0.032, 0.071)
		ArchKit.streak(f, rng, "grimy", white, PropKit.OIL, px, 1.0, 0.45, 0.07, 0.025, 0.6)
	# vent low left, junction box low right, conduit up from it to the ceiling
	PropKit.grille(f, -0.8, 0.3, 0.36, 0.24, 0.0)
	PropKit.blotch(f, "grimy", -0.8, 0.5, 0.12, rng, PropKit.SOOT.lerp(white, 0.5), 0.004, 0.6)
	# junction box flat on the wall (Parts.junction_box runs a conduit 0.4 m out across the floor: not in a bay)
	f.push_tint(Color(0.55, 0.57, 0.5))
	f.box("paint", Vector3(0.85, 0.36, 0.05), Vector3(0.32, 0.4, 0.1), 0.015)
	f.pop_tint()
	f.push_tint(Parts.DARK_STEEL)
	f.box("paint", Vector3(0.85, 0.575, 0.06), Vector3(0.36, 0.03, 0.12), 0.005)
	f.pop_tint()
	Parts.pipe(f, [Vector3(0.78, 0.16, 0.05), Vector3(0.78, 0.0, 0.05)], 0.022, Parts.DARK_STEEL, "steel", false)
	Parts.pipe(f, [Vector3(0.92, 0.16, 0.05), Vector3(0.92, 0.0, 0.05)], 0.018, Parts.DARK_STEEL, "steel", false)
	PropKit.led(f, 0.95, 0.48, Color(0.1, 1.0, 0.2), 0.02, 0.1)
	ArchKit.conduit(f, [Vector3(1.2, 0.3, 0.03), Vector3(1.2, 1.9, 0.03), Vector3(1.6, 1.9, 0.03), Vector3(1.6, RF, 0.03)], 0.02)
	# two service pipes along the top (above the wall tops; they dive into the wall before the hoods)
	for i in 2:
		var py := 1.97 - i * 0.075
		var r := 0.03 - i * 0.008
		Parts.pipe(k, [Vector3(-1.95, py, -0.02), Vector3(-1.9, py, r + 0.02), Vector3(1.9, py, r + 0.02), Vector3(1.95, py, -0.02)], r,
			[Color(0.42, 0.44, 0.4), Color(0.3, 0.36, 0.42)][i])
	k.push_tint(Color(0.5, 0.12, 0.1))
	k.rod("steel", Vector3(-0.4, 1.97, 0.05), Vector3(-0.4, 1.97, 0.1), 0.012, 6)
	k.cyl("steel", Vector3(-0.4, 1.97, 0.1), 0.07, 0.07, 0.012, 12)                    # hand wheel
	k.pop_tint()
	# grime: dirt rising from the deck, water from the pipes, rust from the bolts, scuffs, a repair patch
	# (no base_stain band here: its pale ragged top read as white teeth against the grimy wall; soft blotches)
	for i in 7:
		PropKit.blotch(f, "grimy", -1.9 + i * 0.63 + rng.randf_range(-0.1, 0.1), 0.12, 0.3, rng, white.lerp(ArchKit.DIRT, 0.55), 0.0025, 0.45)
	ArchKit.streaks(k, rng, "plastic", white, ArchKit.WATER, -1.8, 1.8, 1.92, 0.7, 9, 0.002, 0.55)
	for i in 6:   # short rust runs from the lower bolt row (dark tapered runs: a wall-coloured fade read pale)
		PropKit.streak(f, -0.95 + i * 0.38 + rng.randf_range(-0.05, 0.05), 0.47, 0.022, rng.randf_range(0.12, 0.26), PropKit.mute(ArchKit.RUST, 0.2), 0.027)
	PropKit.scratches(f, rng, 0.0, 0.3, 2.0, 0.35, 12, 0.026, Color(0.5, 0.48, 0.44))
	ArchKit.patch(f, rng, -1.55, 0.95, 0.4, 0.3, 0.002, Color(0.6, 0.6, 0.56), "grime_paint")
	ArchKit.stencil_digits(f, "02", 1.6, 1.4, 0.12, 0.003, Color(0.3, 0.29, 0.27))
	k.pop()
	f.pop()

	# ---- ceiling: two strip lights across (one flickering), a scanner beam with a sensor head, conduits
	ArchKit.ceiling_light(k, Vector3(0, RF, -0.45), 1.1, 0)
	ArchKit.ceiling_light(k, Vector3(0, RF, 0.55), 1.1, 1)
	k.push_tint(Parts.STEEL.darkened(0.25))
	k.box_mm("steel", Vector3(-1.25, RF - 0.06, 0.02), Vector3(1.25, RF, 0.1), 0.006)
	k.pop_tint()
	k.push_tint(Color(0.18, 0.18, 0.19))
	k.box("paint", Vector3(0.2, RF - 0.085, 0.06), Vector3(0.22, 0.05, 0.14), 0.008)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.2, 0.12))
	k.box("glow", Vector3(0.2, RF - 0.112, 0.06), Vector3(0.16, 0.006, 0.02), 0.0)
	k.pop_tint()
	for s: float in [-1.0, 1.0]:
		ArchKit.conduit(f, [Vector3(s * 1.45, RF - 0.03, BZ + 0.02), Vector3(s * 1.45, RF - 0.03, Z - 0.1)], 0.018)
	f.push(PropKit.plane_xf(Vector3(0, RF - 0.001, 0), Vector3.RIGHT, Vector3.DOWN))
	PropKit.blotch(f, "grimy", 0.0, 0.5, 0.4, rng, PropKit.SOOT.lerp(white, 0.55), 0.002, 0.5)   # lamp soot
	PropKit.blotch(f, "grimy", -0.9, -0.3, 0.3, rng, ArchKit.WATER.lerp(white, 0.4), 0.002, 0.7)  # damp patch
	f.pop()

	# ---- outside, the back (closed) end: the old front panel (cross, worn screen, gauges, hoses, spill...)
	var back := Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -(Z + 0.002)))
	k.push(back)
	f.push(back)
	k.push_tint(Color(0.75, 0.14, 0.1))
	k.box("glow_soft", Vector3(0, 1.85, 0), Vector3(0.36, 0.1, 0.01), 0.0)
	k.box("glow_flicker", Vector3(0, 1.85, 0.001), Vector3(0.1, 0.36, 0.01), 0.0)
	k.pop_tint()
	k.push_tint(Color(0.15, 0.15, 0.16))
	k.box("plastic", Vector3(0, 1.1, 0.01), Vector3(0.7, 0.45, 0.02), 0.01)
	k.pop_tint()
	k.panel("screen_worn_amber", Vector3(-0.31, 0.9, 0.021), Vector3(0.62, 0, 0), Vector3(0, 0.38, 0))
	for i in 5:
		var dead := i == 3
		k.push_tint(Color(0.2, 0.08, 0.06) if dead else [Color(0.2, 1.0, 0.3), Color(1.0, 0.7, 0.1), Color(0.2, 0.8, 1.0)][i % 3])
		k.box("rubber" if dead else "glow", Vector3(-0.25 + i * 0.125, 0.75, 0.012), Vector3(0.03, 0.03, 0.01), 0.0)
		k.pop_tint()
	k.push_tint(brown.darkened(0.1))
	k.box("paint", Vector3(0, 0.4, 0.01), Vector3(2 * XC - 0.2, 0.3, 0.02), 0.008)
	k.pop_tint()
	ArchKit.base_stain(k, rng, "plastic", white, ArchKit.DIRT, -XE, XE, 0.75, 0.003, 0.7)
	ArchKit.streaks(k, rng, "plastic", white, Color(0.32, 0.12, 0.08), -0.3, 0.3, 0.68, 0.35, 3, 0.004, 0.75)
	ArchKit.streaks(k, rng, "plastic", white, ArchKit.WATER, -XE + 0.1, XE - 0.1, H - 0.18, 0.6, 8, 0.004, 0.55)
	PropKit.scratches(f, rng, 0.0, 0.4, 2 * XC - 0.4, 0.26, 10, 0.023, Color(0.5, 0.45, 0.38))
	PropKit.gauge(f, -0.62, 1.2, 0.06, rng, 0.004)
	PropKit.gauge(f, -0.62, 1.02, 0.045, rng, 0.004)
	PropKit.grille(f, 0.66, 1.15, 0.3, 0.22, 0.004)
	PropKit.blotch(f, "grimy", 0.66, 1.33, 0.1, rng, PropKit.SOOT.lerp(white, 0.6), 0.006, 0.6)
	PropKit.digits(f, "206", 0.0, 1.52, 0.09, Color(0.32, 0.3, 0.28), 0.006)
	PropKit.bolt_row(f, Vector3(-0.38, 1.36, 0.024), Vector3(0.38, 1.36, 0.024), 4, 0.014)
	PropKit.hose(f, [Vector3(0.36, 1.0, 0.03), Vector3(0.42, 0.7, 0.07), Vector3(0.47, 0.36, 0.06), Vector3(0.5, 0.18, 0.035)], 0.022, Color(0.2, 0.22, 0.24))
	PropKit.hose(f, [Vector3(0.33, 0.98, 0.025), Vector3(0.37, 0.66, 0.08), Vector3(0.43, 0.34, 0.07), Vector3(0.44, 0.18, 0.035)], 0.016, Color(0.55, 0.52, 0.45))
	for s: float in [-1.0, 1.0]:
		k.push_tint(Color(0.3, 0.9, 1.0))
		k.box("glow_soft", Vector3(s * (X - 0.12), 1.2, 0.0), Vector3(0.05, 1.6, 0.006), 0.0)
		k.pop_tint()
	k.pop()
	f.pop()

	# ---- outside, the long end faces (x = +-X): service hatch, vent with soot, junction box with conduit, gas
	# bottles in a rack, a hazard pictogram, the unit number, rust under the hinges, dirt and water staining
	for s: float in [-1.0, 1.0]:
		var xf := Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * X, 0, 0))
		k.push(xf)
		f.push(xf)
		ArchKit.base_stain(k, rng, "plastic", white, ArchKit.DIRT, -Z + 0.05, Z - 0.05, 0.8, 0.003, 0.75)
		ArchKit.streaks(k, rng, "plastic", white, ArchKit.WATER, -Z + 0.1, Z - 0.1, H - 0.17, 0.7, 7, 0.004, 0.6)
		k.push_tint(white.darkened(0.12))
		k.box("plastic", Vector3(-0.45, 1.05, 0.01), Vector3(0.8, 1.3, 0.02), 0.006)
		k.pop_tint()
		ArchKit.rust_under(k, rng, "plastic", white, -0.8, 1.5, 0.12, 0.022, 0.45)
		ArchKit.rust_under(k, rng, "plastic", white, -0.8, 0.6, 0.12, 0.022, 0.35)
		ArchKit.handle(f, -0.12, 0.9, 1.2, 0.02)
		PropKit.grille(f, 0.55, 1.65, 0.5, 0.25, 0.0)
		PropKit.blotch(f, "grimy", 0.55, 1.88, 0.16, rng, PropKit.SOOT.lerp(white, 0.6), 0.004, 0.55)
		Parts.junction_box(f, 0.62, 0.9)
		ArchKit.hazard_sign(f, 0.62, 1.25, 0.16, 0.003)
		ArchKit.stencil_digits(f, "206", -0.75, 1.82, 0.1, 0.003, Color(0.3, 0.29, 0.27))
		PropKit.scratches(f, rng, -0.45, 1.0, 0.7, 1.0, 9, 0.024, Color(0.5, 0.5, 0.47))
		for i in 2:
			var bz := 0.95 + i * 0.16
			f.push_tint([Color(0.3, 0.45, 0.35), Color(0.6, 0.6, 0.58)][i])
			f.cyl("grimy", Vector3(bz, 0.04, 0.09), 0.065, 0.065, 0.85, 10)
			f.sphere("grimy", Vector3(bz, 0.89, 0.09), Vector3(0.065, 0.05, 0.065), 4, 10)
			f.pop_tint()
			f.push_tint(Parts.STEEL.darkened(0.3))
			f.cyl("steel", Vector3(bz, 0.92, 0.09), 0.018, 0.018, 0.06, 6)
			f.pop_tint()
		f.push_tint(Parts.DARK_STEEL)
		for y in [0.3, 0.7]:
			f.box("steel", Vector3(1.03, y, 0.16), Vector3(0.36, 0.03, 0.02), 0.004)
		f.pop_tint()
		k.pop()
		f.pop()

	# ---- roof: the cross sign over the open end, a loose cable, a vent stack, the AC unit
	k.push_tint(Color(0.2, 0.2, 0.21))
	k.box("paint", Vector3(0, H + 0.3, Z - 0.2), Vector3(0.55, 0.5, 0.1), 0.01)
	k.beam("steel", Vector3(-0.2, H, Z - 0.2), Vector3(-0.2, H + 0.06, Z - 0.2), 0.04, 0.04)
	k.beam("steel", Vector3(0.2, H, Z - 0.2), Vector3(0.2, H + 0.06, Z - 0.2), 0.04, 0.04)
	k.pop_tint()
	for zs: float in [-1.0, 1.0]:
		k.push_tint(Color(0.75, 0.14, 0.1))
		k.box("glow_soft", Vector3(0, H + 0.3, Z - 0.2 + zs * 0.052), Vector3(0.36, 0.1, 0.006), 0.0)
		k.box("glow_soft", Vector3(0, H + 0.3, Z - 0.2 + zs * 0.054), Vector3(0.1, 0.36, 0.006), 0.0)
		k.pop_tint()
	ArchKit.cable(f, Vector3(-X + 0.2, H + 0.01, -0.3), Vector3(X - 0.3, H + 0.01, 0.2), 0.0, 0.018)
	# (over the roof edge, then down the outside: a straight run to the wall would cut through the bay)
	ArchKit.cable(f, Vector3(-X + 0.3, H + 0.01, -0.2), Vector3(X - 0.02, H + 0.02, 0.6), 0.0, 0.014, Color(0.3, 0.12, 0.08))
	ArchKit.cable(f, Vector3(X - 0.02, H + 0.02, 0.6), Vector3(X + 0.045, H - 0.6, 0.62), 0.0, 0.014, Color(0.3, 0.12, 0.08))
	ArchKit.cable(f, Vector3(0.0, H + 0.05, Z - 0.25), Vector3(1.0, H + 0.01, 0.1), 0.0, 0.012)
	ArchKit.vent_stack(f, Vector3(-1.4, H, 0.6), 0.06, 0.35)
	Parts.hvac(f, Vector3(1.2, H, -0.5), Vector3(0.8, 0.45, 0.7), Color(0.62, 0.62, 0.6))

	# ---- the moving parts: per side a service wall, its bellows, the chamfer hood and its gusset
	var parts := []
	for s: float in [-1.0, 1.0]:
		parts.append_array(_medibl_side(s, rng, brown, grey))
	parts.append(ArchKit.fine(f, rng, 50.0))
	# the bay's own light (cool white), and a magenta wash while the walls are in (hidden in the classic look
	# and while FX-tinted, as every glow part)
	var lamp := OmniLight3D.new()
	lamp.name = "BayLight"
	lamp.position = Vector3(0, RF - 0.3, -0.1)
	lamp.light_color = Color(0.85, 0.93, 1.0)
	lamp.light_energy = 0.55
	lamp.omni_range = 3.4
	lamp.omni_attenuation = 1.3
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 30.0
	lamp.distance_fade_length = 10.0
	parts.append(lamp)
	var wash := lamp.duplicate() as OmniLight3D
	wash.name = "TreatLight"
	wash.position = Vector3(0, 1.2, -0.3)
	wash.light_color = MB_TREAT
	wash.light_energy = 0.7
	wash.omni_range = 2.6
	wash.set_meta("morph", {"show": Vector2(0.3, 1.0)})
	wash.set_meta("glow", true)
	parts.append(wash)
	return _rig(rng, parts, {"visibility_end": 250.0})


## One side (s = -1 left, +1 right) of the service bay: the brown service wall (moves in from x = s * 37 to
## s * 22 units, linear in t), the pleated bellows behind it (stretched from the skin), the pleated hood over it
## (the original's chamfer: a strut from the roof edge to the wall top) and the hood's front gusset.
static func _medibl_side(s: float, rng: RandomNumberGenerator, brown: Color, grey: Color) -> Array:
	var XE := MB_XE
	var XC := MB_XC
	var XS := MB_X - MB_SK
	var Z := MB_Z
	var HW := MB_HW
	var BZ := MB_BZ
	var RF := MB_RF
	var PT := MB_PT
	var tag := "r" if s > 0 else "l"
	var out := []

	# -- service wall: built at its MEDIBL01 place (inner face x = s * XE), frame on that face: local x = s * z,
	# y up, +z into the bay
	var pk := ArchKit.kit()
	pk.key_map["plastic"] = "grime_paint"
	pk.push_tint(brown)
	pk.box_mm("paint_panel", Vector3(s * XE, 0.045, BZ + 0.004), Vector3(s * (XE + PT), HW, Z), 0.012)
	pk.pop_tint()
	pk.push(PropKit.plane_xf(Vector3(s * XE, 0, 0), Vector3(0, 0, s), Vector3(-s, 0, 0)))
	var u0 := minf(s * (BZ + 0.004), s * Z)
	var u1 := maxf(s * (BZ + 0.004), s * Z)
	var uz := func(zm: float) -> float: return s * zm
	# kick plate, cap rail, the treatment-lamp channel under it
	pk.push_tint(Parts.STEEL.darkened(0.25))
	pk.box_mm("steel", Vector3(u0 + 0.02, 0.045, 0.0), Vector3(u1 - 0.02, 0.3, 0.012), 0.004)
	pk.box_mm("steel", Vector3(u0, HW - 0.05, 0.0), Vector3(u1, HW, 0.03), 0.006)
	pk.pop_tint()
	pk.push_tint(Color(0.14, 0.14, 0.15))
	pk.box_mm("paint", Vector3(u0 + 0.15, HW - 0.13, 0.0), Vector3(u1 - 0.15, HW - 0.07, 0.02), 0.004)
	pk.pop_tint()
	# leading edge (the open end): hazard band down the face
	PropKit.stripes(pk, uz.call(Z - 0.14) if s > 0 else uz.call(Z), 0.32, 0.14, HW - 0.48, 0.004)
	PropKit.warning(pk, uz.call(Z - 0.32), 1.25, 0.16, 0.004)
	# scanner slot: dark inset, steel lips, a cyan scan line (the left one flickers)
	var sx: float = uz.call(-0.35)
	pk.push_tint(Color(0.04, 0.04, 0.045))
	PropKit.flat(pk, "rubber", sx - 0.06, 0.26, sx + 0.06, 1.38, 0.003)
	pk.pop_tint()
	pk.push_tint(Parts.STEEL.darkened(0.1))
	pk.box("steel", Vector3(sx - 0.075, 0.82, 0.015), Vector3(0.025, 1.16, 0.03), 0.005)
	pk.box("steel", Vector3(sx + 0.075, 0.82, 0.015), Vector3(0.025, 1.16, 0.03), 0.005)
	pk.pop_tint()
	pk.push_tint(Color(0.45, 0.95, 1.0))
	pk.box("glow_flicker" if s < 0 else "glow_soft", Vector3(sx, 0.82, 0.008), Vector3(0.022, 1.08, 0.006), 0.0)
	pk.pop_tint()
	# treatment head: bezel ring, lens, three folded tool arms
	var hx: float = uz.call(0.38)
	pk.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(hx, 1.05, 0.0)))   # local y -> out of the wall
	pk.push_tint(Color(0.2, 0.21, 0.22))
	pk.cyl("paint", Vector3.ZERO, 0.17, 0.15, 0.045, 18)
	pk.pop_tint()
	pk.push_tint(Parts.STEEL.darkened(0.2))
	pk.cyl("steel", Vector3(0, 0.045, 0), 0.1, 0.09, 0.02, 16)
	pk.pop_tint()
	pk.push_tint(Color(0.6, 0.9, 1.0))
	pk.disc("glow_soft", Vector3(0, 0.066, 0), 0.07, 16, true)
	pk.pop_tint()
	pk.push_tint(Parts.STEEL)
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		var p0 := Vector3(cos(a) * 0.13, 0.05, sin(a) * 0.13)
		var p1 := Vector3(cos(a + 0.9) * 0.2, 0.075, sin(a + 0.9) * 0.2)
		pk.rod("steel", p0, p1, 0.012, 6)
		pk.sphere("steel", p1, Vector3(0.018, 0.018, 0.018), 4, 8)
		pk.rod("steel", p1, p1 + Vector3(0, 0.025, 0), 0.006, 6)
	pk.pop_tint()
	pk.pop()
	PropKit.blotch(pk, "grimy", hx, 1.05, 0.26, rng, PropKit.SOOT.lerp(brown, 0.5), 0.003, 0.9)   # scorched round it
	# vent with soot, a worn readout and a status LED row
	var vx: float = uz.call(-0.85)
	PropKit.grille(pk, vx, 1.22, 0.3, 0.22, 0.0)
	PropKit.blotch(pk, "grimy", vx, 1.42, 0.12, rng, PropKit.SOOT.lerp(brown, 0.4), 0.004, 0.6)
	PropKit.screen(pk, "screen_worn" if s > 0 else "screen_worn_amber", vx, 0.82, 0.26, 0.17, 0.0)
	for i in 4:
		var dead := i == (1 if s > 0 else 3)
		PropKit.led(pk, vx - 0.12 + i * 0.08, 0.62, Color(0.2, 0.08, 0.06) if dead else [Color(0.2, 1.0, 0.3), Color(1.0, 0.7, 0.1)][i % 2],
			0.018, 0.0, "rubber" if dead else "glow")
	# umbilical: right a charge socket with a heavy cable looped to a plug holster, left an oxygen valve with a
	# hand wheel and a blue hose to a nozzle holster
	var px: float = uz.call(0.9)
	var hz: float = uz.call(0.7)
	pk.push_tint(Color(0.16, 0.16, 0.17))
	pk.box("paint", Vector3(px, 0.98, 0.025), Vector3(0.16, 0.22, 0.05), 0.01)
	pk.box("paint", Vector3(hz, 0.8, 0.03), Vector3(0.08, 0.14, 0.06), 0.008)
	pk.pop_tint()
	pk.push_tint(Parts.HAZARD.darkened(0.25) if s > 0 else Color(0.25, 0.42, 0.6))
	pk.box("plastic", Vector3(hz, 0.86, 0.07), Vector3(0.06, 0.1, 0.045), 0.01)
	pk.pop_tint()
	PropKit.hose(pk, [Vector3(px, 0.92, 0.05), Vector3(px, 0.66, 0.07), Vector3((px + hz) * 0.5, 0.5, 0.075),
		Vector3(hz, 0.62, 0.07), Vector3(hz, 0.78, 0.065)], 0.024 if s > 0 else 0.02,
		Color(0.1, 0.1, 0.1) if s > 0 else Color(0.2, 0.32, 0.5))
	if s < 0:
		pk.push_tint(Color(0.5, 0.12, 0.1))
		pk.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(px, 1.04, 0.05)))
		pk.cyl("steel", Vector3.ZERO, 0.055, 0.055, 0.012, 12)
		pk.pop()
		pk.pop_tint()
	else:
		PropKit.bolt_icon(pk, "grimy", px, 1.04, 0.05, 0.051)
	PropKit.led(pk, px, 1.12, Color(0.2, 1.0, 0.3) if s < 0 else Color(1.0, 0.25, 0.1), 0.016, 0.05)
	PropKit.digits(pk, "01" if s < 0 else "02", uz.call(Z - 0.32), 1.42, 0.07, PropKit.STENCIL, 0.004)
	# weathering: dirt rising from the deck, rust from the cap rail, hand grime and scuffs, a dent patch, bolts
	ArchKit.base_stain(pk, rng, "paint_panel", brown, ArchKit.DIRT, u0 + 0.03, u1 - 0.03, 0.55, 0.0135, 0.75)
	ArchKit.streaks(pk, rng, "paint_panel", brown, ArchKit.RUST, u0 + 0.1, u1 - 0.1, HW - 0.14, 0.55, 6, 0.002, 0.6)
	PropKit.blotch(pk, "grimy", uz.call(0.1), 1.0, 0.1, rng, brown.lerp(ArchKit.DIRT, 0.6), 0.004, 1.6)
	PropKit.scratches(pk, rng, uz.call(0.1), 0.62, 1.9, 0.45, 12, 0.004, Color(0.5, 0.45, 0.38))
	PropKit.patch(pk, uz.call(-0.05), 0.42, 0.26, 0.18, Color(0.5, 0.48, 0.44), 0.0, "grimy", 4)
	PropKit.bolt_row(pk, Vector3(u0 + 0.06, 0.36, 0.002), Vector3(u1 - 0.06, 0.36, 0.002), 10, 0.014)
	pk.pop()
	# the plate's leading end face (z = Z): hazard stripes across its thickness
	pk.push(PropKit.plane_xf(Vector3(s * XE, 0, Z), Vector3(s, 0, 0), Vector3(0, 0, 1)))
	PropKit.stripes(pk, 0.0, 0.06, PT, HW - 0.12, 0.003, Parts.HAZARD, Color(0.07, 0.07, 0.07), 0.06)
	pk.pop()
	var wall := _part("Wall" + tag.to_upper(), pk, {"move": Vector3(-s * (XE - XC), 0, 0)}, "medibl_wall_" + tag)
	# treatment lamps along the top channel: lit while the walls are in
	var lk := MeshKit.new()
	lk.push_tint(MB_TREAT)
	lk.box_mm("glow_soft", Vector3(s * (XE - 0.026), HW - 0.115, BZ + 0.22), Vector3(s * (XE - 0.02), HW - 0.085, Z - 0.22), 0.0)
	lk.pop_tint()
	wall.add_child(_part("Treat" + tag.to_upper(), lk, {"show": Vector2(0.3, 1.0)}, "medibl_treat_" + tag, true))
	out.append(wall)

	# -- bellows behind the wall, built squashed between the wall's back (x = s * (XE + PT)) and the skin
	# (x = s * XS); scaled out from the skin as the wall moves in
	var bk := MeshKit.new()
	var bx0 := XE + PT
	var n := 16
	var y0 := 0.06
	var y1 := HW - 0.05
	var z0 := BZ + 0.02
	var z1 := Z - 0.065
	var ins := 0.035
	var ctr := Vector3(0, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	bk.push_tint(grey.darkened(0.45))
	for i in 2 * n:
		var xa := s * lerpf(bx0, XS, float(i) / (2 * n))
		var xb := s * lerpf(bx0, XS, float(i + 1) / (2 * n))
		var ia := ins if i % 2 == 1 else 0.0
		var ib := ins if (i + 1) % 2 == 1 else 0.0
		var ra := [Vector2(y0 + ia, z0 + ia), Vector2(y1 - ia, z0 + ia), Vector2(y1 - ia, z1 - ia), Vector2(y0 + ia, z1 - ia)]
		var rb := [Vector2(y0 + ib, z0 + ib), Vector2(y1 - ib, z0 + ib), Vector2(y1 - ib, z1 - ib), Vector2(y0 + ib, z1 - ib)]
		var c := Vector3((xa + xb) * 0.5, ctr.y, ctr.z)
		for j in 4:
			var j2 := (j + 1) % 4
			var a0 := Vector3(xa, ra[j].x, ra[j].y)
			var a1 := Vector3(xa, ra[j2].x, ra[j2].y)
			var b0 := Vector3(xb, rb[j].x, rb[j].y)
			var b1 := Vector3(xb, rb[j2].x, rb[j2].y)
			bk.tri_out("rubber", a0, b0, b1, c, 1.0 if i % 2 == 1 else 0.0)
			bk.tri_out("rubber", a0, b1, a1, c, 1.0 if i % 2 == 1 else 0.0)
	bk.pop_tint()
	var fb := (XS - (XC + PT)) / (XS - bx0)
	out.append(_part("Bellows" + tag.to_upper(), bk, {"pivot": Vector3(s * XS, 0, 0), "scale": Vector3(fb, 1, 1)},
		"medibl_bellows_" + tag, false, false))

	# -- hood (the chamfer): pleated rubber from the roof edge a to the wall top b0 (MEDIBL01) / b1 (MEDIBL02)
	var a := Vector3(s * XS, RF, 0)
	var b0 := Vector3(s * (XE + PT * 0.55), HW - 0.03, 0)
	var b1 := Vector3(s * (XC + PT * 0.55), HW - 0.03, 0)
	var d := b0 - a
	var nrm := Vector3(d.y, -d.x, 0).normalized()
	if nrm.x * s > 0.0:
		nrm = -nrm          # the pleats bulge towards the bay
	var hk := MeshKit.new()
	var m := 7
	var amp := 0.028
	var behind := a + d * 0.5 - nrm * 0.5
	var pts := []
	for i in 2 * m + 1:
		pts.append(a + d * (float(i) / (2 * m)) + nrm * (amp if i % 2 == 1 else 0.0))
	hk.push_tint(grey.darkened(0.4))
	for i in 2 * m:
		var p: Vector3 = pts[i]
		var q: Vector3 = pts[i + 1]
		var za := Vector3(0, 0, BZ + 0.002)
		var zb := Vector3(0, 0, Z - 0.004)
		hk.tri_out("rubber", p + za, q + za, q + zb, behind, 1.0 if i % 2 == 0 else 0.0)
		hk.tri_out("rubber", p + za, q + zb, p + zb, behind, 1.0 if i % 2 == 0 else 0.0)
	hk.pop_tint()
	# steel stiffeners in the valleys and a clamp bar at each end
	hk.push_tint(Parts.STEEL.darkened(0.35))
	for i in range(2, 2 * m, 2):
		hk.rod("steel", (pts[i] as Vector3) + Vector3(0, 0, BZ + 0.01), (pts[i] as Vector3) + Vector3(0, 0, Z - 0.012), 0.007, 6)
	hk.box_mm("steel", a + Vector3(-s * 0.02, -0.03, BZ), a + Vector3(0, 0, Z), 0.004)
	hk.box_mm("steel", b0 + Vector3(-s * 0.025, -0.01, BZ), b0 + Vector3(s * 0.025, 0.03, Z), 0.004)
	hk.pop_tint()
	var hood := _part("Hood" + tag.to_upper(), hk, {"strut": [a, b0, b1]}, "medibl_hood_" + tag, false, false)
	# treatment lamps on the hood's ridges (the destination model's magenta chamfer)
	var tk := MeshKit.new()
	tk.push_tint(MB_TREAT)
	for i in [3, 7, 11]:
		var p: Vector3 = (pts[i] as Vector3) + nrm * 0.004
		tk.box_mm("glow_soft", p + Vector3(-0.006, -0.006, BZ + 0.3), p + Vector3(0.006, 0.006, Z - 0.3), 0.0)
	tk.pop_tint()
	hood.add_child(_part("HoodTreat" + tag.to_upper(), tk, {"show": Vector2(0.3, 1.0)}, "medibl_hood_treat_" + tag, true))
	out.append(hood)

	# -- gusset: closes the cavity between hood, wall top and skin at the open end (a flat triangle, stretched
	# from the skin like the bellows, so its corner rides the hood's foot)
	var gk := MeshKit.new()
	var gz := Z - 0.008
	var tri := [Vector3(s * XS, RF, gz), Vector3(b0.x, b0.y, gz), Vector3(s * XS, y1 - 0.01, gz)]
	gk.push_tint(grey.darkened(0.5))
	gk.tri_out("rubber", tri[0], tri[1], tri[2], Vector3(s * XS, (RF + y1) * 0.5, gz - 1.0), 0.0)
	gk.pop_tint()
	var fg := (XS - absf(b1.x)) / (XS - absf(b0.x))
	out.append(_part("Gusset" + tag.to_upper(), gk, {"pivot": Vector3(s * XS, 0, 0), "scale": Vector3(fg, 1, 1)},
		"medibl_gusset_" + tag, false, false))
	return out


# =====================================================================================================
# BLIND01: pop-up blast shields across a fence line (the badge readers of planet 1). Two light-cyan (11)
# triangular plates lying almost flat (BLIND01) rise to 1.56 m vertical walls at z = +-3.1 m (BLIND02):
# each rotates up about its hinge line and telescopes to the original's height.
static func blind(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	ArchKit.grit(k)
	var f := ArchKit.kit()
	var cyan := Parts.ega(11).lerp(Color(0.5, 0.58, 0.58), 0.4)
	var X := 40 * U
	var Zh := 50 * U
	# hinge beds (static)
	for zs: float in [-1.0, 1.0]:
		k.push_tint(Parts.CONCRETE.darkened(0.1))
		k.box("concrete", Vector3(5 * U, 0.03, zs * Zh), Vector3(90 * U + 0.1, 0.06, 0.3), 0.01)
		k.pop_tint()
		k.push_tint(Parts.DARK_STEEL)
		for i in 5:
			var x := -X + 0.2 + i * (90 * U - 0.4) / 4.0
			k.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(x + 0.12, 0.06, zs * Zh)))
			k.cyl("steel", Vector3.ZERO, 0.05, 0.05, 0.24, 10)
			k.pop()
		k.pop_tint()
	var parts := []
	# flap 1: hinge along z = +50, triangle (hinge -40..40, tip at x = -40), lying towards -Z at 8.6 degrees
	var d1 := Vector3(0, 7, -46).normalized()
	var l1 := Vector3(0, 7, -46).length() * U
	var d2 := Vector3(0, 4, 50).normalized()
	var l2 := Vector3(0, 4, 50).length() * U
	for fi in 2:
		var hz := Zh if fi == 0 else -Zh
		var dir := d1 if fi == 0 else d2
		var ln := l1 if fi == 0 else l2
		# right-handed plate frame with its normal up (flap 2 runs the other way, so its local x is mirrored)
		var xa := Vector3.RIGHT if fi == 0 else Vector3.LEFT
		var nrm := xa.cross(dir)
		var fb := Basis(xa, dir, nrm)
		var fk := ArchKit.kit()
		fk.push(Transform3D(fb, Vector3(0, 0.06, hz)))
		# plate in (x, along) coordinates
		var poly := [Vector2(-X, 0), Vector2(X, 0), Vector2(-X, ln)] if fi == 0 else [Vector2(X, 0), Vector2(-X, ln), Vector2(X, ln)]
		fk.push_tint(cyan)
		_plate(fk, "paint_panel", poly, -0.03, 0.03)
		fk.pop_tint()
		# stiffeners + hazard band at the hinge + edge rail
		fk.push_tint(Parts.DARK_STEEL)
		_ribs(fk, "paint", poly, Vector2(-X, 0), Vector2(-X, 1), [0.3, 0.9, 1.5, 2.1, 2.7, 3.3, 3.9, 4.6], 0.038, 0.05, 0.02)
		fk.pop_tint()
		fk.push_tint(cyan.darkened(0.2))
		_ribs(fk, "paint", poly, Vector2(-X, 0), Vector2(X, 0), [0.35, 1.2, 2.0], 0.04, 0.04, 0.024)
		fk.pop_tint()
		if fi == 1:
			# the original's second shield stands on one corner (its full-width edge is on top, BLIND02 face 2),
			# which read as an odd floating outline: an open steel truss fills the missing lower triangle so the
			# shield reads as a braced frame (see-through, so it doesn't pretend to block more than the original)
			fk.push_tint(Parts.DARK_STEEL)
			var q0 := Vector3(X, 0, 0)
			var q1 := Vector3(-X, 0, 0)
			var q2 := Vector3(-X, ln, 0)
			fk.rod("steel", q0, q1, 0.035, 8)
			fk.rod("steel", q1, q2, 0.035, 8)
			var nb := 5
			for i in nb:
				var u0 := float(i) / nb
				var u1 := float(i + 1) / nb
				var b0 := q0.lerp(q1, u0)
				var b1 := q0.lerp(q1, u1)
				var h1 := q0.lerp(q2, u1)
				fk.rod("steel", b1, h1, 0.022, 6)
				fk.rod("steel", b0, h1, 0.016, 6)
			fk.pop_tint()
		fk.push(Transform3D(Basis(Vector3.RIGHT, 0.0), Vector3(0, 0, 0.031)))
		if fi == 0:
			Parts.hazard_strip(fk, -X + 0.1, 0.05, 2 * X - 0.3, 0.16, 0.0, 0.2)
		else:
			Parts.hazard_strip(fk, -X + 0.1, ln - 0.22, 2 * X - 0.3, 0.16, 0.0, 0.2)
		fk.pop()
		fk.pop()
		var angle := (PI * 0.5 - atan2(dir.y, absf(dir.z))) * (1.0 if fi == 0 else -1.0)
		var sc := (25.0 * U) / ln
		parts.append(_part("Shield%d" % (fi + 1), fk, {"pivot": Vector3(0, 0.06, hz), "axis": Vector3.RIGHT, "angle": angle,
			"frame": fb, "scale": Vector3(1, sc, 1), "ease": 1.3}, "blind_shield%d" % (fi + 1)))
	# badge reader post by the fence line
	k.push_tint(Parts.DARK_STEEL)
	k.box("paint", Vector3(X + 0.2, 0.55, 0), Vector3(0.16, 1.1, 0.16), 0.02)
	k.pop_tint()
	k.push_tint(Color(0.9, 0.85, 0.7))
	k.box("plastic", Vector3(X + 0.2, 1.0, -0.085), Vector3(0.12, 0.16, 0.02), 0.005)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.2, 0.15))
	k.box("glow", Vector3(X + 0.2, 1.05, -0.097), Vector3(0.06, 0.012, 0.005), 0.0)
	k.pop_tint()
	# detail pass (2026-10-03): sand against the outer side of both hinge beds, conduit from the reader post
	# into the ground, a hazard pictogram and a unit number on the post, dirt up the post
	ArchKit.sand_drift(k, rng, Vector3(-X - 0.2, 0, Zh + 0.18), Vector3(X + 0.5, 0, Zh + 0.18), Vector3(0, 0, 1), 0.55, 0.12)
	ArchKit.sand_drift(k, rng, Vector3(X + 0.5, 0, -Zh - 0.18), Vector3(-X - 0.2, 0, -Zh - 0.18), Vector3(0, 0, -1), 0.55, 0.12)
	ArchKit.conduit(f, [Vector3(X + 0.2, 0.8, 0.1), Vector3(X + 0.2, 0.08, 0.1), Vector3(X + 0.2, 0.03, 0.4)], 0.018, Color(0.25, 0.26, 0.26))
	f.push(Transform3D(Basis(Vector3.UP, PI), Vector3(X + 0.2, 0, -0.085)))
	ArchKit.hazard_sign(f, 0.0, 0.62, 0.11, 0.0)
	ArchKit.stencil_digits(f, "66", -0.05, 0.3, 0.07, 0.0)
	f.pop()
	parts.append(ArchKit.fine(f, rng, 50.0))
	var g := ArchKit.ground(k, rng)
	if g:
		parts.append(g)
	return _rig(rng, parts, {"visibility_end": 250.0})


# =====================================================================================================
# PLANCA02: giant alien flytrap of planet 4 (4.1 m across). Two lobes (blue 1 by the midrib, green 2, red 4
# at the rim, red spines) lie open on the ground (PLANCA02) and snap up to a closed bud 2 m tall (PLANCA01).
static func planca(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var XW := 33 * U
	var RD := 44 * U
	var green := Parts.ega(2).lerp(Color(0.3, 0.45, 0.2), 0.3)
	var blue := Parts.ega(1).lerp(Color(0.2, 0.3, 0.5), 0.2)
	var red := Parts.ega(4).lerp(Color(0.6, 0.12, 0.1), 0.2)
	var lift := atan2(4.0, 42.0)
	# static: midrib stem, roots, a rosette of small leaves
	k.push_tint(green.darkened(0.25))
	var pts := []
	var rad := []
	for i in 9:
		var x := -XW * 1.02 + i * 2.04 * XW / 8.0
		pts.append(Vector3(x, 0.06 + 0.03 * sin(i * 0.9), 0))
		rad.append(0.09 + 0.04 * sin(PI * i / 8.0))
	k.tube("organic", pts, rad, 10, true)
	k.pop_tint()
	for i in 10:
		var a := rng.randf() * TAU
		var base := Vector3(rng.randf_range(-XW * 0.8, XW * 0.8), 0.02, rng.randf_range(-0.1, 0.1))
		k.push_tint(green.darkened(0.4))
		k.tube("organic", [base, base + Vector3(cos(a) * 0.4, -0.05, sin(a) * 0.4), base + Vector3(cos(a) * 0.7, -0.08, sin(a) * 0.7)], [0.035, 0.02, 0.006], 5, true)
		k.pop_tint()
	# fleshy pads at both ends of the midrib
	for i in 8:
		var sx := -1.0 if i < 4 else 1.0
		var a := (i % 4) * 0.7 - 1.05
		var d := Vector3(sx * cos(a), 0, sin(a))
		k.push_tint(green.darkened(0.1).lerp(Parts.ega(10), 0.3 * rng.randf()))
		k.push(Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)) * Basis(Vector3.BACK, 0.25), Vector3(sx * XW * 0.95, 0.04, 0) + d * 0.25))
		k.sphere("organic", Vector3(0.12, 0, 0), Vector3(0.28, 0.05, 0.1), 4, 8)
		k.pop()
		k.pop_tint()
	var parts := []
	for side: float in [-1.0, 1.0]:
		var lk := MeshKit.new()
		# lobe grid: u across (-1..1), v from the midrib (0) to the rim (1); +y = inner face when open
		var nu := 14
		var nv := 9
		var P := func(u: float, v: float) -> Vector3:
			var xm := XW * sqrt(maxf(1.0 - pow(v * 0.97, 2.0), 0.0)) * (1.0 - 0.1 * v)
			var d := v * RD
			var cup := 0.14 * (1.0 - u * u) * sin(PI * v) + 0.12 * v * v * absf(u)
			return Vector3(u * xm, 0.06 + d * sin(lift) + cup, -side * d * cos(lift))
		var grid := []
		for j in nv + 1:
			var row := []
			for i in nu + 1:
				row.append(P.call(-1.0 + 2.0 * i / nu, float(j) / nv))
			grid.append(row)
		var th := 0.05
		# smooth shading: per-vertex normals (up = inner face) and colours (blue midrib -> green -> red rim)
		var nrms := []
		var cin := []
		var cout := []
		for j in nv + 1:
			var nrow := []
			var crow := []
			var orow := []
			for i in nu + 1:
				var u := -1.0 + 2.0 * i / nu
				var v := float(j) / nv
				var du: Vector3 = P.call(minf(u + 0.05, 1.0), v) - P.call(maxf(u - 0.05, -1.0), v)
				var dv: Vector3 = P.call(u, minf(v + 0.05, 1.0)) - P.call(u, maxf(v - 0.05, 0.0))
				var n := du.cross(dv).normalized()
				if n.y < 0.0:
					n = -n
				nrow.append(n)
				var w := absf(u)
				var c: Color = blue.lerp(green.lightened(0.08), smoothstep(0.08, 0.45, v)).lerp(red, smoothstep(0.55, 0.95, maxf(v, w * w)))
				var cl := c.srgb_to_linear()
				cl.a = 0.0
				crow.append(cl)
				var co := green.darkened(0.12 + 0.12 * v).lerp(red.darkened(0.3), smoothstep(0.8, 1.0, maxf(v, w)) * 0.5).srgb_to_linear()
				co.a = 0.0
				orow.append(co)
			nrms.append(nrow)
			cin.append(crow)
			cout.append(orow)
		for j in nv:
			for i in nu:
				var A := [grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]]
				var N := [nrms[j][i], nrms[j][i + 1], nrms[j + 1][i + 1], nrms[j + 1][i]]
				var CI := [cin[j][i], cin[j][i + 1], cin[j + 1][i + 1], cin[j + 1][i]]
				var CO := [cout[j][i], cout[j][i + 1], cout[j + 1][i + 1], cout[j + 1][i]]
				var o := Vector3(0, -th, 0)
				var tris := [[0, 1, 2], [0, 2, 3]] if side > 0.0 else [[0, 2, 1], [0, 3, 2]]
				for t in tris:
					lk.tri_n("organic_glow", A[t[0]], A[t[1]], A[t[2]], N[t[0]], N[t[1]], N[t[2]], CI[t[0]], CI[t[1]], CI[t[2]])
					lk.tri_n("organic", A[t[0]] + o, A[t[2]] + o, A[t[1]] + o, -N[t[0]], -N[t[2]], -N[t[1]], CO[t[0]], CO[t[2]], CO[t[1]])
		# rim band + spines
		lk.push_tint(red.darkened(0.2))
		var rim := []
		var rr := []
		for i in nu + 1:
			rim.append((grid[nv][i] as Vector3) + Vector3(0, -th * 0.5, 0))
			rr.append(0.035)
		lk.tube("organic", rim, rr, 6, true)
		# side rims (u = +-1) join the midrib
		for i in [0, nu]:
			var sr := []
			var srr := []
			for j in nv + 1:
				sr.append((grid[j][i] as Vector3) + Vector3(0, -th * 0.5, 0))
				srr.append(0.03)
			lk.tube("organic", sr, srr, 6, false)
		lk.pop_tint()
		# marginal spines along both rims (u = +-1), longest in the middle, curving up and out
		lk.push_tint(red.lightened(0.05))
		for e: float in [-1.0, 1.0]:
			for j in 16:
				var v := 0.06 + j * 0.9 / 15.0
				var p: Vector3 = P.call(e, v)
				var q: Vector3 = P.call(e * 0.9, v)
				var out := (p - q)
				out.y = 0.0
				var ln := rng.randf_range(0.35, 0.55) * (0.6 + 0.6 * sin(PI * clampf(v, 0.0, 1.0)))
				var tip := p + out.normalized() * ln + Vector3(0, ln * 0.35, 0)
				lk.tube("organic", [p, p.lerp(tip, 0.5) + Vector3(0, ln * 0.12, 0), tip], [0.02, 0.011, 0.002], 5, false)
		lk.pop_tint()
		# trigger hairs on the inner face
		lk.push_tint(Color(0.9, 0.85, 0.6))
		for i in 3:
			var p: Vector3 = P.call(-0.5 + i * 0.5, 0.45)
			lk.rod("organic", p, p + Vector3(0, 0.22, 0), 0.01, 4, true, 0.002)
		lk.pop_tint()
		var dir := Vector3(0, sin(lift), -side * cos(lift))
		var nrm := Vector3.RIGHT.cross(dir)
		var shut := atan2(30.0, 9.0) - lift
		parts.append(_part("Lobe%s" % ("F" if side < 0.0 else "B"), lk, {"pivot": Vector3(0, 0.06, 0), "axis": Vector3.RIGHT,
			"angle": side * shut, "frame": Basis(Vector3.RIGHT, dir, nrm), "scale": Vector3(1, Vector2(30, 9).length() / 42.0, 1), "ease": 0.6},
			"planca_lobe_%s" % ("f" if side < 0.0 else "b")))
	return _rig(rng, parts, {"visibility_end": 200.0})

