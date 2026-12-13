extends Node
## AGE end-to-end walkthrough: "can AGE actually be finished?" From a new game to the ending through the REAL
## game: the scenes the game itself opens (AgeMain / AgeRoomHost / AgeInterlude, changed by the scripts' EXTERN 4 /
## 5 through AgeTravel.leave and AgeMain.enter_level; this node stays on the root beside them), the level scripts
## on their own 70 ms ticks, the player's zone test on the FORMEC driven by the move action, pointer-mode clicks on
## 3D objects (AgeGameplay.click_view: touch / talk / a pass or the D.A.R.C switched on and used), the selector
## (select, F1, F10 throw) and hotspot clicks in the 2D rooms (AgeRoom.activate). The route (player_travel_story.md
## §3, rows 1..15): arrival M3_00 (ES 6) -> M1_00 -> bar M6_00 (Tekno pass) -> Teknos M6_01 (Karin) -> bar (Mother
## Lio, Rachnou pass) -> church M6_04 -> ship M5_00 -> desert M4_00 (island zone 108, edge 101: Monh's district,
## Monh) -> ship -> church -> M1_00 -> palace M6_02 (Lonasi) -> prison M1_01 (Saar Soufi) -> church -> ship ->
## desert (Monh: the D.A.R.C; edge 101: the Teknotour) -> robot complex M4_01 (D.A.R.C x3 on CERBER) -> ship ->
## Teknos (the Gravitik bomb) -> ship -> the M2_09 interlude -> fortress M2_00 (zone 117, bomb on, thrown) ->
## the ending M2_01 (DAG 900, the game menu on a click). Each step asserts the gvars / items / level that gate the
## next. Not real input (documented): the player is stood next to each target (a teleport, as GE's
## test_walkthrough), the debug "Illimited life" ([0x203], AgeStats.illimited_life) is on against the guards,
## acid and the bunker's defences, the game runs at Engine.time_scale 8, the intro is skipped (AgeMain.enter_level
## of the start level, as --skip-intro), and the scripts' yes / no questions are answered yes with a Y key through
## the shell's question (AgeShell.ask_yes_no / AgeYesNo, `_process` below) unless a step sets its own answers. No
## gvar is poked.
## The optional branches are walked on the way and the main route then finishes from the state they leave:
## after the bar, the audience (the customs walker's badge, M6_02 gvar22 1 -> 2), the arrest (Laser E picked up,
## the customs walker shot, its stunner hit -> label 15: gvar22 6 -> M6_02 -> M1_00), the weapons back (ROBERT,
## UNSTASH), the second arrest (gvar29 1: gvar22 3 -> M6_02 -> the prison M1_01 -> the interrogation M6_03 (a no,
## then yes) -> M1_00 outside the prison), the weapons back again; on the first desert visit the priest's tracer
## (gvar43); after the church's second visit, an arrest in the original's dead-end window (the remake's guard,
## AgeState.guard_palace_dead_end: gvar22 back to 4), its interrogation and the weapons back, then the palace.
## Their answers come from a Callable on the runtime (AgeLevelRuntime.yes_no).
## Run: godot --headless --path . res://tests/test_age_walkthrough.tscn -- --game=age

var failures := 0
var checks := 0
const MIN_CHECKS := 77
var st: AgeState
var host: Node
var lines: Array = []
var prompts_answered := 0   # questions answered yes with a Y key through the shell's prompt (_process)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # a yes / no question pauses the tree; _process answers it
	await get_tree().process_frame
	if Game.id != "age":
		_check("run with -- --game=age (current game: %s)" % Game.id, false)
		_finish()
		return
	# the test node must survive the game's own scene changes (AgeMain.enter_level / AgeInterlude.play_then):
	# a stand-in node becomes the current scene and is what the first change frees
	var stage := Node.new()
	stage.name = "Stage"
	get_tree().root.add_child(stage)
	get_tree().current_scene = stage
	st = Game.state()
	st.new_game()
	AgeScriptStats.of(st).reset()
	Engine.time_scale = 8.0
	AgeMain.enter_level(AgeState.START_LEVEL)
	_check("new game -> M3_00, the arrival", await _arrive("M3_00"))
	_check("M3_00: the arrival's sequence ends (ES 6, no Esc) -> M1_00", await _arrive("M1_00", 30.0))
	_god()
	# a failed step stops the walk (the later steps depend on it; no cascade into the suite's timeout)
	# the optional branches (_audience .. _weapons_back, _desert_priest) are walked on the way and the main route
	# then goes on to the ending from the state they leave
	for step in [_bar_first, _audience, _arrest_first, _weapons_back, _arrest_second, _interrogation, _weapons_back,
			_teknos_first, _bar_mother_lio, _church_first, _desert_priest, _desert_first, _church_second,
			_arrest_in_window, _interrogation, _weapons_back, _palace, _prison, _church_third,
			_desert_second, _robots, _teknos_bomb, _fortress]:
		if failures > 0:
			print("  FAIL the walk stopped before %s" % step.get_method())
			break
		await step.call()
	_finish()


## Clicks hotspot i until pred() holds or `most` clicks; returns pred().
func _click_until(i: int, pred: Callable, most := 12) -> bool:
	for k in most:
		if pred.call():
			return true
		if not (host is AgeRoomHost):
			break
		await _hotspot(i)
	return pred.call()


func _level_is(lv: String) -> bool:
	return _level() == lv and is_instance_valid(host) and host == get_tree().current_scene


