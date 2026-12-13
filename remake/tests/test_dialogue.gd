extends Node
## Headless check of the conversation engine against known outcomes from the original:
##  - planet 1 customs officer (type 4): the search confiscates weapons and hands over the badge
##  - every NPC on planets 1-2: random tones never crash / loop forever
## Run: godot --headless --path . res://tests/test_dialogue.tscn

var failures := 0
var checks := 0
## A script error that aborts part of the suite runs fewer checks: that fails too.
const MIN_CHECKS := 9


func _ready() -> void:
	await get_tree().process_frame
	_customs()
	_voices()
	await _transcript()
	await _pad_dialogue()
	_fuzz(1)
	_fuzz(2)
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	Music.quit(failures)


func _npc_of_type(t: int) -> Dictionary:
	for k in GameState.npcs:
		if GameState.npcs[k].npc_type == t:
			return GameState.npcs[k]
	return {}


func _run(db: DialogueDB, npc: Dictionary, tones: Array, moved := []) -> Conversation:
	var c := Conversation.new()
	c.item_moved.connect(func(k, n): moved.append([k, n]))
	c.start(db, npc)
	var guard := 0
	var i := 0
	while not c.ended and guard < 400:
		guard += 1
		if not c.waiting_yes_no.is_empty():
			c.answer_yes_no(randi() % 2 == 0)
		elif c.is_player_turn():
			c.choose(tones[i % tones.size()])
			i += 1
		else:
			c.npc_turn()
	if guard >= 400:
		push_error("conversation did not end (scene %d step %d)" % [c.scene, c.step])
		failures += 1
	return c


func _customs() -> void:
	GameState.load_planet(1)
	var db := DialogueDB.open(1, "B")
	var officer := _npc_of_type(4)
	var badge: int = officer.item
	var had := GameState.player_items().size()
	# give the player a weapon so the search has something to take
	for it in GameState.items:
		if int(it.holder) == 1:
			it.in_inventory = 1
			break
	var weapon_name := ""
	for it in GameState.player_items():
		if int(it.holder) == 1:
			weapon_name = it.name
	var moved := []
	_run(db, officer, [0], moved)
	var got: bool = int(GameState.items[badge].in_inventory) == 1
	var weapons := GameState.player_items().filter(func(it): return int(it.holder) == 1)
	_check("customs gives its item (%s)" % GameState.item_name(badge), got)
	_check("customs confiscates weapons", weapons.is_empty())
	# remake: the screen names what changed hands
	_check("the talk names the confiscated weapon and the received item %s" % [moved],
		moved.has(["confiscated", weapon_name]) and moved.has(["received", GameState.item_name(badge)]))


## Every line starts with a voice by cell (17E4:06BC): 0 HAHA 3500, 6 HAHA 5000, 2 BLABLA 4500,
## 4 BLABLA 7000, 8 BLABLA 5500; odd cells are silent.
func _voices() -> void:
	GameState.load_planet(1)
	var db := DialogueDB.open(1, "B")
	var heard := []
	var ok := true
	for b in Conversation.BUTTONS:
		var c := Conversation.new()
		c.voice.connect(func(f, r): heard.append([f, r]))
		c.start(db, _npc_of_type(4))
		heard.clear()
		c.choose(b)
		var want: Array = Conversation.VOICES[b]
		ok = ok and heard.size() == 1 and heard[0] == want \
			and ResourceLoader.exists("res://data/sounds/%s.wav" % want[0])
		heard.clear()
		var cell := c.npc_cell()
		if c.npc_turn():
			var want_npc: Array = [Conversation.VOICES[cell]] if Conversation.VOICES.has(cell) else []
			ok = ok and heard == want_npc
	_check("dialogue voices: each tone and NPC line plays its cell's HAHA/BLABLA at its rate", ok)


