class_name AgeScreen
extends Control
## A 320x200 VGA screen of the original look (AGE shell: cockpit / HUD, documentation computer, intro): a
## colour-index buffer plus an opacity mask (two R8 textures) (0 = a window onto what is behind, e.g. the 3D view), drawn
## through a 256-colour palette (age_indexed.gdshader), filling the window with square pixels, centred, like the
## 2D rooms (AgeRoom: same size and place, so a level change between a room and a 3D level does not jump).
## Drawing helpers work in original screen pixels: fill, blit (from AgeShellData sheets), text (EMPIRE8.LET),
## pointer. Call `commit()` after drawing to upload the frame.

const SW := 320
const SH := 200

var pixels := PackedByteArray()
var mask := PackedByteArray()
var view: TextureRect
var _tex: ImageTexture
var _mask_tex: ImageTexture
var _mat: ShaderMaterial
## Where the screen sits in the control (canvas units) and one original pixel's size.
var frame_rect := Rect2()
var px := 1.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pixels.resize(SW * SH)
	mask.resize(SW * SH)
	mask.fill(255)
	view = TextureRect.new()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://games/age/scripts/shell/age_indexed.gdshader")
	view.material = _mat
	add_child(view)
	_tex = ImageTexture.create_from_image(Image.create_from_data(SW, SH, false, Image.FORMAT_R8, pixels))
	_mask_tex = ImageTexture.create_from_image(Image.create_from_data(SW, SH, false, Image.FORMAT_R8, mask))
	view.texture = _tex
	_mat.set_shader_parameter("mask", _mask_tex)
	_mat.set_shader_parameter("src", _tex)


func _ready() -> void:
	resized.connect(layout)
	get_viewport().size_changed.connect(layout)
	layout.call_deferred()


func set_palette(tex: Texture2D) -> void:
	_mat.set_shader_parameter("palette", tex)


func set_brightness(b: float) -> void:
	_mat.set_shader_parameter("brightness", clampf(b, 0.0, 1.0))


func set_whiteness(w: float) -> void:
	_mat.set_shader_parameter("whiteness", clampf(w, 0.0, 1.0))


## Fills the window with square pixels, centred (integer scale when the window allows it, as the rooms).
func layout() -> void:
	if not is_inside_tree():
		return
	var area := get_viewport_rect().size
	var d := get_node_or_null("/root/Display")
	var ps: float = d.pixel_scale() if d and d.has_method("pixel_scale") else 1.0
	var p := area * ps
	var k := maxf(1.0, minf(p.x / SW, p.y / SH)) if p.x >= SW and p.y >= SH else minf(p.x / SW, p.y / SH)
	var s := Vector2(SW, SH) * k / ps
	view.size = s
	view.position = ((area - s) / 2.0 * ps).round() / ps
	frame_rect = Rect2(view.position, s)
	px = s.x / SW


## Window position -> screen pixel (unclamped).
func to_px(p: Vector2) -> Vector2i:
	if frame_rect.size.x <= 0:
		return Vector2i(-1, -1)
	return Vector2i(((p - frame_rect.position) / frame_rect.size * Vector2(SW, SH)).floor())


## Screen rect [l, r, t, b] (inclusive) -> window rect.
func rect_of(lrtb: Array) -> Rect2:
	return Rect2(frame_rect.position + Vector2(int(lrtb[0]), int(lrtb[2])) * px,
		Vector2(int(lrtb[1]) - int(lrtb[0]) + 1, int(lrtb[3]) - int(lrtb[2]) + 1) * px)


func commit() -> void:
	_tex.update(Image.create_from_data(SW, SH, false, Image.FORMAT_R8, pixels))
	_mask_tex.update(Image.create_from_data(SW, SH, false, Image.FORMAT_R8, mask))


# ------------------------------------------------------------------ drawing (original screen pixels)

func clear(c := 0, opaque := true) -> void:
	pixels.fill(c)
	mask.fill(255 if opaque else 0)


