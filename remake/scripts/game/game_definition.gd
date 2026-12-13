class_name GameDefinition
extends Resource
## One game of the app (games/<id>/game.tres): everything the shared core needs to know about a game, so the
## core asks the definition instead of hard-coding Galactic Empire. Loaded by the Game autoload
## (scripts/game/game.gd), which picks the current game at start (--game=, the game selector, the last choice).
## README "Structure" describes the layout; reveng age/docs/comparison_ge_age.md §5.2 the plan behind it.

## Identity: "ge" / "age" (also the user folder user://<id>/ and the --game= value).
@export var id := ""
@export var title := ""
@export var year := 0
## One line under the title in the game selector.
@export var subtitle := ""
## Selector order (ascending).
@export var order := 0
## False while the game is not implemented: the selector shows `status` and only opens `main_scene` (a stub).
@export var playable := true
@export var status := ""

## The scene the game runs in (after the selector). GE: res://scenes/main.tscn (path kept: the ground and
## art tools under scripts/art/ and tests/ load it).
@export var main_scene := ""
## Folder of the game's exported data (models/, worlds/, sounds/, text/, lang/...), ending in "/".
@export var data_dir := ""
## Folder of the per-model remake art (<model>.tscn), ending in "/".
@export var art_dir := ""
## In-game music track ("" = none; AGE's game has no in-game music).
@export var music := ""

## Languages offered (play / UI), the default one, and the original data version each one reads
## (GE: fr -> B, de -> E, en -> B + the remake's English overlays; AGE will map A..E).
@export var languages := PackedStringArray()
@export var default_language := ""
@export var data_versions := {}

## Levels: id -> {"name", "kind" ("3d" | "2d"), "world" (data-relative path), "logic" (path with %s =
## data version), "dialogue" (same, optional)}. Plus the start level and the story order.
@export var levels := {}
@export var start_level := 0
@export var level_order := []

## Data format versions the loaders switch on: model_version (.3D), world_version (.3DW), event_ops (event VM
## opcode count), trigger_size (bytes per trigger record), actor_ops (behaviour VM opcode count), events.
@export var formats := {}
## Event VM opcodes beyond the shared table EventVM.OPLEN (ops 0x02..0x26, same numbering in GE and AGE):
## opcode -> operand bytes. Empty for GE; AGE adds 0x27..0x4A.
@export var event_ops_extra := {}

## Game systems by role -> script or scene path (the core asks for these instead of naming GE classes):
## "save" (save payload: capture / apply / VERSION / OLDEST_VERSION), "host", "hud", "stats", "dialogue",
## "combat", "npc_ai", "creatures", "cockpits", "intro", "journal", "debug"...
@export var systems := {}
## The classic look (F2 "Classic cockpit"; user decision 2026-10-03: in every game F2 shows the original cockpit
## and the original graphics, with no remake overlays). Each game supplies its own pieces, role -> path:
## "cockpit" (the original cockpit / HUD, created by the shared Cockpit framework), "models" (original models in
## the original palette), "palettes", "ground_dots", "sky_shader", "pointer", "dialogue"; AGE adds its VGA
## palettes / CLT and day-night blend, sprites and 2D screens. Nothing of GE's is used for another game.
@export var classic := {}
## Per-game settings (in user://<id>/settings.cfg): section -> keys. Everything else in settings.cfg
## (display, audio, controls, autosave, pause on focus loss, view range) is shared by all games.
@export var game_settings := {}
## Model name -> art scene overrides (on top of art_dir/<model>.tscn) and the sprite policy (AGE).
@export var art_map := {}
## Rule constants (tick, reach, stat ranges...) for code shared between the games.
@export var rules := {}


## Absolute res:// path of a data file ("worlds/MONDE1.json").
func data(rel: String) -> String:
	return data_dir + rel


func has_level(level) -> bool:
	return levels.has(level)


## The world (geometry) file of a level.
func level_world(level) -> String:
	return data(String(levels[level].world))


## The logic file of a level for a data version ("B").
func level_logic(level, version: String) -> String:
	var p := String(levels[level].get("logic", ""))
	return data(p % version if p.contains("%s") else p)  # AGE: one file per level, every language inside


## A level's dialogue file for a data version, "" if the level has none.
func level_dialogue(level, version: String) -> String:
	var p := String(levels[level].get("dialogue", ""))
	return "" if p == "" else data(p % version)


## The script or scene of a system role (null if the game has none).
func system(role: String) -> Resource:
	var p := String(systems.get(role, ""))
	return load(p) if p != "" and ResourceLoader.exists(p) else null


## The remake art scene that replaces original model `model_name` ("BADGE.3D") everywhere: an `art_map`
## "models" override, else <art_dir><model>.tscn (lower case). The scene may not exist (blockout then).
## Same pipeline for every game; each game has its own art_dir because 20 AGE models reuse GE names with
## new geometry (BADGE, BORNE, MINE...), so a GE scene must never replace an AGE model of the same name.
func art_scene(model_name: String) -> String:
	var key := model_name.get_basename().to_upper()
	var over: Dictionary = art_map.get("models", {})
	if over.has(key):
		return String(over[key])
	return art_dir + "%s.tscn" % key.to_lower()


## A piece of the game's classic look (see `classic`), loaded; null if the game has none.
func classic_part(role: String) -> Resource:
	var p := String(classic.get(role, ""))
	return load(p) if p != "" and ResourceLoader.exists(p) else null


## Settings key `section/key` is kept per game.
func is_game_setting(section: String, key: String) -> bool:
	return key in game_settings.get(section, [])
