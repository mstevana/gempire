class_name ArrivalFx
extends Control
## Arrival effect (audit #28, 2243:14DF 174C..1832): over 19 + 29 frames the teleport bands open out of
## the middle of the view and fade, while life/oxygen/temperature are topped up step by step
## (SurvivalStats.arrival_step, driven by main.gd). Drawn over the 3D view only, in every cockpit mode.

const FRAME := 0.05  # one frame of the effect (~50 ms); main.gd heals one step per frame
const DURATION := 48 * FRAME  # 48 frames

var hud: Hud
var _t := -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func play() -> void:
	_t = 0.0
	visible = true


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	var view: Rect2 = hud.cockpit.view_rect()
	position = view.position
	size = view.size
	if _t >= DURATION:
		_t = -1.0
		visible = false
	queue_redraw()


func _draw() -> void:
	if _t < 0.0:
		return
	var k := _t / DURATION                       # 0 -> 1
	var open := clampf(k / 0.4, 0.0, 1.0)         # the first 19 frames: the bands part
	var fade := 1.0 - clampf((k - 0.4) / 0.6, 0.0, 1.0)
	var mid := size.y / 2.0
	# the closed part of the screen, still dark while the bands open
	var gap := mid * open
	draw_rect(Rect2(0, 0, size.x, mid - gap), Color(0, 0, 0, fade))
	draw_rect(Rect2(0, mid + gap, size.x, mid - gap), Color(0, 0, 0, fade))
	# bright bands racing outward from the seam
	for i in 12:
		var f := fposmod(k * 3.0 + i / 12.0, 1.0)
		var h := 2.0 + 10.0 * (1.0 - f)
		var a := (1.0 - f) * fade * 0.8
		var col := Color(0.55, 0.9, 1.0, a)
		draw_rect(Rect2(0, mid - gap * f - h / 2.0, size.x, h), col)
		draw_rect(Rect2(0, mid + gap * f - h / 2.0, size.x, h), col)
