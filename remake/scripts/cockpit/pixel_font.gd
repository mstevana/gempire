class_name PixelFont
extends RefCounted
## The original HUD font EMPIRE8.LET (6x6 cells, codes 0x20..0xE1, reveng ge/docs/format_2d.md), from
## res://cockpit/font8.png (built by cockpit/make_assets.py: 16 glyphs per row in 8x8 cells, glyph at +1,+1).
## Codes above 0x7F are the game's CP437-like accented letters.

const CELL := 6
const FIRST := 0x20
const LAST := 0xE1

## unicode -> font code for the accented letters the font has
const ACCENTS := {
	"ü": 0x81, "é": 0x82, "â": 0x83, "ä": 0x84, "à": 0x85, "å": 0x86, "ç": 0x87, "ê": 0x88, "ë": 0x89,
	"è": 0x8A, "ï": 0x8B, "î": 0x8C, "ì": 0x8D, "Ä": 0x8E, "Å": 0x8F, "É": 0x90, "ô": 0x93, "ö": 0x94,
	"ò": 0x95, "û": 0x96, "ù": 0x97, "á": 0xA0, "í": 0xA1, "ó": 0xA2, "ú": 0xA3, "ñ": 0xA4,
}
## letters the font lacks -> closest it has
const FALLBACK := {
	"À": "A", "Â": "A", "Ç": "C", "È": "E", "Ê": "E", "Ë": "E", "Î": "I", "Ï": "I", "Ô": "O", "Ö": "O",
	"Ù": "U", "Û": "U", "Ü": "U", "ß": "ss", "œ": "oe", "Œ": "OE", "’": "'", "°": "o", "·": ".",
}

static var _tex: Texture2D


static func texture() -> Texture2D:
	if _tex == null:
		_tex = load("res://cockpit/font8.png")
	return _tex


## Font codes for a string (unknown characters become "?").
static func codes(text: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	for ch in text:
		if ACCENTS.has(ch):
			out.append(ACCENTS[ch])
		elif FALLBACK.has(ch):
			for c in FALLBACK[ch]:
				out.append(c.unicode_at(0))
		else:
			var u := ch.unicode_at(0)
			out.append(u if u >= FIRST and u <= 0x7E else 0x3F)
	return out


static func width(text: String, scale := 1.0) -> float:
	return codes(text).size() * CELL * scale


## Draws `text` with its top-left at `pos`; `scale` = size of one font pixel in the current transform.
static func draw(ci: CanvasItem, pos: Vector2, text: String, color: Color, scale := 1.0, max_chars := -1) -> void:
	draw_codes(ci, pos, codes(text), color, scale, max_chars)


static func draw_codes(ci: CanvasItem, pos: Vector2, cs: PackedInt32Array, color: Color, scale := 1.0, max_chars := -1) -> void:
	var tex := texture()
	var n := cs.size() if max_chars < 0 else mini(cs.size(), max_chars)
	for i in n:
		var g := cs[i] - FIRST
		if g <= 0 or cs[i] > LAST:
			continue
		var src := Rect2((g % 16) * 8 + 1, (g / 16) * 8 + 1, CELL, CELL)
		ci.draw_texture_rect_region(tex, Rect2(pos + Vector2(i * CELL * scale, 0), Vector2(CELL, CELL) * scale), src, color)
