extends Node
## AGE art pass, group 1 (models 4X4 .. CEL06): build runner and saver. Writes the replacement scenes to AGE's own
## art folder (GameDefinition `art_dir` = res://games/age/art/; 20 AGE models reuse GE names with other geometry,
## so nothing here ever writes into GE's res://art/). Run with the AGE game selected:
##
##   ./godot_bg.sh --headless --path . --quit-after 6000 res://scripts/art/age/age_g1_build.tscn -- --game=age [--models=BAR,CASINO]
##
## Builders: scripts/art/age/models_age_g1*.gd, `const MODELS := {"NAME": "method"}`, `static func method(k: MeshKit,
## rng) -> Dictionary` like GE's (see art/README.md "Adding a model"). Options of the returned dictionary:
##   polygon model (root = the original AGE model = collision hull, script age_g1_art.gd: F2 shows the original):
##     visibility_end, no_shadow, lods (default true), fine (MeshKit: small parts, Detail/Fine, no shadow, short
##     range), fine_end (m, default 60), extras (nodes under the root, meta "art_part"), detail_extras (under Detail)
##   sprite model (root = age_g1_being.gd, a SpriteBillboard: F2 shows the original frames):
##     sprite = true, parts = [{name, kit, pivot (model space), parent ("" = Detail), role?, no_shadow?}],
##     idle_style (0 standing, 1 floating, 2 rooted), visibility_end
## Materials come from the shared library (`materials.gd`, art/materials/*.tres: loaded, never rebuilt here).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Mats := preload("res://scripts/art/materials.gd")

const ART_DIR := "res://games/age/art/"
const MESH_DIR := "res://games/age/art/meshes/"
const ROOT_SCRIPT := "res://scripts/art/age/age_g1_art.gd"
const BEING_SCRIPT := "res://scripts/art/age/age_g1_being.gd"

const SOURCES := [
	"res://scripts/art/age/models_age_g1_build.gd",
	"res://scripts/art/age/models_age_g1_items.gd",
	"res://scripts/art/age/models_age_g1_beings.gd",
]


static func catalog() -> Dictionary:
	var out := {}
	for path in SOURCES:
		if not ResourceLoader.exists(path):
			continue
		var s: GDScript = load(path)
		var models: Dictionary = s.get_script_constant_map().get("MODELS", {})
		for n in models:
			out[n] = [s, models[n]]
	return out


func _ready() -> void:
	if Game.def == null or Game.def.id != "age":
		Game.select("age")
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--models="):
			only = a.substr(9).to_upper().split(",", false)
	var t0 := Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(MESH_DIR)
	var cat := catalog()
	var names := cat.keys()
	names.sort()
	var built := 0
	for n in names:
		if not only.is_empty() and n not in only:
			continue
		var entry: Array = cat[n]
		var kit := MeshKit.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(n)
		rng.set_meta("model", n)
		seed(hash(n))
		var opts = entry[0].call(entry[1], kit, rng)
		save_model(n, kit, opts if opts is Dictionary else {})
		built += 1
	print("age art g1: built %d model(s) in %d ms" % [built, Time.get_ticks_msec() - t0])
	get_tree().quit()


# ------------------------------------------------------------------ saving

static func save_mesh(mesh: Mesh, file: String) -> Mesh:
	var path := MESH_DIR + file
	var err := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("age art: cannot save %s" % path)
	mesh.take_over_path(path)
	return mesh


