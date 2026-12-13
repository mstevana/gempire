class_name Conversation
extends RefCounted
## Faithful port of the original conversation algorithm (reveng ge/docs/dialogue_system.md §5).
##
## Even steps are the player's (they pick one of 5 tones), odd steps are the NPC's (the NPC's mood cell
## picks the line). Records may jump ($SSN) or run a command (*NN). Mood (A = aggression, P = fear,
## 0..10) changes after every player line from the group's delta table.

signal line_shown(speaker: String, text: String, face_anim: Array)
signal yes_no_requested
signal finished
signal mood_changed(a: int, p: int)
## Every line starts with a voice sample by cell, played at `rate` Hz (17E4:06BC..07E0).
signal voice(file: String, rate: int)
## Remake addition: an item changed hands (kind "received" / "given" / "confiscated", the item's name), so the
## screen can say what the player got; the original only moved the item silently.
signal item_moved(kind: String, item_name: String)

enum { CONTINUE, MOVED, END }

const BUTTONS := [0, 2, 4, 6, 8]
const BUTTON_NAMES := {0: "Friendly", 2: "Timid", 4: "Neutral", 6: "Cheeky", 8: "Hostile"}
const BUTTON_KEYS := {0: "tone_friendly", 2: "tone_timid", 4: "tone_neutral", 6: "tone_cheeky", 8: "tone_hostile"}
const FAREWELL := {0: 91, 1: 97, 2: 95, 3: 98, 4: 93, 5: 94, 6: 92, 7: 96, 8: 90}
const THREAT_P := 6
## Voice per cell (17E4:06F3..07E0): HAHA.SND for cells 0/6, BLABLA.SND for 2/4/8; odd cells are silent.
const VOICES := {0: ["HAHA", 3500], 6: ["HAHA", 5000], 2: ["BLABLA", 4500], 4: ["BLABLA", 7000], 8: ["BLABLA", 5500]}
## The original EXE misreads the fear delta of *10 (P effectively drops to 0). Off = intended values.
static var replicate_exe_bugs := false

var db: DialogueDB
var npc: Dictionary
var scene := 0
var step := 0
var group := 0
var a0 := 0
var p0 := 0
var ended := false
var waiting_yes_no := {}
## Set by an NPC-to-NPC $ goto: the next NPC line waits for a click (17E4:085C).
var wait_click := false
var _trade_item := -1


static func band(v: int) -> int:
	return int(v * 64 / 10) / 22


## Tone button label in the current language (BUTTON_NAMES is the English fallback).
static func button_name(b: int) -> String:
	return I18n.ui(BUTTON_KEYS[b]) if BUTTON_KEYS.has(b) else BUTTON_NAMES.get(b, "")


static func can_talk(n: Dictionary) -> bool:
	return n.A != 10 and n.P != 10


func npc_cell() -> int:
	return band(npc.P) + 3 * band(npc.A)


func start(p_db: DialogueDB, p_npc: Dictionary) -> void:
	db = p_db
	npc = p_npc
	a0 = npc.A
	p0 = npc.P
	group = db.group_of(npc.npc_type)
	scene = 1 if npc.talk_count > 0 else 0
	step = 0
	npc.talk_count += 1
	mood_changed.emit(npc.A, npc.P)


func is_player_turn() -> bool:
	return not ended and waiting_yes_no.is_empty() and step % 2 == 0


## Text the player would say with this tone (hover preview), or "" if none.
func preview(button: int) -> String:
	var rec := db.find(scene, button, step, npc.npc_type)
	return _format(rec) if rec else ""


func choose(button: int) -> void:
	if not is_player_turn():
		return
	var prev := Vector2i(scene, step)
	var r := _say(button, "player")
	if r == END:
		_finish()
		return
	if Vector2i(scene, step) == prev and waiting_yes_no.is_empty():
		step += 1
	var d := db.mood_delta(group, button, npc.A, npc.P)
	npc.A = clampi(npc.A + d.x, 0, 10)
	npc.P = clampi(npc.P + d.y, 0, 10)
	mood_changed.emit(npc.A, npc.P)


## Runs the NPC's turn if it's due. Returns true if a line was produced.
func npc_turn() -> bool:
	if ended or not waiting_yes_no.is_empty() or step % 2 == 0:
		return false
	var prev := Vector2i(scene, step)
	var r := _say(npc_cell(), "npc")
	if r == END:
		var e: Dictionary = db.model.end_text
		var rec := db.find(int(e.scene), int(e.cell), int(e.step), npc.npc_type)
		if rec:
			line_shown.emit("npc", _format(rec), [])
		_finish()
	elif Vector2i(scene, step) == prev and waiting_yes_no.is_empty():
		step += 1
	return true


