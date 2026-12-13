class_name ClassicCockpit
extends Control
## Cockpit mode "classic": the original EMPFD.CMP frame (320x200, per-planet palette) shown at the 4:3
## aspect of the original CRT, crisp (shaders/cockpit_pixel.gdshader), with the live 3D view through the
## windscreen and every HUD readout drawn into its original screen region (HELP.RXY, game_rules.md §3):
## comm window = messages, control screen = hands, radar screen, compass, heat/oxygen/energy/charge/armour
## meters. The space left and right of the 4:3 frame gets plain hull plating in the same palette.

enum R {COMM, CONTROL, CHARGE, RADAR, ARMOUR_INV, ARMOUR_ON, ARMOUR_LEVEL, STORE, EJECT, WEAPONS, OBJECTS,
	RADAR_PLUS, RADAR_MINUS, RADAR_CHANGE, COMPASS, HELP, REST, DIALOGUE, HEAT, OXYGEN, ENERGY, VIEW3D}

const SRC := Vector2(320, 200)
const ASPECT := 4.0 / 3.0   # 320x200 on a 4:3 monitor: pixels are 1.2x taller than wide

## Meters as EMPIRE.EXE (VGA) draws them (20C2:10FC, redrawn on change; buffers filled at world load by
## 20C2:0BB7; DOSBox check 2026-10-04, `art/screenshots/dosbox_ge_hud_*`): each meter is a fill (the empty part)
## then an inclusive blit from a full-meter buffer, in fixed palette ramps set at world load (1B7D:18B6..195F,
## 20C2:0EC3): heat 1 px wide at x 111 from E0..EF (blue -> white -> red), rows 170..189; oxygen at x 206 from
## D0..DF (green -> orange -> red), rows 169..188; charge rows 133..134 from x 32, F0..FF red -> green; shield
## rows 22..23, two bars meeting at x 154 / 166, F0..FF with a colour-0 tick every 5 px; energy rows 197..198
## from x 90, life in B0..B3 (63, 55, 47, 39 red) as a 0 1 2 3 2 1 triangle per column, fatigue the same in
## B4..B7 (green). Text (compass, message line) in planet colour 6.
const CONTROL_SCREEN := Rect2(32, 140, 64, 32)
const RADAR_SCREEN := Rect2(224, 140, 48, 32)
const COMPASS_POS := Vector2(232, 174)       # "%2s%03d%2s" (20C2:1741..1785)
const COMM := Rect2(23, 1, 274, 7)           # message line fill 23..296 x 1..7 (12CE:2324)
## EMPFACC.CMP pieces (EMPFACC.RXY) and where they sit on the frame (template-matched against EMPFD).
const ICON_ARMOUR_ON := [Rect2(154, 0, 18, 8), Vector2(217, 20)]    # piece 1: red "A" (piece 7 = green, off)
const ICON_ARMOUR_HELD := [Rect2(136, 0, 18, 8), Vector2(84, 20)]   # piece 0: armour icon, red variant

var cockpit: Cockpit
var rects: Array[Rect2] = []    # HELP.RXY, as Rect2 in original pixels
var frame_rect := Rect2()       # where the 320x200 image is on screen
var px := Vector2.ONE           # screen pixels per original pixel
var pal: Array[Color] = []
var _frame: Texture2D
var _icons: Texture2D
var _planet := -1
var _t := 0.0
var _msg := ""
var _msg_t := 0.0
var _text_font_scale := 2.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/cockpit_pixel.gdshader")
	material = mat
	rects = load_rects()
	var pointer := ClassicPointer.new()   # the original's pointer sprite in pointer mode (classic_pointer.gd)
	pointer.cc = self
	pointer.use_parent_material = true    # faded with the screen
	add_child(pointer)
	add_to_group("classic_fade")
	classic_fade_changed()


