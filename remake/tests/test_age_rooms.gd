extends Node
## AGE 2D rooms (games/age/rooms/): every room loads and matches the export (backdrop, view height, hotspot and
## layer counts, piece rects), a click on every hotspot dispatches its trigger ids (through a VM's run_trigger
## and fire_action, by mouse events in both looks), the original's hit order, the animation sequencer
## (loop / stop / chain / call / draw-stopped, fps timing), the stand-in VM's entry script, keyboard / pad
## focus, F2 (look toggle, saved per game), the classic screen layout (band row) and window resizing.
## Run: godot --headless --path . res://tests/test_age_rooms.tscn -- --game=age

var failures := 0
var checks := 0
## A script error that aborts part of the suite runs fewer checks: that fails too.
const MIN_CHECKS := 128
const EXPORT_INDEX := "res://games/age/data/rooms/rooms.json"   # the foundation's copy of reveng export/rooms


class FakeVM:
	extends RefCounted
	var ran: Array = []
	func run_trigger(level: String, index: int) -> void:
		ran.append([level, index])


class FakeFireVM:
	extends RefCounted
	var fired: Array = []
	func fire_action(key: int, action: int) -> void:
		fired.append([key, action])


func _ready() -> void:
	await get_tree().process_frame
	_check("game picked: age (%s)" % Game.id, Game.id == "age")
	await _rooms()
	await _dispatch_all()
	await _mouse_clicks()
	_hit_order()
	_sequencer()
	await _entry_preview()
	await _keyboard()
	await _f2()
	await _resize()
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


func _room(lv: String) -> AgeRoom:
	var r := AgeRoom.new()
	r.handle_f2 = true
	add_child(r)
	r.load_room(lv)
	return r


func _export_index() -> Dictionary:
	var f := FileAccess.open(EXPORT_INDEX, FileAccess.READ)
	if f == null:
		f = FileAccess.open(ProjectSettings.globalize_path("res://").path_join("../reveng age/export/rooms/rooms.json"), FileAccess.READ)
	return JSON.parse_string(f.get_as_text()).rooms if f else {}


# ------------------------------------------------------------------ every room

func _rooms() -> void:
	var idx := _export_index()
	var levels := AgeRoomData.levels()
	_check("9 2D rooms: %s" % [levels], levels == ["M2_01", "M3_00", "M5_00", "M6_00", "M6_01", "M6_02", "M6_03", "M6_04", "M9_00"])
	_check("export index read (%d rooms)" % idx.size(), idx.size() == 9)
	var heights := {"M2_01": 175, "M3_00": 150, "M5_00": 140, "M6_00": 140, "M6_01": 142, "M6_02": 141, "M6_03": 140,
		"M6_04": 141, "M9_00": 200}
	for lv in levels:
		var r := _room(lv)
		var d := r.data
		var e: Dictionary = idx.get(lv, {})
		_check("%s loads (palette %s, 256 colours)" % [lv, d.palette_name], r.level == lv and d.palette6.size() == 256)
		_check("%s view height %d, band row %d" % [lv, d.view_height, r.band_top],
			d.view_height == heights[lv] and r.band_top == (100 - d.view_height / 2 if d.view_height < 200 else 0))
		_check("%s backdrop %s" % [lv, "64000 indices" if not d.backdrop.is_empty() else "none (3D band)"],
			(d.backdrop.size() == 64000) == (e.get("backdrop") != null))
		_check("%s hotspots %d = export %s" % [lv, d.hotspots.size(), e.get("hotspots")],
			d.hotspots.size() == int(e.get("hotspots", -1)) and r.enabled.size() == d.hotspots.size())
		_check("%s animation layers %d = export %s" % [lv, d.layers.size(), e.get("anim_layers")],
			d.layers.size() == int(e.get("anim_layers", -1)) and r.anims.size() == d.layers.size())
		var pieces_ok := true
		var npieces := 0
		for L in d.layers:
			pieces_ok = pieces_ok and int(L.fps) > 0 and (L.frames as Array).size() > 0
			for fr in L.frames:
				for p in fr:
					npieces += 1
					var s: Dictionary = d.sheets.get(int(p[0]), {})
					if s.is_empty() or int(p[1]) >= (s.rects as Array).size():
						pieces_ok = false
						continue
					var rc: Array = s.rects[int(p[1])]
					pieces_ok = pieces_ok and int(rc[0]) >= 0 and int(rc[1]) < 320 and int(rc[3]) < 200
		_check("%s: %d pieces, every one on a sheet rect, fps > 0" % [lv, npieces], pieces_ok)
		var trig_ok := true
		for i in d.hotspots.size():
			var mine: Array = []
			for t in d.triggers:
				if t.event == "action" and int(t.key) == -(1000 + i):
					mine.append(int(t.index))
			trig_ok = trig_ok and mine == Array(d.hotspots[i].triggers).map(func(x): return int(x))
		_check("%s: hotspot trigger lists = the level's action triggers by key" % lv, trig_ok)
		await get_tree().process_frame
		# composition: nothing running -> the surface is the backdrop, the classic screen black outside the band
		r.set_classic(true)
		r._compose()
		var bd_ok := d.backdrop.is_empty() or r.surface == d.backdrop.slice(0, 320 * d.view_height)
		var band_ok := r.band_top == 0 or r.screen.slice(0, 320 * r.band_top).count(0) == 320 * r.band_top
		_check("%s: surface = backdrop rows 0..%d, black above the band" % [lv, d.view_height - 1], bd_ok and band_ok)
		r.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------------ dispatch

