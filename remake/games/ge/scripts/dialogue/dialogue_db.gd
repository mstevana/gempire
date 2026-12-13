class_name DialogueDB
extends RefCounted
## Loads DLG{planet}{version}.json (exported by reveng ge/tools/dialogue.py).
## Lookup rule (17E4 module): first variant in priority order whose npc_type matches (or is any)
## and whose cell matches (or is any).

var data: Dictionary
var records: Array
var model: Dictionary
var planet := 0


static func open(planet: int, version: String) -> DialogueDB:
	var path := Game.def.level_dialogue(planet, version)  # "" for a planet without dialogue (4)
	if not FileAccess.file_exists(path):
		return null
	var db := DialogueDB.new()
	db.data = JSON.parse_string(FileAccess.get_file_as_string(path))
	db.records = db.data.records
	db.model = db.data.model
	db.planet = int(db.data.get("planet", planet))
	return db


## Display lines of a record in the current language (English overlay by record id, see I18n).
func lines_of(rec: Dictionary) -> Array:
	var fallback: Array = rec.get("lines", [])
	if rec.is_empty() or not rec.has("id"):
		return fallback
	return I18n.dialogue_lines(planet, int(rec.id), fallback)


func find(scene: int, cell: int, step: int, npc_type: int) -> Dictionary:
	var sc: Dictionary = data.scenes.get(str(scene), {})
	var st: Dictionary = sc.get(str(step), {})
	for v in st.get("variants", []):
		var t = v.npc_type
		var c = v.cell
		if (t == null or int(t) == npc_type) and (typeof(c) == TYPE_STRING or int(c) == cell):
			return records[int(v.record)]
	return {}


func group_of(npc_type: int) -> int:
	for g in data.npc_groups:
		if npc_type in g.npc_types.map(func(x): return int(x)):
			return int(g.id)
	return 0


func mood_delta(group: int, button: int, a: int, p: int) -> Vector2i:
	var q := ("A<6," if a < 6 else "A>=6,") + ("P<6" if p < 6 else "P>=6")
	var d: Dictionary = data.npc_groups[group].mood_deltas_after_player_line[str(button)][q]
	return Vector2i(int(d.dA), int(d.dP))


func head_for(npc_type: int) -> Dictionary:
	return data.npc_types.get(str(npc_type), {}).get("head", {})
