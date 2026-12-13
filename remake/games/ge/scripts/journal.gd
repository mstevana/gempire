class_name Journal
extends CanvasLayer
## Remake addition (IDEAS.md D1/D2/D3): the current objective, a journal of clues and the story screens
## read, and optional tiered hints (off by default).
##
## - Objective: derived from state the game already has (planet, GameState.planet4_visits, owning the
##   press badge (tool kind 9), the exit badge (kind 10), the Psycho (kind 3), the Malkout being in the
##   world). The texts are the remake's own words (ui keys "obj_<stage>"), kept vague.
## - Clues: NPC lines of the clue and lore scenes (dialogue scenes 2.5 clue, 3 war, 4 empire, 14 faction,
##   15 Malkout; reveng ge/docs/dialogue_system.md §7) and script messages (MSG), each once, by planet and speaker.
## - Story: the story screens read (intro crawl, INTER briefings), re-readable here.
## - Hints: 1-3 levels per objective (ui keys "hint_<group>_<n>"), revealed one at a time; the whole section
##   is hidden unless "Show hints" is on (user://ge/settings.cfg [assist] hints, default off).
## The data is static (it survives planet changes, which reload the scene) and is saved with the game
## (SaveGame "journal"); a new game clears it.
## The panel (Journal.new()) pauses the game while open when opened from the game (J); opened from the
## Esc menu it returns there.

signal closed

const MALKOUT_OBJ := 173  # planet 4: A(-173, 3) with the Psycho is the ending (game_rules.md §2)
const CLUE_SCENES := [3, 4, 14, 15]  # every NPC line of these scenes; scene 2 only its clue step 5
const MAX_ENTRIES := 300
const STORY_STEMS := ["PRESENT", "INTER1", "INTER4", "INTER2"]
## Hint group per objective stage, and how many levels each group has (ui keys hint_<group>_1..n).
const HINT_GROUP := {"p1_customs": "p1", "p1_badge": "p1", "p1_teleport": "tele", "p4a_badge": "p4a",
	"p4a_teleport": "tele", "p2_psycho": "p2_psycho", "p2_badge": "p2_badge", "p2_teleport": "tele",
	"p4b_find": "p4b_find", "p4b_use": "p4b_use"}
const HINT_LEVELS := {"p1": 3, "tele": 2, "p4a": 3, "p2_psycho": 3, "p2_badge": 3, "p4b_find": 3, "p4b_use": 2}

## [{"p": planet, "who": speaker ("" for a message), "text": String}]
static var entries: Array = []
## Story screen stems read, in order ("PRESENT", "INTER1", ...).
static var stories: Array = []
## hint group -> levels revealed
static var hints_seen := {}
static var _hints_on := -1


static func reset() -> void:
	entries = []
	stories = []
	hints_seen = {}


static func to_dict() -> Dictionary:
	return {"entries": entries.duplicate(true), "stories": stories.duplicate(), "hints": hints_seen.duplicate()}


static func from_dict(d: Dictionary) -> void:
	reset()
	for e in d.get("entries", []):
		if e is Dictionary:
			entries.append({"p": int(e.get("p", 0)), "who": String(e.get("who", "")), "text": String(e.get("text", ""))})
	for s in d.get("stories", []):
		stories.append(String(s))
	var h = d.get("hints", {})
	if h is Dictionary:
		for k in h:
			hints_seen[String(k)] = int(h[k])


## A clue line or a script message, recorded once (same planet and text).
static func add(planet: int, who: String, text: String) -> void:
	text = text.strip_edges()
	if text == "":
		return
	for e in entries:
		if e.text == text and int(e.p) == planet:
			return
	entries.append({"p": planet, "who": who, "text": text})
	if entries.size() > MAX_ENTRIES:
		entries.pop_front()


## An NPC line: kept when it belongs to a clue or lore scene.
static func is_clue(scene: int, step: int) -> bool:
	return scene in CLUE_SCENES or (scene == 2 and step == 5)


static func add_story(stem: String) -> void:
	if stem not in stories:
		stories.append(stem)


# ------------------------------------------------------------------ objective

static func _owns(kind: int) -> bool:
	for it in GameState.player_items():
		if int(it.holder) == 0 and int(it.kind) == kind:
			return true
	return false


## Objective stage from the story state; `host` = main.gd (optional: the Malkout test and the ending).
static func stage(host = null) -> String:
	if host != null and host.get("_ending"):
		return "done"
	match GameState.planet:
		1:
			return "p1_teleport" if _owns(10) else ("p1_badge" if _owns(9) else "p1_customs")
		2:
			return "p2_psycho" if not _owns(3) else ("p2_teleport" if _owns(10) else "p2_badge")
		4:
			if GameState.planet4_visits >= 2:
				var mk = null
				if host != null and host.get("loader") != null and MALKOUT_OBJ < host.loader.objects.size():
					mk = host.loader.objects[MALKOUT_OBJ]
				return "p4b_use" if mk != null and not mk.in_store and not mk.hidden else "p4b_find"
			return "p4a_teleport" if _owns(10) else "p4a_badge"
	return "done"


