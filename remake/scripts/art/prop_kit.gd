extends RefCounted
## Detail parts for the props / vehicles detail pass (2026-10-03, art direction "gritty and dirty"): stencils,
## bolted patches, soot and oil streaks, nozzles with heat staining, keypads, bezelled screens, cables, LEDs,
## warning plates. Everything draws into a MeshKit in its current transform; "plane" helpers work in a local
## frame whose XY is the surface and +Z points out of it (`plane_xf`). Decals sit 3..6 mm off their surface (the
## coplanar rule: never in the plane of the face they are painted on). Muted, desaturated colours (`mute`).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")

const STENCIL := Color(0.78, 0.76, 0.68)      # worn off-white stencil paint
const STENCIL_Y := Color(0.72, 0.6, 0.22)     # faded safety yellow
const SOOT := Color(0.05, 0.045, 0.04)
const OIL := Color(0.09, 0.07, 0.05)
const GUNMETAL := Color(0.27, 0.28, 0.29)
const DIRT := Color(0.33, 0.29, 0.23)

## 7-segment masks (a b c d e f g) for the stencilled digits.
const SEG := {
	"0": 0b1111110, "1": 0b0110000, "2": 0b1101101, "3": 0b1111001, "4": 0b0110011, "5": 0b1011011,
	"6": 0b1011111, "7": 0b1110000, "8": 0b1111111, "9": 0b1111011, "-": 0b0000001,
}


## A colour pulled towards a dusty grey (muted, desaturated), `amount` 0..1.
static func mute(c: Color, amount := 0.45) -> Color:
	var l := c.r * 0.3 + c.g * 0.55 + c.b * 0.15
	return c.lerp(Color(l, l * 0.97, l * 0.92), amount).darkened(amount * 0.12)


## Frame at `o` with +Z along `normal` and X as close to `xdir` as possible (Y = Z x X... i.e. up the surface).
static func plane_xf(o: Vector3, xdir: Vector3, normal: Vector3) -> Transform3D:
	var z := normal.normalized()
	var x := (xdir - z * xdir.dot(z)).normalized()
	var y := z.cross(x)
	return Transform3D(Basis(x, y, z), o)


## Flat quad in the plane frame (normal +Z) from (x0, y0) to (x1, y1) at height z.
static func flat(k: MeshKit, key: String, x0: float, y0: float, x1: float, y1: float, z: float, e := -1.0) -> void:
	k.quad(key, Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z), e)


## Stencilled digits (7 segments) centred at (x, y), digit height h, in the plane frame.
static func digits(k: MeshKit, text: String, x: float, y: float, h: float, col := STENCIL, z := 0.004, key := "grimy") -> void:
	var w := h * 0.55
	var t := h * 0.13
	var pitch := w + h * 0.22
	var x0 := x - (text.length() * pitch - h * 0.22) * 0.5
	k.push_tint(col)
	for i in text.length():
		var m: int = SEG.get(text[i], 0)
		var l := x0 + i * pitch
		var r := l + w
		var b := y - h * 0.5
		var tp := y + h * 0.5
		var mid := y
		var segs := [
			[l + t * 0.5, tp - t, r - t * 0.5, tp],          # a top
			[r - t, mid + t * 0.3, r, tp - t * 0.6],         # b upper right
			[r - t, b + t * 0.6, r, mid - t * 0.3],          # c lower right
			[l + t * 0.5, b, r - t * 0.5, b + t],            # d bottom
			[l, b + t * 0.6, l + t, mid - t * 0.3],          # e lower left
			[l, mid + t * 0.3, l + t, tp - t * 0.6],         # f upper left
			[l + t * 0.5, mid - t * 0.5, r - t * 0.5, mid + t * 0.5],   # g middle
		]
		for si in 7:
			if m & (1 << (6 - si)):
				var s: Array = segs[si]
				flat(k, key, s[0], s[1], s[2], s[3], z)
	k.pop_tint()


