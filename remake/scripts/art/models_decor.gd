extends RefCounted
## Flat decorations: door signs and pediments (MA, JARCH1/2, JFENETRE, BAND1/2, TOM) and the paintings hung
## inside houses (TAB01..TAB10). These are 2D designs in the original, so the replacement keeps each design
## (its polygons and lines, in its EGA colours) and turns it into a physical object: enamelled steel plates
## with real thickness, bevelled rims and bolts, rods for the line strokes, a frame and canvas for paintings.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const AnimalParts := preload("res://scripts/art/animal_parts.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")

const MODELS := {
	"MA": "sign", "JARCH1": "sign", "JARCH2": "sign", "JFENETRE": "sign", "BAND1": "banner", "BAND2": "banner", "TOM": "sign",
	"TAB01": "painting", "TAB02": "painting", "TAB03": "painting", "TAB04": "painting", "TAB05": "painting",
	"GROTTE": "mural",
	"TAB06": "painting", "TAB07": "painting", "TAB08": "painting", "TAB09": "painting", "TAB10": "painting",
}

## Extrudes each original polygon into a plate (thickness t along its normal) and each line into a rod.
## Coplanar overlapping polygons (a painting's shapes on its background) are stacked t/2 apart towards the
## viewer (`view_side`, -Z for wall decorations; ZERO = away from the model centre for solids) in the original draw
## order (Model3D.stack_offsets), so the plates' caps never coincide.
## Returns the viewer-side cap of every plate: [[points (Vector3), normal towards the viewer, colour], ...] (for the
## weathering decals of the leftover detail pass, `_weather`).
static func _from_blockout(k: MeshKit, model: Model3D, key: String, t: float, rod_r: float, muted := 0.25, z_off := 0.0, view_side := Vector3.FORWARD) -> Array:
	var s := Model3D.unit_scale
	var stack := model.stack_offsets(view_side)
	var caps := []
	for fi in model.faces.size():
		var f: PackedInt32Array = model.faces[fi]
		var col: Color = Parts.ega(model.face_colors[fi]).lerp(Color(0.5, 0.48, 0.45), muted)
		k.push_tint(col)
		if f.size() >= 3:
			var pts := []
			for idx in f:
				pts.append(model.vertices[idx] * s + Vector3(0, 0, z_off) + stack[fi] * t * 0.5)
			var n: Vector3 = (pts[1] - pts[0]).cross(pts[2] - pts[0])
			if n.length() < 1e-8 and pts.size() > 3:
				n = (pts[2] - pts[0]).cross(pts[3] - pts[0])
			if n.length() < 1e-8:
				k.pop_tint()
				continue
			n = n.normalized()
			var front := []
			var back := []
			for p in pts:
				front.append(p + n * t * 0.5)
				back.append(p - n * t * 0.5)
			if view_side == Vector3.ZERO or n.dot(view_side) >= 0.0:
				caps.append([front, n, col])
			else:
				caps.append([back, -n, col])
			# both caps + rim
			k.poly(key, front)
			var rb := back.duplicate()
			rb.reverse()
			k.poly(key, rb)
			for i in pts.size():
				var j := (i + 1) % pts.size()
				k.quad(key, back[i], back[j], front[j], front[i], 1.0, false)
				k.quad(key, front[i], front[j], back[j], back[i], 1.0, false)
		elif f.size() == 2:
			var a: Vector3 = model.vertices[f[0]] * s + Vector3(0, 0, z_off)
			var b: Vector3 = model.vertices[f[1]] * s + Vector3(0, 0, z_off)
			k.rod("steel", a, b, rod_r, 6)
			k.sphere("steel", a, Vector3.ONE * rod_r * 1.4, 3, 6)
			k.sphere("steel", b, Vector3.ONE * rod_r * 1.4, 3, 6)
		k.pop_tint()
	return caps


static func _name(rng: RandomNumberGenerator) -> String:
	return String(rng.get_meta("model", ""))   # set by build_art.gd


# ----------------------------------------------------------------------------------------- weathering (2026-10-03)
# Leftover detail pass ("gritty and dirty"): the signs, banners and paintings were still clean flat enamel / cloth.
# Decals are laid on each plate's viewer-side cap and clipped to the plate's own outline (Geometry2D), so nothing
# overhangs a triangular pediment or a chevron; they stack 1.5..6 mm in front of the cap (the coplanar rule), well
# inside the t/2 gap of the stacked detail plates, so the original designs stay readable.

## Plane frame of a cap: origin at its centroid, +Z = n (towards the viewer), X as horizontal as possible.
static func _cap_frame(pts: Array, n: Vector3) -> Transform3D:
	var c := Vector3.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	return PropKit.plane_xf(c, Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.BACK, n)


