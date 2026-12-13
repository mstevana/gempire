extends Node
## AGE art group 4 build runner (scene res://scenes/age_art_g4_build.tscn): builds the group's models into
## games/age/art/ (art/README.md "AGE art (group 4)"). Always with --game=age and --quit-after:
##   ./godot_bg.sh --headless --path . res://scenes/age_art_g4_build.tscn --quit-after 6000 -- --game=age [--models=SAPIN,VIADUC]
## Builders: scripts/art/age/models_age_g4*.gd, each `const MODELS := {"NAME": "method"}` and
## `static func method(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary` (AgeG4Kit.save_model options).

const Kit := preload("res://scripts/art/age/age_g4_kit.gd")

const SOURCES := [
	"res://scripts/art/age/models_age_g4_props.gd",
	"res://scripts/art/age/models_age_g4_arch.gd",
	"res://scripts/art/age/models_age_g4_craft.gd",
	"res://scripts/art/age/models_age_g4_beings.gd",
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
	if Game.def.id != "age":
		push_error("age_g4_build: run with -- --game=age")
		get_tree().quit(1)
		return
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--models="):
			only = a.substr(9).to_upper().split(",", false)
	var t0 := Time.get_ticks_msec()
	var cat := catalog()
	var names := cat.keys()
	names.sort()
	var built := 0
	for n in names:
		if not only.is_empty() and n not in only:
			continue
		var entry: Array = cat[n]
		var kit := Kit.kit()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(n + "age")
		rng.set_meta("model", n)
		seed(hash(n + "age"))
		var opts = entry[0].call(entry[1], kit, rng)
		Kit.save_model(n, kit, opts if opts is Dictionary else {})
		built += 1
	print("age_g4_build: built %d model(s) in %d ms" % [built, Time.get_ticks_msec() - t0])
	get_tree().quit(0)