## Remake transcript (IDEAS E1): the dialogue screen keeps the lines of this talk and shows earlier talks
## with the same NPC; every line also goes to the message log.
func _transcript() -> void:
	GameState.load_planet(1)
	MessageLog.clear()
	var db := DialogueDB.open(1, "B")
	var npc := _npc_of_type(4)
	var said := []
	for pass_i in 2:
		var ui := DialogueUI.new()
		add_child(ui)
		ui.open(db, npc)
		ui._on_tone(Conversation.BUTTONS[0])
		if not ui.conv.ended and not ui.conv.is_player_turn():
			ui.conv.npc_turn()
		await get_tree().process_frame
		if pass_i == 0:
			said = MessageLog._talk.get("lines", []).duplicate()
			_check("transcript: %d lines of the talk shown on the dialogue screen and logged" % said.size(),
				said.size() >= 1 and ui.transcript.get_parsed_text().contains(said[0][1].strip_edges().left(20)))
		else:
			_check("transcript: the earlier talk with the same NPC shows above the new one",
				ui.transcript.get_parsed_text().contains(I18n.ui("log_earlier")) and MessageLog.talks_with(ui._npc_key).size() == 1)
		ui._close()
		await get_tree().process_frame
	get_tree().paused = false
	MessageLog.clear()


## Remake gamepad / keyboard dialogue (IDEAS E2): the focus lands on a mask when it is the player's turn
## (and previews its line), arrows / D-pad follow the mask grid, Enter / A picks the focused mask, the tone
## hotkeys (1-5, pad LB/RB/Y/LT/RT) pick theirs.
func _pad_dialogue() -> void:
	GameState.load_planet(1)
	MessageLog.clear()
	var db := DialogueDB.open(1, "B")
	var npc := _npc_of_type(4)
	var ui := DialogueUI.new()
	add_child(ui)
	ui.open(db, npc)
	for i in 300:  # the NPC may speak first
		if ui.conv.is_player_turn():
			break
		await get_tree().process_frame
	await _frames(2)
	var focus := get_viewport().gui_get_focus_owner()
	var cur: int = ui._buttons.find_key(focus) if focus else -1
	var preview: String = ui._player_text.text
	var want: int = DialogueUI.FOCUS_LINKS[cur][2] if cur >= 0 else -1
	_action("ui_right")
	await _frames(2)
	var moved := get_viewport().gui_get_focus_owner()
	_check("dialogue: focus on a mask at the player's turn (%d, preview '%s'), ui_right moves along the grid to %d (%s)" % [
			cur, preview.left(30), want, ui._buttons.find_key(moved)],
		cur >= 0 and preview != "" and want >= 0 and moved == ui._buttons[want])
	# Enter / A on the focused mask = clicking it
	ui.last_voice = []
	_action("ui_accept")
	await _frames(1)
	_check("dialogue: ui_accept picks the focused mask (voice %s = %s)" % [ui.last_voice, Conversation.VOICES[want]],
		ui.last_voice == Conversation.VOICES[want])
	ui._close()
	await _frames(1)
	# hotkey: tone_3 = centre mask (Neutral, cell 4)
	ui = DialogueUI.new()
	add_child(ui)
	ui.open(db, npc)
	for i in 300:
		if ui.conv.is_player_turn():
			break
		await get_tree().process_frame
	ui.last_voice = []
	_action("tone_3")
	await _frames(1)
	_check("dialogue: tone hotkey 3 picks the centre mask (voice %s = %s)" % [ui.last_voice if is_instance_valid(ui) else "closed",
			Conversation.VOICES[4]],
		is_instance_valid(ui) and ui.last_voice == Conversation.VOICES[4])
	if is_instance_valid(ui):
		ui._close()
	await _frames(1)
	get_tree().paused = false
	MessageLog.clear()


## Sends an input action (press, then release) through Input, as a key or pad button would.
func _action(action: String) -> void:
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = pressed
		Input.parse_input_event(ev)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _fuzz(planet: int) -> void:
	for trial in 20:
		GameState.load_planet(planet)
		var db := DialogueDB.open(planet, "B")
		for k in GameState.npcs:
			var npc: Dictionary = GameState.npcs[k]
			if not Conversation.can_talk(npc):
				continue
			var tones := []
			for n in 12:
				tones.append(Conversation.BUTTONS.pick_random())
			_run(db, npc, tones)
	print("fuzz planet %d done" % planet)


func _check(what: String, ok: bool) -> void:
	checks += 1
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1
