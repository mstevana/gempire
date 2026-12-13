extends Node
## Controls autoload: default bindings (keyboard + gamepad), rebinding, persistence, invert Y.
## Run: godot --headless --path . res://tests/test_controls.tscn

var failures := 0
var checks := 0
## A script error that aborts part of the suite runs fewer checks: that fails too.
const MIN_CHECKS := 31  # + 1 view range per look (GE DOSBox check step 5); + 5 frame-rate readout


func _ready() -> void:
	await get_tree().process_frame
	# every suite keeps its user files in a private folder, never the player's own (UserPaths)
	_check("test run uses a private user folder (%s)" % UserPaths.root(),
		UserPaths.is_test_run() and Controls.CFG.begins_with(UserPaths.TEST_RUNS)
		and GameState.SETTINGS.begins_with(UserPaths.TEST_RUNS) and SaveGame.path(1).begins_with(UserPaths.TEST_RUNS))
	Controls.reset_bindings()
	var missing := []
	for a in Controls.DEFAULTS:
		if not InputMap.has_action(a):
			missing.append(a)
	_check("all %d actions defined (%s missing)" % [Controls.DEFAULTS.size(), missing], missing.is_empty())
	var pad := func(a): return InputMap.action_get_events(a).any(func(e): return e is InputEventJoypadButton or e is InputEventJoypadMotion)
	_check("gamepad bound: move, look, interact, fire, use, menu",
		["move_forward", "look_left", "interact", "fire", "use_item", "toggle_mouse"].all(pad))
	_check("default key labels (interact=%s, use=%s)" % [Controls.key_label("interact"), Controls.key_label("use_item")],
		Controls.key_label("interact") == "E" and Controls.key_label("use_item") == "F")
	# M6 (user decision 2026-09-30): no sprint; the original has none (Shift suppresses movement there)
	_check("no sprint action (InputMap %s, rebindable %s, keys screen %s)" % [InputMap.has_action("sprint"),
			"sprint" in Controls.REBINDABLE, KeysScreen.GROUPS.any(func(g): return "sprint" in g[1])],
		not InputMap.has_action("sprint") and not "sprint" in Controls.REBINDABLE and not Controls.DEFAULTS.has("sprint")
		and not KeysScreen.GROUPS.any(func(g): return "sprint" in g[1]))

	var vr_down = Controls.key_of("view_range_down")
	var vr_up = Controls.key_of("view_range_up")
	var ptr = Controls.key_of("pointer_mode")
	_check("view range keys PgDn/PgUp, cockpit pointer on the right mouse button (rebindable)",
		vr_down is InputEventKey and vr_down.physical_keycode == KEY_PAGEDOWN and vr_up is InputEventKey
		and vr_up.physical_keycode == KEY_PAGEUP and ptr is InputEventMouseButton and ptr.button_index == MOUSE_BUTTON_RIGHT
		and ["view_range_down", "view_range_up", "pointer_mode"].all(func(a): return a in Controls.REBINDABLE))
	# ViewRange arithmetic without touching the user's settings (fixed = test mode: nothing saved)
	ViewRange.start(225, true)
	ViewRange.constant = 0
	var s1 := ViewRange.step(-2)
	ViewRange.set_constant(31)
	ViewRange.step(-2)
	var s2 := ViewRange.current
	ViewRange.set_constant(998)
	ViewRange.step(2)
	_check("view range steps of 2, clamped to 30..999 (223 = %d, 30 = %d, 999 = %d)" % [s1, s2, ViewRange.current],
		s1 == 223 and s2 == 30 and ViewRange.current == 999 and not ViewRange.optimal)
	# per-look pairs (GE DOSBox check step 5, user decision 2026-10-04): F2 starts in Optimal (2000 at any modern
	# frame rate), the remake looks keep the planet's value; a constant picked in F2 stays F2's; switching is live
	ViewRange.fixed = false
	ViewRange._loaded = false
	ViewRange.classic = false
	ViewRange.header = 225
	ViewRange.load_settings()
	ViewRange.current = 225
	var r0 := ViewRange.current
	ViewRange.set_look(true)
	var opt_on := ViewRange.optimal
	for i in 80:
		ViewRange.frame(16.0, false)
	var r_f2 := ViewRange.current
	ViewRange.set_look(false)
	var r_back := ViewRange.current
	ViewRange.set_look(true)
	ViewRange.set_constant(300)
	ViewRange.set_look(false)
	var r_remake := ViewRange.current
	ViewRange.set_look(true)
	var r_f2c := ViewRange.current
	ViewRange._loaded = false
	ViewRange.load_settings()
	var kept := not ViewRange.optimal and ViewRange.constant == 300
	ViewRange.reset_default()
	_check("view range per look: remake %d, F2 Optimal %s -> %d, back to the remake %d; a constant 300 set in F2: remake %d, F2 %d, kept after a reload %s; Default in F2 = Optimal %s" % [r0, opt_on, r_f2, r_back, r_remake, r_f2c, kept, ViewRange.optimal],
		r0 == 225 and opt_on and r_f2 == ViewRange.OPT_MAX and r_back == 225 and r_remake == 225 and r_f2c == 300
		and kept and ViewRange.optimal)
	ViewRange.set_look(false)
	ViewRange._loaded = false
	ViewRange.optimal = false  # the default (user decision 2026-09-30)
	ViewRange.constant = 0
	ViewRange.load_settings()

	var ke := InputEventKey.new()
	ke.physical_keycode = KEY_T
	Controls.rebind("interact", ke)
	_check("rebind keeps the gamepad button", pad.call("interact") and Controls.key_label("interact") == "T")
	Controls.apply_defaults()
	Controls.load_settings()
	_check("rebinding persists across a reload (interact=%s)" % Controls.key_label("interact"), Controls.key_label("interact") == "T")

	var p := Player.create()
	add_child(p)
	await get_tree().process_frame
	Controls.invert_y = false
	p._look(Vector2(0, 0.1))
	var normal := p.camera.rotation.x
	p.camera.rotation.x = 0
	Controls.invert_y = true
	p._look(Vector2(0, 0.1))
	_check("invert Y flips pitch (%.2f vs %.2f)" % [normal, p.camera.rotation.x], normal < 0 and p.camera.rotation.x > 0)
	Controls.invert_y = false

	# the options screen: click an action, press a key
	var om := OptionsMenu.new()
	add_child(om)
	await get_tree().process_frame
	om._start_rebind("inventory")
	var k2 := InputEventKey.new()
	k2.physical_keycode = KEY_J
	k2.pressed = true
	om._input(k2)
	_check("options screen rebinds (inventory=%s)" % Controls.key_label("inventory"), Controls.key_label("inventory") == "J")
	var mode0: int = om._cockpit_mode()
	var want := (mode0 + 1) % 3
	om._set_cockpit(want)
	var picked: int = om._cockpit_mode()
	om._set_cockpit(mode0)
	_check("options screen picks the HUD type (%d -> %d), restored %d" % [want, picked, om._cockpit_mode()],
		picked == want and om._cockpit_mode() == mode0)
	await _display(om)
	await _anti_aliasing(om)
	await _fps_counter(om)
	_pad_options(om)
	om.close()
	_meter_help()
	_message_log()
	await _pad_bindings()
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	Music.quit(failures)