## Diagonal warning stripes (two colours) on a strip in the plane frame.
static func stripes(k: MeshKit, x0: float, y0: float, w: float, h: float, z := 0.004, a := Parts.HAZARD, b := Color(0.07, 0.07, 0.07), pitch := 0.1) -> void:
	k.push_tint(mute(b, 0.2))
	flat(k, "grimy", x0, y0, x0 + w, y0 + h, z)
	k.pop_tint()
	k.push_tint(mute(a, 0.3))
	var n := int(ceil((w + h) / pitch))
	for i in n:
		if i % 2:
			continue
		var s0 := x0 + i * pitch - h
		var p := []
		# parallelogram from (s0, y0)-(s0 + pitch, y0) to (s0 + h, y0 + h)-(s0 + h + pitch, y0 + h), clipped to the strip
		var xa0 := clampf(s0, x0, x0 + w)
		var xa1 := clampf(s0 + pitch, x0, x0 + w)
		var xb0 := clampf(s0 + h, x0, x0 + w)
		var xb1 := clampf(s0 + h + pitch, x0, x0 + w)
		if xa1 - xa0 < 0.002 and xb1 - xb0 < 0.002:
			continue
		p = [Vector3(xa0, y0, z + 0.001), Vector3(xa1, y0, z + 0.001), Vector3(xb1, y0 + h, z + 0.001), Vector3(xb0, y0 + h, z + 0.001)]
		k.tri("grimy", p[0], p[1], p[2])
		k.tri("grimy", p[0], p[2], p[3])
	k.pop_tint()


## Warning triangle plate (yellow, dark border and bar) centred at (x, y), side s.
static func warning(k: MeshKit, x: float, y: float, s: float, z := 0.004) -> void:
	var hgt := s * 0.866
	k.push_tint(Color(0.08, 0.08, 0.08))
	k.tri("grimy", Vector3(x - s * 0.5, y - hgt * 0.4, z), Vector3(x + s * 0.5, y - hgt * 0.4, z), Vector3(x, y + hgt * 0.6, z))
	k.pop_tint()
	var i := s * 0.72
	var hi := i * 0.866
	k.push_tint(mute(Parts.HAZARD, 0.3))
	k.tri("grimy", Vector3(x - i * 0.5, y - hi * 0.4 - hgt * 0.04, z + 0.001), Vector3(x + i * 0.5, y - hi * 0.4 - hgt * 0.04, z + 0.001), Vector3(x, y + hi * 0.6 - hgt * 0.04, z + 0.001))
	k.pop_tint()
	k.push_tint(Color(0.08, 0.08, 0.08))
	flat(k, "grimy", x - s * 0.04, y - hgt * 0.12, x + s * 0.04, y + hgt * 0.3, z + 0.002)
	flat(k, "grimy", x - s * 0.04, y - hgt * 0.27, x + s * 0.04, y - hgt * 0.19, z + 0.002)
	k.pop_tint()


## Bolted repair patch: a raised plate of another paint with bolt heads in the corners (plane frame).
static func patch(k: MeshKit, x: float, y: float, w: float, h: float, col: Color, z := 0.0, key := "grimy", bolts := 2) -> void:
	k.push_tint(col)
	k.box(key, Vector3(x, y, z + 0.006), Vector3(w, h, 0.012), 0.004)
	k.pop_tint()
	if bolts <= 0:
		return
	k.push_tint(Parts.STEEL.darkened(0.25))
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			if bolts == 2 and sx * sy > 0.0:
				continue
			k.box("steel", Vector3(x + sx * (w * 0.5 - 0.025), y + sy * (h * 0.5 - 0.025), z + 0.014), Vector3(0.018, 0.018, 0.008))
	k.pop_tint()


## Tapered streak running down the plane from (x, y) (soot, oil, rust run-off), length l, width w.
static func streak(k: MeshKit, x: float, y: float, w: float, l: float, col := SOOT, z := 0.003, key := "grimy") -> void:
	k.push_tint(col)
	var p := [Vector3(x - w * 0.5, y, z), Vector3(x + w * 0.5, y, z), Vector3(x + w * 0.15, y - l, z), Vector3(x - w * 0.25, y - l * 0.85, z)]
	k.poly(key, [p[0], p[3], p[2], p[1]])
	k.pop_tint()


