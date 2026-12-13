class_name OptionsMenu
extends CanvasLayer
## Options: music volume, look settings (mouse/stick sensitivity, invert Y, field of view), display
## (window mode, vsync, FPS cap, resolution, UI scale, HUD meter help) and key
## rebinding (click an action, press a key or mouse button; Esc cancels) and gamepad rebinding (the pad column:
## press a button, a trigger, or a button with the left trigger held; a key or Start cancels). Everything is
## saved immediately (Controls / Music settings). Pad / arrow keys move the focus (MenuFocus).

signal closed

## Action name in the current language (ui keys "act_<action>").
static func label(action: String) -> String:
	return I18n.ui("act_" + action)

var _rebinding := ""
var _bind_buttons := {}
## pad column: the action waiting for a pad button ("" none), its buttons, the left trigger state while waiting
var _rebinding_pad := ""
var _pad_buttons := {}
var _lt_held := false
var _lt_alone := false


func _ready() -> void:
	layer = 21
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.06, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 200; scroll.offset_right = -200; scroll.offset_top = 40; scroll.offset_bottom = -40
	scroll.follow_focus = true  # the pad / arrow-key focus scrolls into view
	add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	scroll.add_child(box)

	_title(box, I18n.ui("opt_title"))
	_choice(box, I18n.ui("opt_hud"), Cockpit.NAMES.map(func(n): return I18n.ui("cockpit_" + n)), _cockpit_mode(), _set_cockpit)
	_slider(box, I18n.ui("opt_music_vol"), -40, 6, Music.volume_db, func(v): Music.set_volume_db(v))
	_check(box, I18n.ui("opt_music_on"), Music.enabled, func(on): Music.set_enabled(on))
	_slider(box, I18n.ui("opt_mouse"), 0.0005, 0.008, Controls.mouse_sensitivity,
		func(v): Controls.mouse_sensitivity = v; Controls.save_settings(), 0.0001)
	_slider(box, I18n.ui("opt_pad_look"), 0.5, 8.0, Controls.stick_sensitivity,
		func(v): Controls.stick_sensitivity = v; Controls.save_settings(), 0.1)
	_check(box, I18n.ui("opt_invert"), Controls.invert_y,
		func(on): Controls.invert_y = on; Controls.save_settings())
	_slider(box, I18n.ui("opt_fov"), 55, 100, Controls.fov, _set_fov)
	_view_range_rows(box)
	# (remake QoL) rotating autosave on arrival / before a teleport; pause on alt-tab
	_check(box, I18n.ui("opt_autosave"), SaveGame.autosave_enabled(), SaveGame.set_autosave_enabled)
	_check(box, I18n.ui("opt_focus_pause"), PauseMenu.pause_on_focus_loss(), PauseMenu.set_pause_on_focus_loss)
	_display_rows(box)

	_title(box, I18n.ui("opt_keys"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	box.add_child(grid)
	for head in ["", I18n.ui("opt_col_keys"), I18n.ui("opt_col_pad")]:
		var h := Label.new()
		h.text = head
		h.add_theme_color_override("font_color", Color(0.65, 0.7, 0.8))
		grid.add_child(h)
	for action in Controls.rebindable_actions():  # the shared actions + the current game's own (AGE: missile camera)
		var l := Label.new()
		l.text = label(action)
		l.custom_minimum_size.x = 280
		grid.add_child(l)
		var b := Button.new()
		b.custom_minimum_size = Vector2(200, 34)
		b.pressed.connect(_start_rebind.bind(action))
		grid.add_child(b)
		_bind_buttons[action] = b
		var pb := Button.new()
		pb.custom_minimum_size = Vector2(170, 34)
		pb.disabled = not Controls.pad_rebindable(action)  # sticks and the cockpit pointer stay as they are
		pb.pressed.connect(_start_pad_rebind.bind(action))
		grid.add_child(pb)
		_pad_buttons[action] = pb
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var reset := Button.new()
	reset.text = I18n.ui("opt_reset")
	reset.pressed.connect(func(): Controls.reset_bindings(); _refresh())
	row.add_child(reset)
	var back := Button.new()
	back.text = I18n.ui("menu_back")
	back.custom_minimum_size.x = 160
	back.pressed.connect(close)
	row.add_child(back)
	box.add_child(row)
	var pad := Label.new()
	pad.text = I18n.ui("opt_pad_help")
	pad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pad.add_theme_color_override("font_color", Color(0.65, 0.7, 0.8))
	box.add_child(pad)
	_refresh()


func _title(parent: Control, text: String) -> void:
	var t := Label.new()
	t.text = text
	t.add_theme_font_size_override("font_size", 26)
	t.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	parent.add_child(t)


func _slider(parent: Control, label: String, lo: float, hi: float, value: float, on_change: Callable, step := 1.0) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 280
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.custom_minimum_size.x = 360
	s.value_changed.connect(on_change)
	row.add_child(s)
	parent.add_child(row)


func _check(parent: Control, label: String, value: bool, on_toggle: Callable) -> void:
	var c := CheckBox.new()
	c.text = label
	c.button_pressed = value
	c.toggled.connect(on_toggle)
	parent.add_child(c)


func _choice(parent: Control, label: String, items: Array, selected: int, on_pick: Callable) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 280
	row.add_child(l)
	var o := OptionButton.new()
	for it in items:
		o.add_item(it)
	o.selected = selected
	o.custom_minimum_size.x = 360
	o.item_selected.connect(on_pick)
	row.add_child(o)
	parent.add_child(row)


## The running game's cockpit, or null (e.g. no game scene).
func _cockpit() -> Cockpit:
	var scene := get_tree().current_scene
	var hud = scene.get("hud") if scene else null
	return hud.cockpit if hud is Hud and hud.cockpit else null


func _cockpit_mode() -> int:
	var c := _cockpit()
	if c:
		return int(c.mode)
	var cfg := ConfigFile.new()
	cfg.load(Game.settings_path())
	return maxi(0, Cockpit.NAMES.find(String(cfg.get_value("display", "cockpit", "modern"))))


## Same as F2: applied at once and saved in the game's settings (user://<game>/settings.cfg).
func _set_cockpit(i: int) -> void:
	var c := _cockpit()
	if c:
		c.set_mode(i)
	else:
		var cfg := ConfigFile.new()
		cfg.load(Game.settings_path())
		cfg.set_value("display", "cockpit", Cockpit.NAMES[i])
		cfg.save(Game.settings_path())


## View distance: the original's Ctrl+O box (12CE:018F): "Optimal mode" (adaptive, 150..2000) or a constant
## range 30..999 (steps of 2), "Default" = the planet's value. Gameplay only (NPC processing, what counts as
## drawn); the picture is always drawn to the horizon. Saved in user://settings.cfg (ViewRange). The rows edit
## the pair of the look in force: the classic look (F2) has its own, Optimal by default (ViewRange.set_look).
var view_mode: OptionButton
var view_slider: HSlider
var _view_label: Label


func _view_range_rows(parent: Control) -> void:
	ViewRange.load_settings()
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = I18n.ui("opt_view_mode") + (" (F2)" if ViewRange.classic else "")  # the pair of the look in force
	l.custom_minimum_size.x = 280
	row.add_child(l)
	view_mode = OptionButton.new()
	view_mode.add_item(I18n.ui("opt_view_optimal"))
	view_mode.add_item(I18n.ui("opt_view_constant"))
	view_mode.selected = 0 if ViewRange.optimal else 1
	view_mode.custom_minimum_size.x = 360
	view_mode.item_selected.connect(func(i): ViewRange.set_optimal(i == 0); _refresh_view())
	row.add_child(view_mode)
	parent.add_child(row)
	var row2 := HBoxContainer.new()
	var l2 := Label.new()
	l2.text = I18n.ui("opt_view_range")
	l2.custom_minimum_size.x = 280
	row2.add_child(l2)
	view_slider = HSlider.new()
	view_slider.min_value = ViewRange.MIN
	view_slider.max_value = ViewRange.MAX
	view_slider.step = ViewRange.STEP
	view_slider.value = ViewRange.constant_value()
	view_slider.custom_minimum_size.x = 360
	view_slider.value_changed.connect(func(v):
		if int(v) != ViewRange.constant_value() or ViewRange.optimal:
			ViewRange.set_constant(int(v))
		_refresh_view())
	row2.add_child(view_slider)
	_view_label = Label.new()
	_view_label.custom_minimum_size.x = 110
	row2.add_child(_view_label)
	var def := Button.new()
	def.text = I18n.ui("opt_view_default")
	def.pressed.connect(func(): ViewRange.reset_default(); view_slider.set_value_no_signal(ViewRange.constant_value()); _refresh_view())
	row2.add_child(def)
	parent.add_child(row2)
	_refresh_view()


func _refresh_view() -> void:
	if view_mode == null:
		return
	view_mode.selected = 0 if ViewRange.optimal else 1
	var v := ViewRange.constant_value()
	_view_label.text = "%d (%d m)" % [v, roundi(v / 16.0)]


## Display (remake addition, Display autoload): window mode, vsync, FPS cap, 3D resolution, anti-aliasing, UI scale, and
## the modern HUD's meter numbers / early warnings. Applied at once, saved in user://settings.cfg.
const UI_SCALES := [0.75, 0.9, 1.0, 1.1, 1.25, 1.5, 1.75]
const RENDER_SCALES := [0.5, 0.67, 0.75, 0.85, 1.0]
## The display rows' controls by setting name (tests).
var display_controls := {}


func _display_rows(parent: Control) -> void:
	_title(parent, I18n.ui("opt_display"))
	var add := func(key: String, items: Array, values: Array, current, setter: Callable) -> void:
		var sel := 0
		for i in values.size():
			if is_equal_approx(float(values[i]), float(current)):
				sel = i
		_choice(parent, I18n.ui("opt_" + key), items, sel, func(i): setter.call(values[i]))
		display_controls[key] = parent.get_child(parent.get_child_count() - 1).get_child(1)
	add.call("window_mode", Display.WINDOW_MODES.map(func(k): return I18n.ui(k)), [0, 1, 2], Display.window_mode,
		Display.set_window_mode)
	add.call("fps_cap", Display.FPS_CAPS.map(func(f): return I18n.ui("opt_fps_none") if f == 0 else str(f)),
		Display.FPS_CAPS, Display.max_fps, Display.set_max_fps)
	add.call("render_scale", RENDER_SCALES.map(func(s): return "%d %%" % roundi(s * 100)), RENDER_SCALES,
		Display.render_scale, Display.set_render_scale)
	# anti-aliasing (README "Anti-aliasing"): live on the main view and every registered SubViewport; F2 = off
	add.call("anti_aliasing", Display.AA_KEYS.map(func(k): return I18n.ui("opt_aa_" + k)),
		range(Display.AA_KEYS.size()), Display.aa_mode, Display.set_aa_mode)
	add.call("ui_scale", UI_SCALES.map(func(s): return "%d %%" % roundi(s * 100)), UI_SCALES, Display.ui_scale,
		Display.set_ui_scale)
	_check(parent, I18n.ui("opt_vsync"), Display.vsync, Display.set_vsync)
	display_controls["vsync"] = parent.get_child(parent.get_child_count() - 1)
	_check(parent, I18n.ui("opt_meter_numbers"), Display.meter_numbers, Display.set_meter_numbers)
	display_controls["meter_numbers"] = parent.get_child(parent.get_child_count() - 1)
	_check(parent, I18n.ui("opt_early_warnings"), Display.early_warnings, Display.set_early_warnings)
	display_controls["early_warnings"] = parent.get_child(parent.get_child_count() - 1)
	_check(parent, I18n.ui("opt_low_health_vignette"), Display.low_health_vignette, Display.set_low_health_vignette)
	display_controls["low_health_vignette"] = parent.get_child(parent.get_child_count() - 1)
	_check(parent, I18n.ui("opt_rust_glow_city"), Display.rust_glow_city, Display.set_rust_glow_city)
	display_controls["rust_glow_city"] = parent.get_child(parent.get_child_count() - 1)
	_check(parent, I18n.ui("opt_show_fps"), Display.show_fps, Display.set_show_fps)
	display_controls["show_fps"] = parent.get_child(parent.get_child_count() - 1)
	var fps_box: CheckBox = display_controls["show_fps"]
	Display.show_fps_changed.connect(func(on: bool) -> void:
		if is_instance_valid(fps_box):
			fps_box.set_pressed_no_signal(on))   # F12 while the options are open


func _set_fov(v: float) -> void:
	Controls.fov = v
	Controls.save_settings()
	var cam := get_viewport().get_camera_3d()
	if cam:
		cam.fov = v


func _refresh() -> void:
	for a in _bind_buttons:
		_bind_buttons[a].text = I18n.ui("opt_press_key") if a == _rebinding else Controls.key_label(a)
	for a in _pad_buttons:
		var t: String = Controls.pad_label(a)
		_pad_buttons[a].text = I18n.ui("opt_press_pad") if a == _rebinding_pad else (t if t != "" else "-")


func _start_rebind(action: String) -> void:
	_rebinding = action
	_rebinding_pad = ""
	_refresh()


func _start_pad_rebind(action: String) -> void:
	_rebinding_pad = action
	_rebinding = ""
	_lt_held = false
	_lt_alone = false
	_refresh()


## Waiting for a pad input: a button (with the left trigger held = the combo layer, "LT + x"), a trigger (the
## left one alone only for the dialogue tones: elsewhere it is the combo modifier); Start, a key or a click
## cancels.
func _pad_input(event: InputEvent) -> void:
	var code := -1
	var cancel := false
	if event is InputEventJoypadButton:
		if not event.pressed:
			return
		_lt_alone = false
		if event.button_index == JOY_BUTTON_START:
			cancel = true
		else:
			code = event.button_index + (Controls.PAD_COMBO if _lt_held else 0)
	elif event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_TRIGGER_RIGHT and event.axis_value > 0.5:
			code = Controls.PAD_AXIS + JOY_AXIS_TRIGGER_RIGHT * 2 + 1
		elif event.axis == JOY_AXIS_TRIGGER_LEFT:
			if event.axis_value > 0.5 and not _lt_held:
				_lt_held = true
				_lt_alone = true
			elif event.axis_value < 0.3 and _lt_held:
				_lt_held = false
				if _lt_alone and _rebinding_pad.begins_with("tone_"):
					code = Controls.PAD_AXIS + JOY_AXIS_TRIGGER_LEFT * 2 + 1
	elif (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
		cancel = true
	else:
		return
	get_viewport().set_input_as_handled()
	if code >= 0:
		Controls.rebind_pad(_rebinding_pad, code)
	if code >= 0 or cancel:
		_rebinding_pad = ""
		_refresh()


func _input(event: InputEvent) -> void:
	if _rebinding_pad != "":
		_pad_input(event)
		return
	if _rebinding != "" and event is InputEventJoypadButton and event.pressed:
		_rebinding = ""  # a pad button while waiting for a key: cancel
		_refresh()
		get_viewport().set_input_as_handled()
		return
	if _rebinding == "":
		if event.is_action_pressed("toggle_mouse"):
			close()
			get_viewport().set_input_as_handled()
		return
	var bound: InputEvent = null
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			_rebinding = ""
			_refresh()
			get_viewport().set_input_as_handled()
			return
		bound = Controls._key_event(event.physical_keycode)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		bound = Controls._key_event(-event.button_index)
	if bound:
		Controls.rebind(_rebinding, bound)
		_rebinding = ""
		_refresh()
		get_viewport().set_input_as_handled()


func close() -> void:
	closed.emit()
	queue_free()
