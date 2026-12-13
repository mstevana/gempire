extends Node
## AGE scripts and travel (games/age/scripts/logic/): the event VM's 75 opcodes and the behaviour VM's 38 on the
## shared VMs, golden runs of every level's entry scripts (expectations read from the bytecode listings in
## reveng age/export/levels/M?_??_script.txt), the AFTER / AFTER2 / EV / AT timers, the monologue queue, FX
## slots, keyframe sequences, the travel graph (every EXTERN 4/5 edge reachable statically and by running its
## trigger), the engine edges (start, Esc, death), the per-level cache and the day/night clock.
## Run: godot --headless --path . res://tests/test_age_scripts.tscn -- --game=age
## (Without --game=age the suite selects AGE itself.) No game text is printed: lines are compared by index.

var failures := 0
var checks := 0
## A script error that aborts part of the suite runs fewer checks: that fails too.
const MIN_CHECKS := 100
var _watch := StallWatch.new()


func _ready() -> void:
	await get_tree().process_frame
	if Game.id != "age":
		Game.select("age")
	_watch.start(60.0)
	_step("coverage")
	_coverage()
	_step("golden")
	await _golden_starts()
	_step("vm")
	await _vm_semantics()
	_step("timers")
	await _timers_and_monologue()
	_step("actors")
	await _actors()
	_step("clock")
	await _clock()
	_step("travel static")
	_travel_static()
	_step("travel dynamic")
	await _travel_dynamic()
	_step("engine edges")
	await _engine_edges()
	_step("cache")
	await _cache_round_trip()
	_step("ship routes (DOSBox step 6)")
	await _ship_routes()
	_step("hosts")
	await _hosts()
	_watch.stop()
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


func _step(s: String) -> void:
	print("-- " + s)
	_watch.mark(s)


## A level runtime on a fresh new-game state (gvars 0, new-game stats, clock 90), entry scripts run.
func _level(level: String, gvars := {}, start := true) -> AgeLevelRuntime:
	var st := AgeState.new()
	st.new_game()
	for n in gvars:
		st.set_var(int(n), int(gvars[n]))
	var rt := AgeLevelRuntime.new()
	add_child(rt)
	rt.setup(level, st)
	if start:
		await rt.start()
	return rt


func _free(rt: Node) -> void:
	if is_instance_valid(rt):
		rt.queue_free()


func _codes(lv: Dictionary) -> PackedByteArray:
	return String(lv.get("script_code_hex", "")).hex_decode()


## Level string index of the MSG at `pc` (the expected line, by index).
func _msg_at(rt: AgeLevelRuntime, pc: int) -> String:
	var c := _codes(rt.level_data)
	return rt.vm.message(c[pc + 1]) if c[pc] == 0x02 else "?"


func _ids(rt: AgeLevelRuntime, id: int) -> Array:
	return rt.world.objects.filter(func(o): return o.id == id)


# ------------------------------------------------------------------ opcode coverage

func _coverage() -> void:
	var opj: Dictionary = AgeData.opcodes()
	_check("opcodes.json found (%d opcodes)" % opj.get("opcodes", []).size(), opj.get("opcodes", []).size() == 75)
	var len_bad := []
	for o in opj.get("opcodes", []):
		var op := int(o.op)
		if String(o.status) == "error" and not op in [0x13, 0x32, 0x3D]:
			continue
		if int(AgeEventVM.AGE_OPLEN.get(op, -1)) != int(o.operand_bytes):
			len_bad.append("%02X" % op)
	_check("operand lengths = the exe's skip table for every implemented op %s" % [len_bad], len_bad.is_empty())
	var extra := {}
	for op in AgeEventVM.AGE_OPLEN:
		if op >= 0x27:
			extra[op] = AgeEventVM.AGE_OPLEN[op]
	var used := {}
	var unhandled := []
	var decode_bad := []
	var events := {}
	var subs := {}
	for name in AgeData.level_names():
		var lv: Dictionary = AgeData.level(name)
		for x in lv.get("disassembly", []):
			used[int(x.op)] = true
		for t in lv.get("triggers", []):
			events[int(t.event_code)] = true
		for e in lv.get("extern_calls", []):
			subs[int(e.sub)] = true
		# a linear decode with the VM's table lands on every listed instruction
		var c := _codes(lv)
		var pcs := {}
		var pc := 0
		while pc < c.size():
			pcs[pc] = true
			pc += 1 + int(AgeEventVM.AGE_OPLEN.get(c[pc], 0))
		for x in lv.get("disassembly", []):
			if not pcs.has(int(x.pc)):
				decode_bad.append("%s@%d" % [name, int(x.pc)])
				break
	for op in used:
		if not (op in AgeEventVM.HANDLED or op in AgeEventVM.SHARED):
			unhandled.append("%02X" % op)
	_check("every opcode used by the 14 levels has a handler (%d used) %s" % [used.size(), unhandled], unhandled.is_empty() and used.size() >= 50)
	var new_ops := used.keys().filter(func(op): return op >= 0x27)
	_check("the data uses %d of the new ops 0x27..0x4A, all handled by the AGE table" % new_ops.size(),
		new_ops.size() >= 25 and new_ops.all(func(op): return op in AgeEventVM.HANDLED))
	_check("linear decode with the VM's operand table matches every level's listing %s" % [decode_bad], decode_bad.is_empty())
	var ev_ok := events.keys().all(func(e): return e in [0x01, 0x0D, 0x0F, 0x10, 0x15, 0x1A, 0x1B, 0x28, 0x29, 0x2F, 0x49])
	_check("every trigger event in the data has a dispatcher %s" % [events.keys()], ev_ok)
	_check("EXTERN subs used %s all within the 12-entry table" % [subs.keys()], subs.keys().all(func(s): return s >= 1 and s <= 12))
	var vm := AgeEventVM.new()
	var all_ops := AgeEventVM.HANDLED + AgeEventVM.SHARED
	var missing := []
	for o in opj.get("opcodes", []):
		if String(o.status) != "error" and not int(o.op) in all_ops:
			missing.append("%02X" % int(o.op))
	_check("all 60 non-error opcodes have a handler (AGE table or shared) %s" % [missing], missing.is_empty())
	vm.free()
	# behaviour VM
	var aused := {}
	for name in AgeData.level_names() + ["M0_00", "M2_09"]:
		for s in AgeData.world(name).get("scripts", []):
			for i in s.code:
				aused[int(i.op)] = true
	var a_bad := aused.keys().filter(func(op): return not op in AgeActorSystem.AGE_OPS)
	_check("behaviour ops used by the 16 worlds (%d) are all in AGE's 38-op table %s" % [aused.size(), a_bad], a_bad.is_empty() and aused.size() >= 20)
	var gd: GameDefinition = Game.get_def("age")
	_check("AGE definition: 10-byte triggers, 75 event ops, 38 actor ops", int(gd.formats.trigger_size) == 10
		and int(gd.formats.event_ops) == 75 and int(gd.formats.actor_ops) == AgeActorSystem.AGE_OPS.size())
	var ge_vm := EventVM.new()
	_check("GE's VM has no per-game handlers (its ops run exactly as before)", ge_vm.game_ops.is_empty())
	ge_vm.free()


