extends RefCounted
## Animal art: assembles a detailed, animated creature from the three original part models of a variant
## (head TETE*, body CORPS*, locomotion PATTES* / PIEDS* / AILES*). Integration (ai/animals.gd `_spawn_at`):
##
##   const AnimalArt := preload("res://scripts/art/animal_art.gd")
##   var mi: MeshInstance3D = AnimalArt.build(v)      # v = a row of animal_variants_e
##   body.add_child(mi)                               # instead of the merged blockout MeshInstance3D
##   proxy.visual = mi
##
## Returned node (script animal_rig.gd):
##   ANIMAL (MeshInstance3D, layers = 0)   mesh = the merged original blockout (same as before), meta
##                                         art_replacement = true, "model3d" = the merged Model3D
##     Detail (MeshInstance3D)             the detailed creature; one shared ArrayMesh per part combination,
##                                         animated in shaders/creature.gdshader (FX tints: material_override)
## The rig measures its own motion (speed, vertical speed) every frame, so gaits need no calls; optional:
## set_motion(speed_m_s, flying), attack(), set_frozen(bool). See art/README.md "Animals".
##
## Part meshes are prebuilt into res://art/animals/<PART>.res (scenes/art_preview_animals.tscn -- --build);
## missing ones are built on the fly (a few ms per part) and cached.

const CK := preload("res://scripts/art/creature_kit.gd")
const AnimalParts := preload("res://scripts/art/animal_parts.gd")
const Rig := preload("res://scripts/art/animal_rig.gd")
const TextureBaker := preload("res://scripts/art/texture_baker.gd")

const DIR := "res://art/animals/"
const MAT_DIR := "res://art/animals/materials/"
const SHADER := "res://shaders/creature.gdshader"

## creature materials: key -> uniforms of shaders/creature.gdshader
const MATERIALS := {
	# soft leathery skin: wrinkles, pores, a little translucency
	"cr_skin": {"tex_scale": 2.5, "var_amount": 0.2, "grain_amount": 0.08, "spot_amount": 0.18, "roughness_base": 0.55,
		"normal_fine": 0.25, "normal_coarse": 0.35, "backlight_amount": 0.18, "mottle_amount": 0.25,
		"bump_wrinkle": 0.6, "bump_cells": 0.2},
	# raised reptile scales (cell outlines + bumps)
	"cr_scales": {"tex_scale": 1.8, "var_amount": 0.15, "grain_amount": 0.06, "scale_amount": 0.75, "spot_amount": 0.05,
		"roughness_base": 0.48, "normal_fine": 0.3, "normal_coarse": 0.35, "mottle_amount": 0.3,
		"bump_cells": 0.7, "bump_wrinkle": 0.15},
	# glossy plates, horns' sockets, armour (iridescent sheen)
	"cr_chitin": {"tex_scale": 2.0, "var_amount": 0.2, "grain_amount": 0.04, "scale_amount": 0.2, "roughness_base": 0.32,
		"roughness_var": 0.15, "clearcoat_amount": 0.3, "iridescence": 0.3, "normal_fine": 0.08, "normal_coarse": 0.3,
		"specular_level": 0.5, "bump_cells": 0.25, "bump_wrinkle": 0.1},
	# short velvety fur (TETE05)
	"cr_fur": {"tex_scale": 12.0, "stretch_y": 3.0, "var_amount": 0.2, "grain_amount": 0.35, "roughness_base": 0.88,
		"roughness_var": 0.1, "normal_fine": 0.6, "normal_coarse": 0.15, "sheen": 0.45, "specular_level": 0.3,
		"mottle_amount": 0.2, "bump_wrinkle": 0.25},
	# fins, sails, wings, sacs: translucent with veins
	"cr_membrane": {"tex_scale": 3.0, "var_amount": 0.25, "spot_amount": 0.3, "scale_amount": 0.35, "roughness_base": 0.45,
		"backlight_amount": 0.75, "normal_fine": 0.12, "normal_coarse": 0.12, "dirt_amount": 0.0, "bump_cells": 0.15},
	# horns, claws, spines, bones, teeth
	"cr_horn": {"tex_scale": 3.0, "stretch_y": 5.0, "var_amount": 0.3, "grain_amount": 0.12, "roughness_base": 0.38,
		"clearcoat_amount": 0.3, "normal_fine": 0.12, "normal_coarse": 0.1, "dirt_amount": 0.2, "bump_wrinkle": 0.2},
	"cr_eye": {"var_amount": 0.05, "grain_amount": 0.0, "macro_amount": 0.0, "roughness_base": 0.06, "roughness_var": 0.0,
		"clearcoat_amount": 1.0, "specular_level": 0.8, "normal_fine": 0.0, "normal_coarse": 0.0, "dirt_amount": 0.0},
	# emissive: irises, glands, crest ribs, eye spots
	"cr_glow": {"var_amount": 0.1, "grain_amount": 0.05, "roughness_base": 0.2, "glow_energy": 2.2, "glow_pulse": 0.18,
		"normal_fine": 0.0, "normal_coarse": 0.0, "dirt_amount": 0.0},
	# wet mouths, gill slits, nostrils
	"cr_mouth": {"tex_scale": 6.0, "var_amount": 0.2, "spot_amount": 0.3, "roughness_base": 0.22, "specular_level": 0.6,
		"backlight_amount": 0.2, "normal_fine": 0.2, "dirt_amount": 0.0, "bump_cells": 0.3},
}

