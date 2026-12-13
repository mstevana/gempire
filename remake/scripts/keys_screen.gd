class_name KeysScreen
extends CanvasLayer
## Esc menu → Keys: every action with its current keyboard key(s), its gamepad button and what it does,
## grouped by topic. Keys follow the user's rebinding (Options); texts are localised (ui keys
## "act_<action>" for the name, "actdesc_<action>" for the explanation).

signal closed

## [group ui key, [actions]]; "look", "menu"/"hud"/"show_fps"/"yes_no" and "pad_shift"/"menu_nav" are fixed entries (not in
## Controls.REBINDABLE).
const GROUPS := [
	["keys_group_move", ["move_forward", "move_back", "move_left", "move_right", "look", "rest"]],
	["keys_group_act", ["interact", "fire", "use_item", "drop_item", "yes_no"]],
	["keys_group_items", ["cycle_tool", "cycle_weapon", "cycle_armour", "toggle_armour", "inventory", "journal"]],
	["keys_group_radar", ["cycle_radar", "radar_zoom_out", "radar_zoom_in"]],
	["keys_group_view", ["hud", "show_fps", "external_view", "recentre_view", "show_position", "help", "message_log", "view_range_down",
		"view_range_up", "pointer_mode", "missile_camera"]],
	["keys_group_game", ["menu", "quick_save", "quick_load", "toggle_music", "pad_shift", "menu_nav"]],
	["keys_group_dialogue", ["tone_1", "tone_2", "tone_3", "tone_4", "tone_5"]],
]
## Keys of the fixed entries.
const FIXED := {"look": ["pad_mouse", "pad_right_stick"], "menu": ["Esc", "Start"], "hud": ["F2", ""],
	"show_fps": ["F12", ""],
	"yes_no": ["Y / O / Enter · N", "A · B"], "pad_shift": ["", "pad_lt_hold"],
	"menu_nav": ["↑ ↓ ← → · Enter · Esc", "pad_menu_pad"]}

var _scroll: ScrollContainer


func _ready() -> void:
	layer = 21
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.06, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 120; scroll.offset_right = -120; scroll.offset_top = 30; scroll.offset_bottom = -30
	scroll.follow_focus = true
	add_child(scroll)
	_scroll = scroll
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)

	var title := Label.new()
	title.text = I18n.ui("keys_title")
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	box.add_child(title)
	var note := Label.new()
	note.text = I18n.ui("keys_note")
	note.add_theme_color_override("font_color", Color(0.65, 0.7, 0.8))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)

	for g in GROUPS:
		var h := Label.new()
		h.text = I18n.ui(g[0])
		h.add_theme_font_size_override("font_size", 22)
		h.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
		box.add_child(h)
		for a in g[1]:
			if Controls.for_game(a):  # a game's own action (Controls.GAME_ACTIONS) only for that game
				_row(box, a)

	var back := Button.new()
	back.text = I18n.ui("menu_back")
	back.custom_minimum_size = Vector2(200, 40)
	back.pressed.connect(close)
	box.add_child(back)


## One row: fixed-width name / keys / pad columns, and the explanation filling the rest.
func _row(parent: Control, action: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	var cells := [I18n.ui("act_" + action), keys_of(action), pad_of(action), I18n.ui("actdesc_" + action)]
	var widths := [270, 190, 120, 0]
	var colours := [Color(0.92, 0.92, 0.95), Color(0.6, 0.9, 1.0), Color(0.7, 0.85, 0.6), Color(0.72, 0.75, 0.82)]
	for i in 4:
		var l := Label.new()
		l.text = cells[i]
		l.add_theme_font_size_override("font_size", 16)
		l.add_theme_color_override("font_color", colours[i])
		l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		if i < 3:
			l.custom_minimum_size.x = widths[i]
		else:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(l)
	parent.add_child(row)


## Every keyboard key / mouse button bound to the action, e.g. "W / Up".
static func keys_of(action: String) -> String:
	if FIXED.has(action):
		return _t(FIXED[action][0])
	var out := []
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			out.append(Controls.physical_key_name(e.physical_keycode))
		elif e is InputEventMouseButton:
			out.append(I18n.ui("pad_mouse_button") % e.button_index)
	return " / ".join(out) if not out.is_empty() else "-"


## The gamepad button or stick of the action, "" if none.
static func pad_of(action: String) -> String:
	if FIXED.has(action):
		return _t(FIXED[action][1])
	return Controls.pad_label(action)  # follows pad rebinding; "LT + x" = x with the left trigger held


## Fixed-entry labels that are ui keys ("pad_*") are translated; key names stay as they are.
static func _t(s: String) -> String:
	return I18n.ui(s) if s.begins_with("pad_") else s


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_mouse"):
		close()
		get_viewport().set_input_as_handled()


## Up / down (arrows, D-pad, left stick) scroll the list; the focus stays on Back (A / Enter closes).
func _input(event: InputEvent) -> void:
	for d in [["ui_up", -1], ["ui_down", 1]]:
		if event.is_action_pressed(d[0], true):
			_scroll.scroll_vertical += d[1] * 80
			get_viewport().set_input_as_handled()
			return