# ------------------------------------------------------------------ golden entry scripts

func _golden_starts() -> void:
	# M3_00 T0 (A WORLD 99 @0): VIEW_MODE 0, SOUND_LOAD 1, AFTER 3 0
	var rt := await _level("M3_00")
	_check("M3_00 entry: view mode 0, sample 1 loaded, AFTER 3 s -> label 0 queued",
		rt.state.view_mode == 0 and rt.sounds_loaded.has(1) and rt.vm.after.size() == 1
		and int(rt.vm.after[0].label) == 0 and int(rt.vm.after[0].left) == 3)
	_check("M3_00: the player's object (first id 1) is hidden, camera on it", rt.player_obj().id == 1 and rt.player_obj().hidden and rt.actors.camera == rt.player_obj())
	_free(rt)
	# M1_00 T1 @0 with gvar20 = 0: IF true -> SKIP 1 skips CALL 30; FX bit 0 hides 11 objects; ACTION WORLD 100 (T14:
	# PICTURE x2, SET_ENTRY 100), SET_VAR, SOLID_ON id415; gvar12 = 0 skips CALL 3; SET_VAR id800, SOUND_LOAD 1/2,
	# ZONE_OFF 109/111/112
	rt = await _level("M1_00")
	var hidden_ok := [244, 226, 227, 228, 229, 233, 53, 3, 2, 17, 114].all(func(i): return rt.world.objects[i].hidden)
	_check("M1_00 entry: FX bit 0 val 0 hid the 11 objects of T1; label 3 skipped (obj 5 / 130 present)",
		hidden_ok and not rt.world.objects[5].hidden and not rt.world.objects[130].hidden)
	_check("M1_00: every id-626 object hidden (FX_OBJ id626)", _ids(rt, 626).size() > 0 and _ids(rt, 626).all(func(o): return o.hidden))
	var zoff: int = rt.world.zones.filter(func(z): return int(z.id) >= 285 and int(z.id) <= 299).size()
	var zon: int = rt.world.zones.filter(func(z): return int(z.id) >= 185 and int(z.id) <= 199).size()
	_check("M1_00 gvar20 = 0: label 30 skipped, zones 185..199 stay on (%d on)" % zon, zoff == 0 and zon == 15)
	_check("M1_00: zones 109 / 111 / 112 off", rt.world.zones.all(func(z): return not int(z.id) in [109, 111, 112]))
	_check("M1_00: SET_VAR obj#117 100, id415 var 0 and solid, id800 var 5 (exact id, no folding in SET_VAR)",
		rt.world.objects[117].var_byte == 100 and _ids(rt, 415).all(func(o): return o.var_byte == 0 and o.solid)
		and _ids(rt, 800).all(func(o): return o.var_byte == 5))
	_check("M1_00: ACTION WORLD 100 ran T14: two sprite bands swapped (y 69 / 135, 66 rows), re-entry code 100",
		rt.pictures.size() == 2 and int(rt.pictures[0].y) == 69 and int(rt.pictures[1].y) == 135
		and int(rt.pictures[0].h) == 66 and rt.state.reentry_code == 100)
	_check("M1_00: samples 1 and 2 loaded, gvar90 = 0", rt.sounds_loaded.has(1) and rt.sounds_loaded.has(2) and rt.state.get_var(90) == 0)
	_free(rt)
	# M1_00 with gvar20 = 1, gvar12 = 1: labels 30 and 3 run
	rt = await _level("M1_00", {20: 1, 12: 1})
	zon = rt.world.zones.filter(func(z): return int(z.id) >= 185 and int(z.id) <= 199).size()
	_check("M1_00 gvar20 = 1 / gvar12 = 1: label 30 switched zones 185..199 off, label 3 hid obj 5 / 130 and set obj 5 var 0",
		zon == 0 and rt.world.objects[5].hidden and rt.world.objects[130].hidden and rt.world.objects[5].var_byte == 0)
	_free(rt)
	# M1_00 with gvar40 = 1: label 40 moves the player to (0, -15, 0), A(WORLD, 104), gvar40 = 0
	rt = await _level("M1_00", {40: 1})
	_check("M1_00 gvar40 = 1: label 40 moved the player to (0,-15,0) and cleared gvar40",
		rt.player_pos() == Vector3(0, -15, 0) and rt.state.get_var(40) == 0)
	_free(rt)
	# M1_01 T1: VIEW_MODE 2, PICTURE 1MOND1 y0 h200, ACTION WORLD 100, AFTER 5 2, SET_VAR id90 0
	rt = await _level("M1_01")
	_check("M1_01 entry: view mode 2, whole sheet 1MOND1 (y 0, h 200), AFTER 5 s -> label 2",
		rt.state.view_mode == 2 and rt.pictures.size() >= 1 and int(rt.pictures[0].y) == 0 and int(rt.pictures[0].h) == 200
		and rt.vm.after.any(func(e): return int(e.label) == 2 and int(e.left) == 5))
	_free(rt)
	# M2_00 T0: ACTOR_GOTO obj#1 6, EXTERN 10 1 (freeze), ACTION WORLD 100, ..., SET_VAR obj#195 10, ZONE_OFF 103/109/114/116/119
	rt = await _level("M2_00")
	var a1: Array = rt.actors.actors_of(rt.world.objects[1])
	_check("M2_00 entry: the player is frozen (EXTERN 10 1) and its actor jumped to label 6",
		rt.frozen and not a1.is_empty() and a1[0].pc > 0 and int(a1[0].code[a1[0].pc - 1].op) == 0x08 and int(a1[0].code[a1[0].pc - 1].d) == 6)
	_check("M2_00: obj#59 solid, ids 800/801/802 var 5, then obj#195 (an id-800 object) var 10 and hidden",
		rt.world.objects[59].solid and rt.world.objects[195].var_byte == 10 and rt.world.objects[195].hidden
		and [800, 801, 802].all(func(id): return _ids(rt, id).all(func(o): return o.var_byte == 5 or o.index == 195)))
	_check("M2_00: zones 103 / 109 / 114 / 116 / 119 off", rt.world.zones.all(func(z): return not int(z.id) in [103, 109, 114, 116, 119]))
	_free(rt)
	# M2_01 T1: SAY 900 r10000, ACTOR_GOTO obj#2 1, VIEW_MODE 0
	rt = await _level("M2_01")
	_check("M2_01 entry: monologue 900 playing (first line on the strip), view mode 0",
		rt.monologue.shown.size() == 1 and rt.monologue.text != "" and rt.state.view_mode == 0)
	_free(rt)
	# M4_00: gvar25 != 2 (label 15 not run), SOUND_LOAD 1/2, gvar90 = 0, FX_OBJ id810 0
	rt = await _level("M4_00")
	var start_pos: Vector3 = rt.world.objects[1].init_pos
	_check("M4_00 entry: label 15 skipped (player still at its start), id810 hidden, samples 1/2",
		rt.player_pos() == start_pos and _ids(rt, 810).all(func(o): return o.hidden) and rt.sounds_loaded.has(2))
	_free(rt)
	rt = await _level("M4_00", {25: 2})
	_check("M4_00 gvar25 = 2: label 15 moved the player to (-450,-15,-260), gvar30 = gvar28 = 1",
		rt.player_pos() == Vector3(-450, -15, -260) and rt.state.get_var(30) == 1 and rt.state.get_var(28) == 1)
	_free(rt)
	# M4_01 T1: SET_GVAR 90 0, PICTURE 1MOND2 y0 h200, ACTION WORLD 100, SOUND_LOAD 1/2
	rt = await _level("M4_01")
	_check("M4_01 entry: whole sheet 1MOND2 (y 0, h 200) then the district bands, samples 1/2",
		rt.pictures.size() >= 1 and int(rt.pictures[0].h) == 200 and rt.sounds_loaded.has(1) and rt.sounds_loaded.has(2))
	_free(rt)
	# M5_00 T0 with gvars 0: the IF chain ends in CALL 1: ACTOR_GOTO obj#2 1 and the warning MSG at pc 47
	rt = await _level("M5_00")
	var a2: Array = rt.actors.actors_of(rt.world.objects[2])
	_check("M5_00 entry (no route yet): label 1 ran: warning line = level string at pc 47, ship actor at label 1",
		rt.monologue.text == _msg_at(rt, 47) and rt.monologue.text != "" and not a2.is_empty() and int(a2[0].code[a2[0].pc - 1].d) == 1)
	_free(rt)
	# M6_00 T1 with gvar20 = 0: click action 50, view on, hotspot 10 off, anims 14/5 loop, 16 stopped, 0/9 drawn
	# stopped (flags 4), MSG at pc 38
	rt = await _level("M6_00")
	_check("M6_00 entry: click action = gvar20 + 50 = 50, hotspot 10 off, view mode 1",
		rt.vm.click_action == 50 and rt.hotspots.get(10, true) == false and rt.state.view_mode == 1)
	_check("M6_00: sequences 14 / 5 looping, 16 stopped, 0 / 9 'draw while stopped', line = string at pc 38",
		rt.anims[14].running and int(rt.anims[14].flags) == 1 and not rt.anims[16].running
		and int(rt.anims[0].flags) == 4 and int(rt.anims[9].flags) == 4 and rt.monologue.text == _msg_at(rt, 38))
	_free(rt)
	rt = await _level("M6_00", {20: 2})
	_check("M6_00 gvar20 = 2: the third branch (hotspot 10 on, 8 / 2 / 7 off, seq 10 flags 4)",
		rt.hotspots.get(10) == true and rt.hotspots.get(8) == false and rt.hotspots.get(2) == false
		and int(rt.anims[10].flags) == 4 and rt.vm.click_action == 52)
	_free(rt)
	# M6_01 T0: FX self clear, VIEW_MODE 1, SET_VAR obj#1/2 0, click gvar21+50, HOTSPOT 2 0, 6 sequences, timers off
	rt = await _level("M6_01")
	_check("M6_01 entry: 6 sequences started (7 one-shot), hotspot 2 off, AT timers off, click 50",
		[0, 1, 5, 6, 8].all(func(s): return rt.anims.has(s) and int(rt.anims[s].flags) == 1) and int(rt.anims[7].flags) == 0
		and rt.hotspots.get(2) == false and rt.state.global_timers == 0 and rt.vm.click_action == 50)
	_free(rt)
	# M6_02 T0: VIEW_MODE 1, ANIM_START 3 1, SET_VAR obj#1 0, click gvar22+50, timers off
	rt = await _level("M6_02")
	_check("M6_02 entry: sequence 3 looping, click 50, AT timers off", rt.anims[3].running and rt.vm.click_action == 50 and rt.state.global_timers == 0)
	_free(rt)
	# M6_03 T1 gvar24 = 0: IF true -> SKIP 1 skips the SKIP 3: sequences 1 (loop) and 5 (flags 4) start
	rt = await _level("M6_03")
	_check("M6_03 entry: the gvar24 = 0 branch starts sequences 1 and 5", rt.anims.has(1) and int(rt.anims[5].flags) == 4 and rt.vm.click_action == 50)
	_free(rt)
	# M6_04 T0: SET_GVAR 24 0, ..., VIEW_MODE 0 last, gvar23 = 0 -> ANIM_START 11 8 99 (CALL 99 at its end)
	rt = await _level("M6_04", {24: 5})
	_check("M6_04 entry: gvar24 reset to 0, view mode 0, sequence 11 re-armed with flags 8 -> label 99",
		rt.state.get_var(24) == 0 and rt.state.view_mode == 0 and int(rt.anims[11].flags) == 8 and int(rt.anims[11].link) == 99)
	_free(rt)
	# M9_00 T0: MSG at pc 0 (an epitaph line)
	rt = await _level("M9_00")
	_check("M9_00 entry: the epitaph line (string at pc 0)", rt.monologue.text == _msg_at(rt, 0) and rt.monologue.text != "")
	_free(rt)
	# every level: the entry runs without leaving the level by itself
	var stays := true
	for name in AgeData.level_names():
		var r := await _level(name)
		stays = stays and r.pending_level.is_empty()
		_free(r)
	_check("no level leaves itself in its entry script (all 14)", stays)


