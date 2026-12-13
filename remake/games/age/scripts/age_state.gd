class_name AgeState
extends RefCounted
## Advanced Galactic Empire's game state, separate from GE's `GameState` autoload (README "Structure", AGE).
## One instance per run, reached with `Game.state()` (GameDefinition `systems.state` of games/age/game.tres; for
## GE `Game.state()` is the GameState autoload). It outlives level scenes: the 3D host (age_main.gd), the 2D
## rooms and the event VM all read and write the same object, and a level change (EXTERN 4/5) keeps it.
##
## What it holds (reveng age/docs/format_level_dat.md §8, "Saves"):
##   * the current level ("M1_00") and its logic data (levels/M?_??.json: triggers, script bytes, NPCs,
##     strings) with `messages` resolved to the current language, so `EventVM.setup(host, level_data)` works;
##   * the GLOBAL item table (ALL.json, 96 records): items live across levels (home level/object, current
##     level, in the inventory), unlike GE's per-planet tables;
##   * the 100 global variables gvar 1..100 ([0x24EB + n]: IF_VAR / INC_VAR with x > 0, SET_GVAR, EXTERN 6);
##   * the stash (op STASH/UNSTASH, 50 items), the time of day (clock 0..359, new game 90), the re-entry code
##     (SET_ENTRY), the sky / ground flash colours (PALETTE 21/22) and the view mode;
##   * the per-level cache: the original keeps ONE level in SAVED.GAM (EXTERN 4 writes it, re-entering that
##     level reads it back); the remake keeps a snapshot per level visited (`cache`), keyed by level name.
##     What a snapshot contains is up to the host that writes it (`cache_level`); AgeState only stores it.
##
## API for the other AGE systems (event VM ops 0x27..0x4A, travel, rooms, HUD):
##   level, level_code(), level_data, load_level(name) -> Dictionary, message(i), global_message(i)
##   items, item(i), item_name(i), player_items(), items_in_level(code), item_for_object(obj_index),
##   put_item(i) (ITEM_PUT), take_item(i) (ITEM_TAKE), npc_holds(i)
##   get_var(n), set_var(n, v), inc_var(n); stash_items(first, last), unstash()
##   clock, night_weight(), set_clock(t), tick_clock()
##   reentry_code, cache_level(name, snapshot), cached(name) -> Dictionary, has_cache(name)
##   goto_level(name, cache_current) -> emits travel_requested (the host changes scene)
##   new_game(), to_dict(), from_dict(d)
## Signals: var_changed(n, value), item_changed(i), level_loaded(name), travel_requested(name, cache_current),
## clock_changed(t).

signal var_changed(n: int, value: int)
signal item_changed(i: int)
signal level_loaded(level: String)
signal travel_requested(level: String, cache_current: bool)
signal clock_changed(t: int)

## Save-format version of `to_dict()` (the remake's, not the original's 9).
const VERSION := 1
const GVARS := 100
const STASH_MAX := 50
## Default start level ([0x245C] = 3, 10C3:0030): the arrival room.
const START_LEVEL := "M3_00"
## Time of day of a new game (full daylight) and its length: one clock step = 32 x 45 ms (1DEE:0F78..0FC1).
const CLOCK_START := 90
const CLOCK_STEP_S := 1.44
## "No item" in NPC records (held_item 99), as GE.
const NO_ITEM := 99

## Current level name ("M1_00") and its logic file (levels/<name>.json), messages in the current language.
var level := ""
var level_data := {}
## ALL.json as loaded (item_fields, id_ranges, sounds, messages per language).
var all_data := {}
## The global item table. Each item: the ALL.json record (index, names, class, sound, kind, charge, damage,
## home_level, home_obj, level, model...) plus the runtime fields:
##   name (current language), holder (class; +10 = held by an NPC, as GE), in_inventory (0/1),
##   world_obj (3DW object index in the current level, -1 = none), level (level code where it lies).
var items: Array = []
## Global variables, index 1..GVARS (0 unused). Bytes in the original.
var gvars := PackedInt32Array()
## Stashed (confiscated) item indexes (op 0x30, max 50).
var stash: Array = []
## Time of day [0x96F] 0..359 and the remake's sub-step accumulator.
var clock := CLOCK_START
var _clock_acc := 0.0
## Re-entry code [0x25DA] (SET_ENTRY): fired as an action on the world when a cached level is re-entered.
var reentry_code := 0
## Sky / ground flash overrides (PALETTE 21 / 22): [index, r, g, b] or [] when off (0xFF).
var sky_flash: Array = []
var ground_flash: Array = []
## View mode [0x2832] (VIEW_MODE) and the key-0 AT timer switch [0x280C] (SET_GLOBAL_TIMERS); saved.
var view_mode := 0
var global_timers := 0
## Level name -> snapshot written by the host when it leaves a level with EXTERN 4 (cache_level).
var cache := {}
## The level the player came from (for re-entry and the travel graph checks).
var previous_level := ""