## ClassicFade.push: the conversation's palette fade of entries 0..15, i.e. of the whole cockpit screen (frame,
## meters, text, radar, hands, pointer); the 3D view behind the windscreen fades through its own materials.
func classic_fade_changed() -> void:
	var lv := ClassicFade.level()
	var mat := material as ShaderMaterial
	mat.set_shader_parameter("fade_on", ClassicFade.current != null)
	mat.set_shader_parameter("fade_k", lv[0])
	mat.set_shader_parameter("fade_in", lv[1])
	if cockpit and cockpit.hud and cockpit.hud.get("_target_label"):
		var tl: Label = cockpit.hud._target_label
		tl.visible = tl.text != "" and ClassicFade.current == null
	queue_redraw()
	for ch in get_children():
		if ch is CanvasItem:
			(ch as CanvasItem).queue_redraw()


## The closing fade-in (17E4:3622..3687): the screen rolled up to colour 0, EMPFD.CMP redrawn, then the blocking
## fade before the game loop draws anything else: the bare frame, its 3D window colour 0 (no view, meters, text,
## radar or pointer yet).
static func bare_frame() -> bool:
	return ClassicFade.current != null and ClassicFade.current.dir == ClassicFade.Dir.IN


## HELP.RXY: u16 count, then {s16 left, right, top, bottom} inclusive (reveng ge/docs/format_2d.md).
static func load_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var f := FileAccess.open("res://cockpit/HELP.RXY", FileAccess.READ)
	if f == null:
		return out
	var n := f.get_16()
	for i in n:
		var l := _s16(f.get_16())
		var r := _s16(f.get_16())
		var t := _s16(f.get_16())
		var b := _s16(f.get_16())
		out.append(Rect2(l, t, r - l + 1, b - t + 1))
	return out


static func _s16(v: int) -> int:
	return v - 0x10000 if v >= 0x8000 else v


func _load_planet_art() -> void:
	_planet = GameState.planet
	var p := _planet if _planet in [1, 2, 4] else 1
	_frame = load("res://cockpit/frame_p%d.png" % p)
	_icons = load("res://cockpit/icons_p%d.png" % p)
	pal.clear()
	var pals = JSON.parse_string(FileAccess.get_file_as_string("res://cockpit/palettes.json"))
	for h in pals[str(p)]:
		pal.append(Color.html(h))


func layout() -> void:
	var vp := get_viewport_rect().size
	var size_px := Vector2(vp.y * ASPECT, vp.y)
	if size_px.x > vp.x:
		size_px = Vector2(vp.x, vp.x / ASPECT)
	frame_rect = Rect2(((vp - size_px) / 2.0).round(), size_px.round())
	px = frame_rect.size / SRC
	_text_font_scale = maxf(1.0, floorf(px.y / 2.0))
	queue_redraw()


func to_screen(r: Rect2) -> Rect2:
	return Rect2(frame_rect.position + r.position * px, r.size * px)


## The 22 HELP.RXY regions (the original's clickable HUD buttons, 07A4:113B) in screen pixels.
func hotspots() -> Array:
	return rects.map(func(r): return to_screen(r))


## The windscreen (HELP.RXY region 21, the original 3D window) in screen pixels.
func view_rect() -> Rect2:
	var r: Rect2 = rects[R.VIEW3D] if rects.size() > R.VIEW3D else Rect2(0, 31, 320, 90)
	return to_screen(r)


func _process(delta: float) -> void:
	if not visible:
		return
	if _planet != GameState.planet:
		_load_planet_art()
	_t += delta
	var m := cockpit.hud.current_message() if cockpit and cockpit.hud else ""
	if m != _msg:
		_msg = m
		_msg_t = 0.0
	_msg_t += delta
	radar_tick()
	queue_redraw()