# ------------------------------------------------------------------ VM semantics on synthetic bytecode

## Runs `hex` as the script of a label-0 trigger on an M1_00 world; returns the runtime.
func _synthetic(hex: String, triggers := [], gvars := {}) -> AgeLevelRuntime:
	var rt := await _level("M1_00", gvars, false)
	var data := {"script_code_hex": hex, "messages": ["Text Error", "one", "two", "three"], "triggers":
		[{"index": 0, "key": 0, "w2": 0, "w4": 0, "event": "label", "event_code": 0x0D, "param": 255, "script_offset": 0}] + triggers}
	rt.vm.setup(rt, data)
	return rt


func _vm_semantics() -> void:
	# IF_VAR x > 0 reads gvar x; x < 0 the object byte & 0x7F; SET_VAR keeps bit 7; SET_FLAG80
	# 2B FCFF 01 (obj 4 bit7 on) | 23 FCFF 05 (var 5, bit 7 kept) | 24 FCFF 05 (==5) | 41 07 09 (gvar7 = 9) |
	# 24 0700 08 (gvar7 == 8? no) | 41 08 01 (skipped) | 43 0700 (gvar7++) | 00
	var rt := await _synthetic("2bfcff0123fcff0524fcff054107092407000841080143070000")
	await rt.vm.label(0)
	var o4: WorldObj = rt.world.objects[4]
	_check("SET_FLAG80 + SET_VAR keep bit 7 (0x85), IF_VAR on an object reads the low 7 bits", o4.var_byte == 0x85)
	_check("IF_VAR x > 0 reads gvar x (gvar7 = 9: SET_GVAR 8 skipped), INC_VAR gvar7 -> 10",
		rt.state.get_var(7) == 10 and rt.state.get_var(8) == 0)
	_free(rt)
	# CALL_VAR 0300 05: label gvar3 + 5 -> label 7 sets gvar 9; SET_CLICK_ACTION gvar3 -> 52
	var lab7 := {"index": 1, "key": 7, "w2": 0, "w4": 0, "event": "label", "event_code": 0x0D, "param": 255, "script_offset": 8}
	rt = await _synthetic("4203000544030000" + "41090100", [lab7], {3: 2})
	await rt.vm.label(0)
	_check("CALL_VAR gvar3 + 5 runs label 7; SET_CLICK_ACTION = gvar3 + 50", rt.state.get_var(9) == 1 and rt.vm.click_action == 52)
	_free(rt)
	# EXTERN 6 (gvar a+1 = b), 9 (clock), 10 (freeze), 7 (NPC mode); EXTERN 4 stops the script (gvar 12 untouched)
	rt = await _synthetic("14060004000700" + "14090064000000" + "140a0001000000" + "14070000000200" + "14040006000000" + "410c01" + "00")
	await rt.vm.label(0)
	_check("EXTERN 6: gvar(a+1) = b (gvar5 = 7); 9: clock = 100; 10: player frozen; 7: NPC 0 mode 2",
		rt.state.get_var(5) == 7 and rt.state.clock == 100 and rt.frozen and int(rt.npcs[0].mode) == 2)
	_check("EXTERN 4 6 0: level M6_00 requested with the cache, the script stopped there",
		rt.pending_level.get("level") == "M6_00" and rt.pending_level.get("cache") == true and rt.state.get_var(12) == 0)
	_free(rt)
	# EXTERN 5 while dead is ignored (14D0 sets [0x806] first)
	rt = await _synthetic("140500020001000000")
	rt.dead = true
	await rt.vm.label(0)
	_check("EXTERN 5 is ignored while dead", rt.pending_level.is_empty())
	_free(rt)
	# STASH 0 95 / UNSTASH, ITEM_PUT 22 / ITEM_TAKE 22
	rt = await _synthetic("1616" + "301f1f" + "00")
	var st: AgeState = rt.state
	st.item(31).in_inventory = 1
	await rt.vm.label(0)
	_check("ITEM_PUT 22 puts the Gravitik bomb in the inventory; STASH 31..31 confiscates item 31",
		int(st.item(22).in_inventory) == 1 and int(st.item(31).in_inventory) == 0 and st.stash == [31])
	rt.vm.setup(rt, {"script_code_hex": "31" + "1716" + "00", "messages": [], "triggers": [{"index": 0, "key": 0, "w2": 0, "w4": 0, "event": "label", "event_code": 0x0D, "param": 255, "script_offset": 0}]})
	await rt.vm.label(0)
	_check("UNSTASH gives it back; ITEM_TAKE 22 drops the bomb in this level", int(st.item(31).in_inventory) == 1
		and st.stash.is_empty() and int(st.item(22).in_inventory) == 0 and int(st.item(22).level) == 100)
	_free(rt)
	# NPC_GIVE 0 23: NPC 0 holds item 23, the item leaves the inventory without a drop
	rt = await _synthetic("2c001700")
	rt.state.item(23).in_inventory = 1
	await rt.vm.label(0)
	_check("NPC_GIVE: NPC 0 holds item 23, item marked held by an NPC (class +10), not in the inventory",
		int(rt.npcs[0].held_item) == 23 and int(rt.state.item(23).in_inventory) == 0 and int(rt.state.item(23).holder) >= 10)
	_free(rt)
	# MOVE_TO_OBJ 0500 0600 and MOVE_NEAR_PLAYER 0700 +10 +0 -20; PALETTE 21 / 20; VIEW_MODE 2 then 1 (no switch)
	rt = await _synthetic("2d05000600" + "2707000a000000ecff" + "2e15102030ff" + "3c02" + "3c01" + "00")
	var switched := []
	rt.view_mode_changed.connect(func(m, s): switched.append([m, s]))
	await rt.vm.label(0)
	_check("MOVE_TO_OBJ: obj 5 at obj 6's position; MOVE_NEAR_PLAYER: obj 7 at the player + (10, 0, -20)",
		rt.world.objects[5].pos == rt.world.objects[6].pos and rt.world.objects[7].pos == rt.player_pos() + Vector3(10, 0, -20))
	_check("PALETTE 21: sky flash colour kept in the state (5th byte never read)", rt.state.sky_flash == [16, 32, 48])
	_check("VIEW_MODE: 0 -> 2 does not switch the view, 2 -> 1 does not either", switched == [[2, false], [1, false]])
	_free(rt)
	# ACTION dispatch: first matching trigger only; key folding 31..99 -> 88
	var t_a := {"index": 1, "key": 88, "w2": 0, "w4": 0, "event": "action", "event_code": 0x10, "param": 0, "script_offset": 4}
	var t_b := {"index": 2, "key": 0, "w2": 0, "w4": 0, "event": "action", "event_code": 0x10, "param": 0, "script_offset": 8}
	rt = await _synthetic("00000000" + "41010100" + "41020100", [t_a, t_b])
	var npc_obj := -1
	for o in rt.world.objects:
		if o.id >= 31 and o.id <= 60:
			npc_obj = o.index
			break
	await rt.vm.action(-npc_obj, 5)
	_check("A(npc, 5): trigger key 88 matches an NPC id (folding), and only the first matching trigger runs",
		npc_obj > 0 and rt.state.get_var(1) == 1 and rt.state.get_var(2) == 0)
	_check("key matching: 800..809 -> 800, 2..30 -> 999, hotspot keys never convert", rt.vm.key_match(800, 805)
		and rt.vm.key_match(999, 12) and not rt.vm.key_match(5, -1000) and rt.vm.key_match(-1003, -1003))
	_free(rt)
	# FX: 4 LRU slots; the fifth object evicts the oldest
	rt = await _synthetic("12f6ff031e" + "12f5ff031e" + "12f4ff031e" + "12f3ff031e" + "12f2ff031e" + "00")
	await rt.vm.label(0)
	_check("FX keeps flags for 4 objects: the 5th (obj 14) evicted obj 10", rt.vm.fx_slots == [11, 12, 13, 14]
		and rt.world.objects[10].fx == 0 and rt.world.objects[14].fx == 8)
	_free(rt)
	# SOUND with a source that is not drawn is skipped; snd > 0x7F is a driver effect
	rt = await _synthetic("38feff" + "0302010000" + "380000" + "03fe010000" + "00")
	var played := []
	rt.sound_requested.connect(func(s, _c, _r, fx): played.append([s, fx]))
	rt.world.objects[2].hidden = true
	await rt.vm.label(0)
	_check("SOUND: skipped while its source (op 0x38) is hidden; 0xFE plays driver effect 2", played == [[2, true]])
	_free(rt)


