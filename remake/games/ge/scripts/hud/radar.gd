class_name Radar
extends Control
## Radar / detectors (reveng ge/docs/game_rules.md §8, 2243:02BF; mode table H, format_monde_dat.md §7).
## The selected class-4 item's param indexes a mode {id range, flags, colours}. The original draws into a
## 48 x 32 pixel panel, NORTH-UP (not rotated with the heading): an offset (dx, dz) from the player lands at
## pixel (24 + (dx·zoom >> 9), 16 − (dz·zoom >> 9)), so the panel spans 0x3000/zoom units each side across and
## 0x2000/zoom each side in depth; the player is a 2-pixel heading line from the centre (2243:0D40..0E07).
## Flags (T258A +6; game_rules.md §8 "Detector types"): 2 dots (else shapes), 8 "XOR" shapes: the original
## passes a negative colour (2243:0ACA), which in the VGA build draws the plain colour (DOSBox 2026-10-04: the
## planet 2 fences in colour 15 on 8, not 15 ^ 8), so nothing cancels and laser fences stay visible; the flag
## (and dynamic objects) still lets edges off the ground through (see `_edges`).
## Shapes (2243:0A01..0C2E, edge routine
## 2243:0003): every face edge of the object's own model, rotated by its matrix and moved to its position,
## seen from above; see `frame()`. Dots are plain pixels (colour 6 for a Traceur-tagged NPC or animal).
## The other flags are about WHEN the panel is redrawn (2243:03F7..05D3, 0E22..0E7B) and are modelled by the
## classic cockpit only (ClassicCockpit.radar_tick, F2): 16 the panel goes black while the player moves or
## turns and is drawn once he stands still (every detector has it; the options' "Turbo Radar" [0x5FB], off by
## default, would skip it); otherwise the picture is redrawn only when the player's zoomed position or heading
## changes, unless 1 = redrawn every frame and copied to the screen on alternate rows (242D:067E, the parity
## flips each frame: a moving blip leaves a combed ghost on VGA; NOT a blink, as this file said before
## 2026-10-04); 4 = while nothing changed the panel is not cleared first, so moving blips leave trails (the
## projectile radar). The remake looks draw the live picture every frame.

const PX := Vector2(48, 32)       # the original panel in pixels, centre (24, 16)
const HALF_WIDTH_UNITS := 12288.0  # 0x3000 / zoom: original units from the centre to the left/right edge
const HALF_DEPTH_UNITS := 8192.0   # 0x2000 / zoom: centre to the top/bottom edge
const ZOOM_MAX := 100
const ZOOM_STEP := 4
const ZOOM_MIN := {1: 12, 2: 20, 4: 8}
## The original resets to 60 (~26 m across) on every world load (1B7D:0627); the remake starts wider
## (32 m across), a deliberate choice for its larger panel. Also a new world starts at ZOOM_START.
const ZOOM_START := 48
const ANIMAL_ID := 99
const NPC_ID := 88
const PROJECTILE_ID := 997
const PANEL := Vector2(300, 200)  # modern HUD panel: the 48 x 32 pixels at 6.25x
const MARKER := 14                # player marker line colour (2243:0DD0); its tip pixel is colour 6

var host  # main.gd
var zoom := ZOOM_START
var _t := 0.0


func _ready() -> void:
	custom_minimum_size = PANEL
	size = PANEL
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func mode() -> Dictionary:
	var i: int = GameState.hand.get("radar", -1)
	if i < 0:
		return {}
	var modes: Array = GameState.world_data.get("detector_modes_h", [])
	var m := int(GameState.item(i).param)
	return modes[m] if m > 0 and m < modes.size() else {}


func zoom_by(steps: int) -> void:
	zoom = clampi(zoom + steps * ZOOM_STEP, ZOOM_MIN.get(GameState.planet, 12), ZOOM_MAX)


func _process(delta: float) -> void:
	visible = not mode().is_empty()
	_t += delta
	if _t >= 0.1:
		_t = 0.0
		queue_redraw()


func _draw() -> void:
	var m := mode()
	if m.is_empty() or host == null or host.player == null:
		return
	var bg := Palette.color(int(m.bg_colour))
	var fg := Palette.color(int(m.blip_colour))
	var panel := Rect2(Vector2.ZERO, PANEL)
	draw_rect(panel, Color(bg, 0.72))
	draw_rect(panel, Color(fg, 0.6), false, 2.0)
	var font := get_theme_default_font()
	draw_string(font, Vector2(8, 16), "%s  x%d" % [m.name, zoom], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(fg, 0.85))
	draw_smooth(self, frame(m), panel, 1.5, false)


