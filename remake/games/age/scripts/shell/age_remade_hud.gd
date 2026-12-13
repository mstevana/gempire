class_name AgeRemadeHud
extends Control
## AGE cockpit mode "remade" (the remake look's cockpit): the original 2OMPTEUR layout redesigned at full
## resolution in the gritty style of GE's remade cockpit. The 3D set (AgeRemadeScene) lives in its own world
## and is rendered into a transparent SubViewport only when it changes (build, resize, area); the readouts are
## 2D, drawn exactly over the housings: compass, thermometer / oxygen / combat dose / survival gauges with
## their counter lamps, the comm strip (message / monologue line with its speaker), the clock dial (remake
## addition: time of day and day / night from AgeState.clock), the heading-up radar, the preselected objects,
## the button bank's key caps, the stasis-screen double gauge (screen / weapon power), the selector screen
## with the active state, and the info line. The selector and the preselected objects show the item's remade
## art turning slowly (AgeItemView, the classic dashboard's 3D object views in the remake look). Hotspots (pointer mode) are the 34 HELP.RXY regions' housings,
## in the same order as the classic dashboard (AgeShell.HOTSPOT_ACTIONS).

## Layout in screen half-heights from the centre, y down (|x| <= 1.33 fits 4:3).
const VIEW := Rect2(-2.4, -0.74, 4.8, 1.04)
const COMM := Rect2(-0.88, -0.855, 1.76, 0.065)
const COMPASS := Rect2(-1.32, -0.97, 0.3, 0.085)
const CLOCK := Rect2(1.04, -0.97, 0.3, 0.085)
const HEAT := Rect2(-0.875, -0.975, 0.34, 0.035)
const OXYGEN := Rect2(-0.325, -0.975, 0.36, 0.035)
const COMBAT := Rect2(0.155, -0.975, 0.78, 0.035)
const SURVIVAL := Rect2(-0.875, -0.925, 1.81, 0.035)
## counter lamps: cold, heat, oxygen, combat dose, survival (HELP.RXY 1, 3, 4, 6, 8)
const COUNTERS := [Rect2(-0.955, -0.975, 0.04, 0.035), Rect2(-0.495, -0.975, 0.04, 0.035),
	Rect2(-0.405, -0.975, 0.04, 0.035), Rect2(0.075, -0.975, 0.04, 0.035), Rect2(-0.955, -0.925, 0.04, 0.035)]
const RADAR := Rect2(-1.24, 0.42, 0.52, 0.46)
const PRE := [Rect2(-0.25, 0.40, 0.2, 0.15), Rect2(0.05, 0.40, 0.2, 0.15)]
## missile, inventory, menu / outside view, documentation, communication (the original's 2 x 3 bank)
const BUTTONS := [Rect2(-0.25, 0.62, 0.14, 0.11), Rect2(-0.07, 0.62, 0.14, 0.11), Rect2(0.11, 0.62, 0.14, 0.11),
	Rect2(-0.25, 0.77, 0.14, 0.11), Rect2(-0.07, 0.77, 0.14, 0.11), Rect2(0.11, 0.77, 0.14, 0.11)]
const BUTTON_LABELS := ["MISSILE", "INVENT.", "MENU", "OUTSIDE", "DOCS", "COMM"]
const STASIS := Rect2(0.36, 0.56, 0.1, 0.28)
## screen +, power -, screen -, power + (HELP.RXY 26, 28, 27, 29)
const STASIS_BUTTONS := [Rect2(0.33, 0.47, 0.07, 0.06), Rect2(0.42, 0.47, 0.07, 0.06),
	Rect2(0.33, 0.87, 0.07, 0.06), Rect2(0.42, 0.87, 0.07, 0.06)]
