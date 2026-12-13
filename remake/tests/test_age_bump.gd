extends Node
## AGE bump events (README "AGE bump events"): the runtime's bump test (AgeLevelRuntime.bump_tick, the original's
## 14D0:0802..08FF: every drawn object not of node kind 3 within its radius + params 0x14 (15; M1_01 50, M4_00 10) of the view on x and z
## raises A(-index, 97) every tick), and the M1_00 inflatable barriers (PASSVERT, id 430, obj#128 / #129) in real
## play: the FORMEC driven by the move action through the 3D host with the scripts on. Covered:
##   * audit: every param-97 action trigger of every AGE level: each object it keys fires it when the view stands
##     next to it (headless runtime), never from beyond R + 15, never for a kind-3 object; the drawn list's cap;
##   * the barrier flow, for both barriers, in the remake look and in F2: the Decompressor (item 25) from the
##     Tekno obj#185 (communication, T201); driving up inflates the barrier (T159: ACTOR_GOTO 1, var 1) before
##     contact, the morph PASSVERT -> PASSVE01 runs to the end (F2: the blended mesh 30 units tall; remake: the
##     art rig posed raised); it blocks; the Decompressor used on it deflates it (T162: var 2, SOLID_OFF): driven
##     through; used again it re-inflates and blocks (var 1, SOLID_ON); obj#128 only: T163 (near_repeat, w2 10)
##     resets it every 10 s near it (ACTOR_GOTO 2 = flat, SOLID_ON, var 0) and the next bump inflates it again.
## Run: godot --headless --path . res://tests/test_age_bump.tscn -- --game=age   (run_tests.sh adds --game=age)

var failures := 0
var checks := 0
const MIN_CHECKS := 30
const DRIVE_S := 8.0
const ITEM_DECOMPRESSOR := 25
const TEKNO := 185
## The barriers: [obj index, x, z]; both lie across an x road (yaw 90 / 270: the 80-unit side along z).
const BARRIERS := [[129, 628.0, -2890.0], [128, -2590.0, 576.0]]


func _ready() -> void:
	await get_tree().process_frame
	if Game.id != "age":
		_check("run with -- --game=age (current game: %s)" % Game.id, false)
		_finish()
		return
	await _audit()
	await _barriers(false)
	await _barriers(true)
	Engine.time_scale = 1.0
	_finish()


func _finish() -> void:
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	get_tree().quit(0 if failures == 0 else 1)


func _check(what: String, ok: bool) -> void:
	checks += 1
	if ok:
		print("  ok   " + what)
	else:
		failures += 1
		print("  FAIL " + what)


# ------------------------------------------------------------------ audit (headless runtimes)

## Every 3D level with param-97 triggers: each object a bump trigger keys, the view put next to it (inside
## R + 15 on both axes) -> A(-index, 97) raised and a near-list trigger matches it; the view put just outside
## (R + 15 on one axis) -> not raised. Kind-3 objects never bump.
func _audit() -> void:
	var total := 0
	var fired := 0
	var none_outside := true
	var bad: Array = []
	for level in ["M1_00", "M1_01", "M2_00", "M4_00", "M4_01"]:
		var rt := await _level(level)
		var vm: AgeEventVM = rt.vm
		var objs: Array = rt.world.objects
		var me := rt.player_obj()
		var margin := int(rt.level_data.params[10])
		var want := int({"M1_00": 15, "M1_01": 50, "M2_00": 15, "M4_00": 10, "M4_01": 15}[level])  # the .DAT params
		_check("%s: the bump margin = params word 0x14 (%d, the level file's %d)" % [level, margin, want], margin == want)
		var keyed := {}
		for ti in vm.near_actions:
			var t: Dictionary = vm.triggers[ti]
			for o in objs:
				if o != me and vm.key_match(int(t.key), -o.index) and not keyed.has(o.index):
					keyed[o.index] = ti
		for i in keyed:
			var o: WorldObj = objs[i]
			if o.hidden:
				o.hidden = false   # shown for the test (some are shown by the story)
			var r := AgeLevelRuntime._model_radius(o) + margin
			total += 1
			# next to it (inside on both axes)
			me.pos = Vector3(o.pos.x + r - 1, me.pos.y, o.pos.z - (r - 1))
			rt.bumps.clear()
			await rt.bump_tick()
			var hit := rt.bumps.any(func(b) -> bool: return int(b[1]) == i)
			if hit and rt._node_kind(i) != 3:
				fired += 1
			else:
				bad.append("%s #%d %s" % [level, i, o.model_name])
			# just outside on x
			me.pos = Vector3(o.pos.x + r, me.pos.y, o.pos.z)
			rt.bumps.clear()
			await rt.bump_tick()
			if rt.bumps.any(func(b) -> bool: return int(b[1]) == i):
				none_outside = false
		# kind 3 objects never bump, whatever the distance
		var k3 := -1
		for o in objs:
			if rt._node_kind(o.index) == 3 and not o.hidden:
				k3 = o.index
				break
		if k3 >= 0:
			me.pos = Vector3(objs[k3].pos.x, me.pos.y, objs[k3].pos.z)
			rt.bumps.clear()
			await rt.bump_tick()
			_check("%s: a kind-3 object (#%d %s) under the view raises no bump" % [level, k3, objs[k3].model_name],
				not rt.bumps.any(func(b) -> bool: return int(b[1]) == k3))
		var dl := rt.drawn_list()
		_check("%s: the drawn list is cut at 64 (%d)" % [level, dl.size()], dl.size() <= AgeLevelRuntime.DRAWN_MAX)
		rt.queue_free()
		await get_tree().process_frame
	_check("audit: every object of every param-97 trigger (%d) raises A(-index, 97) next to the view, matched by its trigger (%d fired; failed: %s)" % [total, fired, bad],
		total == 17 and fired == total)
	_check("audit: none from R + 15 away on one axis", none_outside)
	# the barrier's own trigger run headless: T159 inflates (ACTOR_GOTO 1 -> morph up), var 1, once
	var rt2 := await _level("M1_00")
	var b: WorldObj = rt2.world.objects[129]
	var me2 := rt2.player_obj()
	me2.pos = Vector3(b.pos.x - 110, me2.pos.y, b.pos.z)
	await rt2.run_ticks(3)
	_check("headless M1_00: the view 110 units from barrier obj#129: bumped, T159 -> var 1 (var %d), the inflate morph started (frame %.0f)" % [b.var_byte, b.morph_frame],
		b.var_byte == 1 and b.morph_frame > 0.0)
	rt2.queue_free()
	await get_tree().process_frame