## Gamepad (IDEAS H1/E2): every gameplay action has a pad default (the left trigger's second layer for the
## ones the pad has no spare button for), the layer swaps with LT, bindings persist, tone hotkeys 1-5.
func _pad_bindings() -> void:
	Controls.reset_bindings()
	var none: Array = Controls.REBINDABLE.filter(func(a): return a != "pointer_mode" and Controls.default_pad(a) < 0)
	_check("every rebindable action has a pad default (%s missing; the cockpit pointer has none by design)" % [none],
		none.is_empty() and Controls.default_pad("pointer_mode") < 0)
	var has_button := func(a: String, b: int) -> bool:
		return InputMap.action_get_events(a).any(func(e): return e is InputEventJoypadButton and e.button_index == b)
	var plain: bool = has_button.call("toggle_armour", JOY_BUTTON_DPAD_DOWN) and not has_button.call("cycle_armour", JOY_BUTTON_DPAD_DOWN)
	var lt := InputEventJoypadMotion.new()
	lt.axis = JOY_AXIS_TRIGGER_LEFT
	lt.axis_value = 1.0
	Input.parse_input_event(lt)
	await get_tree().process_frame
	var layer: bool = Controls.pad_layer and has_button.call("cycle_armour", JOY_BUTTON_DPAD_DOWN) \
		and not has_button.call("toggle_armour", JOY_BUTTON_DPAD_DOWN) and has_button.call("quick_save", JOY_BUTTON_X) \
		and not has_button.call("use_item", JOY_BUTTON_X)
	lt.axis_value = 0.0
	Input.parse_input_event(lt)
	await get_tree().process_frame
	_check("left trigger held switches the pad layer (D-pad down: armour on/off -> swap armour %s, X: use -> quick save %s), released restores %s" % [
			plain, layer, has_button.call("toggle_armour", JOY_BUTTON_DPAD_DOWN)],
		plain and layer and not Controls.pad_layer and has_button.call("toggle_armour", JOY_BUTTON_DPAD_DOWN)
		and has_button.call("toggle_mouse", JOY_BUTTON_START))
	_check("pad labels (swap armour '%s', fire '%s', move '%s', keys screen quick save '%s')" % [Controls.pad_label("cycle_armour"),
			Controls.pad_label("fire"), Controls.pad_label("move_forward"), KeysScreen.pad_of("quick_save")],
		Controls.pad_label("cycle_armour").begins_with("LT + ") and Controls.pad_label("fire") == "RT"
		and Controls.pad_label("move_forward") == I18n.ui("pad_left_stick") and KeysScreen.pad_of("quick_save") == "LT + X")
	Controls.rebind_pad("help", Controls.PAD_COMBO + JOY_BUTTON_RIGHT_SHOULDER)
	Controls.apply_defaults()
	Controls.load_settings()
	_check("pad rebinding persists across a reload (help = %s)" % Controls.pad_label("help"),
		Controls.pad["help"] == Controls.PAD_COMBO + JOY_BUTTON_RIGHT_SHOULDER)
	var tones := []
	for i in 5:
		tones.append(Controls.key_label("tone_%d" % (i + 1)))
	var kp: bool = InputMap.action_get_events("tone_3").any(func(e): return e is InputEventKey and e.physical_keycode == KEY_KP_5)
	_check("tone hotkeys 1-5 (%s), numpad centre 5 = centre mask %s, pad LB / RB / Y / LT / RT, all rebindable" % [tones, kp],
		tones == ["1", "2", "3", "4", "5"] and kp and Controls.pad_label("tone_1") == "LB" and Controls.pad_label("tone_4") == "LT"
		and Controls.pad_label("tone_5") == "RT" and range(1, 6).all(func(i): return "tone_%d" % i in Controls.REBINDABLE))
	var ui_pad: bool = has_button.call("ui_accept", JOY_BUTTON_A) and has_button.call("ui_cancel", JOY_BUTTON_B) \
		and has_button.call("ui_down", JOY_BUTTON_DPAD_DOWN) \
		and InputMap.action_get_events("ui_up").any(func(e): return e is InputEventJoypadMotion and e.axis == JOY_AXIS_LEFT_Y)
	_check("menus: A accepts, B goes back, D-pad / left stick navigate (ui_* actions)", ui_pad)
	Controls.reset_bindings()


