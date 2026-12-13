extends Node
## AGE art pass, group 3 (models FUSION .. PIEUVRE2): build runner and saver. Writes the replacement scenes to
## AGE's own art folder (GameDefinition `art_dir` = res://games/age/art/; never GE's res://art/). Run with:
##
##   ./godot_bg.sh --headless --path . --quit-after 6000 res://scripts/art/age/age_g3_build.tscn -- --game=age [--models=GARNIS,MINE]
##
## Builders: scripts/art/age/models_age_g3_*.gd, `const MODELS := {"NAME": "method"}`,
## `static func method(k: MeshKit, rng) -> Dictionary` (GE's convention, art/README.md "Adding a model").
## Options of the returned dictionary:
##   every model: visibility_end (m), no_shadow, lods (default true), fine (a MeshKit: small parts in Detail/Fine,
##     no shadow, short range fine_end), extras (nodes under the root, shown in the remake look only),
##     detail_extras (nodes under Detail), metas (root metas), parts (moving parts, below)
##   parts = [{name, kit (built in model space), pivot (model space), parent ("" = Detail), role, phase,
##     no_shadow, morph: {rot, move, scale, span}}]: each becomes a MeshInstance3D at its pivot
##   polygon model: root = MeshInstance3D with the original AGE mesh (collision hull, F2's original look)
##   sprite model (no geometry): root = a SpriteBillboard (age_g3_sprite.gd, slots filled from `art_model` at
##     load): F2 shows the original frames; one-point models (MERDOS): root = Node3D (age_g3_art.gd)
##   being = "humanoid" | "biker" | "jelly" | "spider" | "caged": creature / Being animation (age_g3_art.gd)
##   hidden = true: the original draws nothing (transparent sprite / null point): no remake geometry either
## Root script: scripts/art/age/age_g3_art.gd (look switch, door-art morphs, creature animation).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Mats := preload("res://scripts/art/materials.gd")

const ART_DIR := "res://games/age/art/"
const MESH_DIR := "res://games/age/art/meshes/"
const ROOT_SCRIPT := "res://scripts/art/age/age_g3_art.gd"
const SPRITE_SCRIPT := "res://scripts/art/age/age_g3_sprite.gd"   # sprite models: the root stays a SpriteBillboard

