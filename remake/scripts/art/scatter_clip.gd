extends RefCounted
## Ground-contact art never lands inside a building or a solid object (user request 2026-10-03, art/README.md
## "Ground scatter stays out of buildings").
##
## Art meshes are shared by every placement of a model, so a builder can't know what stands next to a given
## instance: the LIEN chain fence's rubble (3 m round its centre) lay inside house 82 and inside the planet 1
## arrival hall's west wall, for example. Every replacement therefore keeps its ground contact in two children of
## Detail that are clipped per instance when a world loads (`apply`, called by main.gd and art_preview_world.gd):
##   Ground   the sand / dust drifts (`ArchKit.ground`): each triangle whose centre is blocked is dropped;
##   Scatter  loose rubble and debris (`ArchKit.scatter`): meta `scatter_pieces` = one Vector4(x, y, z, r) per
##            piece (Detail space); a piece whose centre is blocked within r is dropped whole (each triangle goes
##            with the nearest piece centre); the dropped indices end up in meta `scatter_dropped`.
## Blocked = inside (or within the margin of) the ground outline of ANOTHER object that is solid at load: its
## mode-2 ground edges (`WorldObj.ground_model`, the faces crossing y = 0, cut at the ground), i.e. its collision
## footprint. Near a segment (walls, fence lines, posts) or enclosed by the object's own segments in at least 3
## of its 4 axis directions (a house with its door gap, the hall with its gate, a pylon pad) counts. An object's
## own drifts and rubble are never clipped by itself. Only instances whose clip changes anything get their own
## mesh (no LODs); all others keep the shared one. The classic look hides Detail, so it is unaffected.

const NAMES := ["Ground", "Scatter"]
## Ground triangles: a centre this close to a blocker's ground line is dropped (m).
const GROUND_MARGIN := 0.05
const _C := Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, -1))


## Clips every Ground / Scatter child of `objects` (WorldObj, e.g. `loader.objects`). Returns
## {instances (clipped), ground_tris, pieces (dropped)}.
static func apply(objects: Array) -> Dictionary:
	var blockers := blockers_of(objects)
	var stats := {"instances": 0, "ground_tris": 0, "pieces": 0}
	for wo in objects:
		if wo.in_store or wo.visual == null:
			continue
		var nodes := []
		for n in wo.visual.find_children("*", "MeshInstance3D", true, false):
			if String(n.name) in NAMES and (n as MeshInstance3D).mesh is ArrayMesh:
				nodes.append(n)
		if nodes.is_empty():
			continue
		var xf := object_xf(wo)
		var changed := false
		for mi: MeshInstance3D in nodes:
			var nxf := xf * _rel_xf(mi, wo.visual)
			var box := nxf * mi.mesh.get_aabb()
			var near := []
			for b in blockers:
				if b.wo != wo and _rect_overlap(b.rect, box, 0.3):
					near.append(b)
			if near.is_empty():
				continue
			var dropped := _clip(mi, nxf, near)
			if dropped > 0:
				changed = true
				stats[("pieces" if mi.name == "Scatter" else "ground_tris")] += dropped
		if changed:
			stats.instances += 1
	return stats


## World transform of an object's art root (as WorldObj.sync places it), valid before the node is in the tree.
static func object_xf(wo) -> Transform3D:
	return Transform3D((_C * wo.m * _C).orthonormalized(), Vector3(wo.pos.x, -wo.pos.y, -wo.pos.z) * Model3D.unit_scale)