func _level() -> String:
	var cs := get_tree().current_scene
	return String(cs.level) if cs and "level" in cs else ""


func _bar_first() -> void:
	var r := await _click_obj(235)
	_check("M1_00: a click on the bar door (CLIPRIS obj#235, T75) touches it: %s" % r, r.result == "touch")
	_check("M1_00 -> M6_00 (EXTERN 4: M1_00 cached)", await _arrive("M6_00") and st.has_cache("M1_00"))
	# the FORMEC's place as cached (object 1, the id-1 object): where the bar exit must put it back
	var left: Array = st.cached("M1_00").get("objects", [])[1] if st.has_cache("M1_00") else [false, 0, 0, 0]
	for i in [3, 3, 3, 3, 8, 8, 3, 3]:
		await _hotspot(i)
	var back := await _arrive("M1_00", 30.0)
	_check("bar: the contact (hotspot 3 x4), the weird one (8 x2), the contact (3 x2): Tekno pass (item 29), gvar20 = 1, gvar22 = 1 -> M1_00 (%s)" % _gv(),
		back and _has(29) and st.get_var(20) == 1 and st.get_var(22) == 1)
	var o := _orig()
	_check("bar exit (EXTERN 5 1 0): M1_00 restored, the player outside the bar door where they left (%d, %d), not the start (user bug 2026-10-13)" % [o.x, o.z],
		back and Vector2(o.x - float(left[1]), o.z - float(left[3])).length() < 2.0)


# ------------------------------------------------------------------ optional branches (not on the main route)

## The audience (player_travel_story.md §3 row 3): a first talk to the customs walker DOUANE2 obj#152 (T199) gives
## the Audience badge (item 27, kind 22); the badge on the palace reader BADGPARR obj#17 (T38: the badge taken,
## AFTER 2 13 -> label 13: gvar40 = 1, EXTERN 4 6 2) -> M6_02 with gvar22 1 (click action 51): Lonasi (hotspot 0
## x7: labels 100..104, the 0098 line, then label 112's code, which T9 / T10 share: gvar22 = 2, the global timers on)
## -> T20 (AT 4 s): gvar24 = 0, EXTERN 5 1 0 -> M1_00 restored (gvar40 1: label 40 puts the player at (0, 0)).
func _audience() -> void:
	_god()
	var r := await _click_obj(152, 40.0)
	await _wait(0.5)
	_check("M1_00: a click on the customs walker DOUANE2 obj#152 talks (T199): the Audience badge (item 27): %s" % r.result,
		r.result == "talk" and _has(27))
	r = await _use_on(27, 17)
	_check("M1_00: the badge (kind 22) on the palace reader BADGPARR obj#17 (T38): %s" % r.result, r.result == "use")
	_check("M1_00 -> M6_02 (label 13: gvar40 = 1, M1_00 cached; gvar22 1: click action 51), the badge taken (%s)" % _gv(),
		await _arrive("M6_02") and host.room.click_action == 51 and st.get_var(40) == 1 and st.has_cache("M1_00") and not _has(27))
	var n := await _clicks_until(0, func() -> bool: return st.get_var(22) == 2, 10)
	_check("M6_02: the audience (hotspot 0 x%d: labels 100..104, label 112's code): gvar22 = 2 (%s)" % [n, _gv()], st.get_var(22) == 2 and n == 7)
	var back := await _arrive("M1_00", 30.0)
	await _wait(0.5)
	var o := _orig()
	_check("M6_02 -> M1_00 (T20, AT 4 s): gvar24 = 0; label 40 (gvar40 1): the player at (0, 0) (%d, %d), gvar40 = 0 (%s)" % [o.x, o.z, _gv()],
		back and st.get_var(40) == 0 and st.get_var(24) == 0 and Vector2(o.x, o.z).length() < 30.0)


## Items the arrest confiscated (STASH ranges of M1_00 label 15), for _weapons_back.
var _stashed: Array = []


## A carried weapon (class 1 / 2), -1 if none.
func _weapon() -> int:
	var sel := AgeSelector.of(st)
	for i in sel.carried():
		if sel.is_weapon(int(i)):
			return int(i)
	return -1


## The arrest (§3 side branches): a shot on the customs walker DOUANE2 obj#152 (a Stunner Being at mode 2) makes
## it hostile (2011:1426); the player stays near it until its stunner hits (kind 9, T241: AFTER 3 15) and label 15
## (gvar70 0: no jammer) arrests: the weapons stashed, the receipt (item 23) given, the badge (27) taken, gvar22 =
## 6 (gvar29 0) or 3 (gvar29 1), gvar40 = 1, the walkers peaceful again (EXTERN 7), EXTERN 4 6 2 -> M6_02.
func _provoke_arrest() -> bool:
	var w := _weapon()
	var carried := AgeSelector.of(st).carried()
	if w < 0:
		print("   no weapon to provoke the customs walker with (carried %s)" % [carried])
		return false
	var r := await _use_on(w, 152, 60.0)
	host.gameplay.empty_selector()
	var n: Dictionary = host.gameplay.combat.npc_of(152)
	print("   shot at obj#152 with item %d: %s, its mode %s (carried %s)" % [w, r.result, n.get("mode"), carried])
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000 and _level_is("M1_00"):
		var o := _obj(152)
		if Vector2(o.pos.x - _orig().x, o.pos.z - _orig().z).length() > 60.0:
			await _stand(152, 40.0)
		await _wait(0.5)
	return await _arrive("M6_02", 20.0)