## Draws a frame() into `rect` with smooth lines (modern HUD, remade cockpit). The 48 x 32 pixel window
## fills the rect, so x and y scales follow its shape.
static func draw_smooth(ci: CanvasItem, f: Dictionary, rect: Rect2, width: float, glow: bool) -> void:
	if f.is_empty():
		return
	var k := rect.size / PX
	var clip := rect.grow(-1.0)
	if not f.blink_off:
		for s in f.segs:
			var ab := clip_segment(rect.position + s[0] * k, rect.position + s[1] * k, clip)
			if ab.is_empty():
				continue
			if glow:
				ci.draw_line(ab[0], ab[1], Color(s[2], 0.25), width * 3.0)
			ci.draw_line(ab[0], ab[1], Color(s[2], 0.9), width)
		var r := maxf(1.5, minf(k.x, k.y) * 0.4)
		for d in f.dots:
			var p: Vector2 = rect.position + (d[0] + Vector2(0.5, 0.5)) * k
			if clip.has_point(p):
				if glow:
					ci.draw_circle(p, r * 2.2, Color(d[1], 0.18))
				ci.draw_circle(p, r, d[1])
	# player: heading-up triangle at the centre, the panel itself stays north-up as in the original
	var c := rect.position + PX / 2.0 * k
	var h: Vector2 = f.heading
	var side := Vector2(-h.y, h.x)
	var s := clampf(minf(k.x, k.y) * 1.3, 5.0, 9.0)
	var tri := PackedVector2Array([c + h * s, c - h * s * 0.75 + side * s * 0.75, c - h * s * 0.75 - side * s * 0.75])
	ci.draw_colored_polygon(tri, Color(1, 1, 1, 0.9))


## The detector picture as the original builds it, in panel pixels (48 x 32, origin top-left):
##   segs: [[a, b, colour]] shape edges (float ends, same clamps as the original), each drawn once
##   dots: [[pixel (Vector2, floored), colour]]
##   pixels: PackedByteArray 48 x 32 EGA colour indices: the original raster (bg, edges, dots, heading line)
##           for the classic cockpit
##   heading: unit vector of the player's heading on the panel (y down), blink_off: always false (kept for the
##           callers; the original has no blink, see the header)
## `keep` (48 x 32 colour indices): draw over it instead of clearing to the background (flag 4 while nothing
## changed, ClassicCockpit.radar_tick).
func frame(m: Dictionary = {}, _blink_off := false, keep := PackedByteArray()) -> Dictionary:
	if m.is_empty():
		m = mode()
	if m.is_empty() or host == null or host.player == null:
		return {}
	var flags := int(m.flags)
	var bg := int(m.bg_colour)
	var me: Vector3 = WorldLoader.to_original(host.player.global_position)
	var fwd: Vector3 = -host.player.global_transform.basis.z
	var heading := Vector2(fwd.x, fwd.z).normalized() if Vector2(fwd.x, fwd.z).length() > 0.001 else Vector2.UP
	var pixels := PackedByteArray()
	if keep.size() == int(PX.x * PX.y):
		pixels = keep.duplicate()
	else:
		pixels.resize(int(PX.x * PX.y))
		pixels.fill(bg)   # 2243:05A3: the buffer filled with the background byte (+7)
	var out := {"segs": [], "dots": [], "pixels": pixels, "heading": heading, "blink_off": false, "bg": bg}
	if not out.blink_off:
		var shapes := flags & 2 == 0
		var lim := Vector2(floorf(HALF_WIDTH_UNITS / zoom), floorf(HALF_DEPTH_UNITS / zoom))
		var seen := {}  # an edge shared by two faces (or a 2-point line's closing edge) is drawn once
		for p in _points(int(m.min_id), int(m.max_id)):
			var o: Vector3 = p[1].pos if p[1] != null else WorldLoader.to_original(p[0])
			var d := Vector2(o.x - me.x, o.z - me.z)
			if absf(d.x) > lim.x or absf(d.y) > lim.y:  # the object's origin must be on the panel (2243:0957..09FE)
				continue
			var blip := 6 if p[3] else int(m.blip_colour)  # Traceur-tagged NPC or animal: colour 6 (2243:0AAA)
			if shapes and p[1] != null:
				var wo: WorldObj = p[1]
				# too small at this zoom: radius·zoom >> 7 must exceed 1 (2243:0A07..0A31), drawn nowhere
				if wo.model == null or (wo.model.radius() * zoom) >> 7 <= 1:
					continue
				if not p[3]:  # a tagged one is a dot even on a shape detector (2243:0ADE)
					var xor := bool(flags & 8) or bool(p[2])
					# the "XOR" draw (negative colour, 2243:0ACA) shows the plain colour in the VGA build: DOSBox
					# 2026-10-04, planet 2 radar: fences and pylons in colour 15 on 8, not 15 ^ 8 = 7
					var c := blip
					for e in _edges(wo, me, xor):
						var key := _seg_key(e[2], e[3])
						if seen.has(key):
							continue
						seen[key] = true
						_raster(pixels, e[2], e[3], c)
						out.segs.append([e[0] + PX / 2.0, e[1] + PX / 2.0, Palette.color(c)])
					continue
			var dot := Vector2(clampf(floorf(d.x * zoom / 512.0), -25, 25), clampf(-floorf(d.y * zoom / 512.0), -24, 25)) + PX / 2.0
			out.dots.append([dot, Palette.color(blip)])  # dots take the plain colour, never XOR (2243:0D04..0D23)
			_plot(pixels, int(dot.x), int(dot.y), blip)
	# player marker: line colour 14 from the centre 2 pixels along the heading, tip pixel colour 6 (2243:0D40)
	var tip := Vector2i(24 + (int(heading.x * 16384.0) >> 13), 16 - (int(-heading.y * 16384.0) >> 13))
	_raster(pixels, Vector2i(24, 16), tip, MARKER)
	_plot(pixels, tip.x, tip.y, 6)
	return out


