class_name CardGates
extends RefCounted
## Remake addition (user request 2026-10-03, README "Quality-of-life additions"): access cards are named by the
## gate they open ("Access card — Gate 3"), and the card readers carry the same number in the remake art.
##
## The original names every card "Access card" and shows no number anywhere. What a card opens comes from the
## world's triggers: an `action` trigger on a card reader (TABLE, id 807, key = -object index) whose param is the
## item kind the player uses on it (07A4:20D7); the trigger script drops the reader's laser fence (FILROUGE).
## Card kinds 11..17 each match exactly one reader per planet; the pass (kind 20, "Master key") two on planet 2.
## Numbering: a card reader taking kind k (11..17) is gate k - 10; the pass readers follow as 8, 9, ... in object
## order. Because the triggers match the kind (not the item), a card carried to another planet is named by that
## planet's readers. Items named "Access card" that no reader takes (planet 4's, a radar beacon of kind 1) are
## "no gate". The classic look (F2, original look) keeps the original names.

const CARD_KINDS := [11, 12, 13, 14, 15, 16, 17]
const PASS_KIND := 20
const FIRST_PASS_GATE := 8
## Message index of the cards' name ("Access card") in MONDE1/2/4 (item name_str 69).
const CARD_NAME_MSG := 69
const ModelsDoors := preload("res://scripts/art/models_doors.gd")


## Card readers of a world: Array of {obj (object index), kind, gate}, from `entities` (MONDE{n}{B,E}_entities.json).
static func readers(entities: Dictionary = GameState.world_data) -> Array:
	var cards := []
	var passes := []
	for t in entities.get("triggers", []):
		if String(t.get("event", "")) != "action" or int(t.key) >= 0:
			continue
		var k := int(t.param)
		if k in CARD_KINDS:
			cards.append({"obj": -int(t.key), "kind": k, "gate": k - 10})
		elif k == PASS_KIND:
			passes.append({"obj": -int(t.key), "kind": k})
	passes.sort_custom(func(a, b): return a.obj < b.obj)
	for i in passes.size():
		passes[i]["gate"] = FIRST_PASS_GATE + i
	cards.sort_custom(func(a, b): return a.gate < b.gate)
	return cards + passes


## Gate numbers the item kind opens on the current planet (sorted).
static func gates_of_kind(kind: int, entities: Dictionary = GameState.world_data) -> Array:
	var out := []
	for r in readers(entities):
		if int(r.kind) == kind:
			out.append(int(r.gate))
	out.sort()
	return out


## Access card, pass, or an item the data names "Access card" (an object, not held by an NPC record template).
static func is_card(it: Dictionary) -> bool:
	if it.is_empty() or int(it.holder) % 10 != 0:
		return false
	var k := int(it.kind)
	return k in CARD_KINDS or k == PASS_KIND or String(it.name) == GameState.message(CARD_NAME_MSG)


## Name with the gate(s): "Access card — Gate 3", "Master key — Gates 8, 9", "Access card — no gate".
static func gate_name(it: Dictionary, entities: Dictionary = GameState.world_data) -> String:
	var name := String(it.get("name", ""))
	if not is_card(it):
		return name
	var gates := gates_of_kind(int(it.kind), entities)
	if gates.is_empty():
		return I18n.ui("inv_gate_none") % name
	if gates.size() == 1:
		return I18n.ui("inv_gate") % [name, str(gates[0])]
	return I18n.ui("inv_gates") % [name, ", ".join(PackedStringArray(gates.map(func(g): return str(g))))]


## The name every remake readout shows: the gate name, except in the classic look (original names).
static func display(it: Dictionary) -> String:
	if ClassicModels.active:
		return String(it.get("name", ""))
	return gate_name(it)


static func item_name(i: int) -> String:
	return display(GameState.item(i))


## Inventory description of a card (the remake's words), "" for other items.
static func description(it: Dictionary) -> String:
	if not is_card(it) or not (int(it.kind) in CARD_KINDS or int(it.kind) == PASS_KIND):
		return ""
	var gates := gates_of_kind(int(it.kind))
	if gates.is_empty():
		return I18n.ui("desc_t_gate_none")
	return I18n.ui("desc_t_gate") % ", ".join(PackedStringArray(gates.map(func(g): return str(g))))


## Stencils each card reader's gate number on its art (Detail/Base above the slots, Detail/Hood large), so the
## reader and the card name agree. Children of the rig's parts: they retract with the reader and the classic look
## hides them with the rest of the art. Returns the added nodes.
static func dress_readers(loader: WorldLoader, entities: Dictionary = GameState.world_data) -> Array:
	var out := []
	var cache := {}
	for r in readers(entities):
		var i := int(r.obj)
		if i <= 0 or i >= loader.objects.size():
			continue
		var wo: WorldObj = loader.objects[i]
		if wo.visual == null:
			continue
		var base := wo.visual.get_node_or_null("Detail/Base") as Node3D
		var hood := wo.visual.get_node_or_null("Detail/Hood") as Node3D
		if base == null or hood == null:
			continue
		var text := str(int(r.gate))
		if not cache.has(text):
			cache[text] = ModelsDoors.table_gate_meshes(text)
		for j in 2:
			var mi := MeshInstance3D.new()
			mi.name = "GateNumber"
			mi.mesh = cache[text][j]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 60.0
			mi.set_meta("gate", int(r.gate))
			(base if j == 0 else hood).add_child(mi)
			out.append(mi)
	return out
