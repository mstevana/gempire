extends RefCounted
## Which system gives each original model (data/models/*.3D) its look in the remake's modern / remade looks
## (user decision 2026-10-02: every model has remake art; the classic look keeps the originals, ClassicModels).
## Most models have a replacement scene art/<name>.tscn (Model3D.instantiate). The others are covered by
## another system, declared here and checked by tests/test_logic.gd (_art_coverage) together with that
## system's assets. The table with where each model is used is in art/README.md ("Coverage").

const AnimalParts := preload("res://scripts/art/animal_parts.gd")

## Models without art/<name>.tscn on purpose -> why the player never sees their blockout in the remake looks.
const DECLARED := {
	# never drawn: WorldLoader hides every NULOS visual (a one-vertex "null" marker that only carries a position
	# for proximity / sound triggers); the hazard ones get their gas plume from HazardFX
	"NULOS": "hidden",
	# the original talking head's open mouth / closed eye morph targets: only the classic look's head
	# (classic_head.gd) uses them; the art heads (heads_rig.gd) have their own jaw and eyelids
	"BOUCHE": "classic_head",
	"OEI": "classic_head",
}


## How `model` ("TETE02", "FIGURB_FIGURB3.3D", ...) is covered: "art" (art/<name>.tscn), "animal_rig"
## (animal_art.gd part mesh), "heads" (art/heads/<library>.scn), a DECLARED reason, or "" = shown as a blockout.
static func covering(model: String) -> String:
	var n := model.get_basename().to_upper()
	if ResourceLoader.exists("res://art/%s.tscn" % n.to_lower()):
		return "art"
	var part := AnimalParts.canonical(n)
	if AnimalParts.KIND.has(part):
		# animal parts: built into the creature by AnimalArt.build (missing .res files are rebuilt on use)
		return "animal_rig"
	if n.begins_with("FIGUR") and "_" in n:
		var lib := n.split("_")[0].to_lower()
		return "heads" if ResourceLoader.exists("res://art/heads/%s.scn" % lib) else ""
	return DECLARED.get(n, "")


## Every original model name (upper case, no extension).
static func all_models() -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at("res://data/models/"):
		if f.get_extension().to_upper() == "3D":
			out.append(f.get_basename().to_upper())
	return out
