class_name ClassicDialogue
extends Control
## The conversation screen of the classic cockpit (= the original look): EMPIRE.EXE's own screen, emulated
## on a 320x200 colour-index buffer in the conversation palette and shown scaled up to fill the window with no
## filtering (shaders/classic_indexed.gdshader). DialogueUI uses it instead of its own widgets while
## ClassicModels.active; the Conversation logic is shared. One `_tick()` is one pass of the original
## conversation loop (Converse 17E4:2917, loop 17E4:2E03..3513, reveng ge/docs/dialogue_system.md §5..§6):
##   - EMPSPK.CMP is the screen; the player's painted portrait (HEAD.RXY 0) sits in the left window at
##     (16, 61), the NPC's software-rendered head (ClassicHead) in the right one, its 70x79 buffer put at
##     (232, 70) every frame;
##   - an NPC line is said in the frame its turn comes (no delay): its two lines (split at '\') centred
##     (x = 160 - 4 * length) in the bottom bar at y 175 / 183 in colour 9 (EMPIREB.LET, 8x8), the bar
##     (8, 175)-(311, 191) cleared to colour 8 first; it sets the mouth timer [85C] = 12 frames, during which
##     clicks are ignored and the pointer counts as being at (160, 40) (17E4:2F30);
##   - the player's line under the pointer is previewed in the top bar ((8, 8)-(311, 23), y 7 / 15, colour 10),
##     redrawn only when (scene, mask, step) changes (17E4:03E3); off the masks the bar is cleared;
##   - the five mask hit boxes (17E4:31A1..3256, checked centre first: 4, 0, 2, 6, 8) cover the whole centre
##     panel, to which the pointer is confined ((126, 66)-(192, 134), 17E4:2C25); a 3x3 grid of smaller boxes
##     (17E4:32A8..33E9) picks the player portrait's expression (17E4:236D: eye / brow and mouth pieces
##     HEAD.RXY 1..4 put over it, or the whole portrait again; drawn only when the box changes);
##   - a left click on a mask (not while the NPC talks; once per press) beeps 3000 Hz, says the line and
##     applies the mood; the pointer is then parked at (160, 40) until it moves (17E4:2E07);
##   - the window outlines show who talks: right purple / left olive while the NPC's timer runs, else right
##     olive / left cyan (17E4:2F26..3195);
##   - yes / no (17E4:094E): the pointer is confined to the OK / NO strip, a click beeps 3000 Hz (and 5000 Hz
##     on release); OK = (118, 158)-(145, 167), NO = (171, 158)-(200, 167), elsewhere asks again;
##   - an NPC-to-NPC goto (17E4:0896): the screen freezes, beep, wait for a click, beep;
##   - the end: "FIN DE COMMUNICATION" (record 99/9/8) at (80, 11) in colour 10; once the NPC's timer has run
##     out: beeps 5000 / 1000 Hz, the head window blanked, a click leaves (17E4:343F); a right click leaves
##     at once when clicks are allowed; leaving beeps 3000, 5000, 1000, 7000, 6000 Hz (17E4:3516..358E).
## The loop has no frame pacing of its own (it runs as fast as the head renders, on a "fast machine" [1934]=1
## one ease / animation step per frame); the remake runs it at FPS (user decision 2026-10-02).
## Mouse, keyboard and pad: the pointer is the mouse mapped onto the 320x200 screen; the tone keys put it on a
## mask and click; arrows / D-pad move it between the masks (or OK / NO), Enter / A clicks, Esc / B is the
## right button.
## The pointer is the original's sprite (ClassicPointer: the frame the cockpit showed when the talk began, hot
## spot (4, 4)), put over the screen at the pointer (a parked pointer at its clamped place: (160, 40) reads
## back as (160, 66)), colour 0 transparent, clipped to the limits (31C0:01A9); the system cursor is hidden
## and kept on it (the mouse driver's position is confined the same way, 0A2F:1A7A).
## Transitions of a "fast machine" (17E4:2B94..2D73, 3516..3687), stepped per vertical retrace (70 Hz):
##   in:  the cockpit's 16 colours fade to black (ClassicFade OUT), the screen is drawn and copied, cleared to
##        colour 0, the conversation palette fades in from black (30AF:03C6: each 6-bit channel +1 per retrace
##        up to its value, 63 retraces), then a rolling wipe (17E4:1DBE) puts the screen down 2 rows per
##        retrace (rows -20..198) with a 19-row band of rows further down below the edge;
##   out: the head window blanked, the pointer hidden, five 50 ms beeps, colour 0 fades to black (each channel
##        -1 every 2 retraces, 17E4:2076), the screen rolls up off the bottom (17E4:2128: 2 rows per retrace from
##        row 320 up to -18, the rows under the band cleared to 0), then the cockpit comes back fading in from
##        black (ClassicFade IN).
## A slow machine ([1934] = 0, or no memory for the copy) only fades; not emulated.

signal finished

