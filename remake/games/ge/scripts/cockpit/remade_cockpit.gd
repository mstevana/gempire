class_name RemadeCockpit
extends Control
## Cockpit mode "remade": a high-resolution procedural redesign with the original's layout (windscreen,
## comm window and armour gauge in the header, control screen left, radar right, heat/oxygen gauges
## beside the centre pedestal, energy bar at the bottom, the pilot's gloved hands on the yoke).
## The 3D set (RemadeScene) lives in its own world and is rendered into a transparent SubViewport only
## when it changes (build, resize, planet); the readouts are 2D, drawn exactly over the housings.

## Layout in screen half-heights from the centre, y down (see RemadeScene.wp). |x| <= 1.33 fits 4:3.
const VIEW := Rect2(-2.4, -0.76, 4.8, 0.96)
const COMM := Rect2(-0.95, -0.975, 1.9, 0.085)
const SHIELD := Rect2(-0.6, -0.84, 1.2, 0.04)
const ARMOUR_INV := Rect2(-0.88, -0.865, 0.22, 0.085)
const ARMOUR_ON := Rect2(0.66, -0.865, 0.22, 0.085)
const CONTROL := Rect2(-1.22, 0.40, 0.64, 0.34)
const RADAR := Rect2(0.58, 0.40, 0.64, 0.34)
const CHARGE := Rect2(-1.04, 0.337, 0.46, 0.028)
const CHARGE_LABEL := Vector2(-1.22, 0.362)
const WEAPONS := Rect2(-1.22, 0.795, 0.17, 0.075)
const OBJECTS := Rect2(-1.02, 0.795, 0.17, 0.075)
const COMPASS := Rect2(0.8, 0.795, 0.42, 0.075)
const STORE := Rect2(-1.40, 0.40, 0.12, 0.16)
const EJECT := Rect2(-1.40, 0.58, 0.12, 0.16)
const RADAR_PLUS := Rect2(1.28, 0.40, 0.12, 0.10)
const RADAR_MINUS := Rect2(1.28, 0.52, 0.12, 0.10)
const RADAR_CHANGE := Rect2(1.28, 0.64, 0.12, 0.10)
const HEAT := Rect2(-0.52, 0.40, 0.065, 0.28)
const OXYGEN := Rect2(0.455, 0.40, 0.065, 0.28)
const ENERGY := Rect2(-0.34, 0.925, 0.68, 0.035)
const KNOB_REST := Vector2(-0.24, 0.36)
const KNOB_TALK := Vector2(0.0, 0.47)
const KNOB_HELP := Vector2(0.24, 0.36)
const KNOB_R := 0.065
const HAND_L := Vector2(-0.56, 0.9)
const HAND_R := Vector2(0.56, 0.9)

var cockpit: Cockpit
var accent := Color(0.35, 0.8, 1.0)
var _sub: SubViewport
var _scene: RemadeScene
var _render: TextureRect
var _glass: ColorRect
var _screens: Array[ColorRect] = []
var _ui: Control
var _comm: Control
var _font: Font
var _mono: Font
var _built_for := []
var _render_frames := 0
var _t := 0.0
var _msg := ""
var _msg_t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glass = ColorRect.new()
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gm := ShaderMaterial.new()
	gm.shader = load("res://shaders/cockpit_glass.gdshader")
	_glass.material = gm
	add_child(_glass)
	_render = TextureRect.new()
	# placed by _ensure_render (position / size = the viewport rect), so no stretched anchors: those would make
	# the size set there (also before _ready, by ShaderWarmup's prebuild) be overridden, with a warning
	_render.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_render.stretch_mode = TextureRect.STRETCH_SCALE
	_render.expand_mode = TextureRect.EXPAND_IGNORE_SIZE  # the set renders in screen pixels (Display.pixel_scale)
	add_child(_render)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/cockpit_screen.gdshader")
	for i in 4:
		var s := ColorRect.new()
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.material = sm
		add_child(s)
		_screens.append(s)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.draw.connect(_draw_ui)
	add_child(_ui)
	_comm = Control.new()
	_comm.clip_contents = true
	_comm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_comm.draw.connect(_draw_comm)
	add_child(_comm)
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Roboto Condensed", "Arial Narrow", "Sans-Serif"])
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_font = f
	var m := SystemFont.new()
	m.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Menlo", "Monospace"])
	_mono = m


