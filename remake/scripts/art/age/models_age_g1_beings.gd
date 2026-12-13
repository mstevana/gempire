extends RefCounted
## AGE art pass, group 1: the sprite-only models (no polygon original, only pre-drawn distance frames): the Beings
## ALIEN, BONZE, BONZE2, BOSSU, BOSSU2, the creatures BOUYON, BOUYON2 and the sprite props BALISE, CACTUS.
## Root = age_g1_being.gd (a SpriteBillboard: F2 shows the original frames); the remake is split into parts named
## by role (Body, Head, Jaw, ArmL/R, LegL/R, Stalk<n>, Tent<n>, Spin, Charge, Glow, Hover) that the runtime
## animates (idle / move / wind-up / hit / death). Built for focal 200 (frame px * 1.73 / 66 m), front = -Z,
## y = 0 = the object position (the frame's bottom edge). Organic shapes: smooth lofts / blobs with per-vertex
## countershading and mottling, fur tufts, claws, spines (GE's animal parts are the quality bar).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const K := preload("res://scripts/art/age/age_g1_kit.gd")
const B := preload("res://scripts/art/age/age_g1_build.gd")

const MODELS := {
	"ALIEN": "alien",
	"BONZE": "bonze",
	"BONZE2": "bonze2",
	"BOSSU": "bossu",
	"BOSSU2": "bossu2",
	"BOUYON": "bouyon",
	"BOUYON2": "bouyon2",
	"BALISE": "balise",
	"CACTUS": "cactus",
}

const VIS_END := 160.0


# =====================================================================================================
# helpers: noise, colour, smooth organic surfaces

static func _hash3(x: float, y: float, z: float) -> float:
	return fposmod(sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453, 1.0)


static func _vn(p: Vector3) -> float:
	var i := p.floor()
	var f := p - i
	f = f * f * (Vector3(3, 3, 3) - 2.0 * f)
	var a := lerpf(_hash3(i.x, i.y, i.z), _hash3(i.x + 1, i.y, i.z), f.x)
	var b := lerpf(_hash3(i.x, i.y + 1, i.z), _hash3(i.x + 1, i.y + 1, i.z), f.x)
	var c := lerpf(_hash3(i.x, i.y, i.z + 1), _hash3(i.x + 1, i.y, i.z + 1), f.x)
	var d := lerpf(_hash3(i.x, i.y + 1, i.z + 1), _hash3(i.x + 1, i.y + 1, i.z + 1), f.x)
	return lerpf(lerpf(a, b, f.y), lerpf(c, d, f.y), f.z)


## Two-octave value noise, 0..1.
static func _n3(p: Vector3, freq: float) -> float:
	return _vn(p * freq) * 0.65 + _vn(p * freq * 2.03 + Vector3(5.2, 1.3, 7.7)) * 0.35


static func _lin(c: Color) -> Color:
	var l := c.srgb_to_linear()
	l.a = 0.0
	return l