const SW := 320
const SH := 200
const FPS := 18.0
const DIR := "res://data/classic/"
const HEAD_AT := Vector2i(232, 70)
const PORTRAIT_AT := Vector2i(16, 61)
const PLAYER_BAR := [8, 8, 311, 23]
const PLAYER_Y := [7, 15]
const PLAYER_COLOUR := 10
const NPC_BAR := [8, 175, 311, 191]
const NPC_Y := [175, 183]
const NPC_COLOUR := 9
const END_AT := Vector2i(80, 11)
const END_COLOUR := 10
const BLACK := 8
const HEAD_WINDOW := [231, 69, 303, 149]
## pointer limits (x1, y1, x2, y2), inclusive
const PANEL := [0x7E, 0x42, 0xC0, 0x86]
const YESNO_STRIP := [0x73, 0x9E, 0xCA, 0xA8]
const YES_BOX := [0x76, 0x9E, 0x91, 0xA7]
const NO_BOX := [0xAB, 0x9E, 0xC8, 0xA7]
const PARK := Vector2i(0xA0, 0x28)
const PARK_YESNO := Vector2i(0xA0, 0xA2)
const PARK_AFTER_YESNO := Vector2i(0xA0, 0x64)
## [mask, x1, y1, x2, y2] in the order the original tests them (17E4:31A1)
const MASKS := [[4, 147, 87, 172, 112], [0, 127, 67, 159, 100], [2, 151, 67, 192, 100],
	[6, 127, 101, 159, 134], [8, 151, 101, 192, 134]]
## 3x3 grid for the player portrait (17E4:32A8), in test order
const GRID := [[0, 127, 67, 144, 86], [1, 151, 67, 168, 86], [7, 151, 115, 168, 134], [3, 127, 91, 144, 110],
	[5, 175, 91, 192, 110], [2, 175, 67, 192, 86], [6, 127, 115, 144, 134], [4, 151, 91, 168, 110],
	[8, 175, 115, 192, 134]]
## grid box -> HEAD.RXY pieces [sprite, x, y] put over the portrait (17E4:236D, table 17E4:2564)
const PORTRAIT := {0: [[1, 32, 81], [3, 40, 93]], 1: [[0, 16, 61], [1, 32, 81]], 2: [[1, 32, 81], [4, 40, 93]],
	3: [[0, 16, 61], [3, 40, 93]], 4: [[0, 16, 61]], 5: [[0, 16, 61], [4, 40, 93]],
	6: [[2, 32, 77], [3, 40, 93]], 7: [[0, 16, 61], [2, 32, 77]], 8: [[2, 32, 77], [4, 40, 93]]}
## outline colours [right, left] while the NPC talks / otherwise
const OUTLINE_TALK := [9, 2]
const OUTLINE_IDLE := [2, 10]
const MASK_CENTRES := {0: Vector2i(135, 76), 2: Vector2i(183, 76), 4: Vector2i(159, 100), 6: Vector2i(135, 124),
	8: Vector2i(183, 124)}
const YES_CENTRE := Vector2i(131, 162)
const NO_CENTRE := Vector2i(185, 162)

enum Mode {MAIN, YESNO, YESNO_RELEASE, WAIT_RELEASE0, WAIT_PRESS, WAIT_RELEASE, END_PRESS, END_RELEASE, DONE}
## RUN = the conversation loop; the others are the transitions, one step per retrace.
enum Phase {RUN, FADE_OUT, FADE_IN, WIPE_IN, BEEPS, FADE_0, WIPE_OUT, CLOSED}
const VSYNC_HZ := 70.0
const WIPE_IN_FROM := -20      # 17E4:1DDD; while < 200, += 2
const WIPE_OUT_FROM := 320     # 17E4:2128; while > -20, -= 2
const BEEP_SECONDS := 0.25     # 300E:0036: five 50 ms tones, the game waits for them

static var _empspk := PackedByteArray()
static var _sheet := PackedByteArray()
static var _rects: Array = []
static var _font := {}

var ui: Node                      # DialogueUI
var conv: Conversation
var head := ClassicHead.new()
var screen := PackedByteArray()
var mode := Mode.MAIN
var cursor := Vector2i(160, 100)  # the pointer in screen pixels ([402A], [402C])
var parked := false
var park_at := PARK
var limits: Array = PANEL
var hover := -1                   # di: the mask the last preview was for
var grid := 4                     # [2E14]
var portrait_shown := -1          # [2E0E]
var outline := -1                 # [bp-0F]
var ended_state := 0              # [bp-02]: 0 talking, 1 ended
var latch := false                # [bp-03]: this press already clicked
var cache := [-1, -1, -1]         # [2D98], [2D9C], [2D9A]: the previewed (scene, mask, step)
var need_target := true           # run 17E4:2E03 (target, park) at the next tick
var skip_to_outline := false      # the rest of a frame interrupted by yes / no or a click wait
var yesno_from_npc := false
var yesno_answer := 2
var said_cell := -1
var tex: ImageTexture
var view: TextureRect
var _buttons := 0                 # held mouse buttons: 1 left, 2 right
var _pulse := 0                   # a key / pad click: buttons held for one tick
var _pulse_ticks := 0
var _acc := 0.0
var _dirty := true
var _in_npc_turn := false
var _npc_lines: Array = []
var _trigger_down := {}
var phase := Phase.RUN
var pointer_frame := 0            # ClassicPointer sprite
var pointer_shown := true
var pal6: Array = []              # the 16 DAC entries now, 6-bit [r, g, b]
var cockpit_fade: ClassicFade     # the cockpit's fade (out before the screen, in after it)
var _fade_k := 0
var _sub := 0
var _wipe := PackedByteArray()    # the screen shown during a wipe
var _wipe_src := PackedByteArray()
var _wipe_b := 0
var _beep_left := 0.0
var _vs_acc := 0.0
var _hid_cursor := false
var _bg: ColorRect


