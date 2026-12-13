extends Node
## AGE 2D rooms and the mouse, as the original (README "AGE 2D rooms", Mouse; user request 2026-10-13 "mouse should
## work in the bar like the original", user bug "no pointer in the bar"):
##   * entry: every 2D room, entered in each look with the mouse left captured / hidden (the 3D levels' mouse look,
##     a menu, the intro), shows a pointer: the OS cursor (remake looks) or the original sprite drawn into the
##     classic screen with the OS cursor hidden over it; a capture asked for later (a menu closing) is undone, but
##     not while the tree is paused (menus own the mouse then); the pointer follows VIEW_MODE ([0x2832]).
##   * clicks by real mouse events through the viewport on every reachable M6_00 hotspot in the three looks, at
##     several window sizes, both aspects (wider / taller than the picture) and UI scales: the right trigger key
##     -(1000 + i) fires once; nothing fires on empty space; the remake looks outline the hovered hotspot, the
##     classic look has no hover feedback.
##   * the original's button rules (0357:1081..11F2): one click per press, both buttons = nothing, the right button
##     A(-999, 0x46); VIEW_MODE 0 = no pointer, no clicks; the classic pointer is ONE still sprite (frame 0, no
##     cycle, no held frame in 2D), clipped to the band.
##   * the keyboard / pad still reach the hotspots (remake addition).
## Run: godot --headless --path . res://tests/test_age_room_mouse.tscn -- --game=age

var failures := 0
var checks := 0
const MIN_CHECKS := 120
const ROOMS := ["M6_00", "M6_01", "M6_02", "M6_03", "M6_04", "M5_00", "M3_00", "M2_01", "M9_00"]
const LOOKS := ["modern", "classic", "remade"]


class FakeFireVM:
	extends RefCounted
	var fired: Array = []
	func fire_action(key: int, action: int) -> void:
		fired.append([key, action])


func _ready() -> void:
	await get_tree().process_frame
	_check("game picked: age (%s)" % Game.id, Game.id == "age")
	var cfg_look := _setting()
	await _entry_routes()
	await _clicks_grid()
	await _buttons()
	await _view_mode_off()
	await _classic_sprite()
	await _keyboard()
	await _church_sequence()
	_set_setting(cfg_look)
	get_tree().root.size = Vector2i(1280, 800)
	get_tree().root.content_scale_factor = 1.0
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	Music.quit(failures)


func _check(what: String, ok: bool) -> void:
	checks += 1
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1


func _setting() -> String:
	var cfg := ConfigFile.new()
	cfg.load(Game.settings_path())
	return str(cfg.get_value("display", "cockpit", "modern"))


