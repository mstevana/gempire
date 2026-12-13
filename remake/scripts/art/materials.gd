extends RefCounted
## Procedural material library. Every material is a ShaderMaterial of a few shared shaders
## (res://shaders/) fed by the baked noise textures (res://textures/). Colour comes from vertex tints,
## so one "paint" material serves every painted part in the game (fewer materials, better batching).
##
## `build_all()` writes res://art/materials/<key>.tres; `get_mat(key)` loads (or builds) one.

const TextureBaker := preload("res://scripts/art/texture_baker.gd")
const DIR := "res://art/materials/"

const SURFACE := "res://shaders/surface.gdshader"

## key -> [shader, {uniform: value}]
static var PRESETS := {
	# weathered painted metal: chipped edges, grime, streaks, a little rust
	"paint": [SURFACE, {"tex_scale": 0.6, "var_amount": 0.1, "macro_amount": 0.12, "grain_amount": 0.05,
		"roughness_base": 0.55, "roughness_var": 0.25, "normal_fine": 0.22, "wear_amount": 0.55,
		"grime_amount": 0.45, "grime_height": 0.9, "streak_amount": 0.35, "rust_amount": 0.08}],
	# same, with procedural panel seams + rivets (walls, hulls)
	"paint_panel": [SURFACE, {"tex_scale": 0.6, "var_amount": 0.1, "macro_amount": 0.12, "grain_amount": 0.05,
		"roughness_base": 0.55, "roughness_var": 0.25, "normal_fine": 0.22, "wear_amount": 0.5,
		"grime_amount": 0.45, "grime_height": 1.0, "streak_amount": 0.4, "rust_amount": 0.1,
		"panel_size": 1.1, "seam_width": 0.012}],
	# bare / galvanised steel
	"steel": [SURFACE, {"tex_scale": 0.9, "var_amount": 0.15, "grain_amount": 0.12, "roughness_base": 0.38,
		"roughness_var": 0.3, "metallic_base": 0.9, "normal_fine": 0.3, "grime_amount": 0.3, "grime_height": 0.5,
		"streak_amount": 0.25, "rust_amount": 0.06, "stretch_y": 3.0}],
	# heavily rusted steel
	"rust": [SURFACE, {"tex_scale": 0.8, "var_amount": 0.25, "grain_amount": 0.2, "roughness_base": 0.8,
		"metallic_base": 0.35, "normal_fine": 0.6, "normal_coarse": 0.25, "rust_amount": 0.6,
		"grime_amount": 0.3, "streak_amount": 0.5, "streak_color": Color(0.3, 0.13, 0.05)}],
	# cast concrete: speckle, pores, stains
	"concrete": [SURFACE, {"tex_scale": 0.45, "var_amount": 0.18, "macro_amount": 0.18, "grain_amount": 0.14,
		"spot_amount": 0.18, "roughness_base": 0.9, "roughness_var": 0.1, "normal_fine": 0.55,
		"normal_coarse": 0.15, "grime_amount": 0.5, "grime_height": 1.2, "streak_amount": 0.45,
		"specular_level": 0.35}],
	# alien-city plaster/adobe (Tiph-Ether)
	"stucco": [SURFACE, {"tex_scale": 0.35, "var_amount": 0.2, "macro_amount": 0.2, "grain_amount": 0.07,
		"spot_amount": 0.08, "roughness_base": 0.85, "normal_fine": 0.35, "normal_coarse": 0.3,
		"grime_amount": 0.45, "grime_height": 1.4, "streak_amount": 0.35, "specular_level": 0.35}],
	"rubber": [SURFACE, {"tex_scale": 2.0, "var_amount": 0.05, "grain_amount": 0.08, "roughness_base": 0.85,
		"normal_fine": 0.2, "grime_amount": 0.4, "grime_height": 0.3, "streak_amount": 0.0}],
	"plastic": [SURFACE, {"tex_scale": 1.5, "var_amount": 0.05, "grain_amount": 0.03, "roughness_base": 0.35,
		"roughness_var": 0.15, "normal_fine": 0.06, "wear_amount": 0.25, "wear_color": Color(0.85, 0.85, 0.8),
		"wear_metallic": 0.0, "wear_roughness": 0.6, "grime_amount": 0.25, "grime_height": 0.4,
		"streak_amount": 0.1}],
	# fabric for uniforms / suits
	"cloth": [SURFACE, {"tex_scale": 4.0, "var_amount": 0.08, "grain_amount": 0.28, "roughness_base": 0.92,
		"roughness_var": 0.05, "normal_fine": 0.55, "grime_amount": 0.3, "grime_height": 0.35,
		"streak_amount": 0.0, "specular_level": 0.3}],
	"skin": [SURFACE, {"tex_scale": 3.0, "var_amount": 0.06, "grain_amount": 0.05, "roughness_base": 0.5,
		"normal_fine": 0.08, "grime_amount": 0.0, "streak_amount": 0.0, "backlight_amount": 0.25,
		"specular_level": 0.45}],
	# alien chitin: glossy, iridescent, cellular
	"chitin": [SURFACE, {"tex_scale": 0.8, "var_amount": 0.25, "grain_amount": 0.05, "spot_amount": 0.35,
		"roughness_base": 0.28, "roughness_var": 0.2, "normal_coarse": 0.45, "normal_fine": 0.1,
		"iridescence": 0.7, "grime_amount": 0.25, "grime_height": 0.4, "streak_amount": 0.0}],
	# fibrous organic stems / trunks / flesh
	"organic": [SURFACE, {"tex_scale": 0.9, "var_amount": 0.25, "grain_amount": 0.15, "spot_amount": 0.2,
		"roughness_base": 0.75, "normal_fine": 0.4, "normal_coarse": 0.7, "stretch_y": 4.0,
		"grime_amount": 0.35, "grime_height": 0.5, "streak_amount": 0.0}],
	"organic_glow": [SURFACE, {"tex_scale": 0.9, "var_amount": 0.25, "grain_amount": 0.15, "spot_amount": 0.2,
		"roughness_base": 0.6, "normal_fine": 0.4, "normal_coarse": 0.6, "stretch_y": 2.0,
		"grime_amount": 0.2, "grime_height": 0.4, "streak_amount": 0.0, "emission_spots": 1.2,
		"backlight_amount": 0.3}],
	"rock": [SURFACE, {"tex_scale": 0.35, "var_amount": 0.3, "macro_amount": 0.2, "grain_amount": 0.2,
		"spot_amount": 0.2, "roughness_base": 0.9, "normal_fine": 0.5, "normal_coarse": 0.9,
		"grime_amount": 0.2, "grime_height": 0.4, "streak_amount": 0.3, "specular_level": 0.3}],
	# --- weathered "gritty" variants used by the architecture (models_arch / models_city / models_doors via
	# MeshKit.key_map, ArchKit.grit): heavy grime and soot rising from the ground, rust / water streaks,
	# chipped edges, low specular. Same shader as the clean ones (no extra pipelines).
	"grime_paint": [SURFACE, {"tex_scale": 0.6, "var_amount": 0.2, "macro_amount": 0.22, "grain_amount": 0.08,
		"roughness_base": 0.74, "roughness_var": 0.2, "normal_fine": 0.3, "wear_amount": 0.8, "wear_metallic": 0.6,
		"wear_roughness": 0.55, "grime_amount": 0.85, "grime_height": 1.7, "grime_color": Color(0.16, 0.13, 0.1),
		"streak_amount": 0.8, "streak_color": Color(0.2, 0.13, 0.08), "rust_amount": 0.16, "rust_color": Color(0.3, 0.18, 0.09), "specular_level": 0.3}],
	"grime_panel": [SURFACE, {"tex_scale": 0.6, "var_amount": 0.2, "macro_amount": 0.22, "grain_amount": 0.08,
		"roughness_base": 0.74, "roughness_var": 0.2, "normal_fine": 0.3, "wear_amount": 0.75, "wear_metallic": 0.6,
		"wear_roughness": 0.55, "grime_amount": 0.85, "grime_height": 1.8, "grime_color": Color(0.16, 0.13, 0.1),
		"streak_amount": 0.85, "streak_color": Color(0.2, 0.13, 0.08), "rust_amount": 0.15, "rust_color": Color(0.3, 0.18, 0.09), "specular_level": 0.3,
		"panel_size": 1.1, "seam_width": 0.014}],
	"grime_steel": [SURFACE, {"tex_scale": 0.9, "var_amount": 0.22, "grain_amount": 0.16, "roughness_base": 0.62,
		"roughness_var": 0.3, "metallic_base": 0.6, "normal_fine": 0.4, "grime_amount": 0.6, "grime_height": 0.9,
		"streak_amount": 0.55, "streak_color": Color(0.25, 0.12, 0.05), "rust_amount": 0.22, "rust_color": Color(0.3, 0.17, 0.08), "stretch_y": 3.0,
		"specular_level": 0.35}],
	"grime_concrete": [SURFACE, {"tex_scale": 0.45, "var_amount": 0.24, "macro_amount": 0.24, "grain_amount": 0.16,
		"spot_amount": 0.3, "roughness_base": 0.93, "roughness_var": 0.07, "normal_fine": 0.6, "normal_coarse": 0.2,
		"grime_amount": 0.85, "grime_height": 1.9, "grime_color": Color(0.17, 0.14, 0.11), "streak_amount": 0.8,
		"streak_color": Color(0.17, 0.13, 0.1), "specular_level": 0.25}],
	"grime_stucco": [SURFACE, {"tex_scale": 0.35, "var_amount": 0.26, "macro_amount": 0.26, "grain_amount": 0.09,
		"spot_amount": 0.14, "roughness_base": 0.9, "normal_fine": 0.4, "normal_coarse": 0.35, "grime_amount": 0.75,
		"grime_height": 2.0, "grime_color": Color(0.2, 0.15, 0.11), "streak_amount": 0.7,
		"streak_color": Color(0.19, 0.14, 0.1), "specular_level": 0.25}],
	# wind-blown sand / dust drifts at wall bases, matte dirt smudges, spray marks
	# (vertex tint near white; the hue is base_tint: "sand" in previews, sand_p<n> set per planet at runtime by
	# scripts/art/ground_tint.gd on the "Ground" child, matching the planet's soil)
	"sand": [SURFACE, {"base_tint": Color(0.64, 0.53, 0.41), "tex_scale": 1.3, "var_amount": 0.22, "macro_amount": 0.2,
		"grain_amount": 0.3, "roughness_base": 0.97, "roughness_var": 0.03, "normal_fine": 0.7, "normal_coarse": 0.3,
		"grime_amount": 0.0, "streak_amount": 0.0, "specular_level": 0.2}],
	"sand_p1": [SURFACE, {"base_tint": Color(0.64, 0.53, 0.41), "tex_scale": 1.3, "var_amount": 0.22, "macro_amount": 0.2,
		"grain_amount": 0.3, "roughness_base": 0.97, "roughness_var": 0.03, "normal_fine": 0.7, "normal_coarse": 0.3,
		"grime_amount": 0.0, "streak_amount": 0.0, "specular_level": 0.2}],
	"sand_p2": [SURFACE, {"base_tint": Color(0.58, 0.42, 0.35), "tex_scale": 1.3, "var_amount": 0.22, "macro_amount": 0.2,
		"grain_amount": 0.3, "roughness_base": 0.97, "roughness_var": 0.03, "normal_fine": 0.7, "normal_coarse": 0.3,
		"grime_amount": 0.0, "streak_amount": 0.0, "specular_level": 0.2}],
	"sand_p4": [SURFACE, {"base_tint": Color(0.3, 0.3, 0.2), "tex_scale": 1.3, "var_amount": 0.3, "macro_amount": 0.25,
		"grain_amount": 0.3, "spot_amount": 0.2, "roughness_base": 0.9, "roughness_var": 0.08, "normal_fine": 0.7,
		"normal_coarse": 0.4, "grime_amount": 0.0, "streak_amount": 0.0, "specular_level": 0.25}],
	"matte": [SURFACE, {"tex_scale": 1.6, "var_amount": 0.3, "grain_amount": 0.25, "spot_amount": 0.25,
		"roughness_base": 0.95, "normal_fine": 0.1, "grime_amount": 0.2, "grime_height": 0.6, "streak_amount": 0.3,
		"specular_level": 0.12}],
	# failing lamps: a fast, deep pulse (each lamp out of phase: the glow shader phases by world position)
	"glow_flicker": ["res://shaders/glow.gdshader", {"energy": 2.4, "pulse": 0.95, "pulse_speed": 23.0}],
	"glass": ["std_glass", {}],
	"window": ["res://shaders/window.gdshader", {}],
	"glow": ["res://shaders/glow.gdshader", {"energy": 3.0}],
	"glow_soft": ["res://shaders/glow.gdshader", {"energy": 1.2, "pulse": 0.05}],
	"screen": ["res://shaders/screen.gdshader", {}],
	"screen_amber": ["res://shaders/screen.gdshader", {"screen_color": Color(1.0, 0.62, 0.2), "layout_seed": 3.0}],
	"laser": ["res://shaders/laser.gdshader", {}],
	"foliage": ["res://shaders/foliage.gdshader", {"tip_amount": 0.1}],
	"foliage_glow": ["res://shaders/foliage.gdshader", {"glow": 1.5}],
	# FORMEC01 hover-pod (per-instance colours set by scripts/art/formec_pod.gd)
	"formec_livery": ["res://shaders/formec_livery.gdshader", {"tex_scale": 1.6, "var_amount": 0.08,
		"macro_amount": 0.1, "grain_amount": 0.04, "roughness_base": 0.46, "roughness_var": 0.16, "specular_level": 0.5, "metallic_base": 0.35,
		"normal_fine": 0.1, "wear_amount": 0.2, "grime_amount": 0.26, "grime_height": 0.4,
		"streak_amount": 0.2, "rust_amount": 0.03}],
	"formec_glass": ["res://shaders/formec_glass.gdshader", {}],
	"formec_signal": ["res://shaders/formec_signal.gdshader", {"energy": 4.0}],
	"formec_emitter": ["res://shaders/glow.gdshader", {"energy": 3.5, "pulse": 0.3, "pulse_speed": 7.0}],
	"formec_hover": ["res://shaders/hover_glow.gdshader", {"energy": 1.0, "glow_color": Color(1.0, 0.5, 0.22)}],  # amber plasma (Warhound)
	# props / vehicles detail pass (2026-10-03, art direction "gritty and dirty": worn, battle-used, low specular)
	# battered hull plating: chipped paint, heavy grime, streaks, rust, dented (coarse normals), panel seams
	"hull": [SURFACE, {"tex_scale": 0.7, "var_amount": 0.16, "macro_amount": 0.2, "grain_amount": 0.07,
		"roughness_base": 0.72, "roughness_var": 0.2, "specular_level": 0.3, "normal_fine": 0.3,
		"normal_coarse": 0.14, "wear_amount": 0.75, "wear_color": Color(0.42, 0.41, 0.39), "wear_metallic": 0.6,
		"wear_roughness": 0.5, "grime_amount": 0.55, "grime_height": 0.55, "streak_amount": 0.6,
		"streak_color": Color(0.12, 0.1, 0.08), "rust_amount": 0.16, "panel_size": 0.55, "seam_width": 0.008}],
	# the same paint without seams (machines, cases, small parts)
	"grimy": [SURFACE, {"tex_scale": 1.0, "var_amount": 0.15, "macro_amount": 0.18, "grain_amount": 0.07,
		"spot_amount": 0.08, "roughness_base": 0.74, "roughness_var": 0.2, "specular_level": 0.3,
		"normal_fine": 0.3, "normal_coarse": 0.1, "wear_amount": 0.7, "wear_color": Color(0.42, 0.41, 0.39),
		"wear_metallic": 0.6, "wear_roughness": 0.5, "grime_amount": 0.5, "grime_height": 0.45,
		"streak_amount": 0.5, "streak_color": Color(0.12, 0.1, 0.08), "rust_amount": 0.12}],
	# scorched / sooty metal: engine bells, exhaust ports, blast marks (heat-stain colours come from the tint)
	"soot": [SURFACE, {"tex_scale": 1.4, "var_amount": 0.22, "macro_amount": 0.2, "grain_amount": 0.15,
		"spot_amount": 0.25, "roughness_base": 0.68, "roughness_var": 0.25, "metallic_base": 0.55,
		"specular_level": 0.3, "normal_fine": 0.45, "normal_coarse": 0.2, "grime_amount": 0.35,
		"grime_height": 0.3, "grime_color": Color(0.03, 0.03, 0.03), "streak_amount": 0.7,
		"streak_color": Color(0.02, 0.02, 0.02), "rust_amount": 0.1}],
	# dusty yellowish (amber) opaque glass, matching the FORMEC01 pods (shaders/prop_glass.gdshader)
	"grimy_glass": ["res://shaders/prop_glass.gdshader", {}],
	# scuffed dusty displays (shaders/prop_screen.gdshader): data / supply gauge / radar sweep
	"screen_worn": ["res://shaders/prop_screen.gdshader", {"screen_color": Color(0.35, 0.95, 0.55), "layout_seed": 1.0}],
	"screen_worn_amber": ["res://shaders/prop_screen.gdshader", {"screen_color": Color(1.0, 0.6, 0.2), "layout_seed": 5.0}],
	"screen_o2": ["res://shaders/prop_screen.gdshader", {"screen_color": Color(0.3, 0.75, 1.0), "layout": 1, "layout_seed": 2.0}],
	"screen_charge": ["res://shaders/prop_screen.gdshader", {"screen_color": Color(1.0, 0.82, 0.2), "layout": 1, "layout_seed": 6.0}],
	"screen_radar": ["res://shaders/prop_screen.gdshader", {"screen_color": Color(0.4, 1.0, 0.5), "layout": 2, "layout_seed": 4.0}],
	# blinking navigation / warning lights (strong pulse)
	"glow_blink": ["res://shaders/glow.gdshader", {"energy": 3.5, "pulse": 0.95, "pulse_speed": 4.5}],
	# leftover detail pass (2026-10-03): the generators' hum (a slow, shallow throb behind the vent louvres) and the
	# egg's wet slime (glossy, almost no texture, a little backlight): same shaders as above, no new pipelines
	"glow_hum": ["res://shaders/glow.gdshader", {"energy": 1.6, "pulse": 0.45, "pulse_speed": 2.2}],
	"slime": [SURFACE, {"tex_scale": 2.2, "var_amount": 0.12, "macro_amount": 0.1, "grain_amount": 0.02,
		"spot_amount": 0.22, "roughness_base": 0.16, "roughness_var": 0.14, "specular_level": 0.7, "normal_fine": 0.1,
		"normal_coarse": 0.35, "grime_amount": 0.0, "streak_amount": 0.0, "backlight_amount": 0.35}],
	# VOLANT lift thrusters: additive amber jets / halos in the FORMEC01 hover-field look (models_props.gd)
	"volant_lift": ["res://shaders/lift_jet.gdshader", {"energy": 1.0, "glow_color": Color(1.0, 0.5, 0.22)}],
}