func _arrest_first() -> void:
	_god()
	# a weapon first: Laser E (item 7) lies next to the start (its NULOS obj#256), as the player finds it
	var r := await _click_obj(int(st.item(7).get("world_obj", 256)), 40.0)
	_check("M1_00: Laser E (item 7, obj#256 by the start) picked up: %s" % r.result, _has(7))
	var before := AgeSelector.of(st).carried()
	var arrested := await _provoke_arrest()
	_stashed = (st.stash as Array).duplicate()
	var lost := before.filter(func(i) -> bool: return not _has(int(i)))
	_check("M1_00: the customs walker shot, its stunner hit (T241 -> label 15): arrested -> M6_02 (M1_00 cached), gvar22 = 6, gvar40 = 1, click action 56; the weapons stashed %s (= lost %s), the receipt (23) given, the badge (27) gone (%s)" % [_stashed, lost, _gv()],
		arrested and st.get_var(22) == 6 and st.get_var(40) == 1 and host.room.click_action == 56 and st.has_cache("M1_00")
		and not _stashed.is_empty() and _stashed == lost and _has(23) and not _has(27))
	var n := await _clicks_until(0, func() -> bool: return st.get_var(22) == 2, 8)
	_check("M6_02 (gvar22 6): Lonasi (hotspot 0 x%d: labels 140..143 set gvar29 = 1, label 144 = label 112's code): gvar22 = 2 (%s)" % [n, _gv()],
		n == 5 and st.get_var(29) == 1 and st.get_var(22) == 2)
	var back := await _arrive("M1_00", 30.0)
	await _wait(0.5)
	var o := _orig()
	_check("M6_02 -> M1_00 (T20): label 40 at (0, 0) (%d, %d), gvar40 = 0, gvar24 = 0 (%s)" % [o.x, o.z, _gv()],
		back and st.get_var(40) == 0 and st.get_var(24) == 0 and Vector2(o.x, o.z).length() < 30.0 and st.get_var(22) == 2)


## The weapons back (M1_00 T207): ROBERT obj#247 (var 1 since the arrest) asks "weapons back?" (IF_YESNO 0, answered
## yes) and with the receipt (gvar74 1): UNSTASH, the receipt taken, gvar74 = 0.
func _weapons_back() -> void:
	_god()
	var asked := [0]
	var was: Callable = _rt().yes_no
	_rt().yes_no = func(_p: String) -> bool:
		asked[0] += 1
		return true
	var r := await _click_obj(247, 40.0)
	await _wait(1.0)
	_rt().yes_no = was
	var back := _stashed.filter(func(i) -> bool: return _has(int(i)))
	_check("M1_00: ROBERT obj#247 (T207, %s, asked %d, yes): UNSTASH: the stashed items %s carried again (%s), the stash empty, the receipt (23) taken, gvar74 = 0 (%s)" % [r.result, asked[0], _stashed, back, _gv()],
		r.result == "talk" and asked[0] == 1 and back == _stashed and (st.stash as Array).is_empty() and not _has(23) and st.get_var(74) == 0)


## The second arrest (gvar29 1 since the first): gvar22 = 3 -> M6_02, click action 53: labels 120 / 121 (the global
## timers on), T21 (AT 30 s): the anim chain label 1 -> 4 -> 2 -> 3: gvar22 = 2, EXTERN 5 1 1 -> M1_01, the prison.
func _arrest_second() -> void:
	_god()
	var before := AgeSelector.of(st).carried()
	var arrested := await _provoke_arrest()
	_stashed = (st.stash as Array).duplicate()
	var lost := before.filter(func(i) -> bool: return not _has(int(i)))
	_check("M1_00: the second arrest (gvar29 1): gvar22 = 3, gvar40 = 1, click action 53, the weapons stashed again %s (%s)" % [_stashed, _gv()],
		arrested and st.get_var(22) == 3 and st.get_var(40) == 1 and host.room.click_action == 53 and not _stashed.is_empty() and _stashed == lost)
	for k in 2:
		await _hotspot(0)
	_check("M6_02 (gvar22 3): Lonasi (hotspot 0 x2, labels 120 / 121): T21 (AT 30 s) -> labels 1, 4, 2, 3: gvar22 = 2 -> M1_01, the prison",
		await _arrive("M1_01", 60.0) and st.get_var(22) == 2)


