extends RefCounted
## Detailed animal part models (heads TETE*, bodies CORPS*, locomotion PATTES*/PIEDS*/AILES*).
## Every part is built in ORIGINAL UNITS (1/16 m, +Y up, front = -X, like the .3D files) in the shared
## animal frame, against the standard sockets below, so any head fits any body and any locomotion
## (breeding mixes parts across races). See art/README.md "Animals".
##
## Sockets (identical in every original part: bodies all end at the neck point and have their widest
## underside at y = 12; heads all start at the neck point; legs/wings all hang from y = 12):
##   NECK  (-7, 21, 0)       body: a ball of radius NECK_BALL centred here (part of the body mesh)
##                           head: its geometry starts with a collar ring of radius <= COLLAR centred here
##                           head motion = rotation about this point, so the collar never leaves the ball
##   HIP   (0, 12, +-6.5)    body: a ball of radius HIP_BALL on each side
##                           legs / wings: a coxa cap / shoulder of radius <= HIP_CAP centred here,
##                           walking legs rotate about it (wings about their root just outside it)
## Rig channels (CUSTOM0) are set per piece with k.rig(code, pivot); see shaders/creature.gdshader.

const CK := preload("res://scripts/art/creature_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")

const NECK := Vector3(-7, 21, 0)
const NECK_BALL := 2.5
const COLLAR := 2.1
const HIP_Y := 12.0
const HIP_Z := 6.5
const HIP_BALL := 2.0
const HIP_CAP := 2.35

## part -> kind; the builders below are dispatched in build()
const KIND := {
	"TETE01": "head", "TETE03": "head", "TETE05": "head", "TETE07": "head", "TETE09": "head", "TETE11": "head",
	"CORPS01": "body", "CORPS02": "body", "CORPS03": "body", "CORPS04": "body",
	"PATTES01": "walk", "PIEDSA": "hop", "AILES02": "wings",
}
## The even-numbered / B models are the second animation key of the same part (TETE02 = TETE01 head
## dipped, PATTES02 = legs swapped, PIEDSB = legs extended, AILES01 = wings down): same art.
const ALIAS := {
	"TETE02": "TETE01", "TETE04": "TETE03", "TETE06": "TETE05", "TETE08": "TETE07", "TETE10": "TETE09",
	"TETE12": "TETE11", "PATTES02": "PATTES01", "PIEDSB": "PIEDSA", "AILES01": "AILES02",
}
## Head dip of the original second key (TETE0n -> TETE0n+1), radians about the neck, + = nose down.
const HEAD_DIP := {"TETE01": 0.62, "TETE03": 0.73, "TETE05": 0.78, "TETE07": -0.86, "TETE09": 0.66, "TETE11": 0.7}

const CREAM := Color(0.93, 0.88, 0.74)
const CLAW := Color(0.13, 0.11, 0.1)
const MOUTH := Color(0.36, 0.08, 0.1)


## Creature version of the EGA colour i: the muted realistic EGA_REAL, a bit richer and darker (organic).
static func E(i: int) -> Color:
	var c: Color = Parts.EGA_REAL[i & 15]
	return Color.from_hsv(c.h, minf(1.0, c.s * 1.12), c.v * 0.88)


static func hip(sg: float) -> Vector3:
	return Vector3(0, HIP_Y, HIP_Z * sg)


static func canonical(part: String) -> String:
	part = part.get_basename().to_upper()
	return ALIAS.get(part, part)


static func build(part: String, k: CK) -> bool:
	part = canonical(part)
	if not KIND.has(part):
		return false
	k.begin_units()
	match part:
		"TETE01": tete01(k)
		"TETE03": tete03(k)
		"TETE05": tete05(k)
		"TETE07": tete07(k)
		"TETE09": tete09(k)
		"TETE11": tete11(k)
		"CORPS01": corps01(k)
		"CORPS02": corps02(k)
		"CORPS03": corps03(k)
		"CORPS04": corps04(k)
		"PATTES01": pattes01(k)
		"PIEDSA": piedsa(k)
		"AILES02": ailes02(k)
	k.pop()
	return true


# ------------------------------------------------------------------ helpers

## Frame of section i of a loft: [centre, tangent, side, up, r_side, r_up]
static func frame(secs: Array, i: int, up := Vector3.UP) -> Array:
	var n := secs.size()
	var c: Vector3 = secs[i][0]
	var t: Vector3 = (secs[mini(i + 1, n - 1)][0] - secs[maxi(i - 1, 0)][0]).normalized()
	var s := t.cross(up)
	if s.length() < 0.05:
		s = t.cross(Vector3.RIGHT if absf(t.x) < 0.9 else Vector3.BACK)
	s = s.normalized()
	var u := s.cross(t).normalized()
	return [c, t, s, u, float(secs[i][1]), float(secs[i][2])]


## Three-zone shade (back / flanks / belly) for lofts.
static func shade3(back: Color, flank: Color, belly: Color) -> Callable:
	return func(_i: int, a: float) -> Color:
		var s := sin(a)
		if s >= 0.0:
			return flank.lerp(back, smoothstep(0.15, 0.75, s))
		return flank.lerp(belly, smoothstep(0.15, 0.75, -s))


## Overlapping dorsal plates along a loft: sections i0..i1, each plate a flattened ellipsoid on the back.
static func plates(k: CK, secs: Array, i0: int, i1: int, col: Color, width := 0.9, height := 0.45, lift := 0.78, up := Vector3.UP, key := "cr_chitin", spike := 0.0, spike_col := CREAM) -> void:
	for i in range(i0, i1 + 1):
		var f := frame(secs, i, up)
		var c: Vector3 = f[0] + f[3] * f[5] * lift
		var ax := Basis(f[2] * f[4] * width, f[3] * f[5] * height, f[1] * maxf(1.0, (secs[mini(i + 1, secs.size() - 1)][0] - secs[i][0]).length() * 0.75))
		k.blob(key, c, ax, col, 4, 8)
		if spike > 0.0:
			var base: Vector3 = f[0] + f[3] * f[5] * (lift + height * 0.8)
			k.horn("cr_horn", [base, base + f[3] * spike * 0.55 + f[1] * spike * 0.3, base + f[3] * spike + f[1] * spike * 0.75], spike * 0.22, col, spike_col, 6)


## The standard body sockets: neck ball + two hip balls (all rigid, no breathing so the joints stay put).
static func sockets(k: CK, neck_col: Color, hip_col: Color) -> void:
	k.rig(CK.BODY, Vector3(0, 15, 0))
	k.flex(0.0)
	k.ball("cr_scales", NECK, Vector3.ONE * NECK_BALL, neck_col, 7, 12)
	for sg in [-1.0, 1.0]:
		k.ball("cr_scales", hip(sg), Vector3.ONE * HIP_BALL, hip_col, 6, 10)


# ------------------------------------------------------------------ bodies

## CORPS01: upright wedge torso (neck down to the hips, keel under the belly). Light red back, light
## magenta flanks, grey chest (original faces 12 / 13 / 8).
static func corps01(k: CK) -> void:
	k.style(1, 0.06, {"stripes": E(12).darkened(0.4), "stripe_freq": 0.32, "spots": E(13).darkened(0.3), "spot_amt": 0.08}, 1.0)
	var back := E(12)
	var flank := E(13)
	var chest := E(8).lerp(E(6), 0.25)
	sockets(k, flank, flank)
	var secs := [
		[Vector3(-7.2, 21.3, 0), 2.3, 2.2], [Vector3(-6.0, 19.6, 0), 3.4, 2.5], [Vector3(-4.5, 17.7, 0), 4.8, 2.8],
		[Vector3(-2.8, 15.4, 0), 6.0, 3.0], [Vector3(-1.0, 13.2, 0), 6.8, 3.0], [Vector3(0.4, 11.3, 0), 6.2, 2.7],
		[Vector3(1.2, 9.6, 0), 4.0, 2.0], [Vector3(1.5, 8.4, 0), 1.6, 1.0]]
	k.rig(CK.BODY, Vector3(-2, 15, 0))
	k.loft("cr_scales", secs, back, chest, 12, true, true, Vector3.UP, shade3(back, flank, chest), [0.0, 0.3, 0.8, 1.0, 1.0, 0.8, 0.5, 0.2])
	k.flex(0.3)
	# dorsal scutes with short spines, chest armour bands
	plates(k, secs, 1, 6, back.darkened(0.15), 0.62, 0.42, 0.72, Vector3.UP, "cr_chitin", 1.4, CREAM)
	for i in range(1, 6):
		var f := frame(secs, i)
		var c: Vector3 = f[0] - f[3] * f[5] * 0.84
		k.blob("cr_scales", c, Basis(f[2] * f[4] * 0.7, f[3] * f[5] * 0.28, f[1] * 1.25), chest.darkened(0.15 + 0.1 * (i % 2)), 4, 8)
	# keel spur and a short stub tail
	k.horn("cr_horn", [Vector3(1.4, 8.6, 0), Vector3(2.2, 7.3, 0), Vector3(2.4, 6.4, 0)], 0.7, chest, CLAW, 6)
	k.rig(CK.TAIL, Vector3(1.5, 9.5, 0))
	k.loft("cr_scales", [[Vector3(1.2, 9.8, 0), 2.2, 1.6], [Vector3(3.5, 9.0, 0), 1.5, 1.1], [Vector3(6.0, 7.8, 0), 0.8, 0.6], [Vector3(8.0, 6.5, 0), 0.1, 0.1]],
		back, chest, 10, false, true, Vector3.UP, Callable(), [0.0, 0.4, 0.8, 1.0])
	# flank gill folds
	k.rig(CK.BODY, Vector3(-2, 15, 0))
	for sg in [-1.0, 1.0]:
		for j in 3:
			var p := Vector3(-4.6 + j * 1.3, 17.2 - j * 1.6, sg * (4.2 + j * 0.55))
			k.blob("cr_skin", p, CK.aim(Vector3(0.6, -0.8, 0), 0.25, 0.5, 1.6), flank.darkened(0.35), 4, 8)


