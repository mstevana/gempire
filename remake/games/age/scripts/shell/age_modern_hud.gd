class_name AgeModernHud
extends Control
## AGE cockpit mode "modern" (GE's floating HUD carried over): the full window shows the 3D view; the same
## readouts as the dashboard float over it on dark plates. Top: the compass tape, the message / monologue
## line, the clock (remake addition). Bottom left: survival, combat dose, oxygen and heat meters with their
## values and the early warnings (the HUD options "Numbers on the meters" / "Early survival warnings" of GE
## apply: AgeShell passes them). Bottom right: the selector card (item, active state, the two preselected
## objects), the stasis screen / weapon power, the radar. Sized with the interface scale (canvas units).

var hud_state: AgeHudState
var numbers := true
var warnings := true
var _t := 0.0
var _font: Font
var _mono: Font
const ACCENT := Color(1.0, 0.72, 0.35)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Roboto Condensed", "Arial Narrow", "Sans-Serif"])
	_font = f
	var m := SystemFont.new()
	m.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Menlo", "Monospace"])
	_mono = m


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func _plate(r: Rect2) -> void:
	draw_rect(r, Color(0.02, 0.02, 0.03, 0.55))
	draw_rect(r, Color(ACCENT, 0.25), false, 1.0)


func _meter(pos: Vector2, w: float, label: String, v: int, vmax: int, col: Color, alarm: bool) -> void:
	var pulse := alarm and warnings and fmod(_t, 0.6) < 0.3
	var h := 14.0
	draw_string(_font, pos + Vector2(0, -4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(col, 0.9))
	var r := Rect2(pos, Vector2(w, h))
	draw_rect(r, Color(0, 0, 0, 0.6))
	draw_rect(Rect2(pos + Vector2(2, 2), Vector2((w - 4) * clampf(float(v) / vmax, 0, 1), h - 4)), col if not pulse else col.lightened(0.5))
	if numbers:
		draw_string(_mono, pos + Vector2(w + 8, h - 2), "%d/%d" % [v, vmax], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(col, 0.9))


func _draw() -> void:
	var s := hud_state
	if s == null:
		return
	var vp := get_viewport_rect().size
	# compass tape (top centre)
	var cr := Rect2(vp.x / 2.0 - 160, 10, 320, 34)
	_plate(cr)
	var names := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
	var d := int(floor((s.heading - 60.0) / 5.0)) * 5
	while d <= s.heading + 60.0:
		var x := cr.get_center().x + (d - s.heading) * cr.size.x / 120.0
		if x > cr.position.x + 4 and x < cr.end.x - 4:
			var major := posmod(d, 45) == 0
			draw_line(Vector2(x, cr.end.y - 3), Vector2(x, cr.end.y - (12 if major else 6)), Color(ACCENT, 0.8 if major else 0.35))
			if major:
				draw_string(_font, Vector2(x - 6, cr.position.y + 16), names[posmod(d, 360)], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ACCENT)
		d += 5
	draw_line(Vector2(cr.get_center().x, cr.position.y + 2), Vector2(cr.get_center().x, cr.end.y - 2), Color.WHITE)
	draw_string(_mono, Vector2(cr.get_center().x - 16, cr.end.y + 16), "%03d°" % int(s.heading), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ACCENT)
	# message line
	if s.message != "":
		var col := Color(1, 0.95, 0.85)
		if s.speaker == "computer":
			col = Color(0.55, 0.95, 1.0)
		elif s.speaker == "computer_alert":
			col = Color(1.0, 0.5, 0.4)
		var w := _font.get_string_size(s.message, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var mr := Rect2(vp.x / 2.0 - w / 2.0 - 14, 66, w + 28, 32)
		_plate(mr)
		draw_string(_font, Vector2(mr.position.x + 14, mr.position.y + 23), s.message, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
	# clock (top right)
	var minutes := posmod(int(round((s.clock - 90) * 4.0)) + 12 * 60, 24 * 60)
	var kr := Rect2(vp.x - 130, 10, 118, 34)
	_plate(kr)
	draw_circle(Vector2(kr.position.x + 18, kr.get_center().y), 8, Color(1, 0.85, 0.4) if s.night < 16 else Color(0.85, 0.88, 1.0))
	draw_string(_mono, Vector2(kr.position.x + 36, kr.position.y + 23), "%02d:%02d" % [minutes / 60, minutes % 60], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ACCENT)
	# meters (bottom left)
	var x0 := 24.0
	var y0 := vp.y - 150.0
	_plate(Rect2(x0 - 12, y0 - 26, 330, 150))
	_meter(Vector2(x0, y0), 220, "SURVIVAL", s.survival, AgeHudState.SURVIVAL_MAX, Color(0.4, 1.0, 0.5), s.survival < AgeHudState.SURVIVAL_LOW)
	_meter(Vector2(x0, y0 + 32), 220, "COMBAT DOSE", s.combat, AgeHudState.COMBAT_MAX, Color(1.0, 0.5, 0.3), s.combat < AgeHudState.COMBAT_LOW)
	_meter(Vector2(x0, y0 + 64), 220, "OXYGEN", s.oxygen, AgeHudState.OXYGEN_MAX, Color(0.45, 0.65, 1.0), s.oxygen < AgeHudState.OXYGEN_LOW)
	_meter(Vector2(x0, y0 + 96), 220, "HEAT", s.heat, AgeHudState.HEAT_MAX, Color(1.0, 0.45, 0.3) if s.heat > 10 else Color(0.5, 0.7, 1.0), s.heat_alarm())
	# selector card + stasis (bottom right)
	var sr := Rect2(vp.x - 330, vp.y - 150, 200, 124)
	_plate(sr)
	var name := AgeHudState.item_name(s.selector)
	draw_string(_font, sr.position + Vector2(10, 20), "SELECTOR  " + (["OFF", "TOOL ON", "ARMED"][clampi(s.active, 0, 2)] if s.selector >= 0 else "EMPTY"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(ACCENT, 0.7))
	draw_string(_font, sr.position + Vector2(10, 48), name if name != "" else "—", HORIZONTAL_ALIGNMENT_LEFT, sr.size.x - 20, 20, ACCENT.lightened(0.3))
	for k in 2:
		var n := AgeHudState.item_name(s.pre1 if k == 0 else s.pre2)
		draw_string(_font, sr.position + Vector2(10, 74 + k * 18), "%d: %s" % [k + 1, n if n != "" else "—"], HORIZONTAL_ALIGNMENT_LEFT, sr.size.x - 20, 13, Color(ACCENT, 0.75))
	draw_string(_mono, sr.position + Vector2(10, 116), "STASIS %d  POWER %d" % [s.screen, s.power()], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.6, 0.75, 1.0))
	# radar (bottom right corner)
	var rc := Vector2(vp.x - 66, vp.y - 88)
	draw_circle(rc, 56, Color(0.02, 0.02, 0.03, 0.55))
	draw_arc(rc, 56, 0, TAU, 48, Color(ACCENT, 0.3), 1.0)
	if s.radar_on:
		var cols := {1: Color(1.0, 0.35, 0.3), 2: Color(0.4, 1.0, 0.5), 3: Color(0.45, 0.65, 1.0)}
		var k := 54.0 / (AgeShell.RADAR_UNITS_PER_PX * 25.0)
		for dd in s.radar:
			var p := rc + Vector2(float(dd.get("x", 0)), -float(dd.get("z", 0))) * k
			if p.distance_to(rc) < 54:
				draw_circle(p, 2.5, cols.get(int(dd.get("colour", 3)), Color.WHITE))
	draw_circle(rc, 3, Color(1, 0.3, 0.25))
	# crosshair
	var c := vp / 2.0
	for dirv in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		draw_line(c + dirv * 6.0, c + dirv * 15.0, Color(0, 0, 0, 0.45), 3.0)
		draw_line(c + dirv * 6.0, c + dirv * 15.0, Color(ACCENT.lightened(0.5), 0.85), 1.5)
