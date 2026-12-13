extends Node
## Input bindings (autoload "Controls"): every game action with keyboard/mouse and gamepad defaults,
## user rebinding saved in user://controls.cfg, and look settings (sensitivity, invert Y, FOV).
## Code should use the action names below rather than raw keys.

static var CFG := UserPaths.file("controls.cfg")

## action -> [keyboard physical keycodes / mouse buttons (negative = mouse button index), joypad buttons,
##            joypad axis [axis, direction], "combo": joypad button pressed while the left trigger is held]
const DEFAULTS := {
	"move_forward": {"keys": [KEY_W, KEY_UP], "axis": [JOY_AXIS_LEFT_Y, -1.0]},
	"move_back": {"keys": [KEY_S, KEY_DOWN], "axis": [JOY_AXIS_LEFT_Y, 1.0]},
	"move_left": {"keys": [KEY_A], "axis": [JOY_AXIS_LEFT_X, -1.0]},
	"move_right": {"keys": [KEY_D], "axis": [JOY_AXIS_LEFT_X, 1.0]},
	"look_left": {"keys": [KEY_LEFT], "axis": [JOY_AXIS_RIGHT_X, -1.0]},
	"look_right": {"keys": [KEY_RIGHT], "axis": [JOY_AXIS_RIGHT_X, 1.0]},
	"look_up": {"keys": [], "axis": [JOY_AXIS_RIGHT_Y, -1.0]},
	"look_down": {"keys": [], "axis": [JOY_AXIS_RIGHT_Y, 1.0]},
	"interact": {"keys": [KEY_E], "buttons": [JOY_BUTTON_A]},
	"fire": {"keys": [-MOUSE_BUTTON_LEFT], "axis": [JOY_AXIS_TRIGGER_RIGHT, 1.0]},
	"use_item": {"keys": [KEY_F], "buttons": [JOY_BUTTON_X]},
	"drop_item": {"keys": [KEY_X], "buttons": [JOY_BUTTON_BACK]},
	"cycle_armour": {"keys": [KEY_H], "combo": JOY_BUTTON_DPAD_DOWN},
	"rest": {"keys": [KEY_R], "buttons": [JOY_BUTTON_B]},
	"cycle_tool": {"keys": [KEY_TAB], "buttons": [JOY_BUTTON_DPAD_UP]},
	"cycle_weapon": {"keys": [KEY_Q], "buttons": [JOY_BUTTON_DPAD_RIGHT]},
	"toggle_armour": {"keys": [KEY_G], "buttons": [JOY_BUTTON_DPAD_DOWN]},
	"cycle_radar": {"keys": [KEY_V], "buttons": [JOY_BUTTON_DPAD_LEFT]},
	"radar_zoom_out": {"keys": [KEY_MINUS, KEY_KP_SUBTRACT], "buttons": [JOY_BUTTON_LEFT_SHOULDER]},
	"radar_zoom_in": {"keys": [KEY_EQUAL, KEY_KP_ADD], "buttons": [JOY_BUTTON_RIGHT_SHOULDER]},
	"inventory": {"keys": [KEY_I], "buttons": [JOY_BUTTON_Y]},
	"journal": {"keys": [KEY_J], "combo": JOY_BUTTON_RIGHT_SHOULDER},  # remake: objective, clues, story screens, optional hints (Journal; also in the Esc menu)
	"quick_save": {"keys": [KEY_F5], "combo": JOY_BUTTON_X},
	"quick_load": {"keys": [KEY_F9], "combo": JOY_BUTTON_Y},
	"toggle_music": {"keys": [KEY_M], "combo": JOY_BUTTON_LEFT_STICK},
	"external_view": {"keys": [KEY_B], "combo": JOY_BUTTON_DPAD_UP},       # B: outside view (refused inside a house, 07A4:1542)
	"recentre_view": {"keys": [KEY_SPACE], "buttons": [JOY_BUTTON_RIGHT_STICK]},  # Space: level the view
	"show_position": {"keys": [KEY_F11], "combo": JOY_BUTTON_RIGHT_STICK},     # F11: X/Y/Z (debug readout in the original)
	"help": {"keys": [KEY_F1], "combo": JOY_BUTTON_BACK},               # the original's Ctrl+H help overlay
	"message_log": {"keys": [KEY_L], "combo": JOY_BUTTON_LEFT_SHOULDER},         # remake: message history and conversation transcripts (MessageLog)
	# view range [0x1280] -2 / +2 (the original's Ctrl+O "Constant Range" arrows, 12CE:0F10; see ViewRange)
	"view_range_down": {"keys": [KEY_PAGEDOWN], "combo": JOY_BUTTON_DPAD_LEFT},
	"view_range_up": {"keys": [KEY_PAGEUP], "combo": JOY_BUTTON_DPAD_RIGHT},
	# frees the mouse cursor to click the cockpit buttons (the original's RMB pointer mode [0x9AC], 1B7D:1B2D).
	# No pad button: every cockpit button repeats an action that has one (Cockpit.HOTSPOT_ACTIONS), and a pad
	# press while the cursor is free goes back to look mode (Cockpit._input).
	"pointer_mode": {"keys": [-MOUSE_BUTTON_RIGHT]},
	"toggle_mouse": {"keys": [KEY_ESCAPE], "buttons": [JOY_BUTTON_START]},  # opens the menu
	"answer_yes": {"keys": [KEY_Y, KEY_O, KEY_ENTER], "buttons": [JOY_BUTTON_A]},
	"answer_no": {"keys": [KEY_N], "buttons": [JOY_BUTTON_B]},
	# remake: dialogue tone hotkeys, in the mask grid's reading order (top-left, top-right, centre, bottom-left,
	# bottom-right); the numpad keys sit where the masks are; pad: shoulders = top row, triggers = bottom row
	"tone_1": {"keys": [KEY_1, KEY_KP_7], "buttons": [JOY_BUTTON_LEFT_SHOULDER]},
	"tone_2": {"keys": [KEY_2, KEY_KP_9], "buttons": [JOY_BUTTON_RIGHT_SHOULDER]},
	"tone_3": {"keys": [KEY_3, KEY_KP_5], "buttons": [JOY_BUTTON_Y]},
	"tone_4": {"keys": [KEY_4, KEY_KP_1], "axis": [JOY_AXIS_TRIGGER_LEFT, 1.0]},
	"tone_5": {"keys": [KEY_5, KEY_KP_3], "axis": [JOY_AXIS_TRIGGER_RIGHT, 1.0]},
	# AGE: the missile camera (the original's F2, which the remake keeps for the look toggle): T launches it and
	# ends it again (the right button ends it too, as in the original); pad LT + A
	"missile_camera": {"keys": [KEY_T], "combo": JOY_BUTTON_A},
}
## Actions offered for rebinding in the options screen (in display order).
const REBINDABLE := ["move_forward", "move_back", "move_left", "move_right", "interact", "fire",
	"use_item", "drop_item", "rest", "cycle_tool", "cycle_armour", "cycle_weapon", "toggle_armour", "cycle_radar", "radar_zoom_out",
	"radar_zoom_in", "inventory", "journal", "quick_save", "quick_load", "toggle_music", "external_view", "recentre_view",
	"show_position", "help", "message_log", "view_range_down", "view_range_up", "pointer_mode",
	"tone_1", "tone_2", "tone_3", "tone_4", "tone_5"]