## CORPS02: long armoured body with a long tapering tail (grey 8, brown belly 6).
static func corps02(k: CK) -> void:
	k.style(1, 0.05, {"spots": E(6).darkened(0.3), "spot_amt": 0.1}, 2.0)
	var back := E(8).lerp(E(7), 0.15)
	var belly := E(6)
	sockets(k, back, back)
	var body := [
		[Vector3(-7.2, 21.2, 0), 1.9, 1.9], [Vector3(-5.5, 19.3, 0), 2.5, 2.3], [Vector3(-3.6, 16.6, 0), 4.3, 3.2],
		[Vector3(-1.2, 14.2, 0), 6.4, 3.6], [Vector3(2.0, 12.9, 0), 7.2, 3.8], [Vector3(5.5, 11.9, 0), 7.0, 3.7],
		[Vector3(8.8, 10.7, 0), 5.8, 3.2]]
	k.rig(CK.BODY, Vector3(1, 13, 0))
	k.loft("cr_scales", body, back, belly, 12, true, false, Vector3.UP, shade3(back, back.lerp(belly, 0.35), belly), [0.0, 0.2, 0.7, 1.0, 1.0, 0.6, 0.0])
	var tail := [
		[Vector3(8.8, 10.7, 0), 5.8, 3.2], [Vector3(11.5, 9.4, 0), 4.4, 2.5], [Vector3(14.5, 8.0, 0), 3.0, 1.9],
		[Vector3(17.5, 6.6, 0), 2.0, 1.4], [Vector3(20.5, 5.3, 0), 1.2, 0.9], [Vector3(23.0, 4.4, 0), 0.6, 0.5],
		[Vector3(24.4, 4.0, 0), 0.15, 0.15]]
	var tflex := [0.0, 0.2, 0.4, 0.6, 0.8, 0.95, 1.0]
	k.rig(CK.TAIL, Vector3(8.8, 10.7, 0))
	k.loft("cr_scales", tail, back, belly, 12, false, true, Vector3.UP, shade3(back, back.lerp(belly, 0.35), belly), tflex)
	# pangolin-like armour bands over body and tail
	k.rig(CK.BODY, Vector3(1, 13, 0))
	k.flex(0.0)
	for i in range(2, 7):
		var f := frame(body, i)
		k.blob("cr_chitin", f[0] + f[3] * f[5] * 0.32, Basis(f[2] * f[4] * 1.04, f[3] * f[5] * 0.78, f[1] * 1.35), back.lightened(0.08 * (i % 2)), 4, 8)
	k.rig(CK.TAIL, Vector3(8.8, 10.7, 0))
	for i in range(1, 6):
		var f := frame(tail, i)
		k.flex(tflex[i])
		k.blob("cr_chitin", f[0] + f[3] * f[5] * 0.3, Basis(f[2] * f[4] * 1.05, f[3] * f[5] * 0.8, f[1] * 1.3), back.lightened(0.08 * (i % 2)), 4, 8)
		# lateral tail spikes
		for sg in [-1.0, 1.0]:
			var b: Vector3 = f[0] + f[2] * f[4] * 0.95 * sg
			k.horn("cr_horn", [b, b + f[2] * sg * 1.3 * (1.2 - i * 0.12) + f[1] * 0.8], 0.35, belly, CLAW, 5)
	# tail club spikes
	k.flex(1.0)
	var tip := Vector3(23.4, 4.3, 0)
	for d in [Vector3(1, 0.5, 0), Vector3(0.6, 0.2, 1), Vector3(0.6, 0.2, -1), Vector3(0.7, 1, 0)]:
		k.horn("cr_horn", [tip, tip + d.normalized() * 1.8], 0.4, belly, CLAW, 5)
	# neck frill
	k.rig(CK.BODY, Vector3(1, 13, 0))
	k.flex(0.0)
	for sg in [-1.0, 1.0]:
		var edge := [Vector3(-4.6, 21.2, 2.8 * sg), Vector3(-3.8, 21.0, 4.4 * sg), Vector3(-3.0, 19.9, 5.6 * sg), Vector3(-2.2, 18.6, 6.3 * sg), Vector3(-1.8, 17.0, 6.6 * sg), Vector3(-2.0, 15.4, 6.2 * sg)]
		var root := Vector3(-4.6, 18.0, 1.6 * sg)
		for e in range(1, edge.size() - 1, 2):
			edge[e] = root.lerp(edge[e], 0.82)   # scalloped rim between the spines
		k.fan("cr_membrane", root, edge, belly.darkened(0.2), E(12).lerp(belly, 0.3), 2, 0.1)
		for e in range(0, edge.size(), 2):
			k.horn("cr_horn", [root.lerp(edge[e], 0.3), (edge[e] as Vector3) + ((edge[e] as Vector3) - root).normalized() * 0.8], 0.3, belly.darkened(0.3), CREAM, 4)