static func load_assets() -> void:
	if not _empspk.is_empty():
		return
	_empspk = decode_cmp(FileAccess.get_file_as_bytes(DIR + "EMPSPK.CMP"))
	_sheet = decode_cmp(FileAccess.get_file_as_bytes(DIR + "HEAD.CMP"))
	_rects = load_rxy(DIR + "HEAD.RXY")
	var f := FileAccess.get_file_as_bytes(DIR + "EMPIREB.LET")
	if f.size() > 4:
		_font = {"w": f[0], "h": f[1], "first": f[2], "last": f[3], "data": f.slice(4)}


## CMP (reveng ge/docs/format_2d.md): RLE runs over a 320-wide 4-bit image; colour 0 runs leave the target as it is
## (the screen is cleared to 0 first).
static func decode_cmp(data: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(SW * SH)
	var pos := 0
	var i := 0
	while i < data.size() and pos < out.size():
		var b := data[i]
		i += 1
		var count := b & 7
		if b & 8 == 0:
			count = (count << 8) | (data[i] if i < data.size() else 0)
			i += 1
		var end := mini(pos + count + 1, out.size())
		var c := b >> 4
		if c != 0:
			for p in range(pos, end):
				out[p] = c
		pos = end
	return out


## RXY: u16 count, then {s16 x1, x2, y1, y2} inclusive.
static func load_rxy(path: String) -> Array:
	var out := []
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() < 2:
		return out
	for k in (b.size() - 2) / 8:
		var p := 2 + k * 8
		var x1 := b.decode_s16(p)
		var x2 := b.decode_s16(p + 2)
		var y1 := b.decode_s16(p + 4)
		var y2 := b.decode_s16(p + 6)
		out.append(Rect2i(x1, y1, x2 - x1 + 1, y2 - y1 + 1))
	return out


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bg = ColorRect.new()
	_bg.color = Color.BLACK
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	view = TextureRect.new()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/classic_indexed.gdshader")
	view.material = mat
	add_child(view)
	if pal6.is_empty():
		set_palette(ClassicModels.DIALOGUE_PALETTE)
	else:
		set_palette(pal6)
	resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()
	_layout()


## The DAC entries 0..15 (6-bit [r, g, b] each) the screen is shown with.
func set_palette(p: Array) -> void:
	pal6 = []
	for c in p:
		pal6.append([int(c[0]), int(c[1]), int(c[2])])
	if view and view.material:
		var pal := PackedVector3Array()
		for c in pal6:
			pal.append(Vector3(ClassicModels.dac8(c[0]), ClassicModels.dac8(c[1]), ClassicModels.dac8(c[2])) / 255.0)
		view.material.set_shader_parameter("pal", pal)
	_dirty = true


## 30AF:0169 / 0148, one step of the fade toward `target`: every 6-bit channel of the 16 entries moves one unit.
## (The fade from black is min(value, steps).) Returns true when nothing moved any more.
static func fade_step(cur: Array, target: Array) -> bool:
	var done := true
	for i in cur.size():
		for ch in 3:
			var a: int = cur[i][ch]
			var t: int = target[i][ch]
			cur[i][ch] = a - 1 if a > t else (a + 1 if a < t else t)
			done = done and cur[i][ch] == t
	return done


## Sets the screen up as the talk start does (17E4:2B75..2CB6) for DialogueUI's conversation. `intro`: the talk
## starts now (the transitions run), else the screen replaces DialogueUI's own mid-talk (F2).
func begin(p_ui: Node, p_conv: Conversation, head_def: Dictionary, intro := false) -> void:
	load_assets()
	ClassicPointer.load_assets()
	ui = p_ui
	conv = p_conv
	pointer_frame = ClassicPointer.frame
	if intro and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) \
			and pointer_frame != ClassicPointer.CROSSHAIR and pointer_frame != ClassicPointer.TOOL:
		pointer_frame = 8   # a click on the Dialogue button: the cockpit's pass set the click frame first (0A2F:09E4)
	screen = _empspk.duplicate()
	head.setup(head_def, int(conv.npc.get("npc_type", 0)), _sheet, _rects)
	sprite(0, PORTRAIT_AT.x, PORTRAIT_AT.y)
	if intro:
		# the screen as copied for the wipe (17E4:2CF4): no head yet; the pointer shown again (2C1A) where the
		# cockpit last drew it
		_wipe_src = screen.duplicate()
		if ClassicPointer.last_at.x >= 0:
			ClassicPointer.draw_into(_wipe_src, SW, SH, pointer_frame, ClassicPointer.last_at, [0, 0, SW - 1, SH - 1])
		_start_intro()
	head.frame()
	_blit_head()
	_portrait()
	if conv.ended:
		ended_state = 1
		_end_text()
	if not conv.waiting_yes_no.is_empty():
		on_yes_no()
	elif conv.wait_click:
		mode = Mode.WAIT_PRESS
	_dirty = true
	_upload()


