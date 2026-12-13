extends Node
## AGE scripts' yes / no question (IF_YESNO, op 0x26; AgeYesNo + AgeShell.ask_yes_no; README "AGE yes / no
## question"): the key mapping of the original (1631:2861: Y J O S / Enter = yes, N / Esc = no, every language),
## pad A / B, the remake looks' panel and its mouse buttons, the classic look (no panel, clicks ignored), the world
## frozen while it is open, the message line held, the hint stripped; every IF_YESNO in the 14 levels (the audit);
## both answers of Karin's bargain (M6_01 label 118) and the interrogation (M6_03 label 105) in the real 2D host,
## and the formec change (M1_00 T76, obj#234) in the real 3D host. The bar (M6_00) has no question: its "leave the
## bar?" string is never shown by its script (label 87 leaves without asking).
## Run: godot --headless --path . res://tests/test_age_yes_no.tscn -- --game=age

var failures := 0
var checks := 0
const MIN_CHECKS := 30
## IF_YESNO count per level (the audit; reveng age/export/levels/*_script.txt).
const EXPECTED := {"M1_00": 5, "M2_00": 4, "M6_01": 1, "M6_03": 4}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the question pauses the tree
	await get_tree().process_frame
	_check("game picked: age (%s)" % Game.id, Game.id == "age")
	_unit()
	_audit()
	await _karin()
	await _interrogation()
	await _formec()
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	get_tree().paused = false
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	Music.quit(failures)


func _check(what: String, ok: bool) -> void:
	checks += 1
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1


# ------------------------------------------------------------------ input helpers