## CORPS03: flat, wide body with a membranous dorsal sail and a rear fin (light red / light magenta,
## magenta 5 fins, grey belly).
static func corps03(k: CK) -> void:
	k.style(1, 0.05, {"stripes": E(5), "stripe_freq": 0.22, "stripe_amt": 0.5, "spots": E(5).darkened(0.2), "spot_amt": 0.1}, 3.0)
	var top := E(13)
	var flank := E(12)
	var belly := E(8).lerp(E(5), 0.3)
	var fin := E(5)
	sockets(k, flank, flank)
	var body := [
		[Vector3(-8.4, 13.2, 0), 3.0, 1.9], [Vector3(-6.6, 12.9, 0), 6.2, 2.4], [Vector3(-3.0, 12.6, 0), 7.3, 2.6],
		[Vector3(1.5, 12.4, 0), 7.5, 2.6], [Vector3(6.0, 12.3, 0), 6.8, 2.4], [Vector3(9.5, 12.3, 0), 4.6, 2.0],
		[Vector3(11.9, 12.5, 0), 1.6, 1.0]]
	k.rig(CK.BODY, Vector3(1, 12.5, 0))
	k.loft("cr_scales", body, top, belly, 14, true, true, Vector3.UP, shade3(top, flank, belly), [0.0, 0.5, 1.0, 1.0, 1.0, 0.6, 0.2])
	# neck rising from the front of the body
	var neck := [[Vector3(-6.0, 13.2, 0), 3.4, 2.8], [Vector3(-6.4, 15.6, 0), 2.7, 2.4], [Vector3(-6.8, 18.2, 0), 2.3, 2.2], [Vector3(-7.1, 20.6, 0), 2.1, 2.0]]
	k.flex(0.0)
	k.loft("cr_scales", neck, top, flank, 12, false, false, Vector3(1, 0, 0), shade3(top, flank, flank))
	plates(k, neck, 0, 3, top.darkened(0.12), 0.7, 0.45, 0.75, Vector3(1, 0, 0), "cr_chitin")
	# belly plates
	for i in range(1, 6):
		var f := frame(body, i)
		k.blob("cr_chitin", f[0] - f[3] * f[5] * 0.72, Basis(f[2] * f[4] * 0.6, f[3] * f[5] * 0.35, f[1] * 1.5), belly.darkened(0.15 * (i % 2)), 4, 8)
	# dorsal sail: ribs + two-sided membrane, flutters with height
	var nc := 7
	var rows := 5
	var grid := []
	var cols := []
	var flexes := []
	for r in rows:
		var f := float(r) / (rows - 1)
		var row := []
		for j in nc:
			var g := float(j) / (nc - 1)
			var base := Vector3(lerpf(-5.0, 4.2, g), 14.6 - absf(g - 0.5) * 0.4, 0)
			var tipp := Vector3(lerpf(-4.6, 7.2, pow(g, 0.8)), lerpf(15.8, 22.4, pow(g, 0.7)), 0)
			if j == nc - 1:
				tipp = Vector3(7.0, 22.2, 0)
			var p := base.lerp(tipp, f)
			p.z = sin(g * PI * 3.0) * 0.25 * f
			row.append(p)
		grid.append(row)
		cols.append(fin.lerp(top.lerp(E(15), 0.2), f * f))
		flexes.append(f)
	k.rig(CK.BODY_FLEX, Vector3(0, 14.6, 0))
	k.membrane("cr_membrane", grid, cols, 0.14, flexes)
	for j in range(1, nc):
		var pts := []
		for r in rows:
			pts.append(grid[r][j])
		var tip: Vector3 = pts[rows - 1]
		pts[rows - 1] = tip + (tip - pts[rows - 2]) * 0.25
		k.flex(0.0)
		k.horn("cr_horn", pts, 0.42, fin.darkened(0.3), CREAM, 5)
	# rear fin
	var rgrid := []
	var rcols := []
	var rflex := []
	for r in 3:
		var f := r / 2.0
		rgrid.append([Vector3(7.8, 13.8, 0).lerp(Vector3(12.4, 18.2, 0), f), Vector3(10.2, 13.6, 0).lerp(Vector3(13.0, 17.0, 0), f), Vector3(11.8, 12.8, 0).lerp(Vector3(13.2, 15.2, 0), f)])
		rcols.append(fin.lerp(top, f * 0.5))
		rflex.append(f)
	k.rig(CK.BODY_FLEX, Vector3(10, 13.5, 0))
	k.membrane("cr_membrane", rgrid, rcols, 0.14, rflex)
	# flank spots (dark ocelli)
	k.rig(CK.BODY, Vector3(1, 12.5, 0))
	k.flex(0.5)
	for sg in [-1.0, 1.0]:
		for x in [-4.5, 4.0, 8.0]:
			var f := frame(body, 2 if x < 0.0 else (4 if x < 6.0 else 5))
			k.blob("cr_skin", Vector3(x, 13.4, (f[4] * 0.92) * sg), CK.aim(Vector3(0, 0.3, sg), 0.9, 0.7, 0.25), fin.darkened(0.3), 4, 8)


## CORPS04: thorax + hanging, banded abdomen (yellow belly, grey plates) + tall curved dorsal stinger.
static func corps04(k: CK) -> void:
	k.style(1, 0.04, {"stripes": E(8), "stripe_freq": 0.4, "stripe_amt": 0.75}, 4.0)
	var top := E(14)
	var flank := E(13)
	var front := E(12)
	var grey := E(8)
	sockets(k, flank, flank)
	var thorax := [
		[Vector3(-7.3, 21.3, 0), 2.3, 2.3], [Vector3(-5.6, 19.6, 0), 3.8, 2.9], [Vector3(-3.4, 17.3, 0), 5.4, 3.4],
		[Vector3(-1.0, 14.9, 0), 6.6, 3.6], [Vector3(1.2, 13.2, 0), 6.4, 3.2], [Vector3(2.6, 12.3, 0), 4.2, 2.2]]
	k.rig(CK.BODY, Vector3(-2, 16, 0))
	k.loft("cr_scales", thorax, top, front, 12, true, true, Vector3.UP, shade3(top, flank, front), [0.0, 0.4, 1.0, 1.0, 0.6, 0.2])
	plates(k, thorax, 1, 4, top.darkened(0.15), 0.8, 0.4, 0.72, Vector3.UP, "cr_chitin")
	# abdomen, slight sway
	var abd := [
		[Vector3(2.4, 12.5, 0), 4.6, 3.0], [Vector3(4.8, 11.3, 0), 6.4, 4.0], [Vector3(7.8, 9.8, 0), 6.1, 3.8],
		[Vector3(10.4, 8.2, 0), 4.9, 3.0], [Vector3(12.5, 6.9, 0), 3.0, 2.0], [Vector3(13.9, 6.1, 0), 0.9, 0.7]]
	var aflex := [0.0, 0.15, 0.3, 0.45, 0.6, 0.7]
	k.rig(CK.TAIL, Vector3(2.4, 12.5, 0))
	k.loft("cr_skin", abd, grey, top, 12, true, true, Vector3.UP, shade3(grey.lerp(top, 0.3), top.lerp(E(6), 0.25), top), aflex)
	for i in range(1, 5):
		var f := frame(abd, i)
		k.flex(aflex[i])
		k.blob("cr_chitin", f[0] + f[3] * f[5] * 0.28, Basis(f[2] * f[4] * 1.03, f[3] * f[5] * 0.8, f[1] * 1.05), grey.lightened(0.05 * (i % 2)), 4, 8)
	# sting glands on the abdomen tip
	k.flex(0.7)
	k.horn("cr_horn", [Vector3(13.4, 6.4, 0), Vector3(15.0, 5.6, 0), Vector3(16.2, 5.4, 0)], 0.55, grey, CLAW, 6)
	# dorsal stinger (grey spike of the original, 12,19 -> 9,30), segmented, venom tip. The upper half stands
	# ~3 units further back than the original and the tip hooks backwards, so no head (TETE01 crest, TETE09
	# horn) can touch it while looking / nodding (checked over the rig's motion range)
	var st := [Vector3(5.2, 13.8, 0), Vector3(8.8, 16.2, 0), Vector3(11.4, 19.6, 0), Vector3(12.6, 23.4, 0), Vector3(12.9, 26.8, 0), Vector3(12.6, 29.4, 0), Vector3(12.0, 31.0, 0)]
	k.rig(CK.TAIL, Vector3(5.2, 13.8, 0))
	var secs := []
	var sflex := []
	for i in st.size():
		var f := float(i) / (st.size() - 1)
		var r := lerpf(2.6, 0.5, pow(f, 0.9))
		secs.append([st[i], r * 0.85, r])
		sflex.append(f * 0.35)
	k.loft("cr_chitin", secs, grey, grey, 12, true, false, Vector3(0, 0, 1), func(i: int, a: float) -> Color: return grey.lerp(front, 0.25 * (0.5 + 0.5 * cos(a)) * float(i % 2)), sflex)
	for i in range(1, st.size()):
		var f := frame(secs, i, Vector3(0, 0, 1))
		k.flex(sflex[i])
		k.blob("cr_chitin", f[0], Basis(f[2] * f[4] * 1.12, f[3] * f[5] * 1.12, f[1] * 0.45), grey.darkened(0.25), 4, 8)
	k.flex(0.35)
	k.horn("cr_horn", [Vector3(12.0, 31.0, 0), Vector3(12.8, 31.9, 0), Vector3(14.0, 32.2, 0)], 0.5, grey.darkened(0.3), CLAW, 6)
	k.ball("cr_glow", Vector3(12.0, 30.8, 0), Vector3(0.55, 0.5, 0.45), Color(0.6, 1.0, 0.3))


# ------------------------------------------------------------------ heads

## Short collar from the neck socket (inside the body's neck ball) to the head.
static func collar(k: CK, to: Vector3, r_to: float, col: Color, r_to_up := -1.0) -> void:
	var mid := NECK.lerp(to, 0.5)
	k.loft("cr_skin", [[NECK, COLLAR, COLLAR], [mid, (COLLAR + r_to) * 0.5, (COLLAR + (r_to if r_to_up < 0.0 else r_to_up)) * 0.5], [to, r_to, r_to if r_to_up < 0.0 else r_to_up]], col, col.darkened(0.2), 12, false, false, Vector3(-1, 0, 0))


