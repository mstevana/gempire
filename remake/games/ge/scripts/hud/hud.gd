class_name Hud
extends CanvasLayer
## Modern HUD: survival meters (original units), compass, hands, message line, yes/no prompt,
## inventory overlay and full-screen story text.

signal yes_no_answered(yes: bool)
signal text_screen_closed

var _cross: Label   # the modern HUD crosshair, on the aim axis
var player: Player
var _bars := {}
var _bar_labels := {}
## Remake additions on the modern meters: "value/max" labels, and which bars pulse as an early warning
## (HUD only: the message line and its DRING beep are untouched).
var _bar_numbers := {}
var warnings := {}
var _warn_t := 0.0
## Fatigue, drawn inside the life bar as the original does (20C2:10FC).
var _fatigue_bar: ProgressBar
var _compass: Label
var _message: Label
var _hands: Label
var _prompt: PanelContainer
var _prompt_label: Label
var _inventory: Label
var _text_screen: ColorRect
var _text_label: Label
var _text_bg: TextureRect  # optional picture behind the story text (FINAL over DIA2.CMP)
var _message_time := 0.0
var radar := Radar.new()
## Remake addition: arcs pointing at the source of damage (all cockpit modes).
var damage_dir := DamageIndicator.new()
## The player body's FX bits as screen overlays (dots, web, border flash).
var status_fx := StatusOverlay.new()
## Teleport-band fade-in on arriving on a planet.
var arrival := ArrivalFx.new()
## Tool subtype 6's 12 growing boxes while its field is on (main sets `field.active`).
var field := FieldFx.new()
## Remake addition: name of the thing under the crosshair, just below it (all cockpit modes).
var _target_label: Label
## Cockpit hook (scripts/cockpit/): F2 cycles modern HUD / classic frame / remade cockpit. The modern-only
## widgets (meters, compass, message, hands, crosshair, radar) live under _modern, hidden in cockpit modes,
## where the cockpit draws them into its own screens.
var cockpit: Cockpit
var _modern: Control

const BARS := [
	["shield", "SHIELD", Color(0.6, 0.7, 0.9)],
	["temperature", "TEMP", Color(1, 0.5, 0.25)],
	["oxygen", "OXYGEN", Color(0.4, 0.8, 1)],
	["life", "LIFE", Color(0.45, 0.9, 0.45)],
	["charge", "CHARGE", Color(1, 0.9, 0.3)],
]


