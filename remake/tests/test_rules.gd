extends Node
## Headless checks of the smaller engine rules: hands on pickup, dialogue exits, the message line, rest
## pacing, the arrival heal, zone records, ITEM_TAKE on armour, event dispatch details, death orbit,
## the INTER backdrop, the subtype-6 field and the animal slot count.
## Run: godot --headless --path . res://tests/test_rules.tscn

const MainScene := preload("res://scenes/main.tscn")
const MainScript := preload("res://games/ge/scripts/main.gd")

var failures := 0
var checks := 0
## A script error that aborts part of the suite runs fewer checks: that fails too.
const MIN_CHECKS := 49 + 27  # + 27 in tests/qol_checks.gd


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # WAIT pauses the tree
	GameState.set_language("fr")
	await _pickup_hand()
	await _dialogue_exit()
	await _message_line()
	await _rest_pacing()
	await _arrival()
	await _zones()
	await _item_take_armour()
	await _dispatch()
	await _death()
	_inter_backdrop()
	await _field()
	await _animal_slots()
	await _player_fixes()
	await _event_fixes()
	await _dispensers()
	await QolChecks.run(self)  # objective / journal / hints, inventory panel, interaction prompt (tests/qol_checks.gd)
	Engine.time_scale = 1.0
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	Music.quit(failures)


func _spawn(planet: int) -> Node:
	var m := MainScene.instantiate()
	m.planet = planet
	m.test_mode = true
	m.auto_answer = 1
	add_child(m)
	await get_tree().process_frame
	await get_tree().physics_frame
	m.stats.godmode = true
	return m


func _free(m: Node) -> void:
	m.queue_free()
	await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## A crosshair collider stand-in for main._what().
func _target(idx: int) -> Node:
	var n := Node.new()
	n.set_meta("obj_index", idx)
	add_child(n)
	return n


func _put_player(m: Node, orig: Vector3) -> void:
	var g := WorldLoader.to_godot([orig.x, 0.0, orig.z])
	m.player.global_position = Vector3(g.x, 0.1, g.z)


## Appends bytecode and a trigger that runs it; returns the trigger.
func _trigger(m: Node, ev: int, key: int, param: int, bytes: Array) -> Dictionary:
	var off: int = m.vm.code.size()
	m.vm.code.append_array(PackedByteArray(bytes))
	var t := {"event_code": ev, "key": key, "param": param, "script_offset": off, "index": 9000 + m.vm.triggers.size(),
		"event": "test"}
	m.vm.triggers.append(t)
	return t


## 1. A world pickup puts a tool / weapon into its hand and makes it the current hand (102F:2585..2597);
## the other hand is disarmed (07A4:24BA).
func _pickup_hand() -> void:
	var m = await _spawn(1)
	var pick := func(holder: int) -> Dictionary:
		for it in GameState.items:
			var w := int(it.world_obj)
			if int(it.holder) == holder and w > 0 and int(it.in_inventory) == 0 and not it.spare \
					and not m.loader.objects[w].hidden and not m.loader.objects[w].in_store and m.loader.objects[w].id != 87:
				return it
		return {}
	var tool: Dictionary = pick.call(0)
	var weapon: Dictionary = pick.call(1)
	if tool.is_empty() or weapon.is_empty():
		_check("1: planet 1 has a free tool and weapon in the world", false)
		await _free(m)
		return
	GameState.hand.tool = -1
	m._armed_hand = "weapon"  # an armed weapon is disarmed by a tool pickup (07A4:24BA)
	_put_player(m, m.loader.objects[int(tool.world_obj)].pos)
	m._on_interact(_target(int(tool.world_obj)))
	var tool_ok: bool = GameState.hand.tool == int(tool.index) and m._current_hand == "tool" and m._armed_hand == ""
	_put_player(m, m.loader.objects[int(weapon.world_obj)].pos)
	m._on_interact(_target(int(weapon.world_obj)))
	_check("1: picked-up tool %s and weapon %s go to their hands and become current (%s, %s, armed '%s')" % [
			tool.name, weapon.name, GameState.hand.tool, GameState.hand.weapon, m._armed_hand],
		tool_ok and GameState.hand.weapon == int(weapon.index) and m._current_hand == "weapon")
	await _free(m)


## 2. Leaving early still runs the exit cleanup (A 0 -> 1, 17E4:3610); a player line that ends the talk
## closes at once; an NPC-to-NPC goto waits for a click (17E4:085C). The last two are unused by the data:
## synthetic records.
func _dialogue_exit() -> void:
	var m = await _spawn(1)
	var db := DialogueDB.open(1, "B")
	var npc: Dictionary = {}
	for k in GameState.npcs:
		if Conversation.can_talk(GameState.npcs[k]):
			npc = GameState.npcs[k]
			break
	npc.A = 0
	var ui := DialogueUI.new()
	m.add_child(ui)
	ui.open(db, npc)
	ui._close()
	await get_tree().process_frame
	_check("2: Esc / right-click out of a conversation still sets A 0 -> 1 (A %d), world unpaused" % npc.A,
		int(npc.A) == 1 and not get_tree().paused)

	# synthetic: scene 0 step 0 = a player line ending the talk; scene 0 step 1 = an NPC goto to step 3
	var sdb := DialogueDB.open(1, "B")
	sdb.data = sdb.data.duplicate(true)
	sdb.records = sdb.data.records
	var end_rec := {"id": 100000, "speaker": "player", "lines": ["bye"], "command": {"op": "end_conversation", "code": "*99"}}
	var goto_rec := {"id": 100001, "speaker": "npc", "lines": ["wait"], "command": {"op": "goto", "code": "$003",
		"target": {"scene": 0, "step": 3}}}
	sdb.records.append(end_rec)
	sdb.records.append(goto_rec)
	var sc: Dictionary = sdb.data.scenes["0"]
	sc["0"] = {"variants": [{"npc_type": null, "cell": "any", "record": sdb.records.size() - 2}]}
	sc["1"] = {"variants": [{"npc_type": null, "cell": "any", "record": sdb.records.size() - 1}]}
	npc.A = 0
	npc.P = 0
	npc.talk_count = 0
	var ui2 := DialogueUI.new()
	m.add_child(ui2)
	var closed := [false]
	ui2.closed.connect(func(): closed[0] = true)
	ui2.open(sdb, npc)
	ui2._on_tone(0)
	_check("2: a player line that ends the talk leaves at once (closed %s, A %d)" % [closed[0], npc.A],
		closed[0] and int(npc.A) == 1 and not get_tree().paused)
	var c := Conversation.new()
	npc.talk_count = 0
	c.start(sdb, npc)
	c.step = 1
	c.npc_turn()
	_check("2: an NPC-to-NPC goto waits for a click (wait %s, step %d)" % [c.wait_click, c.step],
		c.wait_click and c.step == 3)
	await _free(m)