# ------------------------------------------------------------------ timers, EV / AT, monologue

func _timers_and_monologue() -> void:
	# M3_00: AFTER 3 0 -> label 0 (SAY 500, SAY 499) after 3 s of the 1 s event clock
	var rt := await _level("M3_00")
	await rt.run_ticks(28)   # 1.96 s
	var early := rt.monologue.shown.size()
	await rt.run_ticks(15)   # 3.01 s
	var n500: int = rt.monologue.records[500].lines.size() if rt.monologue.records.has(500) else -1
	_check("AFTER 3: nothing before 3 s, label 0 (SAY 500 + 499) at 3 s", early == 0 and rt.monologue.shown.size() == 1 and rt.monologue.queue.size() == 2)
	# each line stays 3 s (+2 s if long) + 3 s (2D scene) - 2 s (planet 3)
	var first_left := rt.monologue.left_ms + 70.0
	_check("monologue line time on planet 3 in a 2D scene: 4 s or 6 s (%d ms)" % int(first_left), first_left in [4000.0, 6000.0])
	for i in 1200:
		await rt.step()
		if rt.monologue.queue.is_empty() and rt.monologue.text == "":
			break
	var n499: int = rt.monologue.records[499].lines.size()
	_check("both records played line by line (%d + %d lines), then the strip cleared" % [n500, n499],
		rt.monologue.shown.size() == n500 + n499 and rt.monologue.queue.is_empty() and rt.monologue.text == "")
	_free(rt)
	# radius: a record is dropped when the player walks away; SAY_CLEAR empties the queue
	rt = await _level("M1_00")
	rt.monologue.say(1, 100, rt.player_pos())
	rt.monologue.say(2, 100, rt.player_pos())
	rt.player_obj().pos += Vector3(80, 0, 40)
	rt.monologue.next_line()
	_check("SAY radius: moving 120 (|dx|+|dz|) from where it was queued drops the record", rt.monologue.queue.is_empty())
	# EXTERN 8 deferral: applied when the queue runs empty
	rt.npcs[0].mode = 2
	var long_rec := -1
	for id in rt.monologue.records:
		if rt.monologue.records[id].lines.size() >= 3:
			long_rec = int(id)
			break
	rt.monologue.say(long_rec, 10000, rt.player_pos())
	rt.vm.setup(rt, {"script_code_hex": "1408000000010000", "messages": [], "triggers": [{"index": 0, "key": 0, "w2": 0, "w4": 0, "event": "label", "event_code": 0x0D, "param": 255, "script_offset": 0}]})
	await rt.vm.label(0)
	var deferred := int(rt.npcs[0].mode) == 2
	while rt.monologue.is_busy():
		rt.monologue.hurry()
	_check("EXTERN 8: a friendly NPC's mode changes only when the dialogue queue runs empty", deferred and int(rt.npcs[0].mode) == 1)
	_free(rt)
	# AFTER2: tenths of a second; EV (once after w2 s near the object) / AT (every w2 s; key 0 needs the switch)
	var lab := func(k, off): return {"index": 9, "key": k, "w2": 0, "w4": 0, "event": "label", "event_code": 0x0D, "param": 255, "script_offset": off}
	rt = await _synthetic("4a0f0500" + "43010000" + "43020000" + "43030000",
		[lab.call(5, 4), {"index": 2, "key": 0, "w2": 2, "w4": 0, "event": "near_once", "event_code": 0x28, "param": 0, "script_offset": 8},
		{"index": 3, "key": 0, "w2": 3, "w4": 3, "event": "near_repeat", "event_code": 0x29, "param": 0, "script_offset": 12}])
	await rt.vm.label(0)
	await rt.run_ticks(21)   # 1.47 s
	var af2: int = rt.state.get_var(1)
	await rt.run_ticks(80)   # 7.07 s
	_check("AFTER2 15 = 1.5 s: label 5 ran once (%d at 1.47 s)" % af2, af2 == 0 and rt.state.get_var(1) == 1)
	_check("EV key 0 w2 2: ran once at 2 s and is spent", rt.state.get_var(2) == 1 and int(rt.vm.triggers[2].event_code) == 0x2A)
	_check("AT key 0: silent while SET_GLOBAL_TIMERS is 0", rt.state.get_var(3) == 0)
	rt.state.global_timers = 1
	await rt.run_ticks(100)  # 7 s more: AT every 3 s
	_check("AT key 0 w2 3 with the switch on: twice in 7 s", rt.state.get_var(3) == 2)
	_free(rt)


