extends MeshInstance3D
## Root script of an AGE polygon-model art replacement (group 2 of the AGE art pass; saved by
## `scripts/art/age/age_g2_save.gd`):
##
##   <NAME> (MeshInstance3D, this script)   mesh = the original AGE model (v5 palette mesh) = collision hull
##     Detail (MeshInstance3D)               the remake model (+ Fine / Ground / glow children)
##     ...extras (meta "art_part")           lights, moving parts
##
## The AGE host (AgeMain.set_classic_look) puts the level's palette material on the root (`material_override`)
## and flips `SpriteBillboard.classic`; F2's classic look = this root drawn (layer 1: the original model in its
## VGA palette, with the host's LOD child "LowDetail") and the remake hidden; the remake look = the root undrawn
## (layers 0) and the art shown. Collision is built from the root mesh at load: the original's in both looks.
## Only one node of the group polls the flag (a "leader"), the others are switched through the group, so dozens
## of placed copies (M4_01's 30 columns) cost one compare per frame. Subclasses that animate (`_animated()`
## true) process every frame and get `_animate(delta)` in the remake look.

const GROUP := &"age_art_g2"

static var _leader: Node = null
static var _shown_classic := -1

var _classic := -1


func _ready() -> void:
	add_to_group(GROUP)
	_apply(SpriteBillboard.classic)
	if _leader == null or not is_instance_valid(_leader) or not _leader.is_inside_tree():
		_lead()
	else:
		set_process(_animated())


func _lead() -> void:
	_leader = self
	_shown_classic = int(SpriteBillboard.classic)
	set_process(true)


func _exit_tree() -> void:
	if _leader == self:
		_leader = null
		for n in get_tree().get_nodes_in_group(GROUP):
			if n != self and n.is_inside_tree() and n.has_method("_lead"):
				n._lead()
				break


func _process(delta: float) -> void:
	if _leader == self:
		var c := int(SpriteBillboard.classic)
		if c != _shown_classic:
			_shown_classic = c
			get_tree().call_group(GROUP, "_apply", c == 1)
	elif not _animated():
		set_process(false)
		return
	if _classic != 1:
		_animate(delta)


var _forced := false


## Measurement / comparison: show the original (lit, in the remake look) instead of the art.
func force_original(on: bool) -> void:
	_forced = on
	var c := _classic
	_classic = -1
	_apply(c == 1)


func _apply(on: bool) -> void:
	if int(on) == _classic:
		return
	_classic = int(on)
	on = on or _forced
	layers = 1 if on else 0
	if on and material_override == null and Model3D.vga_material != null:
		material_override = Model3D.vga_material  # a host that did not set the palette material itself
	for c in get_children():
		if c is Node3D and (c.name == &"Detail" or c.has_meta("art_part")):
			(c as Node3D).visible = not on
	_look_changed(on)


## Hooks for subclasses (animated / morphing art).
func _animated() -> bool:
	return false


func _animate(_delta: float) -> void:
	pass


func _look_changed(_on: bool) -> void:
	pass
