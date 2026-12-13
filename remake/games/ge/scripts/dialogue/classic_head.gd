class_name ClassicHead
extends RefCounted
## The original talking head, software-rendered as EMPIRE.EXE did it into its 70x79 head buffer (classic
## cockpit = the original look; reveng ge/docs/dialogue_system.md §6). One `frame()` is one pass of the conversation
## loop's head routine 17E4:2576:
##   - blink: the eye morph [2E20] runs 0 -> 64 in steps of 16, holds 2 frames, back to 0, then waits
##     rand(50) + 20 frames (17E4:2576..25B8);
##   - mouth: while the NPC's line timer [85C] (12 frames per NPC line) runs, the mouth morph [2E16] swings
##     64 -> 0 -> 64 in steps of 16; it finishes its swing back to 64 (closed) when the timer ends (25BB..261A);
##   - the buffer is filled with colour 8 (rows 0..63, 261F) and the shoulders sprite HEAD.RXY 5..8 (by NPC type)
##     is put with its bottom on row 78 (263F..26DB);
##   - morph target = (P * 64 / 10, A * 64 / 10) (17E4:2824); 1 frame in 5 it jitters by rand(8) - 4 on each
##     axis, clamped to 0..64 (26EA); the shown face moves 1 unit per frame toward it (274F, fast machine);
##   - 17E4:0F39: FIGUR{s}1..4 blended bilinearly (integer, 6-bit weights), copied into the drawn mesh (the 4th
##     target's faces and colours), the mouth / eye polygons (head groups 3 / 2) blended toward BOUCHE.3D / OEI.3D;
##   - 1B4D:000F / 0139: vertices rotated by the head's fixed-point matrix, moved by (0, -55, 960) (the camera
##     is at (0, 55, -960), 1C83), projected with focal 0xBE around buffer (35, 48), truncated; the four polygon
##     groups drawn in file order, each polygon filled flat with its colour byte (2EB6:01B5 -> 2DAF:0C11 edge
##     scan + 2DAF:0333 span fill): no lighting, no culling, no depth sort;
##   - 17E4:19DA: one `&` face-animation step per frame (2 - [1934], fast machine): A/a turn the head about its
##     vertical axis (shake), B/b about its forward axis (tilt), C/c about its lateral axis (nod), 3 degrees each,
##     multiplied into the head matrix in 1.14 fixed point (2D0F:0007, 2F39:00C1).
## The colour indices are the conversation palette's (ClassicModels.DIALOGUE_PALETTE).

const W := 70
const H := 79
const BACKDROP := 8
const FOCAL := 0xBE
const CENTRE := Vector2i(35, 48)
## Model position minus camera position (the head at the origin, the camera at (0, 55, -960)).
const VIEW_POS := [0, -55, 960]
const COS3 := 16361     # DS:12A6 + 2 * 3 (cos table, 16384 = 1.0, truncated)
const SIN3 := 857       # DS:1576 + 2 * 3 (sin table)
## NPC type -> [shoulders sprite (HEAD.RXY), top row in the buffer] (17E4:263F, table 17E4:281C)
const SHOULDERS := {1: [5, 0x3B], 2: [8, 0x3F], 3: [7, 0x3C], 4: [7, 0x3C]}
const SHOULDERS_DEFAULT := [6, 0x3F]
const TALK_FRAMES := 12   # [85C] set by an NPC line (17E4:06B1)
const ANIM_LETTERS := "ABCabc"
const MOOD_BUFFER := 100  # bytes of the face-animation buffer [2D9E] ("Buffer Mood plein")

static var _cache := {}

## per-mesh data: {verts: PackedInt32Array (x, y, z), faces: Array[PackedInt32Array] (indices),
## colours: PackedInt32Array, groups: Array[Vector3i] (first, last, ref vertex)}
var targets: Array = []
var eye_mesh: Dictionary
var mouth_mesh: Dictionary
var buf := PackedByteArray()
var shoulders := PackedByteArray()   # sprite pixels (row-major)
var shoulders_size := Vector2i.ZERO
var shoulders_top := 0
var matrix := PackedInt32Array()     # 3x3, 16384 = 1.0, world = matrix . v
var shown := Vector2i(32, 32)        # [2D84], [2D86]: displayed (x = fear, y = aggression), 0..64
var target := Vector2i(32, 32)       # [2E22], [2E24]
var mouth := 64                      # [2E16]: 64 = closed (the head's own mouth), 0 = BOUCHE.3D (open)
var mouth_step := -16                # [85F]
var mouth_on := false                # [863]
var talk := 0                        # [85C]: NPC line timer (frames)
var eye := 0                         # [2E20]: 0 = open, 64 = OEI.3D (closed)
var eye_step := 16                   # [85D]
var eye_wait := 0                    # [861]
var anim: Array = []                 # [2D9E]: [letter, count] pairs
var steps_per_frame := 1             # 2 - [1934]: 1 on a fast machine (the head is redrawn every frame)
var rng := RandomNumberGenerator.new()
var _lo := PackedInt32Array()
var _hi := PackedInt32Array()