func _level(level: String) -> AgeLevelRuntime:
	var st := AgeState.new()
	st.new_game()
	var rt := AgeLevelRuntime.new()
	add_child(rt)
	rt.setup(level, st)
	await rt.start()
	return rt


# ------------------------------------------------------------------ the barriers in play

func _build(level: String) -> AgeMain:
	var st: AgeState = Game.state()
	st.new_game()
	AgeScriptStats.of(st).reset()
	var m: AgeMain = load("res://games/age/scenes/age_main.tscn").instantiate()
	m.manual = true
	m.scripts_on = true
	add_child(m)
	m.build(level)
	for i in 5:
		await get_tree().process_frame
	return m


func _free(m: AgeMain) -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right"]:
		Input.action_release(a)
	m.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _place(m: AgeMain, x: float, z: float, h: float) -> void:
	var y := m.player.global_position.y
	var g := WorldLoader.to_godot([x, 0.0, z])
	m.player.global_position = Vector3(g.x, y, g.z)
	m.player.rotation = Vector3(0, -deg_to_rad(h), 0)
	await get_tree().physics_frame
	await get_tree().process_frame


func _drive(action: String, pred: Callable, limit := DRIVE_S) -> bool:
	Input.action_press(action)
	var t0 := Time.get_ticks_msec()
	var ok := false
	while Time.get_ticks_msec() - t0 < int(limit * 1000.0):
		await get_tree().physics_frame
		if pred.call():
			ok = true
			break
	Input.action_release(action)
	return ok


func _wait(pred: Callable, limit := DRIVE_S) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(limit * 1000.0):
		await get_tree().process_frame
		if pred.call():
			return true
	return false


func _orig(m: AgeMain) -> Vector3:
	return WorldLoader.to_original(m.player.global_position)


## The barrier's drawn height in metres: F2 = the blended original mesh (WorldObj.set_morph_frame), remake =
## the art rig's ridge plate (door-art mode).
func _height(b: WorldObj, classic: bool) -> float:
	if classic:
		var mi := b.visual as MeshInstance3D
		return mi.mesh.get_aabb().size.y if mi and mi.mesh else -1.0
	var ridge := b.visual.find_child("Ridge", true, false) as Node3D if b.visual else null
	return ridge.position.y if ridge else -1.0


func _barriers(classic: bool) -> void:
	var look := "F2" if classic else "remake look"
	var m := await _build("M1_00")
	var rt := m.scripts.runtime
	await _wait(func() -> bool: return not rt.frozen and not m.scripts.drives_player(), 30.0)
	for n in rt.npcs:
		if int(n.get("obj_index", -1)) != TEKNO:
			n["hp"] = 0   # no Being in the way
	m.set_classic_look(classic)
	var g: AgeGameplay = m.gameplay
	var sel := AgeSelector.of(Game.state())
	# the Decompressor: talk to the Tekno (the original's F6 twice: select, then communication), T201 ITEM_PUT 25
	await _place(m, 656.0, 3600.0, 0.0)
	var r := g.combat.interact(TEKNO)
	await _wait(func() -> bool: return sel.is_carried(ITEM_DECOMPRESSOR), 4.0)
	_check("%s: the Tekno obj#185 (communication, T201): %s, the Decompressor (25) carried" % [look, r],
		r == "talk" and sel.is_carried(ITEM_DECOMPRESSOR))
	Engine.time_scale = 2.0
	for e in BARRIERS:
		await _barrier(m, rt, g, sel, int(e[0]), float(e[1]), float(e[2]), classic, look)
	Engine.time_scale = 1.0
	await _free(m)


