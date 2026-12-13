class_name AgeMonologueStrip
extends Control
## A simple presenter of AGE's message line (AgeMonologue via AgeLevelRuntime.message_line): in a 3D level one
## centred line in a strip near the bottom of the view (the original's (16,21)-(303,29) strip of the HUD); in a
## 2D room the box at the top of the screen, two rows split at '\' (0FA4:0A41..0B49). The speaker glyphs of the
## original font (« » for a Being, the robot face for the ship's computer) become a coloured name tag: Beings in
## amber, the computer in cyan, warnings in red. Placeholder look: the HUD work replaces it (it only needs the
## same signal).

## Speaker -> text colour.
const COLORS := {"npc": Color(1.0, 0.85, 0.55), "computer": Color(0.6, 0.95, 1.0),
	"computer_alert": Color(1.0, 0.5, 0.45), "": Color(0.92, 0.94, 1.0)}
## Characters of the original font's glyph range that frame lines (code page 850 decodes): dropped.
const GLYPHS := "«»╚╦╠╬═Ã╔╗╝"

var two_rows := false
var _panel: PanelContainer
var _label: Label


## Builds a strip under `parent` showing `rt`'s message line. 2D rooms get the top box.
static func attach(rt: AgeLevelRuntime, parent: Node) -> AgeMonologueStrip:
	var s := AgeMonologueStrip.new()
	s.name = "MessageStrip"
	s.two_rows = rt.is_2d
	parent.add_child(s)
	rt.message_line.connect(s.show_line)
	return s


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.03, 0.05, 0.72)
	sb.set_content_margin_all(8)
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	_panel.add_child(_label)
	_panel.visible = false
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	if _panel == null or not is_inside_tree():
		return
	var vs := get_viewport_rect().size
	var w := vs.x * 0.8
	_label.custom_minimum_size = Vector2(w - 16.0, 0)
	_panel.reset_size()
	_panel.position = Vector2((vs.x - _panel.size.x) * 0.5, 12.0 if two_rows else vs.y - 120.0)


## The original's text with its frame glyphs dropped; '\' is a row break in the 2D box, a space in 3D.
static func clean(t: String, rows: bool) -> String:
	var out := ""
	for ch in t:
		if GLYPHS.contains(ch):
			continue
		out += ch
	out = out.replace("\\", "\n" if rows else " ")
	return out.strip_edges()


func show_line(text: String, speaker: String) -> void:
	if _label == null:
		return
	var t := clean(text, two_rows)
	_panel.visible = t != ""
	_label.text = t
	_label.add_theme_color_override("font_color", COLORS.get(speaker, COLORS[""]))
	_layout()