## The interrogation (§2: M1_01 -> M6_03 -> M1_00): in the prison with gvar24 != 2 Saar Soufi's talk (T10) runs
## AFTER 20 3 -> label 3: EXTERN 5 6 3 -> M6_03 (gvar24 0: click action 50): hotspot 0 runs labels 100..108; 105 and
## 106 ask (IF_YESNO 0: no -> obj#1 var 3 (+1: label 104 again); yes goes on); 108: gvar24 = 1, gvar40 = 0, EXTERN 5 1
## 0 -> M1_00 restored, whose entry (gvar24 1) sends the player's actor to label 12: outside the prison (4400, -144).
func _interrogation() -> void:
	_god()
	var r := await _click_obj(36, 40.0)
	_check("M1_01 (gvar24 %d): a click on Saar Soufi talks (T10: AFTER 20 3): %s" % [st.get_var(24), r.result], r.result == "talk")
	var g23 := st.get_var(23)
	_check("M1_01: label 3 (gvar24 != 2) -> M6_03, the interrogation (click action 50), gvar23 unchanged (%d, %s)" % [g23, _gv()],
		await _arrive("M6_03", 60.0) and host.room.click_action == 50 and st.get_var(23) == g23)
	var answers := []
	_rt().yes_no = func(_p: String) -> bool:
		answers.append(answers.size() > 0)   # the first answer no, then yes
		return answers.back()
	var n := await _clicks_until(0, func() -> bool: return _level() != "M6_03", 16)
	_check("M6_03: the questions (hotspot 0 x%d; answers %s: the no asked again) -> label 108: gvar24 = 1, gvar40 = 0 (%s)" % [n, answers, _gv()],
		answers == [false, true, true] and st.get_var(24) == 1 and st.get_var(40) == 0)
	var back := await _arrive("M1_00", 30.0)
	await _wait(0.5)
	var o := _orig()
	# gvar22: the original's 2 after an arrest; 4 again in the dead-end window (gvar23 2: the remake's guard)
	_check("M6_03 -> M1_00 restored: gvar24 1 -> the player's actor label 12: outside the prison (%d, %d), gvar22 %d" % [o.x, o.z, st.get_var(22)],
		back and Vector2(o.x - 4400.0, o.z + 144.0).length() < 30.0 and st.get_var(22) == (4 if g23 == 2 else 2))


## The desert priest's tracer (§7 step 5, M4_00 T62): a talk to PRETRE2 obj#243 on the first desert visit gives
## the Tracer (item 33) and Laser C (83), takes Laser E / D / B (7, 37, 65), gvar43 = 1; a second talk only says a
## line (gvar43 1: SKIP 11), nothing given or taken.
func _desert_priest() -> void:
	_god()
	var before := AgeSelector.of(st).carried()
	var r := await _click_obj(243, 40.0)
	await _wait(1.0)
	_check("M4_00: a click on the priest PRETRE2 obj#243 talks (T62): %s; gvar43 = 1, the Tracer (33) and Laser C (83) given, Lasers E / D / B (7, 37, 65) not carried (had %s, now %s)" % [r.result, before, AgeSelector.of(st).carried()],
		r.result == "talk" and st.get_var(43) == 1 and _has(33) and _has(83) and not _has(7) and not _has(37) and not _has(65))
	var mid := AgeSelector.of(st).carried()
	r = await _click_obj(243, 40.0)
	await _wait(1.0)
	_check("M4_00: the priest again (gvar43 1): %s, nothing given or taken (%s)" % [r.result, AgeSelector.of(st).carried()],
		r.result == "talk" and AgeSelector.of(st).carried() == mid)


## Clicks hotspot i until pred() holds (at most `most` clicks); returns the clicks made (most + 1 if it never held).
func _clicks_until(i: int, pred: Callable, most := 12) -> int:
	for k in most + 1:
		if pred.call():
			return k
		if k == most or not (host is AgeRoomHost):
			break
		await _hotspot(i)
	return most + 1


func _teknos_first() -> void:
	var r := await _use_on(29, 230)
	_check("M1_00: the Tekno pass (kind 20) used on the BADGTECH reader obj#230 (T109): %s" % r, r.result == "use")
	_check("M1_00 -> M6_01 (the Tekno district)", await _arrive("M6_01"))
	for k in 4:
		await _hotspot(0)
	await _wait(5.0)   # T33: the global EV (4 s) after label 103 swaps hotspot 0 for Karin (2)
	_check("M6_01: after the worker (hotspot 0 x4) Karin's hotspot 2 is on and the worker's off",
		host.room.hotspot_enabled(2) and not host.room.hotspot_enabled(0))
	var asked := prompts_answered
	await _click_until(2, func() -> bool: return _level() != "M6_01", 14)
	var back := await _arrive("M1_00", 30.0)
	_check("M6_01: Karin (hotspot 2, label 118: the shell's question, answered Y): fusion gun (item 9), gvar21 = 1, gvar20 = 2 -> M1_00 (%s)" % _gv(),
		back and prompts_answered == asked + 1 and _has(9) and st.get_var(21) == 1 and st.get_var(20) == 2)


func _bar_mother_lio() -> void:
	_god()
	var r := await _click_obj(235)
	_check("M1_00: the bar door again: %s" % r, r.result == "touch")
	_check("M1_00 -> M6_00 (gvar20 2: click action 52)", await _arrive("M6_00") and host.room.click_action == 52)
	await _click_until(9, func() -> bool: return _level() != "M6_00", 10)
	var back := await _arrive("M1_00", 30.0)
	_check("bar: Mother Lio (hotspot 9 x6): Rachnou pass (item 28), gvar20 = 3 -> M1_00 (%s)" % _gv(),
		back and _has(28) and st.get_var(20) == 3)


func _church_first() -> void:
	_god()
	var r := await _use_on(28, 231)
	_check("M1_00: the Rachnou pass (kind 19) on the BADGRACH reader obj#231 (T110): %s" % r, r.result == "use")
	_check("M1_00 -> M6_04 (the church, gvar23 0)", await _arrive("M6_04"))
	await _click_until(0, func() -> bool: return _level() != "M6_04", 10)
	_check("M6_04: the priest (hotspot 0 x7, label 106 -> label 0) -> M5_00", await _arrive("M5_00", 30.0))
	_check("M5_00 (gvars 0: ES 2) -> M4_00, the desert (%s)" % _gv(), await _arrive("M4_00", 60.0))


