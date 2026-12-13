class_name ClassicPointer
extends Control
## The original's mouse pointer, drawn by the game itself: the mouse driver only reports positions and buttons
## (INT 33h functions 3 / 4 / 7 / 8 / 0Fh, 33B7:11BA / 11F1) and never shows its own cursor. 31C0:001D installs
## a pointer (sprite, hot spot [190C] / [190E], size [402E] / [4030]), 31C0:01A9 moves it (the background under
## it saved and put back, the sprite put with colour 0 transparent and clipped to the pointer limits), 05F1 /
## 0642 hide / show it.
##
## Sprites (1E5D:06C7..072F): 13 frames, the EMPFACC.RXY pieces of the table DS:0B00 (16..22, 12, 13, 14, 15, 23,
## 11) each copied into a cleared 8x8 buffer; hot spot (4, 4) (1E5D:0A4D). The cockpit loop animates them
## (0A2F:0BDD -> 083D): every > 100 ms (RTC milliseconds) the frame steps 0 > 1 > .. > 7 > 0 (a turning diamond)
## and 8 > 9 > 10 > 11 > 0; while a button is down the frame is 8 (a click flashes 8..11, then back to 0). Over
## the 3D window (pointer rows 31..120) an armed weapon other than a mine shows the crosshair (piece 34 in a
## 15x9 buffer, hot spot (8, 5)), an armed tool piece 35 (16x16, hot (8, 8)); leaving the rows gives frame 0
## again, and no frame turns while a hand is armed. The conversation (17E4:2917) only moves the pointer
## (31C0:0591): it keeps the frame it had when the talk began, confined to the talk's limits.
##
## As a node: the classic cockpit's pointer in pointer mode, drawn pixel-exact in the 320x200 frame in the
## planet palette (ClassicCockpit adds it); the system cursor is hidden while it is over the frame.

const DIR := "res://data/classic/"
const FRAMES := [16, 17, 18, 19, 20, 21, 22, 12, 13, 14, 15, 23, 11]
const CROSSHAIR := 13   # sprite ids after the 13 frames
const TOOL := 14
const STEP_MS := 100
const VIEW_ROWS := Vector2i(31, 120)
## 0A2F:0877..09C9: the next frame after > 100 ms (8..11: the click flash)
const NEXT := {0: 1, 1: 2, 2: 3, 3: 4, 4: 5, 5: 6, 6: 7, 7: 0, 8: 9, 9: 10, 10: 11, 11: 0}

## The current pointer sprite, shared: the conversation takes over the cockpit's.
static var frame := 0
## Where the cockpit last drew it (original pixels; x < 0: not shown). The conversation's opening wipe shows it
## there (31C0:0642 redraws it at its last place before the screen is copied).
static var last_at := Vector2i(-1, -1)
static var _sprites: Array = []

var cc: ClassicCockpit
var _last_ms := 0
var _hid := false


static func load_assets() -> void:
	if not _sprites.is_empty():
		return
	var sheet := ClassicDialogue.decode_cmp(FileAccess.get_file_as_bytes(DIR + "EMPFACC.CMP"))
	var rects := ClassicDialogue.load_rxy(DIR + "EMPFACC.RXY")
	if rects.size() < 36:
		return
	for i in FRAMES:
		_sprites.append(_cut(sheet, rects[i], Vector2i(8, 8), Vector2i(4, 4)))
	_sprites.append(_cut(sheet, rects[34], Vector2i(15, 9), Vector2i(8, 5)))    # [31CC] (1E5D:0880..08E4)
	_sprites.append(_cut(sheet, rects[35], Vector2i(16, 16), Vector2i(8, 8)))   # [315A] (1E5D:089F..0915)


## A piece copied into a cleared buffer of `size` (307F:02D9; the part outside the buffer is dropped).
static func _cut(sheet: PackedByteArray, r: Rect2i, size: Vector2i, hot: Vector2i) -> Dictionary:
	var px := PackedByteArray()
	px.resize(size.x * size.y)
	for y in mini(r.size.y, size.y):
		for x in mini(r.size.x, size.x):
			px[y * size.x + x] = sheet[(r.position.y + y) * 320 + r.position.x + x]
	return {"size": size, "hot": hot, "px": px}


## Sprite `f` (0..12 frames, CROSSHAIR, TOOL): {size, hot, px (colour indices, 0 = transparent)}.
static func sprite(f: int) -> Dictionary:
	load_assets()
	return _sprites[clampi(f, 0, _sprites.size() - 1)] if not _sprites.is_empty() else {}