## TETE01: tall narrow skull, blunt gas proboscis (magenta tip, gas pores), yellow snout ridge,
## long swept-back crest, hanging side fins.
static func tete01(k: CK) -> void:
	k.style(1, 0.05, {"stripes": E(5), "stripe_freq": 0.5, "stripe_amt": 0.45}, 5.0)
	var side := E(13)
	var red := E(12)
	var mag := E(5)
	var yel := E(14)
	k.rig(CK.HEAD)
	k.flex(0.0)
	var skull := [
		[Vector3(-7.3, 21.2, 0), 2.1, 2.0], [Vector3(-8.4, 22.8, 0), 3.3, 2.8], [Vector3(-9.0, 25.0, 0), 3.9, 3.1],
		[Vector3(-8.9, 27.5, 0), 3.6, 2.8], [Vector3(-8.4, 29.4, 0), 2.6, 2.0], [Vector3(-8.0, 30.4, 0), 1.0, 0.8]]
	k.loft("cr_skin", skull, red, side, 12, true, true, Vector3(-1, 0, 0), func(_i: int, a: float) -> Color:
		var c := cos(a)
		return side.lerp(red, smoothstep(0.2, 0.9, absf(sin(a)))) if absf(c) < 0.9 else side)
	# gill slits
	for sg in [-1.0, 1.0]:
		for j in 3:
			k.blob("cr_mouth", Vector3(-7.9 - j * 0.15, 23.0 + j * 1.0, 3.35 * sg), CK.aim(Vector3(0, 0, sg), 0.18, 0.75, 0.2), MOUTH, 3, 6)
	# snout ridge (yellow chitin) from the brow down to the trunk
	k.loft("cr_chitin", [[Vector3(-9.8, 28.8, 0), 1.6, 0.8], [Vector3(-11.6, 27.2, 0), 1.5, 0.8], [Vector3(-13.6, 25.9, 0), 1.2, 0.7], [Vector3(-15.2, 25.0, 0), 0.6, 0.4]], yel, yel.darkened(0.2), 10)
	# proboscis: ringed trunk, flexes towards the tip
	var trunk := []
	var tflex := []
	var n := 9
	for i in n:
		var f := float(i) / (n - 1)
		var c := Vector3(lerpf(-10.5, -17.0, f), 24.2 - f * f * 1.8, 0)
		var r := lerpf(1.9, 1.05, f) * (1.0 if i % 2 == 0 else 0.9)
		if i == n - 1:
			r = 1.3
		trunk.append([c, r, r * 0.95])
		tflex.append(f)
	k.rig(CK.HEAD_FLEX, Vector3(-10.5, 24.2, 0))
	k.loft("cr_skin", trunk, side, mag, 12, false, false, Vector3.UP, func(i: int, a: float) -> Color: return side.lerp(mag, float(i) / (n - 1)).lerp(yel, 0.25 * smoothstep(0.5, 1.0, sin(a))), tflex)
	var tip: Vector3 = trunk[n - 1][0]
	k.flex(1.0)
	k.blob("cr_mouth", tip + Vector3(-0.1, 0, 0), CK.aim(Vector3(-1, -0.3, 0), 0.95, 0.9, 0.3), MOUTH, 4, 10)
	for sg in [-1.0, 1.0]:
		k.ball("cr_glow", tip + Vector3(0.3, 0.7, 0.75 * sg), Vector3(0.28, 0.28, 0.28), Color(0.55, 1.0, 0.25), 4, 6)
	# mandible palps under the trunk
	for sg in [-1.0, 1.0]:
		k.flex(0.6)
		k.horn("cr_horn", [Vector3(-10.4, 22.4, 1.3 * sg), Vector3(-12.2, 21.4, 1.6 * sg), Vector3(-13.2, 21.0, 1.2 * sg)], 0.45, mag, CLAW, 5)
	# crest: long swept-back blade with serrations
	k.rig(CK.HEAD)
	k.flex(0.0)
	var crest := [[Vector3(-8.2, 29.9, 0), 0.9, 1.5], [Vector3(-4.0, 30.7, 0), 0.6, 1.4], [Vector3(0.0, 30.4, 0), 0.45, 1.0], [Vector3(3.4, 29.8, 0), 0.32, 0.65], [Vector3(6.8, 28.9, 0), 0.08, 0.1]]
	k.loft("cr_chitin", crest, red, side, 8, true, true, Vector3.UP, func(i: int, _a: float) -> Color: return red.lerp(side, float(i) / 4.0))
	for j in 5:
		var f := frame(crest, j)
		var b: Vector3 = f[0] + Vector3(0, f[5] * 0.8, 0)
		k.horn("cr_horn", [b, b + Vector3(1.2, 1.2 - j * 0.15, 0)], 0.3, yel, CREAM, 5)
	# hanging side fins (membranes, flutter)
	for sg in [-1.0, 1.0]:
		k.rig(CK.HEAD_FLEX, Vector3(-8.6, 28.6, 3.3 * sg))
		k.fan("cr_membrane", Vector3(-8.6, 28.6, 3.3 * sg), [Vector3(-9.3, 29.6, 6.8 * sg), Vector3(-8.9, 26.4, 6.4 * sg), Vector3(-8.3, 23.8, 5.4 * sg), Vector3(-7.7, 22.0, 4.2 * sg)], side, mag, 3, 0.12)
	# eyes
	k.rig(CK.HEAD)
	k.flex(0.0)
	for sg in [-1.0, 1.0]:
		k.eye(Vector3(-10.9, 26.9, 2.6 * sg), Vector3(-0.6, 0.15, 0.8 * sg), 1.0, Color(0.8, 1.0, 0.3), Color(0.1, 0.08, 0.08), true, red.darkened(0.2))


## TETE03: skull with a huge needle beak (grey with red bands) and a crown of quills (needle shooter).
static func tete03(k: CK) -> void:
	k.style(1, 0.04, {"spots": E(8), "spot_amt": 0.12}, 6.0)
	var side := E(13)
	var red := E(12)
	var grey := E(8)
	k.rig(CK.HEAD)
	k.flex(0.0)
	var skull := [
		[Vector3(-7.3, 21.2, 0), 2.1, 2.0], [Vector3(-6.6, 23.4, 0), 3.8, 3.4], [Vector3(-6.6, 26.0, 0), 4.7, 3.8],
		[Vector3(-7.3, 28.3, 0), 4.3, 3.1], [Vector3(-8.1, 29.8, 0), 2.6, 1.8], [Vector3(-8.5, 30.4, 0), 0.9, 0.6]]
	k.loft("cr_skin", skull, grey, red, 12, true, true, Vector3(-1, 0, 0), func(_i: int, a: float) -> Color:
		var c := cos(a)
		return red.lerp(side, smoothstep(0.1, 0.8, absf(c))).lerp(grey.lightened(0.1), smoothstep(0.5, 1.0, sin(a))))
	# upper beak (grey, red bands) + lower mandible (jaw)
	var ub := []
	var n := 9
	for i in n:
		var f := float(i) / (n - 1)
		ub.append([Vector3(lerpf(-9.6, -21.6, f), lerpf(25.6, 23.0, f), 0), lerpf(3.0, 0.08, pow(f, 0.75)), lerpf(2.5, 0.07, pow(f, 0.75))])
	k.loft("cr_chitin", ub, grey, grey, 12, false, true, Vector3.UP, func(i: int, a: float) -> Color:
		return (red if i % 3 == 1 else grey).lerp(grey.lightened(0.15), 0.3 * smoothstep(0.0, 1.0, sin(a))))
	for sg in [-1.0, 1.0]:
		k.blob("cr_mouth", Vector3(-12.2, 25.9, 1.1 * sg), CK.aim(Vector3(-1, 0, 0), 0.2, 0.18, 0.7), MOUTH.darkened(0.5), 3, 6)
	k.rig(CK.JAW, Vector3(-8.8, 23.4, 0))
	var lb := []
	for i in 7:
		var f := float(i) / 6.0
		lb.append([Vector3(lerpf(-9.0, -19.6, f), lerpf(23.4, 22.4, f), 0), lerpf(2.5, 0.08, pow(f, 0.8)), lerpf(1.2, 0.06, f)])
	k.loft("cr_chitin", lb, red, grey, 10, true, true, Vector3.UP)
	k.blob("cr_mouth", Vector3(-11.6, 23.8, 0), CK.aim(Vector3(-1, -0.1, 0), 1.5, 0.45, 2.6), MOUTH, 4, 10)
	# quill crown: bristles backwards (flex)
	var q := 0
	for row in 3:
		var cnt := 5 - row
		for j in cnt:
			var g := (float(j) / (cnt - 1) - 0.5) if cnt > 1 else 0.0
			var base := Vector3(-5.4 + row * 0.9, 29.2 - row * 2.6, g * (6.0 - row * 1.2))
			var d := Vector3(1.0, 0.55 - row * 0.3, g * 0.9).normalized()
			var l := 6.5 - row * 1.1 + (q % 2) * 0.8
			k.rig(CK.HEAD_FLEX, base)
			k.flex(0.0)
			k.horn("cr_horn", [base, base + d * l * 0.5 + Vector3(0, 0.3, 0), base + d * l], 0.36, red.darkened(0.1), CREAM, 5)
			q += 1
	# eyes
	k.rig(CK.HEAD)
	k.flex(0.0)
	for sg in [-1.0, 1.0]:
		k.eye(Vector3(-9.0, 27.1, 3.6 * sg), Vector3(-0.5, 0.1, 0.85 * sg), 1.2, Color(1.0, 0.62, 0.12), Color(0.1, 0.08, 0.06), false, side.darkened(0.25))


