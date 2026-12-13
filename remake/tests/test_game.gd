extends Node
## The game layer (core): game definitions (GameDefinition, games/<id>/game.tres), the pick at start
## (--game=, direct starts, last choice), Game.select (per-game data, languages, settings, saves, music),
## the game selector scene, the save "game" / "version" check and the one-time move of the old GE user files
## into user://ge/ (UserMigration).
## Run: godot --headless --path . res://tests/test_game.tscn

var failures := 0
var checks := 0
## A script error that aborts part of the suite runs fewer checks: that fails too.
const MIN_CHECKS := 45


func _ready() -> void:
	await get_tree().process_frame
	_definitions()
	_ge_files()
	_pick()
	_saves_check()
	_per_game_settings()
	_migration()
	_migration_end_to_end()
	await _selector()
	_select_switch()
	_art_coverage_per_game()
	_game_actions()
	_export_filter()
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	Music.quit(failures)


func _check(what: String, ok: bool) -> void:
	checks += 1
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1


# ------------------------------------------------------------------ definitions

func _definitions() -> void:
	var ids := Game.games().map(func(d): return d.id)
	_check("definitions found in selector order: %s" % [ids], ids == ["ge", "age"])
	var ge: GameDefinition = Game.get_def("ge")
	var age: GameDefinition = Game.get_def("age")
	_check("GE: playable, main scene %s exists" % ge.main_scene,
		ge.playable and ResourceLoader.exists(ge.main_scene) and ge.title == "Galactic Empire" and ge.year == 1990)
	_check("AGE: playable (3D levels, free walk), main scene %s exists, stub kept" % age.main_scene,
		age.playable and ResourceLoader.exists(age.main_scene) and ResourceLoader.exists("res://games/age/scenes/age_stub.tscn"))
	_check("test run: current game ge, picked as a direct start (%s)" % Game.picked_by,
		Game.id == "ge" and Game.def == ge and Game.picked_by == "direct" and not Game.wants_selector())
	_check("GE languages %s = I18n.LANGS, default %s" % [ge.languages, ge.default_language],
		Array(ge.languages) == I18n.LANGS and I18n.langs() == I18n.LANGS and ge.default_language == "en")
	var dv_ok := true
	for l in I18n.LANGS:  # the definition reproduces the old rule (German E, French / English B)
		dv_ok = dv_ok and I18n.data_version_for(l) == ("E" if l == "de" else "B")
	_check("GE data versions %s" % [ge.data_versions], dv_ok)
	_check("AGE languages: 5 (A en .. E de)", age.languages.size() == 5 and age.data_versions.en == "A" and age.data_versions.de == "E")
	_check("formats: GE .3D v3 / .3DW v10 / 6-byte triggers, AGE v5 / v15 / 10-byte",
		int(ge.formats.model_version) == 3 and int(ge.formats.world_version) == 10 and int(ge.formats.trigger_size) == 6
		and int(age.formats.model_version) == 5 and int(age.formats.world_version) == 15 and int(age.formats.trigger_size) == 10)
	var vm := EventVM.new()
	vm.setup(null, {})
	_check("event VM: GE runs on the shared opcode table (no extension ops)", vm.oplen == EventVM.OPLEN and ge.event_ops_extra.is_empty())
	vm.free()
	var host: Script = ge.system("host")
	_check("rules: tick %.2f s / reach %d = the GE host's constants" % [ge.rules.tick_s, ge.rules.pickup_reach],
		host != null and is_equal_approx(float(ge.rules.tick_s), host.TICK) and int(ge.rules.pickup_reach) == int(host.REACH))
	var missing := []
	for role in ge.systems:
		if ge.system(role) == null:
			missing.append(role)
	_check("every GE system script loads (%d roles) %s" % [ge.systems.size(), missing], missing.is_empty() and ge.systems.size() >= 10)
	var cl_missing := []
	for role in ge.classic:
		if not FileAccess.file_exists(String(ge.classic[role])):
			cl_missing.append(role)
	_check("classic look per game: GE's %d parts exist %s, the cockpit framework builds the definition's (%s); AGE uses none of GE's" % [ge.classic.size(), cl_missing, ge.classic_part("cockpit").resource_path.get_file()],
		cl_missing.is_empty() and ge.classic.size() >= 6 and ge.classic_part("cockpit") == ClassicCockpit
		and not age.classic.values().any(func(p): return String(p) in ge.classic.values()))
	var save: Script = ge.system("save")
	_check("GE save payload: version %d, oldest %d" % [save.VERSION, save.OLDEST_VERSION],
		save == GeSave and save.VERSION == 2 and save.OLDEST_VERSION == 1 and SaveGame.payload() == GeSave)
	_check("art map: GE BADGE -> %s (exists), AGE -> its own folder (%s)" % [ge.art_scene("BADGE.3D"), age.art_scene("BADGE.3D")],
		ge.art_scene("BADGE.3D") == "res://art/badge.tscn" and ResourceLoader.exists(ge.art_scene("BADGE.3D"))
		and age.art_scene("BADGE.3D") == "res://games/age/art/badge.tscn")