# ------------------------------------------------------------------ behaviour VM

func _actors() -> void:
	var rt := await _level("M2_00", {}, false)
	var sys := rt.actors
	# sprite animation (op 0x2B) on a sprite model: frames step toward b
	var a := sys.actors.filter(func(x): return x.code.any(func(i): return int(i.op) == 0x2B))
	_check("M2_00 has sprite-animated actors (op 0x2B, %d)" % a.size(), a.size() > 0)
	var act: AgeActorSystem.AgeActor = a[0]
	act.always = 1
	var model := act.obj.model_name
	var guard := 0
	while not sys.sprite_frames.has(model) and guard < 3000:
		sys.tick_actor(act)
		guard += 1
	var f0 := int(sys.sprite_frames.get(model, -1))
	_check("op 0x2B sets the model's frame (%s frame %d)" % [model, f0], sys.sprite_frames.has(model))
	_free(rt)
	# sequences: first key snaps, the next one is reached in w1E steps; ES at the end
	rt = await _level("M3_00", {}, false)
	sys = rt.actors
	for x in sys.actors:
		x.disabled = true
	var ended := []
	sys.sequence_ended.connect(func(id, _c): ended.append(id))
	var veh: WorldObj = rt.world.objects[0]
	var rec: Dictionary = sys._seq_record(2)
	var k0: Dictionary = sys.keys[int(rec.first_key)]
	var k1: Dictionary = sys.keys[int(rec.first_key) + 1]
	sys.play_sequence(2, 0, 0, 0, veh)
	_check("sequence 2 started: the first key snaps (object 0 at key %d)" % int(rec.first_key),
		veh.pos == Vector3(k0.pos[0], k0.pos[1], k0.pos[2]) and sys.is_playing(2))
	var dur := int(k1.w1E)
	for i in dur + 1:
		sys.tick()
	_check("the next key is reached after w1E = %d steps (linear position and matrix)" % dur,
		veh.pos == Vector3(k1.pos[0], k1.pos[1], k1.pos[2]))
	var total := 0
	for i in range(int(rec.first_key) + 2, int(rec.first_key) + int(rec.count)):
		total += int(sys.keys[i].w1E)
	for i in total + int(rec.count) + 2:
		sys.tick()
	_check("sequence 2 ends after its %d keys and raises ES 2" % int(rec.count), ended == [2] and not sys.is_playing(2))
	# carry (op 0x25 / ACTOR_ATTACH): the carried object moves with the actor
	var car: AgeActorSystem.AgeActor = sys.actors[0]
	car.disabled = false
	car.carry = 3
	var before: Vector3 = rt.world.objects[3].pos
	car.velocity = Vector3(5, 0, 0)
	car.wait = 1
	car.always = 1
	sys.tick_actor(car)
	_check("a carrying actor moves the carried object by its velocity", rt.world.objects[3].pos == before + Vector3(5, 0, 0))
	# distance gate: an actor far from the camera does not run unless always-active
	car = sys.actors.filter(func(x): return x.obj != rt.player_obj())[0]
	car.disabled = false
	car.always = 0
	car.obj.pos = rt.player_pos() + Vector3(rt.view_range() + 100, 0, 0)
	var pc := car.pc
	car.wait = 0
	sys.tick()
	_check("an actor beyond the view range of the camera is not run (op 0x2C makes it always active)", car.pc == pc and sys.gated >= 1)
	_free(rt)
	# cut-scene camera (b = -2): starts at the player's view, the player's FORMEC shows, back at the end
	rt = await _level("M1_00", {}, false)
	sys = rt.actors
	var cut := []
	rt.camera_changed.connect(func(on): cut.append(on))
	var seq_id := int(sys.seq_table[0].id)
	sys.play_sequence(seq_id, -2, 0, 0, rt.world.objects[42])
	var shown := not rt.player_obj().hidden and sys.camera == sys.cut_camera
	for i in 2000:
		if not sys.is_playing(seq_id):
			break
		await rt.step()
	_check("cut-scene camera (b = -2): the player's FORMEC is shown, the camera flies, then returns to the player",
		shown and cut == [true, false] and sys.camera == rt.player_obj() and rt.player_obj().hidden)
	_free(rt)