## Layout units are screen half-heights, shrunk on windows narrower than MIN_HALF_WIDTH (4:3, 5:4)
## so the side buttons stay on screen; the 3D camera widens its field of view to match.
const MIN_HALF_WIDTH := 1.42


func view_scale() -> float:
	var vp := get_viewport_rect().size
	return minf(1.0, vp.x / maxf(vp.y, 1.0) / MIN_HALF_WIDTH)


## layout units -> screen pixels
func sp(p: Vector2) -> Vector2:
	var vp := get_viewport_rect().size
	return vp / 2.0 + p * vp.y / 2.0 * view_scale()


func sr(r: Rect2) -> Rect2:
	return Rect2(sp(r.position), r.size * get_viewport_rect().size.y / 2.0 * view_scale())


func view_rect() -> Rect2:
	return sr(VIEW).intersection(get_viewport_rect())


## The housings matching the 22 HELP.RXY regions (same order), in screen pixels: the cockpit buttons.
func hotspots() -> Array:
	var knob := func(c: Vector2) -> Rect2: return sr(Rect2(c - Vector2(KNOB_R, KNOB_R), Vector2(KNOB_R, KNOB_R) * 2.0))
	return [sr(COMM), sr(CONTROL), sr(CHARGE), sr(RADAR), sr(ARMOUR_INV), sr(ARMOUR_ON), sr(SHIELD), sr(STORE),
		sr(EJECT), sr(WEAPONS), sr(OBJECTS), sr(RADAR_PLUS), sr(RADAR_MINUS), sr(RADAR_CHANGE), sr(COMPASS),
		knob.call(KNOB_HELP), knob.call(KNOB_REST), knob.call(KNOB_TALK), sr(HEAT), sr(OXYGEN), sr(ENERGY), view_rect()]


func layout() -> void:
	if _glass == null:
		return
	_glass.position = view_rect().position
	_glass.size = view_rect().size
	var rs := [CONTROL, RADAR, COMM, COMPASS]
	for i in _screens.size():
		var r := sr(rs[i])
		_screens[i].position = r.position
		_screens[i].size = r.size
	var c := sr(COMM).grow_individual(-sr(COMM).size.y * 0.15, 0, -sr(COMM).size.y * 0.15, 0)
	_comm.position = c.position
	_comm.size = c.size
	if visible:
		_ensure_render()
	queue_redraw()


## Builds the 3D set now, even while hidden (called by ShaderWarmup at planet load), so the first switch to
## the remade cockpit doesn't stall ~0.3 s on RemadeScene.build().
func prebuild() -> void:
	_ensure_render()


func _ensure_render() -> void:
	# rendered in screen pixels, not canvas units (the canvas stretch / UI scale would blur it)
	var vp := Vector2i((get_viewport_rect().size * Display.pixel_scale()).round())
	_render.position = Vector2.ZERO
	_render.size = get_viewport_rect().size  # the texture (vp pixels) is scaled into the canvas-unit screen
	var key := [GameState.planet, vp]
	if key == _built_for or vp.x <= 0 or vp.y <= 0:
		return
	var rebuild: bool = _built_for.is_empty() or _built_for[0] != GameState.planet
	_built_for = key
	if _sub == null:
		_sub = SubViewport.new()
		_sub.own_world_3d = true
		_sub.transparent_bg = true
		_sub.use_debanding = true
		_sub.set_meta(&"aa_fxaa", true)   # MSAA 4x + FXAA by default (Display.apply_aa, DETAIL role)
		Display.register_aa(_sub, Display.AA_ROLE_DETAIL)
		Display.aa_changed.connect(_on_aa_changed)
		add_child(_sub)
		_render.texture = _sub.get_texture()
	if rebuild:
		if _scene:
			_scene.queue_free()
		_scene = RemadeScene.new()
		_sub.add_child(_scene)
		_scene.build(GameState.planet)
		_scene.camera.make_current()
		accent = RemadeScene.planet_colours(GameState.planet)[1]
		var col := Color(accent, 1.0)
		(_screens[0].material as ShaderMaterial).set_shader_parameter("glow", col)
		(_glass.material as ShaderMaterial).set_shader_parameter("tint", col.lerp(Color(0.6, 0.7, 0.8), 0.5))
	_sub.size = vp
	_scene.camera.fov = rad_to_deg(2.0 * atan(_scene.T / view_scale()))
	# render for a few frames (noise textures are generated asynchronously), then freeze
	_render_frames = 45
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _process(delta: float) -> void:
	# the countdown also runs while hidden (a prebuilt set renders its frames, then freezes)
	if _render_frames > 0:
		_render_frames -= 1
		if _render_frames == 0:
			_sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not visible:
		return
	_ensure_render()
	_t += delta
	var m := cockpit.hud.current_message() if cockpit and cockpit.hud else ""
	if m != _msg:
		_msg = m
		_msg_t = 0.0
	_msg_t += delta
	_ui.queue_redraw()
	_comm.queue_redraw()


