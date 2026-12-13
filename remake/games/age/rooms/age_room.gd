class_name AgeRoom
extends Control
## An AGE 2D room (a 2D level: backdrop, script-driven ANI layers, clickable hotspots), EMPIRE.EXE segment 0357.
## Both looks (F2, the per-game `[display] cockpit` setting shared with the cockpit: "classic" = original look):
##   * original: EMPIRE.EXE's 320x200 screen emulated on a colour-index buffer in the room's 256-colour palette
##     (its CLT), scaled to fill the window with square pixels ("sharp bilinear", room_classic.gdshader); the
##     room surface (320 x view_height) centred at row 100 - view_height / 2 (0357:0D44 / 0D67), the rest of the
##     screen black; the original pointer (the 2OM pointer's frame 0, still: no cycle in 2D) drawn into the band
##     while VIEW_MODE is on, confined to the band like the mouse driver's limits; no remake overlays.
##   * remake: the room surface alone, Scale4x-smoothed (room_remake.gdshader), letterboxed; the hotspot under
##     the system pointer (or the pad / keyboard focus) is outlined; a remade backdrop, when one exists at
##     `remade_backdrop_path()`, replaces the original backdrop pixels, and the remade sheets
##     (games/age/art/rooms/sheets/) draw the animation layers at its scale (games/age/rooms/make_room_art.py).
## Input: left click = the original's click (first enabled hotspot in index order under the pointer, 0357:10A7);
## right click / pad B = the right button (action 0x46 on the world, 0357:11B0). Keyboard / pad (GE conventions):
## arrows / D-pad / left stick move the focus to the nearest hotspot that way, Tab / Shift+Tab cycle, Enter / E /
## pad A click the focused hotspot (in the original look the pointer moves onto it and clicks). Esc is left to
## the host (menu).
##
## Script interface (for the AGE event VM; see README "AGE 2D rooms"):
##   load_room(level), enter() (fires the entry action A(-999, 99)),
##   anim_start(seq, flags, link) / anim_set / anim_stop / anim_resume (ops 0x33..0x36),
##   set_hotspot(i, on) (op 0x37), set_click_action(code) (op 0x44), signal anim_label_called(link) (flag 8),
##   signal hotspot_activated(index, key, action, triggers), signal world_action(action, triggers).
## Dispatch: with `vm` set, a click calls vm.fire_action(key, action) when it has that method, else
## vm.run_trigger(level, trigger_index) for each matching trigger; without a VM the room runs its own stand-in
## (AgeRoomPreviewVM: animation / hotspot ops only) so the room can be viewed and tested alone.

signal hotspot_activated(index: int, key: int, action: int, triggers: Array)
signal world_action(action: int, triggers: Array)
signal anim_label_called(link: int)
signal look_changed(classic: bool)
signal room_loaded(level: String)

const SW := 320
const SH := 200
## Default click action code ([0x254A] = 99, 0357:06BC); SET_CLICK_ACTION sets var + 50.
const CLICK_ACTION_DEFAULT := 99
## Entry event A(-999, 0x63): the high-detail code (0x62 low detail is not offered, GE decision "detail max").
const ENTRY_ACTION := 0x63
## Right button: A(-999, 0x46).
const RIGHT_ACTION := 0x46
const WORLD_KEY := -999
const LOOK_NAMES := ["modern", "classic", "remade"]
const TOGGLE_KEY := KEY_F2
const REMADE_DIR := "res://games/age/art/rooms/"

var data: AgeRoomData
var level := ""
## Original look on (classic) / remake look.
var classic := false
var look_name := "modern"
## F2 handled here (false when a host's Cockpit owns F2 and calls set_classic).
var handle_f2 := true
## The AGE event VM (null: the stand-in AgeRoomPreviewVM is used).
var vm: Object = null
var preview: AgeRoomPreviewVM
var anims := AgeRoomAnims.new()
var enabled: Array[bool] = []
var click_action := CLICK_ACTION_DEFAULT
## Hotspot outlined in the remake look: the one under the pointer, or the keyboard / pad focus.
var hover := -1
var focus := -1
## The last click / world action sent: {kind, index, key, action, triggers}.
var last_dispatch := {}
var dispatch_count := 0