func _ready() -> void:
	cockpit = Cockpit.new()  # cockpit hook: first child, drawn under everything else
	cockpit.hud = self
	add_child(cockpit)
	_modern = Control.new()
	_modern.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modern.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_modern)
	status_fx.hud = self
	add_child(status_fx)
	arrival.hud = self
	arrival.visible = false
	add_child(arrival)
	field.hud = self
	add_child(field)
	damage_dir.hud = self
	add_child(damage_dir)
	_target_label = Label.new()
	_target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_label.add_theme_font_size_override("font_size", 17)
	_target_label.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
	_target_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_target_label.add_theme_constant_override("outline_size", 5)
	_target_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_target_label)

	var box := VBoxContainer.new()
	box.position = Vector2(24, 24)
	box.add_theme_constant_override("separation", 6)
	_modern.add_child(box)
	for b in BARS:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = I18n.ui("meter_" + b[0])
		_bar_labels[b[0]] = l
		l.custom_minimum_size.x = 90
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(180, 14)
		bar.show_percentage = false
		bar.self_modulate = b[2]  # self: the fatigue strip inside the life bar keeps its own colour
		bar.max_value = SurvivalStats.MAX[SurvivalStats.NAMES.find(b[0])]
		row.add_child(l)
		row.add_child(bar)
		# remake addition (Display.meter_numbers / early_warnings): value / max and a warning mark
		var num := Label.new()
		num.add_theme_font_size_override("font_size", 14)
		num.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
		num.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		num.add_theme_constant_override("outline_size", 4)
		row.add_child(num)
		_bar_numbers[b[0]] = num
		if b[0] == "temperature":  # the comfort band 5..15: outside it costs 1 life every 3 ticks
			var band := Control.new()
			band.set_anchors_preset(Control.PRESET_FULL_RECT)
			band.mouse_filter = Control.MOUSE_FILTER_IGNORE
			band.draw.connect(_draw_temp_band.bind(band))
			bar.add_child(band)
		box.add_child(row)
		_bars[b[0]] = bar
		if b[0] == "life":
			_fatigue_bar = ProgressBar.new()
			_fatigue_bar.show_percentage = false
			_fatigue_bar.max_value = bar.max_value
			_fatigue_bar.modulate = Color(1.0, 0.55, 0.2, 0.9)
			_fatigue_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_fatigue_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			_fatigue_bar.offset_top = -4
			bar.add_child(_fatigue_bar)

	_compass = _centered_label(Control.PRESET_CENTER_TOP, 16)
	_message = _centered_label(Control.PRESET_CENTER_BOTTOM, -120)
	_message.add_theme_font_size_override("font_size", 22)
	_hands = _centered_label(Control.PRESET_CENTER_BOTTOM, -60)
	_hands.add_theme_color_override("font_color", Color(0.75, 0.8, 0.9))

	_cross = Label.new()
	_cross.text = "+"
	_modern.add_child(_cross)

	radar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	radar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	radar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	radar.position = -Radar.PANEL - Vector2(24, 24)
	_modern.add_child(radar)

	_inventory = Label.new()
	_inventory.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_inventory.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_inventory.position = Vector2(-24, 24)
	_inventory.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_inventory.visible = false
	add_child(_inventory)

	_prompt = PanelContainer.new()
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.grow_vertical = Control.GROW_DIRECTION_BOTH
	var pv := VBoxContainer.new()
	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 24)
	pv.add_child(_prompt_label)
	var hint := Label.new()
	hint.text = I18n.ui("yes_no_hint")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(hint)
	_prompt.add_child(pv)
	_prompt.visible = false
	add_child(_prompt)

	_text_screen = ColorRect.new()
	_text_screen.color = Color(0.01, 0.01, 0.03, 0.96)
	_text_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text_screen.visible = false
	_text_bg = TextureRect.new()
	_text_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_text_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_text_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_text_bg.visible = false
	_text_screen.add_child(_text_bg)
	_text_label = Label.new()
	_text_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text_label.add_theme_font_size_override("font_size", 26)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_screen.add_child(_text_label)
	add_child(_text_screen)


func _centered_label(preset: int, y: float) -> Label:
	var l := Label.new()
	l.set_anchors_preset(preset)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.position.y = y
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modern.add_child(l)
	return l


## Cockpit hook: the modern widgets hide in the cockpit modes; the inventory list moves into the windscreen.
func apply_cockpit_layout(cockpit_on: bool, view: Rect2) -> void:
	_modern.visible = not cockpit_on
	var vp := get_viewport().get_visible_rect().size
	# anchored top-right, growing left: place its right edge via the offsets
	var right := view.end.x - vp.x - 24.0 if cockpit_on else -24.0
	_inventory.offset_left = right
	_inventory.offset_right = right
	_inventory.offset_top = view.position.y + 16.0 if cockpit_on else 24.0


## Cockpit hook: the message line's current text ("" when it has timed out).
func current_message() -> String:
	return _message.text


## Message line (12CE:2251): every message lasts 30 ticks (2.1 s) whatever the caller asks (`_seconds` is
## kept for the callers); a repeat while it shows only refreshes the timer; a new one beeps (`new_message`,
## main plays sound 2 DRING, 12CE:23B4..23DE) unless `beep_skipped`. While dead (`dead_message`, msg 53
## whenever life is 0, 12CE:2259) every message is replaced by it, and it times out like any other one: the
## death loop shows it again, with a new beep, each time the line is free (1B7D:0399..03AE). A held text
## (the ending) replaces every message too and never times out.
const MESSAGE_TIME := 30 * 0.07
signal new_message(text: String)
var held_message := ""
var dead_message := ""
## The copy of the last message ([0x2BDE], 12CE:22DD strcpy): bytes past its NUL keep the older text.
var _line_buf := PackedByteArray()
## The last new message skipped the beep: 'P' at offset 0, ' W' at offsets 6..7 of the buffer
## (12CE:2376..2389). No message of any planet or version (A..E), nor any engine text, has that shape (it
## looks meant for something like "Please Wait"), so it only fires if a short message starting with 'P'
## lands on bytes left over from an older one; none can in the shipped data. Kept for faithfulness.
var beep_skipped := false