const EMPTY := Rect2(0.56, 0.44, 0.1, 0.1)
const THROW := Rect2(0.56, 0.58, 0.1, 0.1)
const SELECTOR := Rect2(0.72, 0.42, 0.52, 0.34)
const INFO := Rect2(0.72, 0.81, 0.52, 0.07)
const MIN_HALF_WIDTH := 1.42

var hud_state: AgeHudState
var host: Node
var accent := Color(1.0, 0.66, 0.26)
var area := 1
var pointer := false
var hover := -1
var _sub: SubViewport
var _scene: AgeRemadeScene
var _render: TextureRect
var _glass: ColorRect
var _screens: Array[ColorRect] = []
## The selector's and the preselected objects' 3D views (0 selector, 1 / 2 preselected).
var item_views: Array[AgeItemView] = []
var _ui: Control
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
	_render.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_render.stretch_mode = TextureRect.STRETCH_SCALE
	_render.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(_render)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/cockpit_screen.gdshader")
	for i in 4:
		var s := ColorRect.new()
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.material = sm
		add_child(s)
		_screens.append(s)
	for k in 3:
		var iv := AgeItemView.new()
		iv.name = "ItemView%d" % k
		iv.setup_remade(Vector2i(64, 64))
		add_child(iv)
		item_views.append(iv)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.draw.connect(_draw_ui)
	add_child(_ui)
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Roboto Condensed", "Arial Narrow", "Sans-Serif"])
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_font = f
	var m := SystemFont.new()
	m.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Menlo", "Monospace"])
	_mono = m
	get_viewport().size_changed.connect(layout)
	layout.call_deferred()


func view_scale() -> float:
	var vp := get_viewport_rect().size
	return minf(1.0, vp.x / maxf(vp.y, 1.0) / MIN_HALF_WIDTH)


func sp(p: Vector2) -> Vector2:
	var vp := get_viewport_rect().size
	return vp / 2.0 + p * vp.y / 2.0 * view_scale()


func sr(r: Rect2) -> Rect2:
	return Rect2(sp(r.position), r.size * get_viewport_rect().size.y / 2.0 * view_scale())


func view_rect() -> Rect2:
	return sr(VIEW).intersection(get_viewport_rect())


func _lamp_rect(left: bool) -> Rect2:
	var c := Vector2(COMM.position.x - 0.045 if left else COMM.end.x + 0.045, COMM.get_center().y)
	return Rect2(c - Vector2(0.025, 0.025), Vector2(0.05, 0.05))


## The housings of the 34 HELP.RXY regions (same order as the original dashboard), in screen pixels.
func hotspots() -> Array:
	var heat_lamps: Array = COUNTERS
	return [sr(COMPASS), sr(heat_lamps[0]), sr(HEAT), sr(heat_lamps[1]), sr(heat_lamps[2]), sr(OXYGEN),
		sr(heat_lamps[3]), sr(COMBAT), sr(heat_lamps[4]), sr(SURVIVAL), sr(_lamp_rect(true)), sr(_lamp_rect(false)),
		sr(COMM), view_rect(), sr(RADAR), sr(PRE[0]), sr(PRE[1]), sr(SELECTOR), sr(EMPTY), sr(THROW),
		sr(BUTTONS[0]), sr(BUTTONS[1]), sr(BUTTONS[2]), sr(BUTTONS[3]), sr(BUTTONS[4]), sr(BUTTONS[5]),
		sr(STASIS_BUTTONS[0]), sr(STASIS_BUTTONS[2]), sr(STASIS_BUTTONS[1]), sr(STASIS_BUTTONS[3]),
		sr(Rect2(STASIS.position, Vector2(STASIS.size.x / 2.0, STASIS.size.y))),
		sr(Rect2(STASIS.position + Vector2(STASIS.size.x / 2.0, 0), Vector2(STASIS.size.x / 2.0, STASIS.size.y))),
		sr(INFO), Rect2()]


