class_name ClassicGroundDots
extends RefCounted
## Classic look: the original's ground-dot grid (2D3F:0091, VGA build), drawn every frame right after the
## backdrop ramps and before the models (2243:15DA..160B), only while the view range [0x1280] exceeds the
## MONDE.DAT word [0x2558] (+0x70, 525 in every file; strictly: 525 < range).
##
## Parameters (.3DW header, stored by 2D3F:0009 from 2D3F:06D6 at world load, 1B7D:198C):
##   +0x2A extent E = 600, +0x2C shift S = 5 (spacing 1 << S = 32 units = 2 m), +0x2E distance shift D = 4,
##   +0x30 divisor Q = 4, +0x32 / +0x34 size thresholds 1 / 4 (+0x10 -> entries 0x11 / 0x14),
##   +0x38 far colour (1); near colour = palette entry 7 on planets 1 / 2, 5 on planet 4 (1B7D:1965..1983).
## Two passes of a grid fixed to the world (it scrolls as the player moves):
##   1. spacing 1 << S, cells -N..N around the camera's cell (camX >> S, camZ >> S), N = (E >> S) >> 1 = 9,
##      minus the hole |i| < M and |j| < M, M = N / Q = 2;
##   2. spacing 1 << (S - 1), N2 = ((E / Q) >> (S - 1)) >> 1 = 4, no hole.
## Each node (X, 0, Z): v = camera matrix * (X - camX, -camY, Z - camZ) (cockpit view: the matrix is forced
## to the yaw alone every frame, 2243:1506..1594); skipped when v.z <= 0; colour entry
## c = 0x10 + min(max((|v.x| + |v.y| + |v.z|) >> D, 0), 63) / 2; projected and clipped to the 320x90 view
## (putpixel 363D:0648 clips too). c < 0x11: a plus of 5 pixels; c < 0x14: the pixel and (x+1, y+1); else 1 pixel.
## The ramp 0x10..0x2F (2D3F:064E): entry k = ((far * k) >> 5) + (((63 - k) * near) >> 5) per 6-bit channel,
## written to the DAC as a byte (3A27:00BF), so the VGA keeps its low 6 bits (the near end overflows and wraps).
##
## The remake: nodes are computed in original units; their screen position comes from the remake camera (the
## same projection as the classic models) and is snapped to the original's 320x90 pixels of the windscreen;
## the pixels go into a 320x90 overlay that the classic sky shader shows (so the models cover the dots).

const COLS := 320
const ROWS := 90
const RAMP_BASE := 0x10
## MONDE.DAT [0x2558] (reveng ge/docs/format_monde_dat.md); the data's "horizon_view_threshold"
const THRESHOLD_DEFAULT := 525


## The view range above which the dots are drawn ([0x2558]).
static func threshold() -> int:
	return int(GameState.world_data.get("horizon_view_threshold", THRESHOLD_DEFAULT))


static func enabled() -> bool:
	return ViewRange.current > threshold()  # 2243:15DA..15EA: skipped when [0x2558] >= [0x1280]


## Near colour index (1B7D:1965..1983: 7 on planets 1 and 2, 5 on planet 4).
static func near_index(planet: int) -> int:
	return 5 if planet == 4 else 7


## The 32 dot colours (entries 0x10..0x2F, 2D3F:064E) as sRGB colours.
static func ramp(planet: int, header: Dictionary) -> Array[Color]:
	var pal := ClassicModels.palette(planet)
	var far: Color = pal[int(header.get("colour_38", 1)) & 15]
	var near: Color = pal[near_index(planet) & 15]
	var f := [far.r8 >> 2, far.g8 >> 2, far.b8 >> 2]
	var n := [near.r8 >> 2, near.g8 >> 2, near.b8 >> 2]
	var out: Array[Color] = []
	for k in 32:
		var c := []
		for ch in 3:
			c.append(ClassicModels.dac8((((f[ch] * k) >> 5) + (((63 - k) * n[ch]) >> 5)) & 63))
		out.append(Color8(c[0], c[1], c[2]))
	return out