func _init() -> void:
	buf.resize(W * H)
	buf.fill(BACKDROP)
	_lo.resize(200)
	_hi.resize(200)
	_lo.fill(-1)
	_hi.fill(-1)
	rng.randomize()


## head: DialogueDB.head_for(npc_type) (library + morph targets); the shoulders come from the HEAD.CMP sheet.
func setup(head: Dictionary, npc_type: int, sheet: PackedByteArray = PackedByteArray(), rects: Array = []) -> void:
	var lib: String = head.get("library", "FIGUR.STL").get_basename()
	targets.clear()
	for key in ["A_low_P_low", "A_low_P_high", "A_high_P_low", "A_high_P_high"]:
		var file: String = head.get("morph_targets", {}).get(key, "")
		targets.append(load_mesh("%s_%s" % [lib, file]))
	eye_mesh = load_mesh(head.get("eye", "OEI.3D"))
	mouth_mesh = load_mesh(head.get("mouth", "BOUCHE.3D"))
	# 1C83..1CD2: a fresh object (identity), then rotated 180 deg about axis 0 and -90 deg about axis 1
	matrix = PackedInt32Array([16384, 0, 0, 0, 16384, 0, 0, 0, 16384])
	matrix = mat_mul(matrix, rotation(0, -16384, 0))      # cos 180, sin 180
	matrix = mat_mul(matrix, rotation(1, 0, -16384))      # cos -90, sin -90
	var sh: Array = SHOULDERS.get(npc_type, SHOULDERS_DEFAULT)
	shoulders_top = sh[1]
	if not rects.is_empty() and sheet.size() >= 320:
		var r: Rect2i = rects[sh[0]]
		shoulders_size = r.size
		shoulders.resize(r.size.x * r.size.y)
		for y in r.size.y:
			for x in r.size.x:
				shoulders[y * r.size.x + x] = sheet[(r.position.y + y) * 320 + r.position.x + x]


## Raw original .3D (reveng ge/README.md): header 10 words, vertices (x, y, z; Y down), 12-byte polygons
## (u16 n, n index bytes from +2, colour at +11), groups {first, last, ref, -1}. Kept in original units and axes.
static func load_mesh(file: String) -> Dictionary:
	file = file.to_upper()
	if _cache.has(file):
		return _cache[file]
	var b := FileAccess.get_file_as_bytes(Model3D.model_dir() + file)
	var m := {"verts": PackedInt32Array(), "faces": [], "colours": PackedInt32Array(), "groups": []}
	if b.size() < 20:
		push_warning("ClassicHead: missing %s" % file)
		return m
	var nv := b.decode_s16(4)
	var nf := b.decode_s16(6)
	var ng := b.decode_s16(8)
	var p := 20
	for i in nv * 3:
		m.verts.append(b.decode_s16(p))
		p += 2
	for i in nf:
		var n := b.decode_u16(p)
		var idx := PackedInt32Array()
		for k in mini(n, 10):
			idx.append(b[p + 2 + k])
		m.faces.append(idx)
		m.colours.append(b[p + 11])
		p += 12
	for g in ng:
		m.groups.append(Vector3i(b.decode_s16(p), b.decode_s16(p + 2), b.decode_s16(p + 4)))
		p += 8
	_cache[file] = m
	return m


static func s16(v: int) -> int:
	v &= 0xFFFF
	return v - 0x10000 if v >= 0x8000 else v


## The morph target of a mood (17E4:2824): x = P * 64 / 10, y = A * 64 / 10.
static func target_of(a: int, p: int) -> Vector2i:
	return Vector2i(p * 64 / 10, a * 64 / 10)