static var _cache := {}


static func build_all(force := false) -> void:
	TextureBaker.bake_all(force)
	DirAccess.make_dir_recursive_absolute(DIR)
	for key in PRESETS:
		var m := _make(key)
		var path: String = DIR + key + ".tres"
		m.resource_path = ""
		var err := ResourceSaver.save(m, path)
		if err != OK:
			push_error("materials: cannot save %s" % path)
		m.take_over_path(path)
		_cache[key] = m


static func get_mat(key: String) -> Material:
	if _cache.has(key):
		return _cache[key]
	var path: String = DIR + key + ".tres"
	var m: Material = load(path) if ResourceLoader.exists(path) else _make(key)
	_cache[key] = m
	return m


## Dictionary of every material, for MeshKit.commit().
static func all() -> Dictionary:
	var d := {}
	for key in PRESETS:
		d[key] = get_mat(key)
	return d


static func _make(key: String) -> Material:
	var p: Array = PRESETS[key]
	if p[0] == "std_glass":
		var g := StandardMaterial3D.new()
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g.vertex_color_use_as_albedo = false  # vertex alpha is the edge mask, not opacity
		g.albedo_color = Color(0.55, 0.7, 0.8, 0.28)
		g.metallic = 0.2
		g.roughness = 0.04
		g.metallic_specular = 0.8
		g.rim_enabled = true
		g.rim = 0.3
		# optional overrides (albedo, metallic, roughness, rim, specular, opaque)
		var o: Dictionary = p[1]
		g.albedo_color = o.get("albedo", g.albedo_color)
		g.metallic = o.get("metallic", g.metallic)
		g.roughness = o.get("roughness", g.roughness)
		g.rim = o.get("rim", g.rim)
		g.rim_enabled = g.rim > 0.0
		g.metallic_specular = o.get("specular", g.metallic_specular)
		if o.get("opaque", false):   # tinted glass nobody can see through (the FORMEC01 canopy now has its own shader)
			g.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		return g
	var m := ShaderMaterial.new()
	m.shader = load(p[0])
	var noise := load(TextureBaker.NOISE_PATH)
	var nrm := load(TextureBaker.NORMAL_PATH)
	for u in m.shader.get_shader_uniform_list():
		if u.name == "noise_tex":
			m.set_shader_parameter("noise_tex", noise)
		elif u.name == "normal_tex":
			m.set_shader_parameter("normal_tex", nrm)
	for k in p[1]:
		m.set_shader_parameter(k, p[1][k])
	return m
