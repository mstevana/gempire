class_name AgeYesNo
extends Control
## The scripts' yes / no question (op 0x26 IF_YESNO, README "AGE yes / no question"). The original
## (1631:2861..297B): the question is the MSG shown just before (its text carries the key hint, "Yes/No", "Y/N",
## "(Yes/No)", "O/N" ...); the VM then blocks in a loop with the world frozen (no tick, no redraw): it waits until
## the mouse buttons and the movement keys are up (0BC7:00C4 / [0x235A], [0x356C] [0x3573] [0x3569] [0x3585]
## [0x3578]), reads a key (21A9:0EC7) and maps it, the same in every language: Enter (0x1C0D) -> 'y', Esc (0x011B)
## -> 'n'; Y y J j O o S s = yes, N n = no; any other key is read again. No mouse answer, no timeout, no default.
## Then it waits for the buttons / movement keys to be up again and clears the mouse state ([0x2354], [0x235A]).
## The script goes on with the next instruction when the answer equals the operand, else skips it.
## Presentation: classic (F2) = nothing but the question on the message line, keys only (the original; the pad's
## A / B also answer, remake allowance so a pad player is not stuck); modern / remade = a panel over the view with
## the question (the hint suffix removed), Yes / No buttons (mouse), and the keys in the current language.

signal answered(yes: bool)

const YES_KEYS := [KEY_Y, KEY_J, KEY_O, KEY_S, KEY_ENTER, KEY_KP_ENTER]
const NO_KEYS := [KEY_N, KEY_ESCAPE]
## The hint's "yes" letter per language (the original accepts all of them in every language).
const YES_LETTER := {"en": "Y", "fr": "O", "de": "J", "it": "S", "es": "S"}
## The key hint the scripts' texts end with ("Yes/No", "(Yes/No)", "Yes/No!", "Yes or No", "Y/N", "O/N", ...).
const HINT_RE := "(?i)[\\s,]*\\(?\\s*\\b(yes|y|oui|o|ja|j|si|sì|sí|s)\\s*(/|\\bor\\b|\\bou\\b|\\boder\\b|\\bo\\b)\\s*(no|n|non|nein)\\s*[!.]?\\s*\\)?\\s*[!.]?\\s*$"

var open := false
var classic := false
var question := ""
var _panel: PanelContainer
var _label: Label
var _hint: Label
var yes_button: Button
var no_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.02, 0.03, 0.88)
	sb.border_color = Color(1.0, 0.72, 0.35, 0.6)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	_panel.add_child(col)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size.x = 520
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	col.add_child(_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	col.add_child(row)
	for yes in [true, false]:
		var b := Button.new()
		b.name = "Yes" if yes else "No"
		b.custom_minimum_size = Vector2(140, 40)
		b.focus_mode = Control.FOCUS_NONE   # Enter is always "yes" (the original), never "the focused button"
		b.pressed.connect(answer.bind(yes))
		row.add_child(b)
		if yes:
			yes_button = b
		else:
			no_button = b
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.modulate = Color(1, 1, 1, 0.7)
	col.add_child(_hint)
	add_child(_panel)
	visible = false


## Opens the question; `text` = the message line's text (the MSG before the op).
func ask(text: String, p_classic: bool) -> void:
	question = text
	open = true
	var lang := I18n.language()
	_label.text = strip_hint(text).replace("\\", "\n")
	yes_button.text = AgeText.t("yesno_yes")
	no_button.text = AgeText.t("yesno_no")
	_hint.text = AgeText.t("yesno_hint") % [YES_LETTER.get(lang, "Y")]
	set_classic(p_classic)


func set_classic(on: bool) -> void:
	classic = on
	visible = open and not classic
	if visible:
		# the viewport rect, not the anchors: a Control under a CanvasLayer can be left at size 0 by them
		position = Vector2.ZERO
		size = get_viewport_rect().size


## Answers the open question (a key, a pad button, a click on a button, or a test).
func answer(yes: bool) -> void:
	if not open:
		return
	open = false
	visible = false
	answered.emit(yes)


## The answer an input event gives: 1 = yes, 0 = no, -1 = none (key presses and pad A / B; the mouse answers
## through the buttons). Keys by their layout meaning (the original reads the ASCII character).
static func answer_of(event: InputEvent) -> int:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in YES_KEYS:
			return 1
		if event.keycode in NO_KEYS:
			return 0
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_A:
			return 1
		if event.button_index == JOY_BUTTON_B:
			return 0
	if event.is_pressed() and not event.is_echo() and not (event is InputEventMouse):
		if event.is_action_pressed("answer_yes"):
			return 1   # a rebound answer key / button
		if event.is_action_pressed("answer_no"):
			return 0
	return -1


## The question without the key hint at its end ("«Have you got a pass?» Yes/No" -> "«Have you got a pass?»")
## and without the original font's frame marks (═ ╬, drawn as glyphs on the message line).
static func strip_hint(text: String) -> String:
	var s := text.replace("═", "").replace("╬", "").strip_edges()
	var close := ""
	if s.ends_with("»"):   # the hint inside a Being's quotes: «Want to leave? Yes/No!»
		close = "»"
		s = s.left(-1)
	var t := RegEx.create_from_string(HINT_RE).sub(s, "").strip_edges()
	return (t if t != "" else s) + close