const SOURCES := [
	"res://scripts/art/age/models_age_g3_build.gd",
	"res://scripts/art/age/models_age_g3_items.gd",
	"res://scripts/art/age/models_age_g3_flora.gd",
	"res://scripts/art/age/models_age_g3_beings.gd",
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
	print("age art g3: built %d model(s) in %d ms" % [built, Time.get_ticks_msec() - t0])
	get_tree().quit()


# ------------------------------------------------------------------ helpers for builders

## A MeshKit for a part: draw in model space; the saver puts the node at `pivot`.
static func part_kit(pivot: Vector3, src: MeshKit = null) -> MeshKit:
	var k := MeshKit.new()
	if src:
		k.key_map = src.key_map
		k.grade = src.grade
	k.push(Transform3D(Basis.IDENTITY, -pivot))
	return k


# ------------------------------------------------------------------ saving

static func save_mesh(mesh: Mesh, file: String) -> Mesh:
	var path := MESH_DIR + file
	if ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("age art g3: cannot save %s" % path)
	mesh.take_over_path(path)
	return mesh


static func mesh_node(k: MeshKit, file: String, node_name: String, vis_end: float, shadow: bool, lods := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = save_mesh(k.commit(Mats.all(), lods), file)
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = 6.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func save_model(model_name: String, kit: MeshKit, opts := {}) -> void:
	var lower := model_name.to_lower()
	var m := Model3D.load_model(model_name + ".3D")
	var sprite := m != null and m.is_sprite()
	var root: Node3D
	if sprite:
		root = load(SPRITE_SCRIPT).new()
		root.set_meta("sprite", true)
	elif m == null or m.vertices.size() <= 1:   # one-point "null" models: nothing to collide
		root = Node3D.new()
	else:
		var mi := MeshInstance3D.new()
		var hull: ArrayMesh = m.build_mesh()
		save_mesh(hull, lower + "_hull.res")
		mi.mesh = hull
		mi.layers = 0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root = mi
	root.name = model_name.to_upper()
	root.set_meta("art_replacement", true)
	root.set_meta("age_art", "g3")
	root.set_meta("model", model_name.to_upper())
	root.set_meta("morph_mode", opts.get("morph_mode", "blockout"))
	for key in opts.get("metas", {}):
		root.set_meta(key, opts.metas[key])
	if opts.has("being"):
		root.set_meta("being", String(opts.being))
	if opts.get("hidden", false):
		root.set_meta("hidden_marker", true)
	if not sprite:
		root.set_script(load(ROOT_SCRIPT))
	var vis_end: float = opts.get("visibility_end", 250.0)
	var tris := 0
	var detail: Node3D
	if kit.triangle_count() > 0:
		var dm := mesh_node(kit, lower + ".res", "Detail", vis_end, not opts.get("no_shadow", false), opts.get("lods", true))
		tris += kit.triangle_count()
		detail = dm
	else:
		detail = Node3D.new()
		detail.name = "Detail"
	root.add_child(detail)
	detail.owner = root
	if opts.has("fine"):
		var fk: MeshKit = opts.fine
		tris += fk.triangle_count()
		var fn := mesh_node(fk, lower + "_fine.res", "Fine", float(opts.get("fine_end", 60.0)), false)
		detail.add_child(fn)
		fn.owner = root
	var nodes := {"": detail}
	var pivots := {"": Vector3.ZERO}
	var pend: float = opts.get("parts_end", vis_end)
	for p: Dictionary in opts.get("parts", []):
		var pk: MeshKit = p.kit
		var pn: Node3D
		if pk.triangle_count() > 0:
			tris += pk.triangle_count()
			pn = mesh_node(pk, "%s_%s.res" % [lower, String(p.name).to_lower()], String(p.name), pend,
				not p.get("no_shadow", false), p.get("lods", false))
		else:
			pn = Node3D.new()
			pn.name = String(p.name)
		for key in ["role", "phase", "morph", "side"]:
			if p.has(key):
				pn.set_meta(key, p[key])
		var parent_name: String = p.get("parent", "")
		var parent: Node3D = nodes.get(parent_name, detail)
		pn.position = (p.pivot as Vector3) - (pivots.get(parent_name, Vector3.ZERO) as Vector3)
		parent.add_child(pn)
		pn.owner = root
		nodes[String(p.name)] = pn
		pivots[String(p.name)] = p.pivot
	for extra in opts.get("detail_extras", []):
		detail.add_child(extra)
		_own(extra, root)
	for extra in opts.get("extras", []):
		extra.set_meta("remake_only", true)
		root.add_child(extra)
		_own(extra, root)
	if sprite:
		root.set("art_model", model_name.to_upper())   # fills the slots; its Frame is made at load, never saved
		var frame := root.get_node_or_null("Frame")
		if frame:
			frame.owner = null
	var ps := PackedScene.new()
	if ps.pack(root) != OK:
		push_error("age art g3: pack failed for %s" % lower)
	if ResourceSaver.save(ps, ART_DIR + "%s.tscn" % lower) != OK:
		push_error("age art g3: save failed for %s" % lower)
	var box := _tree_aabb(root, Transform3D.IDENTITY)
	print("  %-9s tris=%-6d nodes=%-2d art aabb=%s  original aabb=%s%s" % [model_name, tris, nodes.size(), _fmt(box),
		_fmt(m.aabb()) if m and not sprite else "-", " (sprite)" if sprite else ""])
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


static func _own(n: Node, owner_: Node) -> void:
	n.owner = owner_
	for c in n.get_children():
		_own(c, owner_)


static func _fmt(b: AABB) -> String:
	return "(%.2f,%.2f,%.2f)-(%.2f,%.2f,%.2f)" % [b.position.x, b.position.y, b.position.z, b.end.x, b.end.y, b.end.z]