## Options → pad column: press a pad button, LT + a button for the second layer, a trigger; Start cancels.
func _pad_options(om: OptionsMenu) -> void:
	var press := func(b: int) -> void:
		var e := InputEventJoypadButton.new()
		e.button_index = b as JoyButton
		e.pressed = true
		om._input(e)
	var trig := func(axis: int, v: float) -> void:
		var e := InputEventJoypadMotion.new()
		e.axis = axis as JoyAxis
		e.axis_value = v
		om._input(e)
	om._start_pad_rebind("inventory")
	var waiting: String = om._pad_buttons["inventory"].text
	press.call(JOY_BUTTON_LEFT_SHOULDER)
	var one: int = Controls.pad["inventory"]
	om._start_pad_rebind("inventory")
	trig.call(JOY_AXIS_TRIGGER_LEFT, 1.0)
	press.call(JOY_BUTTON_B)
	trig.call(JOY_AXIS_TRIGGER_LEFT, 0.0)
	var combo: int = Controls.pad["inventory"]
	om._start_pad_rebind("inventory")
	press.call(JOY_BUTTON_START)
	var cancelled: bool = om._rebinding_pad == "" and Controls.pad["inventory"] == combo
	om._start_pad_rebind("tone_4")
	trig.call(JOY_AXIS_TRIGGER_LEFT, 1.0)
	trig.call(JOY_AXIS_TRIGGER_LEFT, 0.0)
	var lt_alone: int = Controls.pad["tone_4"]
	_check("options pad column: '%s' then LB (%s), LT + B (%s), Start cancels (%s), LT alone for a tone (%s); sticks fixed (%s)" % [
			waiting, Controls.pad_code_label(one), Controls.pad_code_label(combo), cancelled, Controls.pad_code_label(lt_alone),
			om._pad_buttons["move_forward"].disabled],
		waiting == I18n.ui("opt_press_pad") and one == JOY_BUTTON_LEFT_SHOULDER and combo == Controls.PAD_COMBO + JOY_BUTTON_B
		and cancelled and lt_alone == Controls.PAD_AXIS + JOY_AXIS_TRIGGER_LEFT * 2 + 1 and om._pad_buttons["move_forward"].disabled
		and om._pad_buttons["inventory"].text == "LT + B")
	Controls.reset_bindings()


