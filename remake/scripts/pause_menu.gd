class_name PauseMenu
extends CanvasLayer
## Esc menu: resume, save/load (8 slots like the original, 0C0D:1E8B, plus the F5/F9 quick slot), language (Français = data B, Deutsch = data E, English = data B
## with the res://data/lang/en overlays), new game, quit. Pauses the game while open.

signal new_game_requested
signal save_requested(slot: int)
signal load_requested(slot: int)

const SLOTS := 8  # the original's SAVE.CMP slots
## Set by the game: false greys out Save (the original greys it while dead).
var can_save: Callable = func() -> bool: return true
var _main_box: VBoxContainer
var _slot_box: VBoxContainer
var _ended := false  # opened after the ending or on death: no Resume / Save
var _confirm_box: VBoxContainer  # yes/no question over the menu (remake QoL: overwrite, new game, quit, load)
var _confirm_text: Label
var _confirm_yes: Callable
var _confirm_back: Control  # the panel the question replaced (shown again on No)

var _lang: OptionButton
var _note: Label
var _buttons := {}  # ui key -> Button
var _lang_label: Label
var _objective: Label


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.06, 0.8)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	_main_box = box
	_slot_box = VBoxContainer.new()
	_slot_box.set_anchors_preset(Control.PRESET_CENTER)
	_slot_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_slot_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_slot_box.add_theme_constant_override("separation", 8)
	_slot_box.visible = false
	add_child(_slot_box)
	_build_confirm()

	var title := Label.new()
	title.text = "GALACTIC EMPIRE" if Game.id == "ge" else Game.def.title.to_upper()  # per game (AGE: its title)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	box.add_child(title)
	# remake (IDEAS.md D1): the current objective under the title, from the story state (Journal.objective)
	_objective = Label.new()
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective.custom_minimum_size.x = 520
	_objective.add_theme_font_size_override("font_size", 16)
	_objective.add_theme_color_override("font_color", Color(0.75, 0.95, 1.0))
	box.add_child(_objective)

	# close first: load / new game reload the scene, which frees this menu
	# (remake QoL) "Load last autosave" comes first on the death / ending menu; New game and Quit ask first
	# while in play (not while dead: nothing would be lost)
	for b in [["menu_autosave", _load_autosave], ["menu_resume", close], ["menu_save", func(): _show_slots(true)],
			["menu_load", func(): _show_slots(false)],
			["menu_options", _open_options], ["menu_keys", _open_keys], ["menu_log", _open_log], ["menu_journal", _open_journal], ["menu_debug", _open_debug],
			["menu_new_game", func(): _ask(I18n.ui("confirm_new_game"), func(): close(); new_game_requested.emit())],
			["menu_switch_game", func(): _ask(I18n.ui("confirm_switch_game"), func(): close(); Game.to_selector())],
			["menu_quit", func(): _ask(I18n.ui("confirm_quit"), func(): Music.quit())]]:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(320, 48)
		btn.pressed.connect(b[1])
		box.add_child(btn)
		_buttons[b[0]] = btn
	_buttons["menu_switch_game"].visible = Game.games().size() > 1  # back to the game selector (scenes/game_select.tscn)

	var row := HBoxContainer.new()
	_lang_label = Label.new()
	row.add_child(_lang_label)
	_lang = OptionButton.new()
	for code in I18n.langs():
		_lang.add_item(I18n.LANG_NAMES[code])
	_lang.selected = maxi(0, I18n.langs().find(GameState.language))
	_lang.item_selected.connect(_on_lang)
	row.add_child(_lang)
	box.add_child(row)
	_note = Label.new()
	_note.add_theme_font_size_override("font_size", 14)
	_note.add_theme_color_override("font_color", Color(0.65, 0.7, 0.8))
	box.add_child(_note)
	_relabel()
	visible = false


func _relabel() -> void:
	for k in _buttons:
		_buttons[k].text = I18n.ui(k)
	_buttons["menu_autosave"].text = autosave_label(SaveGame.latest_autosave())
	_lang_label.text = I18n.ui("menu_language")


func _open_keys() -> void:
	add_child(KeysScreen.new())  # drawn above the menu (layer 21); Back / Esc returns here


## Message history and conversation transcripts (remake, MessageLog); Back / Esc returns here.
func _open_log() -> void:
	add_child(MessageLog.new())


## Objective, clues, story screens and optional hints (remake, Journal); Back / Esc returns here.
func _open_journal() -> void:
	if Game.id != "ge" and get_parent() and get_parent().has_method("open_journal"):
		get_parent().open_journal(true)  # another game's journal (AGE: AgeShell -> AgeJournal), added to this menu
		return
	var j := Journal.new()
	j.host = get_parent()
	j.from_menu = true
	add_child(j)