func _set_setting(look: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(Game.settings_path())
	cfg.set_value("display", "cockpit", look)
	cfg.save(Game.settings_path())


func _win(at: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * at


func _move(at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = _win(at)
	ev.global_position = ev.position
	get_viewport().push_input(ev)


func _button(at: Vector2, button: MouseButton, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = _win(at)
	ev.global_position = ev.position
	get_viewport().push_input(ev)


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	_move(at)
	_button(at, button, true)
	_button(at, button, false)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## True when the classic screen shows pointer frame `f` at the room's pointer (its non-zero pixels, within the band).
func _sprite_drawn(r: AgeRoom, f := 0) -> bool:
	var ptr := AgeRoomData.pointer()
	var px: PackedByteArray = ptr.frames[f]
	var o: Vector2i = r.pointer_at - ptr.hot
	var lim := r._limits()
	var n := 0
	for y in 8:
		for x in 8:
			var c := px[y * 8 + x]
			var s := o + Vector2i(x, y)
			if c == 0 or not lim.has_point(s):
				continue
			if r.screen[s.y * 320 + s.x] != c:
				return false
			n += 1
	return n > 0


# ------------------------------------------------------------------ entry: a pointer in every room, every look

func _host(lv: String) -> AgeRoomHost:
	var st := Game.state() as AgeState
	st.new_game()
	AgeMain.pending_level = lv
	var h: AgeRoomHost = load("res://games/age/scenes/age_room_host.tscn").instantiate()
	add_child(h)
	await _frames(6)
	var sh := h.get_node_or_null("AgeShell") as AgeShell
	if sh:
		sh.test_mode = true
	return h


func _entry_routes() -> void:
	get_tree().root.size = Vector2i(1280, 800)
	for look in LOOKS:
		_set_setting(look)
		for lv in ROOMS:
			# the route in: a 3D level's mouse look (captured), or the intro / a classic screen (hidden)
			var pre := Input.MOUSE_MODE_HIDDEN if lv == "M3_00" else Input.MOUSE_MODE_CAPTURED
			Display.mouse(pre)
			var h := await _host(lv)
			var r: AgeRoom = h.room
			if r == null or r.data == null:
				_check("%s %s: the room host built its room" % [look, lv], false)
				continue
			_move(r.from_surface(Vector2i(160, r.data.view_height / 2)))
			await _frames(2)
			var st := Game.state() as AgeState
			var want := Input.MOUSE_MODE_HIDDEN if look == "classic" else Input.MOUSE_MODE_VISIBLE
			var on_ok := r.pointer_on == (st.view_mode != 0)
			var vis_ok := Display.wanted_mouse == want
			var detail := "look %s, mouse asked %d (want %d), VIEW_MODE %d, pointer_on %s" % [r.look_name, Display.wanted_mouse, want, st.view_mode, r.pointer_on]
			var how := "captured" if pre == Input.MOUSE_MODE_CAPTURED else "hidden"
			if look == "classic":
				var drawn := _sprite_drawn(r)
				_check("%s entered with the mouse %s: OS cursor hidden over the screen, the original pointer %s (%s)" % [
					lv, how, "drawn" if r.pointer_on else "not drawn (VIEW_MODE 0, as the original)", detail],
					vis_ok and on_ok and r.classic and drawn == r.pointer_on)
			else:
				_check("%s %s entered with the mouse %s: the OS cursor is visible (%s)" % [look, lv, how, detail],
					vis_ok and on_ok and not r.classic)
			if lv.begins_with("M6_0") and lv != "M6_04":
				_check("%s %s: the entry script switched the pointer on (VIEW_MODE 1)" % [look, lv], r.pointer_on)
			if lv in ["M5_00", "M9_00"]:
				_check("%s %s: no VIEW_MODE in the level script: pointer off as the original (0357:0CCC)" % [look, lv], not r.pointer_on)
			if lv == "M6_00":
				# a menu closing asks for the capture (PauseMenu.close): undone on the next frame
				Display.mouse(Input.MOUSE_MODE_CAPTURED)
				await _frames(2)
				_check("%s M6_00: a capture asked after entry (menu closed) is undone" % look, Display.wanted_mouse == want)
				# while the tree is paused a menu owns the mouse: the room leaves it alone
				get_tree().paused = true
				Display.mouse(Input.MOUSE_MODE_VISIBLE if look == "classic" else Input.MOUSE_MODE_CAPTURED)
				var asked := Display.wanted_mouse
				await _frames(2)
				_check("%s M6_00: paused (menu open): the room does not touch the mouse mode" % look, Display.wanted_mouse == asked)
				get_tree().paused = false
				await _frames(2)
				_check("%s M6_00: unpaused: the room's mode again" % look, Display.wanted_mouse == want)
			h.queue_free()
			await _frames(2)
	_set_setting("modern")


# ------------------------------------------------------------------ clicks on every hotspot, sizes, aspects, scales

func _room(lv: String, look: String) -> AgeRoom:
	var r := AgeRoom.new()
	r.handle_f2 = false
	add_child(r)
	r.load_room(lv)
	r.set_look(look)
	return r


func _clicks_grid() -> void:
	# [window size, UI scale]: wider than the picture (pillarbox) and taller (letterbox), three sizes each
	var cases := [[Vector2i(1280, 720), 1.0], [Vector2i(1920, 800), 1.5], [Vector2i(800, 450), 0.75],
		[Vector2i(900, 1000), 1.0], [Vector2i(1200, 1600), 1.5], [Vector2i(640, 900), 0.75]]
	for c in cases:
		var win := get_tree().root
		win.size = c[0]
		win.content_scale_factor = c[1]
		await _frames(2)
		for look in LOOKS:
			var r := _room("M6_00", look)
			var vm := FakeFireVM.new()
			r.vm = vm
			await _frames(2)
			var spots := r.focusable()
			var bad: Array = []
			var hover_bad: Array = []
			for i in spots:
				var at := r.from_surface(r.focus_point(i))
				var n := vm.fired.size()
				_move(at)
				await get_tree().process_frame
				if look == "classic":
					if r.hover != -1 or r.pointer_at != r.focus_point(i) + Vector2i(0, r.band_top):
						hover_bad.append(i)
				elif r.hover != i or r.mouse_default_cursor_shape != Control.CURSOR_POINTING_HAND:
					hover_bad.append(i)
				_button(at, MOUSE_BUTTON_LEFT, true)
				_button(at, MOUSE_BUTTON_LEFT, false)
				await get_tree().process_frame
				if vm.fired.size() != n + 1 or vm.fired[n] != [-(1000 + i), r.click_action] or r.last_dispatch.get("index", -1) != i:
					bad.append(i)
			_check("window %s, UI scale %.2f, %s: real clicks on the %d reachable hotspots fire A(-(1000 + i), %d) once each%s" % [
				c[0], c[1], look, spots.size(), r.click_action, "" if bad.is_empty() else " (wrong: %s)" % [bad]],
				bad.is_empty() and spots.size() == 15)
			_check("window %s, UI scale %.2f, %s: %s%s" % [c[0], c[1], look,
				"no hover feedback, the pointer sprite on the hotspot (as the original)" if look == "classic" else "hover outlines the hotspot, pointing hand (remake aid)",
				"" if hover_bad.is_empty() else " (wrong: %s)" % [hover_bad]], hover_bad.is_empty())
			# empty space: band pixels under no enabled hotspot
			var empty := _empty_pixels(r)
			var n0 := vm.fired.size()
			for p in empty:
				_click(r.from_surface(p))
				await get_tree().process_frame
			_check("window %s, %s: %d clicks on empty space fire nothing" % [c[0], look, empty.size()], empty.size() >= 3 and vm.fired.size() == n0)
			r.queue_free()
			await get_tree().process_frame
	get_tree().root.size = Vector2i(1280, 800)
	get_tree().root.content_scale_factor = 1.0
	await _frames(2)


func _empty_pixels(r: AgeRoom) -> Array:
	var out: Array = []
	for y in range(2, r.data.view_height - 2, 7):
		for x in range(2, 318, 13):
			var p := Vector2i(x, y)
			if AgeRoomData.hit(r.data.hotspots, r.enabled, p) < 0 and AgeRoomData.hit(r.data.hotspots, r.enabled, p + Vector2i(1, 1)) < 0 \
					and AgeRoomData.hit(r.data.hotspots, r.enabled, p - Vector2i(1, 1)) < 0:
				out.append(p)
	var step := maxi(1, out.size() / 6)
	var pick: Array = []
	for i in range(0, out.size(), step):
		pick.append(out[i])
	return pick.slice(0, 6)


# ------------------------------------------------------------------ the button rules

func _buttons() -> void:
	for look in ["classic", "modern"]:
		var r := _room("M6_00", look)
		var vm := FakeFireVM.new()
		r.vm = vm
		await _frames(2)
		var at := r.from_surface(r.focus_point(1))
		_move(at)
		_button(at, MOUSE_BUTTON_LEFT, true)
		await _frames(3)
		_check("%s: holding the left button clicks once (latch, 0357:11C4)" % look, vm.fired == [[-1001, r.click_action]])
		_button(at, MOUSE_BUTTON_RIGHT, true)
		await get_tree().process_frame
		_check("%s: the right button pressed while the left is held: both down, nothing" % look, vm.fired.size() == 1)
		_button(at, MOUSE_BUTTON_RIGHT, false)
		await get_tree().process_frame
		_check("%s: right released, left still down: the left click again (latch cleared at 0357:11F2)" % look, vm.fired.size() == 2)
		_button(at, MOUSE_BUTTON_LEFT, false)
		_button(at, MOUSE_BUTTON_RIGHT, true)
		await get_tree().process_frame
		_check("%s: the right button alone: A(-999, 0x46)" % look, vm.fired.size() == 3 and vm.fired[2] == [-999, 0x46])
		_button(at, MOUSE_BUTTON_LEFT, true)
		await get_tree().process_frame
		_check("%s: left pressed while the right is held: nothing" % look, vm.fired.size() == 3)
		_button(at, MOUSE_BUTTON_LEFT, false)
		_button(at, MOUSE_BUTTON_RIGHT, false)
		r.queue_free()
		await get_tree().process_frame


func _view_mode_off() -> void:
	for look in LOOKS:
		var r := _room("M6_00", look)
		var vm := FakeFireVM.new()
		r.vm = vm
		await _frames(2)
		var at := r.from_surface(r.focus_point(1))
		_move(at)
		await _frames(2)
		r.set_pointer_on(false)
		await _frames(2)
		_click(at)
		_click(at, MOUSE_BUTTON_RIGHT)
		_key(KEY_ENTER)
		_pad(JOY_BUTTON_B)
		await _frames(2)
		var drawn := _sprite_drawn(r) if look == "classic" else false
		_check("%s, VIEW_MODE 0: no click, right button, Enter or pad B acts; no hover; %s" % [look,
			"no pointer drawn" if look == "classic" else "the OS cursor stays (remake aid)"],
			vm.fired.is_empty() and r.hover == -1 and not drawn and Display.wanted_mouse == r.wanted_mouse_mode())
		r.set_pointer_on(true)
		await _frames(2)
		_click(at)
		await get_tree().process_frame
		_check("%s, VIEW_MODE 1 again: the click works" % look, vm.fired.size() == 1 and vm.fired[0][0] == -1001)
		r.queue_free()
		await get_tree().process_frame


func _classic_sprite() -> void:
	var r := _room("M6_00", "classic")
	await _frames(2)
	_move(r.from_surface(Vector2i(100, 60)))
	await _frames(2)
	await get_tree().create_timer(0.35).timeout
	await _frames(2)
	_check("classic: the pointer is one still sprite (frame 0, [0x246e]; no 100 ms cycle in 2D: 0AD9:0AD7)",
		r.pointer_frame == 0 and _sprite_drawn(r, 0))
	var at := r.from_surface(Vector2i(100, 60))
	_button(at, MOUSE_BUTTON_LEFT, true)
	await _frames(2)
	_check("classic: a held button keeps the same sprite (no frame 8 in 2D)", _sprite_drawn(r, 0))
	_button(at, MOUSE_BUTTON_LEFT, false)
	# the band's first row: the sprite is clipped to the band (drawn into the room surface, 0357:1395)
	_move(r.from_surface(Vector2i(100, 0)))
	await _frames(2)
	var above := 0
	for y in range(r.band_top - 4, r.band_top):
		for x in range(96, 105):
			above += int(r.screen[y * 320 + x] != 0)
	_check("classic: at the band's first row the pointer is clipped to the band (pointer y %d = band top %d, nothing above)" % [r.pointer_at.y, r.band_top],
		r.pointer_at.y == r.band_top and above == 0 and _sprite_drawn(r, 0))
	_move(r.from_surface(Vector2i(100, -40)))
	await _frames(2)
	_check("classic: a mouse above the band leaves the pointer on its first row (mouse limits, 0357:0D8E)", r.pointer_at.y == r.band_top)
	r.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------------ keyboard / pad (remake addition)

func _key(k: Key, shift := false) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.shift_pressed = shift
		ev.pressed = pressed
		get_viewport().push_input(ev)


func _pad(b: JoyButton) -> void:
	for pressed in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		ev.pressed = pressed
		get_viewport().push_input(ev)


func _keyboard() -> void:
	for look in LOOKS:
		var r := _room("M6_00", look)
		var vm := FakeFireVM.new()
		r.vm = vm
		await _frames(2)
		var reached := {}
		var f := r.focusable()
		for i in f.size():
			_key(KEY_TAB)
			_key(KEY_ENTER)
			await get_tree().process_frame
			if r.focus >= 0:
				reached[r.focus] = true
		var keys_ok := vm.fired.size() == f.size()
		for i in vm.fired.size():
			keys_ok = keys_ok and int(vm.fired[i][0]) <= -1000
		_check("%s: Tab + Enter reach and click all %d reachable hotspots (%d clicks)" % [look, f.size(), vm.fired.size()],
			reached.size() == f.size() and keys_ok)
		var n := vm.fired.size()
		_key(KEY_RIGHT)
		_pad(JOY_BUTTON_A)
		await get_tree().process_frame
		_check("%s: arrow + pad A click the focused hotspot" % look, vm.fired.size() == n + 1 and vm.fired[n][0] == -(1000 + r.focus))
		_pad(JOY_BUTTON_B)
		await get_tree().process_frame
		_check("%s: pad B = the right button A(-999, 0x46)" % look, vm.fired.size() == n + 2 and vm.fired[n + 1] == [-999, 0x46])
		r.queue_free()
		await get_tree().process_frame


## M6_04 (the church) enters with a scripted sequence: VIEW_MODE 0 at entry, and the sequence's flag-8 end CALLs the
## label that switches the pointer back on (VIEW_MODE 1): no click works meanwhile, as the original.
func _church_sequence() -> void:
	_set_setting("modern")
	var h := await _host("M6_04")
	var r: AgeRoom = h.room
	var off_at_entry := not r.pointer_on
	var t0 := Time.get_ticks_msec()
	while not r.pointer_on and Time.get_ticks_msec() - t0 < 30000:
		await get_tree().process_frame
	_check("M6_04: pointer off during the opening sequence, on at its end (%.1f s)" % ((Time.get_ticks_msec() - t0) / 1000.0),
		off_at_entry and r.pointer_on)
	h.queue_free()
	await _frames(2)
