class_name AgeMonologue
extends RefCounted
## AGE's message line and its monologue queue (EMPIRE.EXE 0FA4:081B show, 0FA4:09B5 expiry, 0FA4:1021
## next_line, op SAY 1631:23DC; reveng age/docs/dialogue_age.md §3). There is no conversation screen: SAY
## queues a DIALOG<L>.DAG record (up to 10); its lines scroll one at a time on the HUD message strip, each
## for 3 s (+2 s when longer than 48 characters, +3 s in a 2D scene, -2 s on planet 3), and a record is
## dropped when the player has moved more than its radius (|dx| + |dz|) from where it was queued. MSG lines
## (event op 0x02) share the strip and the expiry. The presenter (AgeMonologueStrip or the HUD) listens to
## `line_changed`; "" clears the strip.

signal line_changed(text: String, speaker: String)

const QUEUE_MAX := 10
const BASE_MS := 3000.0
const LONG_MS := 2000.0     # strlen > 48
const SCENE_2D_MS := 3000.0
const PLANET3_MS := -2000.0

## Queue entries {id, radius, x, z}; the head is being read.
var queue: Array = []
## Line index inside the head record (the record is "open", [0x242A]).
var _line := 0
var _open := false
## The strip: current text, its speaker ("npc", "computer", "computer_alert", "" for MSG lines), time left.
var text := ""
var speaker := ""
var left_ms := 0.0
## Level context for the expiry (set by the runtime).
var is_2d := false
var planet := 0
## The player's position for the radius test (a Callable -> Vector3, set by the runtime).
var player_pos: Callable
## Pending EXTERN 8 attitude change {npc (dict), mode}, applied when the queue runs empty.
var _pending_mode := {}
## DAG records by id ({id, lines: [{speaker, text, display_lines}]}).
var records := {}
## Every line shown, in order (tests, the message log).
var shown: Array = []


## Loads DIALOG<letter>.json (AgeData; staging fallback).
func load_dialogue(letter: String) -> void:
	records.clear()
	var d: Dictionary = AgeData.dialogue(letter)
	for r in d.get("records", []):
		records[int(r.id)] = r


func has_record(id: int) -> bool:
	return records.has(id)


## SAY id, radius (1631:23DC): a full queue restarts from slot 0; the first entry starts playing at once.
func say(id: int, radius: int, at: Vector3) -> void:
	if queue.size() >= QUEUE_MAX:
		queue.clear()
		_open = false
	queue.append({"id": id, "radius": radius, "x": at.x, "z": at.z})
	if queue.size() == 1:
		next_line()


## SAY_CLEAR (1631:2650): the queue empties and the strip clears.
func clear() -> void:
	queue.clear()
	_open = false
	next_line()


## A killed Being empties the queue without touching the strip (2011:15BE).
func drop_queue() -> void:
	queue.clear()
	_open = false


## MSG / engine texts (0FA4:081B): "" is ignored; a "~" line is dropped while monologues are queued.
func show(t: String, who := "") -> void:
	if t == "":
		return
	if t.begins_with("~"):
		if not queue.is_empty():
			return
		t = t.substr(1)
	_set_line(t, who)


## Clears the strip (MSG 0).
func clear_line() -> void:
	text = ""
	speaker = ""
	left_ms = 0.0
	line_changed.emit("", "")


## `n` = the original string's length when it differs from t's (a DAG line's raw text with its speaker glyph
## pairs, 0FA4:09EF strlen([0x238A]) > 0x30).
func _set_line(t: String, who: String, n := -1) -> void:
	text = t
	speaker = who
	if n < 0:
		n = t.length()
	left_ms = BASE_MS + (LONG_MS if n > 48 else 0.0) + (SCENE_2D_MS if is_2d else 0.0) \
		+ (PLANET3_MS if planet == 3 else 0.0)
	shown.append(t)
	line_changed.emit(t, who)


