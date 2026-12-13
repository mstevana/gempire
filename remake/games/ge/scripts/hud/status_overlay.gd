class_name StatusOverlay
extends Control
## Player status overlays (audit #29, 2243:14DF 183D..1A7E): the player body's FX bits, set by the hit
## triggers D(player, type), drawn over the 3D view: bit 3 random dots in EGA colour 5, bit 8 dots in
## colour 8, bit 4 web lines, and the global border-flash counter (FX bit 5, [0x3B8]) as a frame
## coloured by bits 6/7/9. Positions and densities are a likely reading of the original, redrawn per tick.

var hud: Hud
var _rng := RandomNumberGenerator.new()
var _tick := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true  # this control covers exactly the 3D view (see _process)


func _host():
	return hud.radar.host if hud and hud.radar else null


func _process(_delta: float) -> void:
	var host = _host()
	if host == null or host.vm == null:
		return
	var view: Rect2 = hud.cockpit.view_rect()
	if position != view.position or size != view.size:
		position = view.position
		size = view.size
	if host.vm.fx_tick != _tick:  # new pattern once per game tick, like the original's per-frame redraw
		_tick = host.vm.fx_tick
		queue_redraw()


func _draw() -> void:
	var host = _host()
	if host == null or host.vm == null:
		return
	var body: WorldObj = host.player_obj()
	var fx: int = body.fx if body else 0
	var flash: int = host.vm.border_flash
	if fx == 0 and flash == 0:
		return
	var view := Rect2(Vector2.ZERO, size)  # local: the 3D view
	_rng.seed = _tick
	for bit in [3, 8]:
		if fx & (1 << bit):
			var c := Palette.color(5 if bit == 3 else 8)
			for i in 260:
				var p := view.position + Vector2(_rng.randf() * view.size.x, _rng.randf() * view.size.y)
				draw_rect(Rect2(p, Vector2(3, 3)), c)
	if fx & (1 << 4):
		var c := Color(0.85, 0.85, 0.9, 0.55)
		var centre := view.position + Vector2(_rng.randf(), _rng.randf()) * view.size
		for i in 14:
			var a := i * TAU / 14.0 + _rng.randf() * 0.2
			draw_line(centre, centre + Vector2(cos(a), sin(a)) * view.size.length(), c, 1.5, true)
		for ring in range(1, 6):
			var pts := PackedVector2Array()
			for i in 15:
				var a := i * TAU / 14.0
				pts.append(centre + Vector2(cos(a), sin(a)) * ring * view.size.y * 0.12)
			draw_polyline(pts, c, 1.2, true)
	if flash != 0 and (_tick & 1) == 0:
		var col := Color(1, 0.2, 0.1)
		if fx & (1 << 6): col = Palette.color(7)
		if fx & (1 << 7): col = Palette.color(8)
		if fx & (1 << 9): col = Palette.color(6)
		draw_rect(view.grow(-6), col, false, 12.0)