func _draw() -> void:
	if _frame == null:
		_load_planet_art()
	var vp := get_viewport_rect().size
	# letterbox above/below (only when the window is narrower than 4:3)
	if frame_rect.position.y > 0:
		draw_rect(Rect2(0, 0, vp.x, frame_rect.position.y), Color.BLACK)
		draw_rect(Rect2(0, frame_rect.end.y, vp.x, vp.y - frame_rect.end.y), Color.BLACK)
	draw_set_transform(frame_rect.position, 0.0, px)
	if frame_rect.position.x > 0:
		_draw_side_plating(frame_rect.position.x / px.x)
	if bare_frame():   # EMPFD.CMP alone: its 3D window is colour 0 (the view is not drawn during the fade)
		draw_rect(rects[R.VIEW3D] if rects.size() > R.VIEW3D else Rect2(0, 31, 320, 90), pal[0])
		draw_texture_rect(_frame, Rect2(Vector2.ZERO, SRC), false)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	draw_texture_rect(_frame, Rect2(Vector2.ZERO, SRC), false)
	var player: Player = cockpit.hud.player if cockpit and cockpit.hud else null
	if player == null:
		draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	var s := player.stats
	var blink := fmod(_t, 0.5) < 0.25
	_draw_meters(s)
	if s.armour_active:
		_icon(ICON_ARMOUR_ON)
	if GameState.hand.armour >= 0:
		_icon(ICON_ARMOUR_HELD)
	else:   # no armour in hand: the shield's centre boxed in colour 8, two marks at x 167 (20C2:125F..12B8)
		draw_rect(Rect2(153, 17, 14, 8), pal[8])
		draw_rect(Rect2(167, 22, 1, 1), pal[2])
		draw_rect(Rect2(167, 23, 1, 1), pal[3])
	_draw_compass(player)
	_draw_message()
	draw_set_transform_matrix(Transform2D.IDENTITY)
	_draw_hands()
	_draw_radar(blink)
	_draw_crosshair()


## A 6-bit VGA colour as a Color.
static func vga(r: int, g: int, b: int) -> Color:
	return Color8(ClassicModels.dac8(r), ClassicModels.dac8(g), ClassicModels.dac8(b))


## The world-load gradient helper 1B7D:0001: 16 entries from c0 through c1 to c2 (each channel truncated per term).
static func ramp3(c0: Array, c1: Array, c2: Array) -> Array[Color]:
	var out: Array[Color] = []
	for half in 2:
		var a: Array = c0 if half == 0 else c1
		var b: Array = c1 if half == 0 else c2
		for i in 8:
			out.append(vga(a[0] * (7 - i) / 7 + b[0] * i / 7, a[1] * (7 - i) / 7 + b[1] * i / 7,
				a[2] * (7 - i) / 7 + b[2] * i / 7))
	return out


static var RAMP_D := ramp3([0, 63, 0], [63, 38, 0], [63, 0, 0])     # 0xD0..0xDF oxygen (1B7D:193D)
static var RAMP_E := ramp3([0, 0, 63], [63, 63, 63], [63, 0, 0])    # 0xE0..0xEF heat (1B7D:1922)


## 0xF0 + i (1B7D:18B6): (4i, 60 - 4i, 0), green -> red.
static func ramp_f(i: int) -> Color:
	return vga(4 * i, 60 - 4 * i, 0)


## Energy column j: B0..B3 (life, red 63 / 55 / 47 / 39) or B4..B7 (fatigue, green), 0 1 2 3 2 1 per column
## (20C2:0EC3..0FD5).
static func energy_colour(j: int, fatigue: bool) -> Color:
	var k: int = [0, 1, 2, 3, 2, 1][j % 6]
	return vga(0, 63 - 8 * k, 0) if fatigue else vga(63 - 8 * k, 0, 0)


