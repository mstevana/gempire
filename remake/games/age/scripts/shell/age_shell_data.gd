class_name AgeShellData
extends RefCounted
## Data of the AGE presentation shell (cockpit / HUD, documentation computer, intro), written by
## games/age/scripts/shell/make_shell_data.py into games/age/data/shell/: shell.json (palettes, sheet rect tables,
## HUD layout, docs scenes, intro animations) and raw 320x200 colour-index pictures (<NAME>.idx). Also the
## original font EMPIRE8.LET (6x8, games/age/data/fonts/) and the original pointer (the rooms' pointer.json).

const DIR := "res://games/age/data/shell/"
const SW := 320
const SH := 200

static var _json := {}
static var _idx := {}
static var _font := PackedByteArray()
static var _pal_tex := {}


static func data() -> Dictionary:
	if _json.is_empty():
		var path := DIR + "shell.json"
		if FileAccess.file_exists(path):
			var d = JSON.parse_string(FileAccess.get_file_as_string(path))
			if d is Dictionary:
				_json = d
	return _json


static func section(name: String) -> Dictionary:
	return data().get(name, {})


## Raw colour indices of a 320x200 picture (empty if missing).
static func sheet(name: String) -> PackedByteArray:
	if not _idx.has(name):
		var path := DIR + name + ".idx"
		_idx[name] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	return _idx[name]


## [l, r, t, b] rects of a picture's RXY (the export's, or the extracted RXY for ANI pictures).
static func rects(name: String) -> Array:
	return data().get("sheets", {}).get(name, {}).get("rects_lrtb", [])


## A CLT as 6-bit [r, g, b] entries (256).
static func palette6(name: String) -> Array:
	return data().get("palettes", {}).get(name, [])


## A CLT as a 256x1 RGB8 texture (the DAC's 6 bits widened as the rooms do: v << 2 | v >> 4).
static func palette_texture(name: String) -> ImageTexture:
	if not _pal_tex.has(name):
		_pal_tex[name] = texture_of6(palette6(name))
	return _pal_tex[name]


static func texture_of6(p6: Array) -> ImageTexture:
	var b := PackedByteArray()
	b.resize(256 * 3)
	for i in mini(p6.size(), 256):
		var c: Array = p6[i]
		for k in 3:
			var v := int(c[k])
			b[i * 3 + k] = (v << 2) | (v >> 4)
	return ImageTexture.create_from_image(Image.create_from_data(256, 1, false, Image.FORMAT_RGB8, b))


static func colour6(p6: Array, i: int) -> Color:
	if i < 0 or i >= p6.size():
		return Color.BLACK
	var c: Array = p6[i]
	return Color8((int(c[0]) << 2) | (int(c[0]) >> 4), (int(c[1]) << 2) | (int(c[1]) >> 4), (int(c[2]) << 2) | (int(c[2]) >> 4))


# ------------------------------------------------------------------ font EMPIRE8.LET (6x8)

## GE .LET layout: u8 w, u8 h, u8 first, u8 last, then h bytes per glyph (bit 7 = leftmost pixel).
static func font() -> PackedByteArray:
	if _font.is_empty():
		var path := "res://games/age/data/fonts/EMPIRE8.LET"
		if FileAccess.file_exists(path):
			_font = FileAccess.get_file_as_bytes(path)
	return _font


const GLYPH_W := 6
const GLYPH_H := 8

## Code page 437 (0x80..0xFF) as the export decoded it: Unicode -> font code by position in this string.
const CP437_HIGH := "ÇüéâäàåçêëèïîìÄÅÉæÆôöòûùÿÖÜ¢£¥₧ƒáíóúñÑªº¿⌐¬½¼¡«»░▒▓│┤╡╢╖╕╣║╗╝╜╛┐└┴┬├─┼╞╟╚╔╩╦╠═╬╧╨╤╥╙╘╒╓╫╪┘┌█▄▌▐▀αßΓπΣσµτΦΘΩδ∞φε∩≡±≥≤⌠⌡÷≈°∙·√ⁿ²■\u00a0"
const FALLBACK := {"À": "A", "Á": "A", "Â": "A", "È": "E", "Ê": "E", "Ë": "E", "Í": "I", "Î": "I", "Ï": "I",
	"Ó": "O", "Ô": "O", "Ú": "U", "Ù": "U", "Û": "U", "œ": "oe", "Œ": "OE", "’": "'", "‘": "'", "“": "'",
	"”": "'"}
## Speaker marks of the monologue lines (DIALOG<L>.DAG raw text): ONE glyph each, the opening code at the start
## of a row and the closing one elsewhere (the raw bytes: "È CÇntrÇl here, your computer friend!Ç",
## "Ë Careful! Activate the laser!Ì"; DOSBox 2026-10-04 draws one face per byte, the remake drew two).
const MARKS := {"{robot}": [0xC8, 0xC7], "{alert}": [0xCB, 0xCC]}


## Font codes of a string: ASCII as is, code page 437 letters and graphics by their code, "{robot}" /
## "{alert}" as one glyph (MARKS); unknown characters become "?". "°" is the font's "#" (a degree sign).
static func codes(text: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	var i := 0
	while i < text.length():
		if text[i] == "{":
			var hit := false
			for m in MARKS:
				if text.substr(i, m.length()) == m:
					out.append(MARKS[m][0] if out.is_empty() else MARKS[m][1])
					i += m.length()
					hit = true
					break
			if hit:
				continue
		var ch := text[i]
		i += 1
		var u := ch.unicode_at(0)
		if ch == "°":
			out.append(0x23)
		elif ch == "Ã":   # the level texts' export decodes the robot face's closing byte 0xC7 as "Ã" (M5_00 MSG)
			out.append(0xC7)
		elif u >= 0x20 and u < 0x7F:
			out.append(u)
		elif CP437_HIGH.find(ch) >= 0:
			out.append(0x80 + CP437_HIGH.find(ch))
		elif FALLBACK.has(ch):
			for c in FALLBACK[ch]:
				out.append(c.unicode_at(0))
		else:
			out.append(0x3F)
	return out


## Pixels (bits) of glyph `code` row `y`, 0 if outside the font.
static func glyph_row(code: int, y: int) -> int:
	var f := font()
	if f.size() < 4:
		return 0
	var w := f[0]
	var h := f[1]
	var first := f[2]
	var last := f[3]
	if code < first or code > last or y < 0 or y >= h or w <= 0:
		return 0
	var at := 4 + (code - first) * h + y
	return f[at] if at < f.size() else 0


static func text_width(text: String) -> int:
	return codes(text).size() * GLYPH_W