func _init() -> void:
	gvars.resize(GVARS + 1)
	_load_all()


# ------------------------------------------------------------------ levels

## "M1_00" -> 100 (planet digit * 100 + sub-level), the code the original stores (home_level, level).
static func level_code_of(name: String) -> int:
	if name.length() < 5 or not name.begins_with("M"):
		return -1
	return int(name.substr(1, 1)) * 100 + int(name.substr(3, 2))


## 100 -> "M1_00".
static func level_name_of(code: int) -> String:
	return "M%d_%02d" % [code / 100, code % 100]


func level_code() -> int:
	return level_code_of(level)


## Reads a level's logic file and makes it the current level. Returns the data ({} if the level has no DAT,
## e.g. the stand-alone scene M2_09). The `messages` field is the current language's list (EventVM.setup reads
## it as GE's); `messages_all` keeps the per-language dict. Items lying in this level get their world object.
func load_level(name: String) -> Dictionary:
	if level != "" and level != name:
		previous_level = level
	level = name
	level_data = read_level(name)
	_bind_items_to_level()
	guard_palace_dead_end()
	level_loaded.emit(name)
	return level_data


## A level's logic data without making it current ({} if missing).
static func read_level(name: String) -> Dictionary:
	var path := level_logic_path(name)
	if path == "" or not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		return {}
	d["messages_all"] = d.get("messages", {})
	d["messages"] = _lang_list(d.messages_all)
	d["_version"] = _letter()
	return d


## Path of a level's logic file: the definition's levels[name].logic, else levels/<name>.json.
static func level_logic_path(name: String) -> String:
	var lv: Dictionary = Game.get_def("age").levels.get(name, {}) if Game.get_def("age") else {}
	var rel := String(lv.get("logic", "levels/%s.json" % name))
	return Game.get_def("age").data(rel) if rel != "" else ""


## Asks the host to change level (EXTERN 4 = cache the current level first, 5 = no cache). The host owns the
## scene change; it calls load_level when the new level is built.
func goto_level(name: String, cache_current: bool) -> void:
	travel_requested.emit(name, cache_current)


func cache_level(name: String, snapshot: Dictionary) -> void:
	cache[name] = snapshot


func has_cache(name: String) -> bool:
	return cache.has(name)


func cached(name: String) -> Dictionary:
	return cache.get(name, {})


# ------------------------------------------------------------------ strings

## The current data language letter (A en, B fr, C it, D es, E de): GameState.version, set from the language
## through GameDefinition.data_versions.
static func _letter() -> String:
	var v := String(GameState.version) if is_instance_valid(GameState) else "A"
	return v if v in ["A", "B", "C", "D", "E"] else "A"


static func _lang_list(by_lang) -> Array:
	if by_lang is Array:
		return by_lang
	if not by_lang is Dictionary:
		return []
	return by_lang.get(_letter(), by_lang.get("A", []))


## Level string i (the level's own table) in the current language.
func message(i: int) -> String:
	var m: Array = level_data.get("messages", [])
	return String(m[i]) if i >= 0 and i < m.size() else ""


## Global string i (ALL_<L>) in the current language.
func global_message(i: int) -> String:
	var m := _lang_list(all_data.get("messages", {}))
	return String(m[i]) if i >= 0 and i < m.size() else ""


## Re-derives the language-dependent fields after a language change.
func relocalize() -> void:
	if not level_data.is_empty():
		level_data["messages"] = _lang_list(level_data.get("messages_all", {}))
		level_data["_version"] = _letter()
	var l := _letter()
	for it in items:
		var names: Dictionary = it.get("names", {})
		it["name"] = String(names.get(l, names.get("A", "")))


# ------------------------------------------------------------------ items