func _draw_meters(s) -> void:
	# heat [0xD92] 0..19 (20C2:12BB): fill x 111..112, rows 170..189-t in colour 8, then x 111 rows 189-t..189
	var t := clampi(s.temperature, 0, 19)
	draw_rect(Rect2(111, 170, 2, 20 - t), pal[8])
	for y in range(189 - t, 190):
		draw_rect(Rect2(111, y, 1, 1), RAMP_E[(y - 170) * 15 / 19])
	# oxygen [0xD94] 0..19 (20C2:13CD): fill x 206..207, rows 169..188-o in colour 0; x 206 rows 188-o..188
	var o := clampi(s.oxygen, 0, 19)
	draw_rect(Rect2(206, 169, 2, 20 - o), pal[0])
	if o > 0:
		for y in range(188 - o, 189):
			draw_rect(Rect2(206, y, 1, 1), RAMP_D[(y - 169) * 15 / 19])
	# charge [0xD9A] 0..63 (20C2:134B): fill x 32+c..95 in colour 8, then pixels 0..c
	var c := clampi(s.charge, 0, 63)
	draw_rect(Rect2(32 + c, 133, 64 - c, 2), pal[8])
	for i in c + 1:
		draw_rect(Rect2(32 + i, 133, 1, 2), ramp_f(15 - i * 15 / 63))
	# shield [0xD90] 0..49 (20C2:111A): left bar ends at x 154, right starts at 166; every 5th buffer column colour 0
	var sh := clampi(s.shield, 0, 49)
	draw_rect(Rect2(105, 22, 50 - sh, 2), pal[0])
	draw_rect(Rect2(166 + sh, 22, 49 - sh, 2), pal[0])
	for j in sh + 1:
		var k := 49 - sh + j   # left buffer column, drawn at x 154 - sh + j
		draw_rect(Rect2(154 - sh + j, 22, 1, 2), pal[0] if k % 5 == 0 else ramp_f(k * 15 / 49))
		var kr := 49 - j       # right buffer column j holds the colour of left column 49 - j
		draw_rect(Rect2(166 + j, 22, 1, 2), pal[0] if kr % 5 == 0 else ramp_f(kr * 15 / 49))
	# energy = life [0xD96] 0..137 with fatigue [0xD98] at its end (20C2:1463): x 90.., the rest to 227 in colour 0
	var life := clampi(s.life, 0, 137)
	var fat := clampi(s.fatigue, 0, life)
	for j in life:
		draw_rect(Rect2(90 + j, 197, 1, 2), energy_colour(j, j >= life - fat))
	draw_rect(Rect2(90 + life, 197, 138 - life, 2), pal[0])


func _icon(def: Array) -> void:
	var src: Rect2 = def[0]
	draw_texture_rect_region(_icons, Rect2(def[1], src.size), src)


## Hull plating beside the 4:3 frame, in original pixels (x < 0 on the left, x >= 320 on the right):
## dark plates in the planet palette, seams with rivets lined up with the frame's structure.
func _draw_side_plating(w: float) -> void:
	var cols := ceilf(w) + 1.0
	for side in [-1, 1]:
		var x0 := -cols if side < 0 else SRC.x
		draw_rect(Rect2(x0, 0, cols, SRC.y), pal[0])
		for y in [0.0, 30.0, 121.0, 173.0]:
			draw_rect(Rect2(x0, y, cols, 1), pal[8])
			draw_rect(Rect2(x0, y + 1, cols, 1), pal[1])
			var rx := 4.0
			while rx < cols - 2:
				var x := -rx - 1 if side < 0 else SRC.x + rx
				draw_rect(Rect2(x, y + 4, 1, 1), pal[2])
				draw_rect(Rect2(x, y + 5, 1, 1), pal[8])
				rx += 10.0
		# a frame member along the image edge
		var edge := -4.0 if side < 0 else SRC.x
		draw_rect(Rect2(edge, 0, 4, SRC.y), pal[1])
		draw_rect(Rect2(edge + (0 if side < 0 else 3), 0, 1, SRC.y), pal[8])
		draw_rect(Rect2(edge + (1 if side < 0 else 2), 0, 1, SRC.y), pal[2])


## Compass (20C2:1539): heading obj+0x17 in degrees as "%2s%03d%2s" at (232, 174), colour 6; the two-letter
## strings (DS:0DAD..0E0C) name the bracketing directions: on a cardinal heading its two neighbours, on a
## diagonal the two cardinals, otherwise the two 45-degree points around it. Glyphs 0x99..0x9C = W, S, E, N.
## Rows: [mark, left 2 codes, right 2 codes]; odd rows apply below the mark, even rows exactly on it.
const COMPASS_TABLE := [
	[0, 0x99, 0x20, 0x20, 0x9B], [45, 0x9C, 0x20, 0x9C, 0x9B], [45, 0x9C, 0x20, 0x20, 0x9B],
	[90, 0x9C, 0x9B, 0x20, 0x9B], [90, 0x9C, 0x20, 0x20, 0x9A], [135, 0x9B, 0x20, 0x9A, 0x9B],
	[135, 0x9B, 0x20, 0x20, 0x9A], [180, 0x9B, 0x9A, 0x20, 0x9A], [180, 0x9B, 0x20, 0x20, 0x99],
	[225, 0x9A, 0x20, 0x9A, 0x99], [225, 0x9A, 0x20, 0x20, 0x99], [270, 0x9A, 0x99, 0x20, 0x99],
	[270, 0x9A, 0x20, 0x20, 0x9C], [315, 0x99, 0x20, 0x9C, 0x99], [315, 0x99, 0x20, 0x20, 0x9C],
	[360, 0x9C, 0x99, 0x20, 0x9C]]