## 4. Message line: 30 ticks per message, a repeat only refreshes, a new one beeps (sound 2), temperature
## warnings only on a free line, the death text holds.
func _message_line() -> void:
	var m = await _spawn(1)
	var hud: Hud = m.hud
	var beeps := [0]
	hud.new_message.connect(func(_t): beeps[0] += 1)
	var quiet: bool = not m.sound_playing()
	m.sound_log.clear()
	hud.show_message("A", 9.0)
	var t0: float = hud._message_time
	hud._process(1.0)
	hud.show_message("A", 1.0)
	var t1: float = hud._message_time
	var beeped_dring: bool = m.sound_log.any(func(e): return int(e[0]) == 2)
	_check("4: fixed 2.1 s per message (%.2f), a repeat refreshes to 2.1 s (%.2f) without a new beep (%d), DRING played %s" % [
			t0, t1, beeps[0], beeped_dring],
		absf(t0 - 2.1) < 0.001 and absf(t1 - 2.1) < 0.001 and beeps[0] == 1 and (beeped_dring or not quiet))
	m.stats.temperature = 2
	hud.show_message("BUSY")
	for i in 3:
		m.stats.tick()
	var kept: String = hud.current_message()
	hud._process(3.0)
	for i in 3:
		m.stats.tick()
	var warned: String = hud.current_message()
	_check("4: temperature warning waits for a free line ('%s' kept, then '%s')" % [kept, warned],
		kept == "BUSY" and warned == GameState.engine_text("temp_low"))
	m.stats.temperature = 10
	# no beep for 'P' + ' W' at offsets 6..7 of the line buffer (12CE:2376), leftover bytes included
	var skip := func(text: String) -> bool:
		m.stop_sound()
		m.sound_log.clear()
		hud._process(3.0)
		hud.show_message(text)
		return hud.beep_skipped and not m.sound_log.any(func(e): return int(e[0]) == 2)
	var direct: bool = skip.call("Please Wait")
	var normal: bool = skip.call("Plus assez de charge")
	skip.call("ABCDEF WXYZ")
	var leftover: bool = skip.call("Passe")  # buffer "Passe\0 WXYZ"
	_check("4: no beep for 'Please Wait' (%s) nor 'Passe' over leftover ' W' (%s); a normal P message beeps (%s)" % [
			direct, leftover, not normal],
		direct and leftover and not normal)
	await _free(m)


## 6. Rest (07A4:0FD4): the world runs twice as fast; no zone / tool ticks.
func _rest_pacing() -> void:
	var m = await _spawn(1)
	m.stats.godmode = false
	m.stats.life = 60
	Input.action_press("rest")
	for i in 4:
		await get_tree().physics_frame
	var fast := Engine.time_scale
	var l0: int = m.stats.life
	var ms0 := Time.get_ticks_msec()
	await get_tree().create_timer(0.7, true, false, true).timeout  # real time
	var real := (Time.get_ticks_msec() - ms0) / 1000.0
	var gained: int = m.stats.life - l0
	Input.action_release("rest")
	for i in 4:
		await get_tree().physics_frame
	# one rest tick = life +1 and the fatigue clamp heal +1, one tick per 2 VGA vsyncs (28.5 ms, x2.45)
	var want: float = MainScript.REST_SPEED
	var expect := real / (SurvivalStats.TICK / want)
	_check("6: resting runs the world at x%.2f (2 vsyncs at 70.086 Hz: x%.2f; life +%d in %.2f s, ~%.0f rest ticks), normal again after (x%.1f)" % [
			fast, 0.07 * 70.086 / 2.0, gained, real, expect, Engine.time_scale],
		absf(fast - 2.4530) < 0.001 and absf(want - 0.07 * 70.086 / 2.0) < 1e-6 and gained >= expect * 1.5 \
		and Engine.time_scale == 1.0)
	m.stats.godmode = true
	await _free(m)


## 7. Arrival (2243:174C..1832): 19 + 29 frames, full restore from a new game's 6/6/1, fatigue frozen.
func _arrival() -> void:
	var s := SurvivalStats.new()
	add_child(s)
	s.set_process(false)
	s.temperature = 6
	s.oxygen = 6
	s.life = 1
	s.arrival_start()
	var frames := 0
	var at19 := {}
	while s.arrival != 0 and frames < 100:
		s.arrival_step()
		frames += 1
		if frames == 19:
			at19 = {"life": s.life, "oxygen": s.oxygen, "temperature": s.temperature, "arrival": s.arrival}
	_check("7: arrival heal takes 48 frames (%d), after 19: %s, end: life %d oxygen %d temp %d" % [
			frames, at19, s.life, s.oxygen, s.temperature],
		frames == 48 and s.life == 137 and s.oxygen == 19 and s.temperature == 10 and at19.life == 77 \
		and at19.oxygen == 15 and at19.temperature == 10 and at19.arrival == -1)
	s.arrival_start()
	s.moving = true
	s.fatigue = 5
	for i in 12:
		s.tick()
	var frozen := s.fatigue
	s.arrival = 0
	for i in 12:
		s.tick()
	_check("7: fatigue frozen during the arrival (%d), counts again after (%d)" % [frozen, s.fatigue],
		frozen == 5 and s.fatigue > 5)
	s.queue_free()
	# in the game: the heal runs one step per 50 ms frame after arrival_start
	var m = await _spawn(1)
	m.stats.godmode = false
	m.stats.life = 40
	m.stats.oxygen = 3
	m.stats.arrival_start()
	await _wait(ArrivalFx.DURATION + 0.4)
	_check("7: in game the arrival restores life %d oxygen %d (counter %d)" % [m.stats.life, m.stats.oxygen, m.stats.arrival],
		m.stats.life == 137 and m.stats.oxygen == 19 and m.stats.arrival == 0)
	# a load from another world's slot: the world load sets the counter (1B7D:19C5), then the slot is
	# restored (1B7D:1A34) and healed; a same-world load has no arrival
	m.stats.life = 30
	m.stats.oxygen = 4
	var saved: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(m)))
	await _free(m)
	var results := []
	for switches in [true, false]:
		MainScript._pending_save = saved.duplicate(true)
		MainScript._load_switches_world = switches
		var r := MainScene.instantiate()  # not _spawn: god mode would pin life at its maximum
		r.planet = 1
		r.test_mode = true
		r.auto_answer = 1
		add_child(r)
		await get_tree().process_frame
		var started: int = r.stats.arrival
		var life0: int = r.stats.life
		await _wait(ArrivalFx.DURATION + 0.4)
		results.append([started, life0, r.stats.life, r.stats.oxygen])
		await _free(r)
	_check("7: load switching world: arrival %d from life %d -> %d oxygen %d; same world: arrival %d, life %d -> %d" % [
			results[0][0], results[0][1], results[0][2], results[0][3], results[1][0], results[1][1], results[1][2]],
		results[0][0] > 0 and results[0][1] < 137 and results[0][2] == 137 and results[0][3] == 19
		and results[1][0] == 0 and results[1][2] < 60 and results[1][3] <= 4)