## Scorch blotch (irregular dark polygon) centred at (x, y), radius r.
static func scorch(k: MeshKit, x: float, y: float, r: float, rng: RandomNumberGenerator, col := SOOT, z := 0.003) -> void:
	k.push_tint(col)
	var n := 9
	var pts := []
	for i in n:
		var a := TAU * i / n
		var rr := r * rng.randf_range(0.55, 1.0)
		pts.append(Vector3(x + cos(a) * rr, y + sin(a) * rr * 0.8, z))
	for i in n:
		k.tri("soot", Vector3(x, y, z), pts[i], pts[(i + 1) % n])
	k.pop_tint()


## Small LED / status lamp: a dark housing and a glowing lens, facing +Z of the plane frame.
static func led(k: MeshKit, x: float, y: float, col: Color, s := 0.02, z := 0.0, key := "glow") -> void:
	k.push_tint(Color(0.06, 0.06, 0.06))
	k.box("rubber", Vector3(x, y, z + 0.005), Vector3(s * 1.7, s * 1.7, 0.01))
	k.pop_tint()
	k.push_tint(col)
	k.box(key, Vector3(x, y, z + 0.012), Vector3(s, s, 0.006))
	k.pop_tint()


## Screen with a chunky worn bezel, centred at (x, y), w x h (plane frame). `key` = screen material.
static func screen(k: MeshKit, key: String, x: float, y: float, w: float, h: float, z := 0.0, bezel := GUNMETAL) -> void:
	var b := 0.03
	k.push_tint(bezel)
	k.box("grimy", Vector3(x, y + h * 0.5 + b * 0.5, z + 0.015), Vector3(w + b * 2, b, 0.03))
	k.box("grimy", Vector3(x, y - h * 0.5 - b * 0.5, z + 0.015), Vector3(w + b * 2, b, 0.03))
	k.box("grimy", Vector3(x - w * 0.5 - b * 0.5, y, z + 0.015), Vector3(b, h, 0.03))
	k.box("grimy", Vector3(x + w * 0.5 + b * 0.5, y, z + 0.015), Vector3(b, h, 0.03))
	k.pop_tint()
	k.push_tint(Color(0.05, 0.05, 0.05))
	flat(k, "rubber", x - w * 0.5, y - h * 0.5, x + w * 0.5, y + h * 0.5, z + 0.002)
	k.pop_tint()
	k.panel(key, Vector3(x - w * 0.5, y - h * 0.5, z + 0.008), Vector3(w, 0, 0), Vector3(0, h, 0))


## Keypad: rows x cols worn buttons (one lit), centred at (x, y), pitch p (plane frame).
static func keypad(k: MeshKit, x: float, y: float, cols: int, rows: int, p: float, rng: RandomNumberGenerator, z := 0.0) -> void:
	k.push_tint(Color(0.1, 0.1, 0.1))
	k.box("rubber", Vector3(x, y, z + 0.006), Vector3(cols * p + 0.02, rows * p + 0.02, 0.012))
	k.pop_tint()
	for r in rows:
		for c in cols:
			var px := x + (c - (cols - 1) * 0.5) * p
			var py := y + (r - (rows - 1) * 0.5) * p
			var col := Color(0.52, 0.5, 0.45).darkened(rng.randf() * 0.35)
			if r == 0 and c == cols - 1:
				col = Color(0.55, 0.18, 0.12)
			elif r == 0 and c == 0:
				col = Color(0.2, 0.42, 0.2)
			k.push_tint(col)
			k.box("plastic", Vector3(px, py, z + 0.016), Vector3(p * 0.72, p * 0.72, 0.012))
			k.pop_tint()


## Louvred grille (plane frame), centred at (x, y).
static func grille(k: MeshKit, x: float, y: float, w: float, h: float, z := 0.0, col := GUNMETAL, slat := 0.035) -> void:
	k.push_tint(col)
	k.box("grimy", Vector3(x, y, z + 0.008), Vector3(w + 0.03, h + 0.03, 0.016))
	k.pop_tint()
	k.push_tint(Color(0.03, 0.03, 0.03))
	flat(k, "rubber", x - w * 0.5, y - h * 0.5, x + w * 0.5, y + h * 0.5, z + 0.017)
	k.pop_tint()
	k.push_tint(col.darkened(0.2))
	var n := maxi(2, int(h / slat))
	for i in n:
		var yy := y - h * 0.5 + (i + 0.5) * h / n
		k.push(Transform3D(Basis(Vector3.RIGHT, -0.7), Vector3(x, yy, z + 0.022)))
		k.box("steel", Vector3.ZERO, Vector3(w, 0.004, h / n * 1.1))
		k.pop()
	k.pop_tint()