func answer_yes_no(yes: bool) -> void:
	if waiting_yes_no.is_empty():
		return
	var t: Dictionary = waiting_yes_no.target if yes else waiting_yes_no.target2
	waiting_yes_no = {}
	_goto(t)


func _say(cell: int, speaker: String) -> int:
	# the voice comes first, even when the cell has no line (17E4:06BC; the previous sample is cut, 3909:01E1)
	if VOICES.has(cell):
		voice.emit(VOICES[cell][0], VOICES[cell][1])
	var rec := db.find(scene, cell, step, npc.npc_type)
	if rec.is_empty():
		return CONTINUE
	var cmd: Dictionary = rec.get("command", {}) if rec.get("command") != null else {}
	if cmd.get("op") == "trade_offer_text":
		var mine := GameState.player_items()
		_trade_item = int(mine.pick_random().index) if mine.size() > 0 else -1
	line_shown.emit(speaker, _format(rec), rec.get("face_anim", []))
	if cmd.is_empty():
		return CONTINUE
	return _execute(cmd)


func _execute(c: Dictionary) -> int:
	match c.op:
		"goto":
			# a $SSN goto from an NPC step to another NPC step (both odd): the original waits for a click
			# between the two lines, with a 3000 Hz beep before and after (17E4:0896..08C1); the UI waits
			if step % 2 == 1 and int(c.target.step) % 2 == 1 and str(c.get("code", "$")).begins_with("$"):
				wait_click = true
			_goto(c.target)
			return MOVED
		"trade_accept":
			if _trade_item >= 0:
				var got := CardGates.item_name(npc.item) if npc.item != GameState.NO_ITEM else ""
				var gave := CardGates.item_name(_trade_item)
				GameState.trade(npc, _trade_item)
				item_moved.emit("given", gave)
				if got != "":
					item_moved.emit("received", got)
			_goto(c.target)
			return MOVED
		"yes_no":
			waiting_yes_no = c
			yes_no_requested.emit()
			return MOVED
		"if_player_has_no_items_goto":
			if GameState.player_items().is_empty():
				_goto(c.target)
				return MOVED
		"threat_check":
			_goto(c.target if npc.P > THREAT_P else c.target2)
			return MOVED
		"npc_gives_item":
			_npc_gives()
			_goto(c.target)
			return MOVED
		"if_npc_has_no_item_goto":
			if npc.item == GameState.NO_ITEM:
				_goto(c.target)
				return MOVED
		"adjust_mood":
			var dp: int = int(c.dP_original_exe) if replicate_exe_bugs else int(c.dP)
			npc.A = clampi(npc.A + int(c.dA), 0, 10)
			npc.P = clampi(npc.P + dp, 0, 10)
			mood_changed.emit(npc.A, npc.P)
		"confiscate_weapons_and_give_item":
			for n in GameState.confiscate_weapons():
				item_moved.emit("confiscated", n)
			_npc_gives()
		"farewell_by_mood_trend":
			var sa := signi(npc.A - a0) + 1
			var sp := signi(npc.P - p0) + 1
			_goto({"scene": FAREWELL[3 * sa + sp], "step": 1})
			return MOVED
		"end_conversation":
			return END
	return CONTINUE


func _npc_gives() -> void:
	var got := CardGates.item_name(npc.item) if npc.item != GameState.NO_ITEM else ""
	if GameState.npc_gives_item(npc) and got != "":
		item_moved.emit("received", got)


func _goto(t: Dictionary) -> void:
	scene = int(t.scene)
	step = int(t.step)


func _format(rec: Dictionary) -> String:
	var text := "\n".join(db.lines_of(rec) if db else rec.get("lines", [])).strip_edges()
	var cmd = rec.get("command")
	var subs := []
	if cmd is Dictionary:
		for s in cmd.get("substitution", []):
			match s:
				"player_alias": subs.append(GameState.player_alias)
				"npc_title": subs.append(npc.title)
				"player_item_name": subs.append(GameState.item_name(_trade_item))
				"npc_item_name": subs.append(GameState.item_name(npc.item))
		if cmd.get("op") == "goto" and text.contains("%s"):
			subs.append(GameState.item_name(npc.item))
	var at := text.find("%s")
	while at >= 0:
		var s: String = subs.pop_front() if subs.size() > 0 else GameState.player_alias
		text = text.substr(0, at) + s + text.substr(at + 2)
		at = text.find("%s", at + s.length())
	return text


func _finish() -> void:
	ended = true
	if npc.A == 0:
		npc.A = 1
	finished.emit()


## Leaving early (Esc / right-click): the exit cleanup still runs, A == 0 -> 1 (17E4:3610, on every exit
## of Converse).
func leave() -> void:
	if not ended:
		_finish()
