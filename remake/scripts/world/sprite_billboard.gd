class_name SpriteBillboard
extends Node3D
## An AGE sprite model (.3D v5 with word 2 = -1: every creature, NPC and the desert plants / rocks; reveng
## age/docs/format_3d.md §1 "Sprite models") drawn as an upright billboard of its pre-drawn distance frames
## (export: games/age/data/sprites/sprites.json + sprites/<MODEL>/<slot>_f<frame>.png, colour 0 transparent).
##
## The original (2B22:06E1..080C) takes the first of 8 slots whose frame is >= 0 and whose max depth is beyond
## the object's view depth, and blits that frame of the world sprite sheet at a FIXED screen size, anchored
## bottom-centre at the object's position: no run-time scaling, the smaller frames stand in for distance.
##   * Classic look (`classic`, F2): exactly that. Within a slot the frame keeps its screen size, so its world
##     size is pixels x depth / focal (the .3DW header focal, w3C: 200 or 250); beyond the last slot (or the
##     draw limit) nothing is drawn; nearest filtering.
##   * Remake look: the sharpest frame (slot 0) at one world size (the median of every slot's
##     pixels x max depth / focal), filtered; always drawn (detail at maximum, as GE). A placeholder until
##     the model's remake art exists.
## Created by Model3D.instantiate for sprite models; GE has none.

## The classic look is on (set by the AGE host when F2 switches).
static var classic := false
## The world's focal length in screen pixels (.3DW header w3C, 2C81:0247); set by the AGE host.
static var focal := 200.0
## sprites.json of the current game (cleared with the data folder).
static var _index := {}
static var _index_dir := ""
static var _tex_cache := {}
## AGE sprite animation (classic look): the original's render hook (1631:3D2D) rewrites a sprite MODEL's slot-0
## frame (Beings' idle / blink / wind-up, creatures' two-frame walk and attack; AgeCombat.anim_pass). `frame0`
## is the frame this object is drawn with in its nearest slot (-1 = the model's own); other slots are unchanged.
var frame0 := -1
## Classic look: no sprite is drawn while AGE's missile camera flies (1631:3D3E, [0x85D] = 0).
static var hidden_all := false
static var _doc := {}
static var _sheet_cache := {}

var model_name := ""
## Slots with a frame: [{dist, png, size: Vector2}], in slot order.
var slots: Array = []
var draw_limit := -1
var world_px := 0.0   # remake-look metres per frame pixel
var sprite: Sprite3D


static func create(m: Model3D) -> SpriteBillboard:
	var b := SpriteBillboard.new()
	b.name = m.name.get_basename()
	b.model_name = m.name.get_basename().to_upper()
	b.draw_limit = int(m.sprite.get("draw_limit", -1))
	var info: Dictionary = _sprites().get(m.name.to_upper(), {})
	var frames: Array = info.get("frames", [])
	for f in frames:
		if not f is Dictionary or int(f.get("frame", -1)) < 0 or String(f.get("png", "")) == "":
			continue
		var sz: Array = f.get("size", [1, 1])
		b.slots.append({"dist": int(f.get("max_depth", 0)), "png": Game.data("sprites/" + String(f.png)),
			"size": Vector2(sz[0], sz[1]), "frame": int(f.get("frame", -1)), "slot": int(f.get("slot", -1))})
	if b.slots.is_empty():  # no export entry: the raw slots without images
		var d: PackedInt32Array = m.sprite.get("dist", PackedInt32Array())
		var fr: PackedInt32Array = m.sprite.get("frame", PackedInt32Array())
		for k in mini(d.size(), fr.size()):
			if fr[k] >= 0:
				b.slots.append({"dist": d[k], "png": "", "size": Vector2(16, 16)})
	b.sprite = Sprite3D.new()
	b.sprite.name = "Frame"
	b.sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	b.sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	b.sprite.shaded = false
	b.sprite.double_sided = true
	b.add_child(b.sprite)
	b._set_slot(0)
	return b


## The world height in original units of slot k's frame: pixels x max depth / focal.
func slot_height(k: int) -> float:
	var s: Dictionary = slots[k]
	return s.size.y * float(s.dist) / focal


func _ready() -> void:
	var hs := []
	for k in slots.size():
		hs.append(slot_height(k))
	hs.sort()
	var h: float = hs[hs.size() / 2] if not hs.is_empty() else 16.0
	world_px = h / maxf(slots[0].size.y, 1.0) * Model3D.unit_scale if not slots.is_empty() else Model3D.unit_scale
	_apply_look()


var _slot := -1
var _shown_frame := -1
var _look_classic := false


