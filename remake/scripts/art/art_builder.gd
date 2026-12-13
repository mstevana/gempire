extends RefCounted
## Saves a procedurally built model as a replacement scene res://art/<name>.tscn:
##
##   <NAME> (MeshInstance3D, layers = 0 -> never drawn)   mesh = the original blockout = collision hull
##     Detail (MeshInstance3D)                           the realistic model, one surface per material
##     ...optional extra children (lights, animated parts)
##
## The root keeps the blockout mesh so the world loader builds exactly the original collision, while the
## visible geometry is entirely in the children. Meshes are saved to res://art/meshes/ and shared.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Mats := preload("res://scripts/art/materials.gd")

const MESH_DIR := "res://art/meshes/"


static func save_model(model_name: String, kit: MeshKit, opts := {}) -> Node3D:
	var lower := model_name.to_lower()
	DirAccess.make_dir_recursive_absolute(MESH_DIR)
	var root := MeshInstance3D.new()
	root.name = model_name.to_upper()
	var hull: ArrayMesh = Model3D.load_model(model_name.to_upper() + ".3D").build_mesh()
	_save_res(hull, MESH_DIR + lower + "_hull.res")
	root.mesh = hull
	root.layers = 0
	root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.set_meta("art_replacement", true)
	# how the engine should treat a morph (op 28) on this model: "blockout" = swap back to the original
	# blockout while morphing (doors, sliding walls), "static" = ignore the morph visually (foliage sway)
	root.set_meta("morph_mode", opts.get("morph_mode", "blockout"))
	for key in opts.get("metas", {}):
		root.set_meta(key, opts.metas[key])

	var detail := MeshInstance3D.new()
	detail.name = "Detail"
	var mesh := kit.commit(Mats.all(), opts.get("lods", true))
	_save_res(mesh, MESH_DIR + lower + ".res")
	detail.mesh = mesh
	if opts.has("visibility_end"):
		detail.visibility_range_end = opts.visibility_end
		detail.visibility_range_end_margin = 4.0
		detail.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if opts.get("no_shadow", false):
		detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(detail)
	detail.owner = root
	for extra in opts.get("detail_extras", []):
		detail.add_child(extra)
		_own(extra, root)
	if opts.has("script"):
		root.set_script(load(opts.script))

	for extra in opts.get("extras", []):
		root.add_child(extra)
		_own(extra, root)

	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err != OK:
		push_error("art_builder: pack failed for %s" % model_name)
	err = ResourceSaver.save(ps, "res://art/%s.tscn" % lower)
	if err != OK:
		push_error("art_builder: save failed for %s" % model_name)
	var aabb := mesh.get_aabb()
	var bb := Model3D.load_model(model_name.to_upper() + ".3D").aabb()
	print("  %-10s tris=%-6d surfaces=%d  art aabb=%s  blockout aabb=%s" % [model_name, _tris(mesh), mesh.get_surface_count(), _fmt(aabb), _fmt(bb)])
	root.free()
	return null


static func _own(n: Node, owner_: Node) -> void:
	n.owner = owner_
	for c in n.get_children():
		_own(c, owner_)


static func save_mesh(mesh: Mesh, file: String) -> Mesh:
	_save_res(mesh, MESH_DIR + file)
	return mesh


static func _save_res(r: Resource, path: String) -> void:
	var err := ResourceSaver.save(r, path, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("art_builder: cannot save %s" % path)
	r.take_over_path(path)


static func _tris(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		n += idx.size() / 3 if idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


static func _fmt(b: AABB) -> String:
	return "(%.2f,%.2f,%.2f)-(%.2f,%.2f,%.2f)" % [b.position.x, b.position.y, b.position.z, b.end.x, b.end.y, b.end.z]
