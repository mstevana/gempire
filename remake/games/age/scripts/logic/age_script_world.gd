class_name AgeScriptWorld
extends WorldLoader
## The object/zone state of an AGE level without any 3D nodes: what the event VM and the behaviour VM need
## (object index, id, model name, position and matrix in original units, visibility, var byte), built from an
## exported .3DW JSON (`reveng age/export/worlds/M?_??.json`, format age-world v15). The AGE host can drive
## the scripts on its real WorldLoader instead (AgeLevelRuntime.setup takes either); this one is used headless
## (tests, the per-level state cache) and by any host that has no 3D world for a level (2D rooms).
##
## Load-time rules (116C:1E2C..1F5C, 2D24): every object is present (the models' flag word, OR'd into the
## instance flags, always holds 0x8000), except the first object with id 1, the player's own FORMEC ("Moi"),
## which is hidden; collision is the grid's business (SOLID_ON/OFF), so `solid` starts false here.

## Index of the player's object (first id 1), -1 if the world has none ("Moi introuvable." in the original).
var player_index := -1
## Sequences {id, first_key, count} and keyframes {pos, matrix, w1E} (camera / object flight paths).
var sequences: Array = []
var keyframes: Array = []


func load_age(d: Dictionary) -> void:
	data = d
	name = String(d.get("_name", "AgeWorld"))
	objects.clear()
	zones.clear()
	player_index = -1
	for o in d.get("objects", []):
		var wo := WorldObj.new()
		wo.index = int(o.index)
		wo.id = int(o.id)
		wo.model_name = String(o.get("model", ""))
		wo.pos = Vector3(o.pos[0], o.pos[1], o.pos[2])
		wo.m = _orig_basis(o)
		wo.init_pos = wo.pos
		wo.init_m = wo.m
		wo.solid = false
		if wo.id == 1 and player_index < 0:
			player_index = wo.index
			wo.hidden = true
		objects.append(wo)
	for z in d.get("zones", []):
		zones.append({"x1": int(z.x1), "z1": int(z.z1), "x2": int(z.x2), "z2": int(z.z2), "id": int(z.id)})
	sequences = d.get("sequences", [])
	keyframes = d.get("keyframes", [])
	if not data.has("scripts"):
		data["scripts"] = []


## The world header's view range (+0x28): the actor activity range and the EV/AT proximity box.
func view_range() -> int:
	return int(data.get("header", {}).get("view_range", 20000))


func player_obj() -> WorldObj:
	return objects[player_index] if player_index >= 0 and player_index < objects.size() else null


## Original-space Basis of a keyframe / object matrix (s16, 16384 = 1).
static func basis_of(m: Array) -> Basis:
	var cols := []
	for c in 3:
		cols.append(Vector3(m[0][c], m[1][c], m[2][c]) / 16384.0)
	return Basis(cols[0], cols[1], cols[2])