## 31C0:01A9..0423: sprite `f` with its hot spot at `p` put into `buf` (w x h colour indices), colour 0
## transparent, clipped to the pointer limits `lim` = [x1, y1, x2, y2] (inclusive) and to the buffer. The
## bottom test compares with the hot spot's x ([190C]) and cuts by its y ([190E]), as the original does.
## Calls `put(x, y, colour)` instead of writing when given (the cockpit draws rects).
static func draw_into(buf: PackedByteArray, w: int, h: int, f: int, p: Vector2i, lim: Array, put := Callable()) -> void:
	var s := sprite(f)
	if s.is_empty():
		return
	var size: Vector2i = s.size
	var hot: Vector2i = s.hot
	var data: PackedByteArray = s.px
	var wd := size.x
	var hd := size.y
	if p.x + size.x - hot.x > lim[2]:
		wd -= p.x + size.x - lim[2] - hot.x
	if p.y + size.y - hot.x > lim[3]:
		hd -= p.y + size.y - lim[3] - hot.y
	var offx := maxi(int(lim[0]) - (p.x - hot.x), 0)
	var offy := maxi(int(lim[1]) - (p.y - hot.y), 0)
	# 363D:030F copies the source rect (offx, offy)-(wd, hd), corners included, clipped to the sprite
	for sy in range(offy, mini(hd, size.y - 1) + 1):
		var ty := p.y - hot.y + sy
		if ty < 0 or ty >= h:
			continue
		for sx in range(offx, mini(wd, size.x - 1) + 1):
			var c := data[sy * size.x + sx]
			var tx := p.x - hot.x + sx
			if c != 0 and tx >= 0 and tx < w:
				if put.is_valid():
					put.call(tx, ty, c)
				else:
					buf[ty * w + tx] = c


## 0A2F:083D..0B03: the cockpit's frame for this pass. `armed` = "", "tool" or "weapon" ("mine" for an armed
## weapon of subtype 8), `held` = a mouse button down, `p` the pointer in original pixels.
static func cockpit_frame(f: int, elapsed_ms: int, armed: String, held: bool, p: Vector2i) -> int:
	if elapsed_ms > STEP_MS and armed == "":
		f = NEXT.get(f, f)
	if held and f != CROSSHAIR and f != TOOL:
		f = 8
	var in_view := p.y >= VIEW_ROWS.x and p.y <= VIEW_ROWS.y
	if armed == "weapon" and in_view:
		return CROSSHAIR
	if armed == "tool" and in_view:
		return TOOL
	if f == CROSSHAIR or f == TOOL:
		return 0
	return f


## Hides (on) / shows the system cursor, only switching between visible and hidden (captured is left alone).
static func hide_system(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if on and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Display.mouse(Input.MOUSE_MODE_HIDDEN)
	elif not on and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Display.mouse(Input.MOUSE_MODE_VISIBLE)


# ------------------------------------------------------------------ the cockpit's pointer (node)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 10
	load_assets()
	_last_ms = Time.get_ticks_msec()


## The pointer in original pixels (the mouse over the frame, or a screenshot hot spot).
func position_px() -> Vector2i:
	var m: Vector2 = cc.cockpit._mouse() if cc and cc.cockpit else get_viewport().get_mouse_position()
	var q := ((m - cc.frame_rect.position) / cc.px).floor()
	return Vector2i(clampi(int(q.x), 0, 319), clampi(int(q.y), 0, 199))


func _armed() -> String:
	var main: Node = self
	while main != null and not main.has_method("is_armed"):   # the game scene above the HUD
		main = main.get_parent()
	if main == null:
		return ""
	if main.is_armed("weapon"):
		var i: int = GameState.hand.get("weapon", -1)
		return "mine" if i >= 0 and int(GameState.item(i).get("kind", 0)) == 8 else "weapon"
	return "tool" if main.is_armed("tool") else ""


func _showing() -> bool:
	return cc != null and cc.visible and cc.cockpit != null and cc.cockpit.pointer


func _process(_delta: float) -> void:
	if cc == null or not cc.visible:
		if _hid:
			_hid = false
			hide_system(false)
		return
	var now := Time.get_ticks_msec()
	var armed := _armed()
	var f := cockpit_frame(frame, now - _last_ms, armed, Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT), position_px())
	if now - _last_ms > STEP_MS and armed == "":
		_last_ms = now
	frame = f
	var over := _showing() and cc.frame_rect.has_point(get_viewport().get_mouse_position())
	if over != _hid:
		_hid = over
		hide_system(over)
	queue_redraw()


func _exit_tree() -> void:
	if _hid:
		hide_system(false)


func _draw() -> void:
	var px := pixels()
	if px.is_empty():
		if not get_tree().paused:
			last_at = Vector2i(-1, -1)
		return
	draw_set_transform(cc.frame_rect.position, 0.0, cc.px)
	last_at = position_px()
	for p in px:
		draw_rect(Rect2(p.x, p.y, 1, 1), cc.pal[p.z])
	draw_set_transform_matrix(Transform2D.IDENTITY)


## What the cockpit draws now: the pointer's pixels as (x, y, colour index) in original pixels (the frame's
## 320x200), the sprite `frame` with its hot spot on position_px(); none outside pointer mode or while the
## closing fade shows the bare frame.
func pixels() -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	if not _showing() or cc.pal.size() < 16 or ClassicCockpit.bare_frame():
		return out
	draw_into(PackedByteArray(), 320, 200, frame, position_px(), [0, 0, 319, 199],
		func(x: int, y: int, c: int): out.append(Vector3i(x, y, c)))
	return out