## Sagging cable between a and b (rubber), `sag` metres at the middle.
static func cable(k: MeshKit, a: Vector3, b: Vector3, r: float, sag: float, col := Color(0.07, 0.07, 0.07), segs := 6) -> void:
	var pts := []
	var rad := []
	for i in segs + 1:
		var t := float(i) / segs
		pts.append(a.lerp(b, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0))
		rad.append(r)
	k.push_tint(col)
	k.tube("rubber", pts, rad, 6, false)
	k.pop_tint()


## Rocket / thruster nozzle along `dir` from `base`: a flared bell of length l, throat r0, exit r1, heat-stained in bands (straw -> blue -> violet -> soot at the lip), dark inside with a dim glow deep in.
static func nozzle(k: MeshKit, base: Vector3, dir: Vector3, r0: float, r1: float, l: float, glow := Color(1.0, 0.45, 0.2), segs := 14) -> void:
	var y := dir.normalized()
	var x := y.cross(Vector3.UP if absf(y.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	k.push(Transform3D(Basis(x, y, z), base))
	var bands := [Color(0.4, 0.38, 0.35), Color(0.55, 0.45, 0.28), Color(0.3, 0.3, 0.42), Color(0.28, 0.2, 0.3), Color(0.08, 0.07, 0.06)]
	var nb := bands.size()
	for i in nb:
		var t0 := float(i) / nb
		var t1 := float(i + 1) / nb
		var ra := lerpf(r0, r1, pow(t0, 1.6))
		var rb := lerpf(r0, r1, pow(t1, 1.6))
		k.push_tint(bands[i])
		k.lathe("soot", [Vector2(ra, l * t0), Vector2(rb, l * t1)], segs, true)
		k.pop_tint()
	# lip ring and the dark inside (inward-facing surface: lathe a profile running back down at a smaller radius)
	k.push_tint(Color(0.12, 0.11, 0.1))
	k.lathe("soot", [Vector2(r1, l), Vector2(r1 * 0.9, l + 0.004)], segs, true)
	k.pop_tint()
	k.push_tint(SOOT)
	k.lathe("soot", [Vector2(r1 * 0.9, l + 0.004), Vector2(r0 * 0.85, l * 0.25)], segs, true)
	k.pop_tint()
	k.push_tint(glow)
	k.disc("glow_soft", Vector3(0, l * 0.25, 0), r0 * 0.85, segs, true)
	k.pop_tint()
	k.pop()


## Row of bolt heads between a and b (any plane; small boxes, cheap).
static func bolt_row(k: MeshKit, a: Vector3, b: Vector3, n: int, s := 0.016) -> void:
	k.push_tint(Parts.STEEL.darkened(0.3))
	for i in n:
		k.box("steel", a.lerp(b, (i + 0.5) / n), Vector3(s, s, s))
	k.pop_tint()


## Dust / dirt film at the foot of a prop: an irregular dark ring on the ground (y = 0.004), radius r.
static func ground_dirt(k: MeshKit, c: Vector3, r: float, rng: RandomNumberGenerator, col := DIRT) -> void:
	k.push_tint(col)
	var n := 12
	var inner := []
	var outer := []
	for i in n:
		var a := TAU * i / n
		var d := Vector3(cos(a), 0, sin(a))
		inner.append(c + d * r * 0.55 + Vector3(0, 0.004, 0))
		outer.append(c + d * r * rng.randf_range(0.85, 1.15) + Vector3(0, 0.004, 0))
	for i in n:
		var j := (i + 1) % n
		k.tri("grimy", inner[i], outer[j], outer[i], 0.0)
		k.tri("grimy", inner[i], inner[j], outer[j], 0.0)
	k.pop_tint()


## Flat ring (annulus) in the plane frame centred at (x, y).
static func ring(k: MeshKit, key: String, x: float, y: float, r0: float, r1: float, z := 0.004, segs := 16) -> void:
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		var p0 := Vector3(x + cos(a0) * r0, y + sin(a0) * r0, z)
		var p1 := Vector3(x + cos(a1) * r0, y + sin(a1) * r0, z)
		var q0 := Vector3(x + cos(a0) * r1, y + sin(a0) * r1, z)
		var q1 := Vector3(x + cos(a1) * r1, y + sin(a1) * r1, z)
		k.tri(key, p0, q0, q1)
		k.tri(key, p0, q1, p1)


## Lightning-bolt pictogram (recharge) centred at (x, y), height s, in the plane frame.
static func bolt_icon(k: MeshKit, key: String, x: float, y: float, s: float, z := 0.004) -> void:
	var u := s
	# upper stroke (leans right) and lower stroke, overlapping at the middle step
	k.poly(key, [Vector3(x - 0.05 * u, y + 0.5 * u, z), Vector3(x - 0.24 * u, y - 0.04 * u, z), Vector3(x + 0.04 * u, y - 0.04 * u, z), Vector3(x + 0.2 * u, y + 0.5 * u, z)])
	k.poly(key, [Vector3(x - 0.06 * u, y + 0.08 * u, z + 0.0005), Vector3(x - 0.02 * u, y - 0.5 * u, z + 0.0005), Vector3(x + 0.26 * u, y + 0.08 * u, z + 0.0005)])


# ------------------------------------------------------------------------------------------- leftover detail pass
# (2026-10-03: card readers, medi-blocs, generators, signs / banners / paintings, floor plates, monuments, the egg)

## Frame on a flat face (centre c, edge a -> b, outward normal n) whose +Y points towards `up_pt` (plane frame for
## the decal helpers above: X along the face, +Z out of it).
static func face_xf(c: Vector3, a: Vector3, b: Vector3, n: Vector3, up_pt: Vector3) -> Transform3D:
	var xf := plane_xf(c, b - a, n)
	if xf.basis.y.dot(up_pt - c) < 0.0:
		xf = plane_xf(c, a - b, n)
	return xf


## Irregular blotch (rust bloom, oil spot, stain) in material `key`, centred at (x, y), radius r (plane frame).
static func blotch(k: MeshKit, key: String, x: float, y: float, r: float, rng: RandomNumberGenerator, col: Color, z := 0.003, squash := 0.8) -> void:
	k.push_tint(col)
	var n := 8
	var pts := []
	for i in n:
		var a := TAU * i / n
		var rr := r * rng.randf_range(0.5, 1.0)
		pts.append(Vector3(x + cos(a) * rr, y + sin(a) * rr * squash, z))
	for i in n:
		k.tri(key, Vector3(x, y, z), pts[i], pts[(i + 1) % n])
	k.pop_tint()


## A few thin scuff / scratch marks (bright worn metal or dark gouges) in the box (x, y, w, h) (plane frame).
static func scratches(k: MeshKit, rng: RandomNumberGenerator, x: float, y: float, w: float, h: float, n: int, z := 0.003, col := Color(0.55, 0.53, 0.5), width := 0.004) -> void:
	k.push_tint(col)
	for i in n:
		var p := Vector2(x + rng.randf_range(-0.5, 0.5) * w, y + rng.randf_range(-0.5, 0.5) * h)
		var a := rng.randf_range(-0.6, 0.6) + (PI * 0.5 if rng.randf() < 0.3 else 0.0)
		var l := rng.randf_range(0.2, 0.5) * maxf(w, h)
		var d := Vector2(cos(a), sin(a)) * l
		var nn := Vector2(-d.y, d.x).normalized() * width * rng.randf_range(0.6, 1.3)
		var q := p + d
		k.quad("grimy", Vector3(p.x - nn.x, p.y - nn.y, z), Vector3(q.x, q.y, z), Vector3(q.x + nn.x * 0.3, q.y + nn.y * 0.3, z), Vector3(p.x + nn.x, p.y + nn.y, z), -1.0, false)
	k.pop_tint()


## Pressure / temperature gauge: steel bezel, cream dial with a red zone, needle, dusty glass (plane frame).
static func gauge(k: MeshKit, x: float, y: float, r: float, rng: RandomNumberGenerator, z := 0.0, needle := -1.0) -> void:
	k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, y, z)))
	k.push_tint(Parts.STEEL.darkened(0.35))
	k.cyl("steel", Vector3.ZERO, r * 1.18, r * 1.1, r * 0.35, 14)
	k.pop_tint()
	k.pop()
	k.push_tint(Color(0.72, 0.68, 0.56))
	ring(k, "plastic", x, y, 0.0, r * 0.98, z + r * 0.36, 14)
	k.pop_tint()
	k.push_tint(Color(0.6, 0.16, 0.1))
	for i in 3:
		var a0 := -0.6 - i * 0.18
		var a1 := a0 - 0.18
		k.tri("plastic", Vector3(x + cos(a0) * r * 0.8, y + sin(a0) * r * 0.8, z + r * 0.36 + 0.001), Vector3(x + cos(a1) * r * 0.95, y + sin(a1) * r * 0.95, z + r * 0.36 + 0.001), Vector3(x + cos(a0) * r * 0.95, y + sin(a0) * r * 0.95, z + r * 0.36 + 0.001))
	k.pop_tint()
	var na := needle if needle >= 0.0 else rng.randf_range(0.6, 2.6)
	k.push_tint(Color(0.08, 0.08, 0.08))
	var tipp := Vector3(x + cos(na) * r * 0.8, y + sin(na) * r * 0.8, z + r * 0.36 + 0.003)
	var side := Vector3(-sin(na), cos(na), 0) * r * 0.06
	k.tri("plastic", Vector3(x, y, z + r * 0.36 + 0.003) - side, tipp, Vector3(x, y, z + r * 0.36 + 0.003) + side)
	k.pop_tint()
	k.push_tint(Color(0.6, 0.55, 0.42))
	ring(k, "grimy_glass", x, y, 0.0, r, z + r * 0.36 + 0.006, 14)
	k.pop_tint()


