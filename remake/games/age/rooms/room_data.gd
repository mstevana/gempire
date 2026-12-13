class_name AgeRoomData
extends RefCounted
## One AGE 2D room (a 2D level: M2_01, M3_00, M5_00, M6_00..04, M9_00) as the room scene needs it, read from
## games/age/data/rooms/scene/ (written by games/age/rooms/make_room_data.py from the reveng export).
## Everything stays in the original's terms: 8-bit colour indices on 320-wide surfaces, the room's 256-entry
## 6-bit palette (its CLT), rects as [left, right, top, bottom] inclusive, hotspot keys -(1000 + i).

const DIR := "res://games/age/data/rooms/scene/"
const SW := 320
const SH := 200

static var _all := {}
static var _idx_cache := {}
static var _pointer := {}

var level := ""
## Height of the room surface ([0x28CC] = the level header's first byte): the band shown on screen, centred
## vertically at row 100 - view_height / 2 (0357:0D44, mouse limits 0357:0D67).
var view_height := 140
var palette_name := ""
## 256 x [r, g, b], 6-bit DAC values.
var palette6: Array = []
## 320 x 200 colour indices of the backdrop (1S/2S picture), empty when the level has none (M3_00: the level's
## 3D world is drawn in the band instead).
var backdrop := PackedByteArray()
var viewport_lrtb: Array = []
## [{index, key, rect_lrtb, enabled_at_load, triggers}]
var hotspots: Array = []
## ANI picture slot (int) -> {name, pixels: PackedByteArray 320x200, rects: Array of [l, r, t, b]}
var sheets := {}
## [{index, name, transparent, fps, frames: [[[pict, rect, x, y], ...], ...]}]
var layers: Array = []
## Action and label triggers of the level: [{index, key, event, param, offset}]
var triggers: Array = []
## The level script as instructions [pc, op, mnemonic, args] (no text).
var code: Array = []


static func levels() -> Array:
	_load_all()
	var l: Array = _all.keys()
	l.sort()
	return l


static func has_room(lv: String) -> bool:
	_load_all()
	return _all.has(lv)


static func load_room(lv: String) -> AgeRoomData:
	_load_all()
	if not _all.has(lv):
		push_error("AgeRoomData: no 2D room %s" % lv)
		return null
	var d: Dictionary = _all[lv]
	var r := AgeRoomData.new()
	r.level = lv
	r.view_height = int(d.view_height)
	r.palette_name = str(d.palette)
	r.palette6 = d.palette6
	if d.backdrop != null:
		r.backdrop = _idx(str(d.backdrop))
	r.viewport_lrtb = d.viewport_lrtb if d.viewport_lrtb != null else []
	r.hotspots = d.hotspots
	for slot in d.sheets:
		var s: Dictionary = d.sheets[slot]
		r.sheets[int(slot)] = {"name": s.name, "pixels": _idx(str(s.file)), "rects": s.rects_lrtb}
	r.layers = d.layers
	r.triggers = d.triggers
	r.code = d.script
	return r


static func _load_all() -> void:
	if not _all.is_empty():
		return
	var f := FileAccess.open(DIR + "room_scenes.json", FileAccess.READ)
	if f == null:
		push_error("AgeRoomData: %sroom_scenes.json missing (run games/age/rooms/make_room_data.py)" % DIR)
		return
	_all = JSON.parse_string(f.get_as_text()).rooms


static func _idx(file: String) -> PackedByteArray:
	if not _idx_cache.has(file):
		var b := FileAccess.get_file_as_bytes(DIR + file)
		if b.size() != SW * SH:
			push_error("AgeRoomData: %s is %d bytes, expected 64000" % [file, b.size()])
			b.resize(SW * SH)
		_idx_cache[file] = b
	return _idx_cache[file]


## The original pointer (EMPIRE 10C3:06A2): {hot: Vector2i, step_ms, cycle: Array, held_frame, frames: Array of
## PackedByteArray 8x8}.
static func pointer() -> Dictionary:
	if _pointer.is_empty():
		var f := FileAccess.open(DIR + "pointer.json", FileAccess.READ)
		if f == null:
			return {}
		var d: Dictionary = JSON.parse_string(f.get_as_text())
		var frames: Array = []
		for fr in d.frames:
			frames.append(Marshalls.base64_to_raw(fr.pixels))
		_pointer = {"hot": Vector2i(int(d.hot[0]), int(d.hot[1])), "step_ms": int(d.step_ms), "cycle": d.cycle,
			"held_frame": int(d.held_frame), "frames": frames}
	return _pointer


## The first enabled hotspot whose rect holds `p` (surface coordinates), in index order as the original's test
## (0357:10A7..1119: left <= x <= right, top <= y <= bottom; a disabled hotspot has its right edge negated by
## op HOTSPOT, so nothing is inside). -1 = none.
static func hit(spots: Array, enabled: Array, p: Vector2i) -> int:
	for i in spots.size():
		if i < enabled.size() and not enabled[i]:
			continue
		var r: Array = spots[i].rect_lrtb
		if p.x >= int(r[0]) and p.x <= int(r[1]) and p.y >= int(r[2]) and p.y <= int(r[3]):
			return i
	return -1


## The action triggers a click on hotspot `i` raises with action code `action`: event action(key -(1000 + i),
## action) runs every trigger with that key whose param is the code (0 = any code).
func click_triggers(i: int, action: int) -> Array:
	var key := -(1000 + i)
	var out: Array = []
	for t in triggers:
		if t.event == "action" and int(t.key) == key and (int(t.param) == 0 or int(t.param) == action):
			out.append(int(t.index))
	return out


## Action triggers on the world key (-999) for code `action` (entry 98 / 99, right button 0x46).
func world_triggers(action: int) -> Array:
	var out: Array = []
	for t in triggers:
		if t.event == "action" and int(t.key) == -999 and (int(t.param) == 0 or int(t.param) == action):
			out.append(int(t.index))
	return out


func trigger(index: int) -> Dictionary:
	for t in triggers:
		if int(t.index) == index:
			return t
	return {}


## Colour `i` as 8-bit RGB (the VGA DAC's 6 bits widened as the GE classic look does: v << 2 | v >> 4).
func colour(i: int) -> Color:
	var c: Array = palette6[i]
	return Color8(_dac8(int(c[0])), _dac8(int(c[1])), _dac8(int(c[2])))


static func _dac8(v: int) -> int:
	return (v << 2) | (v >> 4)


## The palette as a 256x1 RGB texture for the shaders.
func palette_texture() -> ImageTexture:
	var b := PackedByteArray()
	b.resize(256 * 3)
	for i in 256:
		var c: Array = palette6[i]
		b[i * 3] = _dac8(int(c[0]))
		b[i * 3 + 1] = _dac8(int(c[1]))
		b[i * 3 + 2] = _dac8(int(c[2]))
	return ImageTexture.create_from_image(Image.create_from_data(256, 1, false, Image.FORMAT_RGB8, b))
