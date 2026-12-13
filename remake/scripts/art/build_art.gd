extends Node
## Art build runner (scene: res://scenes/art_preview_build.tscn). Regenerates textures, materials and every
## registered replacement model into res://art/. Run from a terminal (always with --quit-after):
##
##   godot --path remake --quit-after 3000 res://scenes/art_preview_build.tscn -- [--models=MURH,MAISON] [--force-tex]
##
## Model builders live in scripts/art/models_*.gd. Each file has `const MODELS := {"NAME": "method"}` and
## `static func method(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary` (the dictionary = save options for
## ArtBuilder.save_model: lods, visibility_end, no_shadow, extras, morph_mode...).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Mats := preload("res://scripts/art/materials.gd")
const ArtBuilder := preload("res://scripts/art/art_builder.gd")

const SOURCES := [
	"res://scripts/art/models_arch.gd",
	"res://scripts/art/models_city.gd",
	"res://scripts/art/models_chars.gd",
	"res://scripts/art/models_formec.gd",
	"res://scripts/art/models_flora.gd",
	"res://scripts/art/models_props.gd",
	"res://scripts/art/models_decor.gd",
	"res://scripts/art/models_items.gd",
	"res://scripts/art/models_doors.gd",
	"res://scripts/art/models_animals.gd",   # OEUF, STEAK (the animal parts: art_preview_animals.tscn -- --build)
	"res://scripts/art/models_fx.gd",       # projectiles / shot models (FROID, AIGUIL, ..., MISSIL, LAZER02R)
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
	var only := PackedStringArray()
	var force_tex := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--models="):
			only = a.substr(9).to_upper().split(",", false)
		elif a == "--force-tex":
			force_tex = true
	var t0 := Time.get_ticks_msec()
	Mats.build_all(force_tex)
	print("art: materials ready (%d ms)" % (Time.get_ticks_msec() - t0))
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
		rng.set_meta("model", n)   # lets one builder serve several models (models_decor.gd)
		seed(hash(n))
		var opts = entry[0].call(entry[1], kit, rng)
		ArtBuilder.save_model(n, kit, opts if opts is Dictionary else {})
		built += 1
	print("art: built %d model(s) in %d ms" % [built, Time.get_ticks_msec() - t0])
	get_tree().quit()