func _barrier(m: AgeMain, rt: AgeLevelRuntime, g: AgeGameplay, sel: AgeSelector, bi: int, bx: float, bz: float, classic: bool, look: String) -> void:
	var b: WorldObj = m.loader.objects[bi]
	var tag := "%s barrier obj#%d" % [look, bi]
	var flat_h := _height(b, classic)
	_check("%s: at load flat (var %d, frame %.0f, drawn height %.2f m), solid (%s)" % [tag, b.var_byte, b.morph_frame, flat_h, b.solid],
		b.var_byte == 0 and b.morph_frame == 0.0 and b.solid and flat_h >= 0.0 and flat_h < (0.6 if classic else 0.2))
	# drive up from the west along the road: the bump comes before contact (|dx| < 115)
	await _place(m, bx - 260.0, bz, 90.0)
	rt.bumps.clear()
	var bumped := await _drive("move_forward", func() -> bool: return b.var_byte == 1, 6.0)
	var at := _orig(m)
	_check("%s: driving up, T159 ran (var 1) at %.0f units (< 115, before contact)" % [tag, bx - at.x],
		bumped and bx - at.x < 115.0 and bx - at.x > 40.0)
	# keep pushing: blocked; the morph runs to the end meanwhile
	await _drive("move_forward", func() -> bool: return false, 2.0)
	at = _orig(m)
	await _wait(func() -> bool: return b.morph_frame >= 31.0, 4.0)
	await get_tree().process_frame
	var up_h := _height(b, classic)
	_check("%s: blocked by the inflated barrier (stopped at x %.0f, its west side %.0f)" % [tag, at.x, bx - 30.0], at.x < bx - 25.0)
	_check("%s: the morph PASSVERT -> PASSVE01 ran to the end (frame %.0f), drawn %.2f m tall (was %.2f)" % [tag, b.morph_frame, up_h, flat_h],
		b.morph_frame >= 31.0 and up_h > (1.6 if classic else 1.5))
	# the Decompressor used on it: deflated (T162 var 1 -> ACTOR_GOTO 2, SOLID_OFF, var 2)
	sel.select(ITEM_DECOMPRESSOR)
	var used := g.combat.use_on(bi)
	await _wait(func() -> bool: return b.var_byte == 2 and b.morph_frame <= 0.0, 4.0)
	await get_tree().process_frame
	_check("%s: the Decompressor used on it (%s): var 2, deflated (frame %.0f, %.2f m), not solid (%s)" % [tag, used, b.morph_frame, _height(b, classic), b.solid],
		used and b.var_byte == 2 and b.morph_frame <= 0.0 and not b.solid and _height(b, classic) < (0.6 if classic else 0.2))
	var through := await _drive("move_forward", func() -> bool: return _orig(m).x > bx + 60.0, 6.0)
	_check("%s: deflated, driven across (x %.0f; the bump ignores var 2: var %d)" % [tag, _orig(m).x, b.var_byte], through and b.var_byte == 2)
	# used again (from the east side): inflated and solid again (T162 else: ACTOR_GOTO 1, SOLID_ON, var 1)
	await _place(m, bx + 100.0, bz, 270.0)
	used = g.combat.use_on(bi)
	await _wait(func() -> bool: return b.var_byte == 1 and b.morph_frame >= 31.0, 4.0)
	_check("%s: used again: var 1, inflated (frame %.0f), solid (%s)" % [tag, b.morph_frame, b.solid], used and b.var_byte == 1 and b.morph_frame >= 31.0 and b.solid)
	var crossed := await _drive("move_forward", func() -> bool: return _orig(m).x < bx - 40.0, 3.0)
	_check("%s: blocked again from the east (x %.0f)" % [tag, _orig(m).x], not crossed and _orig(m).x > bx + 25.0)
	if bi != 128:
		return
	# T163 (near_repeat on obj#128, every 10 s while it is shown and within the view range): ACTOR_GOTO 2 (flat),
	# SOLID_ON, var 0; out of bump range (200 units off) it stays flat; driving up again re-inflates it
	await _place(m, bx + 300.0, bz, 270.0)
	var reset := await _wait(func() -> bool: return b.var_byte == 0, 12.0)
	await _wait(func() -> bool: return b.morph_frame <= 0.0, 4.0)
	_check("%s: T163 (every 10 s near it): reset to var 0, flat (frame %.0f), solid (%s)" % [tag, b.morph_frame, b.solid],
		reset and b.var_byte == 0 and b.morph_frame <= 0.0 and b.solid)
	var again := await _drive("move_forward", func() -> bool: return b.var_byte == 1, 6.0)
	_check("%s: driving up after the reset inflates it again (var %d at %.0f units)" % [tag, b.var_byte, _orig(m).x - bx], again and _orig(m).x - bx < 115.0)