func show_message(text: String, _seconds := 0.0) -> void:
	if held_message != "":
		text = held_message
	elif dead_message != "":
		text = dead_message
	if text == "":
		return
	if text == _message.text and _message_time > 0.0:
		_message_time = MESSAGE_TIME  # a repeat only refreshes the timer, no redraw, no beep (12CE:22BD)
		return
	_message.text = text
	_message_time = MESSAGE_TIME
	beep_skipped = _copy_to_line(text)
	new_message.emit(text)
	MessageLog.add_message(text)  # remake: message history (the line itself keeps the original timing)


## strcpy into the line buffer, then the no-beep test (12CE:2376): [0]=='P' && [6]==' ' && [7]=='W'.
func _copy_to_line(text: String) -> bool:
	var b := text.to_utf8_buffer()
	b.append(0)
	if _line_buf.size() < b.size():
		_line_buf.resize(b.size())
	for i in b.size():
		_line_buf[i] = b[i]
	return _line_buf.size() >= 8 and _line_buf[0] == 0x50 and _line_buf[6] == 0x20 and _line_buf[7] == 0x57


## The line is free: the last message has timed out ([0x5EC], 12CE:241F).
func line_free() -> bool:
	return _message_time <= 0.0


## Keeps `text` on the line until the scene ends (the ending; death uses `dead_message`).
func hold_message(text: String) -> void:
	held_message = text
	show_message(text)


func ask_yes_no(text: String) -> bool:
	_prompt_label.text = text if text != "" else "?"
	_prompt.visible = true
	MessageLog.add_prompt(_prompt_label.text)
	var yes: bool = await yes_no_answered
	_prompt.visible = false
	MessageLog.answer_prompt(yes)
	return yes


## Pages of story text (blank-line separated); any key/click advances. With `bg`, the text sits in the
## picture's middle panel (DIA2.CMP's dark screen spans about 21..80 % x 33..58 %; 320x200 pixels).
## `panel` = that text area as fractions of the picture, `color` = the text colour (alpha 0: default).
const DIA2_PANEL := Rect2(0.22, 0.34, 0.56, 0.23)


func show_text_screen(pages: PackedStringArray, bg: Texture2D = null, panel := DIA2_PANEL,
		color := Color(0, 0, 0, 0)) -> void:
	_text_screen.visible = true
	_text_bg.texture = bg
	_text_bg.visible = bg != null
	if color.a > 0.0:
		_text_label.add_theme_color_override("font_color", color)
	if bg:
		var vp := get_viewport().get_visible_rect().size
		var sc := minf(vp.x / bg.get_width(), vp.y / bg.get_height())
		var r := Rect2((vp - bg.get_size() * sc) / 2.0, bg.get_size() * sc)
		_text_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_text_label.position = r.position + r.size * panel.position
		_text_label.size = r.size * panel.size
	var box: Vector2 = _text_label.size  # before a long text grows the label
	for page in pages:
		if bg:  # fit the page's lines into the panel (size the font first, then set the text)
			var lines := page.count("
") + 1
			_text_label.add_theme_font_size_override("font_size", clampi(int(box.y / (lines * 1.55)), 10, 24))
			_text_label.size = box
		_text_label.text = page
		await text_screen_closed
	_text_screen.visible = false
	_text_bg.visible = false
	_text_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text_label.offset_left = 0
	_text_label.offset_top = 0
	_text_label.offset_right = 0
	_text_label.offset_bottom = 0
	_text_label.add_theme_font_size_override("font_size", 26)
	_text_label.remove_theme_color_override("font_color")


## A story / briefing text screen or the intro crawl is up.
func text_screen_open() -> bool:
	return _text_screen.visible


## Help overlay (F1; the original's Ctrl+H): every action with its current key.
var _help: PanelContainer


func toggle_help() -> void:
	if _help:
		_help.queue_free()
		_help = null
		return
	_help = PanelContainer.new()
	_help.set_anchors_preset(Control.PRESET_CENTER)
	_help.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_help.grow_vertical = Control.GROW_DIRECTION_BOTH
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	_help.add_child(box)
	var title := Label.new()
	title.text = I18n.ui("help_title")
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	box.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	box.add_child(grid)
	var rows := []
	for a in Controls.REBINDABLE:
		rows.append([OptionsMenu.label(a), Controls.key_label(a)])
	rows.append([I18n.ui("help_menu"), "Esc"])
	rows.append([I18n.ui("help_hud"), "F2"])
	for r in rows:
		var l := Label.new()
		l.text = r[0]
		l.add_theme_font_size_override("font_size", 15)
		grid.add_child(l)
		var k := Label.new()
		k.text = r[1]
		k.add_theme_font_size_override("font_size", 15)
		k.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0))
		grid.add_child(k)
	add_child(_help)


