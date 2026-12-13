extends Node
## AGE art pass, group 2 (CELULE .. FOURBE2): build runner. Writes the replacement scenes to AGE's own art folder
## (res://games/age/art/, see age_g2_save.gd). Run with the AGE game selected:
##
##   ./godot_bg.sh --headless --path . --quit-after 6000 res://scripts/art/age/age_g2_build.tscn -- --game=age [--models=CELULE,EGLISE]
##
## Builders: scripts/art/age/models_age_g2_*.gd, `const MODELS := {"NAME": "method"}`,
## `static func method(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary` (as GE's, art/README.md "Adding a
## model"; the rng carries meta "model"). The dictionary = age_g2_save.gd save_model options, or for a sprite
## model {"sprite_detail": Node3D (the Detail), "rig": animation kind, ...} (save_sprite).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Save := preload("res://scripts/art/age/age_g2_save.gd")

const SOURCES := [
	"res://scripts/art/age/models_age_g2_struct.gd",   # buildings, structures, props
	"res://scripts/art/age/models_age_g2_craft.gd",    # craft, robots, items
	"res://scripts/art/age/models_age_g2_fx.gd",       # explosions, flak, countdown digit, marker
	"res://scripts/art/age/models_age_g2_beings.gd",   # sprite models: Beings, creatures, plants, crystals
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
	DirAccess.make_dir_recursive_absolute(Save.MESH_DIR)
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
		if not opts is Dictionary:
			opts = {}
		if opts.has("sprite_detail"):
			Save.save_sprite(n, opts.sprite_detail, opts)
		else:
			Save.save_model(n, kit, opts)
		built += 1
	print("age art g2: built %d model(s) in %d ms" % [built, Time.get_ticks_msec() - t0])
	get_tree().quit()
