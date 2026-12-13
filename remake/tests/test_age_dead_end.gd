extends Node
## The original's palace dead end and the remake's guard (AgeState.guard_palace_dead_end; README remake choices,
## user decision 2026-10-11). Through the real level scripts on a headless AgeTravel: an arrest (M1_00 label 15)
## after the church's second visit (gvar23 2, gvar22 4) and before Lonasi's proposition sets gvar22 6 / 3 and
## the palace then 2; the guard puts 4 back when the next level loads, so the palace's click action is 54 and
## the proposition (label 136: Army pass, gvar23 3) comes. Arrests at any other time (gvar23 0 / 1 / 3) give the
## original's values unchanged (the same gvar22 writes, the same levels). A save made in the dead end is repaired
## on load (from_dict); a save made mid-arrest is not touched. The full game is finished after such an arrest in
## test_age_walkthrough (_arrest_in_window).
## Run: godot --headless --path . res://tests/test_age_dead_end.tscn -- --game=age   (run_tests.sh adds --game=age)

var failures := 0
var checks := 0
const MIN_CHECKS := 16


func _ready() -> void:
	await get_tree().process_frame
	if Game.id != "age":
		_check("run with -- --game=age (current game: %s)" % Game.id, false)
		_finish()
		return
	_truth_table()
	_saves()
	# the first arrest (gvar29 0: gvar22 6 -> palace action 56 -> labels 140..144 = label 112's code -> M1_00)
	await _arrest_first(2, [6, 2, 4], true)   # in the window: repaired, the proposition comes
	await _arrest_first(0, [6, 2], false)     # before the church's first visit: the original
	await _arrest_first(1, [6, 2], false)     # after Monh (before the church's second visit): the original
	await _arrest_first(3, [6, 2], false)     # after the proposition: the original
	# the second arrest (gvar29 1: gvar22 6, 3 -> palace action 53 -> label 3: gvar22 2 -> M1_01, the prison)
	await _arrest_second(2, [6, 3, 2, 4])
	await _arrest_second(0, [6, 3, 2])
	await _arrest_second(3, [6, 3, 2])
	_finish()


## The guard alone: it fires only on gvar23 2 with gvar22 2.
func _truth_table() -> void:
	var st := AgeState.new()
	st.new_game()
	var fired := []
	for g23 in [0, 1, 2, 3, 4]:
		for g22 in [0, 1, 2, 3, 4, 6]:
			st.set_var(23, g23)
			st.set_var(22, g22)
			if st.guard_palace_dead_end():
				fired.append([g23, g22, st.get_var(22)])
			elif st.get_var(22) != g22:
				fired.append([g23, g22, "changed"])
	_check("guard: fires only on (gvar23 2, gvar22 2) -> 4: %s" % [fired], fired == [[2, 2, 4]])


## Saves (AgeState.to_dict / from_dict, as AgeSave.apply): the dead end repaired on load; mid-arrest and other
## states kept.
func _saves() -> void:
	for c in [[2, 2, 4], [2, 6, 6], [2, 3, 3], [2, 4, 4], [0, 2, 2], [1, 2, 2], [3, 2, 2]]:
		var a := AgeState.new()
		a.new_game()
		a.set_var(23, c[0])
		a.set_var(22, c[1])
		var b := AgeState.new()
		b.from_dict(a.to_dict())
		_check("save with gvar23 %d, gvar22 %d: loaded with gvar22 %d (expected %d)" % [c[0], c[1], b.get_var(22), c[2]],
			b.get_var(22) == c[2] and b.get_var(23) == c[0])


## A headless travel in M1_00 with gvar23 = g23 (gvar22 4 in the window, else 2 as after the audience), the
## gvar22 writes recorded.
func _travel(g23: int, g29: int) -> Array:
	var tr := AgeTravel.new(AgeState.new())
	add_child(tr)
	tr.state.new_game()
	tr.state.set_var(20, 4 if g23 >= 2 else 3)
	tr.state.set_var(23, g23)
	tr.state.set_var(22, 4 if g23 == 2 else 2)
	tr.state.set_var(29, g29)
	await tr.enter("M1_00")
	var writes := []
	tr.state.var_changed.connect(func(n: int, v: int) -> void:
		if n == 22:
			writes.append(v))
	return [tr, writes]


func _click_action(tr: AgeTravel) -> int:
	return int(tr.runtime.vm.click_action)


## The arrest (label 15 as the stunner's hit runs it), the palace with gvar22 6 (Lonasi x5: labels 140..144),
## T20 (the global timers, 4 s) -> M1_00. In the window the palace is then entered again (obj#232 T112) and
## Lonasi's proposition must come.
func _arrest_first(g23: int, expect: Array, proposition: bool) -> void:
	var r := await _travel(g23, 0)
	var tr: AgeTravel = r[0]
	var writes: Array = r[1]
	await tr.runtime.vm.label(15)
	await tr.apply_pending()
	var palace: bool = tr.runtime.level == "M6_02" and tr.state.get_var(22) == 6 and tr.state.has_cache("M1_00")
	for k in 5:
		await tr.runtime.hotspot_click(0)
	var n := 0
	while tr.runtime.level == "M6_02" and n < 400:
		await tr.run(1)
		n += 1
	_check("first arrest with gvar23 %d: palace (gvar22 6) %s, Lonasi x5, T20 -> %s; gvar22 writes %s (expected %s), gvar29 %d" % [g23, palace, tr.runtime.level, writes, expect, tr.state.get_var(29)],
		palace and tr.runtime.level == "M1_00" and writes == expect and tr.state.get_var(29) == 1 and tr.state.get_var(23) == g23)
	if proposition:
		await tr.runtime.object_action(232, 99)
		await tr.apply_pending()
		var act := _click_action(tr)
		_check("in the window: the palace again (obj#232 T112) with gvar22 4: click action %d (54: the proposition)" % act,
			tr.runtime.level == "M6_02" and tr.state.get_var(22) == 4 and act == 54)
		for k in 7:
			if tr.runtime.level != "M6_02":
				break
			await tr.runtime.hotspot_click(0)
		n = 0
		while tr.runtime.level == "M6_02" and n < 400:
			await tr.run(1)
			n += 1
		var army := int(tr.state.item(26).get("in_inventory", 0)) == 1
		_check("Lonasi's proposition (labels 130..136): Army pass (26) %s, gvar23 = 3, gvar24 = 2 -> M1_01 (%s)" % [army, tr.runtime.level],
			army and tr.state.get_var(23) == 3 and tr.state.get_var(24) == 2 and tr.runtime.level == "M1_01")
	tr.queue_free()
	await get_tree().process_frame


## The second arrest (gvar29 1): label 15 -> the palace with gvar22 3; label 3 (the end of T21's anim chain) sets
## gvar22 2 -> M1_01, the prison.
func _arrest_second(g23: int, expect: Array) -> void:
	var r := await _travel(g23, 1)
	var tr: AgeTravel = r[0]
	var writes: Array = r[1]
	await tr.runtime.vm.label(15)
	await tr.apply_pending()
	var palace: bool = tr.runtime.level == "M6_02" and tr.state.get_var(22) == 3
	await tr.runtime.vm.label(3)
	await tr.apply_pending()
	_check("second arrest with gvar23 %d: palace (gvar22 3) %s, label 3 -> %s; gvar22 writes %s (expected %s)" % [g23, palace, tr.runtime.level, writes, expect],
		palace and tr.runtime.level == "M1_01" and writes == expect)
	tr.queue_free()
	await get_tree().process_frame


func _finish() -> void:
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