## 8. Zone records (M8): per-record inside flags; ZONE_OFF while inside fires no leave; duplicate ids fire
## separately; only 100..199; nothing while the tractor lock is set.
func _zones() -> void:
	var m = await _spawn(1)
	# an empty spot, away from every real zone
	var spot := Vector3.INF
	var b: Rect2 = m.loader.bounds
	for i in 400:
		var q := Vector3(b.position.x + b.size.x * randf(), 0, b.position.y + b.size.y * randf())
		var busy := func(v: Vector3) -> bool:
			return m.loader.zones_at(v).any(func(id): return id >= 100 and id < 300)
		if not busy.call(q) and not busy.call(q + Vector3(300, 0, 0)):
			spot = q
			break
	if spot == Vector3.INF:
		_check("8: found an empty spot", false)
		await _free(m)
		return
	var box := func(id: int) -> Dictionary:
		return {"x1": spot.x - 30, "z1": spot.z - 30, "x2": spot.x + 30, "z2": spot.z + 30, "id": id}
	m.loader.zones.append(box.call(190))
	m.loader.zones.append(box.call(190))  # same id: fires separately
	m.loader.zones.append(box.call(50))   # below 100: no events
	_trigger(m, EventVM.Ev.ZONE_ENTER, 190, 0, [0x09, 5, 1, 0x00])   # enter: charge +1
	_trigger(m, EventVM.Ev.ZONE_LEAVE, 190, 0, [0x09, 0, 1, 0x00])   # leave: shield +1
	_trigger(m, EventVM.Ev.ZONE_ENTER, 50, 0, [0x09, 1, 1, 0x00])    # temperature +1 (must not run)
	m.stats.charge = 0
	m.stats.shield = 0
	m.stats.temperature = 10
	_put_player(m, spot)
	await _wait(0.3)
	var entered: int = m.stats.charge
	m.vm._zone_set(190, true)  # ZONE_OFF while inside
	await _wait(0.2)
	var left_off: int = m.stats.shield
	_put_player(m, spot + Vector3(300, 0, 0))
	await _wait(0.2)
	var left_away: int = m.stats.shield
	m.vm._zone_set(190, false)  # ZONE_ON while outside: the stale flags fire the leave now
	await _wait(0.2)
	var left_on: int = m.stats.shield
	_check("8: two id-190 records enter twice (%d); ZONE_OFF inside: no leave (%d, %d away); ZONE_ON outside: leave x2 (%d); id 50 silent (temp %d)" % [
			entered, left_off, left_away, left_on, m.stats.temperature],
		entered == 2 and left_off == 0 and left_away == 0 and left_on == 2 and m.stats.temperature == 10)
	# tractor lock: no zone events at all
	m.stats.charge = 0
	var carrier: WorldObj = m.loader.objects[1]
	var carrier_pos := carrier.pos
	carrier.pos = Vector3(spot.x, carrier.pos.y, spot.z)
	m._locked_body = carrier
	await _wait(0.3)
	var locked_enter: int = m.stats.charge
	m._locked_body = null
	carrier.pos = carrier_pos
	m.player.controls_enabled = true
	await _wait(0.2)
	_check("8: no zone events while locked (%d), enter once unlocked (%d)" % [locked_enter, m.stats.charge],
		locked_enter == 0 and m.stats.charge == 2)
	await _free(m)


## 9. ITEM_TAKE on armour (0E4F:0AD5..0B30): shield into the item, shield 0, armour off; an armed tool is
## disarmed.
func _item_take_armour() -> void:
	var m = await _spawn(1)
	var armour := -1
	var tool := -1
	for it in GameState.items:
		if int(it.holder) == 3 and armour < 0:
			armour = int(it.index)
		if int(it.holder) == 0 and tool < 0 and int(it.kind) != 21:
			tool = int(it.index)
	if armour < 0 or tool < 0:
		_check("9: planet 1 has an armour and a tool item", false)
		await _free(m)
		return
	GameState.item(armour).in_inventory = 1
	GameState.hand.armour = armour
	m.stats.armour_active = true
	m.stats.shield = 30
	m.vm._item_take(armour)
	var a_ok: bool = int(GameState.item(armour).charge) == 30 and m.stats.shield == 0 and not m.stats.armour_active \
		and GameState.hand.armour == -1
	GameState.item(tool).in_inventory = 1
	GameState.hand.tool = tool
	m._armed_hand = "tool"
	m.vm._item_take(tool)
	_check("9: ITEM_TAKE armour stores the shield (%d), shield %d, armour off %s; an armed tool is disarmed ('%s')" % [
			int(GameState.item(armour).charge), m.stats.shield, not m.stats.armour_active, m._armed_hand],
		a_ok and m._armed_hand == "" and GameState.hand.tool == -1)
	await _free(m)


## 10. Dispatch (M17): item events have no param wildcard; CALL runs the first label only; ZONE_FIRE
## passes the zone index; WAIT pauses the world.
func _dispatch() -> void:
	var m = await _spawn(1)
	m.stats.charge = 0
	m.stats.shield = 0
	_trigger(m, EventVM.Ev.ITEM, 999, 0, [0x09, 5, 1, 0x00])   # wildcard: must not run
	_trigger(m, EventVM.Ev.ITEM, 999, 2, [0x09, 5, 10, 0x00])  # exact param: runs
	m.vm.item_event(999, 2)
	var item_charge: int = m.stats.charge
	_trigger(m, EventVM.Ev.LABEL, 77, 0, [0x09, 0, 1, 0x00])
	_trigger(m, EventVM.Ev.LABEL, 77, 0, [0x09, 0, 5, 0x00])
	var call := _trigger(m, EventVM.Ev.ACTION, -99999, 0, [0x0C, 77, 0x00])
	m.vm.run(int(call.script_offset), null)
	var label_shield: int = m.stats.shield
	# ZONE_FIRE: a record with id 192 at index i raises zone_contact with key i (and object 0)
	m.loader.zones.append({"x1": -99999, "z1": -99999, "x2": -99998, "z2": -99998, "id": 192})
	var zi: int = m.loader.zones.size() - 1
	m.stats.charge = 0
	_trigger(m, EventVM.Ev.ZONE_CONTACT, zi, 0, [0x09, 5, 1, 0x00])    # keyed on the index: runs
	_trigger(m, EventVM.Ev.ZONE_CONTACT, 192, 0, [0x09, 5, 20, 0x00])  # keyed on the id: doesn't
	var fire := _trigger(m, EventVM.Ev.ACTION, -99998, 0, [0x06, 192, 0x00])
	m.vm.run(int(fire.script_offset), null)
	var fired: int = m.stats.charge
	_check("10: item event exact param only (charge %d), CALL first label only (shield %d), ZONE_FIRE by index (charge %d)" % [
			item_charge, label_shield, fired],
		item_charge == 10 and label_shield == 1 and fired == 1)
	var wait := _trigger(m, EventVM.Ev.ACTION, -99997, 0, [0x08, 0x2C, 0x01, 0x00])  # WAIT 300 ms
	m.vm.run(int(wait.script_offset), null)
	await get_tree().process_frame
	var paused := get_tree().paused
	await get_tree().create_timer(0.5, true).timeout
	_check("10: WAIT pauses the world (%s), then resumes (%s)" % [paused, not get_tree().paused],
		paused and not get_tree().paused)
	await _free(m)