func _check(what: String, ok: bool) -> void:
	checks += 1
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1


## Display options (Display autoload): applied at once to the window; nothing saved in test mode.
func _display(om: OptionsMenu) -> void:
	var before := [Display.window_mode, Display.vsync, Display.max_fps, Display.render_scale, Display.ui_scale,
		Display.meter_numbers, Display.early_warnings]
	Display.fixed = true
	var keys := ["window_mode", "fps_cap", "render_scale", "ui_scale", "vsync", "meter_numbers", "early_warnings"]
	_check("options screen has the display rows (%s)" % [om.display_controls.keys()],
		keys.all(func(k): return om.display_controls.has(k)))
	var ui: OptionButton = om.display_controls["ui_scale"]
	ui.item_selected.emit(OptionsMenu.UI_SCALES.find(1.25))
	var fps: OptionButton = om.display_controls["fps_cap"]
	fps.item_selected.emit(Display.FPS_CAPS.find(60))
	var rs: OptionButton = om.display_controls["render_scale"]
	rs.item_selected.emit(OptionsMenu.RENDER_SCALES.find(0.75))
	await get_tree().process_frame
	var root := get_tree().root
	_check("UI scale 125 %% / FPS cap 60 / 3D resolution 75 %% applied (%.2f, %d, %.2f FSR %s)" % [
			root.content_scale_factor, Engine.max_fps, root.scaling_3d_scale, root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR],
		is_equal_approx(root.content_scale_factor, 1.25) and Engine.max_fps == 60
		and is_equal_approx(root.scaling_3d_scale, 0.75) and root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR)
	_check("project stretches canvas items (aspect expand) so the UI scale reaches every HUD / menu",
		ProjectSettings.get_setting("display/window/stretch/mode") == "canvas_items"
		and ProjectSettings.get_setting("display/window/stretch/aspect") == "expand")
	Display.window_mode = before[0]; Display.vsync = before[1]; Display.max_fps = before[2]
	Display.render_scale = before[3]; Display.ui_scale = before[4]
	Display.meter_numbers = before[5]; Display.early_warnings = before[6]
	Display.apply()
	Display.fixed = false