## One coordinate of the bilinear blend (17E4:0FCE..1111): the 1 / 2 targets by x (fear), the 3 / 4 targets by
## x, then the two by y (aggression); 6-bit integer weights, 16-bit products, arithmetic shifts.
static func blend(t1: int, t2: int, t3: int, t4: int, x: int, y: int) -> int:
	var lo := s16(s16(t1 * (64 - x)) + s16(t2 * x)) >> 6
	var hi := s16(s16(t3 * (64 - x)) + s16(t4 * x)) >> 6
	return s16(s16(lo * (64 - y)) + s16(hi * y)) >> 6


## The `&` string of a record, as the parser 17E4:0007 reads it: from after the '&' up to '*', '$' or the end,
## in letter + digit pairs; a pair whose letter is not one of A B C a b c is skipped. The count is the digit's
## code minus '0' (a byte; "0" plays 256 steps).
static func parse_face_anim(raw: String) -> Array:
	var s := raw
	if s.begins_with("&"):
		s = s.substr(1)
	for stop in ["*", "$"]:
		var at := s.find(stop)
		if at >= 0:
			s = s.substr(0, at)
	var out := []
	var i := 0
	while i < s.length():
		var letter := s[i]
		if ANIM_LETTERS.contains(letter):
			var c := (s.unicode_at(i + 1) - 0x30) & 0xFF if i + 1 < s.length() else 0xD0
			out.append([letter, c])
		i += 2
	return out


## Queues the face animation of a line (Conversation face_anim entries {op, steps}, or parse_face_anim pairs).
func queue(face_anim: Array) -> void:
	for f in face_anim:
		var pair: Array = f if f is Array else [str(f.get("op", "")), int(f.get("steps", 0)) & 0xFF]
		if not ANIM_LETTERS.contains(pair[0]):
			continue
		if anim.size() * 2 >= MOOD_BUFFER:
			push_warning("ClassicHead: Buffer Mood plein")  # the original stops with this error (17E4:0095)
			return
		anim.append(pair)


func set_mood(a: int, p: int) -> void:
	target = target_of(a, p)


func speak() -> void:
	talk = TALK_FRAMES


## 2F39:00C1: a . b, each element the 32-bit sum >> 14.
static func mat_mul(a: PackedInt32Array, b: PackedInt32Array) -> PackedInt32Array:
	var o := PackedInt32Array()
	o.resize(9)
	for i in 3:
		for j in 3:
			o[i * 3 + j] = s16((a[i * 3] * b[j] + a[i * 3 + 1] * b[3 + j] + a[i * 3 + 2] * b[6 + j]) >> 14)
	return o


## 2D0F:0172..02AB: the rotation about `axis` built from the cos / sin table entries.
static func rotation(axis: int, c: int, s: int) -> PackedInt32Array:
	var r := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])
	var di := (axis + 1) % 3
	var si := (axis + 2) % 3
	r[axis * 3 + axis] = 16384
	r[di * 3 + di] = c
	r[si * 3 + si] = c
	r[di * 3 + si] = -s
	r[si * 3 + di] = s
	return r


## One pass of the head routine (17E4:2576), without the blit: blink, mouth, buffer, jitter, easing, render,
## one face-animation step.
func frame() -> void:
	_blink_and_mouth()
	buf.fill(BACKDROP)   # rows 0..63 are filled, 64..78 are covered by every shoulders sprite
	_put_shoulders()
	_ease()
	render()


func _blink_and_mouth() -> void:
	if eye_wait != 0:
		eye_wait -= 1
	else:
		eye += eye_step
		if eye == 64:
			eye_step = -eye_step
			eye_wait = 2
		if eye == 0:
			eye_step = -eye_step
			eye_wait = rng.randi_range(0, 49) + 20
	if mouth_on:
		mouth += mouth_step
		if mouth == 0 or mouth == 64:
			mouth_step = -mouth_step
		if talk == 0 and mouth == 64:
			mouth_on = false
	elif talk != 0:
		mouth_on = true


func _put_shoulders() -> void:
	if shoulders.is_empty():
		return
	for y in shoulders_size.y:
		var by := shoulders_top + y
		if by < 0 or by >= H:
			continue
		for x in mini(shoulders_size.x, W):
			buf[by * W + x] = shoulders[y * shoulders_size.x + x]