## Actions only one game uses (game id -> actions): rebindable, saved and listed (Options, Keys) only while that
## game runs, after REBINDABLE; the shared list stays as it is for the other game.
const GAME_ACTIONS := {"age": ["missile_camera"]}


## The actions the options / keys screens offer for the current game: REBINDABLE + the game's own.
static func rebindable_actions() -> Array:
	var out: Array = REBINDABLE.duplicate()
	out.append_array(GAME_ACTIONS.get(Game.id, []))
	return out


## True when `action` belongs to the current game (every shared action does).
static func for_game(action: String) -> bool:
	for g in GAME_ACTIONS:
		if action in GAME_ACTIONS[g]:
			return g == Game.id
	return true


## Every action whose binding is saved (all games).
static func saved_actions() -> Array:
	var out: Array = REBINDABLE.duplicate()
	for g in GAME_ACTIONS:
		for a in GAME_ACTIONS[g]:
			if not a in out:
				out.append(a)
	return out


## Gamepad binding of an action as one code (see pad_code_label): a button index, PAD_COMBO + button (that
## button with the left trigger held: the second pad layer), or PAD_AXIS + axis * 2 + (1 if positive).
const PAD_COMBO := 1000
const PAD_AXIS := 2000
## Held, the left trigger switches the pad buttons of the gameplay actions to their "combo" layer (only while
## the game runs: in menus and dialogue it is a plain trigger).
const PAD_MODIFIER := JOY_AXIS_TRIGGER_LEFT
const PAD_NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_DPAD_UP: "↑",
	JOY_BUTTON_DPAD_DOWN: "↓", JOY_BUTTON_DPAD_LEFT: "←", JOY_BUTTON_DPAD_RIGHT: "→"}