func _desert_first() -> void:
	_god()
	var monh := _obj(88)
	_check("M4_00 first visit: Monh (YODA obj#88) is not in the start district (gvar27 %d, hidden %s)" % [st.get_var(27), monh.hidden],
		monh.hidden and st.get_var(27) == 0)
	# the island (zone 108) cycles the district the next edge crossing opens (T26: gvar28 0 -> 1), an edge
	# zone (101..104, T19..T22) wraps the player around and switches the district to it (label 14: gvar27 =
	# gvar28, label 13 -> label 1: Monh's)
	var in108 := await _drive_into(108)
	_check("M4_00: driving onto the island (zone 108 enter): gvar28 = 1 (%s)" % _gv(), in108 and st.get_var(28) == 1)
	var edge := await _drive_into(101)
	await _wait(0.5)
	_check("M4_00: driving into the north edge (zone 101): the wrap-around and Monh's district (gvar27 = 1), Monh shown (%s, hidden %s)" % [_gv(), monh.hidden],
		edge and st.get_var(27) == 1 and not monh.hidden)
	var r := await _click_obj(88, 40.0)
	_check("M4_00: a click on Monh with nothing on talks to him (A(-88, 0x4D), T63): %s" % r, r.result == "talk")
	_check("M4_00: Monh's first talk: gvar23 = 1, then AFTER 30 50 -> M5_00 (%s)" % _gv(), st.get_var(23) == 1 and await _arrive("M5_00", 90.0))
	_check("M5_00 (gvar23 1: ES 1, gvar45 0) -> M6_04", await _arrive("M6_04", 60.0))


func _church_second() -> void:
	_check("M6_04 (gvar23 1): click action 51", host.room.click_action == 51)
	await _click_until(2, func() -> bool: return _level() != "M6_04", 10)
	var back := await _arrive("M1_00", 30.0)
	_check("M6_04: the priest (hotspot 2 x6, label 115): gvar23 = 2, 25 = 1, 22 = 4, 20 = 4, 14 = 1 -> M1_00 (%s)" % _gv(),
		back and st.get_var(23) == 2 and st.get_var(25) == 1 and st.get_var(22) == 4 and st.get_var(20) == 4 and st.get_var(14) == 1)


## The original's dead end (README "AGE can be finished", remake choices: user decision 2026-10-11): an arrest
## after the church's second visit (gvar23 2, gvar22 4) and before the palace. gvar29 1 (the earlier arrests):
## label 15 writes gvar22 6, 3 -> M6_02 (click action 53) -> T21's anim chain, label 3: gvar22 2 -> M1_01. In the
## original nothing sets 4 again (only M6_04 label 115, which needs gvar23 1) and Lonasi's proposition never
## comes; the remake's guard (AgeState.guard_palace_dead_end, when M1_01 loads) puts 4 back. The arrest itself
## runs as the original's (the same writes before the guard's).
func _arrest_in_window() -> void:
	_god()
	_check("before the arrest: the dead-end window (gvar23 2, gvar22 4, gvar29 1) (%s)" % _gv(),
		st.get_var(23) == 2 and st.get_var(22) == 4 and st.get_var(29) == 1)
	var writes := []
	var rec := func(n: int, v: int) -> void:
		if n == 22:
			writes.append(v)
	st.var_changed.connect(rec)
	var before := AgeSelector.of(st).carried()
	var arrested := await _provoke_arrest()
	_stashed = (st.stash as Array).duplicate()
	var lost := before.filter(func(i) -> bool: return not _has(int(i)))
	_check("M1_00: arrested in the window: label 15 as before (gvar22 3, click action 53, the weapons stashed %s = lost %s) (%s)" % [_stashed, lost, _gv()],
		arrested and st.get_var(22) == 3 and host.room.click_action == 53 and not _stashed.is_empty() and _stashed == lost)
	for k in 2:
		await _hotspot(0)
	var prison := await _arrive("M1_01", 60.0)
	st.var_changed.disconnect(rec)
	_check("M6_02 -> M1_01 (label 3: the original's gvar22 = 2), then the guard on M1_01's load: gvar22 writes %s (= 6, 3, 2, 4), gvar23 2 (%s)" % [writes, _gv()],
		prison and writes == [6, 3, 2, 4] and st.get_var(22) == 4 and st.get_var(23) == 2)


func _palace() -> void:
	_god()
	var r := await _click_obj(232)
	_check("M1_00: a touch on the palace reader obj#232: %s" % r, r.result == "touch")
	_check("M1_00 -> M6_02 (the palace, gvar22 4: click action 54)", await _arrive("M6_02") and host.room.click_action == 54)
	await _click_until(0, func() -> bool: return _level() != "M6_02", 10)
	var back := await _arrive("M1_01", 30.0)
	_check("M6_02: Lonasi (hotspot 0 x7, label 136): Army pass (item 26), gvar23 = 3, gvar24 = 2 -> M1_01, the prison (%s)" % _gv(),
		back and _has(26) and st.get_var(23) == 3 and st.get_var(24) == 2)


func _prison() -> void:
	_god()
	var r := await _click_obj(36, 40.0)
	_check("M1_01: a click on Saar Soufi (BONZE2 obj#36) talks (T10: AFTER 20 3): %s" % r, r.result == "talk")
	_check("M1_01: label 3 (gvar24 2): gvar23 = 3 -> M6_04", await _arrive("M6_04", 60.0) and st.get_var(23) == 3)
	_check("M6_04's entry resets gvar24 = 0 (%s)" % _gv(), st.get_var(24) == 0)


