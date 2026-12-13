extends RefCounted
## AGE art pass, group 2 (models CELULE .. FOURBE2): saving the replacement scenes into AGE's own art folder
## (GameDefinition `art_dir` = res://games/age/art/; 20 AGE models reuse GE names with other geometry, so nothing
## here writes into GE's res://art/). Same contract as GE's `art_builder.gd` (art/README.md "Replacement
## contract"), with AGE's look switch:
##
##   polygon model   <NAME> (MeshInstance3D, age_g2_art.gd)   mesh = the original AGE model (v5 palette mesh) =
##                     Detail (MeshInstance3D)                  collision hull; F2 draws it in the level palette
##                       Fine / Ground / ... (detail_extras)
##                     ...extras (meta "art_part")              lights, moving parts (hidden in the classic look)
##   sprite model    <NAME> (Node3D, age_g2_sprite.gd = a SpriteBillboard: F2 = the original frames)
##                     Detail (Node3D)                          the 3D remake (a skinned creature or static parts)
##
## Materials: the shared library (`materials.gd`, art/materials/*.tres, loaded and never rebuilt here) plus the
## creature materials of GE's animal rig (art/animals/materials/cr_*.tres) for organic skins.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Mats := preload("res://scripts/art/materials.gd")

const ART_DIR := "res://games/age/art/"
const MESH_DIR := "res://games/age/art/meshes/"
const ROOT_SCRIPT := "res://scripts/art/age/age_g2_art.gd"
const SPRITE_SCRIPT := "res://scripts/art/age/age_g2_sprite.gd"
const CR_KEYS := ["cr_skin", "cr_chitin", "cr_scales", "cr_fur", "cr_membrane", "cr_horn", "cr_eye", "cr_glow", "cr_mouth"]

static var _mats := {}


static func materials() -> Dictionary:
	if _mats.is_empty():
		_mats = Mats.all()
		for k in CR_KEYS:
			var p := "res://art/animals/materials/%s.tres" % k
			if ResourceLoader.exists(p):
				_mats[k] = load(p)
	return _mats