## Shape edges of one object (2243:0A34..0C2E and 2243:0003): every face's edges, closing edge included
## (a 2-point line is listed twice), model vertices rotated by the
## object matrix and moved to its position. Ends = (dx·zoom >> 9, −(dz·zoom >> 9)) from the player.
## Skipped: an edge whose two 3D ends are equal; when not XOR-drawn, one with both ends off the ground
## (world y ≠ 0); one whose ends land on the same pixel; one that is neither vertical on the panel nor at
## a constant height (y1 ≠ y2). Ends are clamped to ±25 pixels (the near top to −24, as the original).
## Returns [[a, b (float, centre-relative), ia, ib (Vector2i, panel pixels)]].
## The edges come from the object's own .3D model (WorldObj.model), never from replacement art.
func _edges(wo: WorldObj, me: Vector3, xor: bool) -> Array:
	var verts := _model_vertices(wo)
	var w := PackedVector3Array()
	for v in verts:  # Model3D vertices are in Godot axes: back to the original (x, y, z)
		w.append(wo.pos + wo.m * Vector3(v.x, -v.y, -v.z) - Vector3(me.x, 0.0, me.z))
	var k := zoom / 512.0
	var out := []
	for f in wo.model.faces:
		var n := f.size()
		if n < 2:
			continue
		for i in n:
			var ia: int = f[i]
			var ib: int = f[(i + 1) % n]
			if ia >= w.size() or ib >= w.size():
				continue
			var a := w[ia].round()
			var b := w[ib].round()
			if a.x == b.x and a.z == b.z:
				continue
			if not xor and a.y != 0.0 and b.y != 0.0:
				continue
			var pa := Vector2i(int(floorf(a.x * k)), -int(floorf(a.z * k)))
			var pb := Vector2i(int(floorf(b.x * k)), -int(floorf(b.z * k)))
			if pa == pb:
				continue
			if pa.x != pb.x and a.y != b.y:
				continue
			var fa := Vector2(a.x * k, -a.z * k)
			var fb := Vector2(b.x * k, -b.z * k)
			pb = Vector2i(clampi(pb.x, -25, 25), clampi(pb.y, -25, 25))
			pa = Vector2i(clampi(pa.x, -25, 25), clampi(pa.y, -24, 25))
			fa = Vector2(clampf(fa.x, -25, 25), clampf(fa.y, -24, 25))
			fb = Vector2(clampf(fb.x, -25, 25), clampf(fb.y, -25, 25))
			out.append([fa, fb, pa + Vector2i(24, 16), pb + Vector2i(24, 16)])
	return out