## next_line (0FA4:1021): drop the records the player walked away from, read the head record's next line,
## drop the record after its last line, show the line; an empty queue clears the strip (show(NULL), 0FA4:0859:
## the 2D box rows 0..15 or the 3D strip filled with 0). An EMPTY line (raw "", only DAG 900's last, the ending's
## record in all five languages) goes to show(""), which returns at once (0FA4:081B): nothing is drawn or
## cleared and no expiry is armed, so the line before it stays (in 2D, where the expiry does not clear the box)
## until something else is shown. Returns false for such an empty line.
func next_line() -> bool:
	while not queue.is_empty():
		var q: Dictionary = queue[0]
		if player_pos.is_valid():
			var p: Vector3 = player_pos.call()
			if absf(p.x - float(q.x)) + absf(p.z - float(q.z)) > float(q.radius):
				queue.pop_front()
				_open = false
				continue
		if not _open:
			_open = true
			_line = 0
		var r: Dictionary = records.get(int(q.id), {})
		var lines: Array = r.get("lines", [])
		var line: Dictionary = lines[_line] if _line < lines.size() else {}
		_line += 1
		if _line >= lines.size():
			queue.pop_front()
			_open = false
		if is_empty_line(line):
			left_ms = 0.0
			if queue.is_empty():
				_apply_pending_mode()
			return false
		_set_line(_line_text(line), String(line.get("speaker", "")) if line.get("speaker") != null else "",
			raw_length(line))
		if queue.is_empty():
			_apply_pending_mode()
		return true
	clear_line()
	return true


## A DAG line with no text at all (show("") draws nothing, 0FA4:081B); a " " line is a line.
static func is_empty_line(line: Dictionary) -> bool:
	if line.has("raw"):
		return String(line.raw) == ""
	return line.has("text") and String(line.text) == ""


## The DAG line's length as the original measures it: the raw text, each speaker mark one byte (0xC8 / 0xC7,
## 0xCB / 0xCC).
static func raw_length(line: Dictionary) -> int:
	if not line.has("raw"):
		return -1
	return String(line.raw).replace("{robot}", ".").replace("{alert}", ".").length()


## A line's text with its row break kept as '\' (the 2D box draws two rows, 0FA4:0A41; DOSBox 2026-10-04: the
## arrival's "Many enemies are waiting for you... / But also some allies!" in two rows); the 3D strips show it
## as a space.
static func _line_text(line: Dictionary) -> String:
	var dl: Array = line.get("display_lines", [])
	return "\\".join(dl) if not dl.is_empty() else String(line.get("text", ""))


## Expiry (0FA4:09B5 -> 0C43..0CB5): when the line's time is up, a 3D level clears its strip (0C70..0CAB) and a
## 2D scene does NOT clear its box (only [0x242B] = 0, 0C69), then next_line follows (which clears both on an
## empty queue). So an empty last line (DAG 900, the ending M2_01) leaves the line before it on the 2D box for good.
func advance(ms: float) -> void:
	if left_ms <= 0.0:
		return
	left_ms -= ms
	if left_ms <= 0.0:
		left_ms = 0.0
		if queue.is_empty():
			clear_line()
		elif not next_line() and not is_2d:
			clear_line()


## The Communication key while a monologue plays: the next line at once (0FA4:1021 from 07B9:0096).
func hurry() -> void:
	if not queue.is_empty():
		next_line()


func is_busy() -> bool:
	return not queue.is_empty()


## EXTERN 8: an older pending change is applied first.
func defer_mode(npc: Dictionary, mode: int) -> void:
	_apply_pending_mode()
	_pending_mode = {"npc": npc, "mode": mode}


func _apply_pending_mode() -> void:
	if _pending_mode.is_empty():
		return
	_pending_mode.npc.mode = int(_pending_mode.mode)
	_pending_mode = {}


func snapshot() -> Dictionary:
	return {"queue": queue.duplicate(true), "line": _line, "open": _open}


func restore(d: Dictionary) -> void:
	queue = d.get("queue", []).duplicate(true)
	_line = int(d.get("line", 0))
	_open = bool(d.get("open", false))