func _dispatch_all() -> void:
	var total := 0
	var expected := 0
	var ok := true
	var fire_ok := true
	for lv in AgeRoomData.levels():
		var r := _room(lv)
		var vm := FakeVM.new()
		r.vm = vm
		var d := r.data
		for h in d.hotspots:
			expected += (h.triggers as Array).size()
		for i in d.hotspots.size():
			# each hotspot alone (the others off), so overlaps don't hide it; one click per trigger, with the
			# click action the trigger answers (param 0 = any code: the default 99)
			for j in d.hotspots.size():
				r.set_hotspot(j, j == i)
			for t in d.hotspots[i].triggers:
				var tr := d.trigger(int(t))
				r.set_click_action(int(tr.param) if int(tr.param) != 0 else AgeRoom.CLICK_ACTION_DEFAULT)
				vm.ran.clear()
				var hit := r.click_at(r.focus_point(i))
				total += 1
				var got := vm.ran.map(func(x): return x[1])
				if hit != i or not (int(t) in got) or r.last_dispatch.key != -(1000 + i) or vm.ran[0][0] != lv:
					ok = false
					print("    %s hotspot %d trigger %d: hit %d, ran %s" % [lv, i, t, hit, got])
		var fvm := FakeFireVM.new()
		r.vm = fvm
		r.set_click_action(57)
		for i in d.hotspots.size():
			for j in d.hotspots.size():
				r.set_hotspot(j, j == i)
			r.click_at(r.focus_point(i))
			fire_ok = fire_ok and fvm.fired.size() > 0 and fvm.fired[-1] == [-(1000 + i), 57]
		r.queue_free()
	_check("every hotspot click dispatches each of its trigger ids (%d clicks = triggers listed, run_trigger)" % total,
		ok and total == expected and total > 20)
	_check("with a VM that has fire_action: action(-(1000 + i), click action)", fire_ok)
	var r := _room("M6_00")
	var vm := FakeVM.new()
	r.vm = vm
	r.set_click_action(99)
	r.click_at(r.focus_point(3))   # hotspot 3 answers 50/51/53/54 only
	_check("M6_00 hotspot 3 with action 99: no trigger, dispatch still recorded", vm.ran.is_empty() and r.last_dispatch.index == 3)
	r.set_click_action(51)
	r.click_at(r.focus_point(3))
	_check("M6_00 hotspot 3 with action 51: trigger 46", vm.ran.map(func(x): return x[1]) == [46])
	r.right_click()
	_check("right button: action 0x46 on the world key -999", r.last_dispatch.key == -999 and r.last_dispatch.action == 0x46)
	var n := r.dispatch_count
	_check("a click outside every hotspot dispatches nothing", r.click_at(Vector2i(160, 139)) == -1 and r.dispatch_count == n)
	r.queue_free()
	await get_tree().process_frame


