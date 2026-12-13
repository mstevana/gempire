extends RefCounted
## Characters and machines (FORMEC01, the human NPC hover-pod, is in models_formec.gd):
## ROBOT (the Logimec tracked guard robot, gun on the left, faces -Z).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")

const MODELS := {
	"ROBOT": "robot",
	"MALCOUT": "malcout",
}


# =====================================================================================================
# ROBOT: Logimec tracked guard robot, 1.56 m. EGA: tracks/skirt 8, side armour 5, waist 2/4, body 4 (top),
# 1 (front/back), 2 (sides), antennae 15, gun on the left shoulder pointing -Z.
static func robot(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var dark := Parts.ega(8).lerp(Color(0.25, 0.25, 0.27), 0.4)
	var mag := Parts.ega(5).lerp(Color(0.45, 0.3, 0.42), 0.35)
	var red := Parts.ega(4).lerp(Color(0.55, 0.22, 0.18), 0.25)
	var blue := Parts.ega(1).lerp(Color(0.2, 0.26, 0.42), 0.3)
	var green := Parts.ega(2).lerp(Color(0.25, 0.36, 0.25), 0.35)
	# ---- track units
	for s in [-1.0, 1.0]:
		var x: float = s * 0.4
		k.push_tint(Color(0.1, 0.1, 0.1))
		k.box("rubber", Vector3(x, 0.15, 0), Vector3(0.22, 0.26, 1.02), 0.1)
		k.pop_tint()
		# track grousers
		k.push_tint(Color(0.2, 0.2, 0.2))
		for i in 16:
			var z := -0.5 + i * (1.0 / 15.0)
			k.box("steel", Vector3(x, 0.018, z), Vector3(0.23, 0.03, 0.03), 0.004)
			k.box("steel", Vector3(x, 0.282, z), Vector3(0.23, 0.03, 0.03), 0.004)
		k.pop_tint()
		# road wheels
		k.push_tint(Parts.STEEL.darkened(0.2))
		for z in [-0.36, -0.12, 0.12, 0.36]:
			k.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(x + s * 0.115, 0.15, z)))
			k.cyl("steel", Vector3(0, -0.02, 0), 0.08, 0.08, 0.04, 12)
			k.pop()
		k.pop_tint()
		# side armour skirt (EGA 5)
		k.push_tint(mag)
		k.push(Transform3D(Basis(Vector3.FORWARD, s * 0.12), Vector3(x + s * 0.16, 0.28, 0)))
		k.box("paint_panel", Vector3.ZERO, Vector3(0.04, 0.2, 1.1), 0.015)
		k.pop()
		k.pop_tint()
		Parts.bolts(k, Vector3(x + s * 0.19, 0.3, -0.45), Vector3(x + s * 0.19, 0.3, 0.45), 6, 0.012)
	# ---- hull between the tracks
	k.push_tint(dark)
	k.box("paint_panel", Vector3(0, 0.3, 0.0), Vector3(0.62, 0.2, 1.0), 0.04)
	Parts.hexa(k, "paint", [Vector3(-0.44, 0.38, -0.5), Vector3(0.44, 0.38, -0.5), Vector3(0.44, 0.38, 0.5), Vector3(-0.44, 0.38, 0.5),
		Vector3(-0.2, 0.62, -0.2), Vector3(0.2, 0.62, -0.2), Vector3(0.2, 0.62, 0.26), Vector3(-0.2, 0.62, 0.26)], 0.0)
	k.pop_tint()
	# front sensor bar and headlights
	k.push_tint(Color(0.12, 0.12, 0.12))
	k.box("rubber", Vector3(0, 0.34, -0.52), Vector3(0.5, 0.08, 0.04), 0.01)
	k.pop_tint()
	k.push_tint(Parts.COLD_LIGHT)
	for x in [-0.18, 0.18]:
		k.box("glow", Vector3(x, 0.34, -0.545), Vector3(0.08, 0.03, 0.01))
	k.pop_tint()
	# ---- waist turret ring (EGA 2 / 4 faces in the original)
	k.push_tint(green.darkened(0.15))
	k.cyl("paint", Vector3(0, 0.6, 0.03), 0.26, 0.24, 0.1, 20)
	k.pop_tint()
	k.push_tint(Parts.STEEL)
	k.cyl("steel", Vector3(0, 0.7, 0.03), 0.2, 0.2, 0.08, 20)
	k.pop_tint()
	k.push_tint(red.darkened(0.1))
	k.cyl("paint", Vector3(0, 0.76, 0.03), 0.3, 0.36, 0.06, 20)
	k.pop_tint()
	# ---- upper body: wide armoured shoulders (0.94 m) narrowing to the top deck (1.25 m)
	var bl := [Vector3(-0.66, 0.84, -0.25), Vector3(0.66, 0.84, -0.25), Vector3(0.66, 0.84, 0.48), Vector3(-0.66, 0.84, 0.48)]
	var mid := [Vector3(-0.69, 0.96, -0.27), Vector3(0.69, 0.96, -0.27), Vector3(0.69, 0.96, 0.5), Vector3(-0.69, 0.96, 0.5)]
	var top := [Vector3(-0.44, 1.24, -0.25), Vector3(0.44, 1.24, -0.25), Vector3(0.44, 1.24, 0.38), Vector3(-0.44, 1.24, 0.38)]
	k.push_tint(dark)
	Parts.hexa(k, "paint_panel", [Vector3(-0.38, 0.8, -0.25), Vector3(0.31, 0.8, -0.25), Vector3(0.31, 0.8, 0.38), Vector3(-0.38, 0.8, 0.38),
		bl[0], bl[1], bl[2], bl[3]], 0.0)
	k.pop_tint()
	# lower shoulder skirt band
	k.push_tint(green)
	Parts.hexa(k, "paint_panel", [bl[0], bl[1], bl[2], bl[3], mid[0], mid[1], mid[2], mid[3]], 0.0)
	k.pop_tint()
	# main torso: front/back EGA 1, sides EGA 4, top EGA 4
	var faces := [[0, 1, blue], [1, 2, red], [2, 3, blue], [3, 0, red]]
	var ctr := Vector3(0, 1.1, 0.12)
	for f in faces:
		var i: int = f[0]
		var j: int = f[1]
		k.push_tint(f[2])
		k.tri_out("paint_panel", mid[i], mid[j], top[j], ctr, 0.0)
		k.tri_out("paint_panel", mid[i], top[j], top[i], ctr, 0.0)
		k.pop_tint()
	k.push_tint(red.darkened(0.1))
	k.poly("paint_panel", [top[3], top[2], top[1], top[0]])
	k.pop_tint()
	# edge beads on the torso corners
	k.push_tint(Parts.DARK_STEEL)
	for i in 4:
		k.beam("paint", mid[i], top[i], 0.05, 0.05, 0.012)
		k.beam("paint", mid[i], mid[(i + 1) % 4], 0.05, 0.05, 0.012)
	k.pop_tint()
	# front sensor visor + armour vents
	k.push_tint(Color(0.05, 0.05, 0.06))
	k.push(Transform3D(Basis(Vector3.RIGHT, -0.1), Vector3(0, 1.1, -0.265)))
	k.box("plastic", Vector3.ZERO, Vector3(0.6, 0.1, 0.03), 0.02)
	k.pop()
	k.pop_tint()
	k.push_tint(Color(1.0, 0.15, 0.1))
	k.push(Transform3D(Basis(Vector3.RIGHT, -0.1), Vector3(0, 1.1, -0.283)))
	k.box("glow", Vector3(0.12, 0, 0), Vector3(0.14, 0.025, 0.005))
	k.pop()
	k.pop_tint()
	# top deck sensor mast + antennae (EGA 15 lines)
	k.push_tint(Parts.DARK_STEEL)
	k.box("paint", Vector3(0, 1.28, 0.05), Vector3(0.36, 0.08, 0.3), 0.02)
	k.cyl("steel", Vector3(0, 1.32, 0.05), 0.07, 0.06, 0.1, 12)
	k.pop_tint()
	k.push_tint(Color(0.1, 0.1, 0.1))
	k.sphere("plastic", Vector3(0, 1.46, 0.05), Vector3(0.1, 0.06, 0.1), 6, 12)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.2, 0.1))
	k.box("glow", Vector3(0, 1.46, -0.045), Vector3(0.06, 0.015, 0.01))
	k.pop_tint()
	k.push_tint(Parts.ega(15).darkened(0.3))
	k.rod("steel", Vector3(0.4, 1.24, -0.22), Vector3(0.2, 1.62, -0.06), 0.008, 5)
	k.rod("steel", Vector3(-0.42, 1.24, -0.2), Vector3(-0.26, 1.6, -0.06), 0.008, 5)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.8, 0.2))
	k.sphere("glow", Vector3(0.2, 1.63, -0.06), Vector3.ONE * 0.015, 3, 6)
	k.sphere("glow", Vector3(-0.26, 1.61, -0.06), Vector3.ONE * 0.015, 3, 6)
	k.pop_tint()
	# ---- gun pod on the left shoulder, barrel along -Z (original line at x=-0.69, y=0.94)
	var gp := Vector3(-0.72, 0.96, -0.1)
	k.push_tint(Parts.DARK_STEEL)
	k.box("paint", gp + Vector3(0, 0.02, 0.1), Vector3(0.16, 0.18, 0.42), 0.03)
	k.pop_tint()
	k.push_tint(Color(0.2, 0.2, 0.22))
	k.rod("steel", gp + Vector3(0, 0.0, -0.1), gp + Vector3(0, 0.0, -0.6), 0.03, 10)
	k.rod("steel", gp + Vector3(0, 0.0, -0.3), gp + Vector3(0, 0.0, -0.45), 0.045, 10)
	k.pop_tint()
	k.push_tint(Color(0.02, 0.02, 0.02))
	k.disc("rubber", gp + Vector3(0, 0, -0.6), 0.02, 8, false)
	k.pop_tint()
	k.push_tint(Parts.HAZARD)
	k.box("paint", gp + Vector3(0, 0.115, 0.1), Vector3(0.14, 0.01, 0.2), 0.0)
	k.pop_tint()
	# right shoulder: sensor pod with lamp
	k.push_tint(Parts.DARK_STEEL)
	k.box("paint", Vector3(0.68, 1.0, 0.0), Vector3(0.14, 0.14, 0.24), 0.03)
	k.pop_tint()
	k.push_tint(Parts.COLD_LIGHT)
	k.box("glow", Vector3(0.68, 1.0, -0.125), Vector3(0.08, 0.06, 0.01))
	k.pop_tint()
	# hazard markings and unit number
	k.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.52)))
	Parts.hazard_strip(k, -0.3, 0.42, 0.6, 0.06, 0.0, 0.06)
	k.pop()
	# leftover detail pass (2026-10-03): battle wear in a separate short-range "Fine" mesh (the main mesh is left
	# as it was: the GROTTE mural bakes it as a bas-relief): mud caked on the skirts and tracks, blaster scorches,
	# rust and oil runs, scratched paint, stencilled unit numbers, a bolted repair plate, a loose cable to the gun
	var f := MeshKit.new()
	var Decor := load("res://scripts/art/models_decor.gd")
	var mud := Color(0.3, 0.26, 0.2)
	for s in [-1.0, 1.0]:
		var sb := Basis(Vector3.FORWARD, s * 0.12)
		var nrm: Vector3 = sb * Vector3(s, 0, 0)
		f.push(PropKit.plane_xf(Vector3(s * 0.56, 0.28, 0) + nrm * 0.021, Vector3(0, 0, -s), nrm))
		f.push_tint(mud)
		for i in 7:
			var x := rng.randf_range(-0.5, 0.5)
			PropKit.blotch(f, "grimy", x, -0.06, rng.randf_range(0.05, 0.12), rng, mud.darkened(rng.randf() * 0.3), 0.0, 0.5)
		f.pop_tint()
		PropKit.scratches(f, rng, 0.0, 0.02, 1.0, 0.14, 8, 0.002, Color(0.6, 0.55, 0.55))
		PropKit.scorch(f, rng.randf_range(-0.3, 0.3), 0.03, 0.06, rng, PropKit.SOOT, 0.003)
		f.pop()
		# mud on the track tops
		f.push_tint(mud)
		for i in 5:
			f.sphere("grimy", Vector3(s * 0.4 + rng.randf_range(-0.08, 0.08), 0.3, rng.randf_range(-0.45, 0.45)), Vector3(rng.randf_range(0.04, 0.09), 0.012, rng.randf_range(0.05, 0.12)), 3, 6)
		f.pop_tint()
	# torso faces (front / back blue, sides red): scorches, rust and soot runs, scratches; numbers on the sides
	var faces2 := [[0, 1], [1, 2], [2, 3], [3, 0]]
	for fi in 4:
		var i: int = faces2[fi][0]
		var j: int = faces2[fi][1]
		var pts := [mid[i], mid[j], top[j], top[i]]
		var n := ((mid[j] as Vector3) - (mid[i] as Vector3)).cross((top[j] as Vector3) - (mid[i] as Vector3)).normalized()
		if n.dot(((mid[i] as Vector3) + (top[j] as Vector3)) * 0.5 - ctr) < 0.0:
			n = -n
		var col: Color = blue if fi % 2 == 0 else red
		var xf: Transform3D = Decor._cap_frame(pts, n)
		var poly: PackedVector2Array = Decor._cap_poly(xf, pts)
		f.push(xf)
		for si in 2:
			var p := Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.08, 0.08))
			if fi == 0 and absf(p.x) < 0.33:
				p.x = 0.45 * signf(p.x + 0.001)
			Decor._decal(f, "soot", poly, Decor._blob(rng, p, 0.06, 0.05, 9), PropKit.SOOT.lerp(col, 0.25), 0.003, col, p)
		for si in 3:
			var top2 := Vector2(rng.randf_range(-0.4, 0.4), 0.16)
			Decor._decal(f, "grimy", poly, Decor._run(top2, rng.randf_range(0.02, 0.05), rng.randf_range(0.1, 0.25), rng), col.lerp(ArchKit.RUST if si % 2 else PropKit.SOOT, 0.6), 0.004)
		PropKit.scratches(f, rng, rng.randf_range(-0.2, 0.2), 0.0, 0.35, 0.15, 4, 0.0045, col.lerp(Color(0.55, 0.53, 0.5), 0.35), 0.003)
		if fi % 2 == 1:
			PropKit.digits(f, "%02d" % (7 + fi), 0.0, 0.0, 0.1, PropKit.STENCIL, 0.005)
			PropKit.patch(f, 0.24, -0.04, 0.12, 0.1, PropKit.mute(red.darkened(0.2), 0.3), 0.0, "grimy", 4)
		f.pop()
	# oil running from the hull's front sensor bar, soot on the gun pod, a loose cable from the gun to the torso
	f.push(PropKit.plane_xf(Vector3(0, 0.3, -0.501), Vector3.LEFT, Vector3.FORWARD))
	for i in 3:
		PropKit.streak(f, rng.randf_range(-0.25, 0.25), 0.02, 0.035, rng.randf_range(0.08, 0.14), PropKit.OIL, 0.002)
	f.pop()
	f.push_tint(PropKit.SOOT)
	f.cyl("soot", gp + Vector3(0, 0, -0.62), 0.034, 0.03, 0.015, 10)
	f.pop_tint()
	ArchKit.cable(f, gp + Vector3(0.05, -0.06, 0.25), Vector3(-0.5, 0.86, 0.35), 0.06, 0.012)
	return {"visibility_end": 200.0, "detail_extras": [ArchKit.fine(f, rng, 60.0)]}