func _set_slot(k: int) -> void:
	if k < 0 or k >= slots.size():
		return
	# the nearest slot (original slot 0) shows the animation frame when one is set (classic look)
	var anim := classic and k == 0 and frame0 >= 0 and int(slots[0].get("slot", 0)) == 0 \
		and frame0 != int(slots[0].get("frame", -1))
	var f := frame0 if anim else -1
	if k == _slot and f == _shown_frame:
		return
	_slot = k
	_shown_frame = f
	if anim:
		var t := frame_texture(model_name, frame0)
		if t != null:
			sprite.texture = t
			sprite.offset = Vector2(0, t.get_height() * 0.5)
			return
	var png: String = slots[k].png
	sprite.texture = _texture(png)
	sprite.offset = Vector2(0, slots[k].size.y * 0.5)  # bottom-centre on the object's position


## The picture of frame `frame` of sprite model `model` (no extension) as the original blits it: the rect of the
## model's world sheet (1MOND / 1MOND1 / 1MOND2) with the model's creature band sheet (1H* / 1B*) copied into
## its band rows (export: sprites.json "bands"), colour 0 transparent. null when the data has no such rect.
static func frame_texture(model: String, frame: int) -> Texture2D:
	var key := "%s#%d" % [model.to_upper(), frame]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var img := frame_image(model, frame)
	var t: Texture2D = ImageTexture.create_from_image(img) if img else null
	_tex_cache[key] = t
	return t


static func frame_image(model: String, frame: int) -> Image:
	var info: Dictionary = _sprites().get(model.to_upper() + ".3D", {})
	var sheet := String(info.get("sheet", ""))
	var rects: Array = _doc.get("sheets", {}).get(sheet, {}).get("rects_lrtb", [])
	if sheet == "" or frame < 0 or frame >= rects.size():
		return null
	var img := _sheet_image(sheet, String(info.get("band_sheet", "")), String(info.get("band", "")))
	var r: Array = rects[frame]
	var rect := Rect2i(int(r[0]), int(r[2]), int(r[1]) - int(r[0]) + 1, int(r[3]) - int(r[2]) + 1)
	if img == null or rect.size.x <= 0 or rect.size.y <= 0 or not Rect2i(0, 0, img.get_width(), img.get_height()).encloses(rect):
		return null
	return img.get_region(rect)


## The world sheet with a band sheet's 66 rows copied in (cached per combination).
static func _sheet_image(sheet: String, band_sheet: String, band: String) -> Image:
	var key := "%s|%s|%s" % [sheet, band_sheet, band]
	if _sheet_cache.has(key):
		return _sheet_cache[key]
	var img := _image(Game.data("sprites/sheets/%s.png" % sheet))
	if img:
		var rows: Dictionary = _doc.get("bands", {}).get("rows", {}).get(sheet, {})
		var bi := _image(Game.data("sprites/sheets/%s.png" % band_sheet)) if band_sheet != "" else null
		if bi and rows.has(band):
			var y0 := int(rows[band])
			var h := mini(int(rows.get("height", 66)), img.get_height() - y0)
			img.blit_rect(bi, Rect2i(0, 0, bi.get_width(), h), Vector2i(0, y0))
	_sheet_cache[key] = img
	return img


## An RGBA8 copy of a picture: the imported texture's image, or the source file (headless runs, whose dummy
## renderer keeps no texture data).
static func _image(path: String) -> Image:
	var img: Image = null
	var t := _texture(path)
	if t:
		img = t.get_image()
	if img == null or img.is_empty():
		img = Image.load_from_file(ProjectSettings.globalize_path(path)) if FileAccess.file_exists(path) else null
	if img == null or img.is_empty():
		return null
	img = img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


static func _texture(path: String) -> Texture2D:
	if path == "":
		return null
	if _tex_cache.has(path):
		return _tex_cache[path]
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex_cache[path] = t
	return t


func _apply_look() -> void:
	_look_classic = classic
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST if classic else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# remake look: alpha to coverage softens the cut-out edge under MSAA (README "Anti-aliasing"); classic: a hard cut
	sprite.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_OFF if classic 		else BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	if not classic:
		_set_slot(0)
		sprite.pixel_size = world_px
		sprite.visible = true


func _process(_delta: float) -> void:
	if _look_classic != classic:
		_apply_look()
	if not classic or slots.is_empty():
		return
	if hidden_all:
		sprite.visible = false
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var depth := -(cam.global_transform.affine_inverse() * global_position).z / Model3D.unit_scale
	var k := -1
	for i in slots.size():
		if slots[i].dist > depth:
			k = i
			break
	var shown := k >= 0 and depth > 0.0 and (draw_limit < 0 or depth < draw_limit)
	sprite.visible = shown
	if shown:
		_set_slot(k)
		sprite.pixel_size = maxf(depth, 1.0) / focal * Model3D.unit_scale


static func _sprites() -> Dictionary:
	var dir := Game.data("sprites/")
	if _index_dir != dir:
		_index_dir = dir
		_index = {}
		_tex_cache.clear()
		var p := dir + "sprites.json"
		if FileAccess.file_exists(p):
			var d = JSON.parse_string(FileAccess.get_file_as_string(p))
			if d is Dictionary:
				_index = d.get("sprites", {})
				_doc = d
			_sheet_cache.clear()
	return _index
