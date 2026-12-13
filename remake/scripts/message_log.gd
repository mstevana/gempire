class_name MessageLog
extends CanvasLayer
## Message history and conversation transcripts (remake addition, IDEAS C4/E1). Every message-line
## message (Hud.show_message: only new ones, a repeat only refreshes the line), every yes/no prompt with its
## answer and every conversation (NPC and player lines) is kept with the time and planet, for the session
## (not saved). The on-screen message line keeps the original timing and beep; this only records.
## The screen (key `message_log`, L; or Esc menu -> Messages) pauses the game while open.

signal closed

const MAX_ENTRIES := 300
## Filters of the screen.
const FILTERS := ["log_all", "log_messages", "log_talks"]

## {kind: "msg" | "prompt" | "talk", time, planet, text, count (msg repeats), answer (prompt),
##  npc (talk key), title (talk), lines: [[speaker, text]] (talk)}
static var entries: Array = []
static var _talk: Dictionary = {}


static func _stamp() -> Dictionary:
	return {"time": Time.get_time_string_from_system().left(5), "planet": GameState.planet}


## A new message-line message. The same text right after itself (e.g. the death message shown again each
## time the line frees) only counts up.
static func add_message(text: String) -> void:
	if text.strip_edges() == "":
		return
	var last: Dictionary = entries.back() if not entries.is_empty() else {}
	if last.get("kind", "") == "msg" and last.text == text:
		last.count += 1
		last.merge(_stamp(), true)
		return
	var e := _stamp()
	e.merge({"kind": "msg", "text": text, "count": 1})
	_push(e)


## A yes/no prompt; `answer_prompt` fills in the answer.
static func add_prompt(text: String) -> void:
	var e := _stamp()
	e.merge({"kind": "prompt", "text": text, "answer": ""})
	_push(e)


static func answer_prompt(yes: bool) -> void:
	for i in range(entries.size() - 1, -1, -1):
		if entries[i].kind == "prompt":
			if entries[i].answer == "":
				entries[i].answer = I18n.ui("yes") if yes else I18n.ui("no")
			return


## Starts a conversation transcript with an NPC (`npc` = "planet:table index").
static func begin_talk(npc: String, title: String) -> void:
	_talk = _stamp()
	_talk.merge({"kind": "talk", "npc": npc, "title": title, "lines": []})
	_push(_talk)


## One line of the current conversation: speaker "npc", "player" (a yes/no answer is a player line) or "item" (remake:
## an item received / given / confiscated).
static func add_line(speaker: String, text: String) -> void:
	if _talk.is_empty() or text.strip_edges() == "":
		return
	_talk.lines.append([speaker, text])


static func end_talk() -> void:
	if not _talk.is_empty() and _talk.lines.is_empty():
		entries.erase(_talk)  # nothing was said (e.g. left at once)
	_talk = {}


## Earlier conversations with the same NPC (oldest first), not the current one.
static func talks_with(npc: String) -> Array:
	return entries.filter(func(e): return e.kind == "talk" and e.npc == npc and not is_same(e, _talk))


static func clear() -> void:
	entries.clear()
	_talk = {}


static func _push(e: Dictionary) -> void:
	entries.append(e)
	while entries.size() > MAX_ENTRIES:
		entries.pop_front()


static func _esc(s: String) -> String:
	return s.replace("[", "[lb]")


## BBCode of one conversation's lines (shared with the dialogue screen's transcript).
static func talk_bbcode(e: Dictionary, dim := false) -> String:
	var out := PackedStringArray()
	for l in e.lines:
		var col := "#8cd9ff" if l[0] == "player" else ("#ffd95a" if l[0] == "item" else "#ffffff")
		if dim:
			col = "#7fa3b8" if l[0] == "player" else ("#b8a46a" if l[0] == "item" else "#a6a6a6")
		out.append("[color=%s]%s%s[/color]" % [col, "» " if l[0] == "player" else "", _esc(l[1])])
	return "\n".join(out)


## The whole log as BBCode, oldest first; filter 0 all, 1 messages and prompts, 2 conversations.
static func bbcode(filter := 0) -> String:
	var out := PackedStringArray()
	for e in entries:
		var head := "[color=#8c96a8]%s  %s[/color]  " % [e.time, I18n.ui("log_planet") % int(e.planet)]
		match e.kind:
			"msg":
				if filter == 2:
					continue
				out.append(head + _esc(e.text) + (" [color=#8c96a8](×%d)[/color]" % e.count if e.count > 1 else ""))
			"prompt":
				if filter == 2:
					continue
				out.append(head + "[color=#f2cc73]%s[/color]  [color=#8cd9ff]» %s[/color]" % [_esc(e.text),
					e.answer if e.answer != "" else "…"])
			"talk":
				if filter == 1:
					continue
				out.append(head + "[color=#f2cc73]%s[/color]" % (I18n.ui("log_talk_with") % _esc(e.title)))
				if not e.lines.is_empty():
					out.append("[indent]" + talk_bbcode(e) + "[/indent]")
	return "\n".join(out) if not out.is_empty() else "[color=#8c96a8]%s[/color]" % I18n.ui("log_empty")


# ------------------------------------------------------------------ the screen

var text: RichTextLabel
var filter := 0
var _was_paused := false
var _mouse_mode := Input.MOUSE_MODE_VISIBLE
var _filter_buttons: Array = []


func _ready() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS
	_was_paused = get_tree().paused
	_mouse_mode = Input.mouse_mode
	get_tree().paused = true
	Display.mouse(Input.MOUSE_MODE_VISIBLE)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.06, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 120; box.offset_right = -120; box.offset_top = 30; box.offset_bottom = -30
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var title := Label.new()
	title.text = I18n.ui("log_title")
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	box.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	for i in FILTERS.size():
		var b := Button.new()
		b.text = I18n.ui(FILTERS[i])
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(170, 36)
		b.pressed.connect(set_filter.bind(i))
		row.add_child(b)
		_filter_buttons.append(b)
	text = RichTextLabel.new()
	text.bbcode_enabled = true
	text.scroll_following = true
	text.selection_enabled = true
	text.focus_mode = Control.FOCUS_ALL
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("normal_font_size", 18)
	box.add_child(text)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	box.add_child(bottom)
	var back := Button.new()
	back.text = I18n.ui("menu_back")
	back.custom_minimum_size = Vector2(160, 40)
	back.pressed.connect(close)
	bottom.add_child(back)
	var hint := Label.new()
	hint.text = I18n.ui("log_hint")
	hint.add_theme_color_override("font_color", Color(0.65, 0.7, 0.8))
	bottom.add_child(hint)
	set_filter(0)
	text.grab_focus.call_deferred()


func set_filter(i: int) -> void:
	filter = i
	for k in _filter_buttons.size():
		_filter_buttons[k].set_pressed_no_signal(k == i)
	text.text = bbcode(i)
	text.scroll_to_line(maxi(0, text.get_line_count() - 1))


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_mouse") or event.is_action_pressed("message_log"):
		close()
		get_viewport().set_input_as_handled()


func close() -> void:
	if is_queued_for_deletion():
		return
	get_tree().paused = _was_paused
	Display.mouse(_mouse_mode)
	closed.emit()
	queue_free()