## "Objective: ..." for the menu line ("" once the game has ended).
func objective_line() -> String:
	if get_parent() and get_parent().has_method("objective_line"):
		return get_parent().objective_line()  # another game's host (AGE: AgeShell) gives its own (or none)
	var st := Journal.stage(get_parent())
	return "" if st == "done" else I18n.ui("menu_objective") % Journal.objective(get_parent())


func _open_options() -> void:
	var om := OptionsMenu.new()
	add_child(om)  # drawn above the menu (layer 21); Back / Esc returns here


## Slot picker: 8 slots (and the quick slot when loading); Save writes any slot, Load needs a saved one.
func _show_slots(saving: bool) -> void:
	for c in _slot_box.get_children():
		c.queue_free()
	var title := Label.new()
	title.text = I18n.ui("menu_save_title" if saving else "menu_load_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	_slot_box.add_child(title)
	var slots := range(1, SLOTS + 1)
	if not saving:
		slots.push_front(SaveGame.QUICK_SLOT)
		slots.append_array(SaveGame.autosaves())  # read-only: listed for loading only, newest first
	for slot in slots:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(460, 40)
		btn.text = slot_label(slot)
		btn.disabled = not saving and not SaveGame.exists(slot)
		var act := func():
			close()
			if saving:
				save_requested.emit(slot)
			else:
				load_requested.emit(slot)
		# (remake QoL) overwriting a used slot, or loading while in play, asks first
		var question := ""
		if saving and SaveGame.exists(slot):
			question = I18n.ui("confirm_overwrite") % slot_label(slot)
		elif not saving:
			question = I18n.ui("confirm_load") % slot_label(slot)
		btn.pressed.connect(func(): _ask(question, act))
		_slot_box.add_child(btn)
	var back := Button.new()
	back.custom_minimum_size = Vector2(460, 40)
	back.text = I18n.ui("menu_back")
	back.pressed.connect(_hide_slots)
	_slot_box.add_child(back)
	_main_box.visible = false
	_slot_box.visible = true


func _hide_slots() -> void:
	_slot_box.visible = false
	_main_box.visible = true


## "3   Planet 2   2026-09-29 14:05" / "3   (empty)"; slot 0 is the quick slot.
static func slot_label(slot: int) -> String:
	var name := I18n.ui("menu_slot_quick") if slot == SaveGame.QUICK_SLOT else \
		I18n.ui("menu_slot_auto") if SaveGame.is_auto(slot) else str(slot)
	var meta := SaveGame.meta(slot)
	if meta.is_empty():
		return "%s   %s" % [name, I18n.ui("menu_slot_empty")]
	return "%s   %s   %s" % [name, level_text(slot, meta), String(meta.time).replace("T", " ").left(16)]


## "Planet 2" (GE), or the game's own level label (a payload's static label_of(save), e.g. AGE "M1_00 Shade...").
static func level_text(slot: int, meta: Dictionary) -> String:
	var pl: Script = SaveGame.payload()
	if pl and pl.get_script_method_list().any(func(m): return m.name == "label_of"):
		return pl.label_of(SaveGame.read(slot))
	return I18n.ui("menu_slot_planet") % int(meta.planet)


## Set by the game once C+A+I unlocked the debug menu (DebugTools).
var debug: DebugTools


## The original's five cheats (12CE:1B99), shown in the slot panel's place.
func _open_debug() -> void:
	for c in _slot_box.get_children():
		c.queue_free()
	var title := Label.new()
	title.text = I18n.ui("menu_debug")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	_slot_box.add_child(title)
	for k in DebugTools.NAMES.size():
		var btn := CheckButton.new()
		btn.text = "%d. %s" % [k + 1, I18n.ui(DebugTools.NAMES[k])]
		btn.button_pressed = debug.state(k)
		btn.custom_minimum_size = Vector2(460, 40)
		btn.toggled.connect(func(_on): btn.set_pressed_no_signal(debug.toggle(k)))
		_slot_box.add_child(btn)
	var back := Button.new()
	back.text = I18n.ui("menu_back")
	back.custom_minimum_size = Vector2(460, 40)
	back.pressed.connect(_hide_slots)
	_slot_box.add_child(back)
	_main_box.visible = false
	_slot_box.visible = true


## `ended` (after the ending): only New game, Load, Options and Quit are offered, and Esc can't resume.
func open(ended := false) -> void:
	visible = true
	_ended = ended
	_confirm_box.visible = false
	var auto := SaveGame.latest_autosave()
	_buttons["menu_autosave"].visible = ended and auto >= 0
	_buttons["menu_autosave"].text = autosave_label(auto)
	_buttons["menu_resume"].visible = not ended
	_buttons["menu_save"].visible = not ended
	_note.text = ""
	_objective.text = objective_line()
	_objective.visible = _objective.text != ""
	_hide_slots()
	_buttons["menu_debug"].visible = debug != null and debug.unlocked
	_buttons["menu_journal"].visible = Game.id == "ge" or (get_parent() != null and get_parent().has_method("open_journal"))
	_buttons["menu_save"].disabled = not can_save.call()
	get_tree().paused = true
	Display.mouse(Input.MOUSE_MODE_VISIBLE)


func close() -> void:
	visible = false
	if not is_inside_tree():
		return
	get_tree().paused = false
	Display.mouse(Input.MOUSE_MODE_CAPTURED)


func _on_lang(i: int) -> void:
	var before := GameState.version
	GameState.set_language(I18n.langs()[i])
	if Game.state() != GameState and Game.state().has_method("relocalize"):
		Game.state().relocalize()  # AGE: its own state's names and level strings
	_relabel()
	_objective.text = objective_line()
	# French <-> English share the data (B): names and dialogue switch at once. German is other data.
	_note.text = I18n.ui("menu_lang_note") if GameState.version != before else ""


func _unhandled_input(event: InputEvent) -> void:
	if visible and _confirm_box.visible:
		if event.is_action_pressed("toggle_mouse") or event.is_action_pressed("answer_no"):
			_answer(false)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("answer_yes"):
			_answer(true)
			get_viewport().set_input_as_handled()
		return
	if visible and event.is_action_pressed("toggle_mouse"):
		if _slot_box.visible:
			_hide_slots()
		elif not _ended:
			close()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ remake QoL: autosave, confirmations, focus

## "Load last autosave (Planet 2, 14:05)".
static func autosave_label(slot: int) -> String:
	var m := SaveGame.meta(slot) if slot >= 0 else {}
	if m.is_empty():
		return I18n.ui("menu_autosave") % "-"
	return I18n.ui("menu_autosave") % ("%s, %s" % [level_text(slot, m),
		String(m.time).substr(11, 5)])


func _load_autosave() -> void:
	var slot := SaveGame.latest_autosave()
	if slot < 0:
		return
	close()
	load_requested.emit(slot)


func _build_confirm() -> void:
	_confirm_box = VBoxContainer.new()
	_confirm_box.set_anchors_preset(Control.PRESET_CENTER)
	_confirm_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_confirm_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_confirm_box.add_theme_constant_override("separation", 16)
	_confirm_box.visible = false
	add_child(_confirm_box)
	_confirm_text = Label.new()
	_confirm_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_text.custom_minimum_size.x = 560
	_confirm_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_text.add_theme_font_size_override("font_size", 24)
	_confirm_text.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	_confirm_box.add_child(_confirm_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	for yes in [true, false]:
		var b := Button.new()
		b.name = "Yes" if yes else "No"
		b.custom_minimum_size = Vector2(180, 44)
		b.pressed.connect(_answer.bind(yes))
		row.add_child(b)
	row.name = "Answers"
	_confirm_box.add_child(row)


## Runs `on_yes` at once while dead or after the ending (or with no question), else shows `question`
## (already translated) with Yes / No; No (or Esc) goes back to the panel it replaced.
func _ask(question: String, on_yes: Callable) -> void:
	if _ended or question == "":
		on_yes.call()
		return
	_confirm_yes = on_yes
	_confirm_text.text = question
	var yes: Button = _confirm_box.get_node("Answers/Yes")
	var no: Button = _confirm_box.get_node("Answers/No")
	yes.text = I18n.ui("yes")
	no.text = I18n.ui("no")
	_confirm_back = _slot_box if _slot_box.visible else _main_box
	_main_box.visible = false
	_slot_box.visible = false
	_confirm_box.visible = true
	_focus_no.call_deferred()


## The safe answer has the focus (Enter / gamepad A), if the question is still up by then.
func _focus_no() -> void:
	var no: Button = _confirm_box.get_node("Answers/No")
	if _confirm_box.visible and no.is_visible_in_tree():
		no.grab_focus()


func is_confirming() -> bool:
	return _confirm_box.visible


func _answer(yes: bool) -> void:
	if not _confirm_box.visible:
		return
	_confirm_box.visible = false
	(_confirm_back if _confirm_back else _main_box).visible = true
	if yes and _confirm_yes.is_valid():
		_confirm_yes.call()


## Options toggle "Pause when the window loses focus" (default on), saved in user://settings.cfg [game].
static var _focus_pause := -1


static func pause_on_focus_loss() -> bool:
	if _focus_pause < 0:
		var cfg := ConfigFile.new()
		cfg.load(GameState.SETTINGS)
		_focus_pause = 1 if cfg.get_value("game", "pause_on_focus_loss", true) else 0
	return _focus_pause == 1


static func set_pause_on_focus_loss(on: bool) -> void:
	_focus_pause = 1 if on else 0
	var cfg := ConfigFile.new()
	cfg.load(GameState.SETTINGS)
	cfg.set_value("game", "pause_on_focus_loss", on)
	cfg.save(GameState.SETTINGS)