static var _mats := {}
static var _parts := {}      # canonical part -> ArrayMesh
static var _combos := {}     # "HEAD|BODY|LOCO" -> ArrayMesh
static var _blockouts := {}  # same key -> [Model3D, ArrayMesh]


# ------------------------------------------------------------------ public API

## Assembled, animated creature for a variant dict of animal_variants_e ({models: [head, body, legs], behaviour_mode...}).
static func build(variant: Dictionary) -> MeshInstance3D:
	var models: Array = variant.get("models", [])
	var key := combo_key(models)
	var root: MeshInstance3D = Rig.new()
	root.name = "ANIMAL"
	var bo: Array = _blockout(models)
	root.mesh = bo[1]
	root.layers = 0
	root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.set_meta("art_replacement", true)
	root.set_meta("morph_mode", "static")
	root.set_meta("model3d", bo[0])
	var detail := MeshInstance3D.new()
	detail.name = "Detail"
	detail.mesh = combo_mesh(models)
	detail.visibility_range_end = 220.0
	detail.visibility_range_end_margin = 10.0
	detail.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	root.add_child(detail)
	# parts without art (unknown model names) keep their blockout
	for m in models:
		if not AnimalParts.KIND.has(AnimalParts.canonical(m)):
			var mi := MeshInstance3D.new()
			mi.name = "Blockout_" + String(m).get_basename()
			var mm := Model3D.load_model(m)
			if mm:
				mi.mesh = mm.build_mesh()
				mi.material_override = Palette.blockout_material
				root.add_child(mi)
	var head := AnimalParts.canonical(models[0]) if models.size() > 0 else ""
	var loco := AnimalParts.canonical(models[2]) if models.size() > 2 else ""
	root.setup(detail, String(AnimalParts.KIND.get(loco, "walk")), float(AnimalParts.HEAD_DIP.get(head, 0.6)), int(variant.get("behaviour_mode", 0)), key)
	return root


## Optional: builds the shared meshes of every variant up front (e.g. at level load, ~3 ms per new
## combination) so the first spawn of each combination costs nothing.
static func prewarm(variants: Array) -> void:
	for v in variants:
		combo_mesh(v.get("models", []))
		_blockout(v.get("models", []))


## Merged original blockout of the three parts (what ai/animals.gd builds today): [Model3D, ArrayMesh].
static func _blockout(models: Array) -> Array:
	var key := combo_key(models)
	if _blockouts.has(key):
		return _blockouts[key]
	var merged := Model3D.new()
	for mname in models:
		var part := Model3D.load_model(mname)
		if part == null:
			continue
		var base := merged.vertices.size()
		merged.vertices.append_array(part.vertices)
		for fi in part.faces.size():
			var f := PackedInt32Array()
			for k in part.faces[fi]:
				f.append(k + base)
			merged.faces.append(f)
			merged.face_colors.append(part.face_colors[fi])
			merged.face_flags.append(part.face_flags[fi] if fi < part.face_flags.size() else 2)
	var res := [merged, merged.build_mesh()]
	_blockouts[key] = res
	return res


static func merged_model(models: Array) -> Model3D:
	return _blockout(models)[0]


## Simple collision for a creature: a box around the merged blockout (metres, creature-local).
static func collision_shape(variant: Dictionary) -> CollisionShape3D:
	var box: AABB = (_blockout(variant.get("models", []))[1] as ArrayMesh).get_aabb()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size.max(Vector3(0.3, 0.3, 0.3))
	col.shape = shape
	col.position = box.get_center()
	return col


static func combo_key(models: Array) -> String:
	var parts := PackedStringArray()
	for m in models:
		parts.append(AnimalParts.canonical(m))
	return "|".join(parts)


## One shared mesh per part combination (built once, then cached).
static func combo_mesh(models: Array) -> ArrayMesh:
	var key := combo_key(models)
	if _combos.has(key):
		return _combos[key]
	var meshes := []
	for m in models:
		var pm := part_mesh(m)
		if pm:
			meshes.append(pm)
	var mesh := _merge(meshes)
	_combos[key] = mesh
	return mesh