# ------------------------------------------------------------------ readouts

func _fs(k: float) -> int:
	return maxi(8, int(get_viewport_rect().size.y / 900.0 * view_scale() * k))


func _text(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var f := font if font else _font
	if width <= 0.0 and align != HORIZONTAL_ALIGNMENT_LEFT:  # anchor at pos: centre / right edge
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		pos.x -= w / 2.0 if align == HORIZONTAL_ALIGNMENT_CENTER else w
		align = HORIZONTAL_ALIGNMENT_LEFT
		width = -1.0
	ci.draw_string(f, pos, s, align, width, size, col)


func _draw_ui() -> void:
	var player: Player = cockpit.hud.player if cockpit and cockpit.hud else null
	if player == null:
		return
	var s := player.stats
	var ci := _ui
	var dim := Color(accent, 0.45)
	var blink := fmod(_t, 0.6) < 0.3
	# shield: two mirrored bars from the centre
	var sh := sr(SHIELD)
	var gapw := sh.size.y * 2.2
	var half := sh.size.x / 2.0 - gapw / 2.0
	var f := clampf(float(s.shield) / SurvivalStats.MAX[0], 0.0, 1.0)
	var blue := Color(0.55, 0.75, 1.0)
	_segments(ci, Rect2(sh.position.x, sh.position.y, half, sh.size.y), f, blue, 25, true)
	_segments(ci, Rect2(sh.end.x - half, sh.position.y, half, sh.size.y), f, blue, 25, false)
	_text(ci, Vector2(sh.get_center().x, sh.get_center().y + _fs(5)), str(s.shield), _fs(13), blue if s.shield > 0 else dim, _mono, HORIZONTAL_ALIGNMENT_CENTER, 0)
	_pill(ci, sr(ARMOUR_INV), "ARMOUR", GameState.hand.armour >= 0, blue)
	_pill(ci, sr(ARMOUR_ON), "SHIELD ON" if s.armour_active else "SHIELD OFF", s.armour_active, Color(0.3, 1, 0.45) if s.armour_active else Color(1, 0.35, 0.25))
	# charge above the control screen
	var ch := sr(CHARGE)
	_segments(ci, ch, float(s.charge) / SurvivalStats.MAX[5], Color(1.0, 0.85, 0.3), 32, false)
	_tag(ci, sp(CHARGE_LABEL), "CHG %d" % s.charge, _fs(11), Color(1.0, 0.85, 0.3), HORIZONTAL_ALIGNMENT_LEFT)
	_draw_hands(ci, sr(CONTROL), s)
	_draw_radar(ci, sr(RADAR), blink)
	_draw_compass(ci, sr(COMPASS), player)
	# heat / oxygen gauges
	var hot := s.temperature < SurvivalStats.TEMP_OK_MIN or s.temperature > SurvivalStats.TEMP_OK_MAX
	_vgauge(ci, sr(HEAT), s.temperature, SurvivalStats.MAX[1], Color(1, 0.35, 0.2) if not hot or blink else Color(1, 0.35, 0.2, 0.25), "TEMP", [5, 15])
	_vgauge(ci, sr(OXYGEN), s.oxygen, SurvivalStats.MAX[2], Color(0.35, 0.95, 0.5) if s.oxygen > 3 or blink else Color(0.35, 0.95, 0.5, 0.25), "O2", [])
	# energy (life) with fatigue at its end
	var en := sr(ENERGY)
	ci.draw_rect(en, Color(0, 0, 0, 0.6))
	var lf := clampf(float(s.life) / SurvivalStats.MAX[3], 0.0, 1.0)
	var ff := clampf(float(s.fatigue) / SurvivalStats.MAX[3], 0.0, lf)
	var inner := en.grow(-2.0)
	ci.draw_rect(Rect2(inner.position, Vector2(inner.size.x * (lf - ff), inner.size.y)), Color(0.35, 0.95, 0.5))
	ci.draw_rect(Rect2(inner.position + Vector2(inner.size.x * (lf - ff), 0), Vector2(inner.size.x * ff, inner.size.y)), Color(1, 0.35, 0.2))
	_tag(ci, Vector2(en.get_center().x, en.position.y - _fs(10)), "LIFE %d  ·  FATIGUE %d" % [s.life, s.fatigue], _fs(11), Color(0.35, 0.95, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	# key caps on the buttons and knobs
	for b in [[WEAPONS, "Q", "WEAPON"], [OBJECTS, "TAB", "TOOL"], [STORE, "E", "TAKE"], [EJECT, "F", "USE"],
			[RADAR_PLUS, "=", ""], [RADAR_MINUS, "-", ""], [RADAR_CHANGE, "V", ""]]:
		var r := sr(b[0])
		_text(ci, Vector2(r.get_center().x, r.get_center().y + _fs(6)), b[1], _fs(15), accent, _font, HORIZONTAL_ALIGNMENT_CENTER, 0)
		if b[2] != "":
			_tag(ci, Vector2(r.get_center().x, r.end.y + _fs(10)), b[2], _fs(10), Color(accent, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	for k in [[KNOB_REST, "R"], [KNOB_TALK, "E"], [KNOB_HELP, "ESC"]]:
		var c := sp(k[0])
		_text(ci, c + Vector2(0, _fs(6)), k[1], _fs(15 if k[1].length() == 1 else 11), Color(accent, 0.85), _font, HORIZONTAL_ALIGNMENT_CENTER, 0)
	_draw_crosshair(ci)
	# the glass over the displays (drawn over the readouts, so kept faint)
	for r in [sr(CONTROL), sr(RADAR), sr(COMPASS)]:
		_glass_sheen(ci, r)


## Glass over a display: a broad and a thin diagonal reflection, the top edge catching the cabin light and a
## soft shadow under the bezel's lower lip. Low alpha so the readouts stay crisp.
func _glass_sheen(ci: CanvasItem, r: Rect2) -> void:
	var w := r.size.x
	var h := r.size.y
	var o := r.position
	ci.draw_colored_polygon(PackedVector2Array([o, o + Vector2(w * 0.55, 0), o + Vector2(w * 0.25, h), o + Vector2(0, h)]), Color(1, 1, 1, 0.025))
	ci.draw_colored_polygon(PackedVector2Array([o + Vector2(w * 0.63, 0), o + Vector2(w * 0.67, 0), o + Vector2(w * 0.37, h), o + Vector2(w * 0.33, h)]), Color(1, 1, 1, 0.018))
	var k := maxf(1.0, get_viewport_rect().size.y / 900.0)
	ci.draw_line(o + Vector2(2.0 * k, k), Vector2(r.end.x - 2.0 * k, o.y + k), Color(1, 1, 1, 0.09), k)
	ci.draw_rect(Rect2(o.x, r.end.y - 3.0 * k, w, 3.0 * k), Color(0, 0, 0, 0.22))


func _segments(ci: CanvasItem, r: Rect2, f: float, col: Color, n: int, from_right: bool) -> void:
	ci.draw_rect(r, Color(0, 0, 0, 0.55))
	var gap := maxf(1.0, r.size.x / n * 0.22)
	var w := (r.size.x - gap * (n + 1)) / n
	var lit := roundi(clampf(f, 0.0, 1.0) * n)
	for i in n:
		var k := n - 1 - i if from_right else i
		var x := r.position.x + gap + k * (w + gap)
		var on := i < lit
		ci.draw_rect(Rect2(x, r.position.y + gap, w, r.size.y - gap * 2.0), col if on else Color(col, 0.08))


func _vgauge(ci: CanvasItem, r: Rect2, v: int, vmax: int, col: Color, label: String, band: Array) -> void:
	ci.draw_rect(r, Color(0, 0, 0, 0.6))
	var n := vmax
	var gap := maxf(1.0, r.size.y / n * 0.2)
	var h := (r.size.y - gap * (n + 1)) / n
	for i in n:
		var y := r.end.y - gap - (i + 1) * (h + gap) + gap
		var on := i < v
		ci.draw_rect(Rect2(r.position.x + gap * 1.5, y, r.size.x - gap * 3.0, h), col if on else Color(col, 0.07))
	if band.size() == 2:
		for b in band:
			var y: float = r.end.y - float(b) / vmax * r.size.y
			ci.draw_line(Vector2(r.position.x - 4, y), Vector2(r.position.x, y), Color(accent, 0.7), 2.0)
	_tag(ci, Vector2(r.get_center().x, r.position.y - _fs(12)), label, _fs(11), Color(col, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	_tag(ci, Vector2(r.get_center().x, r.end.y + _fs(12)), str(v), _fs(12), Color(col, 1.0), HORIZONTAL_ALIGNMENT_CENTER, _mono)


func _pill(ci: CanvasItem, r: Rect2, text: String, lit: bool, col: Color) -> void:
	var c := col if lit else Color(col, 0.45)
	ci.draw_rect(r.grow(-2.0), Color(0, 0, 0, 0.55))
	ci.draw_rect(r.grow(-2.0), Color(c, 0.16 if lit else 0.0))
	ci.draw_rect(r.grow(-2.0), Color(c, 0.9), false, 1.5)
	var size := _fit(text, _fs(12), r.size.x * 0.82)
	_text(ci, Vector2(r.get_center().x, r.get_center().y + size * 0.37), text, size, c, _font, HORIZONTAL_ALIGNMENT_CENTER, 0)


## Font size <= size at which text fits in width.
func _fit(text: String, size: int, width: float) -> int:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return size if w <= width else maxi(6, int(size * width / w))


## A small label on a dark plate (readable over lit metal). pos = baseline anchor.
func _tag(ci: CanvasItem, pos: Vector2, text: String, size: int, col: Color, align: int, font: Font = null) -> void:
	var f := font if font else _font
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := pos.x - (w / 2.0 if align == HORIZONTAL_ALIGNMENT_CENTER else (w if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	var pad := size * 0.35
	ci.draw_rect(Rect2(x - pad, pos.y - size * 0.8, w + pad * 2.0, size * 1.05), Color(0, 0, 0, 0.62))
	ci.draw_string(f, Vector2(x, pos.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _draw_hands(ci: CanvasItem, r: Rect2, s: SurvivalStats) -> void:
	var pad := r.size.y * 0.06
	var row := (r.size.y - pad * 2.0) / 4.0
	var y := r.position.y + pad
	for h in [["tool", "TOOL", "TAB"], ["weapon", "WEAPON", "Q"], ["armour", "ARMOUR", "G"], ["radar", "DETECTOR", "V"]]:
		var i: int = GameState.hand[h[0]]
		var name := CardGates.item_name(i) if i >= 0 else "—"
		var label: String = h[1]
		if h[0] == "armour" and s.armour_active:
			label += "  ·  ACTIVE"
		_text(ci, Vector2(r.position.x + pad * 1.5, y + row * 0.36), label, _fs(11), Color(accent, 0.6))
		_text(ci, Vector2(r.end.x - pad * 1.5, y + row * 0.36), "[%s]" % h[2], _fs(11), Color(accent, 0.45), _font, HORIZONTAL_ALIGNMENT_RIGHT, 0)
		_text(ci, Vector2(r.position.x + pad * 1.5, y + row * 0.86), name, _fit(name, _fs(19), r.size.x - pad * 3.0), accent.lightened(0.4) if i >= 0 else Color(accent, 0.35))
		y += row
		if h[0] != "radar":
			ci.draw_line(Vector2(r.position.x + pad, y), Vector2(r.end.x - pad, y), Color(accent, 0.12), 1.0)


func _draw_radar(ci: CanvasItem, r: Rect2, blink: bool) -> void:
	var inner := r.grow(-r.size.y * 0.04)
	# range rings and cross, drawn even with no detector
	var c := inner.get_center()
	for k in [0.33, 0.66, 1.0]:
		ci.draw_arc(c, inner.size.y * 0.5 * k, 0, TAU, 64, Color(accent, 0.1), 1.0)
	ci.draw_line(Vector2(inner.position.x, c.y), Vector2(inner.end.x, c.y), Color(accent, 0.08))
	ci.draw_line(Vector2(c.x, inner.position.y), Vector2(c.x, inner.end.y), Color(accent, 0.08))
	var m := CockpitRadar.draw(ci, cockpit.hud.radar, inner, Vector2.ZERO, blink, true)
	if m.is_empty():
		_text(ci, Vector2(c.x, c.y + _fs(6)), "NO DETECTOR  [V]", _fs(15), Color(accent, 0.4), _font, HORIZONTAL_ALIGNMENT_CENTER, 0)
		return
	var fg := Palette.color(int(m.blip_colour))
	var rname := str(m.name).to_upper()
	_text(ci, inner.position + Vector2(_fs(6), _fs(16)), rname, _fit(rname, _fs(13), inner.size.x * 0.8), Color(fg.lerp(Color.WHITE, 0.3), 0.9))
	_text(ci, Vector2(inner.end.x - _fs(6), inner.position.y + _fs(16)), "×%d" % cockpit.hud.radar.zoom, _fs(13), Color(fg.lerp(Color.WHITE, 0.3), 0.9), _mono, HORIZONTAL_ALIGNMENT_RIGHT, 0)


func _draw_compass(ci: CanvasItem, r: Rect2, player: Player) -> void:
	var deg := fposmod(-rad_to_deg(player.rotation.y), 360.0)
	var c := r.get_center()
	var span := 90.0  # degrees across the tape
	var px_per_deg := r.size.x / span
	var d0 := int(floor((deg - span / 2.0) / 5.0)) * 5
	var names := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
	var d := d0
	while d <= deg + span / 2.0:
		var x := c.x + (d - deg) * px_per_deg
		if x > r.position.x + 2 and x < r.end.x - 2:
			var major := d % 45 == 0
			var tick := r.size.y * (0.35 if major else 0.18)
			ci.draw_line(Vector2(x, r.end.y - 2), Vector2(x, r.end.y - 2 - tick), Color(accent, 0.8 if major else 0.35), 1.5 if major else 1.0)
			if major:
				_text(ci, Vector2(x, r.position.y + r.size.y * 0.5), names[posmod(d, 360)], _fs(12), accent, _font, HORIZONTAL_ALIGNMENT_CENTER, 0)
		d += 5
	ci.draw_line(Vector2(c.x, r.position.y + 2), Vector2(c.x, r.end.y - 2), Color(1, 1, 1, 0.8), 1.5)
	_tag(ci, Vector2(c.x, r.end.y + _fs(14)), "%03d°" % int(deg), _fs(13), accent.lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER, _mono)


func _draw_crosshair(ci: CanvasItem) -> void:
	var c := cockpit.aim_point() if cockpit else view_rect().get_center()   # the aim axis (Cockpit.CLASSIC_SIGHT_ROW)
	var k := get_viewport_rect().size.y / 900.0 * view_scale()
	var col := Color(accent.lightened(0.5), 0.85)
	for dirv in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		ci.draw_line(c + dirv * 6.0 * k, c + dirv * 16.0 * k, Color(0, 0, 0, 0.45), 3.5 * k)
		ci.draw_line(c + dirv * 6.0 * k, c + dirv * 16.0 * k, col, 1.6 * k)
	ci.draw_circle(c, 1.6 * k, col)


func _draw_comm() -> void:
	var r := Rect2(Vector2.ZERO, _comm.size)
	var size := _fs(20)
	var y := r.size.y / 2.0 + size * 0.36
	var tag := "COMM"
	var lit := _msg != "" and fmod(_t, 1.0) < 0.7
	_comm.draw_rect(Rect2(0, r.size.y * 0.3, r.size.y * 0.4, r.size.y * 0.4), Color(1, 0.3, 0.2) if lit else Color(accent, 0.15))
	_text(_comm, Vector2(r.size.y * 0.6, y - size * 0.1), tag, _fs(12), Color(accent, 0.5))
	if _msg == "":
		return
	var x0 := r.size.y * 0.6 + _fs(12) * 3.5
	var w := _font.get_string_size(_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var room := r.size.x - x0 - 8.0
	var off := 0.0
	if w > room:  # hold, scroll, hold
		off = clampf((_msg_t - 1.2) * 90.0 * (size / 20.0), 0.0, w - room)
	_text(_comm, Vector2(x0 - off, y), _msg, size, accent.lightened(0.45))
	if off > 0.0:  # keep the tag clear of the scrolling text
		_comm.draw_rect(Rect2(0, 0, x0 - 4.0, r.size.y), Color(0.01, 0.015, 0.02))
		_comm.draw_rect(Rect2(0, r.size.y * 0.3, r.size.y * 0.4, r.size.y * 0.4), Color(1, 0.3, 0.2) if lit else Color(accent, 0.15))
		_text(_comm, Vector2(r.size.y * 0.6, y - size * 0.1), tag, _fs(12), Color(accent, 0.5))


## The anti-aliasing setting changed (Options): render the frozen set again for a few frames.
func _on_aa_changed() -> void:
	if _sub and _scene:
		_render_frames = 45
		_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