## Menu navigation on the pad, added to Godot's ui_* actions (keyboard: arrows / Enter / Esc stay).
const UI_PAD := {"ui_accept": [JOY_BUTTON_A], "ui_cancel": [JOY_BUTTON_B], "ui_up": [JOY_BUTTON_DPAD_UP],
	"ui_down": [JOY_BUTTON_DPAD_DOWN], "ui_left": [JOY_BUTTON_DPAD_LEFT], "ui_right": [JOY_BUTTON_DPAD_RIGHT]}
const UI_STICK := {"ui_up": [JOY_AXIS_LEFT_Y, -1.0], "ui_down": [JOY_AXIS_LEFT_Y, 1.0],
	"ui_left": [JOY_AXIS_LEFT_X, -1.0], "ui_right": [JOY_AXIS_LEFT_X, 1.0]}

## action -> pad code (-1 none)
var pad := {}
## the left trigger's combo layer is active
var pad_layer := false

var mouse_sensitivity := 0.0025
var stick_sensitivity := 3.0     # radians per second at full deflection
var invert_y := false
var fov := 75.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ui_pad_events()
	apply_defaults()
	load_settings()
	add_child(MenuFocus.new())  # keyboard / pad focus for every menu panel


## D-pad / left stick navigate, A confirms, B goes back in every menu (Godot's ui_* actions).
func _ui_pad_events() -> void:
	for action in UI_PAD:
		for b in UI_PAD[action]:
			var jb := InputEventJoypadButton.new()
			jb.button_index = b
			if not InputMap.action_has_event(action, jb):
				InputMap.action_add_event(action, jb)
	for action in UI_STICK:
		var jm := InputEventJoypadMotion.new()
		jm.axis = UI_STICK[action][0]
		jm.axis_value = UI_STICK[action][1]
		if not InputMap.action_has_event(action, jm):
			InputMap.action_add_event(action, jm)


func apply_defaults() -> void:
	for action in DEFAULTS:
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action, 0.2)
		var d: Dictionary = DEFAULTS[action]
		for k in d.get("keys", []):
			InputMap.action_add_event(action, _key_event(k))
		pad[action] = default_pad(action)
		_apply_pad(action)


## Default pad code of an action (-1 none).
static func default_pad(action: String) -> int:
	var d: Dictionary = DEFAULTS.get(action, {})
	if d.has("combo"):
		return PAD_COMBO + int(d.combo)
	if not d.get("buttons", []).is_empty():
		return int(d.buttons[0])
	if d.has("axis"):
		return PAD_AXIS + int(d.axis[0]) * 2 + (1 if d.axis[1] > 0 else 0)
	return -1


## Puts the action's pad binding in the InputMap for the current layer: a combo only while the left trigger
## is held, a plain button of a rebindable action only while it isn't.
func _apply_pad(action: String) -> void:
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton or e is InputEventJoypadMotion:
			InputMap.action_erase_event(action, e)
	var code: int = pad.get(action, -1)
	if code < 0:
		return
	if code >= PAD_AXIS:
		var jm := InputEventJoypadMotion.new()
		jm.axis = ((code - PAD_AXIS) / 2) as JoyAxis
		jm.axis_value = 1.0 if (code - PAD_AXIS) % 2 == 1 else -1.0
		InputMap.action_add_event(action, jm)
		return
	var combo := code >= PAD_COMBO
	if combo != pad_layer and (combo or action in REBINDABLE):
		return
	var jb := InputEventJoypadButton.new()
	jb.button_index = (code - PAD_COMBO if combo else code) as JoyButton
	InputMap.action_add_event(action, jb)


## Left trigger held (during play): the pad buttons switch to their combo actions.
func set_pad_layer(on: bool) -> void:
	if on == pad_layer:
		return
	pad_layer = on
	for action in pad:
		if pad[action] >= 0 and pad[action] < PAD_AXIS:
			if Input.is_action_pressed(action):
				Input.action_release(action)  # its button may no longer be bound: don't leave it held
			_apply_pad(action)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion and event.axis == PAD_MODIFIER:
		set_pad_layer(event.axis_value > 0.5 and not get_tree().paused)


func _process(_delta: float) -> void:
	if pad_layer and get_tree().paused:
		set_pad_layer(false)


## True for actions whose pad binding can be changed (not the sticks' movement / look, not the cockpit
## pointer, which has no pad form).
static func pad_rebindable(action: String) -> bool:
	var code := default_pad(action)
	if code >= PAD_AXIS:
		var axis := (code - PAD_AXIS) / 2
		return axis == JOY_AXIS_TRIGGER_LEFT or axis == JOY_AXIS_TRIGGER_RIGHT
	return action != "pointer_mode"