## Room surface (320 x view_height colour indices) and its animation mask; the classic 320x200 screen.
var surface := PackedByteArray()
var mask := PackedByteArray()
## The shader's mask: the animation pixels still taken from the original surface (pieces without a remade
## sheet); equals `mask` when the room has no remade sheets.
var _shader_mask := PackedByteArray()
var screen := PackedByteArray()
var band_top := 30
## Classic pointer: screen pixel, frame, held buttons. In a 2D room the original draws ONE still sprite: the
## pointer's first frame [0x246e] (0357:0901 puts it in [0x2368], 8x8, hot (4, 4)); its frame cycle and the
## held-button frame run in 0AD9:075A, which 0AD9:0AD7 skips in 2D mode ([0x18E2] = 1).
var pointer_at := Vector2i(160, 100)
var pointer_frame := 0
var _buttons := 0
## The pointer is on: the original's [0x2832] (VIEW_MODE) != 0. The room loader clears it (0357:0CCC) and the
## level script switches it (VIEW_MODE 1 / 2 in the entry triggers, 0 during scripted sequences). While it is 0 the
## room loop draws no pointer and runs no click test (0357:0FD0 / 12D9): clicks, the right button and (remake
## addition) the keyboard / pad click do nothing. A room on its own (viewer, stand-in VM) keeps it on; the host
## (AgeRoomHost) drives it from the runtime.
var pointer_on := true
## 0357:11B0..11F2: one left click per press: the latch [bp-0xF] is set by the click and cleared on any pass
## where the buttons are not exactly "left" (both buttons down = neither click).
var _latch := false

var _bg: ColorRect
var _classic_view: TextureRect
var _remake_view: TextureRect
var _overlay: Control
var _classic_tex: ImageTexture
var _remake_tex: ImageTexture
var _mask_tex: ImageTexture
var _dirty := true
var _hid_cursor := false
var _remade: Texture2D
## Remade animation sheets (art pass, games/age/art/rooms/sheets/<SHEET>.png, RGBA, `remade_scale` x the
## original sheet): slot -> sampler index (0 / 1: room_remake.gdshader's sheet_a / sheet_b). Each composition
## hands the visible pieces (draw order) to the shader as rects (piece_dst in surface UV, piece_src in sheet UV),
## which draws them alpha over the remade backdrop at full resolution, so the animation layers match it; a
## piece whose sheet has no remade version keeps the original pixels (mask). No CPU image work per step.
const MAX_PIECES := 48
var remade_sheets := {}
var remade_scale := 0
var _piece_dst := PackedVector4Array()
var _piece_src := PackedVector4Array()
var _piece_sheet := PackedInt32Array()
## Run on its own (`--room=`): PgUp / PgDn change room, Esc goes back to the game selector.
var standalone := false
## Remake look, level without backdrop (M3_00): outline the empty 3D band with a note (off when a host draws it).
var show_band_placeholder := true


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE


func _ready() -> void:
	_bg = ColorRect.new()
	_bg.color = Color.BLACK
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_remake_view = _make_view(load("res://games/age/rooms/room_remake.gdshader"))
	_classic_view = _make_view(load("res://games/age/rooms/room_classic.gdshader"))
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_init_look()
	if data == null:
		var lv := _cli_room()
		if lv != "":
			standalone = true
			load_room(lv)
			enter()
			for arg in OS.get_cmdline_user_args():
				if arg.begins_with("--focus="):   # screenshots: the keyboard focus on hotspot N ("first")
					var f := focusable()
					var n := arg.substr(8)
					if n == "first" and not f.is_empty():
						set_focus(f[0])
					elif n.is_valid_int() and int(n) in f:
						set_focus(int(n))
			Screenshot.maybe_capture(self, 60)
	_layout.call_deferred()


func _make_view(shader: Shader) -> TextureRect:
	var v := TextureRect.new()
	v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v.stretch_mode = TextureRect.STRETCH_SCALE
	v.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = shader
	v.material = m
	add_child(v)
	return v


## `--room=M6_00` (the scene run on its own: viewer, screenshots). Empty when the host loads the room itself.
func _cli_room() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--room="):
			return a.substr(7)
	return ""


# ------------------------------------------------------------------ loading