func layout() -> void:
	if _glass == null or not is_inside_tree():
		return
	_glass.position = view_rect().position
	_glass.size = view_rect().size
	var rs := [RADAR, SELECTOR, COMM, INFO]
	for i in _screens.size():
		var r := sr(rs[i])
		_screens[i].position = r.position
		_screens[i].size = r.size
	var d := get_node_or_null("/root/Display")
	var ps: float = d.pixel_scale() if d and d.has_method("pixel_scale") else 1.0
	for k in item_views.size():
		var r := _item_rect(k)
		item_views[k].position = r.position
		item_views[k].size = r.size
		item_views[k].setup_remade(Vector2i((r.size * ps).round()))
	if visible:
		_ensure_render()
	_ui.queue_redraw()


## Where an item view sits: the selector screen above its name line, a preselected housing below its caption.
func _item_rect(k: int) -> Rect2:
	var r := sr(SELECTOR if k == 0 else PRE[k - 1])
	var top := r.size.y * (0.14 if k == 0 else 0.22)
	var bottom := r.size.y * (0.2 if k == 0 else 0.3)
	return Rect2(r.position + Vector2(0, top), Vector2(r.size.x, maxf(r.size.y - top - bottom, 1.0)))


## Builds the 3D set now even while hidden (no stall at the first F2 to this mode).
func prebuild() -> void:
	_ensure_render()


func _ensure_render() -> void:
	var d := get_node_or_null("/root/Display")
	var ps: float = d.pixel_scale() if d and d.has_method("pixel_scale") else 1.0
	var vp := Vector2i((get_viewport_rect().size * ps).round())
	_render.position = Vector2.ZERO
	_render.size = get_viewport_rect().size
	var key := [area, vp]
	if key == _built_for or vp.x <= 0 or vp.y <= 0:
		return
	var rebuild: bool = _built_for.is_empty() or _built_for[0] != area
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
		_scene = AgeRemadeScene.new()
		_sub.add_child(_scene)
		_scene.build(area)
		_scene.camera.make_current()
		accent = AgeRemadeScene.colours(area)[1]
		var col := Color(accent, 1.0)
		(_screens[0].material as ShaderMaterial).set_shader_parameter("glow", col)
		(_glass.material as ShaderMaterial).set_shader_parameter("tint", col.lerp(Color(0.7, 0.65, 0.6), 0.5))
	_sub.size = vp
	_scene.camera.fov = rad_to_deg(2.0 * atan(_scene.T / view_scale()))
	_render_frames = 45
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func set_area(a: int) -> void:
	if a != area:
		area = a
		if visible:
			_ensure_render()


func _process(delta: float) -> void:
	if _render_frames > 0:
		_render_frames -= 1
		if _render_frames == 0 and _sub:
			_sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not visible or hud_state == null:
		return
	_ensure_render()
	_t += delta
	if hud_state.message != _msg:
		_msg = hud_state.message
		_msg_t = 0.0
	_msg_t += delta
	var items := [hud_state.selector, hud_state.pre1, hud_state.pre2]
	for k in item_views.size():
		item_views[k].visible = item_views[k].show_model(AgeHudState.item_model(int(items[k])))
	_ui.queue_redraw()


# ------------------------------------------------------------------ readouts

func _fs(k: float) -> int:
	return maxi(8, int(get_viewport_rect().size.y / 900.0 * view_scale() * k))