## Fills the window and centres the screen in it, scaled up as large as fits (nearest-neighbour). Uses the
## viewport rect: a Control under a CanvasLayer can be left at size 0 by its anchors (the screen then sat on the
## window's top-left corner at 1×).
func _layout() -> void:
	if view == null:
		return
	if is_inside_tree():
		var vr := get_viewport_rect().size
		if size != vr or position != Vector2.ZERO:
			position = Vector2.ZERO
			size = vr
			_bg.size = vr
	var ps: float = Display.pixel_scale() if is_inside_tree() else 1.0
	var px := size * ps
	# as large as fits (user request 2026-10-02: fill the window; was whole-number steps only)
	var k := maxf(1.0, minf(px.x / SW, px.y / SH))
	var s := Vector2(SW, SH) * k / ps
	view.size = s
	view.position = ((size - s) / 2.0 * ps).round() / ps


# ------------------------------------------------------------------ drawing primitives (into `screen`)

## 363D:04F6: filled rectangle, corners included, clipped.
func fill_rect(x1: int, y1: int, x2: int, y2: int, c: int, dst := PackedByteArray(), w := SW, h := SH) -> void:
	var d := screen if dst.is_empty() else dst
	for y in range(maxi(y1, 0), mini(y2, h - 1) + 1):
		for x in range(maxi(x1, 0), mini(x2, w - 1) + 1):
			d[y * w + x] = c
	_dirty = true


## HEAD.RXY piece `i` put with its top-left at (x, y) (307F:02D9), clipped.
func sprite(i: int, x: int, y: int) -> void:
	if i >= _rects.size():
		return
	var r: Rect2i = _rects[i]
	for sy in r.size.y:
		var ty := y + sy
		if ty < 0 or ty >= SH:
			continue
		for sx in r.size.x:
			var tx := x + sx
			if tx >= 0 and tx < SW:
				screen[ty * SW + tx] = _sheet[(r.position.y + sy) * SW + r.position.x + sx]
	_dirty = true


## EMPIREB.LET text (3067:00D0 -> 2638:067D): set bits in colour `c`, the rest untouched, clipped, 8 px apart.
func text(s: String, x: int, y: int, c: int) -> void:
	if _font.is_empty():
		return
	var w: int = _font.w
	var h: int = _font.h
	var data: PackedByteArray = _font.data
	for code in codes(s):
		var g: int = code - int(_font.first)
		if g >= 0 and code <= int(_font.last):
			for row in h:
				var bits := data[g * h + row]
				var ty := y + row
				if ty < 0 or ty >= SH:
					continue
				for col in mini(w, 8):
					if bits & (0x80 >> col) and x + col >= 0 and x + col < SW:
						screen[ty * SW + x + col] = c
		x += w
	_dirty = true