## Loads a 2D level (M2_01, M3_00, M5_00, M6_00..04, M9_00). Animation layers all stopped, hotspots as at load,
## click action 99, as 0357:08C4 leaves them; call enter() to fire the entry event.
func load_room(lv: String) -> bool:
	var d := AgeRoomData.load_room(lv)
	if d == null:
		return false
	data = d
	level = lv
	anims = AgeRoomAnims.new()
	anims.setup(data.layers)
	anims.call_label.connect(func(l: int): anim_label_called.emit(l))
	enabled.clear()
	for h in data.hotspots:
		enabled.append(bool(h.enabled_at_load))
	click_action = CLICK_ACTION_DEFAULT
	hover = -1
	focus = -1
	last_dispatch = {}
	band_top = 100 - data.view_height / 2 if data.view_height < SH else 0
	surface.resize(SW * data.view_height)
	mask.resize(SW * data.view_height)
	_shader_mask.resize(SW * data.view_height)
	screen.resize(SW * SH)
	pointer_at = Vector2i(160, 100).clamp(Vector2i(0, band_top), Vector2i(SW - 1, band_top + data.view_height - 1))
	var pal := data.palette_texture()
	_classic_view.material.set_shader_parameter("palette", pal)
	_remake_view.material.set_shader_parameter("palette", pal)
	_remade = null
	var rp := remade_backdrop_path(lv)
	if rp != "":
		_remade = load(rp)
	_remake_view.material.set_shader_parameter("use_remade", _remade != null)
	_remake_view.material.set_shader_parameter("remade", _remade)
	_load_remade_sheets()
	_classic_tex = null
	_remake_tex = null
	_mask_tex = null
	preview = AgeRoomPreviewVM.new(self, data, _state())
	_dirty = true
	_compose()
	_layout()
	room_loaded.emit(lv)
	return true


## The remade animation sheets of the loaded room (only with a remade backdrop; scale = backdrop width / 320).
func _load_remade_sheets() -> void:
	remade_sheets = {}
	remade_scale = 0
	_remake_view.material.set_shader_parameter("piece_count", 0)
	if _remade == null:
		return
	remade_scale = maxi(1, roundi(_remade.get_width() / float(SW)))
	var keys := data.sheets.keys()
	keys.sort()
	for slot in keys:
		var p := "%ssheets/%s.png" % [REMADE_DIR, String(data.sheets[slot].name)]
		if remade_sheets.size() >= 2 or not ResourceLoader.exists(p):
			continue
		var tex := load(p) as Texture2D
		if tex == null or tex.get_width() != SW * remade_scale:
			continue
		var i := remade_sheets.size()
		remade_sheets[slot] = i
		_remake_view.material.set_shader_parameter("sheet_a" if i == 0 else "sheet_b", tex)


## The remade backdrop of a room for the remake look (art pass): `games/age/art/rooms/<level>.png` (any size;
## it is stretched over the room surface, 320 x view_height). "" = none: the original is upscaled.
static func remade_backdrop_path(lv: String) -> String:
	for ext in ["png", "webp", "jpg", "tres"]:
		var p := "%s%s.%s" % [REMADE_DIR, lv, ext]
		if ResourceLoader.exists(p):
			return p
	return ""


func _state() -> Object:
	var g := get_node_or_null("/root/Game")
	if g and g.has_method("state"):
		var s = g.state()
		if s is Object and s.has_method("get_var"):
			return s
	return null


## The room's entry event: action A(-999, 0x63) (0357:0DB9).
func enter() -> void:
	if data == null:
		return
	var trig := data.world_triggers(ENTRY_ACTION)
	_dispatch({"kind": "entry", "index": -1, "key": WORLD_KEY, "action": ENTRY_ACTION, "triggers": trig})


# ------------------------------------------------------------------ script interface (VM ops)

func anim_start(seq: int, p_flags: int, p_link: int) -> void:
	anims.start(seq, p_flags, p_link)
	_dirty = true


func anim_set(seq: int, p_flags: int, p_link: int) -> void:
	anims.set_flags(seq, p_flags, p_link)
	_dirty = true


func anim_stop(seq: int) -> void:
	anims.stop(seq)
	_dirty = true


func anim_resume(seq: int) -> void:
	anims.resume(seq)
	_dirty = true


## Op HOTSPOT i on/off (1631:22B4: the sign of the rect's right edge).
func set_hotspot(i: int, on: bool) -> void:
	if i >= 0 and i < enabled.size():
		enabled[i] = on
		if not on and focus == i:
			focus = -1
		_overlay.queue_redraw()


func hotspot_enabled(i: int) -> bool:
	return i >= 0 and i < enabled.size() and enabled[i]


## The pointer on / off: op VIEW_MODE m ([0x2832] = m; on = m != 0), see `pointer_on`.
func set_pointer_on(on: bool) -> void:
	if on == pointer_on:
		return
	pointer_on = on
	if not on:
		hover = -1
		mouse_default_cursor_shape = Control.CURSOR_ARROW
	_dirty = true
	if _overlay:
		_overlay.queue_redraw()


## Op SET_CLICK_ACTION: [0x254A] = var + 50 (the VM passes the final code).
func set_click_action(code: int) -> void:
	click_action = code


# ------------------------------------------------------------------ clicks and dispatch