## Anti-aliasing (user request 2026-10-13, README "Anti-aliasing"): Options -> Display row, default MSAA 4x (the
## look before the option), every mode applied live to the window and to registered SubViewports (WORLD follows the
## window, DETAIL keeps >= MSAA 4x, CLASSIC never), saved in settings.cfg [display] anti_aliasing, F2 forces it off.
func _anti_aliasing(om: OptionsMenu) -> void:
	var root := get_tree().root
	var row: OptionButton = om.display_controls.get("anti_aliasing")
	_check("anti-aliasing row: %d choices, default %s selected (window MSAA %d = 4x)" % [
			row.item_count if row else 0, Display.AA_KEYS[Display.aa_mode], root.msaa_3d],
		row != null and row.item_count == Display.AA_KEYS.size() and Display.aa_mode == Display.AA_MSAA4
		and row.selected == Display.AA_MSAA4 and root.msaa_3d == Viewport.MSAA_4X)
	var world := SubViewport.new()
	world.size = Vector2i(32, 32)
	add_child(world)
	Display.register_aa(world)
	var detail := SubViewport.new()
	detail.size = Vector2i(32, 32)
	add_child(detail)
	Display.register_aa(detail, Display.AA_ROLE_DETAIL)
	var hand := SubViewport.new()
	hand.size = Vector2i(32, 32)
	add_child(hand)
	Display.register_aa(hand, Display.AA_ROLE_CLASSIC)
	var sig := func(vp: Viewport) -> String:
		return "%d/%d/%s" % [vp.msaa_3d, vp.screen_space_aa, "t" if vp.use_taa else "-"]
	# expected window / WORLD / DETAIL per mode (msaa / screen-space / taa)
	var want := {
		Display.AA_OFF: ["0/0/-", "0/0/-", "0/0/-"], Display.AA_FXAA: ["0/1/-", "0/1/-", "0/1/-"],
		Display.AA_SMAA: ["0/2/-", "0/2/-", "0/2/-"], Display.AA_MSAA2: ["1/0/-", "1/0/-", "2/0/-"],
		Display.AA_MSAA4: ["2/0/-", "2/0/-", "2/0/-"], Display.AA_MSAA8: ["3/0/-", "3/0/-", "3/0/-"],
		Display.AA_TAA: ["0/0/t", "0/0/t", "2/0/-"], Display.AA_FSR2: ["0/0/-", "0/0/t", "2/0/-"]}
	var bad := []
	Display.fixed = false
	for m in Display.AA_KEYS.size():   # cycle with the Options row (item_selected -> Display.set_aa_mode)
		row.select(m)
		row.item_selected.emit(m)
		await get_tree().process_frame
		var got := [sig.call(root), sig.call(world), sig.call(detail)]
		var scale_ok := root.scaling_3d_mode == (Viewport.SCALING_3D_MODE_FSR2 if m == Display.AA_FSR2
			else Viewport.SCALING_3D_MODE_BILINEAR)
		if got != want[m] or not scale_ok or sig.call(hand) != "0/0/-" or Display.aa_mode != m:
			bad.append("%s: %s scaling %d" % [Display.AA_KEYS[m], got, root.scaling_3d_mode])
	_check("anti-aliasing cycles through %d modes, window + WORLD / DETAIL / CLASSIC SubViewports live (%s)" % [
			Display.AA_KEYS.size(), bad], bad.is_empty())
	# persistence: SMAA saved, read back
	row.item_selected.emit(Display.AA_SMAA)
	Display.aa_mode = Display.AA_OFF
	Display.load_settings()
	var cfg := ConfigFile.new()
	cfg.load(Display.SETTINGS)
	_check("anti-aliasing saved in [display] anti_aliasing (%s) and read back (%s)" % [
			cfg.get_value("display", "anti_aliasing", "?"), Display.AA_KEYS[Display.aa_mode]],
		cfg.get_value("display", "anti_aliasing", "") == "smaa" and Display.aa_mode == Display.AA_SMAA)
	# F2: the window and WORLD views off whatever the setting; DETAIL views draw remake renders only, kept
	Display.set_aa_mode(Display.AA_MSAA8)
	Display.set_classic_look(true)
	await get_tree().process_frame
	var f2 := [sig.call(root), sig.call(world), sig.call(detail), sig.call(hand)]
	Display.set_viewport_classic(detail, true)
	var detail_f2: String = sig.call(detail)
	Display.set_viewport_classic(detail, false)
	Display.set_classic_look(false)
	await get_tree().process_frame
	var back := [sig.call(root), sig.call(world)]
	_check("F2 forces anti-aliasing off (window, WORLD: %s; a DETAIL view %s, %s once its own look is classic) and gives it back (%s)" % [
			f2, f2[2], detail_f2, back],
		f2[0] == "0/0/-" and f2[1] == "0/0/-" and f2[2] == "3/0/-" and f2[3] == "0/0/-" and detail_f2 == "0/0/-"
		and back == ["3/0/-", "3/0/-"])
	# FSR 2 with the 3D resolution below 100 %: still FSR 2 (it upscales); other modes: FSR 1
	Display.render_scale = 0.75
	Display.set_aa_mode(Display.AA_FSR2)
	var fsr2 := root.scaling_3d_mode
	Display.set_aa_mode(Display.AA_MSAA4)
	var fsr1 := root.scaling_3d_mode
	Display.render_scale = 1.0
	Display.apply()
	_check("3D resolution 75 %%: FSR 2 mode keeps FSR 2 (%d), MSAA 4x uses FSR 1 (%d); default restored (%s)" % [
			fsr2, fsr1, Display.AA_KEYS[Display.aa_mode]],
		fsr2 == Viewport.SCALING_3D_MODE_FSR2 and fsr1 == Viewport.SCALING_3D_MODE_FSR
		and root.msaa_3d == Viewport.MSAA_4X and root.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR)
	for vp in [world, detail, hand]:
		vp.queue_free()