func _church_third() -> void:
	_check("M6_04 (gvar23 3): click action 53", host.room.click_action == 53)
	await _click_until(2, func() -> bool: return _level() != "M6_04", 8)
	_check("M6_04: the priest (hotspot 2 x4, label 133): gvar25 = 2 -> M5_00 (%s)" % _gv(), await _arrive("M5_00", 30.0) and st.get_var(25) == 2)
	_check("M5_00 (gvar23 3) -> M4_00", await _arrive("M4_00", 60.0))


func _desert_second() -> void:
	_god()
	var monh := _obj(88)
	var d := Vector2(_orig().x - monh.pos.x, _orig().z - monh.pos.z).length()
	_check("M4_00 (gvar25 2): label 15 puts the player next to Monh (%d units, district gvar27 %d, gvar28 %d, Monh shown %s)" % [d, st.get_var(27), st.get_var(28), not monh.hidden],
		d < 150.0 and not monh.hidden)
	var r := await _click_obj(88, 40.0)
	await _wait(1.0)
	_check("M4_00: Monh's second talk (%s): the D.A.R.C (item 5), gvar21 = 2, gvar28 = 2 (%s)" % [r.result, _gv()],
		r.result == "talk" and _has(5) and st.get_var(21) == 2 and st.get_var(28) == 2)
	var edge := await _drive_into(101)
	await _wait(0.5)
	var door := _obj(8)
	_check("M4_00: an edge crossing (zone 101) opens the Teknotour district (gvar27 = 2), its door CLIPRIS obj#8 shown (%s, hidden %s)" % [_gv(), door.hidden],
		edge and st.get_var(27) == 2 and not door.hidden)
	r = await _click_obj(8)
	_check("M4_00: a touch on the Teknotour door (T66): %s" % r, r.result == "touch")
	_check("M4_00 -> M4_01, the robot complex", await _arrive("M4_01", 30.0))


func _robots() -> void:
	_god()
	var cer := _obj(52)
	for k in 3:
		if _level() != "M4_01":
			break
		var r := await _use_on(5, 52, 60.0)
		print("   DARC on CERBER: %s, var %d" % [r, cer.var_byte if is_instance_valid(host) and _level() == "M4_01" else -1])
	_check("M4_01: the D.A.R.C used on CERBER (obj#52) three times (A(-52, 1), label 15): gvar45 = 1 -> M5_00 (%s)" % _gv(),
		await _arrive("M5_00", 30.0))
	_check("M5_00 (gvar45 1: T6 clears it) -> M6_01", await _arrive("M6_01", 60.0) and st.get_var(45) == 0)


func _teknos_bomb() -> void:
	_check("M6_01 (gvar21 2): click action 52, Karin's hotspot 2 on", host.room.click_action == 52 and host.room.hotspot_enabled(2))
	await _click_until(2, func() -> bool: return _level() != "M6_01", 8)
	_check("M6_01: Karin (hotspot 2 x3, labels 160..162): the DARC taken, the Gravitik bomb (item 22) given, gvar21 = 3 (%s)" % _gv(),
		_has(22) and not _has(5) and st.get_var(21) == 3)
	_check("M6_01 -> M5_00 (label 170)", await _arrive("M5_00", 30.0))
	_check("M5_00 (gvar21 3: ES 3, gvar100 = 1) -> the M2_09 interlude -> M2_00 (gvar100 consumed)",
		await _arrive("M2_00", 90.0) and st.get_var(100) == 0)


func _fortress() -> void:
	_god()
	# inside the bunker 13 units short of zone 117, heading 0 (the DOSBox replay's spot, player_travel_story.md §8)
	var in117 := await _drive_into(117, 8.0, Vector3(-4000, 4180, 0))
	_check("M2_00: driving into the bunker (zone 117): gvar18 = 1 (%s)" % _gv(), in117 and st.get_var(18) == 1)
	# the loader's carried-item pass (116C:0632): the bomb, away from its home level (M6_01), has an object
	# appended to M2_00's world with its OBJ.3DW catalogue id 839 (T135's key)
	var bo := _obj(int(st.item(22).get("world_obj", -1))) if int(st.item(22).get("world_obj", -1)) >= 0 else null
	_check("M2_00: the carried bomb has an object of its own here (appended, id 839, hidden): %s" % [[bo.index, bo.id, bo.hidden] if bo else null],
		bo != null and bo.id == 839 and bo.hidden and bo.index >= host.loader.data.objects.size())
	var sel := AgeSelector.of(st)
	host.gameplay._switched(sel.select(22))
	host.gameplay.toggle_selector()
	await _wait(0.3)
	_check("M2_00: the bomb in the selector, switched on (F1: A(bomb, 0x54) on id 839): gvar18 = 2 (%s)" % _gv(), st.get_var(18) == 2)
	host.gameplay.throw_selector()
	_check("M2_00: the bomb put down (F10 throw: O(22, 2) -> label 11) -> M2_01, the ending", await _arrive("M2_01", 30.0))
	var sh := host.get_node_or_null("AgeShell") as AgeShell
	var t0 := Time.get_ticks_msec()
	while sh and not sh.end_lines_done() and Time.get_ticks_msec() - t0 < 30000:
		await get_tree().process_frame
	var mono = host.runtime.monologue
	_check("M2_01: the ending's lines (DAG 900, %d shown) played to the end, the last one stays on the box (\"%s\"), the game has ended, no menu yet" % [mono.shown.size(), String(mono.text).left(30)],
		sh != null and sh.ended and sh.end_lines_done() and mono.shown.size() >= 7 and String(mono.text) != "" and not sh.menu.visible)
	if sh:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		sh.end_input(click)
		_check("M2_01: a click opens the game menu (0357:0E90)", sh.menu.visible)