## The original's left click at surface pixel `p` (0357:1081..1119): the first enabled hotspot there.
func click_at(p: Vector2i) -> int:
	if data == null:
		return -1
	var i := AgeRoomData.hit(data.hotspots, enabled, p)
	if i >= 0:
		activate(i)
	return i


## Clicks hotspot `i` with the current click action: event action(-(1000 + i), click_action).
func activate(i: int) -> void:
	if data == null or i < 0 or i >= data.hotspots.size():
		return
	var key := -(1000 + i)
	var trig := data.click_triggers(i, click_action)
	_dispatch({"kind": "hotspot", "index": i, "key": key, "action": click_action, "triggers": trig})
	hotspot_activated.emit(i, key, click_action, trig)


## The right button: A(-999, 0x46).
func right_click() -> void:
	if data == null:
		return
	var trig := data.world_triggers(RIGHT_ACTION)
	_dispatch({"kind": "right", "index": -1, "key": WORLD_KEY, "action": RIGHT_ACTION, "triggers": trig})


func _dispatch(d: Dictionary) -> void:
	last_dispatch = d
	dispatch_count += 1
	if d.kind != "hotspot":
		world_action.emit(int(d.action), d.triggers)
	if vm != null:
		if vm.has_method("fire_action"):
			vm.fire_action(int(d.key), int(d.action))
		elif vm.has_method("run_trigger"):
			for t in d.triggers:
				vm.run_trigger(level, int(t))
		return
	for t in d.triggers:
		preview.run_trigger(int(t))


# ------------------------------------------------------------------ looks

func _init_look() -> void:
	var n := "modern"
	var cfg := ConfigFile.new()
	if _has_game() and cfg.load(Game.settings_path()) == OK:
		n = str(cfg.get_value("display", "cockpit", "modern"))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hud=") and a.substr(6) in LOOK_NAMES:
			n = a.substr(6)
	_set_look_name(n, false)


func _has_game() -> bool:
	return get_node_or_null("/root/Game") != null


## Original look on / off (the host's cockpit calls this on its mode change).
func set_classic(on: bool) -> void:
	if on != classic:
		_set_look_name("classic" if on else "modern", false)


## The host's cockpit mode by name ("modern" / "classic" / "remade"); not saved (the cockpit saves it).
func set_look(n: String) -> void:
	_set_look_name(n, false)


func _set_look_name(n: String, save: bool) -> void:
	look_name = n if n in LOOK_NAMES else "modern"
	var was := classic
	classic = look_name == "classic"
	if save and _has_game():
		var cfg := ConfigFile.new()
		cfg.load(Game.settings_path())
		cfg.set_value("display", "cockpit", look_name)
		cfg.save(Game.settings_path())
	_dirty = true
	if is_inside_tree():
		_layout()
		_update_cursor()
	if was != classic:
		look_changed.emit(classic)


## F2: the next of modern / classic / remade, as the cockpit's F2 (saved per game).
func cycle_look() -> void:
	_set_look_name(LOOK_NAMES[(LOOK_NAMES.find(look_name) + 1) % LOOK_NAMES.size()], true)


# ------------------------------------------------------------------ composition

func _process(delta: float) -> void:
	if data == null:
		return
	if anims.advance(delta * 1000.0):
		_dirty = true
	_update_cursor()
	if _dirty:
		_compose()


func _compose() -> void:
	_dirty = false
	if data == null:
		return
	var h := data.view_height
	mask.fill(0)
	_shader_mask.fill(0)
	var hi := not remade_sheets.is_empty() and not classic
	_piece_dst.clear()
	_piece_src.clear()
	_piece_sheet.clear()
	if data.backdrop.is_empty():
		surface.fill(0)
	else:
		# 0357:0F13: the backdrop picture (0, 0)-(319, height - 1) into the room surface, clipped to it
		surface = data.backdrop.slice(0, mini(h, SH) * SW)
		surface.resize(SW * h)
	for v in anims.visible():
		_draw_layer(int(v[0]), int(v[1]), hi)
	if hi:
		var m := _remake_view.material as ShaderMaterial
		var n := _piece_dst.size()
		_piece_dst.resize(MAX_PIECES)
		_piece_src.resize(MAX_PIECES)
		_piece_sheet.resize(MAX_PIECES)
		m.set_shader_parameter("piece_dst", _piece_dst)
		m.set_shader_parameter("piece_src", _piece_src)
		m.set_shader_parameter("piece_sheet", _piece_sheet)
		m.set_shader_parameter("piece_count", n)
	if classic:
		_compose_screen()
		var img := Image.create_from_data(SW, SH, false, Image.FORMAT_R8, screen)
		if _classic_tex == null:
			_classic_tex = ImageTexture.create_from_image(img)
			_classic_view.texture = _classic_tex
		else:
			_classic_tex.update(img)
	else:
		var img := Image.create_from_data(SW, h, false, Image.FORMAT_R8, surface)
		var mimg := Image.create_from_data(SW, h, false, Image.FORMAT_R8, _shader_mask)
		if _remake_tex == null:
			_remake_tex = ImageTexture.create_from_image(img)
			_mask_tex = ImageTexture.create_from_image(mimg)
			_remake_view.texture = _remake_tex
			_remake_view.material.set_shader_parameter("src", _remake_tex)
			_remake_view.material.set_shader_parameter("mask", _mask_tex)
		else:
			_remake_tex.update(img)
			_mask_tex.update(mimg)