## Real mouse events through the viewport, in both looks.
func _mouse_clicks() -> void:
	for look in [false, true]:
		var r := _room("M6_00")
		r.set_classic(look)
		await get_tree().process_frame
		var vm := FakeVM.new()
		r.vm = vm
		var p := r.focus_point(0)
		var at := r.from_surface(p)
		_check("%s look: surface -> window -> surface round trip at %s" % ["classic" if look else "remake", p], r.to_surface(at) == p)
		_click(at, MOUSE_BUTTON_LEFT)
		await get_tree().process_frame
		_check("%s look: a mouse click on hotspot 0 dispatches trigger 7" % ("classic" if look else "remake"),
			r.last_dispatch.get("index", -1) == 0 and vm.ran.map(func(x): return x[1]) == [7])
		if look:
			_check("classic: the pointer is drawn at the click (screen %s, band row %d)" % [r.pointer_at, r.band_top],
				r.pointer_at == Vector2i(p.x, p.y + r.band_top))
			# a press below the band: the pointer stays on the band's last row (mouse limits)
			r._mouse_moved(r._classic_view.position + r._classic_view.size * Vector2(0.5, 0.99))
			_check("classic: the pointer is confined to the band (y %d)" % r.pointer_at.y,
				r.pointer_at.y == r.band_top + r.data.view_height - 1)
		else:
			r._mouse_moved(at)
			_check("remake: hover outlines hotspot 0, pointing-hand cursor", r.hover == 0 and r.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND)
		r.queue_free()
		await get_tree().process_frame


func _click(at: Vector2, button: MouseButton) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		# window coordinates: the canvas is stretched (project stretch mode canvas_items)
		var w := get_tree().root.get_final_transform() * at
		ev.position = w
		ev.global_position = w
		get_viewport().push_input(ev)


## 0357:10A7: the first enabled hotspot in index order wins; a disabled one is skipped.
func _hit_order() -> void:
	var d := AgeRoomData.load_room("M6_00")
	# hotspot 8 (210..235, 79..141) lies inside hotspot 10 (190..231, 24..133): index 8 is tested first
	var en: Array = []
	for h in d.hotspots:
		en.append(true)
	_check("overlap: (220, 100) -> hotspot 8 (before 10)", AgeRoomData.hit(d.hotspots, en, Vector2i(220, 100)) == 8)
	en[8] = false
	_check("overlap: hotspot 8 off -> hotspot 10", AgeRoomData.hit(d.hotspots, en, Vector2i(220, 100)) == 10)
	_check("rect edges inclusive: (239, 38) and (270, 94) in hotspot 0",
		AgeRoomData.hit(d.hotspots, en, Vector2i(239, 38)) == 0 and AgeRoomData.hit(d.hotspots, en, Vector2i(270, 94)) == 0)
	_check("(238, 38) outside hotspot 0", AgeRoomData.hit(d.hotspots, en, Vector2i(238, 38)) != 0)


# ------------------------------------------------------------------ animation sequencer