func _ease() -> void:
	var t := target
	if rng.randi_range(0, 4) == 4:
		t.x = clampi(t.x + rng.randi_range(0, 7) - 4, 0, 64)
		t.y = clampi(t.y + rng.randi_range(0, 7) - 4, 0, 64)
	for i in steps_per_frame:   # 1 step on a fast machine, a 2nd one on a slow one (17E4:2781)
		if shown.x != t.x:
			shown.x += 1 if shown.x < t.x else -1
		if shown.y != t.y:
			shown.y += 1 if shown.y < t.y else -1


## The drawn mesh's vertices: the blend of the four targets at `shown`, then the mouth and eye polygons.
func vertices() -> PackedInt32Array:
	var t1: PackedInt32Array = targets[0].verts
	var t2: PackedInt32Array = targets[1].verts
	var t3: PackedInt32Array = targets[2].verts
	var t4: PackedInt32Array = targets[3].verts
	var blended := PackedInt32Array()
	blended.resize(t4.size())
	for i in t4.size():
		blended[i] = blend(t1[i], t2[i], t3[i], t4[i], shown.x, shown.y)
	var out := blended.duplicate()
	var groups: Array = targets[3].groups
	if groups.size() >= 4:
		_feature(out, blended, groups[3], mouth_mesh, mouth)
		_feature(out, blended, groups[2], eye_mesh, 64 - eye)
	return out


## 17E4:1154..1583 (mouth, di = [2E16]) and 1583..19B3 (eye, di = 64 - [2E20]): each vertex of the head group's
## polygons takes the matching vertex of the feature model's polygons: di 64 = the head's, 0 = the feature's,
## else (head * di >> 6) + (feature * (64 - di) >> 6) unless both are equal; then the group's reference vertex.
func _feature(out: PackedInt32Array, blended: PackedInt32Array, g: Vector3i, feat: Dictionary, di: int) -> void:
	if feat.is_empty() or feat.groups.is_empty():
		return
	var faces: Array = targets[3].faces
	var fv: PackedInt32Array = feat.verts
	for k in range(g.x, g.y + 1):
		var hidx: PackedInt32Array = faces[k]
		var fidx: PackedInt32Array = feat.faces[k - g.x]
		for j in mini(hidx.size(), fidx.size()):
			var hi := hidx[j] * 3
			var fi := fidx[j] * 3
			for c in 3:
				var h := blended[hi + c]
				var f := fv[fi + c]
				if di == 64:
					out[hi + c] = h
				elif di == 0:
					out[hi + c] = f
				else:
					out[hi + c] = h if h == f else s16((s16(h * di) >> 6) + (s16(f * (64 - di)) >> 6))
	var hr := g.z * 3
	var fr: int = feat.groups[0].z * 3
	for c in 3:
		out[hr + c] = s16((s16(blended[hr + c] * di) >> 6) + (s16(fv[fr + c] * (64 - di)) >> 6))


## Morph, draw into `buf` (over what is there), then the face-animation step (17E4:0F39).
func render() -> void:
	if targets.size() != 4 or targets.has(null) or targets[3].verts.is_empty():
		return
	var v := vertices()
	var n := v.size() / 3
	var px := PackedInt32Array()
	px.resize(n * 2)
	for i in n:
		var x := v[i * 3]
		var y := v[i * 3 + 1]
		var z := v[i * 3 + 2]
		var ox := s16((matrix[0] * x + matrix[1] * y + matrix[2] * z) >> 14) + VIEW_POS[0]
		var oy := s16((matrix[3] * x + matrix[4] * y + matrix[5] * z) >> 14) + VIEW_POS[1]
		var oz := s16((matrix[6] * x + matrix[7] * y + matrix[8] * z) >> 14) + VIEW_POS[2]
		if oz == 0:
			continue   # 2F39:03B1 fails and leaves the point unprojected
		px[i * 2] = ox * FOCAL / oz + CENTRE.x       # idiv: truncated toward zero
		px[i * 2 + 1] = oy * FOCAL / oz + CENTRE.y
	var faces: Array = targets[3].faces
	var colours: PackedInt32Array = targets[3].colours
	for g in targets[3].groups.slice(0, 4):
		for k in range(g.x, g.y + 1):
			var idx: PackedInt32Array = faces[k]
			if idx.size() < 3:
				continue
			var pts := PackedInt32Array()
			for i in idx:
				pts.append(px[i * 2])
				pts.append(px[i * 2 + 1])
			fill_polygon(buf, W, H, pts, colours[k], _lo, _hi)
	_anim_step()