## 04B4:0007: every piece of the frame at (x, y) from its sheet rect; colour 0 skipped on transparent layers.
## `hi`: pieces whose sheet has a remade version go to the shader's piece list (drawn from the remade sheet)
## instead of the shader mask; `mask` marks every animation pixel either way.
func _draw_layer(li: int, fi: int, hi := false) -> void:
	var layer: Dictionary = data.layers[li]
	var frames: Array = layer.frames
	if fi < 0 or fi >= frames.size():
		return
	var transparent := int(layer.transparent) != 0
	var h := data.view_height
	for piece in frames[fi]:
		var sheet: Dictionary = data.sheets.get(int(piece[0]), {})
		if sheet.is_empty():
			continue
		var rects: Array = sheet.rects
		var ri := int(piece[1])
		if ri < 0 or ri >= rects.size():
			continue
		var r: Array = rects[ri]
		if int(r[0]) < 0:
			continue
		var px: PackedByteArray = sheet.pixels
		var w := int(r[1]) - int(r[0]) + 1
		var rh := int(r[3]) - int(r[2]) + 1
		var dx := int(piece[2])
		var dy := int(piece[3])
		var remade := hi and remade_sheets.has(int(piece[0])) and _piece_dst.size() < MAX_PIECES
		if remade:
			_piece_dst.append(Vector4(float(dx) / SW, float(dy) / h, float(w) / SW, float(rh) / h))
			_piece_src.append(Vector4(float(r[0]) / SW, float(r[2]) / SH, float(w) / SW, float(rh) / SH))
			_piece_sheet.append(int(remade_sheets[int(piece[0])]))
		for yy in rh:
			var ty := dy + yy
			if ty < 0 or ty >= h:
				continue
			var so := (int(r[2]) + yy) * SW + int(r[0])
			var to := ty * SW
			for xx in w:
				var tx := dx + xx
				if tx < 0 or tx >= SW:
					continue
				var c := px[so + xx]
				if transparent and c == 0:
					continue
				surface[to + tx] = c
				mask[to + tx] = 255
				if not remade:
					_shader_mask[to + tx] = 255


## The classic screen: black, the room surface at band_top, the pointer on top.
func _compose_screen() -> void:
	screen = PackedByteArray()
	screen.resize(band_top * SW)
	screen.append_array(surface.slice(0, mini(data.view_height, SH - band_top) * SW))
	screen.resize(SW * SH)
	if pointer_on:
		_draw_pointer()


## 0357:12E3..139A: the pointer sprite is drawn into the room surface (320 x view_height) before it goes to the
## screen at band_top, so it is clipped to the band (half of it shows on the band's first / last rows).
func _draw_pointer() -> void:
	var ptr := AgeRoomData.pointer()
	if ptr.is_empty():
		return
	var px: PackedByteArray = ptr.frames[pointer_frame]
	var o: Vector2i = pointer_at - ptr.hot
	var lim := _limits()
	for y in 8:
		var sy := o.y + y
		if sy < lim.position.y or sy >= lim.end.y:
			continue
		for x in 8:
			var sx := o.x + x
			if sx < 0 or sx >= SW:
				continue
			var c := px[y * 8 + x]
			if c != 0:
				screen[sy * SW + sx] = c


# ------------------------------------------------------------------ layout and coordinates