## Ribbed (corrugated) hose along a polyline: a rubber tube with a band every `pitch` metres.
static func hose(k: MeshKit, pts: Array, r: float, col := Color(0.12, 0.12, 0.12), pitch := 0.06, smooth := true) -> void:
	var sp := pts
	if smooth and pts.size() >= 3:
		sp = []
		for i in pts.size() - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var a0: Vector3 = pts[maxi(i - 1, 0)]
			var b1: Vector3 = pts[mini(i + 2, pts.size() - 1)]
			for s in 4:
				var t := s / 4.0
				# Catmull-Rom
				var t2 := t * t
				var t3 := t2 * t
				sp.append(0.5 * ((2.0 * a) + (-a0 + b) * t + (2.0 * a0 - 5.0 * a + 4.0 * b - b1) * t2 + (-a0 + 3.0 * a - 3.0 * b + b1) * t3))
		sp.append(pts[pts.size() - 1])
	var rad := []
	for p in sp:
		rad.append(r)
	k.push_tint(col)
	k.tube("rubber", sp, rad, 6, false)
	var acc := 0.0
	for i in sp.size() - 1:
		var a: Vector3 = sp[i]
		var b: Vector3 = sp[i + 1]
		var l := a.distance_to(b)
		var d := (b - a) / maxf(l, 0.0001)
		var s := pitch - acc
		while s < l:
			var p := a + d * s
			k.rod("rubber", p - d * 0.006, p + d * 0.006, r * 1.18, 6)
			s += pitch
		acc = l - (s - pitch)
		acc = fposmod(acc, pitch)
	k.pop_tint()


## Row of thin cooling fins on a face (plane frame): n fins across w, each h tall, sticking out `depth`.
static func fins(k: MeshKit, x: float, y: float, w: float, h: float, n: int, depth: float, z := 0.0, col := GUNMETAL, key := "grimy") -> void:
	k.push_tint(col)
	k.box(key, Vector3(x, y, z + 0.006), Vector3(w + 0.02, h + 0.02, 0.012))
	for i in n:
		var fx := x - w * 0.5 + (i + 0.5) * w / n
		k.box(key, Vector3(fx, y, z + 0.012 + depth * 0.5), Vector3(0.006, h, depth))
	k.pop_tint()