func _load_all() -> void:
	var def := Game.get_def("age")
	var path := def.data("levels/ALL.json") if def else ""
	all_data = {}
	if path != "" and FileAccess.file_exists(path):
		var d = JSON.parse_string(FileAccess.get_file_as_string(path))
		if d is Dictionary:
			all_data = d
	_reset_items()


func _reset_items() -> void:
	items.clear()
	for r in all_data.get("items", []):
		var it: Dictionary = r.duplicate(true)
		it["index"] = int(r.index)
		it["holder"] = int(r["class"])
		it["in_inventory"] = int(r.get("in_player_inventory", 0))
		it["world_obj"] = -1
		it["level"] = int(r.get("level", r.get("home_level", -1)))
		it["home_level"] = int(r.get("home_level", -1))
		it["home_obj"] = int(r.get("home_obj", -1))
		it["kind"] = int(r.get("kind", 0))
		it["charge"] = int(r.get("charge", 0))
		it["sound"] = int(r.get("sound", 0))
		it["damage"] = int(r.get("damage", 0))
		items.append(it)
	relocalize()


## Items whose current level is this one and that are not carried get their placeholder object: the home
## object when the item is at home, else none yet (-1; the host places it).
func _bind_items_to_level() -> void:
	var code := level_code()
	for it in items:
		it.world_obj = -1
		if int(it.level) == code and int(it.in_inventory) == 0 and int(it.home_level) == code:
			it.world_obj = int(it.home_obj)


func item(i: int) -> Dictionary:
	return items[i] if i >= 0 and i < items.size() else {}


func item_name(i: int) -> String:
	return String(item(i).get("name", ""))


## Carried by the player (not held by an NPC).
func player_items() -> Array:
	return items.filter(func(it): return int(it.in_inventory) != 0 and int(it.holder) < 10)


## Items lying in level `code` (not carried).
func items_in_level(code: int) -> Array:
	return items.filter(func(it): return int(it.level) == code and int(it.in_inventory) == 0)


## The item whose placeholder is object `obj_index` of the current level, {} if none.
func item_for_object(obj_index: int) -> Dictionary:
	for it in items:
		if int(it.world_obj) == obj_index and int(it.in_inventory) == 0:
			return it
	return {}


func npc_holds(i: int) -> bool:
	return int(item(i).get("holder", 0)) >= 10


## ITEM_PUT (op 0x16, 1631:10D0): the item goes to the inventory; an NPC holding it loses it.
func put_item(i: int) -> void:
	var it := item(i)
	if it.is_empty():
		return
	if int(it.holder) >= 10:
		it.holder = int(it.holder) - 10
	it.in_inventory = 1
	item_changed.emit(i)


## ITEM_TAKE (op 0x17, 1631:11A7): the item leaves the inventory and lies in the current level (the host shows
## its object at the player).
func take_item(i: int) -> void:
	var it := item(i)
	if it.is_empty():
		return
	it.in_inventory = 0
	it.level = level_code()
	item_changed.emit(i)


## STASH (op 0x30): inventory items first..last are confiscated into the stash (max 50).
func stash_items(first: int, last: int) -> Array:
	var taken := []
	for i in range(first, last + 1):
		var it := item(i)
		if it.is_empty() or int(it.in_inventory) == 0 or int(it.holder) >= 10 or stash.size() >= STASH_MAX:
			continue
		it.in_inventory = 0
		stash.append(i)
		taken.append(i)
		item_changed.emit(i)
	return taken


## UNSTASH (op 0x31): every stashed item comes back.
func unstash() -> Array:
	var back := stash.duplicate()
	for i in back:
		var it := item(int(i))
		if not it.is_empty():
			it.in_inventory = 1
			item_changed.emit(int(i))
	stash.clear()
	return back


# ------------------------------------------------------------------ global variables

func get_var(n: int) -> int:
	return gvars[n] if n >= 1 and n <= GVARS else 0


## Bytes in the original: values wrap to 0..255.
func set_var(n: int, v: int) -> void:
	if n < 1 or n > GVARS:
		return
	gvars[n] = v & 0xFF
	var_changed.emit(n, gvars[n])


func inc_var(n: int) -> void:
	set_var(n, get_var(n) + 1)


