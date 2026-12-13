class_name DamageIndicator
extends Control
## Remake addition: red arcs around the view centre pointing at where damage came from (a shot's
## origin, a mine). Directions are kept in world space and re-projected every frame, so an arc keeps
## pointing at its source while the player turns. Drawn on the HUD layer, over every cockpit mode.

const LIFE := 1.6          # seconds an arc stays visible
const HALF_WIDTH := 0.5    # radians, half the arc's angular width (enlarged 2026-09-30, user request)
const MERGE := 0.3         # radians: a hit this close to an existing arc refreshes it instead

var hud: Hud
var hits: Array = []       # {dir: Vector3 (Godot, horizontal, unit), t: float, strength: float}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## A hit from `from` (original units). `amount` scales the arc's thickness.
func add_hit(from: Vector3, amount: int) -> void:
	var player := _player()
	if player == null:
		return
	var d := WorldLoader.to_godot(from) - player.global_position
	d.y = 0.0
	if d.length() < 0.05:
		return
	d = d.normalized()
	var strength := clampf(0.4 + amount / 12.0, 0.4, 1.0)
	for h in hits:
		if h.dir.angle_to(d) < MERGE:
			h.dir = d
			h.t = 0.0
			h.strength = maxf(h.strength, strength)
			return
	hits.append({"dir": d, "t": 0.0, "strength": strength})


## Screen angle of a hit (0 = ahead/up, positive = clockwise/right).
func angle_of(h: Dictionary) -> float:
	var local: Vector3 = _player().global_basis.inverse() * h.dir
	return atan2(local.x, -local.z)


func _player() -> Player:
	if hud == null or hud.player == null or not is_instance_valid(hud.player):
		return null
	return hud.player


func _process(delta: float) -> void:
	if hits.is_empty():
		return
	for h in hits:
		h.t += delta
	hits = hits.filter(func(h): return h.t < LIFE)
	queue_redraw()


func _draw() -> void:
	if _player() == null:
		return
	var view: Rect2 = hud.cockpit.view_rect() if hud.cockpit else get_viewport_rect()
	var c: Vector2 = hud.cockpit.aim_point() if hud.cockpit else view.get_center()
	var r := minf(view.size.x, view.size.y) * 0.34
	for h in hits:
		var a := angle_of(h) - PI / 2.0  # screen: 0 rad points right, so ahead = -90°
		var k: float = 1.0 - h.t / LIFE
		var alpha: float = k * k * (0.55 + 0.45 * h.strength)
		var w: float = lerpf(10.0, 24.0, h.strength) * (0.7 + 0.3 * k)
		var col := Color(1.0, 0.12, 0.05, alpha)
		draw_arc(c, r, a - HALF_WIDTH, a + HALF_WIDTH, 24, col, w, true)
		# an inner chevron tip pointing outward, at the arc's middle
		var dir := Vector2(cos(a), sin(a))
		var tip := c + dir * (r + w * 2.0)
		var side := dir.orthogonal() * w * 1.4
		draw_colored_polygon(PackedVector2Array([tip, c + dir * (r + w * 0.4) + side,
			c + dir * (r + w * 0.4) - side]), col)