static func objective(host = null) -> String:
	return I18n.ui("obj_" + stage(host))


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


## The hints revealed so far for the current stage (texts), and how many exist.
static func hints(host = null) -> Array:
	var g: String = HINT_GROUP.get(stage(host), "")
	if g == "":
		return []
	var out := []
	for n in mini(int(hints_seen.get(g, 0)), int(HINT_LEVELS[g])):
		out.append(I18n.ui("hint_%s_%d" % [g, n + 1]))
	return out


static func hint_count(host = null) -> int:
	return int(HINT_LEVELS.get(HINT_GROUP.get(stage(host), ""), 0))


## Reveals the next hint level of the current stage; returns false when all are shown.
static func reveal_hint(host = null) -> bool:
	var g: String = HINT_GROUP.get(stage(host), "")
	if g == "" or int(hints_seen.get(g, 0)) >= int(HINT_LEVELS[g]):
		return false
	hints_seen[g] = int(hints_seen.get(g, 0)) + 1
	return true


static func planet_name(p: int) -> String:
	return I18n.ui("planet_name_%d" % p)


# ------------------------------------------------------------------ panel

var host: Node  # main.gd
var from_menu := false
var _mouse_before := Input.MOUSE_MODE_CAPTURED
var _box: VBoxContainer
var _story_text: Label
var _hint_box: VBoxContainer


func _ready() -> void:
	layer = 21
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.06, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 140; scroll.offset_right = -140; scroll.offset_top = 30; scroll.offset_bottom = -30
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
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
	l.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	_box.add_child(l)
	return l


func _para(parent: Control, text: String, color := Color(0.85, 0.88, 0.95), size := 16) -> Label:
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
	_heading(I18n.ui("journal_title"), 30)
	_heading(I18n.ui("journal_objective"))
	_para(_box, objective(host), Color(0.75, 0.95, 1.0), 19).name = "Objective"
	# hints: off by default (spoilers)
	var hint_toggle := CheckButton.new()
	hint_toggle.name = "HintToggle"
	hint_toggle.text = I18n.ui("journal_hints")
	hint_toggle.button_pressed = hints_enabled()
	hint_toggle.toggled.connect(func(on): set_hints_enabled(on); _refresh_hints())
	_box.add_child(hint_toggle)
	_hint_box = VBoxContainer.new()
	_box.add_child(_hint_box)
	_refresh_hints()
	_heading(I18n.ui("journal_clues"))
	if entries.is_empty():
		_para(_box, I18n.ui("journal_no_clues"), Color(0.6, 0.65, 0.75))
	var last_p := -1
	for e in entries:
		if int(e.p) != last_p:
			last_p = int(e.p)
			var h := _para(_box, planet_name(last_p), Color(0.6, 0.9, 1.0), 17)
			h.add_theme_constant_override("line_spacing", 0)
		var who: String = e.who
		_para(_box, ("%s: %s" % [who, e.text] if who != "" else e.text).replace("\n", " "), Color(0.85, 0.88, 0.95), 15)
	_heading(I18n.ui("journal_story"))
	var row := HFlowContainer.new()
	_box.add_child(row)
	for s in stories:
		var b := Button.new()
		b.text = I18n.ui("journal_story_" + s)
		b.pressed.connect(func(): _show_story(s))
		row.add_child(b)
	if stories.is_empty():
		_para(_box, I18n.ui("journal_no_clues"), Color(0.6, 0.65, 0.75))
	_story_text = _para(_box, "", Color(0.95, 0.85, 0.6), 16)
	var back := Button.new()
	back.name = "Back"
	back.text = I18n.ui("menu_back")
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
	_para(_hint_box, I18n.ui("journal_hints_note"), Color(0.6, 0.65, 0.75), 14)
	var shown := hints(host)
	for t in shown:
		_para(_hint_box, "• " + t, Color(1.0, 0.75, 0.55), 16)
	var n := hint_count(host)
	if n == 0:
		_para(_hint_box, I18n.ui("journal_no_hints"), Color(0.6, 0.65, 0.75), 15)
	elif shown.size() < n:
		var b := Button.new()
		b.name = "NextHint"
		b.text = I18n.ui("journal_hint_next") % [shown.size() + 1, n]
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(func(): reveal_hint(host); _refresh_hints())
		_hint_box.add_child(b)


func _show_story(stem: String) -> void:
	var path := I18n.story_path(stem)
	_story_text.text = FileAccess.get_file_as_string(path).replace("\r", "").strip_edges() \
		if FileAccess.file_exists(path) else ""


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