# ------------------------------------------------------------------ clock

func _clock() -> void:
	var table := {17: 0, 163: 0, 164: 0, 180: 16, 196: 32, 197: 32, 343: 32, 344: 32, 352: 24, 0: 16, 16: 0, 90: 0}
	var bad := []
	for t in table:
		if AgeState.night_weight_of(int(t)) != int(table[t]):
			bad.append(t)
	_check("night weight: day 17..163 = 0, dusk 164..196 0->32, night 197..343 = 32, dawn 344..16 32->0 %s" % [bad], bad.is_empty())
	var rt := await _level("M3_00")
	_check("new game: clock 90, full daylight (blend 0)", rt.state.clock == 90 and rt.night_blend() == 0.0)
	rt.state.set_clock(180)
	var got := []
	rt.daylight_changed.connect(func(b): got.append(b))
	await rt.step()
	_check("the clock drives the palette / lighting blend (180 -> 0.5)", is_equal_approx(rt.night_blend(), 0.5) and got == [0.5])
	rt.state.set_clock(359)
	for i in 30:
		await rt.step()
	_check("the clock advances with play time and wraps at 360 (359 -> %d after 2.1 s)" % rt.state.clock, rt.state.clock == 0 or rt.state.clock == 1)
	_free(rt)


# ------------------------------------------------------------------ travel graph

## Every instruction start reachable from `start` exploring both sides of IF_VAR / IF_YESNO, SKIP, CALL,
## CALL_VAR (any label from its base), AFTER / AFTER2 and ANIM_START flag-8 links; EXTERN 4/5 end a path.
func _reachable(lv: Dictionary, start: int) -> Dictionary:
	var c := _codes(lv)
	var labels := {}
	for t in lv.get("triggers", []):
		if int(t.event_code) == 0x0D and not labels.has(int(t.key)):
			labels[int(t.key)] = int(t.script_offset)
	var seen := {}
	var stack := [start]
	var skip := func(p: int, n: int) -> int:
		for i in n:
			p += 1 + int(AgeEventVM.AGE_OPLEN.get(c[p], 0))
		return p
	while not stack.is_empty():
		var pc: int = stack.pop_back()
		while pc < c.size() and not seen.has(pc):
			seen[pc] = true
			var op := c[pc]
			var nxt: int = pc + 1 + int(AgeEventVM.AGE_OPLEN.get(op, 0))
			if op == 0x00:
				break
			if op == 0x14 and c.decode_s16(pc + 1) in [4, 5]:
				break
			match op:
				0x24, 0x26:
					stack.append(skip.call(nxt, 1))
				0x25:
					nxt = skip.call(nxt, c[pc + 1])
				0x0C:
					if labels.has(c[pc + 1]):
						stack.append(labels[c[pc + 1]])
				0x42:
					for k in range(c[pc + 3], c[pc + 3] + 40):
						if labels.has(k):
							stack.append(labels[k])
				0x46, 0x4A:
					if labels.has(c[pc + 2]):
						stack.append(labels[c[pc + 2]])
				0x33, 0x34:
					if c[pc + 2] & 8 and labels.has(c[pc + 3]):
						stack.append(labels[c[pc + 3]])
			pc = nxt
	return seen


func _travel_static() -> void:
	var g: Dictionary = AgeData.travel_graph()
	var edges: Array = g.get("edges", [])
	_check("travel graph: %d edges between the 14 levels" % edges.size(), edges.size() >= 20)
	var bad := []
	var unlisted := []
	for e in edges:
		var lv: Dictionary = AgeData.level(String(e.from))
		var c := _codes(lv)
		var any_ok := false
		for call in e.calls:
			var pc := int(call.pc)
			var sub := c.decode_s16(pc + 1)
			var target := AgeData.level_name(c.decode_s16(pc + 3), c.decode_s16(pc + 5))
			if c[pc] != 0x14 or not sub in [4, 5] or target != String(e.to) or (sub == 4) != bool(call.cache_current):
				bad.append("%s->%s@%d decode" % [e.from, e.to, pc])
				continue
			var starts := []
			for eb in call.entered_by:
				starts.append(int(lv.triggers[int(eb.trigger)].script_offset))
			if starts.is_empty():
				for t in lv.triggers:
					starts.append(int(t.script_offset))
				unlisted.append("%s->%s@%d" % [e.from, e.to, pc])
			var ok := false
			for s in starts:
				if _reachable(lv, s).has(pc):
					ok = true
					break
			any_ok = any_ok or ok
			if not ok and not call.entered_by.is_empty():
				bad.append("%s->%s@%d" % [e.from, e.to, pc])
		if not any_ok:
			bad.append("%s->%s unreachable" % [e.from, e.to])
	_check("every EXTERN 4/5 call decodes to its edge and is reachable from the trigger that enters it %s" % [bad], bad.is_empty())
	print("  info: calls with no entering trigger in the graph (checked from any trigger): %s" % [unlisted])


## Runs each call's entering trigger on a fresh level, trying the guard values (gvars and object vars named by
## the graph's guards) and both yes/no answers, ticking on for AFTER / animation follow-ups.
func _travel_dynamic() -> void:
	var g: Dictionary = AgeData.travel_graph()
	var failed := []
	var done := 0
	for e in g.get("edges", []):
		var edge_ok := false
		for call in e.calls:
			if call.entered_by.is_empty():
				continue
			if await _try_call(e, call):
				edge_ok = true
				done += 1
				break
		if not edge_ok:
			failed.append("%s->%s" % [e.from, e.to])
	_check("every travel edge is taken by running its trigger (%d edges) %s" % [done, failed], failed.is_empty())


