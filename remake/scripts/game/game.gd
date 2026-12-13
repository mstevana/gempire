extends Node
## The current game (autoload "Game", first in the autoload list so the others can ask it).
## Games are the definitions games/<id>/game.tres (GameDefinition). The game is picked at start, in this order:
##   1. `-- --game=<id>` on the command line (tests and tools set it explicitly; an unknown id falls back);
##   2. a run started on a res://tests/ scene or with a GE direct-start option (--world=, --talk=): "ge"
##      (the GE suites and tools predate the selector);
##   3. the last game chosen in the selector (user://settings.cfg [app] last_game), else the first playable one.
## Without --game the app starts on the game selector (scenes/game_select.tscn, the main scene), which calls
## select(id) and opens the game's main scene. User files of a game live in user://<id>/ (UserPaths.game_file):
## its saves and its own settings (GameDefinition.game_settings); everything else stays shared.
## The first start after the split moves the old GE files of user:// into user://ge/ (UserMigration).

const GAMES_DIR := "res://games/"
const DEFAULT_GAME := "ge"

## Current game id and definition.
var id := ""
var def: GameDefinition
## How the current game was picked: "cli" | "direct" | "last" | "default" | "select".
var picked_by := ""
## What the start-up user file migration did (UserMigration.run).
var migration := {}
## id -> GameDefinition, every game found under res://games/.
var _defs := {}
## id -> the game's state object (state()).
var _states := {}

signal game_changed(id: String)


func _init() -> void:
	_scan()
	var p := pick(OS.get_cmdline_user_args(), _is_test_scene(), _last_game())
	_set_game(p[0])
	picked_by = p[1]
	migration = UserMigration.run("", _defs[DEFAULT_GAME].game_settings if _defs.has(DEFAULT_GAME) else {})


## Every game definition, by selector order.
func games() -> Array[GameDefinition]:
	var out: Array[GameDefinition] = []
	for d: GameDefinition in _defs.values():
		out.append(d)
	out.sort_custom(func(a: GameDefinition, b: GameDefinition) -> bool: return a.order < b.order)
	return out


func get_def(game_id: String) -> GameDefinition:
	return _defs.get(game_id)


func has_game(game_id: String) -> bool:
	return _defs.has(game_id)


## [id, how] for these command-line user args. Pure (tests call it with made-up arguments).
func pick(args: PackedStringArray, test_scene: bool, last: String) -> Array:
	for a in args:
		if a.begins_with("--game="):
			var g := a.substr(7).to_lower()
			if has_game(g):
				return [g, "cli"]
			push_warning("Game: unknown --game=%s (known: %s)" % [g, ", ".join(_defs.keys())])
	if test_scene or Array(args).any(func(a: String) -> bool: return a.begins_with("--world=") or a.begins_with("--talk=")):
		return [DEFAULT_GAME, "direct"]
	if last != "" and has_game(last) and _defs[last].playable:
		return [last, "last"]
	return [_first_playable(), "default"]


## True when the start should show the game selector (no --game, no direct start, not a test scene).
func wants_selector() -> bool:
	return picked_by == "last" or picked_by == "default"


## Makes `game_id` the current game, remembers it as the last choice (playable games only) and reloads the
## per-game settings of the autoloads. Returns false for an unknown id.
func select(game_id: String) -> bool:
	if not has_game(game_id):
		return false
	var changed := game_id != id
	_set_game(game_id)
	picked_by = "select"
	if def.playable:
		var cfg := ConfigFile.new()
		cfg.load(UserPaths.file("settings.cfg"))
		cfg.set_value("app", "last_game", game_id)
		cfg.save(UserPaths.file("settings.cfg"))
	if changed:
		Model3D.clear_cache()
		I18n.clear_cache()
		if is_instance_valid(GameState):
			GameState.load_settings()
		if is_instance_valid(Music):
			Music.set_track(def.music)
		game_changed.emit(game_id)
	return true


## Opens the current game's main scene.
func start() -> void:
	get_tree().change_scene_to_file(def.main_scene)


## Back to the game selector (Esc menu "Switch game").
func to_selector() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/game_select.tscn")


## This game's per-game settings file (user://<id>/settings.cfg).
func settings_path() -> String:
	return UserPaths.game_file("settings.cfg")


## Data path of the current game ("worlds/MONDE1.json" -> res://data/worlds/MONDE1.json for GE).
func data(rel: String) -> String:
	return def.data(rel)


## The current game's state object: the definition's `systems.state` script, created once per game and kept
## across scenes (AGE: AgeState, games/age/scripts/age_state.gd); a game without one (GE) gets the GameState
## autoload. `reset_state()` drops it (a new game builds a fresh one).
func state() -> Object:
	if _states.has(id):
		return _states[id]
	var s := def.system("state") if def else null
	var o: Object = s.new() if s is Script else GameState
	_states[id] = o
	return o


func reset_state() -> void:
	_states.erase(id)


func _set_game(game_id: String) -> void:
	id = game_id
	def = _defs.get(game_id)


func _scan() -> void:
	_defs.clear()
	for d in DirAccess.get_directories_at(GAMES_DIR):
		var p := GAMES_DIR + d + "/game.tres"
		if ResourceLoader.exists(p):
			var g = load(p)
			if g is GameDefinition and g.id != "":
				_defs[g.id] = g
	if not _defs.has(DEFAULT_GAME):
		push_error("Game: %s missing" % (GAMES_DIR + DEFAULT_GAME + "/game.tres"))


func _first_playable() -> String:
	for g in games():
		if g.playable:
			return g.id
	return DEFAULT_GAME


func _last_game() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(UserPaths.file("settings.cfg")) != OK:
		return ""
	return String(cfg.get_value("app", "last_game", ""))


static func _is_test_scene() -> bool:
	for a in OS.get_cmdline_args():
		if a.begins_with("res://tests/") and a.ends_with(".tscn"):
			return true
	return false