# =====================================================================================================
# MALCOUT: the Malkout, the hive mind's avatar: a floating organic head (1.25 - 1.94 m) with a proboscis to -Z
# (EGA 6), a pink / light-red body (12 / 13) with pale yellow (14) markings, side membranes and a luminous crest (9/10/11).
static func malcout(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var body := Parts.ega(12).lerp(Color(0.62, 0.36, 0.34), 0.35)
	var pink := Parts.ega(13).lerp(Color(0.66, 0.42, 0.6), 0.35)
	var yellow := Parts.ega(14).lerp(Color(0.8, 0.7, 0.4), 0.3)
	var c := Vector3(0, 1.55, 0.1)
	# lobed cranium
	k.push_tint(body)
	k.sphere("organic_glow", c, Vector3(0.3, 0.26, 0.38), 10, 16)
	k.pop_tint()
	for i in 5:
		var a := -0.9 + i * 0.45
		k.push_tint(body.lerp(pink, 0.3 + 0.1 * i))
		k.sphere("organic", c + Vector3(sin(a) * 0.14, 0.14 + 0.04 * cos(a * 2.0), cos(a) * 0.06 + 0.08), Vector3(0.14, 0.12, 0.2), 6, 10)
		k.pop_tint()
	# face markings
	k.push_tint(yellow)
	for s in [-1.0, 1.0]:
		k.sphere("chitin", c + Vector3(s * 0.15, 0.02, -0.28), Vector3(0.07, 0.04, 0.05), 5, 8)
	k.pop_tint()
	k.push_tint(Color(0.2, 1.0, 0.8))
	for s in [-1.0, 1.0]:
		k.sphere("glow", c + Vector3(s * 0.15, 0.03, -0.315), Vector3.ONE * 0.022, 4, 8)
	k.pop_tint()
	# proboscis / snout pointing -Z (EGA 6), segmented
	var sn := []
	var sr := []
	for i in 8:
		var t := float(i) / 7.0
		sn.append(c + Vector3(0, -0.2 - 0.12 * t * t, -0.25 - 0.25 * t))
		sr.append(lerpf(0.11, 0.035, t) * (1.0 + 0.12 * sin(t * 20.0)))
	k.push_tint(Parts.ega(6).lerp(Color(0.5, 0.35, 0.25), 0.3))
	k.tube("organic", sn, sr, 10, true)
	k.pop_tint()
	# side membranes (EGA 13) spread to +-0.56 m
	for s in [-1.0, 1.0]:
		var root := c + Vector3(s * 0.25, -0.08, -0.05)
		var pts := []
		var ws := []
		for i in 7:
			var t := float(i) / 6.0
			pts.append(root + Vector3(s * 0.34 * t, 0.06 * sin(t * PI) - 0.03 * t, -0.12 * t))
			ws.append(0.28 * sin(PI * pow(t, 0.7)) + 0.02)
		const Flora := preload("res://scripts/art/models_flora.gd")
		Flora.ribbon(k, "foliage_glow", pts, ws, Vector3.FORWARD, pink.darkened(0.2), pink.lightened(0.15), 0.1, 0.3, 1.0)
	# crest: three luminous fins (EGA 11 / 10 / 9)
	var fins := [[Vector3(0, 0.26, -0.3), Parts.ega(11)], [Vector3(0, 0.36, 0.0), Parts.ega(10)], [Vector3(0, 0.3, 0.28), Parts.ega(9)]]
	for f in fins:
		var p: Vector3 = f[0]
		var col: Color = f[1]
		k.push_tint(col.lerp(Color(0.5, 0.8, 0.8), 0.2))
		k.tri("foliage_glow", c + Vector3(0, 0.12, p.z - 0.1), c + p + Vector3(0, 0.02, 0), c + Vector3(0, 0.12, p.z + 0.12))
		k.tri("foliage_glow", c + Vector3(0, 0.12, p.z - 0.1), c + Vector3(0, 0.12, p.z + 0.12), c + p + Vector3(0, 0.02, 0))
		k.pop_tint()
	# dangling tendrils below (the entity floats; these reach down towards the ground)
	for i in 9:
		var a := i * TAU / 9 + rng.randf() * 0.3
		var r := rng.randf_range(0.08, 0.2)
		var top := c + Vector3(cos(a) * r, -0.2, sin(a) * r + 0.05)
		var pts := [top]
		var rad := [0.025]
		var fl := [0.2]
		for j in range(1, 7):
			var t := float(j) / 6.0
			pts.append(top + Vector3(cos(a) * 0.08 * t + sin(t * 5.0 + a) * 0.04, -0.7 * t * rng.randf_range(0.7, 1.0), sin(a) * 0.08 * t))
			rad.append(lerpf(0.025, 0.004, t))
			fl.append(0.2 + 0.8 * t)
		k.push_tint(body.lerp(yellow, 0.2))
		k.tube("foliage_glow", pts, rad, 5, false, fl)
		k.pop_tint()
	var extras := []
	var l := OmniLight3D.new()
	l.name = "Aura"
	l.position = c
	l.light_color = Color(1.0, 0.55, 0.6)
	l.light_energy = 0.8
	l.omni_range = 3.0
	extras.append(l)
	return {"visibility_end": 200.0, "extras": extras}