## The compass text codes for heading `deg` (0..359), as 20C2:15BD..172D picks them.
static func compass_codes(deg: int) -> PackedInt32Array:
	var row: Array = COMPASS_TABLE[0]
	if deg != 0:
		for i in range(1, COMPASS_TABLE.size()):
			var r: Array = COMPASS_TABLE[i]
			var on_mark := i % 2 == 0
			if (on_mark and deg == r[0]) or (not on_mark and deg < r[0]):
				row = r
				break
	var out := PackedInt32Array([row[1], row[2]])
	for ch in "%03d" % deg:
		out.append(ch.unicode_at(0))
	out.append_array([row[3], row[4]])
	return out


## The player's heading in whole degrees, 0..359 (obj+0x17).
static func heading_deg(node: Node3D) -> int:
	return posmod(roundi(-rad_to_deg(node.rotation.y)), 360)


func _draw_compass(player: Player) -> void:
	PixelFont.draw_codes(self, COMPASS_POS, compass_codes(heading_deg(player)), pal[6])


## Message line (12CE:2251 / 22F6): the window 23..296 x 1..7 filled with colour 8, the text centred at
## x = 160 - 3 * length, row 1, in colour 6 (no ticker; a longer line runs over the frame as in the original).
func _draw_message() -> void:
	draw_rect(COMM, pal[8])
	if _msg == "":
		return
	var codes := PixelFont.codes(_msg)
	var x0 := maxf(0.0, 160.0 - 3.0 * codes.size())
	PixelFont.draw_codes(self, Vector2(x0, COMM.position.y), codes, pal[6], 1.0, int((320.0 - x0) / PixelFont.CELL))


## Control screen (DOSBox check 2026-10-04, `art/screenshots/dosbox_ge_control_screen*`): the original shows the
## current hand's item as its 3D model on the screen's blue (colour 7), red (colour 6) while the hand is armed
## (F3), and nothing but the blue with an empty hand; no text. The remake renders the item's original model in
## the classic material into a 64x32 viewport (the original pixels). The pose is approximate (a fixed
## three-quarter view from above; the original's camera for this screen has not been traced).
## main sets the hand each frame in the classic look (`set_hand`).
var _hand_vp: SubViewport
var _hand_mi: MeshInstance3D
var _hand_cam: Camera3D
var _hand_name := ""
var _hand_armed := false


func set_hand(model: Model3D, armed: bool) -> void:
	_hand_armed = armed
	var n := model.name if model else ""
	if n == _hand_name:
		return
	_hand_name = n
	if _hand_vp == null:
		_hand_vp = SubViewport.new()
		_hand_vp.size = Vector2i(int(CONTROL_SCREEN.size.x), int(CONTROL_SCREEN.size.y))
		_hand_vp.own_world_3d = true
		_hand_vp.transparent_bg = true
		Display.register_aa(_hand_vp, Display.AA_ROLE_CLASSIC)   # the original look: never anti-aliased
		_hand_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_hand_cam = Camera3D.new()
		_hand_cam.fov = 40.0
		_hand_vp.add_child(_hand_cam)
		_hand_mi = MeshInstance3D.new()
		_hand_vp.add_child(_hand_mi)
		add_child(_hand_vp)
	_hand_mi.mesh = model.build_mesh() if model else null
	_hand_mi.material_override = ClassicModels.material()
	if model:
		var box := _hand_mi.mesh.get_aabb()
		var c := box.get_center()
		var rad := maxf(box.size.length() * 0.5, 0.01)
		var dir := Vector3(0.5, 0.6, 1.0).normalized()
		_hand_cam.position = c + dir * rad / sin(deg_to_rad(_hand_cam.fov * 0.5)) * 0.65
		_hand_cam.look_at(c, Vector3.UP)
		_hand_cam.near = rad * 0.05
		_hand_cam.far = rad * 20.0