## A child MeshInstance3D for a secondary kit (Fine detail, extra parts): drawn up to `vis_end`, no shadow.
static func mesh_node(k: MeshKit, file: String, node_name: String, vis_end := 60.0, shadow := false, lods := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = save_mesh(k.commit(Mats.all(), lods), file)
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = 5.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A MeshKit for one moving part of a sprite remake: draw in model space; the saver puts the node at `pivot`.
static func part_kit(pivot: Vector3, src: MeshKit = null) -> MeshKit:
	var k := MeshKit.new()
	if src:
		k.key_map = src.key_map
		k.grade = src.grade
	k.push(Transform3D(Basis.IDENTITY, -pivot))
	return k


static func model_file(model_name: String) -> String:
	for ext in [".3D", ".3DB"]:
		if FileAccess.file_exists(Model3D.model_dir() + model_name + ext):
			return model_name + ext
	return model_name + ".3D"


static func save_model(model_name: String, kit: MeshKit, opts := {}) -> void:
	var lower := model_name.to_lower()
	var m := Model3D.load_model(model_file(model_name))
	if opts.get("sprite", false) or (m and m.is_sprite()):
		_save_sprite(model_name, kit, opts)
		return
	var root := MeshInstance3D.new()
	root.name = model_name.to_upper()
	var hull: ArrayMesh = m.build_mesh()
	save_mesh(hull, lower + "_hull.res")
	root.mesh = hull
	root.layers = 0
	root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.set_meta("art_replacement", true)
	root.set_meta("age_art", "g1")
	root.set_meta("morph_mode", opts.get("morph_mode", "blockout"))
	root.set_script(load(ROOT_SCRIPT))
	var detail := MeshInstance3D.new()
	detail.name = "Detail"
	var mesh := kit.commit(Mats.all(), opts.get("lods", true))
	save_mesh(mesh, lower + ".res")
	detail.mesh = mesh
	var vis_end: float = opts.get("visibility_end", 250.0)
	detail.visibility_range_end = vis_end
	detail.visibility_range_end_margin = 6.0
	detail.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if opts.get("no_shadow", false):
		detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(detail)
	detail.owner = root
	var fine_tris := 0
	if opts.has("fine"):
		var fk: MeshKit = opts.fine
		fine_tris = fk.triangle_count()
		var fn := mesh_node(fk, lower + "_fine.res", "Fine", float(opts.get("fine_end", 60.0)))
		detail.add_child(fn)
		fn.owner = root
	for extra in opts.get("detail_extras", []):
		detail.add_child(extra)
		_own(extra, root)
	for extra in opts.get("extras", []):
		extra.set_meta("art_part", true)
		root.add_child(extra)
		_own(extra, root)
	_pack(root, lower)
	print("  %-9s tris=%-6d fine=%-5d surfaces=%d  art aabb=%s  original aabb=%s" % [model_name, _tris(mesh), fine_tris,
		mesh.get_surface_count(), _fmt(mesh.get_aabb()), _fmt(m.aabb())])
	root.free()


static func _save_sprite(model_name: String, kit: MeshKit, opts: Dictionary) -> void:
	var lower := model_name.to_lower()
	var root: Node3D = load(BEING_SCRIPT).new()
	root.name = model_name.to_upper()
	root.set_meta("art_replacement", true)
	root.set_meta("age_art", "g1")
	root.set("idle_style", int(opts.get("idle_style", 0)))
	var detail := Node3D.new()
	detail.name = "Detail"
	root.add_child(detail)
	detail.owner = root
	var tris := 0
	var nodes := {"": detail}
	var pivots := {"": Vector3.ZERO}
	var vis_end: float = opts.get("visibility_end", 160.0)
	# the main kit (static body parts that never move on their own) = the "Body" holder's child "Base"
	var all_parts: Array = opts.get("parts", []).duplicate()
	if kit.triangle_count() > 0:
		all_parts.push_front({"name": "Base", "kit": kit, "pivot": Vector3.ZERO, "parent": ""})
	for p: Dictionary in all_parts:
		var pk: MeshKit = p.kit
		tris += pk.triangle_count()
		var mi := mesh_node(pk, "%s_%s.res" % [lower, String(p.name).to_lower()], String(p.name), vis_end,
			not p.get("no_shadow", false), p.get("lods", true))
		mi.visibility_range_end_margin = 8.0
		if p.has("role"):
			mi.set_meta("role", p.role)
		var parent_name: String = p.get("parent", "")
		var parent: Node3D = nodes.get(parent_name, detail)
		var ppiv: Vector3 = pivots.get(parent_name, Vector3.ZERO)
		mi.position = (p.pivot as Vector3) - ppiv
		parent.add_child(mi)
		mi.owner = root
		nodes[String(p.name)] = mi
		pivots[String(p.name)] = p.pivot
	for extra in opts.get("detail_extras", []):
		detail.add_child(extra)
		_own(extra, root)
	# the billboard's Frame sprite is made at instantiation (art_model setter) and never saved
	root.set("art_model", model_name.to_upper())
	var frame := root.get_node_or_null("Frame")
	if frame:
		frame.owner = null
	_pack(root, lower)
	var aabb := _tree_aabb(detail, Transform3D.IDENTITY)
	print("  %-9s tris=%-6d parts=%d  art aabb=%s (sprite model)" % [model_name, tris, all_parts.size(), _fmt(aabb)])
	root.free()


static func _tree_aabb(n: Node3D, xf: Transform3D) -> AABB:
	var box := AABB()
	var first := true
	for c in n.get_children():
		if not c is Node3D:
			continue
		var cx: Transform3D = xf * (c as Node3D).transform
		if c is MeshInstance3D and (c as MeshInstance3D).mesh:
			var b: AABB = cx * (c as MeshInstance3D).mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
		var sub := _tree_aabb(c, cx)
		if sub.size != Vector3.ZERO:
			box = sub if first else box.merge(sub)
			first = false
	return box


static func _pack(root: Node, lower: String) -> void:
	var ps := PackedScene.new()
	if ps.pack(root) != OK:
		push_error("age art: pack failed for %s" % lower)
	if ResourceSaver.save(ps, ART_DIR + "%s.tscn" % lower) != OK:
		push_error("age art: save failed for %s" % lower)


static func _own(n: Node, owner_: Node) -> void:
	n.owner = owner_
	for c in n.get_children():
		_own(c, owner_)


static func _tris(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		n += idx.size() / 3 if idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


static func _fmt(b: AABB) -> String:
	return "(%.2f,%.2f,%.2f)-(%.2f,%.2f,%.2f)" % [b.position.x, b.position.y, b.position.z, b.end.x, b.end.y, b.end.z]
