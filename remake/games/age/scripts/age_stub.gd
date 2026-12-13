extends Control
## Placeholder main scene of Advanced Galactic Empire until step 3 of the plan (reveng age/docs/
## comparison_ge_age.md §5.7) adds the AGE loaders and a free-walk viewer. Shows the definition's status;
## Esc / Enter / a click returns to the game selector. `--screenshot=` works as everywhere.

var _label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 28)
	var d: GameDefinition = Game.get_def("age")
	_label.text = "%s (%d)\n\n%s\n\nEsc: back to the game selection" % [d.title, d.year, d.status]
	add_child(_label)
	Screenshot.maybe_capture(self, 30)


func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]) \
			or (event is InputEventMouseButton and event.pressed):
		get_viewport().set_input_as_handled()
		Game.to_selector()
