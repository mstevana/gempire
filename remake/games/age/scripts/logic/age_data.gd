class_name AgeData
extends RefCounted
## AGE data files for the script layer (levels, worlds, ALL.json, DIALOG?.json, travel graph).
## Reads `games/age/data/<rel>` (the game's data_dir, filled by the export copy) and falls back to the staging
## export `../reveng age/export/<rel>` beside the project while the copy is not there yet (development only:
## the fallback is an absolute path outside res://, so an exported build must ship games/age/data/).
## Every file is parsed once and cached (clear() drops the cache).

const DATA_DIR := "res://games/age/data/"
const STAGING_REL := "../reveng age/export/"

static var _cache := {}


## Absolute or res:// path of a data file, "" if it exists nowhere.
static func path(rel: String) -> String:
	var p := DATA_DIR + rel
	if FileAccess.file_exists(p):
		return p
	var s := ProjectSettings.globalize_path("res://").path_join(STAGING_REL + rel).simplify_path()
	return s if FileAccess.file_exists(s) else ""


## Parsed JSON of a data file (cached), {} when missing.
static func json(rel: String) -> Variant:
	if _cache.has(rel):
		return _cache[rel]
	var p := path(rel)
	var v: Variant = {}
	if p != "":
		v = JSON.parse_string(FileAccess.get_file_as_string(p))
		if v == null:
			push_error("AgeData: bad JSON %s" % p)
			v = {}
	_cache[rel] = v
	return v


static func clear() -> void:
	_cache.clear()


## "M1_00" for planet 1 sub 0.
static func level_name(planet: int, sub: int) -> String:
	return "M%d_%02d" % [planet, sub]


## [planet, sub] from "M1_00" or a level code (101).
static func parse_level(level) -> Array:
	if level is String:
		var s: String = level
		return [int(s.substr(1, 1)), int(s.substr(3, 2))]
	return [int(level) / 100, int(level) % 100]


static func level(name: String) -> Dictionary:
	return json("levels/%s.json" % name)


static func world(name: String) -> Dictionary:
	return json("worlds/%s.json" % name)


static func all_dat() -> Dictionary:
	return json("levels/ALL.json")


static func dialogue(letter: String) -> Dictionary:
	return json("dialogue/DIALOG%s.json" % letter)


static func travel_graph() -> Dictionary:
	return json("levels/travel_graph.json")


static func opcodes() -> Dictionary:
	return json("levels/opcodes.json")


## The 14 level names in file order.
static func level_names() -> Array:
	var g: Dictionary = travel_graph()
	return g.get("levels", [])