## The frame-rate readout (FpsCounter, user request 2026-10-11): off by default, F12 / Options -> Display toggle it,
## saved in settings.cfg, drawn over every HUD in the window's top-right corner at any window size and UI scale.
func _fps_counter(om: OptionsMenu) -> void:
	var fc: FpsCounter = Display.fps_counter
	_check("frame-rate readout exists, off by default (show_fps %s, visible %s, layer %d over the HUDs / menus)"
			% [Display.show_fps, fc.visible if fc else null, fc.layer if fc else -1],
		fc != null and not Display.show_fps and not fc.visible and fc.layer > 21
		and fc.process_mode == Node.PROCESS_MODE_ALWAYS)
	# F12 toggles it and the setting persists (the private test settings file)
	Display.fixed = false
	var k := InputEventKey.new()
	k.physical_keycode = FpsCounter.TOGGLE_KEY
	k.keycode = FpsCounter.TOGGLE_KEY
	k.pressed = true
	Input.parse_input_event(k)
	for i in 3:
		await get_tree().process_frame
	var on_key := Display.show_fps and fc.visible
	var box: CheckBox = om.display_controls.get("show_fps")
	var box_follows := box != null and box.button_pressed
	Display.show_fps = false
	Display.load_settings()
	var saved_on := Display.show_fps
	# counting: some frames later the label shows a frame rate and a frame time
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 400:
		await get_tree().process_frame
	var txt := fc.label.text
	_check("F12 shows it (%s), the Options box follows (%s), saved (%s), counting ('%s': %.0f fps, %.2f ms)"
			% [on_key, box_follows, saved_on, txt, fc.fps, fc.frame_ms],
		on_key and box_follows and saved_on and fc.fps > 0.0 and fc.frame_ms > 0.0 and txt.contains("fps")
		and txt.contains("ms"))
	# the Options box hides it; saved off
	if box:
		box.button_pressed = false   # emits toggled -> Display.set_show_fps(false)
	Display.show_fps = true
	Display.load_settings()
	_check("Options -> Display box hides it (visible %s) and saves off (%s)" % [fc.visible, Display.show_fps],
		box != null and not fc.visible and not Display.show_fps)
	# top-right corner at several window sizes / UI scales (the root's size and content scale, as the window's)
	Display.set_show_fps(true)
	var root := get_tree().root
	var size0 := root.size
	var scale0 := root.content_scale_factor
	var bad := []
	var n := 0
	for sz in [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1024, 768), Vector2i(3440, 1440)]:
		for sc in [0.75, 1.0, 1.5]:
			root.size = sz
			root.content_scale_factor = sc
			await get_tree().process_frame
			await get_tree().process_frame
			var vis := root.get_visible_rect()
			var r := fc.label.get_global_rect()
			n += 1
			if absf(r.end.x - (vis.end.x - FpsCounter.MARGIN)) > 1.0 or absf(r.position.y - (vis.position.y + FpsCounter.MARGIN)) > 1.0 					or r.size.x < 20.0 or r.size.x > vis.size.x * 0.3:
				bad.append("%s x%.2f: label %s in %s" % [sz, sc, r, vis])
	root.size = size0
	root.content_scale_factor = scale0
	_check("top-right corner at %d window sizes / UI scales (%s)" % [n, bad], bad.is_empty())
	Display.set_show_fps(false)
	_check("hidden again (visible %s, processing %s)" % [fc.visible, fc.is_processing()],
		not fc.visible and not fc.is_processing())
	Display.fixed = false


