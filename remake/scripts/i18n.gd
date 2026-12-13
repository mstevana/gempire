class_name I18n
extends RefCounted
## Language layer. "fr" and "de" are the original data versions B and E; "en" is the English
## translation in res://data/lang/en/, laid over the French (B) data at display time:
##   dialogue_DLG{p}.json   record id -> lines (same line split as the French record)
##   messages_MONDE{p}.json message index -> text (item names, NPC titles, script messages)
##   strings.json           refuse / no_target / out_of_range + remake UI strings ("ui")
##   PRESENT/INTER{1,2,4}/FINAL.txt  story texts
## Remake-only UI strings for fr/de live in res://data/lang/ui.json.
## The current language is GameState.language (persisted per game in user://<game>/settings.cfg, Game.settings_path).

## GE's languages; the current game's list is langs() (GameDefinition.languages).
const LANGS := ["fr", "de", "en"]
const LANG_NAMES := {"fr": "Français", "de": "Deutsch", "en": "English", "it": "Italiano", "es": "Español"}
## The current game's translation folder (GE: res://data/lang/).
static func dir() -> String:
	return Game.data("lang/")

## The remake's own UI strings (menus, options): the game's lang/ folder when it has them, else GE's
## (res://data/lang/: the shared UI text still lives in GE's data folder; AGE has none of its own).
static func ui_dir() -> String:
	var d := dir()
	return d if FileAccess.file_exists(d + "en/strings.json") else "res://data/lang/"

static var _cache := {}


## "fr" | "de" | "en".
static func language() -> String:
	return GameState.language


static func is_english() -> bool:
	return GameState.language == "en"


## Languages the current game offers (GameDefinition.languages; GE: fr, de, en).
static func langs() -> Array:
	return Array(Game.def.languages) if Game.def and not Game.def.languages.is_empty() else LANGS


## Original data version a language runs on (GameDefinition.data_versions): in GE German uses "E", French
## and English use "B".
static func data_version_for(lang: String) -> String:
	if Game.def and Game.def.data_versions.has(lang):
		return String(Game.def.data_versions[lang])
	return "E" if lang == "de" else "B"


static func _json(path: String) -> Dictionary:
	if _cache.has(path):
		return _cache[path]
	var d: Dictionary = {}
	if FileAccess.file_exists(path):
		var v = JSON.parse_string(FileAccess.get_file_as_string(path))
		if v is Dictionary:
			d = v
	_cache[path] = d
	return d


## English overlays apply only on top of the French data (version "B").
static func _overlay_active() -> bool:
	return is_english() and GameState.version == "B"


## Dialogue record lines: English for "en", else the record's own lines (fallback).
static func dialogue_lines(planet: int, record_id: int, fallback: Array) -> Array:
	if not _overlay_active():
		return fallback
	var recs: Dictionary = _json(dir() + "en/dialogue_DLG%d.json" % planet).get("records", {})
	var key := str(record_id)
	return recs[key] if recs.has(key) else fallback


## World message (MONDE{planet} messages[index]): English for "en", else fallback (the data's own text).
static func message(planet: int, index: int, fallback: String) -> String:
	if not _overlay_active():
		return fallback
	var msgs: Dictionary = _json(dir() + "en/messages_MONDE%d.json" % planet).get("messages", {})
	var key := str(index)
	return msgs[key] if msgs.has(key) else fallback


## Whole message list for a planet, localized (same length as `raw`).
static func messages(planet: int, raw: Array) -> Array:
	var out := []
	for i in raw.size():
		out.append(message(planet, i, raw[i]))
	return out


## Dialogue engine strings: "refuse", "no_target", "out_of_range".
static func dialogue_string(key: String, fallback: String) -> String:
	if not is_english():
		return fallback
	return str(_json(dir() + "en/strings.json").get(key, fallback))


## Remake UI string in the current language (falls back to English, then to the key).
static func ui(key: String) -> String:
	var d := ui_dir()
	var en: Dictionary = _json(d + "en/strings.json").get("ui", {})
	var lang := language()
	var s: String = en.get(key, key)
	if lang != "en":
		var t: Dictionary = _json(d + "ui.json").get(lang, {})
		if t.has(key):
			s = t[key]
	return keys(s) if s.contains("{key:") else s


## Replaces each `{key:<action>}` with the action's current key as printed on the user's layout
## (Controls.key_label), so hints follow rebinding and AZERTY/QWERTZ keyboards.
static func keys(s: String) -> String:
	var i := s.find("{key:")
	while i >= 0:
		var j := s.find("}", i)
		if j < 0:
			break
		var label: String = Controls.key_label(s.substr(i + 5, j - i - 5))
		s = s.substr(0, i) + label + s.substr(j + 1)
		i = s.find("{key:", i + label.length())
	return s


## Story text file (PRESENT, INTER1/2/4, FINAL) for the current language.
static func story_path(stem: String) -> String:
	if is_english():
		var p := dir() + "en/%s.txt" % stem
		if FileAccess.file_exists(p):
			return p
	return Game.data("text/%s%s.txt" % [stem, GameState.version])


## Drops the cached files (tests, or after editing the data at runtime).
static func clear_cache() -> void:
	_cache.clear()