func _try_call(e: Dictionary, call: Dictionary) -> bool:
	var vars := {}  # "g12" / "o52" -> [values]
	for gtxt in call.guards:
		var m := RegEx.create_from_string("IF_VAR (gvar(\\d+)|obj#(\\d+)\\.var) == (\\d+)").search(String(gtxt))
		if m == null:
			continue
		var k := ("g" + m.get_string(2)) if m.get_string(2) != "" else ("o" + m.get_string(3))
		var vals: Array = vars.get(k, [])
		vals.append(int(m.get_string(4)))
		vars[k] = vals
	var combos := [{}]
	for k in vars:
		var opts: Array = vars[k].duplicate()
		opts.append(int(vars[k].max()) + 1)
		var next := []
		for c in combos:
			for v in opts:
				var d: Dictionary = c.duplicate()
				d[k] = v
				next.append(d)
		combos = next
	for combo in combos:
		for yes in [true, false]:
			for eb in call.entered_by:
				var rt := await _level(String(e.from))
				rt.yes_no = func(_p): return yes
				for k in combo:
					if String(k).begins_with("g"):
						rt.state.set_var(int(String(k).substr(1)), int(combo[k]))
					else:
						rt.world.objects[int(String(k).substr(1))].var_byte = int(combo[k])
				var t: Dictionary = rt.vm.triggers[int(eb.trigger)]
				if int(t.event_code) == 0x29:
					rt.state.global_timers = 1
					await rt.run_ticks(int(t.w2) * 15 + 20)
				else:
					await rt.run_trigger(rt.level, int(eb.trigger))
				var tick := 0
				while rt.pending_level.is_empty() and tick < 120:
					await rt.step()
					tick += 1
				var ok: bool = rt.pending_level.get("level", "") == String(e.to) and bool(rt.pending_level.get("cache", false)) == bool(call.cache_current)
				_free(rt)
				if ok:
					return true
	return false


# ------------------------------------------------------------------ engine edges

func _engine_edges() -> void:
	var tr := AgeTravel.new(AgeState.new())
	add_child(tr)
	await tr.new_game()
	_check("new game starts in M3_00 (fresh: A(WORLD, 99))", tr.runtime.level == "M3_00" and tr.history == ["M3_00"])
	# the arrival plays to its end: the player's actor flies sequences 5, 4, 3, 6 on its own object; ES 6 -> M1_00
	var n := 0
	while tr.runtime.level == "M3_00" and n < 3000:
		await tr.run(1)
		n += 1
	_check("M3_00: the arrival sequences end with ES 6 -> EXTERN 5 -> M1_00 (after %d ticks = %.0f s)" % [n, n * 0.07],
		tr.runtime.level == "M1_00" and tr.history == ["M3_00", "M1_00"] and not tr.state.has_cache("M3_00"))
	# Esc in the arrival scene
	await tr.new_game()
	var esc: bool = await tr.escape()
	var esc2: bool = await tr.escape()
	_check("Esc in M3_00 skips to M1_00 (uncached); Esc elsewhere does nothing", esc and tr.runtime.level == "M1_00"
		and not tr.state.has_cache("M3_00") and not esc2)
	# death: survival 0 -> "YOU'RE DEAD!" for 15 frames, frozen, then M9_00 (no cache)
	tr.runtime.stats.set_stat(AgeScriptStats.SURVIVAL, 0)
	await tr.run(1)
	var dying: bool = tr.runtime.dead and tr.runtime.frozen and tr.runtime.level == "M1_00"
	await tr.run(16)
	_check("death: frozen for 15 frames, then M9_00 (M1_00 not cached)", dying and tr.runtime.level == "M9_00" and not tr.state.has_cache("M1_00"))
	tr.queue_free()


# ------------------------------------------------------------------ per-level cache

func _cache_round_trip() -> void:
	var tr := AgeTravel.new(AgeState.new())
	add_child(tr)
	tr.state.new_game()
	await tr.enter("M1_00")
	var rt := tr.runtime
	var entries := []
	rt.world.objects[10].var_byte = 77
	rt.player_obj().pos = Vector3(-88, -15, 1200)
	rt.stats.set_stat(AgeScriptStats.SURVIVAL, 150)
	tr.state.set_clock(200)
	# the bar door: CLIPRIS object 235, use (action 99) -> T75 -> EXTERN 4 6 0
	await rt.object_action(235, 99)
	_check("M1_00 bar door (obj 235, use): EXTERN 4 asks M6_00 with the cache", rt.pending_level == {"level": "M6_00", "cache": true})
	await tr.apply_pending()
	_check("M6_00 entered fresh; M1_00's snapshot is in the cache", tr.runtime.level == "M6_00" and tr.state.has_cache("M1_00"))
	tr.level_entered.connect(func(l, restored, _r): entries.append([l, restored]))
	tr.runtime.stats.set_stat(AgeScriptStats.SURVIVAL, 90)
	tr.state.set_clock(250)
	# leave the bar the way its script does (label 87 -> EXTERN 5 1 0)
	await tr.runtime.vm.label(87)
	await tr.apply_pending()
	rt = tr.runtime
	_check("back in M1_00 restored from the cache (snapshot consumed)", entries == [["M1_00", true]] and not tr.state.has_cache("M1_00"))
	_check("restored: object byte and the player's position as they were when leaving",
		rt.world.objects[10].var_byte == 77 and rt.player_pos() == Vector3(-88, -15, 1200))
	_check("restored entry: A(WORLD, re-entry code 100) re-swapped the district bands, then A(WORLD, 89)",
		rt.pictures.size() == 2 and rt.state.reentry_code == 100)
	_check("restored as SAVED.GAM does (user decision: faithful): the player's stats and the clock rewound to leaving time",
		rt.stats.get_stat(AgeScriptStats.SURVIVAL) == 150 and tr.state.clock == 200)
	tr.queue_free()


# ------------------------------------------------------------------ the ship's routes, as replayed in DOSBox

## AGE DOSBox check step 6 (2026-10-04, README): the original replayed from the bar to the fortress; the ship
## (M5_00, entered from the church, the desert or the robot complex) took these routes with the variables read
## from the original's saves at each stage. Runs M5_00 until its sequence changes level.
func _ship_routes() -> void:
	var routes := [
		# [variables set before boarding, expected destination, check after arrival]
		[{20: 3, 21: 1, 22: 1}, "M4_00", "first church visit (no variable): left in the desert"],
		[{20: 3, 21: 1, 22: 1, 23: 1, 41: 1, 43: 1}, "M6_04", "Monh met once (gvar23 = 1): back to the church"],
		[{14: 1, 20: 4, 21: 1, 22: 4, 23: 3, 25: 2}, "M4_00", "Saar Soufi freed, the blessing (23 = 3, 25 = 2): the desert again"],
		[{14: 1, 20: 4, 21: 2, 22: 4, 23: 3, 25: 2, 45: 1}, "M6_01", "robots beaten (45 = 1): the Teknos, gvar45 cleared"],
		[{14: 1, 20: 4, 21: 3, 22: 4, 23: 3, 25: 2}, "M2_00", "the bomb (21 = 3): the fortress, gvar100 consumed by the load"]]
	for r in routes:
		var tr := AgeTravel.new(AgeState.new())
		add_child(tr)
		tr.state.new_game()
		for v in r[0]:
			tr.state.set_var(v, r[0][v])
		await tr.enter("M5_00")
		var n := 0
		while tr.runtime.level == "M5_00" and n < 3000:
			await tr.run(1)
			n += 1
		var extra := true
		if r[1] == "M6_01":
			extra = tr.state.get_var(45) == 0
		if r[1] == "M2_00":
			extra = tr.state.get_var(100) == 0
		_check("ship: %s -> %s (%s, after %d ticks)" % [r[2], tr.runtime.level, r[1], n], tr.runtime.level == r[1] and extra)
		tr.queue_free()
		await get_tree().process_frame