## The object's current vertices: a morphing object (doors) at its current frame, as drawn.
func _model_vertices(wo: WorldObj) -> PackedVector3Array:
	if wo.morph_src == null or wo.morph_dst == null or wo.model != wo.morph_src:
		return wo.model.vertices
	var t := 1.0 if wo.morph_frame >= WorldObj.MORPH_MAX else wo.morph_frame / float(WorldObj.MORPH_FRAMES)
	var out := PackedVector3Array()
	for i in wo.morph_src.vertices.size():
		var b := wo.morph_dst.vertices[i] if i < wo.morph_dst.vertices.size() else wo.morph_src.vertices[i]
		out.append(wo.morph_src.vertices[i].lerp(b, t))
	return out


static func _seg_key(a: Vector2i, b: Vector2i) -> Vector4i:
	return Vector4i(a.x, a.y, b.x, b.y) if a < b else Vector4i(b.x, b.y, a.x, a.y)


static func _plot(px: PackedByteArray, x: int, y: int, c: int) -> void:
	if x >= 0 and y >= 0 and x < int(PX.x) and y < int(PX.y):
		px[y * int(PX.x) + x] = c


## One edge on the 48 x 32 raster: horizontal and vertical ones as inclusive rectangles (363D:04F6), others
## as a Bresenham line (the original's diagonal routine 2DAF:0C11 is not reproduced pixel for pixel).
static func _raster(px: PackedByteArray, a: Vector2i, b: Vector2i, c: int) -> void:
	if a.x == b.x or a.y == b.y:
		for y in range(maxi(mini(a.y, b.y), 0), mini(maxi(a.y, b.y), int(PX.y) - 1) + 1):
			for x in range(maxi(mini(a.x, b.x), 0), mini(maxi(a.x, b.x), int(PX.x) - 1) + 1):
				_plot(px, x, y, c)
		return
	var dx := absi(b.x - a.x)
	var dy := -absi(b.y - a.y)
	var sx := 1 if a.x < b.x else -1
	var sy := 1 if a.y < b.y else -1
	var err := dx + dy
	var p := a
	while true:
		_plot(px, p.x, p.y, c)
		if p == b:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			p.x += sx
		if e2 <= dx:
			err += dx
			p.y += sy


## Liang–Barsky: the part of segment a-b inside `r`, empty when none.
static func clip_segment(a: Vector2, b: Vector2, r: Rect2) -> PackedVector2Array:
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	for e in [[-d.x, a.x - r.position.x], [d.x, r.end.x - a.x], [-d.y, a.y - r.position.y], [d.y, r.end.y - a.y]]:
		var p: float = e[0]
		var q: float = e[1]
		if absf(p) < 1e-9:
			if q < 0.0:
				return PackedVector2Array()
			continue
		var t := q / p
		if p < 0.0:
			t0 = maxf(t0, t)
		else:
			t1 = minf(t1, t)
		if t0 > t1:
			return PackedVector2Array()
	return PackedVector2Array([a + d * t0, a + d * t1])


## [godot position, WorldObj (null for animals and projectiles), XOR-drawn, Traceur-tagged] of everything
## whose id is in [lo, hi]. An instance tagged by the Traceur (flag 0x4000: NPCs and animals,
## 1585:15AA/17CB) is listed on every detector whatever its id range (2243:06CA skips the range test).
func _points(lo: int, hi: int) -> Array:
	var out := []
	for wo: WorldObj in host.world.objects:
		if wo == null or wo.hidden or wo.in_store or wo.root == null:
			continue
		var npc: Dictionary = GameState.npcs.get(wo.index, {}) if wo.id == NPC_ID else {}
		var traced: bool = npc.get("traced", false)
		if not traced and (wo.id < lo or wo.id > hi):
			continue
		if not npc.is_empty() and int(npc.hp) <= 0:
			continue
		out.append([wo.root.global_position, wo, wo.index >= host.world.data.objects.size(), traced])
	if host.animals:
		var listed := ANIMAL_ID >= lo and ANIMAL_ID <= hi
		for a in host.animals.animals:
			if not a.dead and (listed or a.get("traced", false)):
				out.append([a.proxy.root.global_position, null, true, a.get("traced", false)])
	if PROJECTILE_ID >= lo and PROJECTILE_ID <= hi and host.combat:
		for pr in host.combat.projectiles:
			out.append([pr.node.global_position, null, true, false])
	return out
