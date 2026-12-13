class_name InventoryPanel
extends CanvasLayer
## Remake addition (IDEAS.md F1/F2/F3): the I inventory as a panel. Items are grouped by pocket (objects,
## weapons, armour, detectors); identical items stack ("Grenade ×8"); oxygen / recharge show their units,
## weapons their charge per shot and how many shots the current charge allows, armour its shield; the two
## capped pockets show their count against the caps (params max_objects_carried / max_weapons_carried,
## 10 / 10); access cards and the pass are named by the gate they open (CardGates); each item has a short description in the
## remake's own words. Clicking an item puts it in its hand (main.equip_item), as Tab / Q / H / V would
## after cycling to it. Convenience only: it shows what the game already knows and changes no rule.
## The world keeps running while the panel is open, as behind the original's inventory screen (102F:0083: its
## loop 102F:0A5E..10B1 calls the environment tick 1B7D:0231 every pass, so NPC AI, projectiles, oxygen /
## temperature, animals and path animations go on); the player stands still and the panel has the keys
## (main._game_tick skips the player's part: zones, mines, "player near", tools).

signal closed

var host: Node  # main.gd
var _mouse_before := Input.MOUSE_MODE_CAPTURED
var _controls_before := true
var _box: VBoxContainer
## pocket -> Array of stacks {items: [item dicts], name}
var stacks := {}


func _ready() -> void:
	layer = 19  # under the Esc menu (20)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pad_menu")  # it doesn't pause the game, so MenuFocus needs the group to focus it
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.06, 0.88)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 120; scroll.offset_right = -120; scroll.offset_top = 24; scroll.offset_bottom = -24
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_box)
	_mouse_before = Input.mouse_mode
	if host and host.player:
		_controls_before = host.player.controls_enabled
		host.player.controls_enabled = false
	Display.mouse(Input.MOUSE_MODE_VISIBLE)
	refresh()


## Count of carried items of a capped class (0 objects, 1 weapons), as the pickup test counts them
## (main._on_interact: the 20 appended steak records, "dynamic", don't count; 102F:24F8).
static func carried(holder: int) -> int:
	return GameState.player_items().filter(func(x): return int(x.holder) == holder \
		and not x.get("dynamic", false)).size()


static func cap(holder: int) -> int:
	return int(GameState.params.get({0: "max_objects_carried", 1: "max_weapons_carried"}[holder], 10))


static func is_steak(it: Dictionary) -> bool:
	return it.get("dynamic", false) or (int(it.kind) == 21 and int(it.world_obj) == 0)


static func is_card(it: Dictionary) -> bool:
	return CardGates.is_card(it)


## Display name: access cards and the pass carry their gate ("Access card — Gate 3", CardGates); the classic
## look keeps the original names.
static func display_name(it: Dictionary) -> String:
	return CardGates.display(it)


## Stacks of identical items (same pocket, kind and name) in carrying order.
static func build_stacks() -> Dictionary:
	var out := {"tool": [], "weapon": [], "armour": [], "radar": []}
	for it in GameState.player_items():
		var pocket := GameState.pocket_of(it)
		var key := "%d/%d/%s" % [int(it.holder), int(it.kind), display_name(it)]
		var found := false
		for s in out[pocket]:
			if s.key == key:
				s.items.append(it)
				found = true
				break
		if not found:
			out[pocket].append({"key": key, "name": display_name(it), "items": [it]})
	return out


## One-line description (the remake's words), by pocket and kind.
static func description(it: Dictionary) -> String:
	var k := int(it.kind)
	match int(it.holder):
		1: return I18n.ui("desc_w_%d" % k)
		3: return I18n.ui("desc_a_%d" % k)
		4: return I18n.ui("desc_r_%d" % int(it.param))
	if is_steak(it):
		return I18n.ui("desc_steak")
	var card := CardGates.description(it)
	if card != "":
		return card
	if k == 21:
		return I18n.ui("desc_t_8")  # planet 4's placed "Key" (kind 21 with a world object)
	var key := "desc_t_%d" % k
	var s := I18n.ui(key)
	return "" if s == key else s