# ------------------------------------------------------------------ zones

## The zone record of id (or its switched-off id + 100), -1 if none.
func _record(id: int) -> int:
	for i in host.loader.zones.size():
		var zid := int(host.loader.zones[i].id)
		if zid == id or zid == id + 100:
			return i
	return -1


## Drives the FORMEC (the move action held) into zone `id` from 30 units outside its edge nearest the
## level's middle, until the zone test has flagged it inside (or the zone's enter moved the player away).
func _drive_into(id: int, limit := 8.0, from = null) -> bool:
	var rec := _record(id)
	if rec < 0:
		print("   zone %d: no record" % id)
		return false
	var z = host.loader.zones[rec]
	var cx := (float(z.x1) + float(z.x2)) * 0.5
	var cz := (float(z.z1) + float(z.z2)) * 0.5
	var start := Vector2(cx, cz)
	var h := 0.0
	# the edge whose outside is nearest the level's middle (0, 0)
	var cands := [[Vector2(cx, float(z.z1) - 30.0), 0.0], [Vector2(cx, float(z.z2) + 30.0), 180.0],
		[Vector2(float(z.x1) - 30.0, cz), 90.0], [Vector2(float(z.x2) + 30.0, cz), 270.0]]
	var best := INF
	for c in cands:
		if (c[0] as Vector2).length() < best:
			best = (c[0] as Vector2).length()
			start = c[0]
			h = c[1]
	if from is Vector3:
		start = Vector2(from.x, from.y)
		h = from.z
	var rt := _rt()
	# an entry sequence (M2_00's opening: frozen, the scripts' camera / ride) ends first
	var tw := Time.get_ticks_msec()
	while (rt.frozen or host.scripts.drives_player()) and Time.get_ticks_msec() - tw < 30000:
		await get_tree().process_frame
	await _place(start.x, start.y, h)
	var t0 := Time.get_ticks_msec()
	Input.action_press("move_forward")
	var ok := false
	while Time.get_ticks_msec() - t0 < int(limit * 1000.0):
		await get_tree().physics_frame
		if not is_instance_valid(rt) or rt.zone_inside.size() > rec and rt.zone_inside[rec] == 1:
			ok = true
			break
		var o := _orig()
		if (o - Vector3(start.x, o.y, start.y)).length() > 200.0:
			ok = true   # moved away by the zone's own trigger (a wrap-around MOVE)
			break
	Input.action_release("move_forward")
	# a lift the drive started (the bridge's 105 / 106) carries the player to its end first
	var t1 := Time.get_ticks_msec()
	while is_instance_valid(rt) and rt.riding and Time.get_ticks_msec() - t1 < 8000:
		await get_tree().process_frame
	print("   zone %d (record %d, %s) from (%d, %d) heading %d: %s, now at %s" % [id, rec, [z.x1, z.z1, z.x2, z.z2], start.x, start.y, h, ok, _orig() if is_instance_valid(host) else "-"])
	await _wait(0.3)
	return ok


func _finish() -> void:
	Engine.time_scale = 1.0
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


func _rt() -> AgeLevelRuntime:
	if host is AgeMain:
		return host.scripts.runtime if host.scripts else null
	if host is AgeRoomHost:
		return host.runtime
	return null