## 3. Death (1B7D:030A): orbit around the body, view range x3, every message becomes msg 53, which is
## shown again (and beeps) each time the line frees.
func _death() -> void:
	var m = await _spawn(1)
	var vr0 := ViewRange.current
	m.stats.godmode = false
	m.stats.life = 0
	m.stats.clamp_stats()
	var yaw0: float = m.player.rotation.y
	await _wait(0.35)
	m.hud.show_message("other")
	var turned := rad_to_deg(absf(angle_difference(yaw0, m.player.rotation.y)))
	_check("3: dead: orbiting %s, body shown %s, turned %.0f° in 0.35 s (4°/tick), view range %d -> %d, message '%s'" % [
			m.player.orbiting, m.player.external, turned, vr0, ViewRange.current, m.hud.current_message()],
		m.player.orbiting and m.player.external and turned > 10.0 and turned < 30.0 and ViewRange.current == vr0 * 3
		and m.hud.current_message() == GameState.engine_text("you_are_dead"))
	# msg 53 times out like any message, and the death loop shows it again with a new beep once the line is
	# free (1B7D:0399..03AE)
	var beeps := [0]
	m.hud.new_message.connect(func(_t): beeps[0] += 1)
	m.hud._process(3.0)
	var freed: bool = m.hud.line_free() and m.hud.current_message() == ""
	await _wait(0.2)
	_check("3: dead: the line frees (%s), then msg 53 is shown again (%d new message(s), '%s')" % [
			freed, beeps[0], m.hud.current_message()],
		freed and beeps[0] == 1 and m.hud.current_message() == GameState.engine_text("you_are_dead"))
	await _free(m)
	ViewRange.current = vr0


## 5. INTER backdrop (1E5D:0B75..0C3F): J16 after planets 1/2, PERFD256 after planet 4.
func _inter_backdrop() -> void:
	var b1: Array = MainScript.inter_backdrop(1)
	var b4: Array = MainScript.inter_backdrop(4)
	_check("5: INTER backdrops J16 %s / PERFD256 %s (320x200)" % [b1[0] != null, b4[0] != null],
		b1[0] is Texture2D and b4[0] is Texture2D and b1[0].get_size() == Vector2(320, 200)
		and b4[0].get_size() == Vector2(320, 200) and b1[0] != b4[0])


## 11. Tool subtype 6 (07A4:27BC..27ED): while armed, a field of 80 units.
func _field() -> void:
	var m = await _spawn(1)
	var tool := -1
	for it in GameState.items:
		if int(it.holder) == 0 and int(it.kind) != 21:
			tool = int(it.index)
			break
	var it := GameState.item(tool)
	var kind0 := int(it.kind)
	it.kind = 6
	it.in_inventory = 1
	GameState.hand.tool = tool
	m._armed_hand = "tool"
	var p: Vector3 = m._player_orig()
	var near: bool = m.in_field(p + Vector3(60, 0, -60))
	var far: bool = m.in_field(p + Vector3(90, 0, 0))
	# the wall for movers (1F65:1301): x and z only; blocked() and the projectile wall test use it
	var wall_high: bool = m.field_wall(p + Vector3(50, -300, 0))
	var wall_far: bool = m.field_wall(p + Vector3(0, 0, 85))
	var mover: bool = m.combat.blocked(p + Vector3(200, 0, 0), p + Vector3(70, 0, 0))
	_check("11: field wall: 300 units above still blocks %s (in_field %s), 85 away free %s, a mover stepping in is blocked %s" % [
			wall_high, m.in_field(p + Vector3(50, -300, 0)), not wall_far, mover],
		wall_high and not m.in_field(p + Vector3(50, -300, 0)) and not wall_far and mover)
	# the 12 boxes (2243:1A7E..1BCC): they grow 4 px per frame from nothing to 76x26
	await get_tree().process_frame
	await _wait(0.1)
	var shown: bool = m.hud.field.visible
	var b0: Array[Rect2] = FieldFx.boxes(76)
	var b1: Array[Rect2] = FieldFx.boxes(0)
	_check("11: field boxes shown %s: %d boxes, first frame %s, full size %s / %s" % [shown, b1.size(), b0[0], b1[0], b1[11]],
		shown and b1.size() == 12 and b0[0].size == Vector2.ZERO and b1[0] == Rect2(0, 0, 76, 26)
		and b1[11] == Rect2(240, 60, 76, 26))
	m._armed_hand = ""
	var off: bool = m.in_field(p)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("11: subtype-6 field: 60 units in %s, 90 out %s, off when disarmed %s (wall %s, boxes %s)" % [
			near, not far, not off, m.field_wall(p), m.hud.field.visible],
		near and not far and not off and not m.field_wall(p) and not m.hud.field.visible)
	it.kind = kind0
	await _free(m)