## TETE05: feline head with brown muzzle, fangs, whisker fins and a glowing tri-colour crest
## (cyan / green / blue, the fusion attack).
static func tete05(k: CK) -> void:
	k.style(1, 0.03, {"stripes": E(6).darkened(0.45), "stripe_freq": 0.55, "stripe_amt": 0.7}, 7.0)
	var red := E(12)
	var side := E(13)
	var yel := E(14)
	var brown := E(6)
	k.rig(CK.HEAD)
	k.flex(0.0)
	var skull := [
		[Vector3(-7.3, 21.3, 0), 2.1, 2.0], [Vector3(-8.6, 22.8, 0), 3.5, 2.9], [Vector3(-11.0, 23.6, 0), 4.4, 2.9],
		[Vector3(-14.0, 23.6, 0), 4.3, 2.7], [Vector3(-16.4, 23.0, 0), 3.4, 2.3], [Vector3(-18.4, 22.0, 0), 2.3, 1.7],
		[Vector3(-20.0, 21.4, 0), 1.4, 1.1], [Vector3(-20.6, 21.1, 0), 0.5, 0.4]]
	k.loft("cr_fur", skull, red, yel, 12, true, true, Vector3.UP, func(i: int, a: float) -> Color:
		var c := shade3(red, side.lerp(red, 0.4), yel).call(i, a) as Color
		return c.lerp(brown, smoothstep(4.0, 6.0, float(i))))
	k.blob("cr_eye", Vector3(-20.5, 21.9, 0), Basis(Vector3(0.7, 0, 0), Vector3(0, 0.55, 0), Vector3(0, 0, 0.9)), Color(0.08, 0.05, 0.05), 4, 8)
	# brow ridges
	for sg in [-1.0, 1.0]:
		k.blob("cr_fur", Vector3(-14.6, 25.4, 2.6 * sg), CK.aim(Vector3(-1, 0.1, 0.2 * sg), 1.4, 0.6, 2.2), red.darkened(0.1), 5, 8)
	# lower jaw with fangs
	k.rig(CK.JAW, Vector3(-9.5, 21.6, 0))
	k.loft("cr_fur", [[Vector3(-9.5, 21.1, 0), 2.6, 1.3], [Vector3(-13.0, 20.4, 0), 2.8, 1.2], [Vector3(-16.5, 20.1, 0), 2.0, 1.0], [Vector3(-19.2, 20.4, 0), 1.0, 0.6]], yel, yel.lerp(brown, 0.5), 12)
	k.blob("cr_mouth", Vector3(-15.2, 20.9, 0), Basis(Vector3(3.8, 0, 0), Vector3(0, 0.55, 0), Vector3(0, 0, 1.8)), MOUTH, 4, 10)
	for sg in [-1.0, 1.0]:
		k.horn("cr_horn", [Vector3(-18.2, 20.6, 0.8 * sg), Vector3(-18.4, 21.3, 0.8 * sg)], 0.22, CREAM, CREAM, 5)
	k.rig(CK.HEAD)
	for sg in [-1.0, 1.0]:
		k.horn("cr_horn", [Vector3(-18.5, 21.4, 0.9 * sg), Vector3(-18.6, 20.4, 0.95 * sg), Vector3(-18.4, 19.8, 0.9 * sg)], 0.3, CREAM, CREAM, 5)
	# whisker fins and filaments
	for sg in [-1.0, 1.0]:
		k.rig(CK.HEAD_FLEX, Vector3(-14.5, 23.3, 3.6 * sg))
		k.fan("cr_membrane", Vector3(-14.5, 23.3, 3.6 * sg), [Vector3(-17.6, 23.0, 7.2 * sg), Vector3(-15.6, 24.9, 9.2 * sg), Vector3(-12.6, 24.6, 8.6 * sg), Vector3(-12.2, 23.0, 6.8 * sg)], side, side.lerp(E(15), 0.3), 3, 0.12)
		for j in 3:
			var b := Vector3(-18.6, 21.9 - j * 0.3, 1.8 * sg)
			k.rig(CK.HEAD_FLEX, b)
			k.flex(0.0)
			k.horn("cr_horn", [b, b + Vector3(-1.0, 0.1, 2.0 * sg), b + Vector3(-1.2, -0.3 + j * 0.2, 4.4 * sg)], 0.12, CREAM, E(15), 4)
	# fusion crest: three lobes, glowing ribs
	var tops := [Vector3(-16.8, 28.6, 0), Vector3(-18.0, 32.0, 0), Vector3(-13.0, 34.2, 0), Vector3(-8.0, 33.0, 0), Vector3(-4.6, 27.2, 0)]
	var bases := [Vector3(-16.0, 25.6, 0), Vector3(-14.2, 26.1, 0), Vector3(-11.2, 26.2, 0), Vector3(-8.2, 25.6, 0), Vector3(-5.8, 24.6, 0)]
	var ccols := [Color(0.15, 0.78, 0.85), Color(0.15, 0.78, 0.85), Color(0.35, 0.85, 0.3), Color(0.25, 0.4, 0.95), Color(0.25, 0.4, 0.95)]   # EGA 11 / 10 / 9
	var grid := []
	var cols := []
	var flexes := []
	for r in 4:
		var f := r / 3.0
		var row := []
		var crow := []
		for j in 5:
			row.append((bases[j] as Vector3).lerp(tops[j], f))
			crow.append((ccols[j] as Color).darkened(0.35 - f * 0.25))
		grid.append(row)
		cols.append(crow)
		flexes.append(f)
	k.rig(CK.HEAD_FLEX, Vector3(-11.0, 26.0, 0))
	k.membrane("cr_membrane", grid, cols, 0.15, flexes)
	for j in 5:
		var pts := []
		for r in 4:
			pts.append(grid[r][j])
		k.flex(0.0)
		k.horn("cr_glow", pts, 0.26, (ccols[j] as Color), (ccols[j] as Color).lightened(0.25), 5, 0.08)
	# eyes
	k.rig(CK.HEAD)
	k.flex(0.0)
	for sg in [-1.0, 1.0]:
		k.eye(Vector3(-15.6, 24.4, 2.5 * sg), Vector3(-0.8, 0.15, 0.55 * sg), 0.95, Color(1.0, 0.55, 0.1), Color(0.1, 0.07, 0.05), true)