func _draw_hands() -> void:
	draw_set_transform(frame_rect.position, 0.0, px)
	draw_rect(CONTROL_SCREEN, pal[6] if _hand_armed and _hand_name != "" else pal[7])
	if _hand_vp and _hand_name != "":
		draw_texture_rect(_hand_vp.get_texture(), CONTROL_SCREEN, false)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_radar(_blink: bool) -> void:
	if is_inside_tree() and get_tree().paused:
		radar_tick()   # _process doesn't run while paused (menus, shot tools): keep the panel current
	if radar_shown.size() != RADAR_PIXELS or pal.size() < 16:
		return
	var w := int(Radar.PX.x)
	draw_set_transform(frame_rect.position, 0.0, px)
	for y in int(Radar.PX.y):
		for x in w:
			draw_rect(Rect2(RADAR_SCREEN.position + Vector2(x, y), Vector2.ONE), pal[int(radar_shown[y * w + x]) & 15])
	draw_set_transform_matrix(Transform2D.IDENTITY)


## The radar panel as the original updates it (2243:02BF, once per frame; game_rules.md §8 "Detector types"):
## the screen's 48 x 32 colour indices in `radar_shown` (planet palette; no text on the panel). Mode flags
## (T258A +6): 16 = black (colour 0) while the player's position or heading changes, drawn on the first frame
## he stands still ([0xE35] drawn, [0xE30] forced; "Turbo Radar" [0x5FB] off); then redrawn only when the
## zoomed position (x, z x zoom >> 9) or the heading changes, a forced redraw (mode switch), or flag 1 (every
## frame); 4 = not cleared first when nothing changed (trails); 1 = the buffer copied to the screen on
## alternate rows, the parity [0xE31] flipping each frame (242D:067E, VGA). No detector: the panel is colour 0
## (2243:0339..038A).
const RADAR_PIXELS := 48 * 32
var radar_shown := PackedByteArray()   # what the screen shows (48 x 32 colour indices)
var _radar_buf := PackedByteArray()    # the radar buffer [0x31AE] (kept for flag 4)
var _radar_mode := -1                  # [0xE2E]
var _radar_pos := Vector2i(1 << 30, 0) # [0xE33] / [0x3284] the last position (flag 16)
var _radar_head := -1                  # [0xE3E]
var _radar_zpos := Vector2i(1 << 30, 0) # [0xE36] / [0xE3A] position x zoom >> 9
var _radar_drawn := false              # [0xE35]
var _radar_force := true               # [0xE30]
var _radar_parity := 0                 # [0xE31]


