class_name AgeText
extends RefCounted
## The remake's own AGE texts (objective, journal, hints, level names) in the five AGE languages
## (games/age/data/lang/age_strings.json: key -> {en, fr, de, it, es}). English is the fallback, then the shared
## remake UI strings (I18n.ui), then the key itself.

const PATH := "res://games/age/data/lang/age_strings.json"

static var _doc := {}


static func doc() -> Dictionary:
	if _doc.is_empty() and FileAccess.file_exists(PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if d is Dictionary:
			_doc = d
	return _doc


static func has(key: String) -> bool:
	return doc().get("strings", {}).has(key)


## `key` in the current language (GameState.language), or in `lang`.
static func t(key: String, lang := "") -> String:
	var e: Dictionary = doc().get("strings", {}).get(key, {})
	if e.is_empty():
		return I18n.ui(key)
	var l := lang if lang != "" else I18n.language()
	return String(e.get(l, e.get("en", key)))


## The objective stages in story order and how many hints each has.
static func stages() -> Array:
	return doc().get("stages", [])


static func hint_count(stage: String) -> int:
	return int(doc().get("hints", {}).get(stage, 0))