## TETE07: frog head: deep skull, wide mouth, pulsing throat sac, turret eyes, long forehead lance.
static func tete07(k: CK) -> void:
	k.style(1, 0.07, {"spots": E(5).darkened(0.2), "spot_amt": 0.2}, 8.0)
	var red := E(12)
	var side := E(13)
	var pale := E(7)
	k.rig(CK.HEAD)
	k.flex(0.0)
	var skull := [
		[Vector3(-7.3, 21.1, 0), 2.1, 2.0], [Vector3(-9.0, 21.5, 0), 3.7, 3.1], [Vector3(-11.5, 21.7, 0), 4.5, 3.8],
		[Vector3(-14.2, 21.4, 0), 4.5, 3.9], [Vector3(-16.4, 20.6, 0), 3.6, 3.1], [Vector3(-17.6, 19.8, 0), 2.1, 1.9],
		[Vector3(-18.1, 19.4, 0), 0.6, 0.6]]
	k.loft("cr_skin", skull, red, pale, 12, true, true, Vector3.UP, shade3(red, side, pale.lerp(side, 0.3)))
	# warts
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for j in 9:
		var i := rng.randi_range(1, 4)
		var f := frame(skull, i)
		var a := rng.randf_range(0.15, PI - 0.15)
		var p: Vector3 = f[0] + f[2] * cos(a) * f[4] * 0.97 + f[3] * sin(a) * f[5] * 0.97
		k.ball("cr_skin", p, Vector3.ONE * rng.randf_range(0.3, 0.55), side.lightened(0.15), 3, 5)
	# lower jaw + mouth
	k.rig(CK.JAW, Vector3(-9.2, 19.4, 0))
	k.loft("cr_skin", [[Vector3(-9.4, 18.6, 0), 3.6, 1.8], [Vector3(-12.6, 17.6, 0), 4.3, 1.9], [Vector3(-15.8, 17.4, 0), 3.5, 1.5], [Vector3(-17.6, 18.0, 0), 1.6, 0.9], [Vector3(-18.1, 18.4, 0), 0.4, 0.3]], side, pale, 14)
	k.blob("cr_mouth", Vector3(-14.0, 18.7, 0), Basis(Vector3(3.8, 0, 0), Vector3(0, 0.6, 0), Vector3(0, 0, 3.6)), MOUTH, 4, 12)
	# throat sac (pulses with breathing / swells when attacking)
	k.rig(CK.HEAD_PULSE, Vector3(-11.5, 16.4, 0))
	k.flex(1.0)
	k.ball("cr_membrane", Vector3(-11.8, 15.3, 0), Vector3(3.2, 2.2, 3.4), pale.lerp(E(13), 0.55).lerp(E(12), 0.2), 6, 12)
	# turret eyes
	k.rig(CK.HEAD)
	k.flex(0.0)
	for sg in [-1.0, 1.0]:
		k.ball("cr_skin", Vector3(-12.6, 24.2, 3.1 * sg), Vector3(1.9, 1.7, 1.8), side, 6, 10)
		k.eye(Vector3(-12.9, 25.3, 3.3 * sg), Vector3(-0.35, 0.45, 0.8 * sg), 1.35, Color(1.0, 0.82, 0.2), Color(0.12, 0.1, 0.05), false)
		# horizontal pupil bar
		k.blob("cr_eye", Vector3(-12.9, 25.3, 3.3 * sg) + Vector3(-0.35, 0.45, 0.8 * sg).normalized() * 1.24, CK.aim(Vector3(-0.35, 0.45, 0.8 * sg), 0.7, 0.14, 0.08), Color(0.02, 0.02, 0.02), 3, 8)
	# forehead lance (grey horn with red base, spiral ridges)
	var lance := []
	var n := 10
	for i in n:
		var f := float(i) / (n - 1)
		lance.append(Vector3(lerpf(-15.0, -31.2, f), 23.4 + sin(f * PI * 0.9) * 1.4 + f * 0.2, 0))
	k.horn("cr_horn", lance, 1.6, red.darkened(0.1), pale, 8, 0.05)
	for i in range(1, n - 2):
		k.blob("cr_horn", lance[i], CK.aim(lance[i + 1] - lance[i], 1.6 * (1.0 - float(i) / n) * 0.95, 1.6 * (1.0 - float(i) / n) * 0.95, 0.35), E(8), 3, 8)


## TETE09: broad armoured dome, ivory spiral unicorn horn, two lateral bone horns, spider eye clusters,
## chelicerae and glowing spinnerets (web attack).
static func tete09(k: CK) -> void:
	k.style(1, 0.03, {"spots": E(5), "spot_amt": 0.06}, 9.0)
	var top := E(13).darkened(0.15)
	var side := E(12).darkened(0.1)
	var yel := E(14)
	var bone := E(15).lerp(CREAM, 0.5)
	k.rig(CK.HEAD)
	k.flex(0.0)
	collar(k, Vector3(-7.6, 24.5, 0), 3.4, side)
	var dome := [
		[Vector3(4.6, 29.4, 0), 1.2, 1.0], [Vector3(3.0, 29.0, 0), 5.5, 3.6], [Vector3(0.0, 28.6, 0), 8.3, 4.9],
		[Vector3(-4.0, 28.3, 0), 9.6, 5.9], [Vector3(-8.0, 28.1, 0), 9.8, 6.3], [Vector3(-12.0, 27.8, 0), 8.6, 5.8],
		[Vector3(-15.0, 27.3, 0), 6.4, 4.6], [Vector3(-17.0, 26.8, 0), 3.6, 3.0], [Vector3(-18.2, 26.5, 0), 1.0, 1.0]]
	k.loft("cr_skin", dome, top, side, 14, true, true, Vector3.UP, shade3(top, side, yel.lerp(side, 0.5)))
	# segmented carapace: overlapping arched bands over the top half (pill-bug armour)
	for i in range(1, 8):
		var f := frame(dome, i)
		var band := (top if i % 2 == 0 else top.lerp(side, 0.35)).darkened(0.12)
		k.blob("cr_chitin", f[0] + f[3] * f[5] * 0.36, Basis(f[2] * f[4] * 1.05, f[3] * f[5] * 0.78, f[1] * 1.9), band.darkened(0.12 * (i % 2)), 4, 9)
	# midline ridge
	for j in 4:
		var f := frame(dome, int(j * 1.3 + 2.4))
		var b: Vector3 = f[0] + f[3] * f[5] * 0.96
		k.horn("cr_horn", [b, b + Vector3(0.9, 1.6 - absf(j - 2.5) * 0.25, 0)], 0.75, side.darkened(0.2), bone, 5)
	# yellow face plate
	k.blob("cr_chitin", Vector3(-17.2, 26.8, 0), Basis(Vector3(1.4, 0, 0), Vector3(0, 2.6, 0), Vector3(0, 0, 3.2)), yel, 4, 8)
	# spiral horn
	var hs := []
	var n := 9
	for i in n:
		var f := float(i) / (n - 1)
		var r := lerpf(1.8, 0.05, pow(f, 0.85)) * (1.0 if i % 2 == 0 else 0.86)
		hs.append([Vector3(lerpf(-17.0, -27.0, f), lerpf(27.4, 26.2, f), 0), r, r])
	k.loft("cr_horn", hs, bone, bone, 8, true, true, Vector3.UP, func(i: int, _a: float) -> Color: return bone.darkened(0.12 * float(i % 2)).lerp(yel, 0.15 * float(i % 2)))
	# lateral horns (white bone)
	for sg in [-1.0, 1.0]:
		k.horn("cr_horn", [Vector3(-8.5, 30.6, 8.4 * sg), Vector3(-8.9, 33.6, 11.2 * sg), Vector3(-9.2, 36.6, 12.6 * sg), Vector3(-9.8, 39.0, 11.8 * sg)], 1.7, side, bone, 6)
		k.horn("cr_horn", [Vector3(-8.2, 29.0, 9.0 * sg), Vector3(-8.6, 30.6, 12.6 * sg), Vector3(-9.2, 31.8, 15.4 * sg)], 1.1, side, bone, 5)
	# eyes: main pair + spider clusters
	for sg in [-1.0, 1.0]:
		k.eye(Vector3(-15.6, 28.4, 4.1 * sg), Vector3(-0.8, 0.1, 0.55 * sg), 1.0, Color(0.85, 0.75, 1.0), Color(0.05, 0.04, 0.06), false)
		# spider cluster: small glossy red beads (light: the head was the heaviest part, ~2.8k tris)
		for e in [[Vector3(-14.2, 31.2, 5.9), 0.55], [Vector3(-12.3, 32.4, 7.1), 0.5], [Vector3(-15.8, 30.6, 3.2), 0.45]]:
			var p: Vector3 = e[0]
			p.z *= sg
			k.ball("cr_glow", p, Vector3.ONE * float(e[1]), Color(1.0, 0.18, 0.1), 3, 6)
	# chelicerae (jaw) + spinnerets
	k.rig(CK.JAW, Vector3(-13.6, 23.8, 0))
	for sg in [-1.0, 1.0]:
		k.ball("cr_chitin", Vector3(-14.6, 23.6, 1.9 * sg), Vector3(1.3, 1.2, 1.1), side.darkened(0.2), 5, 8)
		k.horn("cr_horn", [Vector3(-15.2, 23.4, 1.9 * sg), Vector3(-17.2, 22.4, 1.5 * sg), Vector3(-18.2, 20.8, 0.7 * sg)], 0.7, E(8), CLAW, 6)
	k.rig(CK.HEAD)
	for sg in [-1.0, 1.0]:
		k.ball("cr_glow", Vector3(-12.0, 22.4, 1.2 * sg), Vector3(0.55, 0.45, 0.55), Color(0.85, 0.95, 1.0), 4, 8)