## The cap outline in its frame (counter-clockwise).
static func _cap_poly(xf: Transform3D, pts: Array) -> PackedVector2Array:
	var inv := xf.affine_inverse()
	var out := PackedVector2Array()
	for p in pts:
		var q: Vector3 = inv * (p as Vector3)
		out.append(Vector2(q.x, q.y))
	if Geometry2D.is_polygon_clockwise(out):
		out.reverse()
	return out


## Fills `shape` (2D, in the cap frame already pushed on k) clipped to `clip` at height z, facing +Z.
## `soft`: a stain that fades out towards its own rim (fan from its centre `soft_c`: full `col` there, `base` on
## the shape's rim, in between where the clip outline cuts it), like ArchKit.smudge.
static func _decal(k: MeshKit, key: String, clip: PackedVector2Array, shape: PackedVector2Array, col: Color, z: float, base := Color(-1, 0, 0), soft_c := Vector2.INF) -> void:
	var soft := base.r >= 0.0
	if not soft:
		k.push_tint(col)
	var cs := ArchKit._lin(k, col) if soft else Color()
	var cb := ArchKit._lin(k, base) if soft else Color()
	var rmax := 0.0
	if soft:
		for q in shape:
			rmax = maxf(rmax, (q - soft_c).length())
	var nz := Vector3(0, 0, 1)
	for poly in Geometry2D.intersect_polygons(clip, shape):
		if soft:
			var cc := soft_c if Geometry2D.is_point_in_polygon(soft_c, poly) else _centroid(poly)
			var wcol := func(v: Vector2) -> Color:
				var on_rim := false
				for i in shape.size():
					if Geometry2D.get_closest_point_to_segment(v, shape[i], shape[(i + 1) % shape.size()]).distance_to(v) < 0.0005:
						on_rim = true
						break
				var wgt := 0.0 if on_rim else clampf(1.0 - (v - soft_c).length() / rmax, 0.0, 1.0)
				return cb.lerp(cs, sqrt(wgt))
			var ccol: Color = wcol.call(cc)
			for i in poly.size():
				var a: Vector2 = poly[i]
				var b: Vector2 = poly[(i + 1) % poly.size()]
				if (a - cc).cross(b - cc) < 0.0:
					var tmp := a
					a = b
					b = tmp
				k.tri_n(key, Vector3(cc.x, cc.y, z), Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), nz, nz, nz, ccol, wcol.call(a), wcol.call(b))
			continue
		var idx := Geometry2D.triangulate_polygon(poly)
		for i in range(0, idx.size(), 3):
			var a: Vector2 = poly[idx[i]]
			var b: Vector2 = poly[idx[i + 1]]
			var c: Vector2 = poly[idx[i + 2]]
			if (b - a).cross(c - a) < 0.0:
				var tmp := b
				b = c
				c = tmp
			k.tri(key, Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(c.x, c.y, z))
	if not soft:
		k.pop_tint()


