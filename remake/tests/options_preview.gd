extends Node
## Visual check of the options screen: godot --path . --quit-after 600 res://tests/options_preview.tscn -- --screenshot=out.png


func _ready() -> void:
	add_child(OptionsMenu.new())
	Screenshot.maybe_capture(self, 20)
