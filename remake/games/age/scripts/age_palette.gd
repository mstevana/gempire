class_name AgePalette
extends RefCounted
## AGE's VGA palettes: the level's CLT (JOUR_<p> / NUIT_<p>, export palettes/palettes.json) and the day / night
## blend (palettes/daynight.json; reveng age/docs/format_3d.md §2, export_formats.md "Day/night"):
##   * 0x00..0x0F per-planet flat colours, 0x10..0xDF 13 ramps of 16 (gradient faces), 0xE0..0xEF the sky
##     ramp (top of the view -> horizon), 0xF0..0xFF the ground ramp (horizon -> bottom);
##   * 0xE0..0xFF = (NUIT * w >> 5) + (JOUR * (32 - w) >> 5) with the night weight w 0..32 of the clock
##     (AgeState.night_weight_of), 0x70..0x7F a warm (day) to violet (night) ramp;
##   * PALETTE 21 / 22 flash overrides of the sky / ground (AgeState.sky_flash / ground_flash).
## The palette lives in a 256 x 1 texture; the AGE model materials (`material(lit)`, shaders/age_palette*.gdshader)
## look each face's colour index up in it, so a clock change only rewrites the texture. Entries 4..14 are the
## saved colours (the CLT's, or what a PALETTE op set: `set_entry`) x (64 - w) / 64 (1DEE:0E50; DOSBox
## 2026-10-04: M1_00's roads and flat models at half brightness at night).

## planet digit -> loaded tables
static var _clt := {}
static var _daynight := {}

## The entries the night dims from their saved colours (1DEE:0E50: 4..14).
const DIM_FIRST := 4
const DIM_LAST := 14

var planet := 1
var weight := 0
## A fixed CLT (from_clt): set_weight keeps its colours (no day / night blend).
var fixed := false
## 256 colours (sRGB) currently in the texture.
var colors := PackedColorArray()
var texture: ImageTexture
var _image: Image
var _jour := PackedColorArray()
## Entry overrides set by scripts (index -> Color), applied over the blend.
var overrides := {}
var _mat_lit: ShaderMaterial
var _mat_flat: ShaderMaterial


static func for_level(level_name: String) -> AgePalette:
	var p := AgePalette.new()
	p.planet = clampi(int(level_name.substr(1, 1)) if level_name.length() > 1 else 1, 1, 4)
	p._jour = clt("JOUR_%d.CLT" % p.planet)
	var b := base16(p.planet)
	for i in 16:
		p._jour[i] = b[i]
	p._image = Image.create(256, 1, false, Image.FORMAT_RGB8)
	p.texture = ImageTexture.create_from_image(p._image)
	p.set_weight(0)
	return p


## A 3D level's first 16 colours: not the CLT's but EMPIRE.EXE's built-in table of its planet (116C:0003, called
## at every 3D level load with the level code: code / 100 = 1 -> DS:05A4, 2 -> DS:0574, 4 -> DS:05D4, else
## DS:0544), copied to the saved colours [0x24BA] the night dims (4..14) and PALETTE 20 restores. DOSBox
## 2026-10-04, M1_00 by day: road colour 10 = (27, 15, 29) and the laser's 13 = (47, 39, 54) (JOUR_1.CLT has
## (24, 13, 26) and (43, 35, 49)). 6-bit values.
const PLANET_BASE16 := {
	1: [[0, 0, 0], [63, 0, 0], [0, 63, 0], [0, 0, 63], [26, 8, 0], [38, 16, 0], [50, 27, 0], [63, 41, 0], [0, 0, 0],
		[20, 9, 20], [27, 15, 29], [33, 22, 37], [40, 30, 46], [47, 39, 54], [56, 50, 63], [56, 56, 56]],
	2: [[0, 0, 0], [63, 0, 0], [0, 63, 0], [0, 0, 63], [26, 8, 0], [38, 16, 0], [50, 27, 0], [63, 41, 0], [0, 0, 0],
		[0, 13, 11], [4, 23, 21], [11, 33, 30], [22, 43, 40], [36, 53, 50], [56, 63, 62], [56, 56, 56]],
	3: [[0, 0, 0], [63, 0, 0], [0, 63, 0], [0, 0, 63], [26, 8, 0], [38, 16, 0], [50, 27, 0], [63, 41, 0], [8, 8, 13],
		[13, 13, 19], [18, 18, 25], [25, 25, 31], [31, 31, 37], [39, 39, 43], [47, 47, 49], [56, 56, 56]],
	4: [[0, 0, 0], [63, 0, 0], [0, 63, 0], [0, 0, 63], [26, 8, 0], [38, 16, 0], [50, 27, 0], [63, 41, 0], [0, 0, 0],
		[14, 6, 0], [24, 13, 3], [33, 22, 10], [43, 33, 19], [53, 45, 31], [63, 58, 47], [56, 56, 56]],
}


## The 16 base colours of planet p's 3D levels (PLANET_BASE16; planets other than 1, 2, 4 take table 3).
static func base16(p: int) -> PackedColorArray:
	var t: Array = PLANET_BASE16.get(p, PLANET_BASE16[3])
	var out := PackedColorArray()
	for c in t:
		out.append(_c6(c))
	return out


## A fixed palette from one CLT, without the day / night blend (a 2D level's own CLT: M3_00's 3D band draws
## in 2S3_00.CLT as it is, DOSBox 2026-10-04).
static func from_clt(name: String) -> AgePalette:
	var p := AgePalette.new()
	p.planet = 0
	p.fixed = true
	p._jour = clt(name)
	p._image = Image.create(256, 1, false, Image.FORMAT_RGB8)
	p.texture = ImageTexture.create_from_image(p._image)
	p.set_weight(0)
	return p