## `dim`: the interaction prompt's "out of reach" state (greyed).
func set_target_label(text: String, dim := false) -> void:
	if _target_label == null:
		return
	_target_label.text = text
	_target_label.modulate = Color(0.62, 0.62, 0.66, 0.85) if dim else Color.WHITE
	_target_label.visible = text != "" and ClassicFade.current == null  # a remake overlay: not over the classic fade
	if text != "":
		_target_label.reset_size()
		_target_label.position = cockpit.aim_point() + Vector2(-_target_label.size.x / 2.0, 22.0)


## Red screen flash when the player takes damage (the original flashed the screen too). `from` (original
## units) = where it came from, shown by the direction arcs; null for sourceless damage.
func flash_damage(from = null, amount := 0) -> void:
	if from is Vector3:
		damage_dir.add_hit(from, amount)
	var r := ColorRect.new()
	r.color = Color(0.8, 0.05, 0.02, 0.35)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	var t := create_tween()
	t.tween_property(r, "color:a", 0.0, 0.35)
	t.tween_callback(r.queue_free)


## Scrolling story crawl (intro). Any key/click skips.
func show_crawl(text: String, seconds_per_line := 1.1) -> void:
	var back := ColorRect.new()
	back.color = Color(0.0, 0.0, 0.02, 1.0)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.clip_contents = true
	add_child(back)
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.55))
	back.add_child(label)
	var vp := get_viewport().get_visible_rect().size
	label.size.x = vp.x
	label.position = Vector2(0, vp.y)
	var lines := text.count("\n") + 1
	var t := create_tween()
	t.tween_property(label, "position:y", -label.get_minimum_size().y - 40.0, lines * seconds_per_line)
	_text_screen.visible = true  # routes "any key" to text_screen_closed
	_text_label.text = ""
	_text_screen.color.a = 0.0
	var done := [false]
	t.finished.connect(func(): if not done[0]: text_screen_closed.emit())
	await text_screen_closed
	done[0] = true
	t.kill()
	back.queue_free()
	_text_screen.visible = false
	_text_screen.color.a = 0.96


## Remake addition: I opens the inventory panel (games/ge/scripts/hud/inventory_panel.gd; the world keeps running, as behind
## the original's inventory screen).
var inventory_panel: InventoryPanel


func toggle_inventory() -> void:
	if is_instance_valid(inventory_panel):
		inventory_panel.close()
		return
	inventory_panel = InventoryPanel.new()
	inventory_panel.host = get_parent()
	add_child(inventory_panel)


func inventory_open() -> bool:
	return is_instance_valid(inventory_panel) and not inventory_panel.is_queued_for_deletion()


func close_inventory() -> void:
	if inventory_open():
		inventory_panel.close()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("message_log") and not event.is_echo() and not get_tree().paused \
			and not _prompt.visible and not _text_screen.visible:
		open_message_log()
		get_viewport().set_input_as_handled()
	elif _prompt.visible and event.is_pressed() and not event.is_echo():
		if event.is_action_pressed("answer_yes"):
			yes_no_answered.emit(true)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("answer_no") or (event is InputEventKey and event.keycode == KEY_ESCAPE):
			yes_no_answered.emit(false)
			get_viewport().set_input_as_handled()
	elif _text_screen.visible and event.is_pressed() and not event.is_echo():
		text_screen_closed.emit()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _cross and cockpit:  # on the aim axis (Cockpit.aim_point: the original's sight direction)
		_cross.reset_size()
		_cross.position = (cockpit.aim_point() - _cross.size / 2.0).round()
	if player:
		var s := player.stats
		for k in _bars:
			_bars[k].value = s.get(k)
			_bar_labels[k].text = I18n.ui("meter_" + k)  # follows a language switch
		_update_meter_help(s, delta)
		_fatigue_bar.value = s.fatigue
		var deg := fposmod(-rad_to_deg(player.rotation.y), 360.0)
		var dirs := I18n.ui("compass").split(",")
		_compass.text = "%s  %03d°" % [dirs[int(round(deg / 45.0)) % 8], int(deg)]
		_hands.text = I18n.ui("hands") % [
			_hand_name("tool"), _hand_name("weapon"), _hand_name("armour"),
			I18n.ui("armour_on") if s.armour_active else "", _hand_name("radar")]
		if _inventory.visible:
			var lines := [I18n.ui("inventory_title")]
			for it in GameState.player_items():
				lines.append("%s  (%s)" % [CardGates.display(it), GameState.pocket_of(it)])
			_inventory.text = "\n".join(lines)
	if held_message == "":
		_message_time -= delta
	if _message_time <= 0.0:
		_message.text = ""