static func part_mesh(part: String) -> ArrayMesh:
	var name := AnimalParts.canonical(part)
	if _parts.has(name):
		return _parts[name]
	if not AnimalParts.KIND.has(name):
		return null
	var path := DIR + name.to_lower() + ".res"
	var mesh: ArrayMesh = null
	if ResourceLoader.exists(path):
		mesh = load(path)
	if mesh == null:
		mesh = build_part(name)
	_parts[name] = mesh
	return mesh


static func build_part(name: String) -> ArrayMesh:
	var k := CK.new()
	if not AnimalParts.build(name, k):
		return null
	return k.commit_rig(materials())


## Build step: every part mesh + materials into res://art/animals/.
static func build_all(verbose := true) -> void:
	TextureBaker.bake_all(false)
	DirAccess.make_dir_recursive_absolute(MAT_DIR)
	_mats.clear()
	for key in MATERIALS:
		var m := _make_mat(key)
		var p: String = MAT_DIR + key + ".tres"
		var err := ResourceSaver.save(m, p)
		if err != OK:
			push_error("animal_art: cannot save %s" % p)
		m.take_over_path(p)
		_mats[key] = m
	_parts.clear()
	_combos.clear()
	for name in AnimalParts.KIND:
		var t0 := Time.get_ticks_usec()
		var mesh := build_part(name)
		var p := DIR + String(name).to_lower() + ".res"
		var err := ResourceSaver.save(mesh, p, ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			push_error("animal_art: cannot save %s" % p)
		mesh.take_over_path(p)
		_parts[name] = mesh
		if verbose:
			var per := PackedStringArray()
			for si in mesh.get_surface_count():
				per.append("%s %d" % [mesh.surface_get_name(si).substr(3), (mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3])
			print("  %-9s tris=%-5d  %.1f ms  [%s]" % [name, tris(mesh), (Time.get_ticks_usec() - t0) / 1000.0, ", ".join(per)])


static func materials() -> Dictionary:
	if _mats.is_empty():
		for key in MATERIALS:
			var p: String = MAT_DIR + key + ".tres"
			_mats[key] = load(p) if ResourceLoader.exists(p) else _make_mat(key)
	return _mats


static func _make_mat(key: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	m.set_shader_parameter("noise_tex", load(TextureBaker.NOISE_PATH))
	m.set_shader_parameter("normal_tex", load(TextureBaker.NORMAL_PATH))
	var params: Dictionary = MATERIALS[key]
	for u in params:
		m.set_shader_parameter(u, params[u])
	return m


static func tris(m: Mesh) -> int:
	var n := 0
	if m == null:
		return 0
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		n += idx.size() / 3 if idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


# ------------------------------------------------------------------ merging

## Concatenates part meshes surface by surface (same material key -> one surface), keeping CUSTOM0.
static func _merge(meshes: Array) -> ArrayMesh:
	var by_key := {}
	for m in meshes:
		for s in (m as ArrayMesh).get_surface_count():
			var key: String = m.surface_get_name(s)
			if not by_key.has(key):
				by_key[key] = []
			by_key[key].append(m.surface_get_arrays(s))
	var out := ArrayMesh.new()
	var keys := by_key.keys()
	keys.sort()
	var mats := materials()
	for key in keys:
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var cols := PackedColorArray()
		var uvs := PackedVector2Array()
		var cust := PackedFloat32Array()
		var idx := PackedInt32Array()
		for arr in by_key[key]:
			var base := verts.size()
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			verts.append_array(v)
			norms.append_array(arr[Mesh.ARRAY_NORMAL])
			cols.append_array(arr[Mesh.ARRAY_COLOR])
			var uv = arr[Mesh.ARRAY_TEX_UV]
			if uv is PackedVector2Array and uv.size() == v.size():
				uvs.append_array(uv)
			else:
				var z := PackedVector2Array()
				z.resize(v.size())
				uvs.append_array(z)
			var c = arr[Mesh.ARRAY_CUSTOM0]
			if c is PackedFloat32Array and c.size() == v.size() * 4:
				cust.append_array(c)
			else:
				var z4 := PackedFloat32Array()
				z4.resize(v.size() * 4)
				for i in v.size():
					z4[i * 4 + 3] = float(CK.STATIC)
				cust.append_array(z4)
			var ii: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for i in ii:
				idx.append(i + base)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = verts
		a[Mesh.ARRAY_NORMAL] = norms
		a[Mesh.ARRAY_COLOR] = cols
		a[Mesh.ARRAY_TEX_UV] = uvs
		a[Mesh.ARRAY_CUSTOM0] = cust
		a[Mesh.ARRAY_INDEX] = idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var si := out.get_surface_count() - 1
		out.surface_set_material(si, mats.get(key))
		out.surface_set_name(si, key)
	return out