## Font codes of a string: the game's CP437-like set (PixelFont), with the 8x8 font's sharp s (0xE1).
static func codes(s: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	for ch in s:
		if ch == "ß":
			out.append(0xE1)
		else:
			out.append_array(PixelFont.codes(ch))
	return out


## Two centred lines (17E4:0555..05FD / 0603..06AE): the bar cleared, each line at x = 160 - 4 * length.
func _bar_lines(t: String, bar: Array, ys: Array, c: int) -> void:
	var parts := t.split("\n")
	var l1: String = parts[0] if parts.size() > 0 else ""
	var l2: String = parts[1] if parts.size() > 1 else ""
	fill_rect(bar[0], bar[1], bar[2], bar[3], BLACK)
	text(l1, 160 - 4 * codes(l1).size(), ys[0], c)
	text(l2, 160 - 4 * codes(l2).size(), ys[1], c)


func _outline(cols: Array) -> void:
	var r: int = cols[0]
	var l: int = cols[1]
	fill_rect(0xE7, 0x45, 0xE7, 0x95, r)
	fill_rect(0x12E, 0x45, 0x12E, 0x95, r)
	fill_rect(0xE7, 0x45, 0x12E, 0x45, r)
	fill_rect(0xE7, 0x95, 0x12E, 0x95, r)
	fill_rect(0xF, 0x34, 0x58, 0x34, l)
	fill_rect(0xF, 0x84, 0x58, 0x84, l)
	fill_rect(0xF, 0x34, 0xF, 0x84, l)
	fill_rect(0x58, 0x34, 0x58, 0x84, l)


func _blit_head() -> void:
	for y in ClassicHead.H:
		var o := (HEAD_AT.y + y) * SW + HEAD_AT.x
		var s := y * ClassicHead.W
		for x in ClassicHead.W:
			screen[o + x] = head.buf[s + x]
	_dirty = true


## 17E4:236D: the player portrait's expression for the grid box under the pointer.
func _portrait() -> void:
	if grid == portrait_shown:
		return
	portrait_shown = grid
	for p in PORTRAIT.get(grid, []):
		sprite(p[0], p[1], p[2])


## What the monitor shows: the screen with the pointer over it, black / colour 0 / the wipe buffer during the
## transitions.
func display() -> PackedByteArray:
	match phase:
		Phase.FADE_OUT, Phase.FADE_IN:
			var z := PackedByteArray()
			z.resize(SW * SH)
			return z
		Phase.WIPE_IN, Phase.WIPE_OUT, Phase.CLOSED:
			return _wipe if not _wipe.is_empty() else screen
	var d := screen.duplicate()
	if pointer_shown and mode != Mode.DONE:
		ClassicPointer.draw_into(d, SW, SH, pointer_frame, shown_pointer(), limits)
	return d


## Where the pointer is drawn: the pointer as the mouse driver reads it back, i.e. clamped to the limits (a
## pointer parked off the limits, (160, 40) in the panel, shows at (160, 66), 0A2F:1A7A).
func shown_pointer() -> Vector2i:
	return _clamp(pointer())


func _upload() -> void:
	if view == null:
		return
	_dirty = false
	var img := Image.create_from_data(SW, SH, false, Image.FORMAT_R8, display())
	if tex == null:
		tex = ImageTexture.create_from_image(img)
		view.texture = tex
	else:
		tex.update(img)


## The monitor as an RGB image in the current palette (screenshots, tests).
func image() -> Image:
	var img := Image.create(SW, SH, false, Image.FORMAT_RGB8)
	var pal: Array[Color] = []
	for c in pal6:
		pal.append(Color8(ClassicModels.dac8(c[0]), ClassicModels.dac8(c[1]), ClassicModels.dac8(c[2])))
	var d := display()
	for y in SH:
		for x in SW:
			img.set_pixel(x, y, pal[d[y * SW + x] & 15])
	return img


# ------------------------------------------------------------------ transitions

## 17E4:1DBE..2015, one retrace of the opening wipe at row `b`: rows b-1 and b copied from the finished screen,
## then the band below them (_band).
static func wipe_in_step(dst: PackedByteArray, src: PackedByteArray, b: int) -> void:
	_copy_row(dst, src, b - 1, b - 1)
	_copy_row(dst, src, b, b)
	_band(dst, src, b, b)


## 17E4:2130..234D, one retrace of the closing wipe at row `b`: the band ending at row b-1 (taken from 57..31
## rows lower), then rows b and b+1 cleared to colour 0.
static func wipe_out_step(dst: PackedByteArray, src: PackedByteArray, b: int) -> void:
	_band(dst, src, b, b - 20)
	for y in [b, b + 1]:
		if y >= 0 and y < SH:
			for x in SW:
				dst[y * SW + x] = 0


## The 19-row band: destination rows d+1..d+19 from source rows s+38, s+36, s+34, s+32, s+30..s+21,
## s+20, s+18, s+16, s+14, s+12 (rows off the 200-row screen are skipped).
static func _band(dst: PackedByteArray, src: PackedByteArray, s: int, d: int) -> void:
	for i in 4:
		_copy_row(dst, src, s + 38 - 2 * i, d + 1 + i)
	for i in 10:
		_copy_row(dst, src, s + 30 - i, d + 5 + i)
	for i in 5:
		_copy_row(dst, src, s + 20 - 2 * i, d + 15 + i)


static func _copy_row(dst: PackedByteArray, src: PackedByteArray, from: int, to: int) -> void:
	if from < 0 or from >= SH or to < 0 or to >= SH:
		return
	for x in SW:
		dst[to * SW + x] = src[from * SW + x]


## Retraces each phase takes (fixed by the palettes): fade out = the planet palette's largest channel; fade in
## = the conversation palette's (63); wipes 110 / 170; colour 0 to black 2 per step of max(11, 12, 0).
static func phase_retraces(planet_pal: Array) -> Dictionary:
	var c0: Array = ClassicModels.DIALOGUE_PALETTE[0]
	return {"fade_out": ClassicFade.steps_for(planet_pal), "fade_in": ClassicFade.steps_for(_dialogue_colours()),
		"wipe_in": (SH - WIPE_IN_FROM) / 2, "fade_0": 2 * maxi(c0[0], maxi(c0[1], c0[2])),
		"wipe_out": (WIPE_OUT_FROM + 20) / 2}


static func _dialogue_colours() -> Array:
	var out := []
	for i in 16:
		out.append(ClassicModels.dialogue_colour(i))
	return out


func _start_intro() -> void:
	phase = Phase.FADE_OUT
	_fade_k = 0
	_vs_acc = 0.0
	if view:
		view.visible = false
		_bg.visible = false
	cockpit_fade = ClassicFade.start(get_tree(), ClassicFade.Dir.OUT,
		ClassicFade.steps_for(ClassicModels.palette(GameState.planet))) if is_inside_tree() else null
	if cockpit_fade:
		cockpit_fade.set_process(false)   # stepped here


func _black() -> Array:
	var p := []
	for i in 16:
		p.append([0, 0, 0])
	return p


## One vertical retrace of the running transition.
func vsync() -> void:
	match phase:
		Phase.FADE_OUT:
			var done := cockpit_fade == null or cockpit_fade.step()
			if done:
				cockpit_fade = null
				phase = Phase.FADE_IN
				set_palette(_black())
				if view:
					view.visible = true
					_bg.visible = true
		Phase.FADE_IN:
			if fade_step(pal6, ClassicModels.DIALOGUE_PALETTE):
				phase = Phase.WIPE_IN
				_wipe = PackedByteArray()
				_wipe.resize(SW * SH)
				_wipe_b = WIPE_IN_FROM
			set_palette(pal6)
		Phase.WIPE_IN:
			wipe_in_step(_wipe, _wipe_src, _wipe_b)
			_wipe_b += 2
			if _wipe_b >= SH:
				phase = Phase.RUN
				_acc = 0.0
				_wipe = PackedByteArray()
		Phase.BEEPS:
			_beep_left -= 1.0 / VSYNC_HZ
			if _beep_left <= 0.0:
				phase = Phase.FADE_0
				_sub = 0
		Phase.FADE_0:
			_sub += 1
			if _sub >= 2:   # two retraces per step (17E4:20AF..20C2)
				_sub = 0
				var c0: Array = pal6[0]
				for ch in 3:
					c0[ch] = maxi(int(c0[ch]) - 1, 0)
				set_palette(pal6)
				if c0 == [0, 0, 0]:
					phase = Phase.WIPE_OUT
					_wipe_src = screen.duplicate()
					_wipe = screen.duplicate()
					_wipe_b = WIPE_OUT_FROM
		Phase.WIPE_OUT:
			wipe_out_step(_wipe, _wipe_src, _wipe_b)
			_wipe_b -= 2
			if _wipe_b <= -20:
				_close()
	_dirty = true


## Runs the transition until it reaches phase `p` (screenshots).
func finish_transition_to(p: Phase) -> void:
	var guard := 2000
	while phase != p and phase != Phase.RUN and phase != Phase.CLOSED and guard > 0:
		vsync()
		guard -= 1


## Runs the transition under way to its end at once (tests, screenshots).
func finish_transition() -> void:
	var guard := 2000
	while phase != Phase.RUN and phase != Phase.CLOSED and guard > 0:
		vsync()
		guard -= 1
	if phase == Phase.CLOSED and cockpit_fade:
		cockpit_fade.finish()
		cockpit_fade = null


func _close() -> void:
	phase = Phase.CLOSED
	if cockpit_fade and is_instance_valid(cockpit_fade):
		cockpit_fade.queue_free()
	# 30AF:06D4 blanks the DAC, EMPFD.CMP is drawn again and the planet palette fades in (17E4:3622..3687)
	cockpit_fade = ClassicFade.start(get_tree(), ClassicFade.Dir.IN,
		ClassicFade.steps_for(ClassicModels.palette(GameState.planet))) if is_inside_tree() else null
	finished.emit()


func _exit_tree() -> void:
	if phase in [Phase.FADE_OUT] and cockpit_fade and is_instance_valid(cockpit_fade):
		cockpit_fade.queue_free()   # swapped away (F2) mid-fade
	if _hid_cursor:
		_hid_cursor = false
		ClassicPointer.hide_system(false)


## The system cursor is hidden while over the screen (or while a transition owns the whole display).
func _update_cursor() -> void:
	var over := phase != Phase.RUN or (view != null and view.get_global_rect().has_point(get_global_mouse_position()))
	if over != _hid_cursor:
		_hid_cursor = over
		ClassicPointer.hide_system(over)


# ------------------------------------------------------------------ the loop

func _process(delta: float) -> void:
	if conv == null:
		return
	_update_cursor()
	if phase != Phase.RUN:
		if phase != Phase.CLOSED:
			_vs_acc = minf(_vs_acc + delta, 8.0 / VSYNC_HZ)
			while _vs_acc >= 1.0 / VSYNC_HZ and phase != Phase.RUN and phase != Phase.CLOSED:
				_vs_acc -= 1.0 / VSYNC_HZ
				vsync()
		_upload()
		return
	_acc = minf(_acc + delta, 4.0 / FPS)
	while _acc >= 1.0 / FPS:
		_acc -= 1.0 / FPS
		tick()
	_upload()


static func _in(p: Vector2i, r: Array) -> bool:
	return p.x >= r[0] and p.y >= r[1] and p.x <= r[2] and p.y <= r[3]


static func _hit(boxes: Array, p: Vector2i) -> int:
	for b in boxes:
		if p.x >= b[1] and p.y >= b[2] and p.x <= b[3] and p.y <= b[4]:
			return b[0]
	return -1


func pointer() -> Vector2i:
	return park_at if parked else cursor


func _park(p: Vector2i) -> void:
	park_at = p
	parked = true
	_warp(_clamp(p))   # 0A2F:1D7A also sets the driver's position (which it clamps into the limits)


func buttons() -> int:
	return _pulse if _pulse_ticks > 0 else _buttons


## One pass of the conversation loop.
func tick() -> void:
	match mode:
		Mode.MAIN:
			_main()
		Mode.YESNO:
			head.frame()
			_blit_head()
			_portrait()
			if buttons() != 0:
				DebugTools.speaker_tone(self, 3000.0, 0.05)
				var p := pointer()
				yesno_answer = 1 if _in(p, YES_BOX) else (0 if _in(p, NO_BOX) else 2)
				mode = Mode.YESNO_RELEASE
		Mode.YESNO_RELEASE:
			if buttons() == 0:
				DebugTools.speaker_tone(self, 5000.0, 0.05)
				if yesno_answer == 2:
					mode = Mode.YESNO
				else:
					limits = PANEL
					_park(PARK_AFTER_YESNO)
					mode = Mode.MAIN
					skip_to_outline = yesno_from_npc
					conv.answer_yes_no(yesno_answer == 1)
		Mode.WAIT_RELEASE0:
			if buttons() == 0:
				DebugTools.speaker_tone(self, 3000.0, 0.05)
				mode = Mode.WAIT_PRESS
		Mode.WAIT_PRESS:
			if buttons() != 0:
				DebugTools.speaker_tone(self, 3000.0, 0.05)
				mode = Mode.WAIT_RELEASE
		Mode.WAIT_RELEASE:
			if buttons() == 0:
				conv.wait_click = false
				mode = Mode.MAIN
				skip_to_outline = true
		Mode.END_PRESS:
			if buttons() != 0:
				mode = Mode.END_RELEASE
		Mode.END_RELEASE:
			if buttons() == 0:
				leave()
	if _pulse_ticks > 0:
		_pulse_ticks -= 1


func _main() -> void:
	if not skip_to_outline:
		if need_target:   # 17E4:2E03
			need_target = false
			head.set_mood(int(conv.npc.A), int(conv.npc.P))
			_park(PARK)
		if conv.step % 2 == 1 and ended_state == 0 and conv.waiting_yes_no.is_empty() and not conv.wait_click:
			_npc_turn()
			if mode != Mode.MAIN:
				return
	skip_to_outline = false
	# 17E4:2F26: while the NPC talks the pointer counts as being at (160, 40); the window outlines
	var p := pointer()
	if head.talk != 0:
		p = PARK
		if outline != 0:
			_outline(OUTLINE_TALK)
			outline = 0
	elif outline != 1:
		_outline(OUTLINE_IDLE)
		outline = 1
	head.frame()
	_blit_head()
	_portrait()
	# 17E4:31A1: the mask under the pointer, its line previewed
	grid = _hit(MASKS, p)
	if head.talk == 0 and ended_state == 0:
		hover = grid
		_preview(hover)
	grid = _hit(GRID, p)
	if head.talk != 0:
		head.talk -= 1
	# 17E4:33FA: clicks
	var b := buttons()
	if b == 0:
		latch = false
	if b != 2 and not (hover in Conversation.BUTTONS):
		b = 0
	if conv.step % 2 == 1 or head.talk != 0:
		b = 0
	if ended_state != 0 and head.talk == 0:
		tones(self, [5000.0, 1000.0])
		fill_rect(HEAD_WINDOW[0], HEAD_WINDOW[1], HEAD_WINDOW[2], HEAD_WINDOW[3], BLACK)
		mode = Mode.END_PRESS
		return
	if b == 0 or latch:
		return
	if b == 2:
		leave()
		return
	latch = true
	grid = hover
	DebugTools.speaker_tone(self, 3000.0, 0.05)
	said_cell = hover
	yesno_from_npc = false
	conv.choose(hover)
	if conv.ended:
		leave()   # the player's own line ended the talk: out at once (17E4:34EF -> 3516)
		return
	need_target = true


func _npc_turn() -> void:
	_in_npc_turn = true
	_npc_lines.clear()
	yesno_from_npc = true
	conv.npc_turn()
	_in_npc_turn = false
	var fin := ""
	if conv.ended and _npc_lines.size() > 0:
		fin = _npc_lines.pop_back()
	for t in _npc_lines:
		_bar_lines(t, NPC_BAR, NPC_Y, NPC_COLOUR)
		head.speak()
	if conv.ended:
		ended_state = 1
		_end_text(fin)
	if conv.wait_click and mode == Mode.MAIN:
		mode = Mode.WAIT_RELEASE0   # 17E4:08A3: wait for the button to be up, beep, wait for a click, beep


func _end_text(fin := "") -> void:
	if fin == "":
		var e: Dictionary = conv.db.model.end_text
		var rec := conv.db.find(int(e.scene), int(e.cell), int(e.step), int(conv.npc.npc_type))
		fin = conv._format(rec) if rec else "FIN DE COMMUNICATION"
	fill_rect(PLAYER_BAR[0], PLAYER_BAR[1], PLAYER_BAR[2], PLAYER_BAR[3], BLACK)
	text(fin.split("\n")[0], END_AT.x, END_AT.y, END_COLOUR)


## 17E4:038F at a player step: the line of `mask` (none: an empty one) in the top bar, unless already shown.
func _preview(mask: int) -> void:
	if conv.step % 2 == 1:
		return
	var key := [conv.scene, mask, conv.step]
	if key == cache:
		return
	cache = key
	_bar_lines(conv.preview(mask) if mask >= 0 else "", PLAYER_BAR, PLAYER_Y, PLAYER_COLOUR)


## Conversation.line_shown (DialogueUI forwards it).
func on_line(speaker: String, t: String, face_anim: Array) -> void:
	head.queue(face_anim)
	if speaker == "player":
		var key := [conv.scene, said_cell, conv.step]
		if key != cache:
			cache = key
			_bar_lines(t, PLAYER_BAR, PLAYER_Y, PLAYER_COLOUR)
	elif _in_npc_turn:
		_npc_lines.append(t)
	else:
		_bar_lines(t, NPC_BAR, NPC_Y, NPC_COLOUR)
		head.speak()


## Conversation.yes_no_requested: the OK / NO loop (17E4:094E).
func on_yes_no() -> void:
	mode = Mode.YESNO
	limits = YESNO_STRIP
	_park(PARK_YESNO)


## Leaving (17E4:3516): the head window blanked, the pointer hidden, five beeps, then the closing transition
## (vsync: colour 0 to black, the roll-up wipe) and back to the game (finished, the cockpit fading in).
func leave() -> void:
	if mode == Mode.DONE:
		return
	mode = Mode.DONE
	fill_rect(HEAD_WINDOW[0], HEAD_WINDOW[1], HEAD_WINDOW[2], HEAD_WINDOW[3], BLACK)
	pointer_shown = false   # 31C0:05F1
	tones(get_tree().root if is_inside_tree() else self, [3000.0, 5000.0, 1000.0, 7000.0, 6000.0])
	if phase != Phase.RUN:
		_close()   # left during the opening transition (not reachable in the original)
		return
	phase = Phase.BEEPS
	_beep_left = BEEP_SECONDS
	_vs_acc = 0.0
	_upload()


## Speaker beeps of 50 ms each, one after the other (300E:0036), in one stream.
static func tones(parent: Node, freqs: Array, seconds := 0.05) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 44100.0
	gen.buffer_length = seconds * freqs.size() + 0.1
	var pl := AudioStreamPlayer.new()
	pl.stream = gen
	pl.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(pl)
	pl.play()
	var pb := pl.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb:
		for hz in freqs:
			for i in int(gen.mix_rate * seconds):
				var v := 0.25 if int(i * 2.0 * float(hz) / gen.mix_rate) % 2 == 0 else -0.25
				pb.push_frame(Vector2(v, v))
	parent.get_tree().create_timer(seconds * freqs.size() + 0.2, true, false, true).timeout.connect(pl.queue_free)


# ------------------------------------------------------------------ input

func _clamp(p: Vector2i) -> Vector2i:
	return Vector2i(clampi(p.x, limits[0], limits[2]), clampi(p.y, limits[1], limits[3]))


## Puts the pointer somewhere (keyboard / pad), the OS pointer follows.
func move_pointer(p: Vector2i) -> void:
	cursor = _clamp(p)
	parked = false
	_warp(cursor)


## The (hidden) OS pointer put on screen pixel `p`, so the mouse moves on from where the pointer is.
func _warp(p: Vector2i) -> void:
	if view and view.size.x > 0 and is_inside_tree() and DisplayServer.get_name() != "headless" \
			and DisplayServer.window_is_focused() and not UserPaths.is_background():
		var at := view.get_global_transform_with_canvas() * ((Vector2(p) + Vector2(0.5, 0.5)) * view.size / Vector2(SW, SH))
		get_viewport().warp_mouse(at)


func click(b := 1) -> void:
	_pulse = b
	_pulse_ticks = 2


func _input(event: InputEvent) -> void:
	if conv == null or mode == Mode.DONE:
		return
	if event is InputEventMouseMotion:
		var lp := view.get_local_mouse_position() / view.size * Vector2(SW, SH) if view.size.x > 0 else Vector2.ZERO
		var raw := Vector2i(lp.floor())
		cursor = _clamp(raw)
		parked = false
		if raw != cursor and phase == Phase.RUN:
			_warp(cursor)   # the driver's position stays within the limits (0A2F:1A7A resets it)
		return
	if event is InputEventMouseButton:
		var bit := 1 if event.button_index == MOUSE_BUTTON_LEFT else (2 if event.button_index == MOUSE_BUTTON_RIGHT else 0)
		if bit:
			_buttons = (_buttons | bit) if event.pressed else (_buttons & ~bit)
			get_viewport().set_input_as_handled()
		return
	if phase != Phase.RUN:
		if event.is_pressed():
			get_viewport().set_input_as_handled()   # the transitions read nothing
		return
	if mode in [Mode.WAIT_PRESS, Mode.END_PRESS] and event.is_pressed() and not event.is_echo() \
			and not event is InputEventJoypadMotion:
		click()
		get_viewport().set_input_as_handled()
		return
	var yesno := mode in [Mode.YESNO, Mode.YESNO_RELEASE]
	for i in DialogueUI.TONE_ORDER.size():
		var action := "tone_%d" % (i + 1)
		if event is InputEventJoypadMotion and event.is_action(action):
			var down: bool = event.is_action_pressed(action)
			if down == _trigger_down.get(action, false):
				return
			_trigger_down[action] = down
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			if not yesno:
				move_pointer(MASK_CENTRES[DialogueUI.TONE_ORDER[i]])
				click()
			return
	if event.is_action_pressed("ui_accept"):
		click()
	elif event.is_action_pressed("toggle_mouse") or event.is_action_pressed("ui_cancel"):
		click(2)
	elif yesno and event.is_action_pressed("ui_left"):
		move_pointer(YES_CENTRE)
	elif yesno and event.is_action_pressed("ui_right"):
		move_pointer(NO_CENTRE)
	elif not yesno:
		var dirs := ["ui_left", "ui_up", "ui_right", "ui_down"]
		for d in 4:
			if event.is_action_pressed(dirs[d]):
				var at := _hit(MASKS, pointer())
				var links: Array = DialogueUI.FOCUS_LINKS.get(at, [4, 4, 4, 4])
				move_pointer(MASK_CENTRES[links[d]])
				break
		return
	else:
		return
	get_viewport().set_input_as_handled()