## Waits (real seconds) until the game's current scene is the host of `level` with its scripts started.
func _arrive(level: String, limit := 20.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(limit * 1000.0):
		await get_tree().process_frame
		var cs := get_tree().current_scene
		if cs == null or not ("level" in cs) or String(cs.level) != level:
			continue
		host = cs
		var rt := _rt()
		if rt == null or rt.vm == null:
			continue
		for i in 4:
			await get_tree().process_frame
		if not rt.message_line.is_connected(_on_line):
			rt.message_line.connect(_on_line)
		print("-- %s (%.1f s) gvars %s" % [level, (Time.get_ticks_msec() - t0) / 1000.0, _gv()])
		return true
	print("-- %s NOT reached (current %s)" % [level, get_tree().current_scene])
	return false


func _on_line(t: String, s: String) -> void:
	lines.append(t)
	print("   [%s] %s" % [s, t.left(60)])


func _gv() -> String:
	var out := []
	for i in range(1, 101):
		var v := int(st.get_var(i))
		if v != 0:
			out.append("%d=%d" % [i, v])
	return ", ".join(out)


func _dump(tag: String) -> void:
	print("   %s: gvars %s" % [tag, _gv()])


# ------------------------------------------------------------------ 3D helpers

func _god() -> void:
	var s = AgeScriptStats.of(st)
	if "illimited_life" in s:
		s.illimited_life = true


func _obj(i: int) -> WorldObj:
	return host.loader.objects[i]


func _orig() -> Vector3:
	return WorldLoader.to_original(host.player.global_position)


## Puts the FORMEC at original (x, z) facing heading h (0 = +z, 90 = +x) at its hover height (a teleport,
## as GE's walkthrough stands the player next to its targets).
func _place(x: float, z: float, h: float) -> void:
	var y: float = host.player.global_position.y
	var g := WorldLoader.to_godot([x, 0.0, z])
	host.player.global_position = Vector3(g.x, y, g.z)
	host.player.rotation = Vector3(0, -deg_to_rad(h), 0)
	await get_tree().physics_frame
	await get_tree().process_frame
	# a few 70 ms ticks: the id-1 object (what reach, talk range and the zone test read) follows the player
	# on the host's tick
	await _wait(0.25)


## Stands `d` units from object i (on the side of `from_h`: the heading from the object to the player), facing it.
func _stand(i: int, d := 40.0, from_h := 180.0) -> void:
	var o := _obj(i)
	var x := o.pos.x + sin(deg_to_rad(from_h)) * d
	var z := o.pos.z + cos(deg_to_rad(from_h)) * d
	await _place(x, z, fposmod(from_h + 180.0, 360.0))


## A pointer-mode click on object i in the 3D view (AgeGameplay.click_view, the original's 07B9:1D37 with the
## pointer on the object): the player is stood `d` units away on the first side (heading from the object) from
## which the aim's pick (the same ray / sphere test the click uses) finds object i at the aimed point.
func _click_obj(i: int, d := 100.0, sides := [180.0, 0.0, 90.0, 270.0, 135.0, 225.0, 45.0, 315.0], up := 10.0, touch := true) -> Dictionary:
	var o := _obj(i)
	if touch and AgeSelector.of(st).selector >= 0:
		host.gameplay.empty_selector()   # F9: nothing switched on, so the click touches / talks / picks up
	var lv := _level()
	var last := {"picked": false, "result": ""}
	var ups := [up, 0.0, -float(o.model.radius() if o.model else 0) * 0.4] if up != 0.0 else [0.0]
	# Beings walk past (and stop in front of) the targets: a few rounds, a second of game time apart
	for round in 6:
		for dd in [d, d * 0.6, d * 0.4, d * 0.25, d * 1.6]:
			for h in sides:
				for u in ups:
					await _stand(i, dd, h)
					var cam: Camera3D = host.player.camera
					var p := _project(cam, WorldLoader.to_godot([o.pos.x, o.pos.y - u, o.pos.z]))
					host.gameplay.aim_override = p
					var a: Dictionary = host.gameplay.aim()
					host.gameplay.aim_override = null
					if OS.has_environment("WALK_DEBUG"):
						print("    side %d d %d up %d: aim %s at %s" % [h, dd, u, a.obj.index if a.obj else -1, WorldLoader.to_original(a.point)])
					if a.obj == o:
						var me := host.player_obj() as WorldObj
						var t0 := Time.get_ticks_msec()
						while me and Vector2(me.pos.x - _orig().x, me.pos.z - _orig().z).length() > 2.0 and Time.get_ticks_msec() - t0 < 3000:
							await get_tree().process_frame
						var r: Dictionary = host.gameplay.click_view(p)
						r["side"] = h
						await _wait(0.3)
						if String(r.result) in ["", "far"] and _level_is(lv):
							last = r
							continue   # out of reach / talk range from here (A(obj) not raised): another spot
						return r
	print("   obj#%d %s (hidden %s) at %s: not clickable from any side (last %s)" % [i, o.model_name, o.hidden, o.pos, last])
	return last


## Puts carried item `item` in the selector (the inventory's drag), switches it on (F1) and clicks object i
## with it (use_on: O(item, used), A(obj, item kind)); the selector is emptied afterwards (F9).
func _use_on(item: int, i: int, d := 100.0) -> Dictionary:
	var sel := AgeSelector.of(st)
	host.gameplay._switched(sel.select(item))
	if sel.armed == 0:
		host.gameplay.toggle_selector()
	return await _click_obj(i, d, [180.0, 0.0, 90.0, 270.0, 135.0, 225.0, 45.0, 315.0], 10.0, false)


func _has(item: int) -> bool:
	return AgeSelector.of(st).is_carried(item)


## The viewport point of world point c through the camera's full projection (the inverse of
## AgeGameplay.view_ray_dir; Camera3D.unproject_position ignores the cockpits' off-axis frustum).
func _project(cam: Camera3D, c: Vector3) -> Vector2:
	var vs := cam.get_viewport().get_visible_rect().size
	var l := cam.global_transform.affine_inverse() * c
	var v: Vector4 = cam.get_camera_projection() * Vector4(l.x, l.y, l.z, 1.0)
	return Vector2((v.x / v.w + 1.0) * 0.5 * vs.x, (1.0 - v.y / v.w) * 0.5 * vs.y)


## Game-time wait (scaled by Engine.time_scale).
func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


# ------------------------------------------------------------------ 2D helpers

## A click on hotspot i of the room (AgeRoom.activate: A(-(1000 + i), click action)), then the line's time.
func _hotspot(i: int, wait := 1.0) -> void:
	if not (host is AgeRoomHost):
		print("   hotspot %d: not in a room (%s)" % [i, host])
		return
	print("   hotspot %d (enabled %s, action %d)" % [i, host.room.hotspot_enabled(i), host.room.click_action])
	host.room.activate(i)
	await _wait(wait)


## Answers the shell's yes / no question (IF_YESNO; the tree is paused while it is open) yes, as a player would:
## a Y key press through the viewport (AgeShell._yes_no_input).
func _process(_delta: float) -> void:
	var s := AgeShell.instance
	if s == null or not is_instance_valid(s) or not s.yes_no_open():
		return
	prompts_answered += 1
	print("   yes / no #%d: %s -> Y" % [prompts_answered, s.message.left(60)])
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = KEY_Y
		ev.physical_keycode = KEY_Y
		ev.pressed = pressed
		get_viewport().push_input(ev)