func _sequencer() -> void:
	var a := AgeRoomAnims.new()
	a.setup([{"fps": 10, "frames": [[], [], [], []]}, {"fps": 10, "frames": [[], [], []]},
		{"fps": 9, "frames": [[], []]}])
	_check("period 1000 / fps: 100, 100, 111 ms", a.period_ms == PackedInt32Array([100, 100, 111]))
	_check("at load: everything stopped, nothing drawn", a.visible().is_empty())
	a.start(0, AgeRoomAnims.LOOP, 0)
	a.advance(99.0)
	_check("loop: still frame 0 after 99 ms", a.frame[0] == 0)
	a.advance(1.0)
	_check("loop: frame 1 after 100 ms", a.frame[0] == 1)
	a.advance(300.0)
	_check("loop: wraps 3 -> 0", a.frame[0] == 0 and a.running[0] == 1)
	a.start(1, 0, 0)
	a.advance(1000.0)
	_check("no loop: stops on its last frame (2), not drawn when stopped", a.frame[1] == 2 and a.running[1] == 0
		and not a.visible().any(func(v): return v[0] == 1))
	a.set_flags(1, AgeRoomAnims.DRAW_STOPPED, 0)
	_check("flag 4: a stopped layer is drawn at its frame", a.visible().any(func(v): return v == [1, 2]))
	var called: Array = []
	a.call_label.connect(func(l): called.append(l))
	a.start(1, AgeRoomAnims.CHAIN | AgeRoomAnims.CALL_AT_END, 2)
	a.advance(300.0)
	_check("flag 2 starts layer `link` at its end, flag 8 calls label `link`", a.running[2] == 1 and called == [2])
	a.stop(0)
	var f := a.frame[0]
	a.advance(500.0)
	_check("ANIM_STOP freezes, ANIM_RESUME goes on", a.frame[0] == f)
	a.resume(0)
	a.advance(100.0)
	_check("ANIM_RESUME: next frame after one period", a.frame[0] == (f + 1) % 4)


func _entry_preview() -> void:
	var r := _room("M6_00")
	r.enter()
	_check("entry: A(-999, 0x63) runs triggers %s" % [r.last_dispatch.triggers], r.last_dispatch.key == -999
		and r.last_dispatch.action == 0x63 and 1 in r.last_dispatch.triggers)
	_check("stand-in VM: click action = gvar20 + 50 = 50", r.click_action == 50)
	_check("stand-in VM: HOTSPOT 10 0 at entry", not r.hotspot_enabled(10) and r.hotspot_enabled(0))
	_check("stand-in VM: layers 14, 5 running, 16 started and stopped, 0 and 9 drawn stopped",
		r.anims.running[14] == 1 and r.anims.running[5] == 1 and r.anims.running[16] == 0
		and r.anims.visible().any(func(v): return v[0] == 0) and r.anims.visible().any(func(v): return v[0] == 9))
	await get_tree().process_frame
	r._compose()
	_check("an animation layer changes the surface and marks the mask", r.mask.count(255) > 0
		and r.surface != r.data.backdrop.slice(0, 320 * r.data.view_height))
	var f14 := r.anims.frame[14]
	r.anims.advance(250.0)
	_check("layer 14 (10 fps) two frames on after 250 ms", r.anims.frame[14] == (f14 + 2) % r.anims.count[14])
	r.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------------ keyboard / pad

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
	var r := _room("M6_00")
	var vm := FakeVM.new()
	r.vm = vm
	var f := r.focusable()
	_check("M6_00: %d of 15 hotspots reachable (13 is under none, 4 has no trigger but is reachable)" % f.size(),
		f.size() == 15 and r.focus_point(4).x >= 0)
	_key(KEY_TAB)
	_check("Tab: focus on the first hotspot", r.focus == f[0])
	_key(KEY_TAB)
	_key(KEY_TAB, true)
	_check("Tab, Shift+Tab: back on the first", r.focus == f[0])
	var x0 := r.focus_point(r.focus).x
	_key(KEY_LEFT)
	_check("Left: a hotspot further left (%d -> %d)" % [x0, r.focus_point(r.focus).x], r.focus_point(r.focus).x < x0)
	var y0 := r.focus_point(r.focus).y
	_pad(JOY_BUTTON_DPAD_DOWN)
	_check("D-pad down: a hotspot further down", r.focus_point(r.focus).y > y0)
	var at := r.focus
	_key(KEY_ENTER)
	_check("Enter: clicks the focused hotspot %d" % at, r.last_dispatch.get("index", -1) == at)
	r.set_focus(0)
	_pad(JOY_BUTTON_A)
	_check("pad A: clicks the focused hotspot 0 (trigger 7)", r.last_dispatch.index == 0 and vm.ran[-1][1] == 7)
	_pad(JOY_BUTTON_B)
	_check("pad B: the right button", r.last_dispatch.kind == "right")
	r.set_classic(true)
	r.set_focus(9)
	var p := r.focus_point(9)
	_check("classic: focus moves the original pointer onto the hotspot", r.pointer_at == Vector2i(p.x, p.y + r.band_top))
	_key(KEY_ENTER)
	_check("classic: Enter clicks at the pointer -> hotspot 9", r.last_dispatch.index == 9)
	r.set_hotspot(9, false)
	_check("a disabled hotspot leaves the focus cycle", not (9 in r.focusable()) and r.focus != 9)
	r.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------------ F2 and layout

