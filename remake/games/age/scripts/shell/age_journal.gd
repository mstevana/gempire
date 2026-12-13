class_name AgeJournal
extends CanvasLayer
## AGE's objective reminder, journal and optional hints (GE's quality-of-life additions D1 / D2 / D3 carried over,
## user decision: every GE decision carries over to AGE; README "AGE shell" Objective and journal).
##
## - Objective: derived from the story order the level scripts enforce (checked 2026-10-04 against every
##   SET_GVAR / IF_VAR / EXTERN of the 14 listings, reveng age/docs/player_travel_story.md §3; the original shows no
##   objective, only the monologues). gvar20 the bar's thread (1 after the contact: go to the Teknos, 2 after the
##   Teknos: ask the bar, 3 Mother Lio gave the Rachnou pass, 4 the church sent you to the palace), gvar21 the
##   Teknos (1 the DARC deal, 2 Monh HANDED OVER the DARC, 3 the Gravitik bomb), gvar23 the church (0 first visit:
##   to the hermit; 1 Monh met once, back to the church; 2 sent to the palace; 3 Saar Soufi freed: Lonasi's
##   proposition, then the prison), gvar24 = 2 the prison (set by Lonasi; the church resets it on ENTRY, the bar /
##   Teknos / palace on leaving), gvar25 (1 sent to the palace, 2 the freed priest's blessing: Monh gives the DARC),
##   gvar45 = 1 the robots beaten in M4_01 (the ship clears it on the way to the Teknos), gvar100 = 1 sent to the
##   fortress (until the next level load consumes it, 0357:15A3; M2_00 is told by its name), gvar18 the bomb
##   (1 asked to connect it, 2 armed), and the current level. 17 stages (AgeText "obj_<stage>"), the remake's own
##   words, kept vague; the ending (M2_01) has none. Shown under the Esc menu's title (PauseMenu.objective_line ->
##   AgeShell.objective_line). The stages on the original's own variables, replayed in DOSBox from the bar to the
##   fortress: README "AGE DOSBox check step 6".
## - Journal: every line a Being says (monologues), every computer line and every level message (MSG) heard,
##   once each, by level; saved with the game (AgeSave "journal"), cleared by New game.
## - Hints: 1-2 per stage (AgeText "hint_<stage>_<n>"), revealed one at a time, only while "Show hints" is ticked
##   (user://age/settings.cfg [assist] hints, **off by default**).
## The panel (AgeJournal.new()) pauses the game while open when opened from the game (J); from the Esc menu it
## returns there.

signal closed

const MAX_ENTRIES := 300

## [{"lv": level name, "who": speaker ("npc", "computer", "computer_alert", "" for a message), "text": String}]
static var entries: Array = []
## stage -> hints revealed
static var hints_seen := {}
static var _hints_on := -1


static func reset() -> void:
	entries = []
	hints_seen = {}


static func to_dict() -> Dictionary:
	return {"entries": entries.duplicate(true), "hints": hints_seen.duplicate()}


static func from_dict(d: Dictionary) -> void:
	reset()
	for e in d.get("entries", []):
		if e is Dictionary:
			entries.append({"lv": String(e.get("lv", "")), "who": String(e.get("who", "")), "text": String(e.get("text", ""))})
	var h = d.get("hints", {})
	if h is Dictionary:
		for k in h:
			hints_seen[String(k)] = int(h[k])


## The text without the original's frame / speaker glyphs, one line ('\' = row break).
static func clean(text: String) -> String:
	var out := ""
	for ch in text:
		if not ch in "╦╠╚Ã═╬~«»":
			out += ch
	return out.replace("\\", " ").replace("{robot}", "").replace("{alert}", "").strip_edges()


## A line heard in level `lv`, recorded once (same level and text).
static func add(lv: String, who: String, text: String) -> void:
	text = clean(text)
	if text == "":
		return
	for e in entries:
		if e.text == text and e.lv == lv:
			return
	entries.append({"lv": lv, "who": who, "text": text})
	if entries.size() > MAX_ENTRIES:
		entries.pop_front()