## Inclusive rect [l..r] x [t..b].
func fill(l: int, r: int, t: int, b: int, c: int) -> void:
	for y in range(maxi(t, 0), mini(b, SH - 1) + 1):
		for x in range(maxi(l, 0), mini(r, SW - 1) + 1):
			pixels[y * SW + x] = c
			mask[y * SW + x] = 255


## A see-through window (the 3D view behind the HUD).
func window(l: int, r: int, t: int, b: int) -> void:
	for y in range(maxi(t, 0), mini(b, SH - 1) + 1):
		for x in range(maxi(l, 0), mini(r, SW - 1) + 1):
			mask[y * SW + x] = 0


## Copies rows [t..b] of a whole 320-wide picture to row `at` (fast row copies).
func rows(src: PackedByteArray, t: int, b: int, at: int) -> void:
	for y in range(t, b + 1):
		var dy := at + y - t
		if dy < 0 or dy >= SH or (y + 1) * SW > src.size():
			continue
		var row := src.slice(y * SW, (y + 1) * SW)
		for x in SW:
			pixels[dy * SW + x] = row[x]
			mask[dy * SW + x] = 255


## Blits rect [l, r, t, b] of a 320-wide picture to (x, y); colour 0 transparent when `transparent`.
func blit(src: PackedByteArray, lrtb: Array, x: int, y: int, transparent := true) -> void:
	if lrtb.size() < 4 or int(lrtb[0]) < 0:
		return
	var l := int(lrtb[0])
	var t := int(lrtb[2])
	for sy in range(t, int(lrtb[3]) + 1):
		var dy := y + sy - t
		if dy < 0 or dy >= SH:
			continue
		for sx in range(l, int(lrtb[1]) + 1):
			var dx := x + sx - l
			if dx < 0 or dx >= SW or sy * SW + sx >= src.size():
				continue
			var c := src[sy * SW + sx]
			if transparent and c == 0:
				continue
			pixels[dy * SW + dx] = c
			mask[dy * SW + dx] = 255


## Text in EMPIRE8.LET (6x8 cells) at (x, y), colour c; `bg` >= 0 fills the cells first. Returns the width.
func text(x: int, y: int, s: String, c: int, bg := -1, clip := Rect2i(0, 0, SW, SH)) -> int:
	var codes := AgeShellData.codes(s)
	for i in codes.size():
		var gx := x + i * AgeShellData.GLYPH_W
		for gy in AgeShellData.GLYPH_H:
			var bits := AgeShellData.glyph_row(codes[i], gy)
			for bx in AgeShellData.GLYPH_W:
				var p := Vector2i(gx + bx, y + gy)
				if not clip.has_point(p):
					continue
				var on := (bits & (0x80 >> bx)) != 0
				if on:
					pixels[p.y * SW + p.x] = c
					mask[p.y * SW + p.x] = 255
				elif bg >= 0:
					pixels[p.y * SW + p.x] = bg
					mask[p.y * SW + p.x] = 255
	return codes.size() * AgeShellData.GLYPH_W


## Text centred on column cx.
func text_centred(cx: int, y: int, s: String, c: int, bg := -1, clip := Rect2i(0, 0, SW, SH)) -> void:
	text(cx - AgeShellData.text_width(s) / 2, y, s, c, bg, clip)


## The original pointer (13 8x8 frames from 2OM, hot spot 4,4; AgeRoomData.pointer) at screen pixel p.
func pointer(p: Vector2i, frame: int) -> void:
	var ptr := AgeRoomData.pointer()
	if ptr.is_empty():
		return
	var fr: Array = ptr.frames
	var pix: PackedByteArray = fr[clampi(frame, 0, fr.size() - 1)]
	var o: Vector2i = p - ptr.hot
	for y in 8:
		for x in 8:
			var q := o + Vector2i(x, y)
			if q.x < 0 or q.y < 0 or q.x >= SW or q.y >= SH:
				continue
			var c := pix[y * 8 + x]
			if c != 0:
				pixels[q.y * SW + q.x] = c
				mask[q.y * SW + q.x] = 255


func get_pixel(x: int, y: int) -> int:
	return pixels[y * SW + x] if x >= 0 and y >= 0 and x < SW and y < SH else -1