## Every GE level resolves to existing files for both data versions.
func _ge_files() -> void:
	var ge: GameDefinition = Game.get_def("ge")
	var bad := []
	for lv in ge.levels:
		if not FileAccess.file_exists(ge.level_world(lv)):
			bad.append(ge.level_world(lv))
		for v in ["B", "E"]:
			if not FileAccess.file_exists(ge.level_logic(lv, v)):
				bad.append(ge.level_logic(lv, v))
			var dlg := ge.level_dialogue(lv, v)
			if dlg != "" and not FileAccess.file_exists(dlg):
				bad.append(dlg)
	_check("GE levels %s: world, logic (B, E), dialogue files exist %s" % [ge.levels.keys(), bad],
		bad.is_empty() and ge.levels.keys() == [1, 2, 4] and ge.start_level == 1 and ge.level_order == [1, 4, 2, 4])
	_check("planet 4 has no dialogue (DLG4 doesn't exist)", ge.level_dialogue(4, "B") == "" and DialogueDB.open(4, "B") == null
		and DialogueDB.open(1, "B") != null)
	_check("data paths: models %s, world %s" % [Model3D.model_dir(), ge.level_world(1)],
		Model3D.model_dir() == "res://data/models/" and ge.level_world(1) == "res://data/worlds/MONDE1.json"
		and I18n.dir() == "res://data/lang/" and Model3D.load_model("BADGE.3D") != null)


# ------------------------------------------------------------------ pick at start

func _pick() -> void:
	var cases := [
		# args, test scene, last game, want id, want how
		[["--game=age"], false, "", "age", "cli"],
		[["--game=GE"], true, "", "ge", "cli"],
		[["--sandbox", "--game=age", "--world=1"], false, "ge", "age", "cli"],
		[["--world=2"], false, "", "ge", "direct"],
		[["--talk=299"], false, "", "ge", "direct"],
		[[], true, "", "ge", "direct"],
		[[], false, "", "ge", "default"],
		[[], false, "ge", "ge", "last"],
		[[], false, "age", "age", "last"],
		[["--game=nope"], false, "", "ge", "default"],
	]
	var bad := []
	for c in cases:
		var got: Array = Game.pick(PackedStringArray(c[0]), c[1], c[2])
		if got != [c[3], c[4]]:
			bad.append("%s -> %s" % [c, got])
	# a game that isn't playable is never the remembered one
	var age: GameDefinition = Game.get_def("age")
	age.playable = false
	var got2: Array = Game.pick(PackedStringArray(), false, "age")
	age.playable = true
	if got2 != ["ge", "default"]:
		bad.append("unplayable last age -> %s" % [got2])
	_check("--game / direct start / last game pick (%d cases) %s" % [cases.size(), bad], bad.is_empty())


# ------------------------------------------------------------------ saves: game and version

func _write_slot(slot: int, d: Dictionary) -> void:
	var f := FileAccess.open(SaveGame.path(slot), FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


func _saves_check() -> void:
	_check("save files live in user://<game>/: %s" % SaveGame.path(3),
		SaveGame.path(3) == UserPaths.root() + "ge/save_03.json" and SaveGame.path(SaveGame.AUTO_FIRST) == UserPaths.root() + "ge/autosave_1.json")
	_write_slot(3, {"game": "ge", "version": 2, "planet": 4, "time": "t"})
	_write_slot(4, {"version": 2, "planet": 2, "time": "t"})  # written before the per-game folders: no "game"
	_write_slot(5, {"game": "age", "version": 2, "planet": 1})
	_write_slot(6, {"game": "ge", "version": GeSave.VERSION + 1, "planet": 1})
	_write_slot(7, {"game": "ge", "version": 0, "planet": 1})
	_check("read: own game ok (planet %s), no game field = GE ok, other game / too new / too old refused" % SaveGame.meta(3).get("planet"),
		int(SaveGame.meta(3).planet) == 4 and int(SaveGame.meta(3).level) == 4 and int(SaveGame.read(4).get("planet", 0)) == 2
		and SaveGame.read(5).is_empty() and SaveGame.read(6).is_empty() and SaveGame.read(7).is_empty())
	for s in [3, 4, 5, 6, 7]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path(s)))