## Whether a message-line text is story text worth keeping: a Being's / the computer's line, or a message of the
## level's own string table (MSG); the engine's ALL strings (ATTACKED!, out of reach, ...) and the remake's UI
## messages are not.
static func is_story_line(st: Object, who: String, text: String) -> bool:
	if who in ["npc", "computer", "computer_alert"]:
		return true
	if who != "" or st == null or clean(text) == "":
		return false
	var msgs = st.get("level_data").get("messages", []) if st.get("level_data") is Dictionary else []
	if msgs is Dictionary:
		msgs = msgs.get(AgeState._letter(), [])
	var t := clean(text)
	for m in msgs:
		if clean(String(m)) == t:
			return true
	return false


# ------------------------------------------------------------------ objective

## The objective stage from the story state (`st` an AgeState; `level` the level shown, default st.level).
static func stage(st: Object, level := "") -> String:
	if st == null:
		return "arrival"
	var lv: String = level if level != "" else String(st.level)
	var g := func(n: int) -> int: return int(st.get_var(n))
	if lv == "M2_01":
		return "done"
	if g.call(18) == 2:
		return "fortress_drop"
	if g.call(18) == 1:
		return "fortress_arm"
	if lv == "M2_00" or g.call(100) == 1:
		return "fortress"
	if g.call(21) == 3:
		return "to_fortress"
	if g.call(45) == 1 or (lv == "M6_01" and g.call(21) == 2):  # the ship clears gvar45 on the way to the Teknos
		return "darc_back"
	if g.call(21) == 2:   # Monh handed over the DARC (M4_00 pc 1895): to the Teknotour, the robot CERBER
		return "robots"
	if g.call(25) == 2:   # the freed Saar Soufi's church (M6_04 pc 304): Monh gives the DARC
		return "monh"
	if g.call(24) == 2:   # Lonasi's proposition (M6_02 pc 367..372): the prison M1_01
		return "prison"
	if g.call(23) == 3 and g.call(25) == 1:   # Saar Soufi freed (M1_01 T11 -> M6_04, which resets gvar24)
		return "freed"
	if g.call(23) == 2 or g.call(25) == 1:   # the church's second talk (M6_04 pc 201..213)
		return "palace"
	if g.call(23) == 1:   # Monh met once (M4_00 T63): back to the church
		return "back_church"
	if g.call(20) == 3:
		# the church's first talk changes no variable: the ship then the desert mean "find the hermit"
		return "hermit" if lv in ["M5_00", "M4_00", "M4_01"] else "church"
	if g.call(21) == 1:
		return "bar_again"
	if g.call(20) == 1:
		return "factory"
	if lv == "M3_00" or lv == "":
		return "arrival"
	return "bar"


static func objective(st: Object, level := "") -> String:
	var s := stage(st, level)
	return "" if s == "done" else AgeText.t("obj_" + s)


static func hints_enabled() -> bool:
	if _hints_on < 0:
		var cfg := ConfigFile.new()
		cfg.load(Game.settings_path())
		_hints_on = 1 if cfg.get_value("assist", "hints", false) else 0
	return _hints_on == 1


static func set_hints_enabled(on: bool) -> void:
	_hints_on = 1 if on else 0
	var cfg := ConfigFile.new()
	cfg.load(Game.settings_path())
	cfg.set_value("assist", "hints", on)
	cfg.save(Game.settings_path())


## The hints revealed so far for the current stage.
static func hints(st: Object, level := "") -> Array:
	var s := stage(st, level)
	var out := []
	for n in mini(int(hints_seen.get(s, 0)), AgeText.hint_count(s)):
		out.append(AgeText.t("hint_%s_%d" % [s, n + 1]))
	return out


static func hint_count(st: Object, level := "") -> int:
	return AgeText.hint_count(stage(st, level))


## Reveals the next hint of the current stage; false when all are shown.
static func reveal_hint(st: Object, level := "") -> bool:
	var s := stage(st, level)
	if int(hints_seen.get(s, 0)) >= AgeText.hint_count(s):
		return false
	hints_seen[s] = int(hints_seen.get(s, 0)) + 1
	return true