## Early survival warnings (HUD only) and the oxygen countdown.
func _meter_help() -> void:
	var s := SurvivalStats.new()
	s.oxygen = 4; s.temperature = 10; s.life = 137
	var w1 := Hud.early_warning_levels(s)
	s.oxygen = 0; s.temperature = 16; s.life = 19
	var w2 := Hud.early_warning_levels(s)
	s.oxygen = 19; s.temperature = 6; s.life = 137
	var w3 := Hud.early_warning_levels(s)
	s.temperature = 14; s.life = 137
	var w4 := Hud.early_warning_levels(s)
	s.temperature = 7
	var w5 := Hud.early_warning_levels(s)
	_check("early warnings: O2 4 -> 1, O2 0 -> 2, temp 16 -> 2, 6 / 14 -> 1, 7 none, life 19 -> 1 (%s %s %s %s %s)" % [w1, w2, w3, w4, w5],
		w1 == {"oxygen": 1} and w2 == {"oxygen": 2, "temperature": 2, "life": 1} and w3 == {"temperature": 1}
		and w4 == {"temperature": 1} and w5.is_empty())
	s.oxygen = 2
	s._oxy_timer = 0
	var left := Hud.oxygen_seconds_left(s)
	_check("oxygen countdown: 2 steps of 176 ticks = %.1f s" % left, is_equal_approx(left, 2 * 176 * SurvivalStats.TICK))
	s.free()


## Message log: new messages, repeats counted, prompts with their answer, conversations; the log key.
func _message_log() -> void:
	MessageLog.clear()
	MessageLog.add_message("ALPHA")
	MessageLog.add_message("ALPHA")
	MessageLog.add_prompt("OK?")
	MessageLog.answer_prompt(true)
	MessageLog.begin_talk("1:5", "Guard")
	MessageLog.add_line("npc", "Hello")
	MessageLog.add_line("player", "Hi")
	MessageLog.end_talk()
	MessageLog.begin_talk("1:6", "Nobody")
	MessageLog.end_talk()  # nothing said: dropped
	var e := MessageLog.entries
	var all := MessageLog.bbcode(0)
	_check("message log: repeat counted, prompt answered, talk kept, empty talk dropped (%d entries)" % e.size(),
		e.size() == 3 and e[0].count == 2 and e[1].answer == I18n.ui("yes") and e[2].lines.size() == 2
		and all.contains("ALPHA") and all.contains("Hello") and not MessageLog.bbcode(1).contains("Hello")
		and not MessageLog.bbcode(2).contains("ALPHA") and MessageLog.talks_with("1:5").size() == 1)
	var k = Controls.key_of("message_log")
	_check("message log key L, rebindable", k is InputEventKey and k.physical_keycode == KEY_L
		and "message_log" in Controls.REBINDABLE)
	MessageLog.clear()