func _layout() -> void:
	if not is_inside_tree() or _classic_view == null:
		return
	# the viewport rect, not `size`: a Control under a CanvasLayer can be left at size 0 by its anchors
	var area := get_viewport_rect().size
	var ps := _pixel_scale()
	var px := area * ps
	_classic_view.visible = classic
	_remake_view.visible = not classic
	_overlay.visible = not classic
	if classic:
		var k := maxf(1.0, minf(px.x / SW, px.y / SH))
		var s := Vector2(SW, SH) * k / ps
		_classic_view.size = s
		_classic_view.position = ((area - s) / 2.0 * ps).round() / ps
	else:
		var h := float(data.view_height) if data else 140.0
		var k := minf(px.x / SW, px.y / h)
		var s := Vector2(SW, h) * k / ps
		_remake_view.size = s
		_remake_view.position = ((area - s) / 2.0 * ps).round() / ps
		_overlay.position = _remake_view.position
		_overlay.size = s
		_overlay.queue_redraw()
	_dirty = true


func _pixel_scale() -> float:
	var d := get_node_or_null("/root/Display")
	return d.pixel_scale() if d and d.has_method("pixel_scale") else 1.0


## Window position -> classic screen pixel (0..319, 0..199), unclamped.
func to_screen_px(p: Vector2) -> Vector2i:
	var v := _classic_view
	if v.size.x <= 0:
		return Vector2i(-1, -1)
	return Vector2i(((p - v.position) / v.size * Vector2(SW, SH)).floor())


## Window position -> room surface pixel, in the current look.
func to_surface(p: Vector2) -> Vector2i:
	if classic:
		var s := to_screen_px(p)
		return Vector2i(s.x, s.y - band_top)
	var v := _remake_view
	if v.size.x <= 0 or data == null:
		return Vector2i(-1, -1)
	return Vector2i(((p - v.position) / v.size * Vector2(SW, data.view_height)).floor())


## Surface pixel -> window position (centre of that pixel), in the current look.
func from_surface(p: Vector2i) -> Vector2:
	if classic:
		var v := _classic_view
		return v.position + (Vector2(p.x, p.y + band_top) + Vector2(0.5, 0.5)) * v.size / Vector2(SW, SH)
	var r := _remake_view
	return r.position + (Vector2(p) + Vector2(0.5, 0.5)) * r.size / Vector2(SW, data.view_height)


## The pointer's limits on the classic screen: the band (0357:0D8E -> 0BC7:00FE).
func _limits() -> Rect2i:
	var h := data.view_height if data else SH
	return Rect2i(0, band_top, SW, mini(h, SH - band_top))


# ------------------------------------------------------------------ input

func _gui_input(event: InputEvent) -> void:
	if data == null:
		return
	if event is InputEventMouseMotion:
		_mouse_moved(event.position)
		return
	if event is InputEventMouseButton:
		var bit := 1 if event.button_index == MOUSE_BUTTON_LEFT else (2 if event.button_index == MOUSE_BUTTON_RIGHT else 0)
		if bit == 0:
			return
		_buttons = (_buttons | bit) if event.pressed else (_buttons & ~bit)
		accept_event()
		_mouse_moved(event.position)
		_buttons_changed(bit if event.pressed else 0, event.position)


## The room loop's button test (0357:1081..11F2), run on every change of the buttons: the buttons exactly "left"
## and the latch clear -> the click at the pointer, latch set; exactly "right" (newly pressed) -> A(-999, 0x46);
## anything but "left" clears the latch. So a click is one press (holding does not repeat), both buttons
## down click nothing, and releasing the right button while the left one is still down clicks then. Nothing while
## the pointer is off (VIEW_MODE 0). The original repeats the right button's action on every loop pass while it
## is held (its latch is cleared at once); the one room with a right-button trigger (M6_02, action 0x46) leaves
## the room on it, so one action per press is kept.
func _buttons_changed(pressed_bit: int, at: Vector2) -> void:
	if not pointer_on:
		_latch = _buttons == 1
		return
	if _buttons == 1 and not _latch:
		_latch = true
		if classic:
			click_at(Vector2i(pointer_at.x, pointer_at.y - band_top))
		else:
			click_at(to_surface(at))
	elif _buttons == 2 and pressed_bit == 2:
		right_click()
	if _buttons != 1:
		_latch = false


func _mouse_moved(p: Vector2) -> void:
	focus = -1
	if classic:
		var raw := to_screen_px(p)
		var lim := _limits()
		var c := raw.clamp(lim.position, lim.end - Vector2i.ONE)
		if c != pointer_at:
			pointer_at = c
			_dirty = true
		if raw != c:
			_warp(c)
	else:
		var h := AgeRoomData.hit(data.hotspots, enabled, to_surface(p)) if pointer_on else -1
		if h != hover:
			hover = h
			_overlay.queue_redraw()
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if h >= 0 else Control.CURSOR_ARROW