static func level_name(lv: String) -> String:
	return AgeText.t("lvl_" + lv) if AgeText.has("lvl_" + lv) else lv


# ------------------------------------------------------------------ panel

var state: Object
var level := ""
var from_menu := false
var _mouse_before := Input.MOUSE_MODE_CAPTURED
var _box: VBoxContainer
var _hint_box: VBoxContainer


func _ready() -> void:
	layer = 21
	process_mode = Node.PROCESS_MODE_ALWAYS
	if state == null and Game.id == "age":
		state = Game.state()
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.025, 0.02, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 140; scroll.offset_right = -140; scroll.offset_top = 30; scroll.offset_bottom = -30
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_box)
	if not from_menu:
		_mouse_before = Input.mouse_mode
		get_tree().paused = true
	Display.mouse(Input.MOUSE_MODE_VISIBLE)
	_build()


func _heading(text: String, size := 22) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1.0, 0.78, 0.42))
	_box.add_child(l)
	return l


func _para(parent: Control, text: String, color := Color(0.88, 0.86, 0.82), size := 16) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 600
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _build() -> void:
	for c in _box.get_children():
		c.queue_free()
	_heading(AgeText.t("journal_title"), 30)
	_heading(AgeText.t("journal_objective"))
	var obj := objective(state, level)
	_para(_box, obj if obj != "" else "-", Color(0.75, 0.95, 1.0), 19).name = "Objective"
	var hint_toggle := CheckButton.new()
	hint_toggle.name = "HintToggle"
	hint_toggle.text = AgeText.t("journal_hints")
	hint_toggle.button_pressed = hints_enabled()
	hint_toggle.toggled.connect(func(on): set_hints_enabled(on); _refresh_hints())
	_box.add_child(hint_toggle)
	_hint_box = VBoxContainer.new()
	_hint_box.name = "Hints"
	_box.add_child(_hint_box)
	_refresh_hints()
	_heading(AgeText.t("journal_clues"))
	if entries.is_empty():
		_para(_box, AgeText.t("journal_no_clues"), Color(0.6, 0.62, 0.66))
	var last: Variant = null   # no level yet (a "\u0000" sentinel made the parser warn about a NUL character)
	for e in entries:
		if e.lv != last:
			last = e.lv
			_para(_box, level_name(last), Color(0.6, 0.9, 1.0), 17)
		var col := Color(1.0, 0.85, 0.6) if e.who == "npc" else (Color(0.6, 0.95, 1.0) if e.who.begins_with("computer") else Color(0.88, 0.86, 0.82))
		_para(_box, ("« %s »" % e.text) if e.who == "npc" else e.text, col, 15)
	var back := Button.new()
	back.name = "Back"
	back.text = AgeText.t("journal_back")
	back.custom_minimum_size = Vector2(240, 40)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(close)
	_box.add_child(back)
	back.grab_focus.call_deferred()


func _refresh_hints() -> void:
	for c in _hint_box.get_children():
		c.queue_free()
	if not hints_enabled():
		return
	_para(_hint_box, AgeText.t("journal_hints_note"), Color(0.6, 0.62, 0.66), 14)
	var shown := hints(state, level)
	for t in shown:
		_para(_hint_box, "• " + t, Color(1.0, 0.75, 0.55), 16)
	var n := hint_count(state, level)
	if n == 0:
		_para(_hint_box, AgeText.t("journal_no_hints"), Color(0.6, 0.62, 0.66), 15)
	elif shown.size() < n:
		var b := Button.new()
		b.name = "NextHint"
		b.text = AgeText.t("journal_hint_next") % [shown.size() + 1, n]
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(func(): reveal_hint(state, level); _refresh_hints())
		_hint_box.add_child(b)


func close() -> void:
	if not from_menu and is_inside_tree():
		get_tree().paused = false
		Display.mouse(_mouse_before)
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_mouse") or (event.is_action_pressed("journal") and not from_menu):
		close()
		get_viewport().set_input_as_handled()