func _anim_step() -> void:
	for s in steps_per_frame:
		if anim.is_empty():
			continue
		var pair: Array = anim[0]
		var letter: String = pair[0]
		var axis: int = {"A": 1, "a": 1, "B": 0, "b": 0, "C": 2, "c": 2}[letter]
		var sgn := 1 if letter == letter.to_upper() else -1
		matrix = mat_mul(matrix, rotation(axis, COS3, SIN3 * sgn))
		pair[1] = (int(pair[1]) - 1) & 0xFF
		if pair[1] == 0:
			anim.pop_front()


## 2DAF:0C11 + 0333: the polygon's edges are clamped to the buffer and walked into per-row min / max tables
## (Bresenham with the error starting at major / 2, the end point plotted last; a horizontal edge overwrites the
## row's minimum with its left end unless that minimum is 0, 2DAF:0E9C), then every row from the lowest to the
## highest vertex row is filled between its min and max, both included.
static func fill_polygon(b: PackedByteArray, w: int, h: int, pts: PackedInt32Array, colour: int,
		lo: PackedInt32Array, hi: PackedInt32Array) -> void:
	var n := pts.size() / 2
	if n < 3:
		return
	var ymin := pts[1] & 0xFFFF
	var ymax := ymin
	for i in range(1, n):
		var yy := pts[i * 2 + 1] & 0xFFFF
		ymin = mini(ymin, yy)
		ymax = maxi(ymax, yy)
	ymin = clampi(s16(ymin), 0, h - 1) if s16(ymin) >= 0 else 0
	ymax = clampi(s16(ymax), 0, h - 1) if s16(ymax) >= 0 else 0
	if ymin > ymax:
		var t := ymin
		ymin = ymax
		ymax = t
	for y in range(ymin, ymax + 1):
		lo[y] = -1
		hi[y] = -1
	for i in n:
		var j := (i + 1) % n
		_edge(lo, hi, w, h, pts[i * 2], pts[i * 2 + 1], pts[j * 2], pts[j * 2 + 1])
	for y in range(ymin, ymax + 1):
		if lo[y] == -1 or hi[y] == -1:
			continue
		var row := y * w
		for x in range(lo[y], hi[y] + 1):
			b[row + x] = colour


static func _plot(lo: PackedInt32Array, hi: PackedInt32Array, x: int, y: int) -> void:
	if lo[y] == -1:
		lo[y] = x
		hi[y] = x
		return
	if x < lo[y]:
		lo[y] = x
	if x > hi[y]:
		hi[y] = x


## 2DAF:0D89.
static func _edge(lo: PackedInt32Array, hi: PackedInt32Array, w: int, h: int, x0: int, y0: int, x1: int, y1: int) -> void:
	x0 = clampi(x0, 0, w - 1)
	x1 = clampi(x1, 0, w - 1)
	y0 = clampi(y0, 0, h - 1)
	y1 = clampi(y1, 0, h - 1)
	if x0 == x1 and y0 == y1:
		return
	if x0 > x1:
		var t := x0
		x0 = x1
		x1 = t
		t = y0
		y0 = y1
		y1 = t
	var dx := x1 - x0
	var dy := y1 - y0
	if dx == 0:
		var s := 1 if dy > 0 else -1
		var y := y0
		while y != y1 + s:
			_plot(lo, hi, x0, y)
			y += s
		return
	if dy == 0:
		if lo[y0] == -1:
			lo[y0] = x0
			hi[y0] = x1
		elif lo[y0] != 0:
			lo[y0] = x0
			if x0 > hi[y0]:
				hi[y0] = x1
		return
	var sy := 1 if dy > 0 else -1
	var ady := absi(dy)
	var xmajor := dx > ady
	var major := dx if xmajor else ady
	var minor := ady if xmajor else dx
	var err := major >> 1
	var x := x0
	var y := y0
	for i in major:
		_plot(lo, hi, x, y)
		err += minor
		if err >= major:
			err -= major
			x += 1
			y += sy
		elif xmajor:
			x += 1
		else:
			y += sy
	_plot(lo, hi, x1, y1)