## Remake choice (user decision 2026-10-11, all looks: a game-logic fix): the original's dead end. Between the
## church's second visit (M6_04 label 115: gvar23 = 2, gvar22 = 4) and Lonasi's proposition (M6_02 label 136:
## gvar23 = 3) an arrest (M1_00 label 15: gvar22 6 / 3) ends in M6_02 with gvar22 = 2 (label 112's code / label 3),
## and only label 115 (needs gvar23 1) sets 4 again: the palace never offers the proposition. gvar23 = 2 with
## gvar22 = 2 occurs only in that state (the palace is entered with gvar22 4 -> click action 54 until the
## proposition), so when a level loads (a travel or a loaded save) in it, gvar22 goes back to 4. The arrest
## chain itself (gvar22 6 / 3, M6_02, prison, interrogation) runs unchanged; with any other gvar23 nothing changes.
## Returns true when it repaired.
func guard_palace_dead_end() -> bool:
	if get_var(23) == 2 and get_var(22) == 2:
		set_var(22, 4)
		return true
	return false


# ------------------------------------------------------------------ time of day

## Night weight w 0..32 of the clock (1DEE:0BDD): day 17..163 (0), dusk 164..196 (0 -> 32), night 197..343 (32),
## dawn 344..16 (32 -> 0). daynight.json `night_weight.by_clock` holds the same table.
static func night_weight_of(t: int) -> int:
	t = posmod(t, 360)
	if t >= 17 and t <= 163:
		return 0
	if t >= 164 and t <= 196:
		return t - 164
	if t >= 197 and t <= 343:
		return 32
	return 360 + 16 - t if t >= 344 else 16 - t


func night_weight() -> int:
	return night_weight_of(clock)


func set_clock(t: int) -> void:
	clock = posmod(t, 360)
	clock_changed.emit(clock)


## Advances the clock by real time (one step every CLOCK_STEP_S seconds of play).
func tick_clock(delta: float) -> void:
	_clock_acc += delta
	while _clock_acc >= CLOCK_STEP_S:
		_clock_acc -= CLOCK_STEP_S
		set_clock(clock + 1)


# ------------------------------------------------------------------ new game / saves

func new_game() -> void:
	level = ""
	previous_level = ""
	level_data = {}
	gvars = PackedInt32Array()
	gvars.resize(GVARS + 1)
	stash.clear()
	cache.clear()
	clock = CLOCK_START
	_clock_acc = 0.0
	reentry_code = 0
	sky_flash = []
	ground_flash = []
	view_mode = 0
	global_timers = 0
	_reset_items()
	# AGE gameplay: the stats and the selector start anew too (games/age/scripts/gameplay/)
	if has_meta("age_stats"):
		get_meta("age_stats").reset()
	if has_meta("age_selector"):
		get_meta("age_selector").reset()


## Everything above as plain data (the AGE save payload builds on this).
func to_dict() -> Dictionary:
	var its := []
	for it in items:
		its.append({"index": it.index, "holder": it.holder, "in_inventory": it.in_inventory, "level": it.level,
			"world_obj": it.world_obj, "charge": it.charge})
	return {"version": VERSION, "level": level, "previous_level": previous_level, "items": its,
		"gvars": Array(gvars), "stash": stash.duplicate(), "clock": clock, "reentry_code": reentry_code,
		"sky_flash": sky_flash.duplicate(), "ground_flash": ground_flash.duplicate(), "view_mode": view_mode,
		"global_timers": global_timers, "cache": cache.duplicate(true)}


func from_dict(d: Dictionary) -> void:
	new_game()
	for s in d.get("items", []):
		var it := item(int(s.index))
		if it.is_empty():
			continue
		for k in ["holder", "in_inventory", "level", "world_obj", "charge"]:
			if s.has(k):
				it[k] = int(s[k])
	var g: Array = d.get("gvars", [])
	for n in mini(g.size(), GVARS + 1):
		gvars[n] = int(g[n])
	stash = Array(d.get("stash", [])).map(func(x): return int(x))
	clock = int(d.get("clock", CLOCK_START))
	reentry_code = int(d.get("reentry_code", 0))
	sky_flash = d.get("sky_flash", [])
	ground_flash = d.get("ground_flash", [])
	view_mode = int(d.get("view_mode", 0))
	global_timers = int(d.get("global_timers", 0))
	cache = d.get("cache", {})
	previous_level = String(d.get("previous_level", ""))
	level = String(d.get("level", ""))
	guard_palace_dead_end()   # a save made in the original's dead end (remake choice above)