## TETE11: hammerhead: wide flat plate with eyes at the tips, ridge, yellow chin, flame glands.
static func tete11(k: CK) -> void:
	k.style(1, 0.03, {"spots": E(6).darkened(0.3), "spot_amt": 0.15}, 10.0)
	var brown := E(6)
	var top := E(13)
	var red := E(12)
	var yel := E(14)
	k.rig(CK.HEAD)
	k.flex(0.0)
	collar(k, Vector3(-8.0, 23.6, 0), 3.0, red)
	var plate := []
	# wide plate whose middle rises into the sloped roof of the original (ridge block over the plate)
	for z in [-10.9, -10.2, -8.0, -6.0, -4.0, -2.0, 0.0, 2.0, 4.0, 6.0, 8.0, 10.2, 10.9]:
		var az := absf(z)
		var hump := maxf(0.0, 1.0 - (az / 7.0) * (az / 7.0))
		var rs := 5.4 - az * az * 0.012
		var ru := 1.5 + 1.7 * hump
		if az > 10.5:
			rs = 1.2
			ru = 0.7
		elif az > 10.0:
			rs = 2.8
			ru = 1.2
		plate.append([Vector3(-8.0 + az * az * 0.018, 24.3 + 0.9 * hump - az * az * 0.008, z), rs, ru])
	k.loft("cr_skin", plate, top, brown, 14, true, true, Vector3.UP, func(_i: int, a: float) -> Color:
		var s := sin(a)
		var c := cos(a)
		var base := brown.lerp(top, smoothstep(-0.2, 0.6, s))
		return base.lerp(brown.darkened(0.1), smoothstep(0.7, 1.0, absf(c)) * 0.6))
	# ridge
	k.loft("cr_chitin", [[Vector3(-1.4, 27.6, 0), 0.4, 0.3], [Vector3(-3.4, 28.3, 0), 1.0, 0.6], [Vector3(-6.5, 28.5, 0), 1.2, 0.7], [Vector3(-9.8, 27.9, 0), 1.0, 0.55], [Vector3(-12.0, 26.9, 0), 0.4, 0.3]], red, top, 10, true, true)
	for sg in [-1.0, 1.0]:
		k.blob("cr_mouth", Vector3(-12.3, 26.2, 1.2 * sg), CK.aim(Vector3(-1, 0.5, 0), 0.3, 0.2, 0.6), MOUTH.darkened(0.5), 3, 6)
	# serrated front edge
	for z in [-8.0, -5.5, -3.0, 3.0, 5.5, 8.0]:
		var b := Vector3(-13.0 + absf(z) * absf(z) * 0.018, 24.2, z)
		k.horn("cr_horn", [b, b + Vector3(-1.1, -0.2, 0)], 0.35, brown, CLAW, 5)
	# eye stalks
	for sg in [-1.0, 1.0]:
		k.ball("cr_skin", Vector3(-6.2, 24.4, 10.3 * sg), Vector3(2.0, 1.7, 1.4), brown, 6, 10)
		k.eye(Vector3(-6.6, 24.8, 10.9 * sg), Vector3(-0.35, 0.25, 0.9 * sg), 1.3, Color(1.0, 0.35, 0.05), Color(0.08, 0.05, 0.03), true)
	# flame glands (glowing ducts under the front edge)
	for z in [-6.5, -3.0, 3.0, 6.5]:
		k.blob("cr_glow", Vector3(-12.2 + absf(z) * absf(z) * 0.018, 23.2, z), Basis(Vector3(0.45, 0, 0), Vector3(0, 0.3, 0), Vector3(0, 0, 1.2)), Color(1.0, 0.45, 0.08), 4, 8)
	# chin / jaw (yellow underside)
	k.rig(CK.JAW, Vector3(-8.6, 23.0, 0))
	k.loft("cr_skin", [[Vector3(-8.4, 22.6, 0), 3.0, 1.2], [Vector3(-10.8, 22.0, 0), 3.2, 1.2], [Vector3(-12.8, 22.1, 0), 2.2, 0.9], [Vector3(-13.6, 22.4, 0), 0.6, 0.3]], brown, yel, 12)
	k.blob("cr_mouth", Vector3(-11.4, 22.9, 0), Basis(Vector3(2.4, 0, 0), Vector3(0, 0.45, 0), Vector3(0, 0, 2.6)), MOUTH, 4, 10)


# ------------------------------------------------------------------ locomotion

## PATTES01: two digitigrade walking legs (light red thighs, grey feet, three clawed toes).
static func pattes01(k: CK) -> void:
	k.style(1, 0.05, {"stripes": E(12).darkened(0.35), "stripe_freq": 0.45, "stripe_amt": 0.5}, 11.0)
	var red := E(12)
	var grey := E(8)
	for sg in [-1.0, 1.0]:
		var H := hip(sg)
		var K := Vector3(-1.8, 6.8, 7.3 * sg)
		var A := Vector3(1.4, 2.8, 7.4 * sg)
		var F := Vector3(0.1, 0.9, 7.4 * sg)
		k.rig(CK.LEG)
		k.flex(0.0)
		k.ball("cr_scales", H, Vector3(HIP_CAP, HIP_CAP, HIP_CAP * 0.9), red, 5, 10)
		k.loft("cr_scales", [[H + Vector3(0, -0.4, 0.4 * sg), 2.0, 2.2], [Vector3(-0.8, 9.6, 7.0 * sg), 1.9, 2.1], [Vector3(-1.5, 7.8, 7.25 * sg), 1.4, 1.5], [K, 1.1, 1.1]],
			red, red.darkened(0.25), 10, false, true, Vector3(-1, 0, 0))
		# shin, ankle, foot
		k.rig(CK.SHIN, K)
		k.ball("cr_scales", K, Vector3.ONE * 1.15, red.darkened(0.1), 4, 8)
		k.horn("cr_horn", [K + Vector3(0.6, 0.2, 0), K + Vector3(1.8, 0.9, 0)], 0.4, grey, CLAW, 5)
		k.loft("cr_scales", [[K, 1.0, 1.0], [Vector3(-0.2, 4.8, 7.35 * sg), 0.95, 0.9], [A, 0.72, 0.72]], red.lerp(grey, 0.5), grey, 10, false, false, Vector3(-1, 0, 0), func(i: int, _a: float) -> Color: return red.lerp(grey, 0.3 + i * 0.35))
		k.ball("cr_scales", A, Vector3.ONE * 0.78, grey, 4, 6)
		k.loft("cr_scales", [[A, 0.7, 0.7], [(A + F) * 0.5, 0.62, 0.6], [F, 0.7, 0.55]], grey, grey.darkened(0.2), 10, false, false, Vector3(-1, 0, 0))
		k.ball("cr_skin", F + Vector3(0, -0.2, 0), Vector3(1.1, 0.55, 1.0), grey.darkened(0.15), 4, 8)
		for dz in [-0.9, 0.0, 0.9]:
			var r0 := F + Vector3(-0.5, -0.1, dz * 0.6)
			var tip := F + Vector3(-3.0, -0.45, dz * 1.7)
			var mid := r0.lerp(tip, 0.5) + Vector3(0, 0.35, 0)
			k.style(0, 0.0, {}, 11.0)
			k.loft("cr_scales", [[r0, 0.45, 0.4], [mid, 0.36, 0.33], [tip, 0.26, 0.24]], grey, grey.darkened(0.2), 6, false, false, Vector3.UP)
			k.style(1, 0.05, {"stripes": E(12).darkened(0.35), "stripe_freq": 0.45, "stripe_amt": 0.5}, 11.0)
			k.horn("cr_horn", [tip, tip + Vector3(-0.8, -0.1, dz * 0.25), tip + Vector3(-1.2, -0.45, dz * 0.3)], 0.25, CLAW, CLAW, 5)
		k.horn("cr_horn", [F + Vector3(0.6, 0, 0), F + Vector3(1.8, -0.4, 0)], 0.3, grey, CLAW, 5)


