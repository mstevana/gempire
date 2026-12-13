extends MeshInstance3D
## DISTRIBU root (art replacement, art/distribu.tscn; built by models_props.gd `distribu`): the dispensers share one
## model but each delivers one kind of store item, oxygen (item kind 2) or recharge (kind 4) (README "Dispensers
## deliver again"; EventVM.dispenser_item). The art shows which: Detail/Oxygen (blue: supply screen, backlit "O2"
## sign, blue bay ring) or Detail/Charge (yellow: screen, lightning sign, hazard ring), and Detail/StatusLight takes
## the colour. The kind per dispenser object (planet -> object index -> item kind) was read from the triggers with
## EventVM.dispenser_item (both data versions share the object table); an unknown object (previews) shows oxygen.
## Only the visibility of the two sign meshes and the light colour change: collision, pick, FX tint (FxTint walks
## the Detail subtree) and the classic look (ClassicModels hides the root's children) are unaffected.

const KIND := {
	1: {2: 4, 20: 2, 68: 4, 69: 2, 70: 2, 71: 4, 295: 2},
	2: {229: 4, 230: 4, 231: 2, 232: 2, 233: 4, 234: 2, 235: 4, 236: 4, 237: 2, 238: 2},
}
const OXYGEN := 2
const RECHARGE := 4
const LIGHT := {OXYGEN: Color(0.35, 0.7, 1.0), RECHARGE: Color(1.0, 0.75, 0.25)}

var kind := OXYGEN


func _ready() -> void:
	var body := get_parent()
	var idx := int(body.get_meta("obj_index", -1)) if body else -1
	var planet := int(GameState.planet) if GameState else 1
	set_kind(int((KIND.get(planet, {}) as Dictionary).get(idx, OXYGEN)))


## Shows the oxygen (2) or recharge (4) face.
func set_kind(k: int) -> void:
	kind = RECHARGE if k == RECHARGE else OXYGEN
	var o := get_node_or_null("Detail/Oxygen") as Node3D
	var c := get_node_or_null("Detail/Charge") as Node3D
	if o:
		o.visible = kind == OXYGEN
	if c:
		c.visible = kind == RECHARGE
	var l := get_node_or_null("Detail/StatusLight") as Light3D
	if l:
		l.light_color = LIGHT[kind]