## 12. Animal "In": the mate test counts occupied slots of [0x21E2].
func _animal_slots() -> void:
	var m = await _spawn(4)
	var a: AnimalSystem = m.animals
	var n := 0
	for s in AnimalSystem.SLOTS:
		if a._slot_used(s):
			n += 1
	_check("12: occupied animal slots %d (animals %d, eggs %d)" % [a._occupied_slots(), a.animals.size(), a.eggs.size()],
		a._occupied_slots() == n and n <= AnimalSystem.SLOTS)
	# "In" scans every occupied slot (03A5:1EAC), dead animals and eggs included: an adult steers toward a
	# dead adult of its race, and toward an egg of its race (age 0: no mating, 25D5 -> steer)
	a.spawning = false
	for x in a.animals.duplicate():
		a._remove(x)
	for e in a.eggs.duplicate():
		a._remove_egg(e)
	var vs: Array = GameState.world_data.animal_variants_e
	var v: Dictionary = vs[0]
	var me := WorldLoader.to_original(m.player.global_position)
	var live: Dictionary = a._spawn_at(me + Vector3(250, 0, 0), v, 40)
	var dead: Dictionary = a._spawn_at(me + Vector3(250, 0, 100), v, 40)
	a._kill(dead)
	live.heading = 7.0  # not a 5° step: any steer changes it
	live.cool = 0
	a._in_rules(live)
	var want := float(AnimalSystem.aim(live.proxy.pos, dead.proxy.pos, 10, 5, true))  # 03A5:0041
	var to_dead: float = live.heading
	a._remove(dead)
	a._lay_egg(me + Vector3(150, 0, 0), v)
	live.heading = 7.0
	live.cool = 0
	a._in_rules(live)
	var want_egg := float(AnimalSystem.aim(live.proxy.pos, me + Vector3(150, 0, 0), 10, 5, true))
	_check("12: In: an adult steers toward a dead partner still in its slot (heading %.0f, want %.0f) and toward an egg (%.0f, want %.0f)" % [
			to_dead, want, live.heading, want_egg],
		absf(to_dead - want) < 0.01 and absf(float(live.heading) - want_egg) < 0.01)
	await _free(m)


## 13. Player-side re-audit fixes (2026-09-30): N2 silent hand selection, N4 armour shield, N6 bump rate and
## sound, M1 O(item,1) twice, M2 steak records, M5 zero-damage hits stop resting, M7 no heal at 0 life,
## M8 click fatigue, M9 dialogue a0/p0 before the Psycho, C2 unlimited life = 100.
func _player_fixes() -> void:
	# --- stats alone
	var s := SurvivalStats.new()
	var bumps := [0]
	s.bump.connect(func(_c): bumps[0] += 1)
	s.moving = true  # (standing still would lower fatigue below 0, which heals)
	s.life = 100
	for k in 6:
		s.bumped = true
		s.tick()
	var paid := 100 - s.life
	_check("13 N6: 6 ticks of contact cost %d life with %d bumps (every other tick: 3, 3)" % [paid, bumps[0]],
		paid == 3 and bumps[0] == 3)
	s.rest_interrupted = false
	var d := s.hurt(1, 1, [[0]], 0)  # multiplier 0: no damage
	_check("13 M5: a zero-damage hit (%d) still stops resting (%s)" % [d, s.rest_interrupted], d == 0 and s.rest_interrupted)
	var s2 := SurvivalStats.new()
	s2.life = 5
	s2.fatigue = -1
	s2.clamp_stats()
	var healed := s2.life
	s2.life = 0
	s2.fatigue = -1
	s2.clamp_stats()
	_check("13 M7: fatigue below 0 heals 1 life (5 -> %d) but not at life 0 (life %d, dead %s)" % [healed, s2.life, s2._dead],
		healed == 6 and s2.life == 0 and s2._dead)
	var s3 := SurvivalStats.new()
	s3.godmode = true
	s3.life = 50
	s3.stat_update()
	var cheat := s3.life
	s3.life = -300  # crushed
	s3.clamp_stats()
	_check("13 C2: unlimited life forces life 100 (%d), a crush too (%d, dead %s)" % [cheat, s3.life, s3._dead],
		cheat == 100 and s3.life == 100 and not s3._dead)
	s.free()
	s2.free()
	s3.free()

	# --- N6 sound, N2 hands, N4 armour, M8 fatigue
	var m = await _spawn(1)
	m.sound_log.clear()
	m._on_bump(true)
	var creature_sounds: int = m.sound_log.size()
	m._on_bump(false)
	_check("13 N6: a creature bump is silent (%d sounds), a wall bump plays sound 1 (%s)" % [creature_sounds, m.sound_log],
		creature_sounds == 0 and m.sound_log.size() == 1 and int(m.sound_log[0][0]) == 1)
	# two passive class-0 tools (access cards 39 / 41: no per-tick action); 85 on either adds 1 charge
	var tools := [GameState.item(39), GameState.item(41)]
	for it in tools:
		it.in_inventory = 1
		_trigger(m, EventVM.Ev.ACTION, -int(it.world_obj), 85, [0x09, 5, 1, 0x00])
	GameState.hand.tool = 39
	m._armed_hand = ""
	m._toggle_arm("tool")  # arms card 39 (84)
	m.stats.charge = 0
	m._cycle_hand("tool")  # F4: next tool, the hand is disarmed silently
	var cycled := [m.stats.charge, m._armed_hand, GameState.hand.tool, m._current_hand]
	m._toggle_arm("tool")  # arm card 41
	GameState.hand.weapon = 6  # the Etourdisseur (starting kit)
	m.stats.charge = 0
	m._toggle_arm("weapon")  # arming the weapon disarms the tool without an event (07A4:24BA)
	_check("13 N2: F4 disarms without 85 (charge %d, armed '%s', tool %d, current %s); arming the other hand too (charge %d, armed '%s')" % [
			cycled[0], cycled[1], cycled[2], cycled[3], m.stats.charge, m._armed_hand],
		cycled[0] == 0 and cycled[1] == "" and cycled[2] == 41 and cycled[3] == "tool" and m.stats.charge == 0
		and m._armed_hand == "weapon")
	m._armed_hand = ""
	# N4: F10 toggles only the flag; the shield belongs to the selected armour (loaded / stored on selection)
	var armour := GameState.item(9)  # Ecran antilaser, object 29
	armour.in_inventory = 1
	armour.charge = 20
	_trigger(m, EventVM.Ev.ACTION, -int(armour.world_obj), 84, [0x09, 5, 1, 0x00])
	_trigger(m, EventVM.Ev.ACTION, -int(armour.world_obj), 85, [0x09, 5, 2, 0x00])
	GameState.hand.armour = -1
	m.stats.armour_active = false
	m.stats.shield = 0
	m.stats.charge = 0
	m._toggle_armour()  # no armour selected: selects it (loads its shield), then on (84) with its name
	var on := [GameState.hand.armour, m.stats.armour_active, m.stats.shield, m.stats.charge, m.hud.current_message()]
	m.stats.shield = 13
	m._toggle_armour()  # off (85): the shield stays, nothing is stored
	var off := [m.stats.armour_active, m.stats.shield, int(armour.charge), m.stats.charge]
	_check("13 N4: G selects the armour and loads its shield (%d, on %s, shield %d, 84 %d, '%s'); off keeps the shield (on %s, shield %d, item %d, 85 %d)" % [
			on[0], on[1], on[2], on[3], on[4], off[0], off[1], off[2], off[3]],
		on[0] == 9 and on[1] and on[2] == 20 and on[3] == 1 and on[4] == GameState.item_name(9)
		and not off[0] and off[1] == 13 and off[2] == 20 and off[3] == 3)
	m._swap_armour()  # H: stores 13 into the item, loads it back (the only armour), armour still off
	_check("13 N4: H stores the shield in the old armour and loads the new one's, on or off (item %d, shield %d, on %s)" % [
			int(armour.charge), m.stats.shield, m.stats.armour_active],
		int(armour.charge) == 13 and m.stats.shield == 13 and not m.stats.armour_active)
	# M8: every click in the view costs fatigue, on nothing and refused shots too
	m.stats.fatigue = 5
	m._on_interact(null)  # E on nothing
	GameState.hand.weapon = -1
	m._on_fire(null)  # no weapon
	GameState.hand.weapon = 6
	m.stats.charge = 0
	m._on_fire(null)  # not enough charge
	_check("13 M8: E on nothing, a click with no weapon and a refused shot cost fatigue 5 -> %d (8)" % m.stats.fatigue,
		m.stats.fatigue == 8)
	await _free(m)

	# --- M1 pickup events, M2 steaks
	m = await _spawn(1)
	var card := GameState.item(39)
	var cwo: WorldObj = m.loader.objects[int(card.world_obj)]
	cwo.hidden = false
	cwo.in_store = false
	_trigger(m, EventVM.Ev.ITEM, 39, 1, [0x09, 5, 1, 0x00])
	m.stats.charge = 0
	# ten steaks already carried don't count toward the 10-object cap
	var carried := []
	for k in 10:
		var st: Dictionary = GameState.free_steak_item()
		st.in_inventory = 1
		carried.append(st)
	_put_player(m, cwo.pos)
	m._on_interact(_target(int(card.world_obj)))
	_check("13 M1/M2: with 10 steaks carried a card is taken (%s, hand %d) and O(item,1) fires twice (%d)" % [
			int(card.in_inventory) == 1, GameState.hand.tool, m.stats.charge],
		int(card.in_inventory) == 1 and GameState.hand.tool == 39 and m.stats.charge == 2)
	for st in carried:
		st.in_inventory = 0
	# a world steak takes an appended record, not the data's kind-21 item 15; the pen trap's ITEM_TAKE 15
	# can't take it
	var me := WorldLoader.to_original(m.player.global_position)
	m.animals.drop_steak(Vector3(me.x, 0, me.z), false)
	var steak: Dictionary = m.animals.steaks[-1]
	var st_target := Node.new()
	st_target.set_meta("steak", steak)
	add_child(st_target)
	var before := GameState.player_items().size()
	m._on_interact(st_target)
	st_target.queue_free()
	var got: Array = GameState.player_items().filter(func(x): return x.get("dynamic", false))
	m.vm._item_take(15)
	_check("13 M2: a picked-up steak is an appended record (%d new, dynamic %d, item 15 owned %s), kept by ITEM_TAKE 15 (%s)" % [
			GameState.player_items().size() - before, got.size(), int(GameState.item(15).in_inventory) == 1,
			got.size() == 1 and int(got[0].in_inventory) == 1],
		got.size() == 1 and int(got[0].in_inventory) == 1 and int(GameState.item(15).in_inventory) == 0
		and String(got[0].name) == I18n.ui("steak"))
	await _free(m)

	# --- M9: the talk's a0/p0 are the values before the Psycho calms the NPC
	m = await _spawn(1)
	var npc: Dictionary = {}
	for k in GameState.npcs:
		if Conversation.can_talk(GameState.npcs[k]) and int(GameState.npcs[k].hp) > 0:
			npc = GameState.npcs[k]
			break
	var psycho := GameState.item(39)  # stands in for a Psycho (class 0, kind 3)
	psycho.in_inventory = 1
	psycho.kind = 3
	psycho.charge = 1
	GameState.hand.tool = 39
	m._armed_hand = "tool"
	m.stats.charge = 50
	npc.A = 4
	npc.P = 3
	_put_player(m, m.loader.objects[int(npc.obj_index)].pos)
	m._start_talk(int(npc.obj_index))
	var conv: Conversation = m._dialogue.conv if m._dialogue else null
	_check("13 M9: the Psycho calms the NPC (A %d, P %d) but the talk starts from a0 %s / p0 %s (4 / 3)" % [
			int(npc.A), int(npc.P), conv.a0 if conv else -1, conv.p0 if conv else -1],
		conv != null and int(npc.A) == 0 and int(npc.P) == 0 and conv.a0 == 4 and conv.p0 == 3)
	if m._dialogue:
		m._dialogue._close()
	await get_tree().process_frame
	await _free(m)