## Replaces the gamepad binding of `action` with a pad code (-1 clears it).
func rebind_pad(action: String, code: int) -> void:
	pad[action] = code
	_apply_pad(action)
	save_settings()


## "A", "LT + ↓", "RT", "Left stick", "D-pad ↑", "" (none).
static func pad_code_label(code: int) -> String:
	if code < 0:
		return ""
	if code >= PAD_AXIS:
		match (code - PAD_AXIS) / 2:
			JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y: return I18n.ui("pad_left_stick")
			JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y: return I18n.ui("pad_right_stick")
			JOY_AXIS_TRIGGER_RIGHT: return "RT"
			JOY_AXIS_TRIGGER_LEFT: return "LT"
		return I18n.ui("pad_button") % (code - PAD_AXIS)
	if code >= PAD_COMBO:
		return "LT + " + pad_code_label(code - PAD_COMBO)
	var name: String = PAD_NAMES.get(code, I18n.ui("pad_button") % code)
	if code in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		name = I18n.ui("pad_dpad") + " " + name
	return name


func pad_label(action: String) -> String:
	return pad_code_label(pad.get(action, -1))


static func _key_event(k: int) -> InputEvent:
	if k < 0:
		var mb := InputEventMouseButton.new()
		mb.button_index = -k
		return mb
	var ke := InputEventKey.new()
	ke.physical_keycode = k
	return ke


## Keyboard/mouse binding of an action (the first one), for display and rebinding.
func key_of(action: String) -> InputEvent:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey or e is InputEventMouseButton:
			return e
	return null


## Name of a physical key as printed on the user's keyboard layout ("$" for the US "]" key on AZERTY, not
## "BracketRight"). Printable keys show their character; others (F1, Tab, PageUp...) their Godot name.
## Headless there is no layout to map through (tests): the physical key's own name.
static func physical_key_name(physical: int) -> String:
	if physical == 0:
		return "-"
	if DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(physical)
	var code := DisplayServer.keyboard_get_label_from_physical(physical)
	if code == KEY_NONE:
		code = DisplayServer.keyboard_get_keycode_from_physical(physical)
	if code == KEY_NONE:
		code = physical
	code &= KEY_CODE_MASK
	if code > 0x20 and code < KEY_SPECIAL:  # a printable character: show it as printed
		return String.chr(code).to_upper()
	var s := OS.get_keycode_string(code)
	return s if s != "" else OS.get_keycode_string(physical)


func key_label(action: String) -> String:
	var e := key_of(action)
	if e is InputEventKey:
		return physical_key_name(e.physical_keycode)
	if e is InputEventMouseButton:
		return I18n.ui("pad_mouse_button") % e.button_index
	return "-"


## Replaces the keyboard/mouse bindings of `action` with `event` (gamepad bindings are kept).
func rebind(action: String, event: InputEvent) -> void:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey or e is InputEventMouseButton:
			InputMap.action_erase_event(action, e)
	InputMap.action_add_event(action, event)
	save_settings()


func reset_bindings() -> void:
	apply_defaults()
	save_settings()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for action in saved_actions():
		var e := key_of(action)
		if pad.get(action, -1) != default_pad(action):
			cfg.set_value("pad", action, pad.get(action, -1))
		if e is InputEventKey:
			cfg.set_value("keys", action, e.physical_keycode)
		elif e is InputEventMouseButton:
			cfg.set_value("keys", action, -e.button_index)
	cfg.set_value("look", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("look", "stick_sensitivity", stick_sensitivity)
	cfg.set_value("look", "invert_y", invert_y)
	cfg.set_value("look", "fov", fov)
	cfg.save(CFG)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CFG) != OK:
		return
	for action in saved_actions():
		if cfg.has_section_key("pad", action) and pad_rebindable(action):
			pad[action] = int(cfg.get_value("pad", action))
			_apply_pad(action)
		if cfg.has_section_key("keys", action):
			var k: int = cfg.get_value("keys", action)
			var dk: Array = DEFAULTS[action].get("keys", [])
			if not dk.is_empty() and k == dk[0]:
				continue  # the default key: keep its alternates too (Up arrow, numpad keys)
			for e in InputMap.action_get_events(action):
				if e is InputEventKey or e is InputEventMouseButton:
					InputMap.action_erase_event(action, e)
			InputMap.action_add_event(action, _key_event(k))
	mouse_sensitivity = cfg.get_value("look", "mouse_sensitivity", mouse_sensitivity)
	stick_sensitivity = cfg.get_value("look", "stick_sensitivity", stick_sensitivity)
	invert_y = cfg.get_value("look", "invert_y", invert_y)
	fov = cfg.get_value("look", "fov", fov)
