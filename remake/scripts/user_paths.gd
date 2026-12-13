class_name UserPaths
extends RefCounted
## Where the app keeps its user files: shared ones (settings.cfg, controls.cfg) in the root, each game's own
## (save_NN.json, autosave_N.json, its settings.cfg) in <root><game>/ (game_file). Normally user:// itself. When the run was started on a scene under res://tests/ (every test suite and
## *_shot tool), the files live in a private folder user://test_runs/<scene>_<pid>/ instead, which starts
## empty (default settings) and is deleted when the run ends (GameState._exit_tree), so a test run never reads
## or changes the player's own files and suites run in parallel cannot see each other's saves or settings.
## Folders left by a crashed / killed run are swept by a later test run once they are 6 hours old.
## `-- --sandbox` does the same for any run (e.g. a windowed check of a planet that must not autosave over the
## player's autosaves).

const TEST_RUNS := "user://test_runs/"
const MARKER := "run.txt"
const STALE_S := 6 * 3600

static var _root := ""


## The folder of the user files, ending in "/".
static func root() -> String:
	if _root == "":
		_root = "user://"
		var scene := _test_scene()
		if scene != "":
			_sweep_stale()
			_root = TEST_RUNS + "%s_%d/" % [scene, OS.get_process_id()]
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_root))
			var f := FileAccess.open(_root + MARKER, FileAccess.WRITE)
			if f:
				f.store_string(" ".join(OS.get_cmdline_args()))
	return _root


## The path of shared user file `name` ("settings.cfg", "controls.cfg"...).
static func file(name: String) -> String:
	return root() + name


## The folder of one game's user files (saves, its own settings), ending in "/"; created on first use.
## `game` defaults to the current game (Game.id).
static func game_dir(game := "") -> String:
	var g := game if game != "" else Game.id
	var d := root() + g + "/"
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(d)):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))
	return d


## The path of a game's user file ("save_03.json", "settings.cfg"): user://<game>/<name>.
static func game_file(name: String, game := "") -> String:
	return game_dir(game) + name


## True when this run is a test suite or tool (user files redirected).
static func is_test_run() -> bool:
	return root() != "user://"


## True for a windowed run started by a tool or agent (a res://tests/ scene, `--sandbox`, `--background`, or ANY
## run launched from a Claude Code shell, which sets the CLAUDECODE environment variable; not headless): the window
## opens off-screen without taking focus, stays windowed, and the mouse is never captured, hidden or moved
## (Display.mouse), so agent runs don't disturb the person at the computer (user directive, README "Run").
## `-- --foreground` opts out (e.g. a manual check the user asked to see).
static func is_background() -> bool:
	var args := OS.get_cmdline_user_args()
	var by_agent := is_test_run() or "--background" in args or OS.get_environment("CLAUDECODE") != ""
	return by_agent and DisplayServer.get_name() != "headless" and not "--foreground" in args


## Removes this run's private folder (test runs only).
static func cleanup() -> void:
	if is_test_run():
		_remove_dir(ProjectSettings.globalize_path(_root))


## Basename of the res://tests/ scene this run was started on ("sandbox" for `--sandbox`), or "".
static func _test_scene() -> String:
	for a in OS.get_cmdline_args():
		if a.begins_with("res://tests/") and a.ends_with(".tscn"):
			return a.get_file().get_basename()
	return "sandbox" if "--sandbox" in OS.get_cmdline_user_args() else ""


static func _sweep_stale() -> void:
	var base := ProjectSettings.globalize_path(TEST_RUNS)
	if not DirAccess.dir_exists_absolute(base):
		return
	# OS.is_process_running only knows this process's own children, so a folder is stale by age instead:
	# its marker was written more than STALE_S ago (no suite runs that long).
	var now := int(Time.get_unix_time_from_system())
	for d in DirAccess.get_directories_at(base):
		var marker := base.path_join(d).path_join(MARKER)
		if FileAccess.file_exists(marker) and now - int(FileAccess.get_modified_time(marker)) > STALE_S:
			_remove_dir(base.path_join(d))


static func _remove_dir(abs_path: String) -> void:
	if not DirAccess.dir_exists_absolute(abs_path):
		return
	for f in DirAccess.get_files_at(abs_path):
		DirAccess.remove_absolute(abs_path.path_join(f))
	for d in DirAccess.get_directories_at(abs_path):
		_remove_dir(abs_path.path_join(d))
	DirAccess.remove_absolute(abs_path)