## The OS pointer put on classic screen pixel `p` (GE's ClassicDialogue._warp: only a focused, foreground window).
func _warp(p: Vector2i) -> void:
	if _classic_view.size.x > 0 and is_inside_tree() and DisplayServer.get_name() != "headless" \
			and DisplayServer.window_is_focused() and not UserPaths.is_background():
		var at := _classic_view.get_global_transform_with_canvas() * ((Vector2(p) + Vector2(0.5, 0.5)) * _classic_view.size / Vector2(SW, SH))
		get_viewport().warp_mouse(at)


## The mouse mode a shown room wants: the OS pointer hidden over the original look's screen (the room draws the
## original pointer there), visible everywhere else. A 2D room is pointer-only in the original, so the room owns
## the mode while it is shown and the tree runs (menus, the message log and the yes / no question pause the tree
## and set their own): a capture left over from the 3D levels' mouse look (entering through a door, the arrival,
## a load), or set by a menu or the docs computer on closing, is undone on the next frame. User bug 2026-10-13:
## "no pointer in the bar" (the 3D level's capture stayed on).
func wanted_mouse_mode() -> Input.MouseMode:
	var over := classic and _classic_view != null and _classic_view.get_global_rect().has_point(get_global_mouse_position())
	return Input.MOUSE_MODE_HIDDEN if over else Input.MOUSE_MODE_VISIBLE


func _update_cursor() -> void:
	if not is_visible_in_tree() or not can_process():
		return
	var mode := wanted_mouse_mode()
	_hid_cursor = mode == Input.MOUSE_MODE_HIDDEN
	var d := get_node_or_null("/root/Display")
	var asked: int = d.wanted_mouse if d and "wanted_mouse" in d else Input.mouse_mode
	var real_off := DisplayServer.get_name() != "headless" and not UserPaths.is_background() and Input.mouse_mode != mode
	if asked != mode or real_off:
		if d and d.has_method("mouse"):
			d.mouse(mode)
		else:
			Input.mouse_mode = mode


func _exit_tree() -> void:
	if _hid_cursor:
		_hid_cursor = false
		var d := get_node_or_null("/root/Display")
		if d and "wanted_mouse" in d:
			if d.wanted_mouse == Input.MOUSE_MODE_HIDDEN:   # (a new 3D level may have captured it already)
				d.mouse(Input.MOUSE_MODE_VISIBLE)
		elif Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if data == null:
		return
	if handle_f2 and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == TOGGLE_KEY:
		cycle_look()
		get_viewport().set_input_as_handled()
		return
	if event.is_echo():
		return
	if standalone and event is InputEventKey and event.pressed and event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		if event.keycode == KEY_ESCAPE:
			if _has_game():
				Game.to_selector()
			else:
				get_tree().quit()
			return
		var ls := AgeRoomData.levels()
		load_room(ls[(ls.find(level) + (1 if event.keycode == KEY_PAGEDOWN else -1) + ls.size()) % ls.size()])
		enter()
		return
	if event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev"):
		cycle_focus(-1 if event.is_action_pressed("ui_focus_prev") else 1)
		get_viewport().set_input_as_handled()
		return
	var dirs := {"ui_left": Vector2.LEFT, "ui_right": Vector2.RIGHT, "ui_up": Vector2.UP, "ui_down": Vector2.DOWN}
	for a in dirs:
		if event.is_action_pressed(a):
			move_focus(dirs[a])
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact")):
		press_focus()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		if pointer_on:
			right_click()
		get_viewport().set_input_as_handled()


## Hotspots the pointer can reach: enabled, with at least one pixel not covered by an earlier enabled hotspot.
func focusable() -> Array:
	var out: Array = []
	if data == null:
		return out
	for i in data.hotspots.size():
		if enabled[i] and focus_point(i).x >= 0:
			out.append(i)
	return out


## A surface pixel where a click reaches hotspot `i`: its centre when that is not covered by an earlier enabled
## hotspot, else the free pixel nearest the centre; (-1, -1) when none.
func focus_point(i: int) -> Vector2i:
	var r: Array = data.hotspots[i].rect_lrtb
	var l := int(r[0])
	var rr := mini(int(r[1]), SW - 1)
	var t := int(r[2])
	var b := mini(int(r[3]), data.view_height - 1)
	if not enabled[i] or rr < l or b < t:
		return Vector2i(-1, -1)
	var c := Vector2i((l + rr) / 2, (t + b) / 2)
	if AgeRoomData.hit(data.hotspots, enabled, c) == i:
		return c
	var best := Vector2i(-1, -1)
	var bd := 1 << 30
	for y in range(t, b + 1):
		for x in range(l, rr + 1):
			var p := Vector2i(x, y)
			var dd := (p - c).length_squared()
			if dd < bd and AgeRoomData.hit(data.hotspots, enabled, p) == i:
				bd = dd
				best = p
	return best