func _setting() -> String:
	var cfg := ConfigFile.new()
	cfg.load(Game.settings_path())
	return str(cfg.get_value("display", "cockpit", "modern"))


func _f2() -> void:
	var r := _room("M6_02")
	r.set_look("modern")
	await get_tree().process_frame
	var seen: Array = []
	r.look_changed.connect(func(c): seen.append(c))
	_check("remake look: remake view shown, classic hidden", r._remake_view.visible and not r._classic_view.visible)
	_key(KEY_F2)
	await get_tree().process_frame
	_check("F2: original look (classic view, saved 'classic' in %s)" % Game.settings_path(),
		r.classic and r._classic_view.visible and not r._remake_view.visible and _setting() == "classic" and seen == [true])
	_check("classic: the screen texture is 320x200", r._classic_view.texture != null and r._classic_view.texture.get_size() == Vector2(320, 200))
	_key(KEY_F2)
	await get_tree().process_frame
	_check("F2 again: remade cockpit setting = remake look", not r.classic and r.look_name == "remade" and _setting() == "remade" and seen == [true, false])
	_key(KEY_F2)
	_check("F2 a third time: back to modern", r.look_name == "modern" and not r.classic)
	r.handle_f2 = false
	_key(KEY_F2)
	_check("handle_f2 off (a host cockpit owns F2): F2 ignored", r.look_name == "modern")
	var r2 := AgeRoom.new()
	Game.settings_path()
	var cfg := ConfigFile.new()
	cfg.load(Game.settings_path())
	cfg.set_value("display", "cockpit", "classic")
	cfg.save(Game.settings_path())
	add_child(r2)
	_check("a new room starts in the saved look (classic)", r2.classic)
	r2.queue_free()
	cfg.set_value("display", "cockpit", "modern")
	cfg.save(Game.settings_path())
	r.queue_free()
	await get_tree().process_frame


func _resize() -> void:
	var r := _room("M6_00")
	var win := get_tree().root
	for sz in [Vector2i(1280, 800), Vector2i(1000, 900), Vector2i(1920, 1080), Vector2i(640, 360)]:
		win.size = sz
		await get_tree().process_frame
		await get_tree().process_frame
		var area := r.get_viewport_rect().size
		r.set_classic(true)
		r._layout()
		var c := r._classic_view
		var k := minf(area.x / 320.0, area.y / 200.0)
		var classic_ok := absf(c.size.x / c.size.y - 1.6) < 0.01 and absf(c.size.x - 320.0 * maxf(k, 1.0)) < 1.0 \
			and absf(c.position.x * 2.0 + c.size.x - area.x) < 2.0 and absf(c.position.y * 2.0 + c.size.y - area.y) < 2.0
		r.set_classic(false)
		r._layout()
		var m := r._remake_view
		var remake_ok := absf(m.size.x / m.size.y - 320.0 / 140.0) < 0.01 and (absf(m.size.x - area.x) < 1.0 or absf(m.size.y - area.y) < 1.0)
		_check("window %s (area %s): classic fills it at 1.6:1, centred; remake fits 320:140" % [sz, area], classic_ok and remake_ok)
	win.size = Vector2i(1280, 800)
	r.queue_free()
	await get_tree().process_frame