## 14. Event VM re-audit fixes (W3, W4, W5, C1, corpse shot, ITEM_TAKE y, latent key rules, actor order,
## zone test position).
func _event_fixes() -> void:
	var m = await _spawn(1)
	var body: WorldObj = m.player_obj()
	var objs: Array = m.loader.objects
	# W3: a hit runs only the first matching trigger; an action runs them all
	var o: WorldObj = objs[3]
	m.stats.charge = 0
	m.stats.shield = 0
	_trigger(m, EventVM.Ev.HIT, -o.index, 50, [0x09, 5, 1, 0x00])
	_trigger(m, EventVM.Ev.HIT, 0, 50, [0x09, 5, 10, 0x00])
	_trigger(m, EventVM.Ev.ACTION, -o.index, 51, [0x09, 0, 1, 0x00])
	_trigger(m, EventVM.Ev.ACTION, 0, 51, [0x09, 0, 10, 0x00])
	m.vm.object_event(EventVM.Ev.HIT, o, 50)
	m.vm.object_event(EventVM.Ev.ACTION, o, 51)
	var hit_charge: int = m.stats.charge
	var act_shield: int = m.stats.shield
	# real data: a freeze hit on the player's body runs T53 only (FX 6 for 12 ticks), not also the generic
	# key-0 handler T102 (FX 6 for 4); a grenade (id 950) hit by 7 runs T101 only (FX 8 10, not T108's 8 9)
	body.fx = 0
	m.sound_log.clear()
	m.vm.object_event(EventVM.Ev.HIT, body, 1)
	var body_fx := [body.fx & (1 << 6) != 0, body.fx_timer]
	var silent_hidden: bool = not m.sound_log.has([11, 7000])  # W4: SOUND src 0 on the hidden body
	m.player.set_external(true)
	m.vm.object_event(EventVM.Ev.HIT, body, 1)
	var heard_outside: bool = m.sound_log.has([11, 7000])
	m.player.set_external(false)
	var gren: WorldObj = objs[30]
	m.vm.object_event(EventVM.Ev.HIT, gren, 7)
	_check("14 W3: hit first match only (charge %d), action all (shield %d); body freeze FX 6 %s for %d ticks; grenade FX timer %d" % [
			hit_charge, act_shield, body_fx[0], body_fx[1], gren.fx_timer],
		hit_charge == 1 and act_shield == 11 and body_fx[0] and body_fx[1] == 12 and gren.id == 950 and gren.fx_timer == 10)
	# W4: SOUND source 0 needs self drawn: silent on the hidden body in first person, heard in the outside
	# view; a zone script's src 0 is silent, src 999 always plays
	m.loader.zones.append({"x1": -99999, "z1": -99999, "x2": -99998, "z2": -99998, "id": 191})
	var zi: int = m.loader.zones.size() - 1
	_trigger(m, EventVM.Ev.ZONE_ENTER, 191, 0, [0x03, 13, 0xE8, 0x03, 0xD2, 0x04, 0x00])  # SOUND 13 1000 1234
	_trigger(m, EventVM.Ev.ZONE_ENTER, 191, 0, [0x03, 13, 0xCF, 0x07, 0xE1, 0x10, 0x00])  # SOUND 13 1999 4321
	_trigger(m, EventVM.Ev.ZONE_ENTER, 191, 0, [0x04, 0, 0x00])  # ZONE_OFF 0 = this record
	m.sound_log.clear()
	m.vm.zone_event(EventVM.Ev.ZONE_ENTER, 191, body, zi)
	_check("14 W4: body src 0 silent hidden (%s), heard outside (%s); zone src 0 silent (%s), src 999 plays (%s); ZONE_OFF 0 -> record id %d" % [
			silent_hidden, heard_outside, not m.sound_log.has([13, 1234]), m.sound_log.has([13, 4321]), int(m.loader.zones[zi].id)],
		silent_hidden and heard_outside and not m.sound_log.has([13, 1234]) and m.sound_log.has([13, 4321])
		and int(m.loader.zones[zi].id) == 291)
	# latent key rules: an item script's key 0 = the objects with id = item index, and a positive-id
	# SET_VAR stores each object's index; FX_OBJ +12345 is a no-op, -12345 the player; an action trigger
	# with key 0 matches the world start
	_trigger(m, EventVM.Ev.ITEM, 950, 3, [0x23, 0, 0, 7, 0x00])
	m.vm.item_event(950, 3)
	var var_ok: bool = gren.var_byte == (gren.index & 0xFF)
	body.fx = 0
	var fxp := _trigger(m, EventVM.Ev.ACTION, -99990, 0, [0x12, 0x39, 0x30, 6, 20, 0x00])  # FX_OBJ 12345 6 20
	m.vm.run(int(fxp.script_offset), null)
	var plus_noop: bool = body.fx == 0
	var fxm := _trigger(m, EventVM.Ev.ACTION, -99989, 0, [0x12, 0xC7, 0xCF, 6, 20, 0x00])  # FX_OBJ -12345 6 20
	m.vm.run(int(fxm.script_offset), null)
	var minus_player: bool = body.fx & (1 << 6) != 0
	m.stats.charge = 0
	_trigger(m, EventVM.Ev.ACTION, 0, 99, [0x09, 5, 3, 0x00])
	m.vm.world_start(false)
	_check("14 latent: item key 0 + SET_VAR by id stores the index (%s); FX_OBJ 12345 no-op (%s), -12345 player (%s); action key 0 at world start (charge %d)" % [
			var_ok, plus_noop, minus_player, m.stats.charge],
		var_ok and plus_noop and minus_player and m.stats.charge == 3)
	# ITEM_TAKE drops at y = -1 (0E4F:0B7D)
	var drop := {}
	for it in GameState.items:
		var w := int(it.world_obj)
		if w > 0 and w < objs.size() and int(it.holder) == 0 and int(it.kind) != 21:
			drop = it
			break
	GameState.item(int(drop.index)).in_inventory = 1
	m.vm._item_take(int(drop.index))
	var dwo: WorldObj = objs[int(drop.world_obj)]
	# actor table object-major (2A8E:1463)
	var ordered := true
	for k in range(1, m.actors.actors.size()):
		if m.actors.actors[k].obj.index < m.actors.actors[k - 1].obj.index:
			ordered = false
	_check("14: ITEM_TAKE drops at y %.0f (-1); actors object-major (%s)" % [dwo.pos.y, ordered], dwo.pos.y == -1.0 and ordered)
	# zone test at the pre-move position: a tick whose last position was inside enters, even if the player
	# is outside now
	var spot := Vector3(-99000, 0, -99000)
	m.loader.zones.append({"x1": spot.x - 30, "z1": spot.z - 30, "x2": spot.x + 30, "z2": spot.z + 30, "id": 193})
	_trigger(m, EventVM.Ev.ZONE_ENTER, 193, 0, [0x09, 5, 1, 0x00])
	m.stats.charge = 0
	m._zone_p = spot
	m._game_tick(WorldLoader.to_original(m.player.global_position), body)
	_check("14: zones tested at the pre-move position (enter fired: charge %d)" % m.stats.charge, m.stats.charge == 1)
	# zones with id 1 / 2 end the loop when they hold the current position (1F65:0F26..0F35) or the step's new
	# point (122A..1239): later records raise nothing that call
	var spot2 := Vector3(-97000, 0, -97000)
	var far2 := Vector3(-95000, 0, -95000)
	m.loader.zones.append({"x1": spot2.x - 30, "z1": spot2.z - 30, "x2": spot2.x + 30, "z2": spot2.z + 30, "id": 194})
	_trigger(m, EventVM.Ev.ZONE_ENTER, 194, 0, [0x09, 5, 1, 0x00])
	var stop := {"x1": spot2.x - 30, "z1": spot2.z - 30, "x2": spot2.x + 30, "z2": spot2.z + 30, "id": 1}
	m.loader.zones.insert(0, stop)
	m.stats.charge = 0
	m._zone_tick(spot2, body, spot2)
	var by1: int = m.stats.charge
	stop.id = 2
	m._zone_tick(spot2, body, spot2)
	var by2: int = m.stats.charge
	stop.merge({"x1": far2.x - 30, "z1": far2.z - 30, "x2": far2.x + 30, "z2": far2.z + 30}, true)
	m._zone_tick(spot2, body, far2)
	var by_new: int = m.stats.charge
	m._zone_tick(spot2, body, spot2)
	var after: int = m.stats.charge
	m.loader.zones.remove_at(0)
	_check("14: a zone with id 1 / 2 holding the position (%d / %d) or the new point (%d) ends the zone loop; elsewhere the enter fires (%d)" % [
			by1, by2, by_new, after],
		by1 == 0 and by2 == 0 and by_new == 0 and after == 1)
	# W5: E on an NPC in touch reach raises A(npc, 99): planet 1 T14 (the customs officer, obj 299) runs
	# ZONE_OFF 105
	var officer: WorldObj = objs[299]
	_put_player(m, officer.pos + Vector3(40, 0, 0))
	await get_tree().physics_frame
	m._on_interact(_target(299))
	var z105: int = m.loader.zones.filter(func(z): return int(z.id) == 105).size()
	var z205: int = m.loader.zones.filter(func(z): return int(z.id) == 205).size()
	if m._dialogue:
		m._dialogue._close()
	await get_tree().process_frame
	get_tree().paused = false
	_check("14 W5: touching the customs officer runs T14 ZONE_OFF 105 (%d left, %d off)" % [z105, z205], z105 == 0 and z205 > 0)
	# corpse shot: an NPC whose id was cleared at death gets the generic D(obj, kind), not the NPC damage
	var cidx := -1
	for k in GameState.npcs:
		if k != 299:
			cidx = k
			break
	var corpse: WorldObj = objs[cidx]
	GameState.npcs[cidx].hp = 0
	corpse.id = 0
	corpse.fx = 0
	GameState.item(6).in_inventory = 1
	GameState.hand.weapon = 6
	var kind := int(GameState.item(6).kind)
	var generic: bool = m.vm.triggers.any(func(t): return int(t.event_code) == EventVM.Ev.HIT and int(t.key) == 0 and int(t.param) == kind)
	m.stats.shield = 0
	if not generic:
		_trigger(m, EventVM.Ev.HIT, -cidx, kind, [0x09, 0, 7, 0x00])
	m.stats.charge = 100
	m._on_fire(_target(cidx))
	var got: bool = corpse.fx != 0 if generic else m.stats.shield == 7
	_check("14: shooting a corpse (id 0) raises D(obj, %d) (%s)" % [kind, got], got)
	await _free(m)
	# C1: D(player, dtype) before the damage and D(player, 98) after it, only from the damage routine
	var m2 = await _spawn(1)
	var b2: WorldObj = m2.player_obj()
	m2.stats.godmode = false
	m2.stats.armour_active = false
	m2.stats.life = 3
	b2.fx = 0
	m2.combat.hurt_player(100, 1)
	var outline: bool = b2.fx & (1 << 12) != 0 and b2.fx & (1 << 6) == 0 and b2.fx_timer == 99
	await _free(m2)
	var m3 = await _spawn(1)
	var b3: WorldObj = m3.player_obj()
	m3.stats.godmode = false
	b3.fx = 0
	m3.stats.life = 0
	m3.stats.clamp_stats()  # a death that isn't a hit (crush, suffocation, STAT)
	_check("14 C1: a killing hit ends with T68's dead-body outline (%s, fx %x); a non-hit death raises no D(98) (fx %x, dead %s)" % [
			outline, b2.fx, b3.fx, m3._dead],
		outline and b3.fx == 0 and m3._dead)
	await _free(m3)