## Figures for a stack: units, cost per shot and shots left, shield.
func details(s: Dictionary) -> String:
	var it: Dictionary = s.items[0]
	var k := int(it.kind)
	var charge: int = host.stats.charge if host and host.get("stats") else 0
	match int(it.holder):
		1:
			if k == 8:
				return ""  # mines can't be fired (07A4:2114)
			var cost := int(it.charge)
			return I18n.ui("inv_cost") % [cost, charge / cost if cost > 0 else 0]
		3:
			var shield := int(it.charge)
			if host and GameState.hand.armour == int(it.index) and host.stats.armour_active:
				shield = host.stats.shield  # the active armour's shield lives in the stats
			return I18n.ui("inv_shield") % shield
		0:
			if k in [2, 4]:
				return I18n.ui("inv_units") % " · ".join(PackedStringArray(s.items.map(func(x): return str(int(x.charge)))))
			if k == 3:
				return I18n.ui("inv_cost_use") % int(it.charge)
	return ""


func refresh() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	stacks = build_stacks()
	var title := Label.new()
	title.text = I18n.ui("inv_title")
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	_box.add_child(title)
	var hint := Label.new()
	hint.text = I18n.ui("inv_hint")
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.6, 0.65, 0.75))
	_box.add_child(hint)
	for p in [["tool", I18n.ui("inv_objects") % [carried(0), cap(0)]],
			["weapon", I18n.ui("inv_weapons") % [carried(1), cap(1)]],
			["armour", I18n.ui("inv_armour")], ["radar", I18n.ui("inv_detectors")]]:
		var h := Label.new()
		h.text = p[1]
		h.name = "Head_" + p[0]
		h.add_theme_font_size_override("font_size", 20)
		h.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0))
		_box.add_child(h)
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 16)
		_box.add_child(grid)
		if stacks[p[0]].is_empty():
			var none := Label.new()
			none.text = I18n.ui("inv_empty")
			none.add_theme_color_override("font_color", Color(0.5, 0.55, 0.65))
			grid.add_child(none)
			continue
		for s in stacks[p[0]]:
			_row(grid, p[0], s)


func _row(grid: GridContainer, pocket: String, s: Dictionary) -> void:
	var ids: Array = s.items.map(func(x): return int(x.index))
	var in_hand: bool = GameState.hand.get(pocket, -1) in ids
	var b := Button.new()
	b.text = s.name + ("  ×%d" % s.items.size() if s.items.size() > 1 else "")
	if in_hand:
		var armed: bool = host != null and ((pocket in ["tool", "weapon"] and host.is_armed(pocket))
			or (pocket == "armour" and host.stats.armour_active))
		b.text = "▶ " + b.text + "   (" + I18n.ui("inv_in_hand") + (", " + I18n.ui("inv_on") if armed else "") + ")"
		b.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))
	b.custom_minimum_size = Vector2(340, 34)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.set_meta("item", ids[0])
	b.pressed.connect(func(): equip(s))
	grid.add_child(b)
	var d := Label.new()
	d.text = details(s)
	d.custom_minimum_size.x = 220
	d.add_theme_color_override("font_color", Color(0.75, 0.95, 1.0))
	grid.add_child(d)
	var desc := Label.new()
	desc.text = description(s.items[0])
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 420
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc.add_theme_font_size_override("font_size", 14)
	desc.add_theme_color_override("font_color", Color(0.7, 0.72, 0.8))
	grid.add_child(desc)


## Puts a stack's item in its hand: the one already there, else the one with the most units.
func equip(s: Dictionary) -> void:
	var pocket := GameState.pocket_of(s.items[0])
	var best: Dictionary = s.items[0]
	for it in s.items:
		if int(it.index) == GameState.hand.get(pocket, -1):
			best = it
			break
		if int(it.charge) > int(best.charge):
			best = it
	if host:
		host.equip_item(int(best.index))
	refresh()


func close() -> void:
	if is_inside_tree():
		Display.mouse(_mouse_before)
	if host and is_instance_valid(host.player) and not host._dead:
		host.player.controls_enabled = _controls_before
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_mouse") or event.is_action_pressed("inventory"):
		close()
		get_viewport().set_input_as_handled()
	elif event.is_pressed() and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()  # the panel has the keys: no quick load, message log, view range...
