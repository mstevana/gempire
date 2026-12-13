class_name AgeArtCoverage
extends RefCounted
## Which AGE model (games/age/data/models/*.3D: polygon and sprite models) has its remake art (the user decision
## "every model has remake art" carried over from GE; the classic look keeps the originals): the scene the game
## definition names for it (GameDefinition.art_scene: art_map.models override, else games/age/art/<name>.tscn), or
## an explicit exception below. GE's own table is scripts/art/art_coverage.gd.
## Checked by tests/test_game.gd (art coverage per game): it fails on a model with neither (AGE art pass complete
## 2026-10-04: 202 / 202; NBC / NBC2 / NBC3 have empty marker scenes: their original frames are blank).

const REPORT_ONLY := false

## Models without remake art on purpose -> why the player never sees them as a blockout.
const DECLARED := {
	# never drawn: WorldLoader hides every NULOS visual (a one-vertex marker carrying a position for scripts)
	"NULOS": "hidden",
}


## Every AGE model name (upper case, no extension).
static func all_models() -> PackedStringArray:
	var out := PackedStringArray()
	var dir := Game.get_def("age").data("models/")
	for f in DirAccess.get_files_at(dir):
		if f.get_extension().to_upper() == "3D":
			out.append(f.get_basename().to_upper())
	return out


## How `model` is covered: "art" (its art scene exists), a DECLARED reason, or "" (none yet).
static func covering(model: String) -> String:
	var n := model.get_basename().to_upper()
	if ResourceLoader.exists(Game.get_def("age").art_scene(n)):
		return "art"
	return DECLARED.get(n, "")


## The models with neither art nor a declared exception.
static func missing() -> PackedStringArray:
	var out := PackedStringArray()
	for m in all_models():
		if covering(m) == "":
			out.append(m)
	return out