## The dots of one frame, in drawing order: [col, row, entry, ...] per lit pixel of the 320x90 view (later ones
## overwrite earlier ones). `cam_o` = the camera in original units (WorldLoader.to_original), `yaw` = the camera's
## forward direction on the ground in original x / z, `project` = Callable(original Vector3) -> Vector2 view
## pixel (fractional; NAN when behind the camera).
static func plot(header: Dictionary, cam_o: Vector3, yaw: Vector2, project: Callable) -> PackedInt32Array:
	var out := PackedInt32Array()
	var ext := int(header.get("w2A", 600))
	var shift := int(header.get("w2C", 5))
	var dshift := int(header.get("w2E", 4))
	var q := int(header.get("w30", 4))
	var plus_below := int(header.get("w32", 1)) + RAMP_BASE
	var diag_below := int(header.get("w34", 4)) + RAMP_BASE
	if yaw.length() < 1e-6:
		return out
	var fwd := yaw.normalized()
	var right := Vector2(-fwd.y, fwd.x)  # sign irrelevant: only |v.x| is used
	var cx := int(floor(cam_o.x))
	var cz := int(floor(cam_o.z))
	var cy := absi(int(cam_o.y))
	var n := (ext >> shift) >> 1
	var hole := n / q if q != 0 else 0
	_pass(out, n, hole, shift, cx, cz, cy, fwd, right, dshift, plus_below, diag_below, project)
	if q != 0:
		shift -= 1
		n = ((ext / q) >> shift) >> 1
		_pass(out, n, 0, shift, cx, cz, cy, fwd, right, dshift, plus_below, diag_below, project)
	return out


static func _pass(out: PackedInt32Array, n: int, hole: int, shift: int, cx: int, cz: int, cy: int, fwd: Vector2,
		right: Vector2, dshift: int, plus_below: int, diag_below: int, project: Callable) -> void:
	var gx := cx >> shift
	var gz := cz >> shift
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			if hole > 0 and -hole < i and i < hole and -hole < j and j < hole:
				continue
			var x := (gx + j) << shift
			var z := (gz + i) << shift
			var d := Vector2(x - cx, z - cz)
			var vz := int(d.dot(fwd))
			if vz <= 0:
				continue
			var vx := int(d.dot(right))
			var e := RAMP_BASE + clampi((absi(vx) + cy + vz) >> dshift, 0, 63) / 2
			var s: Vector2 = project.call(Vector3(x, 0, z))
			if is_nan(s.x):
				continue
			var c := int(floor(s.x))
			var r := int(floor(s.y))
			if c < 0 or r < 0 or c >= COLS or r >= ROWS:
				continue
			_put(out, c, r, e)
			if e < plus_below:
				_put(out, c - 1, r, e)
				_put(out, c + 1, r, e)
				_put(out, c, r - 1, e)
				_put(out, c, r + 1, e)
			elif e < diag_below:
				_put(out, c + 1, r + 1, e)


static func _put(out: PackedInt32Array, c: int, r: int, e: int) -> void:
	if c < 0 or r < 0 or c >= COLS or r >= ROWS:
		return
	out.append(c)
	out.append(r)
	out.append(e)


## Every frame of the classic look (main.gd): fills the overlay of `d` (EnvironmentArt.classic_environment)
## from the camera and the windscreen rect `view` (viewport pixels); empty while the range is at most 525.
## Returns the number of lit pixels.
static func update(d: Dictionary, cam: Camera3D, view: Rect2, planet: int, header: Dictionary) -> int:
	var img: Image = d.get("classic_dots_image")
	var tex: ImageTexture = d.get("classic_dots_texture")
	if img == null or tex == null:
		return 0
	var pix := PackedInt32Array()
	if enabled() and view.size.x > 0.0 and view.size.y > 0.0:
		var f := -cam.global_basis.z
		var project := func(p: Vector3) -> Vector2:
			var g := WorldLoader.to_godot([p.x, p.y, p.z])
			if cam.is_position_behind(g):
				return Vector2(NAN, NAN)
			var s := cam.unproject_position(g)
			return Vector2((s.x - view.position.x) * COLS / view.size.x, (s.y - view.position.y) * ROWS / view.size.y)
		pix = plot(header, WorldLoader.to_original(cam.global_position), Vector2(f.x, -f.z), project)
	if not d.has("classic_dots_ramp"):
		d["classic_dots_ramp"] = ramp(planet, header)
	var colours: Array[Color] = d.classic_dots_ramp
	img.fill(Color(0, 0, 0, 0))
	for k in range(0, pix.size(), 3):
		img.set_pixel(pix[k], pix[k + 1], colours[pix[k + 2] - RAMP_BASE])
	tex.update(img)
	d["classic_dots_count"] = pix.size() / 3
	return pix.size() / 3