func radar_tick() -> void:
	var radar: Radar = cockpit.hud.radar if cockpit and cockpit.hud else null
	var player: Player = cockpit.hud.player if cockpit and cockpit.hud else null
	if radar == null or player == null:
		return
	if radar_shown.size() != RADAR_PIXELS:
		radar_shown.resize(RADAR_PIXELS)
		radar_shown.fill(0)
	var m := radar.mode()
	var i: int = GameState.hand.get("radar", -1)
	var mi := int(GameState.item(i).param) if i >= 0 and not m.is_empty() else 0
	if mi != _radar_mode:
		_radar_mode = mi
		_radar_force = true
	if m.is_empty():
		if _radar_force:   # 2243:0339: no detector, the panel filled with colour 0 when forced
			_radar_force = false
			radar_shown.fill(0)
			_radar_drawn = false
		return
	var flags := int(m.flags)
	var o := WorldLoader.to_original(player.global_position)
	var pos := Vector2i(int(o.x), int(o.z))
	var head := heading_deg(player)
	if _radar_head < 0:   # first frame (world start, F2 switched on): standing
		_radar_pos = pos
		_radar_head = head
	if flags & 16 and not RADAR_TURBO:
		if pos == _radar_pos and head == _radar_head:
			if not _radar_drawn:
				_radar_force = true
		else:   # moving or turning: black panel (2243:0445..04AB)
			_radar_head = head
			_radar_pos = pos
			if _radar_drawn:
				radar_shown.fill(0)
				_radar_drawn = false
			return
	var z := radar.zoom
	var zp := Vector2i((pos.x * z) >> 9, (pos.y * z) >> 9)
	var same := zp == _radar_zpos and head == _radar_head
	if not _radar_force and not (flags & 1) and same:
		return
	var keep := _radar_buf if flags & 4 and same and not _radar_force else PackedByteArray()
	_radar_drawn = true
	_radar_force = false
	_radar_head = head
	_radar_zpos = zp
	var f := radar.frame(m, false, keep)
	if f.is_empty():
		return
	_radar_buf = f.pixels
	if flags & 1:   # 242D:067E: every other row, starting at row [0xE31]
		for y in range(_radar_parity, int(Radar.PX.y), 2):
			for x in int(Radar.PX.x):
				radar_shown[y * 48 + x] = _radar_buf[y * 48 + x]
		_radar_parity = 1 - _radar_parity
	else:
		radar_shown = _radar_buf.duplicate()


## [0x5FB], the options' "Turbo Radar" toggle (off at a new game, 1E5D:0AA8; not offered in the remake).
const RADAR_TURBO := false


## The original's steer-mode sight (1B7D:1E68..1F1D, drawn into the 3D view buffer after the frame effects, only
## while pointer mode [0x9AC] is off and no button press interrupted the frame, [0xE29]): a 7x7 box at view
## (157..163, 42..48) = screen rows 73..79, top and bottom edges colour 7, left and right edges colour 15, and a
## centre dot (160, 45) in colour 6; planet palette. It is fixed at the view's middle (row 45), not at the
## projection centre (row 57 / 59). In pointer mode the box is not drawn: the pointer sprite is
## (ClassicPointer: the turning diamond, the crosshair piece 34 over the view with a weapon armed, piece 35 with
## a tool). The original's steer mode has no aiming (LMB walks); the remake's aim axis (interaction ray, shots)
## goes through this sight's dot (Cockpit.aim_point / aim_dir, user decision 2026-10-04, DOSBox check step 5),
## 12 / 14 rows above the projection centre.
const SIGHT := Rect2i(157, 42, 7, 7)   # view pixels (x 0x9D..0xA3, y 0x2A..0x30)
const SIGHT_DOT := Vector2i(160, 45)   # (0xA0, 0x2D)


## The sight's pixels in the 320x200 frame as (x, y, colour index); none in pointer mode (ClassicPointer then).
func sight_pixels() -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	if cockpit == null or cockpit.pointer:
		return out
	var top := 31   # view row 0 = screen row 31 (the view buffer is blitted there, 1B7D:01FD)
	var y0 := top + SIGHT.position.y
	var y1 := y0 + SIGHT.size.y - 1
	var x0 := SIGHT.position.x
	var x1 := x0 + SIGHT.size.x - 1
	for x in range(x0, x1 + 1):   # 363D:04F6 fills, in this order: top, bottom (7), left, right (15)
		out.append(Vector3i(x, y0, 7))
		out.append(Vector3i(x, y1, 7))
	for y in range(y0, y1 + 1):
		out.append(Vector3i(x0, y, 15))
		out.append(Vector3i(x1, y, 15))
	out.append(Vector3i(SIGHT_DOT.x, top + SIGHT_DOT.y, 6))   # 363D:0648
	return out


func _draw_crosshair() -> void:
	var px_list := sight_pixels()
	if px_list.is_empty() or pal.size() < 16:
		return
	draw_set_transform(frame_rect.position, 0.0, px)
	for p in px_list:
		draw_rect(Rect2(p.x, p.y, 1, 1), pal[p.z])
	draw_set_transform_matrix(Transform2D.IDENTITY)
