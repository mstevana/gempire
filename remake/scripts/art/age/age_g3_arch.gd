extends RefCounted
## AGE art group 3: architecture helpers. The buildings keep the original's shape exactly by turning every
## original polygon into a thick weathered slab (`faces()`), then dress each face by its kind: walls get trims,
## grime rising from the ground, streaks under the top edge, patches, spray marks, lamps; roofs get a roof kit;
## the original's 2-point faces become steel struts. Builders add the model-specific parts (doors, windows,
## interiors) on top. Wall space = ArchKit's (X along the wall, Y up, +Z out of it).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const K := preload("res://scripts/art/age/age_g3_kit.gd")

const U := 1.0 / 16.0


## The original model's vertices in remake metres (x, -y, -z) / 16 and its faces / colours.
static func model(name: String) -> Dictionary:
	var m := Model3D.load_model(name + ".3D")
	var vs := PackedVector3Array()
	for v in m.vertices:
		vs.append(v * Model3D.unit_scale)   # Model3D.vertices are already in remake axes
	var c := Vector3.ZERO
	for v in vs:
		c += v
	c /= maxf(vs.size(), 1)
	return {"v": vs, "f": m.faces, "c": m.face_colors, "centre": c, "aabb": m.aabb()}


static func face_points(md: Dictionary, fi: int) -> Array:
	var out := []
	var seen := {}
	for i in md.f[fi]:
		if seen.has(i):
			continue
		seen[i] = true
		out.append(md.v[i])
	return out


static func normal_of(pts: Array) -> Vector3:
	var n := Vector3.ZERO
	for i in pts.size():
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % pts.size()]
		n += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
	return n.normalized()


## Wall-space frame of a face: origin at its centroid, X horizontal in the face, Y up the face, Z = out.
static func frame(pts: Array, out: Vector3) -> Transform3D:
	var c := Vector3.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	var x := Vector3.UP.cross(out)
	if x.length() < 0.2:
		x = Vector3.RIGHT if absf(out.x) < 0.9 else Vector3.BACK
	x = (x - out * x.dot(out)).normalized()
	var y := out.cross(x)
	if y.y < -0.01:
		x = -x
		y = -y
	return Transform3D(Basis(x, y, out), c)


## 2D bounds (x0, y0, x1, y1) of the face in its frame.
static func bounds(pts: Array, xf: Transform3D) -> Rect2:
	var inv := xf.affine_inverse()
	var r := Rect2()
	var first := true
	for p in pts:
		var q: Vector3 = inv * p
		if first:
			r = Rect2(q.x, q.y, 0, 0)
			first = false
		else:
			r = r.expand(Vector2(q.x, q.y))
	return r


## Every polygon face of the original as a slab (thickness t, inwards); 2-point faces as struts.
## spec: {"col": {colour index: [key, Color]}, "t": thickness, "out": {face: Vector3} (outward overrides),
## "skip": [faces], "dress": bool, "trim": Color, "fine": MeshKit (small parts), "ground_y": 0.05}
## Returns per face {pts, out, xf, rect, kind ("wall" | "roof" | "under" | "line"), area}.
static func faces(k: MeshKit, md: Dictionary, rng: RandomNumberGenerator, spec: Dictionary) -> Array:
	var info := []
	var t: float = spec.get("t", 0.15)
	var cols: Dictionary = spec.get("col", {})
	var skip: Array = spec.get("skip", [])
	var outs: Dictionary = spec.get("out", {})
	for fi in md.f.size():
		if fi in skip:
			info.append({})
			continue
		var ci: int = md.c[fi]
		var ent: Array = cols.get(ci, cols.get(-1, ["grime_concrete", K.ac(ci)]))
		var key: String = ent[0]
		var col: Color = ent[1]
		var pts := face_points(md, fi)
		if pts.size() == 2:
			k.push_tint(col)
			k.rod(key if key in ["steel", "grime_steel", "rust"] else "grime_steel", pts[0], pts[1], float(spec.get("strut", 0.04)), 6)
			k.pop_tint()
			info.append({"pts": pts, "kind": "line"})
			continue
		if pts.size() < 3:
			info.append({})
			continue
		var n := normal_of(pts)
		var c := Vector3.ZERO
		for p in pts:
			c += p
		c /= pts.size()
		var out: Vector3 = outs.get(fi, n if n.dot(c - md.centre) >= 0.0 else -n)
		if out.dot(n) < 0.0:
			n = -n
			pts.reverse()
		# slab: the face, a back face t inwards and the rim
		var tt: float = spec.get("t_face", {}).get(fi, t)
		k.push_tint(col)
		K.slab(k, key, pts, tt)
		k.pop_tint()
		var xf := frame(pts, out)
		var rect := bounds(pts, xf)
		var kind := "wall"
		if out.y > 0.6:
			kind = "roof"
		elif out.y < -0.6:
			kind = "under"
		var area := 0.0
		for i in range(1, pts.size() - 1):
			area += ((pts[i] - pts[0]).cross(pts[i + 1] - pts[0])).length() * 0.5
		info.append({"pts": pts, "out": out, "xf": xf, "rect": rect, "kind": kind, "area": area, "col": col, "key": key})
		if spec.get("trim", null) != null and area > 1.0:
			_trims(k, pts, out, spec.trim, float(spec.get("trim_w", 0.09)))
		if spec.get("dress", true):
			_dress(k, spec.get("fine", k), rng, info[fi], spec)
	return info


