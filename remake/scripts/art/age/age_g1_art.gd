extends MeshInstance3D
## Root script of an AGE polygon-model art replacement (group 1 of the AGE art pass; built by
## `scripts/art/age/age_g1_build.gd`, contract as GE's `art_builder.gd`):
##
##   <NAME> (MeshInstance3D, this script)   mesh = the original AGE model (v5 palette mesh) = collision hull
##     Detail (MeshInstance3D)               the remake model (+ Fine / extra children)
##     ...extras (meta "art_part")           lights, moving parts
##
## The AGE host (AgeMain.set_classic_look) puts the level's palette material on the root (`material_override`:
## lit in the remake look, flat in the classic look) and flips `SpriteBillboard.classic`. This script follows that
## flag: classic look = the root drawn (layer 1: the original model in its VGA palette, with the host's LOD
## child "LowDetail") and the remake parts hidden; remake look = the root undrawn (layers 0) and the art shown.
## Nothing else is touched, so collision (built from the root mesh at load) is the original's in both looks.

var _classic := -1


func _ready() -> void:
	_apply(SpriteBillboard.classic)


func _process(_delta: float) -> void:
	if int(SpriteBillboard.classic) != _classic:
		_apply(SpriteBillboard.classic)


func _apply(on: bool) -> void:
	_classic = int(on)
	layers = 1 if on else 0
	if on and material_override == null and Model3D.vga_material != null:
		material_override = Model3D.vga_material  # a host that did not set the palette material itself
	for c in get_children():
		if c is Node3D and (c.name == &"Detail" or c.has_meta("art_part")):
			(c as Node3D).visible = not on