## PIEDSA: hopping legs, knees high above the back (grasshopper), spiny grey shins, long feet with
## coloured toe pads (the original's grey / yellow / cyan / magenta / green feet).
static func piedsa(k: CK) -> void:
	k.style(1, 0.05, {"stripes": E(12).darkened(0.35), "stripe_freq": 0.4, "stripe_amt": 0.5}, 12.0)
	var red := E(12)
	var grey := E(8)
	var pads := [E(14), E(3), E(13), E(10)]
	for sg in [-1.0, 1.0]:
		var H := Vector3(0, HIP_Y, HIP_Z * sg)
		var K := Vector3(3.2, 20.5, 12.0 * sg)
		var A := Vector3(6.6, 3.4, 10.7 * sg)
		k.rig(CK.HOP_THIGH)
		k.flex(0.0)
		k.ball("cr_scales", H, Vector3(HIP_CAP, HIP_CAP, HIP_CAP * 0.9), red, 5, 10)
		k.loft("cr_scales", [[H + Vector3(0.2, 0.3, 0.4 * sg), 2.1, 2.2], [Vector3(1.2, 15.2, 9.0 * sg), 2.7, 2.6], [Vector3(2.3, 18.2, 10.8 * sg), 2.1, 2.0], [Vector3(3.0, 20.1, 11.7 * sg), 1.4, 1.4]],
			red, red.lerp(E(13), 0.4), 12, false, true, Vector3(-1, 0, 0))
		# muscle stripes on the thigh
		k.loft("cr_skin", [[Vector3(0.9, 14.4, 8.9 * sg), 0.5, 0.3], [Vector3(1.7, 16.8, 10.4 * sg), 0.6, 0.35], [Vector3(2.5, 18.8, 11.6 * sg), 0.3, 0.2]], red.darkened(0.35), red.darkened(0.35), 6)
		k.rig(CK.HOP_SHIN, K)
		k.ball("cr_scales", K, Vector3.ONE * 1.4, red.darkened(0.1), 5, 8)
		k.horn("cr_horn", [K + Vector3(0.4, 0.6, 0), K + Vector3(1.6, 2.2, 0.3 * sg), K + Vector3(2.2, 3.0, 0.4 * sg)], 0.45, grey, CLAW, 5)
		var shin := [[K, 1.2, 1.2], [Vector3(4.4, 15.0, 11.6 * sg), 1.05, 1.0], [Vector3(5.6, 9.5, 11.1 * sg), 0.9, 0.85], [A, 0.75, 0.7]]
		k.loft("cr_chitin", shin, grey, grey.darkened(0.2), 8, false, false, Vector3(-1, 0, 0), func(i: int, _a: float) -> Color: return red.darkened(0.1).lerp(grey, minf(1.0, i * 0.6)))
		for j in 4:
			var f := 0.22 + j * 0.18
			var p: Vector3 = K.lerp(A, f) + Vector3(0.75, 0, 0)
			k.horn("cr_horn", [p, p + Vector3(1.1, -0.9, 0)], 0.22, grey, red, 4)
		k.ball("cr_scales", A, Vector3.ONE * 0.8, grey, 4, 6)
		# long foot + four toes with coloured pads
		var heel := Vector3(6.4, 0.9, 10.6 * sg)
		var ball_ := Vector3(1.4, 0.8, 10.3 * sg)
		k.loft("cr_scales", [[A, 0.75, 0.7], [heel, 0.9, 0.55], [heel.lerp(ball_, 0.5), 1.2, 0.5], [ball_, 1.4, 0.5]], grey, grey.darkened(0.25), 8, false, true, Vector3.UP)
		for t in 4:
			var dz := (t - 1.5) * 1.1
			var r0 := ball_ + Vector3(-0.3, 0, dz * 0.5)
			var tip := ball_ + Vector3(-2.8, -0.2, dz * 1.3)
			k.loft("cr_scales", [[r0, 0.35, 0.3], [tip, 0.28, 0.25]], grey, grey, 6, false, false)
			k.ball("cr_chitin", tip + Vector3(-0.3, -0.05, 0), Vector3(0.6, 0.35, 0.55), pads[t], 3, 7)


## AILES02: membranous wings (yellow inner membrane, light magenta tips, glowing eye spots) on a
## shoulder cap at each hip socket. Flap about X; the tip lags (flex = span fraction).
static func ailes02(k: CK) -> void:
	k.style(1, 0.0, {}, 13.0)
	var yel := E(14)
	var mag := E(13)
	for sg in [-1.0, 1.0]:
		var R := Vector3(0, 12.8, 6.4 * sg)
		k.rig(CK.WING, R)
		k.flex(0.0)
		k.ball("cr_scales", Vector3(0, 12.4, 6.5 * sg), Vector3(2.6, 2.0, 1.9), yel.darkened(0.2), 6, 10)
		# leading-edge arm: shoulder -> elbow -> wrist -> tip
		var lead := [R + Vector3(-1.4, 0.4, 0.4 * sg), Vector3(-4.4, 17.2, 13.2 * sg), Vector3(-2.2, 22.2, 17.4 * sg), Vector3(0.0, 24.4, 19.8 * sg)]
		var trail := [Vector3(5.4, 12.4, 6.2 * sg), Vector3(5.0, 14.6, 9.8 * sg), Vector3(5.4, 17.8, 14.0 * sg), Vector3(4.2, 20.8, 17.6 * sg), Vector3(0.0, 24.4, 19.8 * sg)]
		var stations := 9
		var grid := []
		var cols := []
		var flexes := []
		for si in stations:
			var s := float(si) / (stations - 1)
			var L := _poly_at(lead, s)
			var T := _poly_at(trail, s)
			# scalloped trailing edge between the finger struts
			var scallop := 0.22 * absf(sin(s * PI * 3.0))
			T = T.lerp(L, scallop)
			var row := []
			var crow := []
			for c in 4:
				var g := c / 3.0
				var p := L.lerp(T, g)
				p.y -= sin(g * PI) * 0.6 * (0.3 + s)   # camber
				row.append(p)
				crow.append(yel.lerp(mag, smoothstep(0.45, 0.8, s + g * 0.15)).lerp(yel.lightened(0.2), 0.15 * (1.0 - g)))
			grid.append(row)
			cols.append(crow)
			flexes.append(s)
		k.membrane("cr_membrane", grid, cols, 0.12, flexes)
		# arm bones and finger struts follow the membrane flex
		var arm := []
		var aflex := []
		for si in stations:
			arm.append([grid[si][0], lerpf(0.9, 0.2, float(si) / (stations - 1)), lerpf(0.9, 0.2, float(si) / (stations - 1))])
			aflex.append(float(si) / (stations - 1))
		k.loft("cr_horn", arm, mag.darkened(0.2), mag.darkened(0.3), 8, true, true, Vector3.UP, Callable(), aflex)
		for si in [2, 4, 6]:
			var pts := []
			var fl := []
			for c in 4:
				pts.append([grid[si][c], 0.35 - c * 0.07, 0.35 - c * 0.07])
				fl.append(float(si) / (stations - 1))
			k.loft("cr_horn", pts, mag.darkened(0.25), mag.darkened(0.25), 6, false, true, Vector3.UP, Callable(), fl)
		# glowing eye spots on the outer membrane
		for e in [[5, 1.5, 1.1], [7, 1.3, 0.7]]:
			var si: int = e[0]
			var p: Vector3 = (grid[si][1] as Vector3).lerp(grid[si][2], 0.5)
			var nrm: Vector3 = ((grid[si][2] - grid[si][0]) as Vector3).cross(grid[si + 1][1] - grid[si - 1][1]).normalized()
			k.flex(float(si) / (stations - 1))
			for side_ in [1.0, -1.0]:
				k.blob("cr_glow", p + nrm * 0.1 * side_, CK.aim(nrm, e[2], e[2], 0.06), Color(0.35, 0.9, 1.0), 3, 10)
				k.blob("cr_skin", p + nrm * 0.12 * side_, CK.aim(nrm, e[2] * 0.4, e[2] * 0.4, 0.07), Color(0.05, 0.04, 0.08), 3, 8)


static func _poly_at(pts: Array, s: float) -> Vector3:
	var total := 0.0
	var lens := []
	for i in pts.size() - 1:
		var l: float = (pts[i + 1] - pts[i]).length()
		lens.append(l)
		total += l
	var d := s * total
	for i in lens.size():
		if d <= lens[i] or i == lens.size() - 1:
			return (pts[i] as Vector3).lerp(pts[i + 1], clampf(d / maxf(lens[i], 1e-5), 0.0, 1.0))
		d -= lens[i]
	return pts[pts.size() - 1]