# ------------------------------------------------------------------ hosts: AgeMain (3D) and AgeRoomHost (2D)

func _hosts() -> void:
	var gd: GameDefinition = Game.get_def("age")
	var extra_ok := true
	for op in AgeEventVM.AGE_OPLEN:
		if op >= 0x27 and int(gd.event_ops_extra.get(op, -1)) != int(AgeEventVM.AGE_OPLEN[op]):
			extra_ok = false
	_check("definition: event_ops_extra = the 0x27..0x4A operand lengths; systems.rooms = the room host",
		extra_ok and String(gd.systems.get("rooms", "")).ends_with("age_room_host.tscn") and gd.system("rooms") != null)
	var st: AgeState = Game.state()
	st.new_game()
	AgeScriptStats.of(st).reset()
	# AgeMain with scripts: the runtime runs on the host's WorldLoader and replaces its actors / vm
	var m: AgeMain = load("res://games/age/scenes/age_main.tscn").instantiate()
	m.manual = true
	m.scripts_on = true
	add_child(m)
	m.build("M1_00")
	for i in 3:
		await get_tree().process_frame
	_check("AgeMain + scripts: AGE VMs on the host's world, entry ran (district bands, re-entry code 100)",
		m.vm is AgeEventVM and m.actors is AgeActorSystem and m.scripts.runtime.world == m.loader
		and m.scripts.runtime.pictures.size() == 2 and st.reentry_code == 100)
	await m.vm.label(40)
	var g := WorldLoader.to_godot([0, -15, 0])
	_check("MOVE on the player's object moves the player (label 40 -> (0, -15, 0))",
		absf(m.player.global_position.x - g.x) < 0.01 and absf(m.player.global_position.z - g.z) < 0.01)
	m.queue_free()
	await get_tree().process_frame
	# AgeRoomHost: the runtime drives the room (animations, hotspots, click action) and clicks reach the VM
	st.new_game()
	AgeMain.pending_level = "M6_00"
	var h: AgeRoomHost = load("res://games/age/scenes/age_room_host.tscn").instantiate()
	add_child(h)
	for i in 3:
		await get_tree().process_frame
	var room = h.room
	_check("room host M6_00: entry script drove the room (click action 50, hotspot 10 off, sequence 14 running)",
		room.click_action == 50 and not room.hotspot_enabled(10) and room.anims.running.size() > 14 and room.anims.running[14] != 0)
	var before: int = h.runtime.vm.op_counts.values().reduce(func(a, b): return a + b, 0)
	room.activate(0)
	await get_tree().process_frame
	var after: int = h.runtime.vm.op_counts.values().reduce(func(a, b): return a + b, 0)
	_check("a hotspot click reaches the AGE VM (A(-1000, 50) ran a trigger)", after > before)
	_check("the 2D message box is the top strip (two rows)", h.strip != null and h.strip.two_rows)
	# DOSBox 2026-10-04: the 2D box is rows 0..7 (and 8..15 for a second row), centred, in the font's colour 1 (red)
	var sh: AgeShell = h.get_node("AgeShell")
	sh.set_mode("classic", false)
	sh.message = ""
	sh.set_message("«A new guy in the Centaurians bar!»")
	var reds := [0, 0, 0]
	for y in 24:
		for x in 320:
			if sh._overlay.get_pixel(x, y) == AgeClassicHud.C_FONT and sh._overlay.mask[y * 320 + x] != 0:
				reds[y / 8] += 1
	_check("2D box classic: one row at y 0..7 in colour 1 (%s red px by row band)" % [reds], reds[0] > 60 and reds[1] == 0 and reds[2] == 0)
	sh.set_message("{robot} Many enemies...\\{robot} But also some allies!")
	reds = [0, 0, 0]
	for y in 24:
		for x in 320:
			if sh._overlay.get_pixel(x, y) == AgeClassicHud.C_FONT and sh._overlay.mask[y * 320 + x] != 0:
				reds[y / 8] += 1
	_check("2D box classic: a two-row line at y 0 and 8 (%s)" % [reds], reds[0] > 30 and reds[1] > 30 and reds[2] == 0)
	h.queue_free()
	await get_tree().process_frame
	# monologue lines keep their row break and are timed on the raw text's length (0FA4:09EF)
	var dl := {"display_lines": ["Many enemies are waiting for you...", "But also some allies!"],
		"raw": "{robot} Many enemies are waiting for you...{robot}\\{robot} But also some allies!{robot}"}
	_check("monologue: two-row DAG line kept as 'a\\b', raw length %d (> 48: +2 s)" % AgeMonologue.raw_length(dl),
		AgeMonologue._line_text(dl) == "Many enemies are waiting for you...\\But also some allies!" and AgeMonologue.raw_length(dl) == 63)
	# M3_00: the 3D band draws in the room's CLT (2S3_00 = JOUR_1: Shade's day ramps), the classic sky ramps, the
	# ground polygons, and the projection centre 19 rows above the middle (pitch -32: 75 + (-32 * 75 >> 7) = 56)
	st.new_game()
	AgeMain.pending_level = "M3_00"
	var a: AgeRoomHost = load("res://games/age/scenes/age_room_host.tscn").instantiate()
	add_child(a)
	for i in 3:
		await get_tree().process_frame
	(a.get_node("AgeShell") as AgeShell).set_mode("classic", false)
	await get_tree().process_frame
	var j1 := AgePalette.clt("JOUR_1.CLT")
	_check("M3_00 band: palette = 2S3_00.CLT (= JOUR_1's sky / ground ramps), no day / night blend",
		a.band_palette != null and a.band_palette.sky_ramp() == j1.slice(0xE0, 0xF0) and a.band_palette.ground_ramp() == j1.slice(0xF0, 0x100))
	_check("M3_00 band classic: the ramp sky, the ground polygons (colour = tag) drawn, the ground plane hidden",
		a.band_classic and a._band_env.sky.sky_material == a._band_sky_classic and a.band_polys != null and a.band_polys.visible
		and not (a.band_world.get_node("Ground") as Node3D).visible)
	_check("M3_00 band: projection centre row 56 of 150 (pitch -32)", AgeRoomHost.centre_row(-32, 150) == 56)
	var cam := a.band_camera
	var axis := cam.unproject_position(cam.global_position - cam.global_transform.basis.z * 100.0)
	_check("M3_00 band: the view axis lands on row 56 (%.1f of %.0f)" % [axis.y / a.band.size.y * 150.0, a.band.size.y],
		absf(axis.y / a.band.size.y * 150.0 - 56.0) < 1.0)
	a.queue_free()
	await get_tree().process_frame
