extends CanvasLayer
## Game selector, the app's main scene (scenes/game_select.tscn): one card per game definition
## (GameDefinition, games/<id>/game.tres), in `order`. Choosing a card calls Game.select(id) (remembered as the
## last game) and opens the game's main scene; a game that isn't playable yet opens its stub, which shows its
## status. Keys: arrows / pad move, Enter / A or a click choose, 1..9 pick a card, Esc quits.
## When the game was already given (`-- --game=<id>`, a direct start such as --world=, a test scene) the
## selector is skipped at once (Game.wants_selector). `--screenshot=` captures it (art/screenshots/game_select.png).

const ACCENT := Color(0.95, 0.8, 0.45)
const DIM := Color(0.62, 0.68, 0.78)

var buttons := {}  # game id -> Button


func _ready() -> void:
	add_to_group("pad_menu")  # MenuFocus: keyboard / pad focus without a paused tree
	if not Game.wants_selector() and not "--selector" in OS.get_cmdline_user_args():
		Game.start.call_deferred()
		return
	Display.mouse(Input.MOUSE_MODE_VISIBLE)
	_build()
	Screenshot.maybe_capture(self, 30)


func _build() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.015, 0.02, 0.04)
	add_child(bg)
	var stars := _Stars.new()
	stars.set_anchors_preset(Control.PRESET_FULL_RECT)
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stars)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 18)
	add_child(box)

	var title := Label.new()
	title.text = "GALACTIC EMPIRE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", ACCENT)
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Choose a game"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", DIM)
	box.add_child(sub)

	var n := 0
	for d: GameDefinition in Game.games():
		n += 1
		box.add_child(_card(d, n))
	var hint := Label.new()
	hint.text = "Enter: play    Esc: quit"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", DIM)
	box.add_child(hint)
	var focus: Button = buttons.get(Game.id, buttons.values()[0] if not buttons.is_empty() else null)
	if focus:
		focus.grab_focus.call_deferred()


func _card(d: GameDefinition, n: int) -> Button:
	var b := Button.new()
	b.name = "Game_" + d.id
	b.custom_minimum_size = Vector2(640, 140)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = ""
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 22
	v.offset_right = -22
	v.offset_top = 12
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := Label.new()
	head.text = "%d   %s  (%d)" % [n, d.title, d.year]
	head.add_theme_font_size_override("font_size", 26)
	head.add_theme_color_override("font_color", ACCENT if d.playable else DIM)
	v.add_child(head)
	var line := Label.new()
	line.text = d.subtitle
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", 15)
	line.add_theme_color_override("font_color", Color(0.85, 0.88, 0.92))
	v.add_child(line)
	if not d.playable:
		var st := Label.new()
		st.text = d.status if d.status != "" else "In development"
		st.add_theme_font_size_override("font_size", 15)
		st.add_theme_color_override("font_color", Color(1.0, 0.55, 0.35))
		v.add_child(st)
	for c in v.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	b.pressed.connect(choose.bind(d.id))
	buttons[d.id] = b
	return b


## Picks game `id` and opens it (its stub when not playable yet).
func choose(game_id: String) -> void:
	if Game.select(game_id):
		Game.start()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		Music.quit()
		return
	var i: int = event.keycode - KEY_1
	var list := Game.games()
	if i >= 0 and i < list.size():
		get_viewport().set_input_as_handled()
		choose(list[i].id)


## A still star field behind the cards (seeded, so screenshots are stable).
class _Stars extends Control:
	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1990
		for i in 260:
			var p := Vector2(rng.randf() * size.x, rng.randf() * size.y)
			var a := rng.randf_range(0.15, 0.8)
			draw_circle(p, rng.randf_range(0.6, 1.6), Color(0.8, 0.85, 1.0, a))

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()
