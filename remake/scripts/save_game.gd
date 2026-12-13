class_name SaveGame
extends RefCounted
## Save framework shared by the games: slots, files, the autosave rotation, the autosave toggle and the game /
## version check. The snapshot itself (capture / apply) is the current game's payload script,
## GameDefinition.systems["save"] (GE: games/ge/scripts/ge_save.gd, class GeSave), which declares VERSION and
## OLDEST_VERSION. Files: user://<game>/save_NN.json and user://<game>/autosave_N.json (UserPaths.game_file);
## every save carries "game" (the GameDefinition id) and "version" (the payload's format version).
## Saves without "game" were written before the per-game folders and are GE saves (moved by UserMigration).

const QUICK_SLOT := 0
## Autosave slots (remake QoL, README "Quality-of-life additions"): AUTO_FIRST.. AUTO_FIRST + AUTO_SLOTS - 1,
## files user://<game>/autosave_N.json, written in rotation (the oldest is replaced), read-only in the slot picker.
const AUTO_FIRST := 91
const AUTO_SLOTS := 3
## The game a save without a "game" field belongs to (saves from before the per-game folders).
const LEGACY_GAME := "ge"


## The current game's payload script (static capture / apply / VERSION / OLDEST_VERSION / level_of).
static func payload() -> Script:
	return Game.def.system("save")


static func path(slot: int) -> String:
	if is_auto(slot):
		return UserPaths.game_file("autosave_%d.json" % (slot - AUTO_FIRST + 1))
	return UserPaths.game_file("save_%02d.json" % slot)


static func exists(slot: int) -> bool:
	return FileAccess.file_exists(path(slot))


static func is_auto(slot: int) -> bool:
	return slot >= AUTO_FIRST and slot < AUTO_FIRST + AUTO_SLOTS


## Level (GE: planet) and time of a saved slot, {} if empty or unreadable (for the slot picker); `seq` orders autosaves.
static func meta(slot: int) -> Dictionary:
	var d := read(slot)
	if d.is_empty():
		return {}
	var level: int = payload().level_of(d)
	return {"planet": level, "level": level, "time": String(d.get("time", "")), "seq": int(d.get("auto_seq", 0))}


## Autosave slots that hold a save, newest first.
static func autosaves() -> Array:
	var found := []
	for s in range(AUTO_FIRST, AUTO_FIRST + AUTO_SLOTS):
		var m := meta(s)
		if not m.is_empty():
			found.append([int(m.seq), s])
	found.sort()
	found.reverse()
	return found.map(func(e): return e[1])


## The newest autosave slot, -1 if none.
static func latest_autosave() -> int:
	var a := autosaves()
	return -1 if a.is_empty() else int(a[0])


## Writes an autosave over the oldest (or an empty) autosave slot; returns the slot, -1 on failure.
static func write_autosave(main) -> int:
	var newest := 0
	var slot := -1
	var oldest := 0
	for s in range(AUTO_FIRST, AUTO_FIRST + AUTO_SLOTS):
		var m := meta(s)
		var seq := -1 if m.is_empty() else int(m.seq)  # an empty slot (-1) is used first
		newest = maxi(newest, seq)
		if slot < 0 or seq < oldest:
			slot = s
			oldest = seq
	var d := capture(main)
	d["auto_seq"] = newest + 1
	var f := FileAccess.open(path(slot), FileAccess.WRITE)
	if f == null:
		return -1
	f.store_string(JSON.stringify(d))
	return slot


## Options toggle "Autosave" (default on), saved in user://settings.cfg [game] autosave.
static var _autosave_on := -1


static func autosave_enabled() -> bool:
	if _autosave_on < 0:
		var cfg := ConfigFile.new()
		cfg.load(GameState.SETTINGS)
		_autosave_on = 1 if cfg.get_value("game", "autosave", true) else 0
	return _autosave_on == 1


static func set_autosave_enabled(on: bool) -> void:
	_autosave_on = 1 if on else 0
	var cfg := ConfigFile.new()
	cfg.load(GameState.SETTINGS)
	cfg.set_value("game", "autosave", on)
	cfg.save(GameState.SETTINGS)


## Snapshot of a running game: the payload's fields plus "game" and "version".
static func capture(main) -> Dictionary:
	var d: Dictionary = payload().capture(main)
	d["game"] = Game.id
	d["version"] = payload().VERSION
	return d


static func write(main, slot: int) -> bool:
	var f := FileAccess.open(path(slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(capture(main)))
	return true


## The save in `slot` if it belongs to the current game and its version is readable, else {}.
static func read(slot: int) -> Dictionary:
	if not exists(slot):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path(slot)))
	return d if d is Dictionary and accepts(d) else {}


## A save of the current game in a version its payload can read (a save without "game" is GE's).
static func accepts(d: Dictionary) -> bool:
	if String(d.get("game", LEGACY_GAME)) != Game.id:
		return false
	var v := int(d.get("version", 0))
	return v >= payload().OLDEST_VERSION and v <= payload().VERSION


## Applies a snapshot to the freshly built level (see the payload's apply).
static func apply(main, d: Dictionary) -> void:
	payload().apply(main, d)