## A CLT palette from palettes.json as 256 colours (black if missing).
static func clt(name: String) -> PackedColorArray:
	if _clt.is_empty():
		var path := Game.get_def("age").data("palettes/palettes.json")
		var d = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		if d is Dictionary:
			_clt = d.get("palettes", {})
	var out := PackedColorArray()
	var rgb: Array = _clt.get(name, {}).get("rgb8", [])
	for i in 256:
		out.append(Color8(int(rgb[i][0]), int(rgb[i][1]), int(rgb[i][2])) if i < rgb.size() else Color.BLACK)
	return out


static func _dn() -> Dictionary:
	if _daynight.is_empty():
		var path := Game.get_def("age").data("palettes/daynight.json")
		var d = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		if d is Dictionary:
			_daynight = d
	return _daynight


static func _c6(v: Array) -> Color:
	# 6-bit DAC -> 8-bit as the export's rgb8 does (v * 255 / 63)
	return Color8(int(v[0]) * 255 / 63, int(v[1]) * 255 / 63, int(v[2]) * 255 / 63)


## Rebuilds the palette for night weight w (0 day .. 32 night).
func set_weight(w: int) -> void:
	weight = clampi(w, 0, 32)
	colors = _jour.duplicate()
	var dn := _dn() if not fixed else {}
	var blend: Array = dn.get("blend_e0_by_planet_and_weight", {}).get(str(planet), {}).get("tables_6bit", [])
	if weight < blend.size():
		var t: Array = blend[weight]
		for i in mini(t.size(), 32):
			colors[0xE0 + i] = _c6(t[i])
	var ramp: Array = dn.get("ramp_70_by_weight", [])
	if weight < ramp.size():
		var r: Array = ramp[weight]
		for i in mini(r.size(), 16):
			colors[0x70 + i] = _c6(r[i])
	for k in overrides:
		colors[int(k)] = overrides[k]
	# entries 4..14: the saved colours (the CLT's, or a PALETTE op's) x (64 - w) / 64 per 6-bit channel
	# (1DEE:0E50..0EDD: [0x24BA] x (64 - w) >> 6), so the flat-coloured models and the roads dim to half at night
	for i in range(DIM_FIRST, DIM_LAST + 1):
		colors[i] = dimmed(overrides.get(i, _jour[i]), weight)
	_write()


## The player's hit flash (2011:11A9..1259): entries 0x10..0xDF (the gradient ramps and the dashboard's 0x70
## ramp; not 0..15, not the sky / ground) x k / 20 per 6-bit channel, clamped to 63, for k = 20, 36, 52, 68, one
## VGA retrace each, then the palette back. DOSBox 2026-10-04 (M1_00, the robot guard's shots): the dashboard
## turns gold-white for three frames (~43 ms) at every hit; the view's flat colours and the sky do not change.
## k = 20: no flash. Only the texture changes (`colors` keeps the plain palette).
var flash_k := 20


func set_flash(k: int) -> void:
	if k == flash_k:
		return
	flash_k = k
	_write()


func _write() -> void:
	for i in 256:
		var c := colors[i]
		if flash_k != 20 and i >= 0x10 and i < 0xE0:
			c = Color8(mini(roundi(c.r * 63.0) * flash_k / 20, 63) * 255 / 63,
				mini(roundi(c.g * 63.0) * flash_k / 20, 63) * 255 / 63,
				mini(roundi(c.b * 63.0) * flash_k / 20, 63) * 255 / 63)
		_image.set_pixel(i, 0, c)
	texture.update(_image)


## One of the entries 4..14 at night weight w: each 6-bit channel x (64 - w) >> 6 (w 32 = half).
static func dimmed(c: Color, w: int) -> Color:
	var f := 64 - clampi(w, 0, 32)
	var r := (roundi(c.r * 63.0) * f) >> 6
	var g := (roundi(c.g * 63.0) * f) >> 6
	var b := (roundi(c.b * 63.0) * f) >> 6
	return Color8(r * 255 / 63, g * 255 / 63, b * 255 / 63)


## A script-set entry (PALETTE op, flashes); null clears it.
func set_entry(i: int, c) -> void:
	if c == null:
		overrides.erase(i)
	else:
		overrides[i] = c
	set_weight(weight)


func color(i: int) -> Color:
	return colors[i] if i >= 0 and i < colors.size() else Color.BLACK


## The sky (0xE0..0xEF, top -> horizon) and ground (0xF0..0xFF, horizon -> bottom) ramps.
func sky_ramp() -> PackedColorArray:
	return colors.slice(0xE0, 0xF0)


func ground_ramp() -> PackedColorArray:
	return colors.slice(0xF0, 0x100)


## The model material: lit (remake look) or flat and unlit (classic look, the original's colours).
func material(lit: bool) -> ShaderMaterial:
	if lit:
		if _mat_lit == null:
			_mat_lit = ShaderMaterial.new()
			_mat_lit.shader = load("res://shaders/age_palette.gdshader")
			_mat_lit.set_shader_parameter("palette", texture)
		return _mat_lit
	if _mat_flat == null:
		_mat_flat = ShaderMaterial.new()
		_mat_flat.shader = load("res://shaders/age_palette_flat.gdshader")
		_mat_flat.set_shader_parameter("palette", texture)
	return _mat_flat