func _hand_name(h: String) -> String:
	var i: int = GameState.hand[h]
	return CardGates.item_name(i) if i >= 0 else "-"


## Remake addition (IDEAS C2): early survival warnings, meter -> 1 (getting close) or 2 (already costing
## life). Oxygen at 4 or less (a step every oxygen_interval + 1 ticks, ~12 s), the temperature within 1 of
## the 5..15 comfort band's edges or outside it, life below 20. The original only warns on the message
## line once oxygen is 0 or the temperature is out of the band; these are HUD-only.
const WARN_OXYGEN := 4
const WARN_LIFE := 20


static func early_warning_levels(s: SurvivalStats) -> Dictionary:
	var w := {}
	if s.oxygen <= 0:
		w["oxygen"] = 2
	elif s.oxygen <= WARN_OXYGEN:
		w["oxygen"] = 1
	if s.temperature < SurvivalStats.TEMP_OK_MIN or s.temperature > SurvivalStats.TEMP_OK_MAX:
		w["temperature"] = 2
	elif s.temperature <= SurvivalStats.TEMP_OK_MIN + 1 or s.temperature >= SurvivalStats.TEMP_OK_MAX - 1:
		w["temperature"] = 1
	if s.life < WARN_LIFE:
		w["life"] = 1
	return w


## Seconds until oxygen reaches 0 at the planet's rate (175 ticks a step on every planet's data).
static func oxygen_seconds_left(s: SurvivalStats) -> float:
	if s.oxygen <= 0:
		return 0.0
	var step := s.oxygen_interval + 1
	return ((s.oxygen - 1) * step + maxi(1, step - s._oxy_timer)) * SurvivalStats.TICK


func _update_meter_help(s: SurvivalStats, delta: float) -> void:
	_warn_t += delta
	warnings = early_warning_levels(s) if Display.early_warnings and s.life > 0 else {}
	for k in _bars:
		var i := SurvivalStats.NAMES.find(k)
		var parts := PackedStringArray()
		if Display.meter_numbers:
			parts.append("%d/%d" % [s.get(k), SurvivalStats.MAX[i]])
		if warnings.get(k, 0) > 0 and k == "oxygen" and s.oxygen > 0:
			parts.append(I18n.ui("warn_oxygen_left") % ceili(oxygen_seconds_left(s)))
		var num: Label = _bar_numbers[k]
		num.text = "  ".join(parts)
		num.visible = not parts.is_empty()
		var level: int = warnings.get(k, 0)
		if level == 0:
			_bars[k].modulate = Color.WHITE
			_bar_labels[k].remove_theme_color_override("font_color")
			num.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
			continue
		# a pulse: slow while getting close, fast once it costs life
		var p := 0.5 + 0.5 * sin(_warn_t * TAU * (1.0 if level == 1 else 2.5))
		var warn_col := Color(1.0, 0.8, 0.25) if level == 1 else Color(1.0, 0.3, 0.25)
		_bars[k].modulate = Color.WHITE.lerp(warn_col * 1.3, p)
		_bar_labels[k].add_theme_color_override("font_color", Color.WHITE.lerp(warn_col, p))
		num.add_theme_color_override("font_color", warn_col)


## The comfort band on the temperature bar: a faint green span over 5..15 with its two edges marked.
func _draw_temp_band(c: Control) -> void:
	var w := c.size.x
	var vmax := float(SurvivalStats.MAX[1])
	var x0 := w * SurvivalStats.TEMP_OK_MIN / vmax
	var x1 := w * SurvivalStats.TEMP_OK_MAX / vmax
	c.draw_rect(Rect2(x0, 0, x1 - x0, c.size.y), Color(0.4, 1.0, 0.5, 0.12))
	for x in [x0, x1]:
		c.draw_line(Vector2(x, -3), Vector2(x, c.size.y + 3), Color(0.55, 1.0, 0.6, 0.9), 2.0)


## Message history and conversation transcripts (key L, or Esc menu -> Messages); pauses while open.
func open_message_log() -> MessageLog:
	var ml := MessageLog.new()
	add_child(ml)
	return ml