func _key(k: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = pressed
		get_viewport().push_input(ev)


func _pad(b: JoyButton) -> void:
	for pressed in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		ev.pressed = pressed
		get_viewport().push_input(ev)


func _click(at: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = at
		ev.global_position = at
		ev.pressed = pressed
		get_viewport().push_input(ev, true)   # (viewport coordinates: the window may be stretched)
		await get_tree().process_frame


func _frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


## Waits until the shell's question is open (a script reached IF_YESNO).
func _wait_open(s: AgeShell, limit := 120) -> bool:
	for i in limit:
		if s.yes_no_open():
			return true
		await get_tree().process_frame
	return s.yes_no_open()


func _wait_closed(s: AgeShell, limit := 30) -> bool:
	for i in limit:
		if not s.yes_no_open():
			await _frames(2)
			return true
		await get_tree().process_frame
	return false


# ------------------------------------------------------------------ unit

func _unit() -> void:
	var cases := {
		"«Have you got a pass?» Yes/No": "«Have you got a pass?»",
		"«You understand the terms»\\«of the bargain?» (Yes/No)": "«You understand the terms»\\«of the bargain?»",
		"«Will you behave, now?» Y/N": "«Will you behave, now?»",
		"I can have the medikit, Yes or No": "I can have the medikit",
		"«Want to leave the bar? Yes/No!»": "«Want to leave the bar?»",
		"═ Want a change of formec? Yes/No╬": "Want a change of formec?",   # the original font's marks go too
		"«Tu as un laissez-passer ?» O/N": "«Tu as un laissez-passer ?»",
		"Hast du einen Pass? J/N": "Hast du einen Pass?",
		"Nothing to strip": "Nothing to strip",
		"«Have you got a pass?»": "«Have you got a pass?»",
	}
	var bad := []
	for t in cases:
		if AgeYesNo.strip_hint(t) != cases[t]:
			bad.append("%s -> %s" % [t, AgeYesNo.strip_hint(t)])
	_check("strip_hint removes the key hint (Yes/No, (Yes/No), Y/N, Yes or No, O/N, J/N) %s" % [bad], bad.is_empty())
	var yes: bool = [KEY_Y, KEY_J, KEY_O, KEY_S, KEY_ENTER, KEY_KP_ENTER].all(func(k): return AgeYesNo.answer_of(_kev(k)) == 1)
	var no: bool = [KEY_N, KEY_ESCAPE].all(func(k): return AgeYesNo.answer_of(_kev(k)) == 0)
	var none: bool = [KEY_X, KEY_W, KEY_SPACE, KEY_A].all(func(k): return AgeYesNo.answer_of(_kev(k)) == -1)
	_check("keys as the original (1631:28CB..2932): Y J O S Enter = yes, N Esc = no, others ignored", yes and no and none)
	var pa := InputEventJoypadButton.new()
	pa.button_index = JOY_BUTTON_A
	pa.pressed = true
	var pb := InputEventJoypadButton.new()
	pb.button_index = JOY_BUTTON_B
	pb.pressed = true
	_check("pad A = yes, B = no", AgeYesNo.answer_of(pa) == 1 and AgeYesNo.answer_of(pb) == 0)
	var rel := _kev(KEY_Y)
	rel.pressed = false
	_check("a key release does not answer", AgeYesNo.answer_of(rel) == -1)
	var langs := {"en": "Y", "fr": "O", "de": "J", "it": "S", "es": "S"}
	var hb := []
	for l in langs:
		var h := AgeText.t("yesno_hint", l) % [AgeYesNo.YES_LETTER[l]]
		if not h.begins_with(langs[l]) or AgeText.t("yesno_yes", l) == "yesno_yes" or AgeText.t("yesno_no", l) == "yesno_no":
			hb.append(l)
	_check("the panel's texts in the five languages, the yes key per language (Y / O / J / S / S) %s" % [hb], hb.is_empty())


func _kev(k: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = true
	return ev


# ------------------------------------------------------------------ audit

## Every IF_YESNO in the levels' bytecode (a linear decode with the operand-length table).
func _audit() -> void:
	var found := {}
	var ok := true
	for lv in ["M1_00", "M1_01", "M2_00", "M2_01", "M3_00", "M4_00", "M4_01", "M5_00", "M6_00", "M6_01", "M6_02",
			"M6_03", "M6_04", "M9_00"]:
		var c := String(AgeData.level(lv).get("script_code_hex", "")).hex_decode()
		var pc := 0
		var n := 0
		while pc < c.size():
			if c[pc] == 0x26:
				n += 1
			pc += 1 + int(AgeEventVM.AGE_OPLEN.get(c[pc], 0))
		if n > 0:
			found[lv] = n
		if pc != c.size():
			ok = false
	_check("the 14 levels' bytecode decodes linearly", ok)
	_check("IF_YESNO in the levels: %s (M1_00 formec / weapons x2 / pass x2, M2_00 pass x2 / air regulator / medikit, M6_01 Karin, M6_03 interrogation x4)" % [found],
		found == EXPECTED)
	_check("the bar (M6_00) asks nothing: no IF_YESNO (its 'leave the bar?' string is not used by its script)", not found.has("M6_00"))


# ------------------------------------------------------------------ 2D

func _room_host(level: String) -> AgeRoomHost:
	var st := Game.state() as AgeState
	st.new_game()
	AgeScriptStats.of(st).reset()
	AgeMain.pending_level = level
	var h: AgeRoomHost = load("res://games/age/scenes/age_room_host.tscn").instantiate()
	h.process_mode = Node.PROCESS_MODE_PAUSABLE   # (this node runs always: the game's own scenes pause)
	add_child(h)
	for i in 30:
		await get_tree().process_frame
		if h.runtime and h.runtime.vm and AgeShell.instance and AgeShell.instance.runtime == h.runtime:
			break
	await _frames(4)
	return h


func _free_host(h: Node) -> void:
	get_tree().paused = false
	h.queue_free()
	await _frames(3)


## M6_01 label 118 (T16): IF_YESNO 1; yes -> SKIP 3 -> "go to Tekno city" (obj#1 stays 8 -> next click label
## 119, the gun); no -> obj#1 = 5 and the Saar Soufi line (the clicks go round 116..118 again: no soft-lock).
func _karin() -> void:
	var h := await _room_host("M6_01")
	var s := AgeShell.instance
	_check("M6_01: the room host with its shell hooked to the runtime (yes_no_host)",
		s != null and h.runtime.yes_no_host == s)
	if s == null:
		return
	var rt := h.runtime
	var ans := [["keyboard Y", true], ["keyboard N", false], ["mouse Yes", true], ["mouse No", false], ["pad A", true],
		["pad B", false], ["Enter", true], ["Esc", false], ["classic: key O", true], ["classic: key N", false]]
	for a in ans:
		var how: String = a[0]
		var classic := how.begins_with("classic")
		s.set_mode("classic" if classic else ("remade" if how.begins_with("mouse") and a[1] else "modern"), false)
		rt.world.objects[1].var_byte = 8
		rt.vm.label(118)
		var open := await _wait_open(s)
		var t0: int = rt.ticks
		await _frames(6)
		var frozen: bool = get_tree().paused and rt.ticks == t0
		var panel: bool = s.yes_no_ui.visible == (not classic)
		var held := s.message != ""
		if how.begins_with("mouse"):
			var b: Button = s.yes_no_ui.yes_button if a[1] else s.yes_no_ui.no_button
			await _click(b.get_global_rect().get_center())
		elif how == "keyboard Y":
			_key(KEY_Y)
		elif how == "keyboard N" or how == "classic: key N":
			if classic:
				await _click(Vector2(10, 10))   # the classic look ignores clicks (the original reads keys only)
				await _frames(2)
				_check("classic: a click does not answer", s.yes_no_open())
			_key(KEY_N)
		elif how == "pad A":
			_pad(JOY_BUTTON_A)
		elif how == "pad B":
			_pad(JOY_BUTTON_B)
		elif how == "Enter":
			_key(KEY_ENTER)
		elif how == "Esc":
			_key(KEY_ESCAPE)
		elif how == "classic: key O":
			_key(KEY_O)
		var closed := await _wait_closed(s)
		var v: int = rt.world.objects[1].var_byte
		var want := 8 if a[1] else 5
		_check("M6_01 Karin's bargain, %s -> %s: question open %s, world frozen %s, panel %s, line held %s; closed %s, obj#1 %d (want %d), unpaused %s"
			% [how, "yes" if a[1] else "no", open, frozen, panel, held, closed, v, want, not get_tree().paused],
			open and frozen and panel and held and closed and v == want and not get_tree().paused)
	_check("no menu opened by Esc / no level asked while answering", not s.menu.visible and rt.pending_level.is_empty())
	await _free_host(h)


## M6_03 label 105 (T7): IF_YESNO 0; yes -> obj#1 unchanged (the next click: label 106 / 107, freed); no ->
## obj#1 = 3 (another dose, the questions come back: no soft-lock).
func _interrogation() -> void:
	var h := await _room_host("M6_03")
	var s := AgeShell.instance
	if s == null:
		_check("M6_03: shell", false)
		return
	var rt := h.runtime
	s.set_mode("modern", false)
	for yes in [true, false]:
		rt.world.objects[1].var_byte = 6
		rt.vm.label(105)
		var open := await _wait_open(s)
		_key(KEY_Y if yes else KEY_N)
		var closed := await _wait_closed(s)
		var v: int = rt.world.objects[1].var_byte
		_check("M6_03 interrogation label 105, %s: open %s closed %s obj#1 %d (want %d)" % ["yes" if yes else "no", open, closed, v, 6 if yes else 3],
			open and closed and v == (6 if yes else 3))
	await _free_host(h)


# ------------------------------------------------------------------ 3D

## M1_00 T76 (obj#234 VEHIC01, use): IF_YESNO 0; no -> END (nothing changes, asked again next time); yes ->
## obj#234 var 1, obj#187 var 1 (the formec change).
func _formec() -> void:
	var st := Game.state() as AgeState
	st.new_game()
	AgeScriptStats.of(st).reset()
	var host := AgeMain.new()
	host.manual = true
	host.scripts_on = true   # (a manual host stays inert otherwise)
	host.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(host)
	host.build("M1_00")
	var s: AgeShell = null
	var rt: AgeLevelRuntime = null
	for i in 60:   # the scripts start after the host's build; the shell hooks the runtime when it exists
		await get_tree().process_frame
		s = host.shell
		rt = host.scripts.runtime if host.scripts else null
		if s and rt and rt.vm and rt.yes_no_host == s:
			break
	print("  info: shell %s runtime %s host %s" % [s, rt, rt.yes_no_host if rt else null])
	_check("M1_00: the 3D host's shell hooked to the runtime", s != null and rt != null and rt.yes_no_host == s)
	if s == null or rt == null:
		return
	s.test_mode = true
	for how in ["modern: key N", "classic: pad B", "remade: mouse No", "modern: mouse Yes"]:
		var yes: bool = String(how).ends_with("Yes")
		s.set_mode(how.get_slice(":", 0), false)
		rt.world.objects[234].var_byte = 0
		rt.world.objects[187].var_byte = 0
		rt.vm.action(-234, 99)
		var open := await _wait_open(s)
		await _frames(2)
		var paused := get_tree().paused
		var cursor := s.mode == "classic" or Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
		var panel: bool = s.yes_no_ui.visible == (s.mode != "classic")
		if how.ends_with("key N"):
			_key(KEY_N)
		elif how.ends_with("pad B"):
			_pad(JOY_BUTTON_B)
		else:
			var b: Button = s.yes_no_ui.yes_button if yes else s.yes_no_ui.no_button
			await _click(b.get_global_rect().get_center())
		var closed := await _wait_closed(s)
		var v234: int = rt.world.objects[234].var_byte
		var v187: int = rt.world.objects[187].var_byte
		_check("M1_00 formec change (T76), %s: open %s paused %s panel %s cursor %s; closed %s, obj#234 %d obj#187 %d (want %d)"
			% [how, open, paused, panel, cursor, closed, v234, v187, 1 if yes else 0],
			open and paused and panel and cursor and closed and v234 == (1 if yes else 0) and v187 == (1 if yes else 0)
			and not get_tree().paused)
	_check("M1_00: the yes / no question went to the message log",
		MessageLog.entries.any(func(e): return e.get("kind", "") == "prompt" and e.get("answer", "") != ""))
	await _free_host(host)