## 15. Dispensers (remake, user request 2026-10-02): every DISTRIBU.3D trigger is recognised with its
## oxygen / recharge item; a used dispenser delivers again, refilled, only when the player is out of
## charges and its item isn't waiting with units in the world.
func _dispensers() -> void:
	var found := {}
	for p in [1, 2, 4]:
		var mp = await _spawn(p)
		var n := 0
		var kinds := {}
		var ok := true
		for wo in mp.loader.objects:
			if wo.model_name != "DISTRIBU.3D":
				continue
			n += 1
			var item := -1
			for t in mp.vm.triggers:
				if int(t.event_code) == EventVM.Ev.ACTION and int(t.key) == -wo.index and int(t.param) == 99:
					item = mp.vm.dispenser_item(t, wo)
			ok = ok and item >= 0
			if item >= 0:
				kinds[int(GameState.item(item).kind)] = int(kinds.get(int(GameState.item(item).kind), 0)) + 1
		found[p] = [n, kinds, ok]
		await _free(mp)
	_check("15: dispensers found with their item (planet: [count, {kind 2 oxygen / 4 recharge: n}, all found]) %s" % [found],
		found[1] == [7, {2: 4, 4: 3}, true] and found[2] == [10, {2: 5, 4: 5}, true] and found[4][0] == 0)

	var m = await _spawn(1)
	var objs: Array = m.loader.objects
	var disp: WorldObj = objs[295]
	var it := GameState.item(14)  # oxygen, object 287, delivered by obj 295 (T39)
	var ox: WorldObj = objs[287]
	var at_disp := func() -> bool:
		return absf(ox.pos.x - disp.pos.x) < 1 and absf(ox.pos.z - disp.pos.z) < 1 and not ox.hidden
	for x in GameState.items:
		if int(x.holder) == 0 and int(x.kind) in [2, 4]:
			x.in_inventory = 0
	_put_player(m, disp.pos)
	m._on_interact(_target(295))
	var first: bool = at_disp.call() and disp.var_byte == 1 and int(it.charge) == 40
	ox.pos = Vector3(-1940, 0, 550)  # back to the store: a second use while it waits must not fetch it
	m._on_interact(_target(295))
	var waiting_kept: bool = ox.pos.x == -1940 and disp.var_byte == 1
	m.loader.place(ox, disp.pos)
	m._on_interact(_target(287))
	var picked: bool = int(it.in_inventory) == 1 and ox.hidden and GameState.hand.tool == 14
	it.charge = 0
	m._armed_hand = "tool"
	m._on_interact(_target(295))
	_check("15: dispenser 295 delivers oxygen 14 (%s); used again while it waits: nothing (%s); picked up %s; used up and the dispenser used again: delivered full (charge %d, inventory %d, at the dispenser %s, hand %d, armed '%s', var %d)" % [
			first, waiting_kept, picked, int(it.charge), int(it.in_inventory), at_disp.call(), GameState.hand.tool,
			m._armed_hand, disp.var_byte],
		first and waiting_kept and picked and int(it.charge) == 40 and int(it.in_inventory) == 0 and at_disp.call() \
			and GameState.hand.tool != 14 and m._armed_hand == "" and disp.var_byte == 1)
	# empty again, but another oxygen with units carried: no delivery; dropped empty elsewhere and nothing
	# left: delivered again
	m._on_interact(_target(287))
	it.charge = 0
	var other := GameState.item(11)
	other.in_inventory = 1
	m._on_interact(_target(295))
	var kept: bool = int(it.in_inventory) == 1 and int(it.charge) == 0
	other.charge = 0
	it.in_inventory = 0
	GameState.unequip(14)
	ox.hidden = false
	m.loader.place(ox, disp.pos + Vector3(200, 0, 0))
	m._on_interact(_target(295))
	_check("15: no delivery while another item has units (%s); an empty one dropped elsewhere is delivered again (charge %d, at the dispenser %s)" % [
			kept, int(it.charge), at_disp.call()],
		kept and int(it.charge) == 40 and at_disp.call())
	await _free(m)


func _check(what: String, ok: bool) -> void:
	checks += 1
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1
