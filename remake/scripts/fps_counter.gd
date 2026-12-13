class_name FpsCounter
extends CanvasLayer
## Frame-rate readout (remake addition, user request 2026-10-11): frames per second and the average frame time in
## the window's top-right corner, over every HUD, cockpit, menu and the 2D rooms, in both games and every look (F2
## too). Made by the Display autoload; off by default; F12 (both games: F1..F11 are taken by GE / AGE / the
## remake) or Options -> Display toggles it (Display.show_fps, [display] show_fps in settings.cfg).
## The values are averaged over UPDATE_S (the frame time from the wall clock, so pauses and Engine.time_scale do
## not change it).

const TOGGLE_KEY := KEY_F12
const UPDATE_S := 0.25
## Distance from the window's top and right edges (canvas units).
const MARGIN := 4.0
const LAYER := 120   # above every HUD / cockpit (2..20), the Keys screen (21) and the menus

var label: Label
## The last shown values (tests).
var fps := 0.0
var frame_ms := 0.0
var _t0 := 0
var _frames := 0


func _ready() -> void:
	name = "FpsCounter"
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	label = Label.new()
	label.name = "Fps"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.7))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 3)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 0.5)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 2.0
	sb.set_corner_radius_all(3)
	label.add_theme_stylebox_override("normal", sb)
	label.text = "-- fps  --.- ms"
	add_child(label)
	# top-right of the visible rect, growing to the left: stays in the corner at any window size / UI scale
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, MARGIN)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	set_shown(false)


## Shows / hides the readout (Display.set_show_fps); counting restarts when shown.
func set_shown(on: bool) -> void:
	visible = on
	set_process(on)
	_t0 = Time.get_ticks_usec()
	_frames = 0


func _process(_delta: float) -> void:
	_frames += 1
	var now := Time.get_ticks_usec()
	var dt := (now - _t0) / 1e6
	if dt < UPDATE_S:
		return
	fps = _frames / dt
	frame_ms = dt * 1000.0 / _frames
	label.text = "%d fps  %.1f ms" % [roundi(fps), frame_ms]
	_t0 = now
	_frames = 0