# ------------------------------------------------------------------ settings

func _per_game_settings() -> void:
	var was := GameState.language
	GameState.set_language("de")
	var own := ConfigFile.new()
	own.load(Game.settings_path())
	var shared := ConfigFile.new()
	shared.load(GameState.SETTINGS)
	_check("language saved per game (%s): %s; not in the shared settings.cfg" % [Game.settings_path(), own.get_value("game", "language", "")],
		Game.settings_path() == UserPaths.root() + "ge/settings.cfg" and own.get_value("game", "language", "") == "de"
		and own.get_value("game", "data_version", "") == "E" and not shared.has_section_key("game", "language"))
	GameState.set_language("fr")
	GameState.load_settings()
	_check("load_settings reads it back (fr / B)", GameState.language == "fr" and GameState.version == "B")
	GameState.set_language(was)
	SaveGame.set_autosave_enabled(true)
	shared.load(GameState.SETTINGS)
	_check("shared settings (autosave) stay in the shared file", shared.get_value("game", "autosave", false) == true
		and Game.get_def("ge").is_game_setting("display", "cockpit") and not Game.get_def("ge").is_game_setting("display", "vsync"))


# ------------------------------------------------------------------ migration

func _put(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _migration() -> void:
	var root := UserPaths.root() + "legacy_root/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root + "ge"))
	var s1 := JSON.stringify({"version": 2, "planet": 2, "time": "2026-10-01T10:00:00", "items": [1.5, 2]})
	var a1 := JSON.stringify({"version": 1, "planet": 1, "auto_seq": 3})
	_put(root + "save_01.json", s1)
	_put(root + "save_08.json", "{\"version\": 2, \"planet\": 4}")
	_put(root + "autosave_1.json", a1)
	_put(root + "save_03.json", "{\"version\": 2, \"planet\": 1, \"old\": true}")
	_put(root + "ge/save_03.json", "{\"game\": \"ge\", \"version\": 2, \"planet\": 2}")  # a conflict: never overwritten
	_put(root + "notes.json", "{}")  # not a save
	var cfg := ConfigFile.new()
	cfg.set_value("game", "language", "de")
	cfg.set_value("game", "data_version", "E")
	cfg.set_value("game", "autosave", false)
	cfg.set_value("display", "cockpit", "classic")
	cfg.set_value("display", "vsync", false)
	cfg.set_value("audio", "music", false)
	cfg.set_value("assist", "hints", true)
	cfg.save(root + "settings.cfg")
	_check("legacy files found: %s" % [UserMigration.legacy_files(root)],
		UserMigration.legacy_files(root) == ["autosave_1.json", "save_01.json", "save_03.json", "save_08.json"])

	var r := UserMigration.run(root, Game.get_def("ge").game_settings)
	_check("moved %s, kept %s (conflict)" % [r.moved, r.kept],
		r.moved == ["autosave_1.json", "save_01.json", "save_08.json"] and r.kept == ["save_03.json"] and not r.skipped)
	_check("moved saves are byte-identical and gone from the root",
		FileAccess.get_file_as_string(root + "ge/save_01.json") == s1 and FileAccess.get_file_as_string(root + "ge/autosave_1.json") == a1
		and not FileAccess.file_exists(root + "save_01.json") and not FileAccess.file_exists(root + "autosave_1.json"))
	_check("the conflicting save is kept on both sides, untouched",
		FileAccess.get_file_as_string(root + "save_03.json").contains("\"old\"")
		and FileAccess.get_file_as_string(root + "ge/save_03.json").contains("\"game\"") and FileAccess.file_exists(root + "notes.json"))
	var own := ConfigFile.new()
	own.load(root + "ge/settings.cfg")
	var shared := ConfigFile.new()
	shared.load(root + "settings.cfg")
	_check("GE settings copied to ge/settings.cfg (language, data version, cockpit, hints; not vsync / music / autosave)",
		r.settings and own.get_value("game", "language", "") == "de" and own.get_value("game", "data_version", "") == "E"
		and own.get_value("display", "cockpit", "") == "classic" and own.get_value("assist", "hints", false) == true
		and not own.has_section_key("display", "vsync") and not own.has_section_key("audio", "music")
		and not own.has_section_key("game", "autosave"))
	_check("shared settings.cfg keeps everything and records layout 2",
		shared.get_value("display", "vsync", true) == false and shared.get_value("game", "language", "") == "de"
		and int(shared.get_value("app", "user_files", 0)) == UserMigration.LAYOUT)
	_put(root + "save_02.json", "{\"version\": 2, \"planet\": 1}")  # a file written later by an old build
	var r2 := UserMigration.run(root, Game.get_def("ge").game_settings)
	_check("runs once: a second start skips (%s)" % [r2], r2.skipped and r2.moved.is_empty() and FileAccess.file_exists(root + "save_02.json"))
	var fresh := UserPaths.root() + "fresh_root/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(fresh))
	var r3 := UserMigration.run(fresh, Game.get_def("ge").game_settings)
	_check("a new install is left untouched (no files, no marker)",
		r3.skipped and DirAccess.get_files_at(ProjectSettings.globalize_path(fresh)).is_empty()
		and DirAccess.get_directories_at(ProjectSettings.globalize_path(fresh)).is_empty())


## The real root: an old-layout save in user:// (this run's private root) becomes loadable from the GE slots.
func _migration_end_to_end() -> void:
	var root := UserPaths.root()
	var shared := ConfigFile.new()
	shared.load(root + "settings.cfg")
	var had := shared.has_section_key("app", "user_files")
	if had:  # this run already wrote settings.cfg (layout 2): pretend it is an old one
		shared.set_value("app", "user_files", 1)
		shared.save(root + "settings.cfg")
	var body := JSON.stringify({"version": 2, "planet": 2, "time": "old"})
	_put(root + "save_06.json", body)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path(6)))
	var r := UserMigration.run()
	_check("start-up migration of the real root: %s; slot 6 loads (planet %s)" % [r.moved, SaveGame.meta(6).get("planet")],
		r.moved == ["save_06.json"] and SaveGame.exists(6) and int(SaveGame.meta(6).get("planet", 0)) == 2
		and FileAccess.get_file_as_string(SaveGame.path(6)) == body and not FileAccess.file_exists(root + "save_06.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path(6)))


# ------------------------------------------------------------------ selector and switching

func _selector() -> void:
	var was: String = Game.picked_by
	Game.picked_by = "last"  # as a plain start: the selector shows instead of opening the game at once
	_check("a plain start wants the selector; --game / direct starts don't", Game.wants_selector())
	var sel: Node = load("res://scenes/game_select.tscn").instantiate()
	add_child(sel)
	await get_tree().process_frame
	Game.picked_by = was
	var ge_btn: Button = sel.buttons.get("ge")
	var age_btn: Button = sel.buttons.get("age")
	var texts := []
	if age_btn:
		for l in age_btn.find_children("*", "Label", true, false):
			texts.append(l.text)
	_check("selector: one card per game, GE focused, AGE shows '%s'" % [texts],
		sel.buttons.size() == 2 and ge_btn != null and age_btn != null and ge_btn.has_focus()
		and texts.any(func(t): return t.contains("Advanced Galactic Empire")))
	_check("the project starts on the selector", ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/game_select.tscn")
	sel.queue_free()
	var menu := PauseMenu.new()
	add_child(menu)
	await get_tree().process_frame
	var sw: Button = menu._buttons.get("menu_switch_game")
	var keys: Array = menu._buttons.keys()
	_check("Esc menu: '%s' (back to the selector) just above Quit" % (sw.text if sw else "?"),
		sw != null and sw.visible and sw.text == "Switch game" and keys.find("menu_switch_game") == keys.find("menu_quit") - 1)
	menu.queue_free()
	await get_tree().process_frame


func _select_switch() -> void:
	var shared := ConfigFile.new()
	shared.load(GameState.SETTINGS)
	var last_before = shared.get_value("app", "last_game", "")
	var changed := []
	Game.game_changed.connect(func(g): changed.append(g))
	_check("select(unknown) refused", not Game.select("nope") and Game.id == "ge")
	Game.select("age")
	shared.load(GameState.SETTINGS)
	_check("select(age): definition, data folder %s, languages %s, saves %s, settings %s, no music" % [Model3D.model_dir(), I18n.langs(), SaveGame.path(1), Game.settings_path()],
		Game.id == "age" and Game.def.id == "age" and Model3D.model_dir() == "res://games/age/data/models/"
		and I18n.langs().size() == 5 and SaveGame.path(1) == UserPaths.root() + "age/save_01.json"
		and Game.settings_path() == UserPaths.root() + "age/settings.cfg" and Music.track == "" and not Music.is_playing()
		and GameState.version == "A")
	_check("a playable game is remembered as the last game (was %s)" % last_before, shared.get_value("app", "last_game", "") == "age")
	Game.select("ge")
	shared.load(GameState.SETTINGS)
	_check("select(ge): back to GE data, music track, remembered as last game (%s)" % [changed],
		Game.id == "ge" and Model3D.model_dir() == "res://data/models/" and Music.track == Game.get_def("ge").music
		and shared.get_value("app", "last_game", "") == "ge" and changed == ["age", "ge"] and GameState.version == "B")


# ------------------------------------------------------------------ art coverage, game actions, export

## Every model of each game has remake art or is an explicit exception: GE fails on a gap (its table:
## scripts/art/art_coverage.gd, also checked with the assets in test_logic); AGE only REPORTS its gaps while its
## art is being made (games/age/scripts/age_art_coverage.gd, REPORT_ONLY).
func _art_coverage_per_game() -> void:
	var Cov = load("res://scripts/art/art_coverage.gd")
	var ge_missing := []
	for m in Cov.all_models():
		if Cov.covering(m) == "":
			ge_missing.append(m)
	_check("art coverage GE: every one of %d models has art or a declared exception (missing %s)" % [Cov.all_models().size(), ge_missing],
		ge_missing.is_empty() and Cov.all_models().size() > 150)
	var age_all := AgeArtCoverage.all_models()
	var age_missing := AgeArtCoverage.missing()
	print("  info AGE art coverage: %d of %d models covered; missing (%d): %s" % [age_all.size() - age_missing.size(),
		age_all.size(), age_missing.size(), ", ".join(age_missing)])
	_check("art coverage AGE: %d models listed%s" % [age_all.size(), " (report only while the AGE art is made)" if AgeArtCoverage.REPORT_ONLY else ""],
		age_all.size() > 200 and (AgeArtCoverage.REPORT_ONLY or age_missing.is_empty()))


## A game's own actions (Controls.GAME_ACTIONS: AGE's missile camera) appear only in that game's options / keys;
## GE's lists are unchanged.
func _game_actions() -> void:
	var was := Game.id
	_check("GE: the rebindable actions are the shared list (no AGE action)", Game.id == "ge"
		and Controls.rebindable_actions() == Controls.REBINDABLE and not Controls.for_game("missile_camera"))
	Game.select("age")
	var age_list := Controls.rebindable_actions()
	_check("AGE: the shared list + missile_camera (T, pad LT + A)", age_list.back() == "missile_camera"
		and age_list.size() == Controls.REBINDABLE.size() + 1 and Controls.for_game("missile_camera")
		and Controls.default_pad("missile_camera") == Controls.PAD_COMBO + JOY_BUTTON_A
		and Controls.key_of("missile_camera") is InputEventKey and Controls.key_of("missile_camera").physical_keycode == KEY_T)
	Game.select(was)


## export_presets.cfg (Windows Desktop): the include filter takes every data file Godot does not import (the
## original formats the loaders read with FileAccess: JSON, .3D / .3DB, .idx, .IMD, .txt, .RXY, .CMP, .LET, .ASK).
func _export_filter() -> void:
	var cfg := ConfigFile.new()
	var ok := cfg.load("res://export_presets.cfg") == OK
	var inc := String(cfg.get_value("preset.0", "include_filter", "")) if ok else ""
	var pats := []
	for p in inc.split(","):
		if p.strip_edges() != "":
			pats.append(p.strip_edges())
	var missing := {}
	var stack := ["res://data/", "res://games/", "res://cockpit/"]
	while not stack.is_empty():
		var d: String = stack.pop_back()
		if FileAccess.file_exists(d + ".gdignore"):
			continue  # not part of the project (screenshots)
		for sub in DirAccess.get_directories_at(d):
			stack.append(d + sub + "/")
		for f in DirAccess.get_files_at(d):
			var ext := f.get_extension()
			if ext in ["import", "uid", "gd", "tscn", "tres", "res", "scn", "gdshader", "py", "md", "dot", "gdignore"]:
				continue
			if ResourceLoader.exists(d + f) and FileAccess.file_exists(d + f + ".import"):
				continue  # imported (textures, sounds)
			var hit := false
			for p in pats:
				if f.matchn(p) or (d + f).matchn(p):
					hit = true
					break
			if not hit:
				missing[ext] = d + f
	_check("export_presets.cfg: Windows Desktop preset, the include filter covers every non-imported data file (%s; missing %s)" % [inc, missing],
		ok and String(cfg.get_value("preset.0", "platform", "")) == "Windows Desktop" and missing.is_empty())