static func _centroid(poly: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for q in poly:
		c += q
	return c / maxf(poly.size(), 1)


static func _blob(rng: RandomNumberGenerator, c: Vector2, rx: float, ry: float, n := 9) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		var r := rng.randf_range(0.55, 1.0)
		out.append(c + Vector2(cos(a) * rx * r, sin(a) * ry * r))
	return out


static func _run(c: Vector2, w: float, l: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	var drift := rng.randf_range(-0.2, 0.2) * w
	return PackedVector2Array([c + Vector2(-w * 0.5, 0), c + Vector2(-w * 0.3 + drift, -l * 0.6), c + Vector2(drift, -l),
		c + Vector2(w * 0.25 + drift, -l * 0.7), c + Vector2(w * 0.5, 0)])


## Weathers every plate of a sign ("sign": enamel: sun-bleached, dirt and soot, chipped to bare metal, bolts with
## rust runs) or a banner ("banner": faded cloth, water marks, mould spots, a tear, frayed hem with loose threads).
static func _weather(k: MeshKit, f: MeshKit, rng: RandomNumberGenerator, caps: Array, key: String, kind: String) -> void:
	for cap in caps:
		var pts: Array = cap[0]
		var n: Vector3 = cap[1]
		var col: Color = cap[2]
		var xf := _cap_frame(pts, n)
		var poly := _cap_poly(xf, pts)
		var bb := Rect2(poly[0], Vector2.ZERO)
		for q in poly:
			bb = bb.expand(q)
		var w := bb.size.x
		var h := bb.size.y
		if w < 0.06 or h < 0.04:
			continue
		var sz := maxf(w, h)
		var zs := 1.0 if kind == "sign" else 0.6
		k.push(xf)
		f.push(xf)
		# sun-bleached / faded patch in the upper part
		var pale := col.lerp(Color(0.82, 0.8, 0.74), 0.32 if kind == "banner" else 0.22)
		var pc := Vector2(bb.get_center().x + rng.randf_range(-0.2, 0.2) * w, bb.end.y - h * 0.3)
		_decal(k, key, poly, _blob(rng, pc, sz * 0.5, h * 0.55, 12), pale, 0.0015 * zs, col, pc)
		# dirt and soot rising from the lower edge, a darker band right at it
		var dirt := col.lerp(ArchKit.DIRT, 0.45)
		var dc := Vector2(bb.get_center().x + rng.randf_range(-0.15, 0.15) * w, bb.position.y)
		_decal(k, key, poly, _blob(rng, dc, w * 0.7, h * 0.5, 14), dirt, 0.003 * zs, col, dc)
		_decal(k, key, poly, PackedVector2Array([bb.position - Vector2(0.01, 0.01), Vector2(bb.end.x + 0.01, bb.position.y - 0.01),
			Vector2(bb.end.x + 0.01, bb.position.y + h * 0.06), Vector2(bb.position.x - 0.01, bb.position.y + h * 0.07)]), col.lerp(ArchKit.DIRT, 0.5), 0.0035)
		if kind == "sign":
			# chips down to bare (rusting) metal, mostly near the outline
			for i in int(clampf(sz * 10.0, 3.0, 9.0)):
				var e := rng.randi() % poly.size()
				var p: Vector2 = (poly[e] as Vector2).lerp(poly[(e + 1) % poly.size()], rng.randf())
				p = p.lerp(bb.get_center(), rng.randf_range(0.0, 0.15))
				var r := rng.randf_range(0.012, 0.035)
				_decal(k, "steel", poly, _blob(rng, p, r, r * 0.7, 7), Color(0.36, 0.33, 0.3) if i % 3 else ArchKit.RUST, 0.0045 * zs)
			# bolts at the inset corners, each with a rust run
			var cen := bb.get_center()
			for q in poly:
				var bp: Vector2 = (q as Vector2) + ((cen - (q as Vector2)).normalized() * 0.055)
				if not Geometry2D.is_point_in_polygon(bp, poly) or (bp - (q as Vector2)).length() > 0.2:
					continue
				f.push_tint(Parts.STEEL.darkened(0.35))
				f.cyl("steel", Vector3(bp.x, bp.y, 0.0), 0.014, 0.012, 0.01, 6)
				f.pop_tint()
				_decal(k, "grimy", poly, _run(bp - Vector2(0, 0.012), 0.022, rng.randf_range(0.08, 0.22), rng), ArchKit.RUST.lerp(col, 0.25), 0.005 * zs)
			# a long rust / soot run from the top edge
			for i in rng.randi_range(1, 2):
				var x := rng.randf_range(bb.position.x + w * 0.2, bb.end.x - w * 0.2)
				_decal(k, "grimy", poly, _run(Vector2(x, bb.end.y + 0.01), rng.randf_range(0.03, 0.07), h * rng.randf_range(0.4, 0.8), rng), [ArchKit.RUST, PropKit.SOOT][i % 2].lerp(col, 0.35), 0.0055 * zs)
			PropKit.scratches(f, rng, bb.get_center().x, bb.get_center().y, w * 0.6, h * 0.5, int(clampf(sz * 6.0, 2.0, 6.0)), 0.006, col.lerp(Color(0.6, 0.58, 0.55), 0.5))
		else:
			# water marks and mould spots
			for i in rng.randi_range(1, 3):
				var p := Vector2(rng.randf_range(bb.position.x, bb.end.x), rng.randf_range(bb.position.y, bb.end.y))
				var r := rng.randf_range(0.04, 0.1) * maxf(1.0, sz)
				_decal(k, key, poly, _blob(rng, p, r, r * 1.3, 10), col.darkened(0.3), 0.0045 * zs, col, p)
			for i in rng.randi_range(4, 9):
				var p := Vector2(rng.randf_range(bb.position.x, bb.end.x), rng.randf_range(bb.position.y, bb.position.y + h * 0.4))
				var r := rng.randf_range(0.006, 0.02)
				_decal(k, key, poly, _blob(rng, p, r, r, 6), Color(0.18, 0.22, 0.14), 0.005 * zs)
			# a tear (a dark split showing the shadow behind the cloth)
			if sz > 0.4:
				var p := Vector2(rng.randf_range(bb.position.x + w * 0.2, bb.end.x - w * 0.2), bb.position.y + h * rng.randf_range(0.15, 0.4))
				var d := Vector2(rng.randf_range(-0.3, 0.3), 1.0).normalized() * rng.randf_range(0.06, 0.14)
				var nn := Vector2(-d.y, d.x).normalized() * 0.008
				_decal(k, key, poly, PackedVector2Array([p, p + d * 0.5 - nn, p + d, p + d * 0.5 + nn * 1.5]), Color(0.04, 0.035, 0.03), 0.0055 * zs)
			# frayed hem: ragged teeth and loose threads under every downward-facing edge
			for e in poly.size():
				var a: Vector2 = poly[e]
				var b: Vector2 = poly[(e + 1) % poly.size()]
				var dir := (b - a)
				var len := dir.length()
				if len < 0.05:
					continue
				var out := Vector2(dir.y, -dir.x) / len   # outward normal of a CCW outline
				if out.y > -0.5:
					continue
				var nt := int(len / 0.035)
				for j in nt:
					var u0 := float(j) / nt
					var u1 := float(j + 1) / nt
					var pa := a.lerp(b, u0)
					var pb := a.lerp(b, u1)
					var tipp := a.lerp(b, (u0 + u1) * 0.5) + Vector2(0, -rng.randf_range(0.004, 0.03))
					var cc := col.darkened(rng.randf_range(0.05, 0.25))
					k.push_tint(cc)
					k.tri(key, Vector3(pa.x, pa.y + 0.004, -0.003), Vector3(tipp.x, tipp.y, -0.003), Vector3(pb.x, pb.y + 0.004, -0.003))
					k.tri(key, Vector3(pa.x, pa.y + 0.004, -0.003), Vector3(pb.x, pb.y + 0.004, -0.003), Vector3(tipp.x, tipp.y, -0.003))
					k.pop_tint()
					if rng.randf() < 0.18:
						var tp := tipp + Vector2(rng.randf_range(-0.01, 0.01), -rng.randf_range(0.04, 0.1))
						f.push_tint(cc.lightened(0.1))
						f.rod("cloth", Vector3(tipp.x, tipp.y + 0.004, -0.003), Vector3(tp.x, tp.y, -0.003), 0.0016, 3, false)
						f.pop_tint()
		k.pop()
		f.pop()


# Door signs / pediments: enamelled plates on stand-off brackets (faded, dirty, chipped and rusting since the
# leftover detail pass 2026-10-03; the designs keep their colours and shapes).
static func sign(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var n := _name(rng)
	var m := Model3D.load_model(n + ".3D")
	var f := MeshKit.new()
	k.key_map = {"paint": "grimy"}
	var caps := _from_blockout(k, m, "paint", 0.03, 0.018, 0.4)
	_weather(k, f, rng, caps, "paint", "sign")
	var box := m.aabb()
	# stand-off brackets behind the plates (towards +Z, the wall side), rusty, with a rust stain on the wall side
	k.push_tint(Parts.DARK_STEEL.lerp(ArchKit.RUST, 0.4))
	for x in [box.position.x + 0.3, box.end.x - 0.3]:
		k.rod("steel", Vector3(x, box.get_center().y, 0.0), Vector3(x, box.get_center().y, 0.12), 0.015, 6)
	k.pop_tint()
	# (MA is line art only: rods, nothing to weather in the fine mesh)
	return {"visibility_end": 120.0, "detail_extras": [ArchKit.fine(f, rng, 45.0)] if f.has_surface("steel") or f.has_surface("grimy") else []}


# Banners: the design printed on heavy cloth hanging from a rod (faded, stained, mouldy, torn and frayed since
# the leftover detail pass; tied to a rusty rod with cords).
static func banner(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var n := _name(rng)
	var m := Model3D.load_model(n + ".3D")
	var f := MeshKit.new()
	var caps := _from_blockout(k, m, "cloth", 0.01, 0.015, 0.45)
	_weather(k, f, rng, caps, "cloth", "banner")
	var box := m.aabb()
	var ry := box.end.y + 0.03
	k.push_tint(Parts.DARK_STEEL.lerp(ArchKit.RUST, 0.5))
	k.rod("steel", Vector3(box.position.x - 0.1, ry, 0), Vector3(box.end.x + 0.1, ry, 0), 0.02, 8)
	k.pop_tint()
	k.push_tint(Parts.ega(14).lerp(Color(0.4, 0.34, 0.22), 0.55))
	for x in [box.position.x - 0.1, box.end.x + 0.1]:
		k.sphere("steel", Vector3(x, ry, 0), Vector3.ONE * 0.035, 4, 8)
	k.pop_tint()
	# tie cords from the rod down to the highest corners of the cloth
	var tops := []
	for cap in caps:
		for p in cap[0]:
			if (p as Vector3).y > box.end.y - 0.12:
				tops.append(p)
	f.push_tint(Color(0.42, 0.38, 0.3))
	var done := {}
	for p in tops:
		var key := "%d" % int(round((p as Vector3).x * 20.0))
		if done.has(key):
			continue
		done[key] = true
		f.rod("cloth", Vector3((p as Vector3).x, ry - 0.015, 0.0), (p as Vector3) + Vector3(0, -0.01, 0), 0.004, 4, false)
		f.sphere("cloth", Vector3((p as Vector3).x, ry, 0.0), Vector3(0.024, 0.024, 0.024), 3, 6)
	f.pop_tint()
	return {"visibility_end": 120.0, "detail_extras": [ArchKit.fine(f, rng, 45.0)]}


# Paintings: the original picture as painted canvas in a moulded frame. Leftover detail pass (2026-10-03): the
# picture itself is untouched (readable, coplanar stacking as before); the canvas margin is foxed and water-marked,
# the gilt frame chipped to the dark gesso with grime in its corners and dust on the top rail, and it hangs from
# a wire on a nail. Everything stays at z <= 0 (in front of the origin plane, see the wall-decoration rule).
static func painting(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var n := _name(rng)
	var m := Model3D.load_model(n + ".3D")
	var box := m.aabb()
	var c := box.get_center()
	var w := box.size.x + 0.3
	var h := box.size.y + 0.3
	# Everything sits in front of the origin plane (z <= 0, the viewer is at -Z): the placements put the origin
	# only 2 units (12.5 cm) inside the house's outer wall line, and planet 2's HOME2 walls are 12 cm thick, so
	# anything behind z = +0.005 is buried in the wall (the canvas used to be, showing wall between frame and picture).
	# canvas: back face on the origin plane
	k.push_tint(Color(0.82, 0.78, 0.68))
	k.box("cloth", Vector3(c.x, c.y, -0.01), Vector3(w, h, 0.02), 0.0)
	k.pop_tint()
	# picture (a few mm proud of the canvas, both faces so it reads from either side)
	_from_blockout(k, m, "cloth", 0.004, 0.012, 0.12, -0.025)
	# canvas margin (between the picture and the frame): foxing, a water mark, a darkened band at the bottom.
	# Viewer-side frame: +Z of the plane frame = -Z of the model.
	var f := MeshKit.new()
	var cf := PropKit.plane_xf(Vector3(c.x, c.y, -0.0215), Vector3.LEFT, Vector3.FORWARD)
	k.push(cf)
	var hw := w * 0.5
	var hh := h * 0.5
	var bw := box.size.x * 0.5
	var bh := box.size.y * 0.5
	var bands := [PackedVector2Array([Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, -bh), Vector2(-hw, -bh)]),
		PackedVector2Array([Vector2(-hw, bh), Vector2(hw, bh), Vector2(hw, hh), Vector2(-hw, hh)]),
		PackedVector2Array([Vector2(-hw, -bh), Vector2(-bw, -bh), Vector2(-bw, bh), Vector2(-hw, bh)]),
		PackedVector2Array([Vector2(bw, -bh), Vector2(hw, -bh), Vector2(hw, bh), Vector2(bw, bh)])]
	_decal(k, "cloth", bands[0], PackedVector2Array([Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, -hh + 0.07), Vector2(-hw, -hh + 0.1)]), Color(0.55, 0.48, 0.38), 0.0)
	for i in 14:
		var b: PackedVector2Array = bands[rng.randi() % 4]
		var bbr := Rect2(b[0], Vector2.ZERO)
		for q in b:
			bbr = bbr.expand(q)
		var p := Vector2(rng.randf_range(bbr.position.x, bbr.end.x), rng.randf_range(bbr.position.y, bbr.end.y))
		var r := rng.randf_range(0.006, 0.02)
		_decal(k, "cloth", b, _blob(rng, p, r, r, 6), Color(0.5, 0.38, 0.25), 0.0015)
	var wm := Vector2(rng.randf_range(-hw * 0.8, hw * 0.8), hh - 0.04)
	for b in bands:
		_decal(k, "cloth", b, _blob(rng, wm, 0.16, 0.1, 12), Color(0.6, 0.53, 0.4), 0.003, Color(0.82, 0.78, 0.68), wm)
	k.pop()
	# gilt frame (chipped, grimy)
	var fc := Color(0.55, 0.42, 0.22)
	k.push_tint(fc)
	var fw := 0.09
	k.box("steel", Vector3(c.x, c.y + h * 0.5 + fw * 0.5, -0.03), Vector3(w + fw * 2, fw, 0.06), 0.02)
	k.box("steel", Vector3(c.x, c.y - h * 0.5 - fw * 0.5, -0.03), Vector3(w + fw * 2, fw, 0.06), 0.02)
	k.box("steel", Vector3(c.x - w * 0.5 - fw * 0.5, c.y, -0.03), Vector3(fw, h, 0.06), 0.02)
	k.box("steel", Vector3(c.x + w * 0.5 + fw * 0.5, c.y, -0.03), Vector3(fw, h, 0.06), 0.02)
	k.pop_tint()
	var ff := PropKit.plane_xf(Vector3(c.x, c.y, -0.0605), Vector3.LEFT, Vector3.FORWARD)
	f.push(ff)
	var ow := hw + fw - 0.02
	var oh := hh + fw - 0.02
	var rails := [PackedVector2Array([Vector2(-ow, hh + 0.02), Vector2(ow, hh + 0.02), Vector2(ow, oh), Vector2(-ow, oh)]),
		PackedVector2Array([Vector2(-ow, -oh), Vector2(ow, -oh), Vector2(ow, -hh - 0.02), Vector2(-ow, -hh - 0.02)]),
		PackedVector2Array([Vector2(-ow, -oh), Vector2(-hw - 0.02, -oh), Vector2(-hw - 0.02, oh), Vector2(-ow, oh)]),
		PackedVector2Array([Vector2(hw + 0.02, -oh), Vector2(ow, -oh), Vector2(ow, oh), Vector2(hw + 0.02, oh)])]
	for i in 16:
		var ri := rng.randi() % 4
		var rr: PackedVector2Array = rails[ri]
		var p := Vector2(rng.randf_range(rr[0].x, rr[2].x), rng.randf_range(rr[0].y, rr[2].y))
		var r := rng.randf_range(0.006, 0.018)
		_decal(f, "grimy", rr, _blob(rng, p, r * 1.6, r, 7), [Color(0.3, 0.2, 0.12), Color(0.62, 0.58, 0.5)][i % 2], 0.0)
	# grime in the inner corners of the moulding
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := Vector2(sx * (hw + 0.02), sy * (hh + 0.02))
			var tri := PackedVector2Array([corner, corner + Vector2(sx * 0.09, 0), corner + Vector2(0, sy * 0.09)])
			for rr in rails:
				_decal(f, "grimy", rr, tri, Color(0.16, 0.12, 0.08), 0.0015)
	f.pop()
	# dust on the top rail, hanging wire and nail (the nail is in front of the origin plane)
	f.push_tint(Color(0.62, 0.6, 0.55))
	f.box("grimy", Vector3(c.x, c.y + hh + fw + 0.0015, -0.033), Vector3(w + fw * 2 - 0.04, 0.003, 0.05), 0.0)
	f.pop_tint()
	var ny := c.y + hh + fw + 0.14
	f.push_tint(Color(0.32, 0.3, 0.28))
	for sx in [-1.0, 1.0]:
		f.rod("steel", Vector3(c.x + sx * (hw - 0.05), c.y + hh + fw - 0.01, -0.008), Vector3(c.x, ny, -0.008), 0.0018, 3, false)
	f.pop_tint()
	f.push_tint(Parts.DARK_STEEL)
	f.rod("steel", Vector3(c.x, ny + 0.006, -0.025), Vector3(c.x, ny + 0.006, 0.0), 0.004, 5)
	f.sphere("steel", Vector3(c.x, ny + 0.006, -0.025), Vector3(0.009, 0.009, 0.004), 3, 6)
	f.pop_tint()
	return {"visibility_end": 60.0, "no_shadow": true, "detail_extras": [ArchKit.fine(f, rng, 30.0)]}


# GROTTE: the cave mural in the planet-4 arrival hall (the only GROTTE.3D instance, MONDE4 object 228): a rough
# stone slab carrying the original drawing as a weathered painted bas-relief of the remake models (see below), the
# original's dashes and marks as pigment strokes, and a few glowing cave-fungus spots.
static func mural(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var m := Model3D.load_model("GROTTE.3D")
	var s := Model3D.unit_scale
	# the slab (replaces the EGA 9 panel face), slightly irregular outline
	var outline := [Vector2(-2.5, 0.31), Vector2(2.5, 0.31), Vector2(2.42, 1.5), Vector2(2.31, 2.69), Vector2(0.0, 2.8), Vector2(-2.31, 2.69), Vector2(-2.44, 1.4)]
	k.push_tint(Parts.ega(9).lerp(Color(0.5, 0.48, 0.44), 0.78))
	for i in outline.size():
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % outline.size()]
		k.quad("grime_stucco", Vector3(a.x, a.y, 0.1), Vector3(b.x, b.y, 0.1), Vector3(b.x, b.y, -0.02), Vector3(a.x, a.y, -0.02), -1.0, false)
		k.quad("grime_stucco", Vector3(a.x, a.y, -0.02), Vector3(b.x, b.y, -0.02), Vector3(b.x, b.y, 0.1), Vector3(a.x, a.y, 0.1), -1.0, false)
	var fr := []
	var bk := []
	for p in outline:
		fr.append(Vector3(p.x, p.y, -0.02))
		bk.append(Vector3(p.x, p.y, 0.1))
	k.poly("grime_stucco", fr)
	k.poly("grime_stucco", bk)
	var fr2 := fr.duplicate()
	fr2.reverse()
	k.poly("grime_stucco", fr2)
	var bk2 := bk.duplicate()
	bk2.reverse()
	k.poly("grime_stucco", bk2)
	k.pop_tint()
	# The drawing (the original's hint for the planet-4 badge guard: a needle animal shoots it) as a weathered
	# bas-relief of the REMAKE models, keeping the original composition: the Logimec robot (ROBOT art, EGA 1 stick
	# figure at +X = the viewer's left) and the TETE03 needle-beak head (animal rig part, the EGA 12/13/8 wedge at
	# -X) on its neck (the EGA 8 line), firing needles along the dashed line (EGA 6) at the robot.
	_relief(k, "res://art/meshes/robot.res", Vector3(1.42, 0.62, 0), deg_to_rad(32.0), 0.8, 0.13, Vector3.ZERO)
	_relief(k, "res://art/animals/tete03.res", Vector3(-0.85, 1.4, 0), PI + deg_to_rad(-8.0), 1.15, 0.2, Vector3(-1.3515, 1.4375, 0))
	# the neck (the original EGA 8 line down to the slab's foot) and the hint of a shoulder
	k.push_tint(AnimalParts.E(13).lerp(AnimalParts.E(8), 0.4).lerp(Color(0.55, 0.52, 0.48), 0.2))
	k.push(Transform3D(Basis.from_scale(Vector3(1, 1, 0.4)), Vector3(0, 0, -0.02)))   # flattened like the reliefs
	k.tube("grime_stucco", [Vector3(-1.85, 1.3, 0), Vector3(-2.0, 1.0, 0), Vector3(-2.16, 0.72, 0), Vector3(-2.26, 0.5, 0)],
		[0.13, 0.15, 0.18, 0.2], 10, false)
	k.pop()
	k.pop_tint()
	for fi in m.faces.size():
		var f: PackedInt32Array = m.faces[fi]
		var ci: int = m.face_colors[fi]
		if f.size() != 2 or ci == 1 or ci == 8:
			continue   # panel, robot figure, head wedge and neck: replaced by the reliefs above
		var a: Vector3 = m.vertices[f[0]] * s
		var b: Vector3 = m.vertices[f[1]] * s
		a.z = -0.03
		b.z = -0.03
		# EGA 6 dashes: faded painted motion streaks, a needle in flight at the leading (+X, robot) end of each;
		# EGA 2 marks: the alarm / impact marks over the robot, scratched and painted
		k.push_tint(Parts.ega(ci).lerp(Color(0.3, 0.25, 0.2), 0.35))
		k.beam("cloth", a, b, 0.03 if ci == 6 else 0.04, 0.006 if ci == 6 else 0.012, 0.0, Vector3.BACK)
		k.pop_tint()
		if ci == 6:
			_needle(k, b + Vector3(-0.06, 0, -0.03), Vector3.RIGHT)
	# needles that already struck the robot (bristling from its hull / side armour)
	for p in [[Vector3(0.86, 1.02, -0.2), Vector3(1, -0.25, 0.4)], [Vector3(0.93, 1.25, -0.22), Vector3(1, 0.1, 0.5)], [Vector3(1.0, 0.82, -0.18), Vector3(1, -0.4, 0.3)]]:
		_needle(k, p[0] - (p[1] as Vector3).normalized() * 0.12, (p[1] as Vector3).normalized(), 0.2)
	# glowing fungus spots in the stone's lower corners
	for i in 10:
		var p := Vector3(rng.randf_range(-2.3, 2.3), rng.randf_range(0.35, 0.8), -0.03)
		k.push_tint(Color(0.3, 1.0, 0.7))
		k.sphere("organic_glow", p, Vector3(0.03, 0.03, 0.015) * rng.randf_range(0.6, 1.4), 3, 6)
		k.pop_tint()
	# the meta names the remake models baked into the relief (test_logic checks it)
	return {"visibility_end": 80.0, "metas": {"mural_relief": ["ROBOT", "TETE03"]}}


## Bakes a remake mesh (`path`, an ArtBuilder / animal-part ArrayMesh) into the mural as a bas-relief: scaled by
## `scl`, turned by `yaw` about Y, flattened along Z by `flat` and pushed into the slab so its back sits just inside
## the -Z face. `anchor` (mesh space, before the yaw) lands on `pos` (x, y; ZERO anchor = the mesh's bottom centre).
## Surfaces keep their material looks (mapped onto the shared world materials) and their vertex tints, graded a
## little towards weathered pigment; faces turned towards the slab are dropped.
const STONE_LIN := Color(0.24, 0.22, 0.2)   # linear


static func _relief(k: MeshKit, path: String, pos: Vector3, yaw: float, scl: float, flat: float, anchor: Vector3) -> void:
	var mesh: Mesh = load(path)
	if mesh == null:
		push_error("models_decor: mural relief source %s missing (build the art first)" % path)
		return
	# carved and painted: everything is the stone, but metal stays metal-ish (steel) and the lamps / eyes glossy or lit
	var keys := {"steel": "grime_steel", "glow": "glow", "cr_eye": "plastic", "cr_glow": "glow"}
	var basis := Basis.from_scale(Vector3(1, 1, flat)) * Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * scl)
	var nb := basis.inverse().transposed()
	var a0: Vector3 = anchor
	if anchor == Vector3.ZERO:
		var bb := mesh.get_aabb()
		a0 = Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)
	var surfaces := []
	var zmax := -INF
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var out := PackedVector3Array()
		out.resize(vs.size())
		for i in vs.size():
			out[i] = basis * (vs[i] - a0)
			zmax = maxf(zmax, out[i].z)
		surfaces.append([si, arr, out])
	var off := Vector3(pos.x, pos.y, -zmax + 0.01)   # deepest point 1 cm inside the slab face (z = -0.02)
	var saved_grade := k.grade
	k.grade = 0.35
	for e in surfaces:
		var si: int = e[0]
		var arr: Array = e[1]
		var vs: PackedVector3Array = e[2]
		var mat: Material = mesh.surface_get_material(si)
		var name := String(mesh.surface_get_name(si))
		if mat != null and mat.resource_path != "":
			name = mat.resource_path.get_file().get_basename()
		var key: String = keys.get(name, "grime_stucco")
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var creature := name.begins_with("cr_")
		var n_tri := (idx.size() if idx.size() > 0 else vs.size()) / 3
		for t in n_tri:
			var i0 := idx[t * 3] if idx.size() > 0 else t * 3
			var i1 := idx[t * 3 + 1] if idx.size() > 0 else t * 3 + 1
			var i2 := idx[t * 3 + 2] if idx.size() > 0 else t * 3 + 2
			var p0 := vs[i0] + off
			var p1 := vs[i1] + off
			var p2 := vs[i2] + off
			# Godot front faces are clockwise: the face normal is (p2 - p0) x (p1 - p0); skip faces turned into the slab
			if (p2 - p0).cross(p1 - p0).z > 0.0:
				continue
			var c := []
			for i in [i0, i1, i2]:
				var col := cs[i] if cs.size() > 0 else Color(0.5, 0.5, 0.5, 0.0)
				if creature:
					col.a = 0.35   # flex weight -> a little edge wear
				if key == "grime_stucco":   # pigment on stone: a little faded into the slab's grey
					col = Color(col.r, col.g, col.b).lerp(STONE_LIN, 0.2)
					col.a = 0.5
				c.append(col)
			# tri_n takes CCW input and emits (a, c, b): pass (p0, p2, p1) to keep the source winding
			k.tri_n(key, p0, p2, p1, (nb * ns[i0]).normalized(), (nb * ns[i2]).normalized(), (nb * ns[i1]).normalized(),
				c[0], c[2], c[1])
	k.grade = saved_grade


## A TETE03 needle (grey shaft, red band, cream point) from `base` along `dir`.
static func _needle(k: MeshKit, base: Vector3, dir: Vector3, l := 0.26) -> void:
	k.push_tint(AnimalParts.E(8).lightened(0.15))
	k.rod("steel", base, base + dir * l * 0.7, 0.014, 6, true, 0.011)
	k.pop_tint()
	k.push_tint(AnimalParts.E(12))
	k.rod("steel", base + dir * l * 0.35, base + dir * l * 0.45, 0.0155, 6, true)
	k.pop_tint()
	k.push_tint(AnimalParts.CREAM)
	k.rod("steel", base + dir * l * 0.7, base + dir * l, 0.011, 6, true, 0.001)
	k.pop_tint()