## Edge trims (coping / steel angle) along every edge of a face.
static func _trims(k: MeshKit, pts: Array, out: Vector3, col: Color, w: float) -> void:
	k.push_tint(col)
	for i in pts.size():
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % pts.size()]
		if a.distance_to(b) < 0.3:
			continue
		k.beam("grime_steel", a + out * w * 0.3, b + out * w * 0.3, w, w * 0.6, 0.01, out)
	k.pop_tint()


## Weathering and fittings on one face, in its wall frame.
static func _dress(k: MeshKit, f: MeshKit, rng: RandomNumberGenerator, fd: Dictionary, spec: Dictionary) -> void:
	var r: Rect2 = fd.rect
	var col: Color = fd.col
	var key: String = fd.key
	if fd.area < 0.6:
		return
	var xf: Transform3D = fd.xf
	if f != k:
		f.push(xf)
	var w := r.size.x
	var h := r.size.y
	var x0 := r.position.x + w * 0.12
	var x1 := r.end.x - w * 0.12
	k.push(xf)
	if fd.kind == "wall":
		var on_ground := false
		for p in fd.pts:
			if (p as Vector3).y < 0.1:
				on_ground = true
		if on_ground:
			ArchKit.base_stain(k, rng, key, col, ArchKit.DIRT, r.position.x + w * 0.05, r.end.x - w * 0.05, minf(h * 0.3, 1.1), 0.004)
		ArchKit.streaks(k, rng, key, col, ArchKit.RUST if rng.randf() < 0.5 else ArchKit.WATER, x0, x1, r.end.y - h * 0.08, minf(h * 0.6, 2.2), maxi(1, int(w / 1.4)), 0.008)
		if fd.area > 4.0:
			for i in rng.randi_range(1, 2):
				var pw := rng.randf_range(0.5, 1.1)
				ArchKit.patch(k, rng, rng.randf_range(x0 + pw * 0.5, maxf(x0 + pw * 0.5, x1 - pw * 0.5)), rng.randf_range(r.position.y + h * 0.25, r.position.y + h * 0.6), pw, pw * rng.randf_range(0.5, 0.9), 0.0, col.darkened(rng.randf_range(0.1, 0.3)).lerp(Color(0.45, 0.42, 0.38), 0.3))
			if on_ground and rng.randf() < 0.7 and spec.get("graffiti", true):
				ArchKit.graffiti(k, rng, rng.randf_range(x0 + 0.6, maxf(x0 + 0.6, x1 - 0.6)), r.position.y + minf(1.2, h * 0.35), minf(1.4, w * 0.4), minf(0.8, h * 0.25), 0.012, rng.randi_range(1, 2))
		PropKit.scratches(f, rng, (x0 + x1) * 0.5, r.position.y + h * 0.5, (x1 - x0), h * 0.6, int(clampf(fd.area, 2, 8)), 0.006)
	elif fd.kind == "roof":
		for i in int(clampf(fd.area / 6.0, 1, 4)):
			PropKit.blotch(k, "matte", rng.randf_range(x0, x1), rng.randf_range(r.position.y + h * 0.15, r.end.y - h * 0.15), rng.randf_range(0.3, 0.8), rng, K.GRIME.lerp(col, 0.4), 0.004)
	k.pop()
	if f != k:
		f.pop()