## Ground outlines of the objects solid at load: [{wo, segs (PackedVector2Array, pairs, world xz), ux, uz
## (the object's axes in xz), rect (Rect2, world xz)}].
static func blockers_of(objects: Array) -> Array:
	var out := []
	for wo in objects:
		if wo.in_store or not WorldLoader.solid_at_load(wo.id):
			continue
		var g = wo.ground_model()
		if g == null:
			continue
		var xf := object_xf(wo)
		var segs := PackedVector2Array()
		for f: PackedInt32Array in g.faces:
			var n := f.size()
			var pts := PackedVector2Array()
			var ws := []
			for k in n:
				if f[k] >= g.vertices.size():
					ws.clear()
					break
				ws.append(xf * (g.vertices[f[k]] * Model3D.unit_scale))
			if ws.is_empty():
				continue
			var flat := n >= 3
			for k in n:
				if absf((ws[k] as Vector3).y) > 0.03:
					flat = false
			if flat:  # a pad lying on the ground: its outline
				for k in n:
					var a: Vector3 = ws[k]
					var b: Vector3 = ws[(k + 1) % n]
					segs.append_array([Vector2(a.x, a.z), Vector2(b.x, b.z)])
				continue
			for k in (n if n > 2 else 1):
				var a: Vector3 = ws[k]
				var b: Vector3 = ws[(k + 1) % n]
				if a.y * b.y > 0.0:
					continue
				if absf(a.y - b.y) < 1e-6:  # an edge lying on the ground: both ends
					pts.append_array([Vector2(a.x, a.z), Vector2(b.x, b.z)])
					continue
				var p := a.lerp(b, clampf(a.y / (a.y - b.y), 0.0, 1.0))
				pts.append(Vector2(p.x, p.z))
			# the face's cut with the ground: its two farthest crossing points (a corner on the ground gives the
			# same point twice; a door notch gives 4 points, joined over the gap)
			var best := [-1.0, 0, 0]
			for i in pts.size():
				for j in range(i + 1, pts.size()):
					var dd := pts[i].distance_squared_to(pts[j])
					if dd > best[0]:
						best = [dd, i, j]
			if best[0] > 1e-6:
				segs.append_array([pts[best[1]], pts[best[2]]])
		if segs.is_empty():
			continue
		var rect := Rect2(segs[0], Vector2.ZERO)
		for p in segs:
			rect = rect.expand(p)
		var ux := Vector2(xf.basis.x.x, xf.basis.x.z).normalized()
		out.append({"wo": wo, "segs": segs, "ux": ux, "uz": Vector2(-ux.y, ux.x), "rect": rect})
	return out


## Is world point q blocked by one of `blockers` (see the header), `margin` m round their ground lines?
static func blocked(blockers: Array, q: Vector3, margin: float) -> bool:
	var p := Vector2(q.x, q.z)
	for b in blockers:
		if not (b.rect as Rect2).grow(margin).has_point(p):
			continue
		var segs: PackedVector2Array = b.segs
		var hit := [false, false, false, false]
		var dirs := [b.ux, -b.ux, b.uz, -b.uz]
		for i in range(0, segs.size(), 2):
			var a := segs[i]
			var c := segs[i + 1]
			if Geometry2D.get_closest_point_to_segment(p, a, c).distance_to(p) <= margin:
				return true
			for d in 4:
				if not hit[d] and Geometry2D.segment_intersects_segment(p, p + dirs[d] * 1000.0, a, c) != null:
					hit[d] = true
		if int(hit[0]) + int(hit[1]) + int(hit[2]) + int(hit[3]) >= 3:
			return true
	return false


static func _rect_overlap(r: Rect2, box: AABB, grow: float) -> bool:
	return r.grow(grow).intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z), true)


static func _rel_xf(n: Node, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != null and n != root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


## Drops the blocked triangles / pieces of `mi` (world transform `nxf`); gives it its own mesh if any went.
static func _clip(mi: MeshInstance3D, nxf: Transform3D, near: Array) -> int:
	var src: ArrayMesh = mi.mesh
	var scatter := mi.name == "Scatter"
	var pieces = mi.get_meta("scatter_pieces", PackedVector4Array()) if scatter else PackedVector4Array()
	var gone := {}
	if scatter:
		if pieces.is_empty():
			return 0
		for i in pieces.size():
			var v: Vector4 = pieces[i]
			if blocked(near, nxf * Vector3(v.x, v.y, v.z), v.w):
				gone[i] = true
		if gone.is_empty():
			return 0
	var out := ArrayMesh.new()
	var dropped := 0
	for s in src.get_surface_count():
		var arr := src.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(verts.size())
			for i in verts.size():
				idx[i] = i
		var keep := PackedInt32Array()
		for t in range(0, idx.size() - 2, 3):
			var c := (verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0
			var drop := false
			if scatter:
				var best := 0
				var bd := INF
				for i in pieces.size():
					var v: Vector4 = pieces[i]
					var d := c.distance_squared_to(Vector3(v.x, v.y, v.z))
					if d < bd:
						bd = d
						best = i
				drop = gone.has(best)
			else:
				drop = blocked(near, nxf * c, GROUND_MARGIN)
			if drop:
				if not scatter:
					dropped += 1
				continue
			keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
		if keep.is_empty():
			continue
		arr[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(s))
		out.surface_set_name(out.get_surface_count() - 1, src.surface_get_name(s))
	if scatter:
		dropped = gone.size()
		mi.set_meta("scatter_dropped", PackedInt32Array(gone.keys()))  # piece indices this placement lost
	elif dropped == 0:
		return 0
	mi.mesh = out
	return dropped