static func _cr(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


## Countershaded, mottled colour function (f along, d = surface direction, p = position) -> sRGB.
static func _cs(back: Color, belly: Color, mott := Color(-1, 0, 0), amt := 0.0, freq := 8.0, hi := Color(-1, 0, 0), hi_amt := 0.0) -> Callable:
	return func(_f: float, d: Vector3, p: Vector3) -> Color:
		var c := belly.lerp(back, smoothstep(-0.55, 0.55, d.y))
		if amt > 0.0:
			c = c.lerp(mott, clampf(_n3(p, freq) * 2.2 - 0.95, 0.0, 1.0) * amt)
		if hi_amt > 0.0:
			c = c.lerp(hi, smoothstep(0.8, 0.97, _hash3(p.x * 41.0, p.y * 37.0, p.z * 23.0)) * hi_amt)
		return c


static func _flat(c: Color) -> Callable:
	return func(_f: float, _d: Vector3, _p: Vector3) -> Color:
		return c


static func _grad(c0: Color, c1: Color) -> Callable:
	return func(f: float, _d: Vector3, _p: Vector3) -> Color:
		return c0.lerp(c1, f)


## Smooth triangle, winding fixed from its vertex normals; colours linear.
static func _tri(k: MeshKit, key: String, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	if (b - a).cross(c - a).dot(na + nb + nc) < 0.0:
		k.tri_n(key, a, c, b, na, nc, nb, ca, cc, cb)
	else:
		k.tri_n(key, a, b, c, na, nb, nc, ca, cb, cc)


## Closed-around grid surface: P[i][j] rings, C[i][j] sRGB colours, CEN[i] ring centres (normals face away).
static func _grid(k: MeshKit, key: String, P: Array, C: Array, CEN: Array) -> void:
	var n := P.size()
	var m: int = (P[0] as Array).size()
	var N := []
	var LC := []
	for i in n:
		var row := []
		var crow := []
		for j in m:
			var dI: Vector3 = P[mini(i + 1, n - 1)][j] - P[maxi(i - 1, 0)][j]
			var dJ: Vector3 = P[i][(j + 1) % m] - P[i][(j - 1 + m) % m]
			var nn := dI.cross(dJ)
			var out: Vector3 = P[i][j] - CEN[i]
			if nn.length_squared() < 1e-14:
				nn = out
			elif nn.dot(out) < 0.0:
				nn = -nn
			row.append(nn.normalized() if nn.length_squared() > 1e-16 else Vector3.UP)
			crow.append(_lin(C[i][j]))
		N.append(row)
		LC.append(crow)
	for i in n - 1:
		for j in m:
			var q := (j + 1) % m
			_tri(k, key, P[i][j], P[i][q], P[i + 1][q], N[i][j], N[i][q], N[i + 1][q], LC[i][j], LC[i][q], LC[i + 1][q])
			_tri(k, key, P[i][j], P[i + 1][q], P[i + 1][j], N[i][j], N[i + 1][q], N[i + 1][j], LC[i][j], LC[i + 1][q], LC[i + 1][j])


static func _rs(s: Array) -> float:
	return float(s[1])


static func _ru(s: Array) -> float:
	return float(s[2]) if s.size() > 2 else float(s[1])


## Organic loft: elliptical sections [centre, r_side, (r_up)] along a Catmull-Rom spine (parallel-transported
## frame, `up` = hint of the first section's r_up axis), surface noise `bump` (m) at `bfreq`, colours from colf.
static func _loft(k: MeshKit, key: String, secs: Array, colf: Callable, segs := 10, sub := 2, cap0 := true, cap1 := true, up := Vector3.UP, bump := 0.0, bfreq := 8.0) -> void:
	var n0 := secs.size()
	var R := []
	for i in n0 - 1:
		var p1: Vector3 = secs[i][0]
		var p2: Vector3 = secs[i + 1][0]
		var p0: Vector3 = secs[i - 1][0] if i > 0 else p1 - (p2 - p1)
		var p3: Vector3 = secs[i + 2][0] if i + 2 < n0 else p2 + (p2 - p1)
		for q in sub + 1:
			var f := float(q) / float(sub + 1)
			R.append([_cr(p0, p1, p2, p3, f), lerpf(_rs(secs[i]), _rs(secs[i + 1]), f), lerpf(_ru(secs[i]), _ru(secs[i + 1]), f), (float(i) + f) / float(n0 - 1)])
	R.append([secs[n0 - 1][0], _rs(secs[n0 - 1]), _ru(secs[n0 - 1]), 1.0])
	var n := R.size()
	var P := []
	var C := []
	var CEN := []
	var TAN := []
	var s_prev := Vector3.ZERO
	for i in n:
		var c: Vector3 = R[i][0]
		var t: Vector3 = ((R[mini(i + 1, n - 1)][0] as Vector3) - (R[maxi(i - 1, 0)][0] as Vector3)).normalized()
		var s: Vector3
		if i == 0:
			s = t.cross(up)
			if s.length() < 0.05:
				s = t.cross(Vector3.RIGHT if absf(t.x) < 0.9 else Vector3.BACK)
		else:
			s = s_prev - t * s_prev.dot(t)
			if s.length() < 1e-4:
				s = s_prev
		s = s.normalized()
		s_prev = s
		var u := s.cross(t).normalized()
		var f: float = R[i][3]
		var edge := sin(PI * float(i) / float(n - 1))
		var ring := []
		var crow := []
		for j in segs:
			var a := TAU * float(j) / float(segs)
			var d := s * cos(a) + u * sin(a)
			var p: Vector3 = c + s * cos(a) * float(R[i][1]) + u * sin(a) * float(R[i][2])
			if bump > 0.0:
				p += d * bump * edge * (_n3(p, bfreq) - 0.5) * 2.0
			ring.append(p)
			crow.append(colf.call(f, d, p))
		P.append(ring)
		C.append(crow)
		CEN.append(c)
		TAN.append(t)
	_grid(k, key, P, C, CEN)
	for e: Array in [[0, cap0, -1.0], [n - 1, cap1, 1.0]]:
		if not e[1]:
			continue
		var ii: int = e[0]
		var rr := minf(float(R[ii][1]), float(R[ii][2]))
		if rr < 0.004:
			continue
		var tn: Vector3 = (TAN[ii] as Vector3) * float(e[2])
		var tip: Vector3 = (CEN[ii] as Vector3) + tn * rr * 0.45
		var avg := Color(0, 0, 0, 0)
		for cc: Color in C[ii]:
			avg += cc
		avg /= float(segs)
		var la := _lin(avg)
		for j in segs:
			var q := (j + 1) % segs
			var pa: Vector3 = P[ii][j]
			var pb: Vector3 = P[ii][q]
			_tri(k, key, tip, pa, pb, tn, (pa - CEN[ii]).normalized().lerp(tn, 0.5).normalized(),
				(pb - CEN[ii]).normalized().lerp(tn, 0.5).normalized(), la, _lin(C[ii][j]), _lin(C[ii][q]))


## Ellipsoid blob with optional radial displacement disp(d) (fraction) and orientation `basis`.
static func _blob(k: MeshKit, key: String, c: Vector3, r: Vector3, colf: Callable, rings := 8, segs := 12, disp := Callable(), basis := Basis.IDENTITY) -> void:
	var P := []
	var C := []
	var CEN := []
	for i in rings + 1:
		var th := -PI / 2 + PI * float(i) / float(rings)
		var row := []
		var crow := []
		for j in segs:
			var ph := TAU * float(j) / float(segs)
			var d := Vector3(cos(th) * cos(ph), sin(th), cos(th) * sin(ph))
			var rr := 1.0
			if disp.is_valid():
				rr += float(disp.call(d))
			var p := c + basis * (d * r * rr)
			row.append(p)
			crow.append(colf.call(float(i) / float(rings), (basis * (d / r)).normalized(), p))
		P.append(row)
		C.append(crow)
		CEN.append(c)
	_grid(k, key, P, C, CEN)


## Cone spike / tuft / tooth from `base` to `tip` (optionally bent through its middle), colours sRGB c0 -> c1.
static func _spike(k: MeshKit, key: String, base: Vector3, tip: Vector3, r: float, c0: Color, c1: Color, sides := 3, bend := Vector3.ZERO) -> void:
	var ax := (tip - base).normalized()
	if ax.length_squared() < 0.5:
		return
	var ref := Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT
	var e1 := ax.cross(ref).normalized()
	var e2 := ax.cross(e1)
	var pts: Array = [base]
	var rad: Array = [r]
	var cols: Array = [_lin(c0)]
	if bend != Vector3.ZERO:
		pts.append((base + tip) * 0.5 + bend)
		rad.append(r * 0.55)
		cols.append(_lin(c0.lerp(c1, 0.5)))
	pts.append(tip)
	rad.append(0.0)
	cols.append(_lin(c1))
	for s in pts.size() - 1:
		var pa: Vector3 = pts[s]
		var pb: Vector3 = pts[s + 1]
		var seg_ax := (pb - pa).normalized()
		for j in sides:
			var a0 := TAU * float(j) / float(sides)
			var a1 := TAU * float(j + 1) / float(sides)
			var d0 := e1 * cos(a0) + e2 * sin(a0)
			var d1 := e1 * cos(a1) + e2 * sin(a1)
			var A := pa + d0 * float(rad[s])
			var Bv := pa + d1 * float(rad[s])
			if float(rad[s + 1]) <= 0.0:
				_tri(k, key, A, Bv, pb, d0, d1, ((d0 + d1) * 0.5 + seg_ax * 0.3).normalized(), cols[s], cols[s], cols[s + 1])
			else:
				var Cv := pb + d1 * float(rad[s + 1])
				var D := pb + d0 * float(rad[s + 1])
				_tri(k, key, A, Bv, Cv, d0, d1, d1, cols[s], cols[s], cols[s + 1])
				_tri(k, key, A, Cv, D, d0, d1, d0, cols[s], cols[s + 1], cols[s + 1])


## Curved, tapering claw / horn tip.
static func _claw(k: MeshKit, key: String, base: Vector3, dir: Vector3, length: float, r: float, c0: Color, c1: Color, curl := Vector3.ZERO, segs := 6) -> void:
	var secs := []
	var dn := dir.normalized()
	for i in 5:
		var f := float(i) / 4.0
		secs.append([base + dn * length * f + curl * f * f, maxf(r * (1.0 - 0.94 * f), 0.0015)])
	_loft(k, key, secs, _grad(c0, c1), segs, 1, true, false)


## Torus (rings, rims, lids, valve wheels) around `axis` through `c`; `arc` < TAU for an open arc from `a0`.
static func _torus(k: MeshKit, key: String, c: Vector3, axis: Vector3, R: float, r: float, col: Color, segs := 16, csegs := 6, arc := TAU, a0 := 0.0) -> void:
	var ax := axis.normalized()
	var ref := Vector3.UP if absf(ax.y) < 0.9 else Vector3.BACK
	var e1 := ax.cross(ref).normalized()
	var e2 := ax.cross(e1)
	var P := []
	var C := []
	var CEN := []
	for i in segs + 1:
		var a := a0 + arc * float(i) / float(segs)
		var rd := e1 * cos(a) + e2 * sin(a)
		var cen := c + rd * R
		var row := []
		var crow := []
		for j in csegs:
			var b := TAU * float(j) / float(csegs)
			row.append(cen + (rd * cos(b) + ax * sin(b)) * r)
			crow.append(col)
		P.append(row)
		C.append(crow)
		CEN.append(cen)
	_grid(k, key, P, C, CEN)


## Lathe about the vertical axis through `c` with per-vertex colours (prof = [Vector2(r, y)], outside on the right).
static func _lathe(k: MeshKit, key: String, c: Vector3, prof: Array, colf: Callable, segs := 24, a0 := 0.0, a1 := TAU) -> void:
	var full := is_equal_approx(a1 - a0, TAU)
	var cols := segs if full else segs + 1
	var n := prof.size()
	var pn := []
	for i in n:
		var a: Vector2 = prof[maxi(i - 1, 0)]
		var b: Vector2 = prof[mini(i + 1, n - 1)]
		var t := (b - a).normalized()
		pn.append(Vector2(t.y, -t.x))
	var P := []
	var N := []
	var C := []
	for i in n:
		var pr: Vector2 = prof[i]
		var row := []
		var nrow := []
		var crow := []
		for j in cols:
			var ang := a0 + (a1 - a0) * float(j) / float(segs)
			var cs := Vector3(cos(ang), 0, sin(ang))
			var p := c + cs * pr.x + Vector3(0, pr.y, 0)
			var nn: Vector3 = (cs * (pn[i] as Vector2).x + Vector3(0, (pn[i] as Vector2).y, 0)).normalized()
			row.append(p)
			nrow.append(nn)
			crow.append(_lin(colf.call(float(i) / float(maxi(n - 1, 1)), nn, p)))
		P.append(row)
		N.append(nrow)
		C.append(crow)
	for i in n - 1:
		for j in segs:
			var q := (j + 1) % cols
			_tri(k, key, P[i][j], P[i][q], P[i + 1][q], N[i][j], N[i][q], N[i + 1][q], C[i][j], C[i][q], C[i + 1][q])
			_tri(k, key, P[i][j], P[i + 1][q], P[i + 1][j], N[i][j], N[i + 1][q], N[i + 1][j], C[i][j], C[i + 1][q], C[i + 1][j])


static func _part(parts: Array, part_name: String, kit: MeshKit, pivot: Vector3, parent := "") -> void:
	parts.append({"name": part_name, "kit": kit, "pivot": pivot, "parent": parent})


static func _sprite(parts: Array, idle_style: int, extras: Array = []) -> Dictionary:
	var d := {"sprite": true, "parts": parts, "idle_style": idle_style, "visibility_end": VIS_END}
	if not extras.is_empty():
		d["detail_extras"] = extras
	return d


## A part kit whose node is turned half round Y (its rest basis), for parts the runtime rotates the "wrong"
## way for this design (the Jaw opens by +X rotation, which lifts a forward-pointing lower jaw): saved as an
## extra node of Detail with that basis, geometry drawn in model space as usual.
static func _turned_kit(pivot: Vector3, src: MeshKit) -> MeshKit:
	var k := MeshKit.new()
	k.key_map = src.key_map
	k.grade = src.grade
	k.push(Transform3D(Basis(Vector3.UP, PI), pivot).affine_inverse())
	return k


static func _turned_node(kit: MeshKit, file: String, node_name: String, pivot: Vector3) -> MeshInstance3D:
	var mi := B.mesh_node(kit, file, node_name, VIS_END, true)
	mi.visibility_range_end_margin = 8.0
	mi.transform = Transform3D(Basis(Vector3.UP, PI), pivot)
	return mi


# =====================================================================================================
# ALIEN (M2_00 Being 35): a teal cyclops brute. Hulking hunched torso with a dorsal hump and chitin scutes, a
# pointed crested cranium sunk between the shoulders, ivory side horns with growth rings, one big orange slit
# eye (it glows; the wind-up charges a fireball in front of it), long arms with chitin bracers and orange claws
# reaching the ground, short stocky legs with white toe claws. Countershaded mottled teal skin, scars.
static func alien(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var back := Color("2c7c5c")
	var belly := Color("16362f")
	var mott := Color("0d3d35")
	var pale := Color("b2e8dc")
	var face_c := Color("9ad8bc")
	var chit := Color("1a4a44")
	var chit_lt := Color("6fb4a6")
	var ivory := Color("f2f6ec")
	var ivory_dk := Color("b4ccbe")
	var claw0 := Color("6b2a06")
	var claw1 := Color("e09030")
	var skin := _cs(back, belly, mott, 0.6, 7.0, pale, 0.45)
	# NPC pass 3: the frame's chest and belly are near black (deep shadowed teal) under the pale face plate
	var chest := func(f: float, d: Vector3, p: Vector3) -> Color:
		var c: Color = skin.call(f, d, p)
		return c.lerp(Color("0c201c"), smoothstep(0.25, 0.8, -d.z) * smoothstep(0.32, 0.12, absf(p.x)) * 0.85)
	var skin_hand := _cs(Color("86caae"), Color("b4e2cc"), Color("2a6a52"), 0.4, 9.0, Color("eefff6"), 0.6)
	var plate_f := _cs(chit, chit.lerp(chit_lt, 0.4), Color("082622"), 0.4, 14.0, chit_lt, 0.35)
	var parts := []

	# ---- Base: pelvis
	_blob(k, "skin", Vector3(0, 0.66, 0.06), Vector3(0.3, 0.16, 0.23), chest, 8, 14)
	_blob(k, "skin", Vector3(0, 0.56, -0.02), Vector3(0.14, 0.07, 0.12), _flat(Color("1f5446")), 6, 10)

	# ---- Body (torso, hump, shoulders, scutes)
	var bpiv := Vector3(0, 0.7, 0.05)
	var bk := B.part_kit(bpiv, k)
	_loft(bk, "skin", [[Vector3(0, 0.6, 0.06), 0.26, 0.2], [Vector3(0, 0.78, 0.03), 0.34, 0.25], [Vector3(0, 0.95, 0.05), 0.44, 0.3],
		[Vector3(0, 1.08, 0.1), 0.42, 0.29], [Vector3(0, 1.18, 0.16), 0.3, 0.22], [Vector3(0, 1.24, 0.2), 0.12, 0.1]],
		chest, 14, 2, true, true, Vector3.BACK, 0.02, 6.0)
	_blob(bk, "skin", Vector3(0, 1.13, 0.22), Vector3(0.34, 0.2, 0.22), skin, 8, 14)
	for sx: float in [-1.0, 1.0]:
		_blob(bk, "skin", Vector3(sx * 0.42, 1.05, 0.05), Vector3(0.2, 0.18, 0.2), skin, 8, 12)
		_blob(bk, "skin", Vector3(sx * 0.17, 0.96, -0.2), Vector3(0.19, 0.13, 0.1), chest, 7, 12)
		for i in 3:
			_blob(bk, "skin", Vector3(sx * 0.085, 0.86 - 0.085 * i, -0.215 + 0.01 * i), Vector3(0.075, 0.04, 0.04),
				_cs(Color("1e4a40"), Color("143a32"), mott, 0.3, 12.0), 5, 8)
		# pauldron plates with two short spikes each
		_blob(bk, "chitin", Vector3(sx * 0.45, 1.17, 0.06), Vector3(0.17, 0.07, 0.17), plate_f, 6, 12, Callable(),
			Basis(Vector3.BACK, sx * 0.35))
		for j in 2:
			var sb := Vector3(sx * (0.4 + 0.1 * j), 1.22 - 0.03 * j, 0.06 + 0.05 * j)
			_spike(bk, "chitin", sb, sb + Vector3(sx * 0.07, 0.1, 0.04), 0.03, chit, ivory_dk, 5)
		# side scars
		for i in 3:
			var sc := Vector3(sx * (0.36 + 0.02 * i), 0.92 - 0.06 * i, -0.15 + 0.02 * i)
			_loft(bk, "skin", [[sc, 0.008], [sc + Vector3(sx * 0.04, -0.03, -0.02), 0.01], [sc + Vector3(sx * 0.07, -0.07, -0.03), 0.006]],
				_flat(Color("b7e0d6")), 4, 1)
	var spine := [Vector3(0, 1.3, 0.34), Vector3(0, 1.21, 0.42), Vector3(0, 1.1, 0.44), Vector3(0, 0.98, 0.38), Vector3(0, 0.87, 0.33), Vector3(0, 0.76, 0.28)]
	for i in spine.size():
		var sp: Vector3 = spine[i]
		_blob(bk, "chitin", sp, Vector3(0.11 - 0.012 * i, 0.06, 0.035), plate_f, 5, 10, Callable(), Basis(Vector3.RIGHT, -0.6 + 0.12 * i))
		_spike(bk, "chitin", sp + Vector3(0, 0.01, 0.02), sp + Vector3(0, 0.07 - 0.008 * i, 0.1 - 0.008 * i), 0.025, chit, ivory_dk, 5)
	_part(parts, "Body", bk, bpiv)

	# ---- Head (crested cranium, horns, the eye, muzzle)
	var hpiv := Vector3(0, 1.12, -0.06)
	var hk := B.part_kit(hpiv, k)
	var headf := func(f: float, d: Vector3, p: Vector3) -> Color:
		var c: Color = skin.call(f, d, p)
		return c.lerp(face_c, smoothstep(0.3, 0.85, -d.z) * smoothstep(1.36, 1.2, p.y) * 0.75)
	_loft(hk, "skin", [[Vector3(0, 0.98, -0.1), 0.18, 0.16], [Vector3(0, 1.1, -0.13), 0.25, 0.2], [Vector3(0, 1.24, -0.1), 0.27, 0.2],
		[Vector3(0, 1.36, -0.06), 0.2, 0.16], [Vector3(0, 1.47, -0.02), 0.11, 0.1], [Vector3(0, 1.56, 0.0), 0.025, 0.025]],
		headf, 16, 2, true, true, Vector3.BACK, 0.012, 9.0)
	# sagittal crest
	_loft(hk, "chitin", [[Vector3(0, 1.27, -0.27), 0.012, 0.02], [Vector3(0, 1.41, -0.17), 0.02, 0.05], [Vector3(0, 1.55, -0.04), 0.02, 0.05],
		[Vector3(0, 1.52, 0.08), 0.02, 0.04], [Vector3(0, 1.4, 0.16), 0.012, 0.02]], plate_f, 6, 2, true, true, Vector3.BACK)
	for i in 3:
		var cp := Vector3(0, 1.45 + 0.05 * i, -0.13 + 0.06 * i)
		_spike(hk, "chitin", cp, cp + Vector3(0, 0.06, -0.03), 0.018, chit, ivory_dk, 4)
	# brow ridge over the eye
	_loft(hk, "chitin", [[Vector3(-0.17, 1.19, -0.25), 0.02], [Vector3(-0.08, 1.235, -0.31), 0.035, 0.03], [Vector3(0, 1.245, -0.325), 0.04, 0.032],
		[Vector3(0.08, 1.235, -0.31), 0.035, 0.03], [Vector3(0.17, 1.19, -0.25), 0.02]], plate_f, 8, 2)
	# the eye: socket rim (lids), eyeball, dark iris and slit pupil (the glowing iris is the Glow part)
	var eye_c := Vector3(0, 1.14, -0.3)
	_torus(hk, "skin", eye_c + Vector3(0, 0, -0.035), Vector3.BACK, 0.088, 0.026, Color("2e7569"), 20, 6)
	_blob(hk, "plastic", eye_c, Vector3(0.088, 0.088, 0.088), _flat(Color("e6d6a6")), 10, 16)
	_blob(hk, "plastic", eye_c + Vector3(0, 0, -0.075), Vector3(0.062, 0.062, 0.018), _flat(Color("5a1e04")), 6, 14)
	_blob(hk, "plastic", eye_c + Vector3(0, 0, -0.097), Vector3(0.011, 0.045, 0.006), _flat(Color("080303")), 5, 8)
	# muzzle, mouth line, fangs, nostrils, gill slits
	_blob(hk, "skin", Vector3(0, 1.02, -0.24), Vector3(0.16, 0.08, 0.11), headf, 7, 12)
	_loft(hk, "skin", [[Vector3(-0.12, 1.0, -0.29), 0.008], [Vector3(-0.06, 0.99, -0.335), 0.012], [Vector3(0, 0.988, -0.35), 0.012],
		[Vector3(0.06, 0.99, -0.335), 0.012], [Vector3(0.12, 1.0, -0.29), 0.008]], _flat(Color("06140f")), 6, 1)
	for sx: float in [-1.0, 1.0]:
		_spike(hk, "chitin", Vector3(sx * 0.045, 1.0, -0.345), Vector3(sx * 0.05, 0.945, -0.355), 0.014, ivory, Color("fffaf0"), 5)
		_spike(hk, "chitin", Vector3(sx * 0.1, 0.985, -0.315), Vector3(sx * 0.125, 1.05, -0.335), 0.016, ivory_dk, ivory, 5)
		_blob(hk, "skin", Vector3(sx * 0.03, 1.07, -0.343), Vector3(0.012, 0.008, 0.008), _flat(Color("041210")), 4, 6)
		for i in 3:
			var gs := Vector3(sx * 0.255, 1.08 + 0.04 * i, -0.06 - 0.01 * i)
			_loft(hk, "skin", [[gs + Vector3(0, -0.012, 0.02), 0.006], [gs, 0.009], [gs + Vector3(0, 0.012, -0.02), 0.006]], _flat(Color("06201c")), 4, 1)
	# horns: ivory, ringed, sweeping out and down
	for sx: float in [-1.0, 1.0]:
		var hornf := func(f: float, _d: Vector3, p: Vector3) -> Color:
			var c := ivory_dk.lerp(ivory, smoothstep(0.0, 0.7, f))
			var ring := smoothstep(0.55, 0.9, sin(f * 46.0) * 0.5 + 0.5)
			c = c.darkened(0.18 * ring * (1.0 - f))
			return c.lerp(Color("7a8f86"), _n3(p, 30.0) * 0.25)
		_loft(hk, "chitin", [[Vector3(sx * 0.19, 1.19, -0.15), 0.068], [Vector3(sx * 0.4, 1.225, -0.14), 0.052], [Vector3(sx * 0.6, 1.235, -0.13), 0.04],
			[Vector3(sx * 0.76, 1.215, -0.13), 0.026], [Vector3(sx * 0.86, 1.17, -0.14), 0.006]], hornf, 10, 3, true, false)
	_part(parts, "Head", hk, hpiv, "Body")

	# ---- Glow: the iris (orange ring, red core)
	var gpiv := eye_c + Vector3(0, 0, -0.085)
	var gk := B.part_kit(gpiv, k)
	_blob(gk, "glow", eye_c + Vector3(0, 0, -0.08), Vector3(0.056, 0.056, 0.014), func(_f: float, d: Vector3, _p: Vector3) -> Color:
		return Color("ff2a08").lerp(Color("ffa020"), smoothstep(0.15, 0.75, Vector2(d.x, d.y).length())), 6, 16)
	_part(parts, "Glow", gk, gpiv, "Head")

	# ---- Charge: a fireball forming in front of the eye
	var cpiv := Vector3(0, 1.14, -0.47)
	var ck := B.part_kit(cpiv, k)
	ck.push_tint(Color("ff7a24"))
	ck.sphere("glow", cpiv, Vector3.ONE * 0.1, 8, 12)
	ck.pop_tint()
	ck.push_tint(Color("fff0b0"))
	ck.sphere("glow", cpiv + Vector3(0, 0, -0.02), Vector3.ONE * 0.055, 6, 10)
	ck.pop_tint()
	_part(parts, "Charge", ck, cpiv, "Head")

	# ---- Arms: long, massive forearms with chitin bracers, clawed hands
	for sx: float in [-1.0, 1.0]:
		var apiv := Vector3(sx * 0.46, 1.06, 0.04)
		var ak := B.part_kit(apiv, k)
		_loft(ak, "skin", [[Vector3(sx * 0.46, 1.09, 0.04), 0.16], [Vector3(sx * 0.55, 0.92, 0.0), 0.14, 0.13], [Vector3(sx * 0.6, 0.76, -0.03), 0.11],
			[Vector3(sx * 0.615, 0.64, -0.06), 0.145, 0.13], [Vector3(sx * 0.6, 0.52, -0.09), 0.12, 0.11], [Vector3(sx * 0.58, 0.44, -0.11), 0.09]],
			skin, 12, 2, true, false, Vector3.BACK, 0.015, 8.0)
		_blob(ak, "skin", Vector3(sx * 0.555, 0.9, -0.07), Vector3(0.11, 0.13, 0.1), skin, 7, 12)
		for i in 3:
			_blob(ak, "chitin", Vector3(sx * 0.7, 0.66 - 0.065 * i, -0.06 - 0.012 * i), Vector3(0.05, 0.075, 0.11), _cs(chit_lt, Color("3f7f73"), Color("143c36"), 0.35, 16.0, Color("d6f2ea"), 0.4), 5, 10,
				Callable(), Basis(Vector3.BACK, sx * 0.2))
		_spike(ak, "chitin", Vector3(sx * 0.62, 0.77, 0.06), Vector3(sx * 0.7, 0.8, 0.2), 0.03, chit, ivory_dk, 5)
		# hand
		_blob(ak, "skin", Vector3(sx * 0.575, 0.38, -0.13), Vector3(0.11, 0.095, 0.12), skin_hand, 7, 12)
		for fi in 4:
			var fx := sx * (0.575 + (float(fi) - 1.5) * 0.055)
			var fb := Vector3(fx, 0.33, -0.18 + absf(float(fi) - 1.5) * 0.02)
			var ft := Vector3(fx + sx * (float(fi) - 1.5) * 0.012, 0.215, -0.215)
			_loft(ak, "skin", [[fb, 0.036], [Vector3(fx, 0.28, -0.23), 0.033], [ft, 0.026]], skin_hand, 8, 1, false, true)
			_claw(ak, "chitin", ft + Vector3(0, -0.005, -0.008), Vector3(0, -1, -0.35), 0.085, 0.024, claw0, claw1, Vector3(0, 0, 0.035))
		var tb := Vector3(sx * 0.5, 0.36, -0.19)
		_loft(ak, "skin", [[tb + Vector3(sx * 0.03, 0.02, 0.03), 0.035], [tb, 0.032], [tb + Vector3(-sx * 0.035, -0.06, -0.04), 0.025]], skin_hand, 8, 1, false, true)
		_claw(ak, "chitin", tb + Vector3(-sx * 0.035, -0.065, -0.045), Vector3(-sx * 0.3, -1, -0.5), 0.07, 0.02, claw0, claw1, Vector3(0, 0, 0.02))
		_part(parts, "ArmL" if sx < 0.0 else "ArmR", ak, apiv, "Body")

	# ---- Legs: short and stocky, knee plates, three white toe claws and a heel spur
	for sx: float in [-1.0, 1.0]:
		var lpiv := Vector3(sx * 0.19, 0.64, 0.06)
		var lk := B.part_kit(lpiv, k)
		var legc := _cs(Color("1f5a4a"), Color("0e2622"), mott, 0.5, 9.0, pale, 0.25)
		_loft(lk, "skin", [[Vector3(sx * 0.19, 0.68, 0.06), 0.15], [Vector3(sx * 0.21, 0.46, -0.01), 0.15, 0.14], [Vector3(sx * 0.215, 0.36, -0.04), 0.12],
			[Vector3(sx * 0.2, 0.25, 0.0), 0.1], [Vector3(sx * 0.2, 0.17, 0.03), 0.085]], legc, 12, 2, true, true, Vector3.BACK, 0.012, 9.0)
		_blob(lk, "skin", Vector3(sx * 0.21, 0.32, 0.06), Vector3(0.1, 0.1, 0.08), legc, 6, 10)
		_blob(lk, "chitin", Vector3(sx * 0.215, 0.4, -0.15), Vector3(0.09, 0.08, 0.04), plate_f, 5, 10)
		_blob(lk, "skin", Vector3(sx * 0.2, 0.155, -0.05), Vector3(0.115, 0.055, 0.155), skin, 6, 12)
		for ti in 3:
			var tx := sx * 0.2 + (float(ti) - 1.0) * 0.06
			var tb := Vector3(tx, 0.15, -0.14)
			var tt := Vector3(tx + (float(ti) - 1.0) * 0.015, 0.135, -0.22)
			_loft(lk, "skin", [[tb, 0.036], [tt, 0.029]], skin, 8, 1, false, true)
			_claw(lk, "chitin", tt + Vector3(0, 0.0, -0.01), Vector3(0, -0.45, -1), 0.09, 0.028, ivory_dk, ivory, Vector3(0, -0.02, 0))
		_claw(lk, "chitin", Vector3(sx * 0.2, 0.15, 0.08), Vector3(0, -0.3, 1), 0.05, 0.02, ivory_dk, ivory)
		_part(parts, "LegL" if sx < 0.0 else "LegR", lk, lpiv)
	return _sprite(parts, 0)


# =====================================================================================================
# BONZE (M2_00 Being 41, green robe) / BONZE2 (M1_01, purple): a levitating meditating monk. Bald, age-spotted
# brown head in a high cowl (NPC pass 3), heavy white brows over deep-set eyes (faint glints), hooked nose, drooping
# moustache and a long white beard; cross-legged in a wide, stained and frayed robe with a leather sash and wooden
# prayer beads; hands cupped in the lap (the wind-up grows an orb of light between them). The robe's hem hangs in
# tatters below him (Tent parts: they sway as he floats).
static func bonze(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _bonze(k, rng, {"robe_dk": Color("0a2e28"), "robe": Color("195048"), "robe_lt": Color("357a6b"), "robe_hi": Color("5fa597"),
		"stain": Color("2a2a1c"), "beard_sh": Color("b4c4c0"), "orb": Color("a6eaff")})


static func bonze2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _bonze(k, rng, {"robe_dk": Color("2c1430"), "robe": Color("4a2a52"), "robe_lt": Color("6a4a7c"), "robe_hi": Color("8d6ca6"),
		"stain": Color("2a2220"), "beard_sh": Color("c2bacb"), "orb": Color("e2c2ff")})


static func _bonze(k: MeshKit, rng: RandomNumberGenerator, pal: Dictionary) -> Dictionary:
	var robe_dk: Color = pal.robe_dk
	var robe_c: Color = pal.robe
	var robe_lt: Color = pal.robe_lt
	var robe_hi: Color = pal.robe_hi
	var stain: Color = pal.stain
	var skin_lt := Color("b06a34")
	var skin_dk := Color("6e3416")
	var spot := Color("4e2410")
	var beard := Color("efeeea")
	var beard_sh: Color = pal.beard_sh
	var robe := func(_f: float, d: Vector3, p: Vector3) -> Color:
		var c := robe_dk.lerp(robe_lt, smoothstep(-0.6, 0.7, d.y))
		c = c.lerp(robe_c, 0.35)
		var fold := _n3(p, 7.0)
		c = c.lerp(robe_dk, smoothstep(0.55, 0.8, fold) * 0.5)
		c = c.lerp(robe_hi, smoothstep(0.62, 0.9, _n3(p + Vector3(3, 1, 2), 5.0)) * 0.4 * maxf(d.y, 0.0))
		c = c.lerp(stain, clampf(_n3(p, 3.0) * 2.0 - 0.9, 0.0, 1.0) * 0.4 + smoothstep(0.5, 0.15, p.y) * 0.3)
		return c
	var skin := _cs(skin_lt, skin_dk, spot, 0.5, 18.0, Color("d08a50"), 0.3)
	var beard_f := func(_f: float, d: Vector3, p: Vector3) -> Color:
		var strand := 0.5 + 0.5 * sin(p.x * 160.0 + _n3(p, 20.0) * 6.0)
		return beard_sh.lerp(beard, smoothstep(-0.7, 0.4, d.y) * 0.55 + 0.45 * strand)
	var parts := []

	# ---- Base: crossed legs under the robe (the lap spans 0.42 .. 0.78 m), bare soles, drapery folds
	_loft(k, "cloth", [[Vector3(0, 0.4, 0.0), 0.46, 0.36], [Vector3(0, 0.48, -0.02), 0.5, 0.4], [Vector3(0, 0.58, -0.02), 0.42, 0.34],
		[Vector3(0, 0.66, 0.0), 0.3, 0.26], [Vector3(0, 0.71, 0.02), 0.2, 0.2]], robe, 20, 2, true, true, Vector3.BACK, 0.03, 5.0)
	for sx: float in [-1.0, 1.0]:
		_loft(k, "cloth", [[Vector3(sx * 0.1, 0.64, 0.02), 0.17, 0.15], [Vector3(sx * 0.32, 0.57, -0.06), 0.17, 0.15], [Vector3(sx * 0.52, 0.48, -0.15), 0.18, 0.15]],
			robe, 12, 2, true, true, Vector3.UP, 0.02, 6.0)
		_blob(k, "cloth", Vector3(sx * 0.53, 0.48, -0.16), Vector3(0.2, 0.16, 0.19), robe, 8, 12, func(d: Vector3) -> float:
			return 0.07 * (_n3(d * 2.0 + Vector3(sx, 0, 0), 2.0) - 0.5))
		_loft(k, "cloth", [[Vector3(sx * 0.5, 0.5, -0.24), 0.14, 0.13], [Vector3(sx * 0.2, 0.58, -0.37), 0.13, 0.12], [Vector3(-sx * 0.12, 0.61 + sx * 0.012, -0.41), 0.11]],
			robe, 12, 2, true, true, Vector3.UP, 0.015, 8.0)
		var fc := Vector3(-sx * 0.17, 0.64 + sx * 0.012, -0.44)
		_blob(k, "skin", fc, Vector3(0.05, 0.035, 0.085), skin, 6, 10, Callable(), Basis(Vector3.UP, sx * 0.5))
		for t in 4:
			_blob(k, "skin", fc + Vector3(-sx * (0.02 + 0.012 * t), 0.0, -0.06 + 0.012 * t), Vector3(0.012, 0.012, 0.014), skin, 4, 6)
	for i in 7:
		var a := lerpf(-2.6, -0.5, float(i) / 6.0) + rng.randf_range(-0.08, 0.08)
		var p0 := Vector3(cos(a) * 0.16, 0.7, sin(a) * 0.12 - 0.02)
		var p1 := Vector3(cos(a) * 0.4, 0.67, sin(a) * 0.32 - 0.04)
		var p2 := Vector3(cos(a) * 0.5, 0.56, sin(a) * 0.4 - 0.04)
		_loft(k, "cloth", [[p0, 0.006], [p0.lerp(p1, 0.5) + Vector3(0, 0.014, 0), 0.016, 0.012], [p1, 0.014, 0.01], [p2, 0.005]],
			func(f: float, d: Vector3, p: Vector3) -> Color: return (robe.call(f, d, p) as Color).lightened(0.08), 5, 1)

	# ---- Tent0..3: the hem hanging in overlapping, frayed tatters below the lap (they sway as he floats)
	for g in 4:
		var a0 := -PI + float(g) * TAU / 4.0 + PI / 4.0
		var strips := []
		var piv := Vector3.ZERO
		for s in 7:
			var a := a0 + (float(s) - 3.0) * (TAU / 4.0 / 7.0) + rng.randf_range(-0.05, 0.05)
			var rad := Vector3(cos(a), 0, sin(a))
			var root := Vector3(cos(a) * 0.6, 0.48, sin(a) * 0.42 - 0.08)
			var front := sin(a) < 0.0
			var L := rng.randf_range(0.14, 0.34) * (1.15 if front else 0.95)
			strips.append([root, rad, L])
			piv += root
		piv /= float(strips.size())
		var tk := B.part_kit(piv, k)
		for st: Array in strips:
			var root: Vector3 = st[0]
			var rad: Vector3 = st[1]
			var L: float = st[2]
			var w := rng.randf_range(0.06, 0.085)
			var secs := []
			for q in 5:
				var f := float(q) / 4.0
				var jag := Vector3(rng.randf_range(-0.01, 0.01), 0, rng.randf_range(-0.01, 0.01))
				secs.append([root + rad * (0.01 + 0.05 * f) + Vector3(0, -L * f, 0) + jag * f, w * (1.0 - 0.55 * f * f), 0.009])
			_loft(tk, "cloth", secs, func(f: float, d: Vector3, p: Vector3) -> Color:
				return (robe.call(f, d, p) as Color).lerp(robe_dk, 0.1 + 0.25 * f).lerp(stain, 0.2 * f), 6, 1, true, true, rad)
			var tip: Vector3 = (secs[4] as Array)[0]
			for t in 3:
				var tb := tip + Vector3(rng.randf_range(-w, w) * 0.35, 0.012, 0)
				_spike(tk, "cloth", tb, tb + Vector3(rng.randf_range(-0.02, 0.02), -rng.randf_range(0.03, 0.07), rng.randf_range(-0.01, 0.01)),
					0.005, robe_c, stain, 3)
		_part(parts, "Tent%d" % g, tk, piv)

	# ---- Body: torso robe with sloping shoulders and a cowl, lapels, sash, prayer beads, sleeves, cupped hands
	var bpiv := Vector3(0, 0.7, 0.0)
	var bk := B.part_kit(bpiv, k)
	_loft(bk, "cloth", [[Vector3(0, 0.66, 0.02), 0.3, 0.24], [Vector3(0, 0.8, 0.02), 0.29, 0.22], [Vector3(0, 0.9, 0.03), 0.3, 0.2],
		[Vector3(0, 0.95, 0.05), 0.25, 0.18], [Vector3(0, 0.99, 0.05), 0.14, 0.12], [Vector3(0, 1.0, 0.05), 0.07, 0.07]],
		robe, 16, 2, true, true, Vector3.BACK, 0.02, 6.0)
	for sx: float in [-1.0, 1.0]:
		_blob(bk, "cloth", Vector3(sx * 0.21, 0.925, 0.04), Vector3(0.14, 0.065, 0.15), robe, 6, 12, Callable(), Basis(Vector3.BACK, -sx * 0.3))
	_torus(bk, "cloth", Vector3(0, 0.975, 0.02), Vector3(0, 1, 0.25), 0.115, 0.035, robe_c.lerp(robe_hi, 0.4), 20, 6)
	for sx: float in [-1.0, 1.0]:
		var zo := 0.0 if sx > 0.0 else 0.006
		_loft(bk, "cloth", [[Vector3(sx * 0.1, 0.97, -0.1), 0.045, 0.012], [Vector3(-sx * 0.02, 0.86, -0.215 - zo), 0.05, 0.014],
			[Vector3(-sx * 0.15, 0.72, -0.235 - zo), 0.05, 0.014]], func(f: float, d: Vector3, p: Vector3) -> Color:
				return (robe.call(f, d, p) as Color).lerp(robe_hi, 0.35), 6, 2, true, true, Vector3.FORWARD)
	# leather sash, right shoulder to left hip, with a buckle
	_loft(bk, "organic", [[Vector3(-0.19, 0.95, -0.06), 0.028, 0.008], [Vector3(-0.1, 0.9, -0.2), 0.03, 0.008], [Vector3(0.02, 0.8, -0.235), 0.03, 0.008],
		[Vector3(0.14, 0.7, -0.25), 0.03, 0.008], [Vector3(0.27, 0.66, -0.18), 0.028, 0.008]], _cs(Color("5a2a10"), Color("3a1a08"), Color("1e0e04"), 0.4, 20.0), 6, 2, true, true, Vector3.FORWARD)
	bk.push_tint(Color("8a7a50"))
	bk.box("organic", Vector3(0.07, 0.765, -0.247), Vector3(0.05, 0.04, 0.012), 0.004)
	bk.pop_tint()
	# prayer beads: a U from the collar to the chest, with a pendant
	for i in 17:
		var f := float(i) / 16.0
		var bp := Vector3(lerpf(-0.12, 0.12, f), 0.97 - 0.15 * sin(f * PI), -0.12 - 0.11 * sin(f * PI))
		_blob(bk, "organic", bp, Vector3.ONE * 0.016, _cs(Color("7a4422"), Color("4a2410"), Color("2a1408"), 0.3, 30.0), 4, 6)
	_blob(bk, "organic", Vector3(0, 0.79, -0.24), Vector3(0.028, 0.034, 0.014), _cs(Color("9a7a3a"), Color("5a4220"), Color("2a1a08"), 0.3, 30.0), 5, 8)
	# sleeves (bell-shaped) to the cupped hands
	for sx: float in [-1.0, 1.0]:
		_loft(bk, "cloth", [[Vector3(sx * 0.26, 0.92, 0.04), 0.1], [Vector3(sx * 0.32, 0.8, 0.0), 0.1], [Vector3(sx * 0.33, 0.71, -0.08), 0.105],
			[Vector3(sx * 0.22, 0.73, -0.26), 0.12, 0.11], [Vector3(sx * 0.12, 0.74, -0.35), 0.13, 0.11]], robe, 12, 2, true, true, Vector3.BACK, 0.02, 7.0)
		_torus(bk, "cloth", Vector3(sx * 0.115, 0.74, -0.355), Vector3(-sx * 0.6, 0, -0.8), 0.12, 0.016, robe_hi.lerp(stain, 0.3), 16, 5)
		var hc := Vector3(sx * 0.05, 0.725, -0.43)
		_blob(bk, "skin", hc, Vector3(0.06, 0.03, 0.075), skin, 6, 10)
		for fi in 4:
			var fb := Vector3(sx * 0.03, 0.725, -0.47 + float(fi) * 0.025)
			_loft(bk, "skin", [[fb + Vector3(sx * 0.04, 0, 0), 0.014], [fb + Vector3(0, 0.025, -0.015), 0.012], [fb + Vector3(-sx * 0.01, 0.045, -0.005), 0.01]],
				skin, 6, 1, false, true)
		_loft(bk, "skin", [[hc + Vector3(sx * 0.03, 0.01, 0.03), 0.016], [hc + Vector3(0, 0.05, 0.0), 0.014], [hc + Vector3(-sx * 0.035, 0.07, -0.01), 0.011]], skin, 6, 1, false, true)
	# NPC pass 3: the mantle over the shoulders: the frame's pyramid from the hood down to the knees (open in front)
	_lathe(bk, "cloth", Vector3(0, 0, 0.02), [Vector2(0.6, 0.6), Vector2(0.52, 0.68), Vector2(0.4, 0.8), Vector2(0.28, 0.92),
		Vector2(0.2, 1.0), Vector2(0.15, 1.04)], robe, 24, -PI * 0.5 + 0.75, PI * 1.5 - 0.75)
	_part(parts, "Body", bk, bpiv)

	# ---- Head
	var hpiv := Vector3(0, 1.0, -0.03)
	var hk := B.part_kit(hpiv, k)
	_loft(hk, "skin", [[Vector3(0, 0.95, -0.01), 0.075], [Vector3(0, 1.08, -0.04), 0.072]], skin, 10, 1, false, false)
	_blob(hk, "skin", Vector3(0, 1.19, -0.04), Vector3(0.135, 0.165, 0.15), skin, 12, 18, func(d: Vector3) -> float:
		return -0.12 * smoothstep(0.2, -0.6, d.y) * smoothstep(-0.2, -0.8, d.z))
	_blob(hk, "skin", Vector3(0, 1.215, -0.155), Vector3(0.115, 0.032, 0.045), skin, 6, 12)
	for sx: float in [-1.0, 1.0]:
		# deep-set eye sockets (the glints are the Glow part), cheeks, ears, brows
		_blob(hk, "skin", Vector3(sx * 0.05, 1.18, -0.162), Vector3(0.032, 0.019, 0.012), _flat(Color("1c0a04")), 5, 10)
		_blob(hk, "skin", Vector3(sx * 0.07, 1.13, -0.135), Vector3(0.06, 0.045, 0.05), skin, 6, 10)
		_loft(hk, "cloth", [[Vector3(sx * 0.015, 1.228, -0.185), 0.014], [Vector3(sx * 0.07, 1.24, -0.17), 0.022, 0.016], [Vector3(sx * 0.13, 1.262, -0.135), 0.008]],
			beard_f, 6, 2)
		for t in 5:
			var eb := Vector3(sx * (0.04 + 0.02 * t), 1.24 + 0.004 * t, -0.17 + 0.008 * t)
			_spike(hk, "cloth", eb, eb + Vector3(sx * 0.04, 0.02 + 0.006 * t, 0.01), 0.008, beard, beard_sh, 3)
		_loft(hk, "cloth", [[Vector3(sx * 0.01, 1.105, -0.2), 0.016], [Vector3(sx * 0.055, 1.09, -0.19), 0.022], [Vector3(sx * 0.09, 1.04, -0.165), 0.015],
			[Vector3(sx * 0.1, 0.97, -0.15), 0.004]], beard_f, 6, 2, true, false)
		_blob(hk, "cloth", Vector3(sx * 0.095, 1.06, -0.09), Vector3(0.05, 0.075, 0.065), beard_f, 6, 10, func(d: Vector3) -> float:
			return 0.12 * (_n3(d * 3.0, 2.0) - 0.5))
	_loft(hk, "skin", [[Vector3(0, 1.2, -0.17), 0.018, 0.02], [Vector3(0, 1.15, -0.205), 0.025, 0.028], [Vector3(0, 1.12, -0.2), 0.028, 0.022]], skin, 8, 2)
	_blob(hk, "skin", Vector3(0, 1.075, -0.18), Vector3(0.03, 0.02, 0.014), _flat(Color("160604")), 5, 8)
	_loft(hk, "cloth", [[Vector3(0, 1.09, -0.14), 0.1, 0.06], [Vector3(0, 1.0, -0.17), 0.12, 0.07], [Vector3(0, 0.91, -0.2), 0.1, 0.06],
		[Vector3(0, 0.83, -0.23), 0.06, 0.04], [Vector3(0, 0.77, -0.25), 0.012]], beard_f, 14, 2, true, false, Vector3.BACK, 0.02, 14.0)
	for i in 32:
		var bp := Vector3(rng.randf_range(-0.09, 0.09), rng.randf_range(0.84, 1.05), 0.0)
		bp.z = -0.17 - 0.06 * smoothstep(1.05, 0.8, bp.y) - 0.03 * (1.0 - absf(bp.x) / 0.1)
		var L := rng.randf_range(0.05, 0.11)
		_spike(hk, "cloth", bp, bp + Vector3(bp.x * 0.3, -L, -0.015), 0.01, beard, beard_sh, 3, Vector3(0, 0, -0.006))
	# NPC pass 3: the frame's high cowl: a stand-up collar of the robe round the back and sides of the head up to the
	# ears (the bald crown stays free), a pale rim along its edge (the frame's white highlights beside the face),
	# worn and stained, a few loose threads at its hem
	var hood_f := func(f: float, d: Vector3, p: Vector3) -> Color:
		return (robe.call(f, d, p) as Color).lerp(robe_hi, smoothstep(0.2, 0.9, d.y) * 0.3)
	var ca0 := -PI * 0.5 + 0.9
	var ca1 := PI * 1.5 - 0.9
	_lathe(hk, "cloth", Vector3(0, 0, -0.02), [Vector2(0.17, 0.93), Vector2(0.21, 0.98), Vector2(0.235, 1.06), Vector2(0.245, 1.15), Vector2(0.24, 1.21)], hood_f, 20, ca0, ca1)
	var rim := []
	for i in 21:
		var a := lerpf(ca0, ca1, float(i) / 20.0)
		var y := 1.21 - 0.08 * pow(absf(float(i) / 10.0 - 1.0), 3.0)
		rim.append([Vector3(cos(a) * 0.245, y, sin(a) * 0.245 - 0.02), 0.022, 0.018])
	_loft(hk, "cloth", rim, func(_f: float, _d: Vector3, p: Vector3) -> Color:
		return robe_hi.lerp(Color("e8efe8"), 0.5).lerp(stain, _n3(p, 9.0) * 0.3), 6, 1, true, true, Vector3.UP)
	for sx: float in [-1.0, 1.0]:
		var e0 := Vector3(cos(ca0) * 0.245 * sx * signf(cos(ca0)), 0.0, sin(ca0) * 0.245 - 0.02)
		_loft(hk, "cloth", [[e0 + Vector3(0, 0.95, 0), 0.02, 0.016], [e0 + Vector3(0.0, 1.05, -0.01), 0.022, 0.018], [e0 + Vector3(0, 1.14, 0), 0.022, 0.018]],
			func(_f: float, _d: Vector3, p: Vector3) -> Color: return robe_hi.lerp(Color("e8efe8"), 0.5).lerp(stain, _n3(p, 9.0) * 0.3), 6, 1)
	for i in 6:
		var a := rng.randf_range(ca0 + 0.1, ca1 - 0.1)
		var tp := Vector3(cos(a) * 0.2, 0.95, sin(a) * 0.2 - 0.02)
		_spike(hk, "cloth", tp, tp + Vector3(0, -rng.randf_range(0.03, 0.06), 0), 0.006, robe_c, stain, 3)
	_part(parts, "Head", hk, hpiv, "Body")

	# ---- Glow: faint glints in the deep-set eyes
	var gpiv := Vector3(0, 1.18, -0.172)
	var gk := B.part_kit(gpiv, k)
	gk.push_tint(Color("ffd890"))
	for sx: float in [-1.0, 1.0]:
		gk.sphere("glow_soft", Vector3(sx * 0.05, 1.18, -0.172), Vector3(0.011, 0.008, 0.004), 4, 8)
	gk.pop_tint()
	_part(parts, "Glow", gk, gpiv, "Head")

	# ---- Charge: an orb of light between the cupped hands
	var cpiv := Vector3(0, 0.82, -0.44)
	var ck := B.part_kit(cpiv, k)
	ck.push_tint(pal.orb)
	ck.sphere("glow", cpiv, Vector3.ONE * 0.075, 8, 12)
	ck.pop_tint()
	ck.push_tint(Color(1, 1, 1))
	ck.sphere("glow", cpiv, Vector3.ONE * 0.04, 6, 10)
	ck.pop_tint()
	_part(parts, "Charge", ck, cpiv, "Body")
	return _sprite(parts, 1)


# =====================================================================================================
# BOSSU (M2_00 Being 36, teal platform) / BOSSU2 (M4_00, beige): an orange hunchbacked alien riding a small hover
# disc. Lumpy, rock-plated orange hide, a jagged crown of shards over a big head with two bulging red eyes and
# hanging mandible feelers, a dark ragged cloak over the legs, one long arm hanging to the deck and one gripping
# the control stick. The disc: a scuffed, rusty saucer (panel seams, rivets, a low rail, a front console with a
# red light bar, red / green side lights, green rim lights), a brown underside dome with thruster nozzles, a
# turning hover ring with glowing slots (Spin) and a glowing emitter lens, a small gun under the front rim (the
# wind-up charges its muzzle).
static func bossu(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _bossu(k, rng, {"rim": Color("a8eedc"), "rim_dk": Color("3f8f7e"), "band": Color("123c36"), "cloak": Color("0f2c27"), "cloak_lt": Color("24524a"), "lens": Color("9fffe0")})


static func bossu2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _bossu(k, rng, {"rim": Color("f0d49a"), "rim_dk": Color("a8803c"), "band": Color("3a2410"), "cloak": Color("2a1608"), "cloak_lt": Color("4a2c14"), "lens": Color("ffd890")})


static func _bossu(k: MeshKit, rng: RandomNumberGenerator, pal: Dictionary) -> Dictionary:
	var rim: Color = pal.rim
	var rim_dk: Color = pal.rim_dk
	var under := Color("6a2a10")
	var under_lt := Color("a0521c")
	var rustc := Color("6a3010")
	var cloak: Color = pal.cloak
	var cloak_lt: Color = pal.cloak_lt
	var hide := Color("e09422")
	var hide_dk := Color("8a3e0a")
	var hide_hi := Color("f6c878")
	var plate := Color("c87a18")
	var steel_c := Color("6a6e70")
	var skin := func(_f: float, d: Vector3, p: Vector3) -> Color:
		var c := hide_dk.lerp(hide, smoothstep(-0.7, 0.4, d.y))
		var n := _n3(p, 11.0)
		c = c.lerp(hide_dk.darkened(0.3), smoothstep(0.62, 0.85, n) * 0.6)
		c = c.lerp(hide_hi, smoothstep(0.86, 0.97, _hash3(p.x * 51.0, p.y * 43.0, p.z * 29.0)) * 0.5 * maxf(d.y + 0.3, 0.0))
		return c
	var plate_f := _cs(plate, hide_dk, Color("5a2406"), 0.4, 14.0, hide_hi, 0.5)
	var lumpy := func(d: Vector3) -> float:
		return 0.14 * (_n3(d * 1.7 + Vector3(3, 0, 1), 2.2) - 0.5)
	var parts := []

	# ---- Hover: the disc
	var hpiv := Vector3(0, 0.3, 0)
	var hv := B.part_kit(hpiv, k)
	var underf := func(_f: float, d: Vector3, p: Vector3) -> Color:
		var c := under.lerp(under_lt, smoothstep(-0.9, 0.2, d.y) * 0.5 + 0.5 * _n3(p, 6.0))
		var streak := smoothstep(0.7, 0.95, _n3(Vector3(atan2(p.z, p.x) * 3.0, p.y * 0.3, 0), 3.0))
		return c.lerp(rustc.darkened(0.4), streak * 0.6)
	_lathe(hv, "grimy", Vector3.ZERO, [Vector2(0.0, 0.035), Vector2(0.12, 0.045), Vector2(0.24, 0.08), Vector2(0.33, 0.14),
		Vector2(0.38, 0.2), Vector2(0.4, 0.26), Vector2(0.405, 0.275)], underf, 28)
	var rimf := func(_f: float, d: Vector3, p: Vector3) -> Color:
		var c := rim_dk.lerp(rim, smoothstep(-0.8, 0.6, d.y))
		c = c.lerp(rustc, clampf(_n3(p, 9.0) * 2.4 - 1.5, 0.0, 1.0) * 0.5)
		return c.lerp(Color("2a2420"), smoothstep(0.0, -0.9, d.y) * 0.2)
	# NPC pass 3: the frame's livery: a pale teal (BOSSU) / cream (BOSSU2) rim in paint, a dark band round its
	# edge carrying the green lights
	_lathe(hv, "plastic", Vector3.ZERO, [Vector2(0.4, 0.27), Vector2(0.55, 0.33), Vector2(0.65, 0.38), Vector2(0.678, 0.405)], rimf, 36)
	_lathe(hv, "plastic", Vector3.ZERO, [Vector2(0.678, 0.395), Vector2(0.69, 0.415), Vector2(0.69, 0.445), Vector2(0.678, 0.462)],
		_flat(pal.band), 36)
	_lathe(hv, "plastic", Vector3.ZERO, [Vector2(0.678, 0.452), Vector2(0.6, 0.472), Vector2(0.5, 0.49), Vector2(0.48, 0.492)], rimf, 36)
	_lathe(hv, "grimy", Vector3.ZERO, [Vector2(0.48, 0.492), Vector2(0.47, 0.5), Vector2(0.2, 0.502), Vector2(0.0, 0.503)],
		func(_f: float, _d: Vector3, p: Vector3) -> Color:
			return Color("4a4a44").lerp(Color("26241f"), _n3(p, 14.0)), 28)
	# deck plates (anti-slip ribs), panel seams and rivets on the rim
	hv.push_tint(Color("55554e"))
	for i in 7:
		var z := -0.27 + 0.09 * float(i)
		var hw := sqrt(maxf(0.42 * 0.42 - z * z, 0.0)) * 0.9
		hv.box("grimy", Vector3(0, 0.506, z), Vector3(hw * 2.0, 0.008, 0.02), 0.002)
	hv.pop_tint()
	for i in 16:
		var a := TAU * float(i) / 16.0
		var cs := Vector3(cos(a), 0, sin(a))
		hv.push_tint(rim_dk.darkened(0.45))
		hv.beam("hull", cs * 0.52 + Vector3(0, 0.487, 0), cs * 0.66 + Vector3(0, 0.462, 0), 0.006, 0.006)
		hv.pop_tint()
		for rr: float in [0.56, 0.64]:
			var rp := cs * rr + Vector3(0, 0.483 - (rr - 0.56) * 0.24, 0)
			hv.push_tint(steel_c)
			hv.sphere("steel", rp, Vector3(0.008, 0.005, 0.008), 3, 6)
			hv.pop_tint()
	# a dent band of scorch / rust patches on the rim's underside
	for i in 6:
		var a := rng.randf() * TAU
		var cs := Vector3(cos(a), 0, sin(a))
		hv.push_tint(rustc.darkened(rng.randf() * 0.4))
		hv.push(Transform3D(Basis(Vector3.UP, -a), cs * 0.56 + Vector3(0, 0.33, 0)))
		hv.push(Transform3D(Basis(Vector3.BACK, 0.5), Vector3.ZERO))
		hv.box("hull", Vector3.ZERO, Vector3(0.012, 0.004, rng.randf_range(0.06, 0.14)), 0.0)
		hv.pop()
		hv.pop()
		hv.pop_tint()
	# front console (the light bar is in the GlowDisc part) and side light housings
	hv.push_tint(rim_dk.darkened(0.1))
	hv.box("hull", Vector3(0, 0.535, -0.41), Vector3(0.34, 0.07, 0.1), 0.012)
	hv.pop_tint()
	hv.push_tint(Color("2a2826"))
	hv.box("grimy", Vector3(0, 0.555, -0.462), Vector3(0.26, 0.03, 0.01), 0.003)
	hv.pop_tint()
	for sx: float in [-1.0, 1.0]:
		hv.push_tint(steel_c)
		hv.cyl("steel", Vector3(sx * 0.6, 0.455, -0.3), 0.03, 0.026, 0.02, 10)
		hv.pop_tint()
	# control stick at the creature's left (-X): boot, shaft, grip, a short front hand rail
	hv.push_tint(Color("2a2826"))
	hv.cyl("grimy", Vector3(-0.45, 0.5, -0.12), 0.05, 0.03, 0.05, 10)
	hv.pop_tint()
	hv.push_tint(steel_c)
	hv.rod("steel", Vector3(-0.45, 0.53, -0.12), Vector3(-0.47, 0.72, -0.16), 0.013, 8)
	_torus(hv, "steel", Vector3(0, 0.56, 0), Vector3.UP, 0.5, 0.009, steel_c, 12, 5, 0.8, -PI / 2.0 - 0.4)
	for a: float in [-PI / 2.0 - 0.4, -PI / 2.0 + 0.4]:
		hv.rod("steel", Vector3(cos(a) * 0.5, 0.49, sin(a) * 0.5), Vector3(cos(a) * 0.5, 0.565, sin(a) * 0.5), 0.009, 6)
	hv.pop_tint()
	hv.push_tint(Color("1e1c1a"))
	hv.rod("grimy", Vector3(-0.47, 0.72, -0.16), Vector3(-0.475, 0.79, -0.175), 0.02, 8)
	hv.pop_tint()
	# vent grilles in the dome
	for i in 3:
		var a := TAU * float(i) / 3.0 + PI / 2.0
		var np := Vector3(cos(a) * 0.2, 0.06, sin(a) * 0.2)
		hv.push_tint(Color("3a3836"))
		hv.cyl("steel", np + Vector3(0, -0.012, 0), 0.05, 0.045, 0.014, 10)
		hv.pop_tint()
		hv.push_tint(Color("0e0c0a"))
		hv.disc("grimy", np + Vector3(0, -0.013, 0), 0.04, 10, false)
		hv.pop_tint()
	# gun under the front rim
	hv.push_tint(Color("3a3836"))
	_blob(hv, "grimy", Vector3(0, 0.31, -0.46), Vector3(0.07, 0.05, 0.08), _flat(Color("3a3836")), 6, 10)
	hv.rod("steel", Vector3(0, 0.31, -0.5), Vector3(0, 0.31, -0.64), 0.018, 8)
	hv.rod("steel", Vector3(0, 0.31, -0.62), Vector3(0, 0.31, -0.66), 0.026, 8)
	hv.pop_tint()
	_part(parts, "Hover", hv, hpiv)

	# ---- Spin: the hover ring with glowing slots, and the emitter lens
	var sk := B.part_kit(hpiv, k)
	_torus(sk, "steel", Vector3(0, 0.22, 0), Vector3.UP, 0.39, 0.02, Color("4a4a48"), 32, 6)
	for i in 12:
		var a := TAU * float(i) / 12.0
		var cs := Vector3(cos(a), 0, sin(a))
		sk.push_tint(Color("3a3a38"))
		sk.beam("steel", cs * 0.37 + Vector3(0, 0.2, 0), cs * 0.43 + Vector3(0, 0.24, 0), 0.012, 0.04)
		sk.pop_tint()
		sk.push_tint(pal.lens)
		sk.box("glow_soft", cs * 0.392 + Vector3(0, 0.198, 0), Vector3(0.03, 0.008, 0.03), 0.0)
		sk.pop_tint()
	sk.push_tint(pal.lens)
	sk.sphere("glow_soft", Vector3(0, 0.035, 0), Vector3(0.09, 0.02, 0.09), 4, 14)
	sk.pop_tint()
	_part(parts, "Spin", sk, hpiv, "Hover")

	# ---- GlowDisc: light bar, side lights (red +X, green -X), green rim lights
	var gdk := B.part_kit(hpiv, k)
	gdk.push_tint(Color("ff2010"))
	gdk.box("glow_blink", Vector3(0, 0.555, -0.468), Vector3(0.22, 0.016, 0.006), 0.0)
	gdk.sphere("glow_blink", Vector3(0.6, 0.48, -0.3), Vector3.ONE * 0.022, 4, 8)
	gdk.pop_tint()
	gdk.push_tint(Color("30ff40"))
	gdk.sphere("glow_blink", Vector3(-0.6, 0.48, -0.3), Vector3.ONE * 0.022, 4, 8)
	for i in 7:
		var a := -PI / 2.0 + (float(i) - 3.0) * 0.36
		var cs := Vector3(cos(a), 0, sin(a))
		gdk.sphere("glow", cs * 0.692 + Vector3(0, 0.43, 0), Vector3(0.016, 0.012, 0.012), 4, 6)
	gdk.pop_tint()
	_part(parts, "GlowDisc", gdk, hpiv, "Hover")

	# ---- Charge: the gun muzzle
	var cpiv := Vector3(0, 0.31, -0.69)
	var ck := B.part_kit(cpiv, k)
	ck.push_tint(Color("ff5a20"))
	ck.sphere("glow", cpiv, Vector3.ONE * 0.065, 6, 10)
	ck.pop_tint()
	ck.push_tint(Color("fff2c0"))
	ck.sphere("glow", cpiv, Vector3.ONE * 0.035, 5, 8)
	ck.pop_tint()
	_part(parts, "Charge", ck, cpiv, "Hover")

	# ---- Body: bent legs in dark wraps, clawed feet, a ragged dark tunic, the hunched lumpy torso, the hump
	var bpiv := Vector3(0, 0.6, 0.05)
	var bk := B.part_kit(bpiv, k)
	var cloakf := _cs(cloak_lt, cloak, Color("060c0a"), 0.5, 7.0)
	for sx: float in [-1.0, 1.0]:
		_loft(bk, "cloth", [[Vector3(sx * 0.12, 0.9, 0.1), 0.1], [Vector3(sx * 0.17, 0.74, -0.06), 0.085], [Vector3(sx * 0.15, 0.6, 0.02), 0.07],
			[Vector3(sx * 0.14, 0.53, -0.02), 0.06]], cloakf, 10, 2, true, true, Vector3.BACK, 0.012, 12.0)
		var fc := Vector3(sx * 0.14, 0.525, -0.08)
		_blob(bk, "skin", fc, Vector3(0.065, 0.03, 0.09), skin, 5, 10)
		for t in 3:
			var tb := fc + Vector3((float(t) - 1.0) * 0.035, 0.0, -0.07)
			_claw(bk, "chitin", tb, Vector3((float(t) - 1.0) * 0.3, -0.3, -1), 0.05, 0.013, Color("3a1a08"), Color("c0a070"), Vector3(0, -0.012, 0))
	_loft(bk, "cloth", [[Vector3(0, 1.08, 0.06), 0.25, 0.21], [Vector3(0, 0.96, 0.06), 0.26, 0.22], [Vector3(0, 0.84, 0.06), 0.27, 0.23],
		[Vector3(0, 0.78, 0.06), 0.28, 0.24]], cloakf, 16, 2, true, false, Vector3.BACK, 0.025, 6.0)
	for i in 16:
		var a := TAU * float(i) / 16.0 + rng.randf_range(-0.1, 0.1)
		var b0 := Vector3(cos(a) * 0.27, 0.8, sin(a) * 0.23 + 0.06)
		_spike(bk, "cloth", b0, b0 + Vector3(cos(a) * 0.03, -0.07 - rng.randf() * 0.04, sin(a) * 0.025), 0.04, cloak, cloak.darkened(0.3), 3)
	# hunched torso (leaning forward), shoulders and the hump high on the left (-X)
	_loft(bk, "skin", [[Vector3(0, 1.0, 0.1), 0.24, 0.2], [Vector3(0, 1.12, 0.06), 0.28, 0.23], [Vector3(0, 1.24, 0.02), 0.27, 0.22],
		[Vector3(0, 1.32, 0.02), 0.18, 0.16]], skin, 14, 2, true, true, Vector3.BACK, 0.03, 7.0)
	_blob(bk, "cloth", Vector3(0, 1.06, -0.1), Vector3(0.2, 0.12, 0.08), cloakf, 6, 12)
	_blob(bk, "skin", Vector3(-0.27, 1.42, 0.08), Vector3(0.19, 0.2, 0.17), skin, 9, 14, lumpy)
	_blob(bk, "skin", Vector3(0.27, 1.22, 0.02), Vector3(0.14, 0.13, 0.14), skin, 7, 12, lumpy)
	_blob(bk, "skin", Vector3(0, 1.3, 0.16), Vector3(0.26, 0.17, 0.17), skin, 8, 14, lumpy)
	# rock-like hide plates over the hump, back and shoulders
	for i in 18:
		var d := Vector3(rng.randf_range(-1.0, 0.7), rng.randf_range(-0.1, 1.0), rng.randf_range(-0.3, 1.0)).normalized()
		var c0 := Vector3(-0.27, 1.42, 0.08) if i < 9 else Vector3(0, 1.3, 0.16)
		var r0 := Vector3(0.19, 0.2, 0.17) if i < 9 else Vector3(0.26, 0.17, 0.17)
		var pp := c0 + d * r0 * 0.95
		var sz := rng.randf_range(0.045, 0.08)
		_blob(bk, "chitin", pp, Vector3(sz, sz * 0.45, sz * 0.9), plate_f, 4, 7, Callable(),
			Basis(Vector3.UP.cross(d).normalized() if absf(d.y) < 0.95 else Vector3.RIGHT, Vector3.UP.angle_to(d)))
	_part(parts, "Body", bk, bpiv, "Hover")

	# ---- Head: tall pointed, ridged skull (the original's leaf-shaped crown), bulging red eyes, mandible feelers
	var hdpiv := Vector3(0, 1.2, -0.12)
	var hk := B.part_kit(hdpiv, k)
	_loft(hk, "skin", [[Vector3(0, 1.06, -0.2), 0.13, 0.1], [Vector3(0, 1.18, -0.22), 0.22, 0.16], [Vector3(0, 1.32, -0.2), 0.215, 0.155],
		[Vector3(0, 1.46, -0.16), 0.15, 0.12], [Vector3(0, 1.59, -0.12), 0.065, 0.055], [Vector3(0, 1.71, -0.1), 0.008]],
		skin, 14, 2, true, false, Vector3.BACK, 0.025, 8.0)
	# ridges up the skull (crest + veins), plates and knobs on its sides
	_loft(hk, "chitin", [[Vector3(0, 1.36, -0.33), 0.012, 0.015], [Vector3(0, 1.48, -0.265), 0.022, 0.03], [Vector3(0, 1.6, -0.17), 0.018, 0.025],
		[Vector3(0, 1.7, -0.11), 0.006]], plate_f, 6, 2, true, false, Vector3.BACK)
	for sx: float in [-1.0, 1.0]:
		for i in 3:
			var r0 := Vector3(0, 1.38 + 0.09 * i, -0.3 + 0.045 * i)
			var r1 := Vector3(sx * (0.15 - 0.03 * i), 1.42 + 0.1 * i, -0.2 + 0.03 * i)
			_loft(hk, "chitin", [[r0, 0.012], [r0.lerp(r1, 0.5) + Vector3(0, 0.0, -0.035), 0.016], [r1, 0.006]], plate_f, 5, 1, true, false)
		_blob(hk, "chitin", Vector3(sx * 0.2, 1.36, -0.15), Vector3(0.05, 0.07, 0.06), plate_f, 5, 8)
		var ec := Vector3(sx * 0.085, 1.26, -0.33)
		_blob(hk, "skin", ec + Vector3(0, 0.04, 0.02), Vector3(0.075, 0.035, 0.06), skin, 6, 10)
		_blob(hk, "plastic", ec, Vector3(0.066, 0.064, 0.06), _flat(Color("5a0606")), 8, 14)
		_blob(hk, "plastic", ec + Vector3(sx * 0.005, -0.004, -0.062), Vector3(0.012, 0.016, 0.006), _flat(Color("080202")), 4, 8)
	_blob(hk, "skin", Vector3(0, 1.19, -0.37), Vector3(0.016, 0.012, 0.012), _flat(Color("b01810")), 4, 8)
	_blob(hk, "skin", Vector3(0, 1.11, -0.3), Vector3(0.09, 0.02, 0.03), _flat(Color("1a0804")), 5, 10)
	for i in 5:
		var fx := (float(i) - 2.0) * 0.045
		var f0 := Vector3(fx, 1.12, -0.3 + absf(fx) * 0.4)
		var L := 0.15 - absf(fx) * 0.5
		_loft(hk, "skin", [[f0, 0.022], [f0 + Vector3(fx * 0.2, -L * 0.5, -0.02), 0.018], [f0 + Vector3(fx * 0.4, -L, -0.01), 0.005]],
			func(f: float, d: Vector3, p: Vector3) -> Color: return (skin.call(f, d, p) as Color).lerp(hide_dk.darkened(0.3), f * 0.7), 6, 2, true, false)
	_part(parts, "Head", hk, hdpiv, "Body")

	# ---- Glow: the eyes
	var gpiv := Vector3(0, 1.26, -0.37)
	var gk := B.part_kit(gpiv, k)
	for sx: float in [-1.0, 1.0]:
		var ec := Vector3(sx * 0.085, 1.26, -0.33)
		_blob(gk, "glow", ec + Vector3(0, 0, -0.03), Vector3(0.058, 0.056, 0.035), func(_f: float, d: Vector3, _p: Vector3) -> Color:
			return Color("ff1808").lerp(Color("ff8040"), smoothstep(0.2, 0.9, d.y) * 0.5), 6, 12)
	_part(parts, "Glow", gk, gpiv, "Head")

	# ---- Arms: ArmR (+X) hangs to the deck, ArmL (-X, under the hump) grips the stick
	var arms := {
		"ArmR": [Vector3(0.27, 1.22, 0.02), [[Vector3(0.27, 1.24, 0.02), 0.11], [Vector3(0.36, 1.05, -0.02), 0.1], [Vector3(0.41, 0.88, -0.05), 0.085],
			[Vector3(0.43, 0.74, -0.07), 0.095], [Vector3(0.43, 0.63, -0.09), 0.07]], Vector3(0.43, 0.585, -0.11), Vector3(0, -1, -0.3)],
		"ArmL": [Vector3(-0.28, 1.32, 0.06), [[Vector3(-0.28, 1.34, 0.06), 0.11], [Vector3(-0.35, 1.12, 0.0), 0.1], [Vector3(-0.38, 0.96, -0.06), 0.085],
			[Vector3(-0.43, 0.84, -0.12), 0.08], [Vector3(-0.455, 0.79, -0.15), 0.06]], Vector3(-0.47, 0.765, -0.165), Vector3(0.3, -0.6, -0.6)],
	}
	for an: String in arms:
		var spec: Array = arms[an]
		var apiv: Vector3 = spec[0]
		var ak := B.part_kit(apiv, k)
		_loft(ak, "skin", spec[1], skin, 10, 2, true, false, Vector3.BACK, 0.018, 9.0)
		var hc: Vector3 = spec[2]
		var fd: Vector3 = spec[3]
		_blob(ak, "skin", hc, Vector3(0.07, 0.06, 0.07), skin, 6, 10, lumpy)
		var sx := signf(apiv.x)
		for i in 3:
			var pp: Vector3 = (spec[1][1][0] as Vector3).lerp(spec[1][3][0], 0.3 + 0.3 * i) + Vector3(sx * 0.07, 0.02, 0.02)
			_blob(ak, "chitin", pp, Vector3(0.04, 0.05, 0.045), plate_f, 4, 7)
		for t in 3:
			var off := Vector3((float(t) - 1.0) * 0.035, 0, (float(t) - 1.0) * 0.01)
			_claw(ak, "chitin", hc + off + fd.normalized() * 0.05, fd, 0.07, 0.016, Color("3a1a08"), Color("d0b080"), Vector3(0, 0, 0.02))
		_part(parts, an, ak, apiv, "Body")
	# the main kit stays empty: the disc carries everything
	return _sprite(parts, 1)


# =====================================================================================================
# BOUYON (M2_00 creature 3, "Bouyonkub") / BOUYON2 (M4_00, browner): a floating ball of matted, lobed brown fur
# (darker roots, orange tips, ~300 drooping tufts), five hooded eyes on fleshy stalks (Stalk0..4: they sway,
# retract when hit and droop at death; the irises glow), a wide mouth with ivory fangs, a red tongue and a hinged
# lower jaw (Jaw), and thin banded tentacle legs dangling from its sides (Tent0..3). The wind-up glows in its mouth.
static func bouyon(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _bouyon(k, rng, "bouyon", {"tent": Color("0e4a42"), "tent_lt": Color("3a8a7a"), "sclera": Color("b8e2d8"), "iris": Color("4ad8c0")})


static func bouyon2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _bouyon(k, rng, "bouyon2", {"tent": Color("4a2c0a"), "tent_lt": Color("8a6030"), "sclera": Color("e2cfa0"), "iris": Color("ffc060")})


static func _bouyon(k: MeshKit, rng: RandomNumberGenerator, lower: String, pal: Dictionary) -> Dictionary:
	var root_c := Color("6a2808")
	var mid := Color("c06a1e")
	var tip := Color("e8a040")
	var hi := Color("f8c868")
	var flesh := Color("6a2a14")
	var flesh_lt := Color("9a4a26")
	var ivory := Color("e8dcc0")
	var bc := Vector3(0, 0.56, 0.02)
	var br := Vector3(0.34, 0.44, 0.32)
	var disp := func(d: Vector3) -> float:
		var ph := atan2(d.z, d.x)
		var lobes := 0.05 * sin(ph * 9.0 + d.y * 2.0) * (1.0 - absf(d.y))
		var mouth := clampf(1.0 - Vector2(d.x / 0.42, (d.y + 0.12) / 0.2).length(), 0.0, 1.0) * smoothstep(-0.5, -0.8, d.z)
		return lobes + 0.07 * (_n3(d, 2.5) - 0.5) + 0.06 * (1.0 - clampf(absf(d.y + 0.15) * 1.6, 0.0, 1.0)) - 0.16 * smoothstep(0.0, 0.5, mouth) - 0.14 * smoothstep(-0.25, -1.0, d.y)
	var furf := func(_f: float, d: Vector3, p: Vector3) -> Color:
		var ph := atan2(d.z, d.x)
		var ridge := 0.5 + 0.5 * sin(ph * 9.0 + d.y * 2.0)
		var c := root_c.lerp(mid, 0.35 + 0.65 * ridge)
		c = c.lerp(tip, smoothstep(0.55, 0.9, _n3(p, 16.0)) * 0.6)
		return c.lerp(root_c.darkened(0.3), smoothstep(-0.2, -0.95, d.y) * 0.5)
	var fleshf := _cs(flesh_lt, flesh, Color("3a1008"), 0.4, 18.0)
	var parts := []

	# ---- Body: the fur ball, tufts, mouth cavity, upper lip and fangs
	var bpiv := bc
	var bk := B.part_kit(bpiv, k)
	# NPC pass 3: the frame's body is not furry but lobed like a pine cone / walnut: nine vertical lobes split by
	# dark grooves, each covered in rows of overlapping rounded scales (orange tips, dark brown edges), a seam down
	# the middle of the front, worn and scratched
	_blob(bk, "skin", bc, br, furf, 16, 28, disp)
	var lobes := 9
	for li in lobes:
		var ph0 := TAU * float(li) / float(lobes) + 0.17
		for r in 9:
			var dy := lerpf(-0.86, 0.8, float(r) / 8.0)
			var ph := ph0 + (0.5 / float(lobes) * TAU if r % 2 else 0.0) * 0.35
			var cr := sqrt(maxf(0.0, 1.0 - dy * dy))
			var d := Vector3(cos(ph) * cr, dy, sin(ph) * cr)
			if d.z < -0.6 and absf(d.y + 0.12) < 0.26 and absf(d.x) < 0.5:
				continue   # keep the mouth clear
			var nrm := (d / br).normalized()
			var sp: Vector3 = bc + d * br * (1.0 + float(disp.call(d))) + nrm * 0.004
			var sz := 0.075 * (0.55 + 0.45 * cr)
			var bas := Basis.looking_at(-nrm, Vector3.UP if absf(nrm.y) < 0.95 else Vector3.BACK)
			var c0 := mid.lerp(tip, rng.randf() * 0.6).lerp(hi, 0.15 * maxf(d.y, 0.0))
			_blob(bk, "chitin", sp + bas * Vector3(0, -sz * 0.25, 0), Vector3(sz * 0.95, sz * 0.75, 0.022), func(_f: float, dd: Vector3, _p: Vector3) -> Color:
				return c0.lerp(root_c.darkened(0.35), smoothstep(0.1, -0.9, dd.y) * 0.7), 3, 7, Callable(), bas)
	# the dark grooves between the lobes and the seam down the front
	for li in lobes:
		var ph := TAU * (float(li) + 0.5) / float(lobes) + 0.17
		var gpts := []
		for r in 9:
			var dy := lerpf(-0.9, 0.86, float(r) / 8.0)
			var cr := sqrt(maxf(0.0, 1.0 - dy * dy))
			var d := Vector3(cos(ph) * cr, dy, sin(ph) * cr)
			if d.z < -0.6 and absf(d.y + 0.12) < 0.3 and absf(d.x) < 0.5:
				continue
			gpts.append([bc + d * br * (1.0 + float(disp.call(d))) * 1.005, 0.012])
		if gpts.size() > 2:
			_loft(bk, "skin", gpts, _flat(root_c.darkened(0.45)), 4, 1)
	# mouth: dark cavity, upper lip, upper fangs
	_blob(bk, "skin", Vector3(0, 0.495, -0.25), Vector3(0.13, 0.065, 0.06), _flat(Color("1a0404")), 6, 12)
	_loft(bk, "skin", [[Vector3(-0.14, 0.52, -0.25), 0.012], [Vector3(-0.08, 0.535, -0.31), 0.016], [Vector3(0, 0.54, -0.33), 0.017],
		[Vector3(0.08, 0.535, -0.31), 0.016], [Vector3(0.14, 0.52, -0.25), 0.012]], _flat(Color("3a1406")), 8, 2)
	for fx: float in [-0.1, -0.065, -0.025, 0.025, 0.065, 0.1]:
		var z := -0.33 + absf(fx) * 0.55
		var L := 0.075 if absf(fx) > 0.05 and absf(fx) < 0.08 else 0.05
		_spike(bk, "plastic", Vector3(fx, 0.532, z), Vector3(fx * 0.95, 0.532 - L, z - 0.008), 0.016, ivory.darkened(0.1), ivory.lightened(0.3), 5)
	_part(parts, "Body", bk, bpiv)

	# ---- Jaw (a turned extra node: opens downwards): lower lip, lower fangs, tongue
	var jpiv := Vector3(0, 0.49, -0.16)
	var jk := _turned_kit(jpiv, k)
	_loft(jk, "skin", [[Vector3(-0.13, 0.475, -0.25), 0.016], [Vector3(-0.075, 0.455, -0.305), 0.024], [Vector3(0, 0.448, -0.325), 0.026],
		[Vector3(0.075, 0.455, -0.305), 0.024], [Vector3(0.13, 0.475, -0.25), 0.016]], fleshf, 8, 2)
	_blob(jk, "skin", Vector3(0, 0.455, -0.24), Vector3(0.12, 0.03, 0.08), fleshf, 5, 10)
	_blob(jk, "skin", Vector3(0, 0.475, -0.27), Vector3(0.055, 0.022, 0.06), _cs(Color("e0302a"), Color("a01018"), Color("701010"), 0.3, 30.0), 5, 10)
	for fx: float in [-0.085, -0.035, 0.035, 0.085]:
		var z := -0.318 + absf(fx) * 0.5
		_spike(jk, "plastic", Vector3(fx, 0.458, z), Vector3(fx * 1.05, 0.51, z - 0.006), 0.014, ivory.darkened(0.1), ivory.lightened(0.3), 5)
	var extras: Array = [_turned_node(jk, "%s_jaw.res" % lower, "Jaw", jpiv)]

	# ---- Charge: a glow in the mouth
	var cpiv := Vector3(0, 0.5, -0.36)
	var ck := B.part_kit(cpiv, k)
	ck.push_tint(Color("ff6020"))
	ck.sphere("glow", cpiv, Vector3.ONE * 0.07, 6, 10)
	ck.pop_tint()
	ck.push_tint(Color("fff0b0"))
	ck.sphere("glow", cpiv, Vector3.ONE * 0.035, 5, 8)
	ck.pop_tint()
	_part(parts, "Charge", ck, cpiv, "Body")

	# ---- Stalk0..4: hooded eyes on fleshy stalks; Glow0..4: their irises
	var stalks := [
		[Vector3(0, 0.68, -0.24), Vector3(0, 0.72, -0.3), Vector3(0, 0.75, -0.37), 0.085],
		[Vector3(0.22, 0.8, -0.14), Vector3(0.33, 0.86, -0.16), Vector3(0.42, 0.885, -0.18), 0.082],
		[Vector3(-0.22, 0.8, -0.14), Vector3(-0.33, 0.86, -0.16), Vector3(-0.42, 0.885, -0.18), 0.082],
		[Vector3(0.1, 0.93, -0.1), Vector3(0.16, 0.99, -0.15), Vector3(0.19, 1.02, -0.2), 0.072],
		[Vector3(-0.05, 0.96, -0.04), Vector3(-0.12, 1.1, -0.07), Vector3(-0.18, 1.17, -0.13), 0.078],
	]
	for i in stalks.size():
		var s: Array = stalks[i]
		var sb: Vector3 = s[0]
		var sm: Vector3 = s[1]
		var ec: Vector3 = s[2]
		var er: float = s[3]
		var look := ((ec - bc).normalized() * 0.5 + Vector3(0, 0, -1)).normalized()
		var sk := B.part_kit(sb, k)
		_loft(sk, "skin", [[sb - (sm - sb).normalized() * 0.03, 0.034], [sb, 0.032], [sm, 0.025], [ec - look * er * 0.6, 0.03]], fleshf, 8, 2, false, false, Vector3.BACK, 0.004, 30.0)
		# lid cup behind, hooded upper lid in front, eyeball, dark iris and pupil
		_blob(sk, "skin", ec - look * er * 0.3, Vector3.ONE * er * 1.02, fleshf, 7, 12)
		var lid_b := Basis.looking_at(look, Vector3.UP)
		_blob(sk, "skin", ec + lid_b * Vector3(0, er * 0.5, -er * 0.35), Vector3(er * 0.98, er * 0.42, er * 0.72), _cs(Color("b0581c"), flesh, Color("4a1806"), 0.3, 20.0), 6, 12, Callable(), lid_b)
		_blob(sk, "plastic", ec, Vector3.ONE * er * 0.92, _flat(pal.sclera), 8, 14)
		_blob(sk, "plastic", ec + look * er * 0.86, Vector3(er * 0.5, er * 0.5, er * 0.1), _flat(Color("0a2622")), 5, 12, Callable(), lid_b)
		_blob(sk, "plastic", ec + look * er * 0.99, Vector3(er * 0.2, er * 0.2, er * 0.05), _flat(Color("040404")), 4, 10, Callable(), lid_b)
		_part(parts, "Stalk%d" % i, sk, sb)
		var gk := B.part_kit(ec, k)
		_torus(gk, "glow_soft", ec + look * er * 0.93, look, er * 0.32, er * 0.07, pal.iris, 16, 4)
		_part(parts, "Glow%d" % i, gk, ec, "Stalk%d" % i)

	# ---- Tent0..3: thin banded tentacle legs (two per group, plus belly tendrils)
	var tent: Color = pal.tent
	var tent_lt: Color = pal.tent_lt
	var tentf := func(f: float, d: Vector3, p: Vector3) -> Color:
		var c := tent.lerp(tent_lt, smoothstep(-0.5, 0.6, d.y) * 0.6)
		c = c.darkened(0.25 * smoothstep(0.6, 0.9, 0.5 + 0.5 * sin(f * 60.0)))
		return c.lerp(tent_lt.lightened(0.2), f * 0.35)
	for g in 4:
		var sx := 1.0 if g < 2 else -1.0
		var zs: Array = [-0.18, -0.06] if g % 2 == 0 else [0.06, 0.18]
		var roots := []
		var paths := []
		for z: float in zs:
			# NPC pass 3: they hang down the sides from high on the body, thin and wavy (as the frame)
			var r0 := Vector3(sx * 0.32, 0.72 + rng.randf_range(-0.05, 0.05), z)
			var out := rng.randf_range(0.4, 0.47)
			var w := rng.randf_range(0.025, 0.04)
			paths.append([[r0 - Vector3(sx * 0.04, 0, 0), 0.02], [r0 + Vector3(sx * 0.08, 0.02, 0), 0.018],
				[Vector3(sx * out, 0.56, z * 1.2), 0.015], [Vector3(sx * (out - w), 0.42, z * 1.25), 0.013],
				[Vector3(sx * (out + w), 0.28, z * 1.3), 0.011], [Vector3(sx * (out - w), 0.15, z * 1.35), 0.008],
				[Vector3(sx * (out + w * 0.5), 0.05, z * 1.4 - 0.03), 0.005], [Vector3(sx * (out - 0.04), 0.03, z * 1.4 - 0.06), 0.003]])
			roots.append(r0)
		# a belly tendril per group
		var bz: float = zs[0] * 0.6
		var b0 := Vector3(sx * 0.14, 0.2, bz)
		paths.append([[b0 + Vector3(0, 0.03, 0), 0.016], [b0 + Vector3(sx * 0.03, -0.06, 0), 0.013], [b0 + Vector3(sx * 0.02, -0.14, bz * 0.3), 0.008],
			[b0 + Vector3(-sx * 0.02, -0.17, bz * 0.4 - 0.02), 0.003]])
		var piv: Vector3 = ((roots[0] as Vector3) + (roots[1] as Vector3)) * 0.5
		var tk := B.part_kit(piv, k)
		for pth: Array in paths:
			_loft(tk, "organic", pth, tentf, 6, 2, true, false, Vector3.UP)
		_part(parts, "Tent%d" % g, tk, piv)
	return _sprite(parts, 1, extras)


# =====================================================================================================
# BALISE (M4_00 prop 526): a small field beacon. A banded ochre / rust steel drum on a bolted foot plate, a
# valve hand-wheel over a dark port, a hazard label, a red blinking dome lamp in a wire cage, a black square
# mast beside it on a ground bar with a whip antenna (red blinking tip) and a junction box, and an orange cable
# looping out of the drum's base onto the ground.
static func balise(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var parts := []
	var dc := Vector3(0.05, 0.0, 0.0)
	var steel_c := Color("5a5c5c")
	var black := Color("1e1c1a")
	# foot plate and bolts
	k.push_tint(Color("4a4642"))
	k.cyl("steel", dc, 0.125, 0.12, 0.016, 16)
	k.pop_tint()
	for i in 4:
		var a := TAU * float(i) / 4.0 + PI / 4.0
		k.push_tint(steel_c)
		k.cyl("steel", dc + Vector3(cos(a) * 0.1, 0.016, sin(a) * 0.1), 0.01, 0.01, 0.01, 6)
		k.pop_tint()
	# banded drum
	var prof := [Vector2(0.085, 0.016), Vector2(0.09, 0.03), Vector2(0.09, 0.09), Vector2(0.097, 0.1), Vector2(0.097, 0.12),
		Vector2(0.09, 0.13), Vector2(0.09, 0.22), Vector2(0.097, 0.23), Vector2(0.097, 0.25), Vector2(0.09, 0.26),
		Vector2(0.09, 0.35), Vector2(0.097, 0.36), Vector2(0.097, 0.38), Vector2(0.09, 0.39), Vector2(0.072, 0.405), Vector2(0.06, 0.41)]
	var drumf := func(_f: float, _d: Vector3, p: Vector3) -> Color:
		var r := Vector2(p.x - dc.x, p.z - dc.z).length()
		var hoop := smoothstep(0.093, 0.096, r)
		var band := 0.5 + 0.5 * sin(p.y * 70.0)
		var c := Color("a0581c").lerp(Color("b8925a"), smoothstep(0.3, 0.9, band) * 0.4)
		c = c.lerp(Color("5a2408"), hoop * 0.8)
		c = c.lerp(Color("3a1a08"), clampf(_n3(p, 30.0) * 2.4 - 1.3, 0.0, 1.0) * 0.8)
		return c.lerp(Color("2a2018"), smoothstep(0.1, 0.02, p.y) * 0.6)
	_lathe(k, "grimy", dc, prof, drumf, 24)
	# port + valve wheel
	k.push_tint(Color("0c0a08"))
	k.rod("grimy", dc + Vector3(0, 0.25, -0.08), dc + Vector3(0, 0.25, -0.098), 0.032, 12)
	k.pop_tint()
	k.push_tint(Color("6a2418"))
	k.rod("steel", dc + Vector3(0, 0.25, -0.098), dc + Vector3(0, 0.25, -0.118), 0.006, 6)
	_torus(k, "steel", dc + Vector3(0, 0.25, -0.118), Vector3.BACK, 0.032, 0.0045, Color("7a2a18"), 16, 5)
	for i in 4:
		var a := TAU * float(i) / 4.0
		k.beam("steel", dc + Vector3(0, 0.25, -0.118), dc + Vector3(cos(a) * 0.03, 0.25 + sin(a) * 0.03, -0.118), 0.004, 0.004)
	k.pop_tint()
	# hazard label on the side
	k.push_tint(K.HAZARD)
	k.push(Transform3D(Basis(Vector3.UP, -PI * 0.3), dc))
	k.box("grimy", Vector3(0, 0.17, -0.092), Vector3(0.05, 0.035, 0.004), 0.001)
	k.pop()
	k.pop_tint()
	# top collar and lamp cage
	k.push_tint(steel_c)
	k.cyl("steel", dc + Vector3(0, 0.405, 0), 0.07, 0.068, 0.018, 16)
	for i in 4:
		var a := TAU * float(i) / 4.0 + PI / 4.0
		# wire arcs from the collar up over the dome to the top cap
		var arc := []
		var rads := []
		for q in 7:
			var t := float(q) / 6.0 * PI / 2.0
			arc.append(dc + Vector3(cos(a) * cos(t) * 0.07, 0.423 + sin(t) * 0.07, sin(a) * cos(t) * 0.07))
			rads.append(0.003)
		k.tube("steel", arc, rads, 5)
	k.cyl("steel", dc + Vector3(0, 0.488, 0), 0.016, 0.012, 0.01, 10)
	k.pop_tint()
	# mast, ground bar, clamps, junction box, antenna
	k.push_tint(black)
	k.box("steel", Vector3(-0.09, 0.225, 0.0), Vector3(0.022, 0.42, 0.022), 0.003)
	k.box("steel", Vector3(0.02, 0.008, 0.0), Vector3(0.3, 0.016, 0.03), 0.003)
	for y: float in [0.15, 0.32]:
		k.box("steel", Vector3(-0.055, y, 0.0), Vector3(0.06, 0.014, 0.014), 0.002)
	k.box("grimy", Vector3(-0.09, 0.3, -0.022), Vector3(0.04, 0.05, 0.022), 0.004)
	k.pop_tint()
	k.push_tint(steel_c)
	k.rod("steel", Vector3(-0.09, 0.435, 0.0), Vector3(-0.09, 0.62, 0.0), 0.0035, 5)
	k.cyl("steel", Vector3(-0.09, 0.432, 0.0), 0.008, 0.006, 0.012, 6)
	k.pop_tint()
	# cable looping out of the base onto the ground
	k.push_tint(Color("c0601a"))
	var cab := [dc + Vector3(-0.088, 0.07, 0.0), Vector3(-0.08, 0.13, -0.01), Vector3(-0.15, 0.165, 0.0), Vector3(-0.205, 0.11, 0.01),
		Vector3(-0.21, 0.02, 0.025), Vector3(-0.17, 0.01, 0.12), Vector3(-0.05, 0.01, 0.18), Vector3(0.06, 0.01, 0.22)]
	var cr := []
	for i in cab.size():
		cr.append(0.009)
	k.tube("rubber", cab, cr, 6)
	k.pop_tint()
	k.push_tint(black)
	k.cyl("rubber", dc + Vector3(-0.09, 0.055, 0.0), 0.014, 0.012, 0.03, 8)
	k.pop_tint()

	# ---- Glow: the red dome lamp (blinking) and the antenna tip
	var gpiv := dc + Vector3(0, 0.44, 0)
	var gk := B.part_kit(gpiv, k)
	gk.push_tint(Color("ff1c10"))
	var dome := []
	for q in 7:
		var t := float(q) / 6.0 * PI / 2.0
		dome.append(Vector2(cos(t) * 0.062, 0.423 + sin(t) * 0.062))
	gk.push(Transform3D(Basis.IDENTITY, dc))
	gk.lathe("glow_blink", dome, 16)
	gk.pop()
	gk.sphere("glow_blink", Vector3(-0.09, 0.625, 0.0), Vector3.ONE * 0.008, 4, 6)
	gk.pop_tint()
	_part(parts, "Glow", gk, gpiv)
	return _sprite(parts, 2)


# =====================================================================================================
# CACTUS (M1_00 prop 727): a purple spiky succulent: two rosettes of thick, fleshy, channelled leaf-arms
# curving up and out, dark speckled purple with lighter edges and pale tips, pale spines along both edges and a
# dark terminal spine, a few dried brown leaves curled on the ground, a low soil mound with pebbles.
static func cactus(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var deep := Color("3a1840")
	var base_c := Color("5a2c62")
	var mid := Color("7a4a8a")
	var edge := Color("9a74b4")
	var tipc := Color("e4cef2")
	var speck := Color("220c24")
	var leaf := func(f: float, d: Vector3, p: Vector3) -> Color:
		var c := deep.lerp(base_c, smoothstep(0.0, 0.25, f))
		c = c.lerp(mid, smoothstep(-0.4, 0.8, d.y) * 0.65)
		c = c.lerp(edge, smoothstep(0.55, 0.85, _n3(p, 9.0)) * 0.45)
		c = c.lerp(speck, smoothstep(0.8, 0.94, _hash3(p.x * 61.0, p.y * 53.0, p.z * 47.0)) * 0.85)
		return c.lerp(tipc, smoothstep(0.78, 1.0, f) * 0.8)
	var arm := func(kk: MeshKit, start: Vector3, o: Vector3, el: float, L: float, w: float, th: float, lean: Vector3) -> Array:
		var dir := (o * cos(el) + Vector3(0, sin(el), 0) + lean).normalized()
		var secs := []
		for q in 7:
			var f := float(q) / 6.0
			var p := start + dir * L * f + o * 0.1 * f * f - Vector3(0, 0.06 * f * f * (1.0 - sin(el)), 0)
			p.y = minf(p.y, 0.72)
			secs.append([p, maxf(w * (1.0 - pow(f, 1.8)) * (0.85 + 0.35 * sin(f * PI)), 0.005), maxf(th * (1.0 - 0.7 * f), 0.004)])
		_loft(kk, "organic", secs, leaf, 8, 1, true, false, o, 0.008, 18.0)
		# spines: edge pairs and face spines, dark with pale tips, a dark terminal spine
		for q in range(1, 6):
			var s0: Array = secs[q]
			var s1: Array = secs[q + 1]
			var t := ((s1[0] as Vector3) - (s0[0] as Vector3)).normalized()
			var sd := t.cross(o).normalized()
			var up := sd.cross(t).normalized()
			for m in 1:
				var sp: Vector3 = (s0[0] as Vector3).lerp(s1[0], float(m) * 0.5)
				var ww: float = lerpf(float(s0[1]), float(s1[1]), float(m) * 0.5)
				var tt: float = lerpf(float(s0[2]), float(s1[2]), float(m) * 0.5)
				for sg: float in [-1.0, 1.0]:
					var b0 := sp + sd * sg * ww * 0.95
					_spike(kk, "chitin", b0, b0 + (sd * sg * 0.8 + t * 0.5 + up * rng.randf_range(-0.3, 0.3)).normalized() * rng.randf_range(0.035, 0.06),
						0.005, Color("2a1424"), Color("e8dcef"), 3)
				if m == 0:
					for sg2: float in [-1.0, 1.0]:
						var b1 := sp + up * sg2 * tt * 0.9 + sd * rng.randf_range(-0.4, 0.4) * ww
						_spike(kk, "chitin", b1, b1 + (up * sg2 + t * 0.6).normalized() * rng.randf_range(0.025, 0.045), 0.004, Color("2a1424"), Color("d8c8e4"), 3)
		var last: Array = secs[6]
		var tl := ((last[0] as Vector3) - ((secs[5] as Array)[0] as Vector3)).normalized()
		_spike(kk, "chitin", (last[0] as Vector3) - tl * 0.01, (last[0] as Vector3) + tl * 0.06, 0.007, Color("3a1a20"), Color("1a0a0a"), 4)
		return secs
	for ros: Array in [[Vector3(0.27, 0.0, 0.02), 9, 0.0], [Vector3(-0.25, 0.0, -0.02), 8, 0.6]]:
		var rc: Vector3 = ros[0]
		var n: int = ros[1]
		# soil mound + pebbles
		_blob(k, "rock", rc + Vector3(0, -0.01, 0), Vector3(0.2, 0.05, 0.18), _cs(Color("5a4634"), Color("3a2c20"), Color("2a1e14"), 0.5, 12.0), 5, 12)
		for i in 5:
			var a := rng.randf() * TAU
			var pp := rc + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.14, 0.26)
			_blob(k, "rock", pp, Vector3(rng.randf_range(0.015, 0.03), rng.randf_range(0.01, 0.02), rng.randf_range(0.015, 0.03)),
				_cs(Color("7a6a5a"), Color("4a3e34"), Color("2a221c"), 0.4, 30.0), 4, 6)
		# dried leaves
		for i in 3:
			var a := float(ros[2]) + TAU * float(i) / 3.0 + rng.randf_range(-0.3, 0.3)
			var o := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-o.z, 0, o.x)
			_loft(k, "organic", [[rc + o * 0.05 + Vector3(0, 0.02, 0), 0.035, 0.012], [rc + o * 0.16 + Vector3(0, 0.02, 0), 0.03, 0.01],
				[rc + o * 0.24 + Vector3(0, 0.03, 0) + side * 0.02, 0.018, 0.008], [rc + o * 0.27 + Vector3(0, 0.06, 0) + side * 0.03, 0.004]],
				_cs(Color("8a5a30"), Color("4a2a14"), Color("2a1408"), 0.5, 20.0), 6, 2, true, false, Vector3.UP)
		# thick spined arms, some with a side branch
		for i in n:
			var az := float(ros[2]) + TAU * float(i) / float(n) + rng.randf_range(-0.25, 0.25)
			var o := Vector3(cos(az), 0, sin(az))
			var upright := i % 2 == 0
			var lean := Vector3(signf(rc.x) * 0.45, 0, 0)
			var el := rng.randf_range(1.15, 1.4) if upright else rng.randf_range(0.6, 1.0)
			var L := rng.randf_range(0.62, 0.75) if upright else rng.randf_range(0.36, 0.5)
			var w := rng.randf_range(0.085, 0.11)
			var secs: Array = arm.call(k, rc + o * 0.03 + Vector3(0, 0.02, 0), o, el, L, w, w * 0.7, lean)
			if i % 2 == 0:
				var sp: Vector3 = (secs[3] as Array)[0]
				var so := (o + Vector3(-o.z, 0, o.x) * (1.0 if i % 4 == 0 else -1.0)).normalized()
				arm.call(k, sp - so * 0.02, so, rng.randf_range(0.7, 1.1), rng.randf_range(0.14, 0.22), w * 0.6, w * 0.45, lean * 0.5)
	return _sprite([], 2)