func _text(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := font if font else _font
	if align != HORIZONTAL_ALIGNMENT_LEFT:
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		pos.x -= w / 2.0 if align == HORIZONTAL_ALIGNMENT_CENTER else w
	ci.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _fit(text: String, size: int, width: float) -> int:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return size if w <= width else maxi(6, int(size * width / w))


func _segments(ci: CanvasItem, r: Rect2, f: float, col: Color, n: int) -> void:
	ci.draw_rect(r, Color(0, 0, 0, 0.55))
	var gap := maxf(1.0, r.size.x / n * 0.22)
	var w := (r.size.x - gap * (n + 1)) / n
	var lit := roundi(clampf(f, 0.0, 1.0) * n)
	for i in n:
		var x := r.position.x + gap + i * (w + gap)
		ci.draw_rect(Rect2(x, r.position.y + gap, w, r.size.y - gap * 2.0), col if i < lit else Color(col, 0.08))


func _lamp(ci: CanvasItem, r: Rect2, col: Color, on: bool) -> void:
	var c := r.get_center()
	var rad := minf(r.size.x, r.size.y) * 0.32
	if on:
		ci.draw_circle(c, rad * 1.9, Color(col, 0.18))
	ci.draw_circle(c, rad, col if on else Color(col, 0.18))


func _draw_ui() -> void:
	var s := hud_state
	if s == null:
		return
	var ci := _ui
	var blink := fmod(_t, 1.0) < 0.5
	var red := Color(1.0, 0.32, 0.2)
	var blue := Color(0.4, 0.62, 1.0)
	var green := Color(0.4, 1.0, 0.5)
	var dim := Color(accent, 0.45)
	# thermometer: centred on the ideal 10, a cursor that runs red (hot) or blue (cold)
	var h := sr(HEAT)
	ci.draw_rect(h, Color(0, 0, 0, 0.6))
	var mid := h.position.x + h.size.x / 2.0
	var x := h.position.x + h.size.x * float(s.heat) / AgeHudState.HEAT_MAX
	var band_l := h.position.x + h.size.x * AgeHudState.HEAT_LOW / float(AgeHudState.HEAT_MAX)
	var band_r := h.position.x + h.size.x * AgeHudState.HEAT_HIGH / float(AgeHudState.HEAT_MAX)
	ci.draw_rect(Rect2(band_l, h.position.y, band_r - band_l, h.size.y), Color(green, 0.12))
	ci.draw_rect(Rect2(minf(mid, x), h.position.y + 2, absf(x - mid), h.size.y - 4), red if x > mid else blue)
	ci.draw_line(Vector2(x, h.position.y - 2), Vector2(x, h.end.y + 2), Color.WHITE, 2.0)
	_label(ci, h, "HEAT %d" % s.heat)
	_segments(ci, sr(OXYGEN), float(s.oxygen) / AgeHudState.OXYGEN_MAX, blue, 20)
	_label(ci, sr(OXYGEN), "O2 %d" % s.oxygen)
	_segments(ci, sr(COMBAT), float(s.combat) / AgeHudState.COMBAT_MAX, red.lerp(accent, 0.3), 40)
	_label(ci, sr(COMBAT), "COMBAT DOSE %d" % s.combat)
	_segments(ci, sr(SURVIVAL), float(s.survival) / AgeHudState.SURVIVAL_MAX, green, 54)
	_text(ci, Vector2(sr(SURVIVAL).end.x, sr(SURVIVAL).end.y + _fs(12)), "SURVIVAL %d" % s.survival, _fs(11), Color(green, 0.85), _mono, HORIZONTAL_ALIGNMENT_RIGHT)
	# counter lamps
	_lamp(ci, sr(COUNTERS[0]), blue, s.heat < AgeHudState.HEAT_LOW and blink or s.heat >= AgeHudState.HEAT_LOW)
	_lamp(ci, sr(COUNTERS[1]), red, s.heat > AgeHudState.HEAT_HIGH and blink or s.heat <= AgeHudState.HEAT_HIGH)
	_lamp(ci, sr(COUNTERS[2]), blue, s.oxygen >= AgeHudState.OXYGEN_LOW or blink)
	_lamp(ci, sr(COUNTERS[3]), red.lerp(accent, 0.3), s.combat >= AgeHudState.COMBAT_LOW or blink)
	_lamp(ci, sr(COUNTERS[4]), green, s.survival >= AgeHudState.SURVIVAL_LOW or blink)
	_draw_compass(ci, sr(COMPASS), s.heading)
	_draw_clock(ci, sr(CLOCK), s.clock, s.night)
	_draw_comm(ci, sr(COMM), blink)
	_lamp(ci, sr(_lamp_rect(true)), Color(0.3, 0.9, 0.9), s.messages_waiting > 0 and blink)
	_lamp(ci, sr(_lamp_rect(false)), Color(0.3, 0.9, 0.9), s.messages_waiting > 0 and blink)
	_draw_radar(ci, sr(RADAR))
	# preselected objects and the selector
	for k in 2:
		var r := sr(PRE[k])
		var n := AgeHudState.item_name(s.pre1 if k == 0 else s.pre2)
		_text(ci, Vector2(r.get_center().x, r.position.y + _fs(13)), "PRESET %d" % (k + 1), _fs(9), dim, _font, HORIZONTAL_ALIGNMENT_CENTER)
		if n != "":
			_text(ci, Vector2(r.get_center().x, r.end.y - _fs(4)), n, _fit(n, _fs(14), r.size.x * 0.9), accent.lightened(0.3), _font, HORIZONTAL_ALIGNMENT_CENTER)
	var sel := sr(SELECTOR)
	var name := AgeHudState.item_name(s.selector)
	var state_txt: String = ["OFF", "TOOL ON", "WEAPON ARMED"][clampi(s.active, 0, 2)] if s.selector >= 0 else "EMPTY"
	_text(ci, sel.position + Vector2(_fs(8), _fs(18)), "SELECTOR", _fs(12), dim)
	_text(ci, Vector2(sel.end.x - _fs(8), sel.position.y + _fs(18)), state_txt, _fs(12),
		(green if s.active == 1 else red) if s.active > 0 else dim, _font, HORIZONTAL_ALIGNMENT_RIGHT)
	if name != "":
		_text(ci, Vector2(sel.get_center().x, sel.end.y - _fs(8)), name, _fit(name, _fs(22), sel.size.x * 0.9), accent.lightened(0.4), _font, HORIZONTAL_ALIGNMENT_CENTER)
	var inf := sr(INFO)
	if s.info != "":
		_text(ci, Vector2(inf.get_center().x, inf.get_center().y + _fs(5)), s.info, _fit(s.info, _fs(14), inf.size.x * 0.94), accent.lightened(0.2), _font, HORIZONTAL_ALIGNMENT_CENTER)
	# stasis screen: blue screen level (left), red weapon power (right)
	var st := sr(STASIS)
	var half := Rect2(st.position, Vector2(st.size.x / 2.0, st.size.y))
	_vbar(ci, half, float(s.screen) / AgeHudState.SCREEN_MAX, blue)
	_vbar(ci, Rect2(st.position + Vector2(st.size.x / 2.0, 0), half.size), float(s.power()) / AgeHudState.SCREEN_MAX, red)
	_text(ci, Vector2(st.get_center().x, st.end.y + _fs(13)), "%d / %d" % [s.screen, s.power()], _fs(10), Color(accent, 0.8), _mono, HORIZONTAL_ALIGNMENT_CENTER)
	for i in 4:
		var b := sr(STASIS_BUTTONS[i])
		_text(ci, Vector2(b.get_center().x, b.get_center().y + _fs(6)), ["+", "-", "-", "+"][i], _fs(16), [blue, red, blue, red][i], _font, HORIZONTAL_ALIGNMENT_CENTER)
	# button bank key caps
	for i in 6:
		var b := sr(BUTTONS[i])
		_text(ci, Vector2(b.get_center().x, b.get_center().y + _fs(4)), BUTTON_LABELS[i], _fit(BUTTON_LABELS[i], _fs(11), b.size.x * 0.86), accent, _font, HORIZONTAL_ALIGNMENT_CENTER)
	for b in [[EMPTY, "EMPTY"], [THROW, "THROW"]]:
		var r := sr(b[0])
		_text(ci, Vector2(r.get_center().x, r.get_center().y + _fs(4)), b[1], _fit(b[1], _fs(10), r.size.x * 0.86), accent, _font, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_crosshair(ci)
	if pointer and hover >= 0:
		var hs := hotspots()
		if hover < hs.size() and hover != 13:
			ci.draw_rect(hs[hover], Color(1.0, 0.85, 0.3, 0.9), false, 2.0)


## A gauge's name and value on a dark tag at the gauge's right end (the header has no room above the wells).
func _label(ci: CanvasItem, r: Rect2, t: String) -> void:
	var size := _fs(10)
	var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var box := Rect2(r.end.x - w - size * 0.8, r.position.y + 1, w + size * 0.6, r.size.y - 2)
	ci.draw_rect(box, Color(0, 0, 0, 0.78))
	ci.draw_string(_font, Vector2(box.position.x + size * 0.3, box.get_center().y + size * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(accent, 0.95))


func _vbar(ci: CanvasItem, r: Rect2, f: float, col: Color) -> void:
	ci.draw_rect(r.grow(-1.0), Color(0, 0, 0, 0.6))
	var n := 19
	var gap := maxf(1.0, r.size.y / n * 0.2)
	var hh := (r.size.y - gap * (n + 1)) / n
	var lit := roundi(clampf(f, 0.0, 1.0) * n)
	for i in n:
		var y := r.end.y - gap - (i + 1) * (hh + gap) + gap
		ci.draw_rect(Rect2(r.position.x + gap * 2.0, y, r.size.x - gap * 4.0, hh), col if i < lit else Color(col, 0.07))


func _draw_compass(ci: CanvasItem, r: Rect2, deg: float) -> void:
	var c := r.get_center()
	var span := 90.0
	var ppd := r.size.x / span
	var names := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
	var d := int(floor((deg - span / 2.0) / 5.0)) * 5
	while d <= deg + span / 2.0:
		var x := c.x + (d - deg) * ppd
		if x > r.position.x + 2 and x < r.end.x - 2:
			var major := posmod(d, 45) == 0
			ci.draw_line(Vector2(x, r.end.y - 2), Vector2(x, r.end.y - 2 - r.size.y * (0.35 if major else 0.18)), Color(accent, 0.8 if major else 0.35), 1.5 if major else 1.0)
			if major:
				_text(ci, Vector2(x, r.position.y + r.size.y * 0.5), names[posmod(d, 360)], _fs(11), accent, _font, HORIZONTAL_ALIGNMENT_CENTER)
		d += 5
	ci.draw_line(Vector2(c.x, r.position.y + 2), Vector2(c.x, r.end.y - 2), Color(1, 1, 1, 0.8), 1.5)
	_text(ci, Vector2(c.x, r.end.y + _fs(13)), "%03d°" % int(deg), _fs(12), accent.lightened(0.3), _mono, HORIZONTAL_ALIGNMENT_CENTER)


## Remake addition: the time of day (AgeState.clock 0..359, noon at 90: 24 h per 360 steps) with a sun / moon
## and the night weight as the dial's dusk shade.
func _draw_clock(ci: CanvasItem, r: Rect2, clock: int, night: int) -> void:
	var minutes := posmod(int(round((clock - 90) * 4.0)) + 12 * 60, 24 * 60)
	var nf := clampf(night / 32.0, 0.0, 1.0)
	ci.draw_rect(r.grow(-2.0), Color(0.15, 0.3, 0.5).lerp(Color(0.05, 0.03, 0.12), nf) * Color(1, 1, 1, 0.55))
	var c := Vector2(r.position.x + r.size.y * 0.55, r.get_center().y)
	var rad := r.size.y * 0.3
	if nf < 0.5:
		ci.draw_circle(c, rad, Color(1.0, 0.85, 0.4))
	else:
		ci.draw_circle(c, rad, Color(0.85, 0.88, 1.0))
		ci.draw_circle(c + Vector2(rad * 0.45, -rad * 0.2), rad * 0.85, Color(0.05, 0.04, 0.1))
	_text(ci, Vector2(r.end.x - _fs(6), r.get_center().y + _fs(6)), "%02d:%02d" % [minutes / 60, minutes % 60], _fs(16), accent.lightened(0.3), _mono, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_comm(ci: CanvasItem, r: Rect2, _blink: bool) -> void:
	var s := hud_state
	if _msg == "":
		return
	var size := _fs(18)
	var y := r.get_center().y + size * 0.36
	var tag := ""
	var col := accent.lightened(0.45)
	match s.speaker:
		"npc": tag = "»"
		"computer": tag = "CPU"; col = Color(0.55, 0.95, 1.0)
		"computer_alert": tag = "ALERT"; col = Color(1.0, 0.45, 0.35)
	var x0 := r.position.x + _fs(10)
	if tag != "":
		_text(ci, Vector2(x0, y), tag, _fs(12), Color(col, 0.7))
		x0 += _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12)).x + _fs(8)
	var room := r.end.x - x0 - 8.0
	var w := _font.get_string_size(_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var sz := size if w <= room else maxi(9, int(size * room / w))
	_text(ci, Vector2(x0, y), _msg, sz, col)


## Radar: the shared dot list (heading-up, original units), range rings, the player at the centre.
func _draw_radar(ci: CanvasItem, r: Rect2) -> void:
	var inner := r.grow(-r.size.y * 0.05)
	var c := inner.get_center()
	for k in [0.33, 0.66, 1.0]:
		ci.draw_arc(c, inner.size.y * 0.5 * k, 0, TAU, 64, Color(accent, 0.12), 1.0)
	ci.draw_line(Vector2(inner.position.x, c.y), Vector2(inner.end.x, c.y), Color(accent, 0.08))
	ci.draw_line(Vector2(c.x, inner.position.y), Vector2(c.x, inner.end.y), Color(accent, 0.08))
	if not hud_state.radar_on:
		_text(ci, Vector2(c.x, c.y + _fs(6)), "RADAR OFF", _fs(14), Color(accent, 0.4), _font, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var px_per_unit := inner.size.y * 0.5 / (AgeShell.RADAR_UNITS_PER_PX * 25.0)
	var cols := {1: Color(1.0, 0.35, 0.3), 2: Color(0.4, 1.0, 0.5), 3: Color(0.45, 0.65, 1.0)}
	for d in hud_state.radar:
		var p := c + Vector2(float(d.get("x", 0)), -float(d.get("z", 0))) * px_per_unit
		if inner.has_point(p):
			var col: Color = cols.get(int(d.get("colour", 3)), Color.WHITE)
			ci.draw_circle(p, maxf(2.0, inner.size.y * 0.018), col)
	ci.draw_circle(c, maxf(2.5, inner.size.y * 0.022), Color(1.0, 0.3, 0.25))
	_text(ci, inner.position + Vector2(_fs(6), _fs(14)), "%d" % hud_state.radar.size(), _fs(11), Color(accent, 0.6), _mono)


func _draw_crosshair(ci: CanvasItem) -> void:
	var c := view_rect().get_center()
	var k := get_viewport_rect().size.y / 900.0 * view_scale()
	var col := Color(accent.lightened(0.5), 0.85)
	for dirv in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		ci.draw_line(c + dirv * 6.0 * k, c + dirv * 16.0 * k, Color(0, 0, 0, 0.45), 3.5 * k)
		ci.draw_line(c + dirv * 6.0 * k, c + dirv * 16.0 * k, col, 1.6 * k)
	ci.draw_circle(c, 1.6 * k, col)


## The anti-aliasing setting changed (Options): render the frozen set again for a few frames.
func _on_aa_changed() -> void:
	if _sub and _scene:
		_render_frames = 45
		_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