static func save_res(r: Resource, file: String) -> void:
	DirAccess.make_dir_recursive_absolute(MESH_DIR)
	var path := MESH_DIR + file
	var err := ResourceSaver.save(r, path, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("age_g2_save: cannot save %s" % path)
	r.take_over_path(path)


## A child mesh (Fine detail, Ground drifts, glows...) committed from a kit and saved as <model>_<suffix>.res.
static func child_mesh(k: MeshKit, model: String, suffix: String, vis_end := 60.0, shadow := false, lods := true) -> MeshInstance3D:
	var mesh := k.commit(materials(), lods)
	save_res(mesh, "%s_%s.res" % [model.to_lower(), suffix])
	var mi := MeshInstance3D.new()
	mi.name = suffix.capitalize().replace(" ", "")
	mi.mesh = mesh
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = 5.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Polygon model: the root keeps the original model (collision hull, F2's look), the art is in Detail.
## opts: visibility_end, no_shadow, lods (default true), fine (MeshKit -> Detail/Fine, no shadow), fine_end (m),
## detail_extras (nodes under Detail), extras (nodes under the root, meta "art_part" added), script (root script
## path, default age_g2_art.gd), metas.
static func save_model(model_name: String, kit: MeshKit, opts := {}) -> void:
	var lower := model_name.to_lower()
	DirAccess.make_dir_recursive_absolute(MESH_DIR)
	var m := Model3D.load_model(model_name.to_upper() + ".3D")
	var root := MeshInstance3D.new()
	root.name = model_name.to_upper()
	var hull: ArrayMesh = m.build_mesh()
	save_res(hull, lower + "_hull.res")
	root.mesh = hull
	root.layers = 0
	root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.set_meta("art_replacement", true)
	root.set_meta("morph_mode", opts.get("morph_mode", "blockout"))
	for key in opts.get("metas", {}):
		root.set_meta(key, opts.metas[key])
	var detail := MeshInstance3D.new()
	detail.name = "Detail"
	var mesh := kit.commit(materials(), opts.get("lods", true))
	save_res(mesh, lower + ".res")
	detail.mesh = mesh
	if opts.has("visibility_end"):
		detail.visibility_range_end = opts.visibility_end
		detail.visibility_range_end_margin = 4.0
		detail.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if opts.get("no_shadow", false):
		detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(detail)
	detail.owner = root
	var fine_tris := 0
	if opts.has("fine") and opts.fine != null:
		var f: MeshKit = opts.fine
		fine_tris = f.triangle_count()
		if fine_tris > 0:
			var fm := child_mesh(f, lower, "fine", float(opts.get("fine_end", 60.0)))
			fm.name = "Fine"
			detail.add_child(fm)
			fm.owner = root
	for extra in opts.get("detail_extras", []):
		detail.add_child(extra)
		_own(extra, root)
	root.set_script(load(opts.get("script", ROOT_SCRIPT)))
	for extra in opts.get("extras", []):
		extra.set_meta("art_part", true)
		root.add_child(extra)
		_own(extra, root)
	_pack(root, lower)
	print("  %-9s tris=%-6d (+fine %d) surfaces=%d art aabb=%s blockout aabb=%s" % [model_name, _tris(mesh), fine_tris,
		mesh.get_surface_count(), _fmt(mesh.get_aabb()), _fmt(m.aabb())])
	root.free()


## Sprite model: a SpriteBillboard root (F2 = the original frames) with the remake under Detail.
## `detail`: the Detail node (built by the caller: a skinned creature or plain meshes). opts: rig (animation kind,
## see age_g2_sprite.gd), idle_style, metas.
static func save_sprite(model_name: String, detail: Node3D, opts := {}) -> void:
	var lower := model_name.to_lower()
	var root := Node3D.new()
	root.name = model_name.to_upper()
	root.set_script(load(SPRITE_SCRIPT))
	root.set("art_model", model_name.to_upper())
	root.set("rig", String(opts.get("rig", "static")))
	root.set("idle_style", int(opts.get("idle_style", 0)))
	root.set("ground_lock", bool(opts.get("ground_lock", false)))
	root.set_meta("art_replacement", true)
	root.set_meta("morph_mode", "static")
	for key in opts.get("metas", {}):
		root.set_meta(key, opts.metas[key])
	detail.name = "Detail"
	root.add_child(detail)
	_own(detail, root)
	_pack(root, lower)
	var tris := 0
	var surf := 0
	for mi in _meshes(detail):
		tris += _tris(mi.mesh)
		surf += mi.mesh.get_surface_count()
	print("  %-9s sprite remake: tris=%d surfaces=%d rig=%s" % [model_name, tris, surf, opts.get("rig", "static")])
	root.free()


static func _meshes(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes(c))
	return out


static func _pack(root: Node, lower: String) -> void:
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err != OK:
		push_error("age_g2_save: pack failed for %s" % lower)
	err = ResourceSaver.save(ps, ART_DIR + "%s.tscn" % lower)
	if err != OK:
		push_error("age_g2_save: save failed for %s" % lower)


static func _own(n: Node, owner_: Node) -> void:
	n.owner = owner_
	for c in n.get_children():
		_own(c, owner_)


static func _tris(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		n += idx.size() / 3 if idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


static func _fmt(b: AABB) -> String:
	return "(%.2f,%.2f,%.2f)-(%.2f,%.2f,%.2f)" % [b.position.x, b.position.y, b.position.z, b.end.x, b.end.y, b.end.z]


# ------------------------------------------------------------------ skinned creatures

## A rigid-skinned creature: one kit per bone (geometry in model space, rest pose), merged into ONE mesh (one
## surface per material) whose vertices follow their bone. bones = [{name, parent (index or -1), at (model-space
## rest position of the joint), kit}], built facing -Z. Returns Detail (Node3D) > Skeleton3D "Skel" > "Body".
static func skinned(model: String, bones: Array, shadow := true) -> Node3D:
	var skel := Skeleton3D.new()
	skel.name = "Skel"
	for i in bones.size():
		var b: Dictionary = bones[i]
		skel.add_bone(String(b.name))
	for i in bones.size():
		var b: Dictionary = bones[i]
		var par := int(b.get("parent", -1))
		var at: Vector3 = b.at
		var par_at: Vector3 = bones[par].at if par >= 0 else Vector3.ZERO
		if par >= 0:
			skel.set_bone_parent(i, par)
		skel.set_bone_rest(i, Transform3D(Basis.IDENTITY, at - par_at))
	skel.reset_bone_poses()
	# merge per material key
	var acc := {}   # key -> {v, n, c, uv, cu, bo, we, idx, custom}
	for i in bones.size():
		var k: MeshKit = bones[i].kit
		for key in k._st.keys():
			var st: SurfaceTool = k._st[key]
			st.index()
			var arr := st.commit_to_arrays()
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if verts.is_empty():
				continue
			if not acc.has(key):
				acc[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(),
					"uv": PackedVector2Array(), "cu": PackedFloat32Array(), "bo": PackedInt32Array(),
					"we": PackedFloat32Array(), "idx": PackedInt32Array(), "custom": arr[Mesh.ARRAY_CUSTOM0] != null}
			var a: Dictionary = acc[key]
			var base := (a.v as PackedVector3Array).size()
			a.v.append_array(verts)
			a.n.append_array(arr[Mesh.ARRAY_NORMAL])
			var cols = arr[Mesh.ARRAY_COLOR]
			if cols == null:
				cols = PackedColorArray()
				cols.resize(verts.size())
			a.c.append_array(cols)
			var uvs = arr[Mesh.ARRAY_TEX_UV]
			if uvs == null:
				uvs = PackedVector2Array()
				uvs.resize(verts.size())
			a.uv.append_array(uvs)
			if a.custom:
				var cu = arr[Mesh.ARRAY_CUSTOM0]
				if cu == null:
					cu = PackedFloat32Array()
					cu.resize(verts.size() * 4)
				a.cu.append_array(cu)
			for _j in verts.size():
				a.bo.append_array([i, 0, 0, 0])
				a.we.append_array([1.0, 0.0, 0.0, 0.0])
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for j in idx.size():
				a.idx.append(idx[j] + base)
	var mesh := ArrayMesh.new()
	var keys := acc.keys()
	keys.sort()
	var mats := materials()
	for key in keys:
		var a: Dictionary = acc[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = a.v
		arrays[Mesh.ARRAY_NORMAL] = a.n
		arrays[Mesh.ARRAY_COLOR] = a.c
		arrays[Mesh.ARRAY_TEX_UV] = a.uv
		arrays[Mesh.ARRAY_BONES] = a.bo
		arrays[Mesh.ARRAY_WEIGHTS] = a.we
		arrays[Mesh.ARRAY_INDEX] = a.idx
		var flags := 0
		if a.custom:
			arrays[Mesh.ARRAY_CUSTOM0] = a.cu
			flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		var si := mesh.get_surface_count() - 1
		mesh.surface_set_material(si, mats.get(key))
		mesh.surface_set_name(si, key)
	save_res(mesh, model.to_lower() + ".res")
	var skin := skel.create_skin_from_rest_transforms()
	save_res(skin, model.to_lower() + "_skin.res")
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = mesh
	body.skin = skin
	body.skeleton = NodePath("..")
	if not shadow:
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var detail := Node3D.new()
	detail.name = "Detail"
	detail.add_child(skel)
	skel.add_child(body)
	return detail
