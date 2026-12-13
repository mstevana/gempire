class_name CockpitRadar
extends RefCounted
## Draws the selected detector (Radar.frame(): the original's 48 x 32 pixel picture, north-up) into any
## rect, for the cockpit screens. As in the original, the whole window fills the screen, so x and y scales
## follow the screen's shape. `grid` > 0 draws the exact original raster at that pixel size (the classic
## 320x200 pixels, XOR edges, heading line); 0 draws smooth lines.


static func draw(ci: CanvasItem, radar: Radar, rect: Rect2, grid: Vector2, blink_off: bool, crt := false) -> Dictionary:
	var m := radar.mode()
	if m.is_empty() or radar.host == null or radar.host.player == null:
		return {}
	var bg := Palette.color(int(m.bg_colour))
	ci.draw_rect(rect, Color(bg, 0.85) if crt else bg)
	var f := radar.frame(m, blink_off)
	if grid == Vector2.ZERO:
		Radar.draw_smooth(ci, f, rect, 1.5, true)
		return m
	var cell := rect.size / Radar.PX
	var px: PackedByteArray = f.pixels
	var w := int(Radar.PX.x)
	for y in int(Radar.PX.y):
		for x in w:
			var c := int(px[y * w + x])
			if c != int(f.bg):
				ci.draw_rect(Rect2(rect.position + Vector2(x, y) * cell, cell), Palette.color(c))
	return m