func cycle_focus(step: int) -> void:
	var f := focusable()
	if f.is_empty():
		return
	var cur := f.find(focus if focus >= 0 else hover)
	var n: int
	if cur < 0:
		n = f[0] if step > 0 else f[f.size() - 1]
	else:
		n = f[(cur + step + f.size()) % f.size()]
	set_focus(n)


## Moves the focus to the nearest reachable hotspot in direction `dir` (from the focus, or the pointer).
func move_focus(dir: Vector2) -> void:
	var f := focusable()
	if f.is_empty():
		return
	var from: Vector2
	if focus >= 0:
		from = Vector2(focus_point(focus))
	elif classic:
		from = Vector2(pointer_at.x, pointer_at.y - band_top)
	else:
		from = Vector2(SW / 2.0, data.view_height / 2.0)
	var best := -1
	var bs := INF
	for i in f:
		if i == focus:
			continue
		var d := Vector2(focus_point(i)) - from
		var along := d.dot(dir)
		if along <= 0.5:
			continue
		var across := absf(d.cross(dir))
		var score := along + across * 2.0
		if score < bs:
			bs = score
			best = i
	if best < 0 and focus < 0:
		best = f[0]
	if best >= 0:
		set_focus(best)


func set_focus(i: int) -> void:
	focus = i
	hover = -1
	if classic and i >= 0:
		var p := focus_point(i)
		pointer_at = Vector2i(p.x, p.y + band_top)
		_warp(pointer_at)
		_dirty = true
	_overlay.queue_redraw()


## Enter / A: a click on the focused hotspot (the original look clicks at the pointer, which is on it).
func press_focus() -> void:
	if not pointer_on:
		return   # VIEW_MODE 0: the room loop runs no click test
	if classic:
		click_at(Vector2i(pointer_at.x, pointer_at.y - band_top))
	elif focus >= 0:
		activate(focus)
	elif hover >= 0:
		activate(hover)


## True when the level has no backdrop (M3_00): the original draws the level's 3D world in the band
## (0357:0F49 -> 1DEE:1176), which is the host's job; band_rect() says where.
func needs_3d_band() -> bool:
	return data != null and data.backdrop.is_empty()


## The room band in this Control's coordinates, in the current look (the classic screen's rows band_top..).
func band_rect() -> Rect2:
	if data == null:
		return Rect2()
	var a := from_surface(Vector2i.ZERO) - Vector2(0.5, 0.5) * _px_size()
	var b := from_surface(Vector2i(SW - 1, data.view_height - 1)) + Vector2(0.5, 0.5) * _px_size()
	return Rect2(a, b - a)


func _px_size() -> Vector2:
	return _classic_view.size / Vector2(SW, SH) if classic else _remake_view.size / Vector2(SW, data.view_height)


# ------------------------------------------------------------------ remake overlay

func _draw_overlay() -> void:
	if classic or data == null:
		return
	if needs_3d_band() and show_band_placeholder:
		var font := get_theme_default_font()
		var t := "%s: the level's 3D world is drawn in this band" % level
		var fs := maxi(12, int(_overlay.size.y / 24.0))
		_overlay.draw_rect(Rect2(Vector2.ZERO, _overlay.size), Color(0.35, 0.45, 0.6, 0.35), false, 2.0)
		var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_overlay.draw_string(font, Vector2((_overlay.size.x - w) / 2.0, _overlay.size.y / 2.0), t,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.6, 0.7, 0.85, 0.8))
	var i := focus if focus >= 0 else hover
	if i < 0 or i >= data.hotspots.size() or not enabled[i]:
		return
	var r: Array = data.hotspots[i].rect_lrtb
	var k := _overlay.size / Vector2(SW, data.view_height)
	var rect := Rect2(Vector2(int(r[0]), int(r[2])) * k, Vector2(int(r[1]) - int(r[0]) + 1, int(r[3]) - int(r[2]) + 1) * k)
	rect = rect.intersection(Rect2(Vector2.ZERO, _overlay.size))
	var glow := Color(1.0, 0.82, 0.45)
	_overlay.draw_rect(rect, Color(glow, 0.10), true)
	for w in [6.0, 3.0]:
		_overlay.draw_rect(rect.grow(w * 0.5), Color(glow, 0.10), false, w)
	_overlay.draw_rect(rect, Color(glow, 0.85), false, 1.5)
