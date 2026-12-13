extends RefCounted
## AGE art group 4: props, pickups, markers and small scenery (art/README.md "AGE art (group 4)").
## Every builder follows the original model's shape, footprint and proportions (origin, axes, scale as the
## blockout; the root keeps the blockout = collision), gritty and dirty, with the colours of the original's
## palette indices (AgeG4Kit.pal: the model's level CLT) muted.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Kit := preload("res://scripts/art/age/age_g4_kit.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const Flora := preload("res://scripts/art/models_flora.gd")

const MODELS := {
	"SAPIN": "sapin",
	"PIGEON": "pigeon",
	"PISTOFRO": "pistofro",
	"PROJECT": "project",
	"RADIO": "radio",
	"RECHENER": "rechener",
	"RECHVIE": "rechvie",
	"SPHERO": "sphero",
	"TELEPOR": "telepor",
	"TNT": "tnt",
	"TNT2": "tnt2",
	"TNT3": "tnt3",
	"TRACEUR": "traceur",
	"TRIBLAN": "triblan",
	"TRIBLU": "triblu",
	"TRIVER": "triver",
	"REPERE": "repere",
	"STAND02": "stand02",
	"TOURN01": "tourn01",
	"TERMITE": "termite",
	"PYRAM01": "pyram01",
	"PYRAM02": "pyram02",
	"POIREAU": "poireau",
	"POTO2": "poto2",
	"POTO3": "poto3",
	"QUARTZ": "quartz",
	"ROCHE": "roche",
}


# =====================================================================================================
# SAPIN (M4_00, 23 trees on the desert island): a 2.5 m wind-blasted conifer on the original's tiers: four root
# flares to a trunk at 0.62 m (EGA-like 4/5/6 browns), a drooping lower skirt flaring to 0.88 m at 0.81 m (8,
# the darkest), a middle tier narrowing to 1.25 m (9) and the spire to 2.5 m (10). Dry olive-brown needle
# sprays, dead grey twigs, broken stubs, resin runs, a sand mound with needle litter and two fallen cones.
static func sapin(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M4_00"
	var bark := Kit.mpal(5, L, 0.45).lerp(Color(0.3, 0.24, 0.18), 0.5)
	var bark_d := bark.darkened(0.35)
	var n_dark := Kit.mpal(8, L).lerp(Color(0.13, 0.15, 0.09), 0.85)
	var n_mid := Kit.mpal(9, L, 0.3).lerp(Color(0.22, 0.24, 0.12), 0.55)
	var n_top := Kit.mpal(10, L, 0.3).lerp(Color(0.33, 0.32, 0.16), 0.5)
	var dry := Color(0.45, 0.36, 0.2)
	var dead := Color(0.42, 0.4, 0.36)
	var f := Kit.kit()
	# sand mound + litter
	k.push_tint(Color(0.62, 0.52, 0.38))
	k.lathe("rock", [Vector2(0.85, 0.0), Vector2(0.65, 0.05), Vector2(0.35, 0.1), Vector2(0.12, 0.13)], 14, true)
	k.pop_tint()
	Kit.skirt(f, rng, Vector3.ZERO, 0.9, 0.9, Color(0.4, 0.3, 0.18), 0.25)
	# trunk: flared foot (the original's four root faces), tapering to the spire
	var tp := [Vector3(0, 0.0, 0), Vector3(0.01, 0.3, 0.0), Vector3(-0.01, 0.7, 0.01), Vector3(0.0, 1.2, 0.0), Vector3(0.01, 1.8, 0.0), Vector3(0.0, 2.45, 0.0)]
	Flora.stem(k, tp, [0.16, 0.1, 0.085, 0.065, 0.04, 0.008], bark, "organic", 9, 0.12)
	for i in 4:
		var a := PI * 0.25 + i * PI * 0.5 + rng.randf_range(-0.2, 0.2)
		var d := Vector3(cos(a), 0, sin(a))
		Flora.stem(k, [Vector3(0, 0.32, 0) + d * 0.03, d * 0.22 + Vector3(0, 0.12, 0), d * 0.42 + Vector3(0, 0.03, 0), d * 0.55 + Vector3(0, -0.02, 0)], [0.07, 0.055, 0.035, 0.015], bark_d, "organic", 7, 0.0)
	# bark plates / resin runs on the trunk
	for i in 6:
		var a := rng.randf() * TAU
		var y := rng.randf_range(0.15, 0.6)
		var d := Vector3(cos(a), 0, sin(a))
		f.push_tint(Color(0.55, 0.4, 0.14) if i % 2 == 0 else bark_d.darkened(0.2))
		f.box("organic", d * 0.095 + Vector3(0, y, 0), Vector3(0.03, rng.randf_range(0.06, 0.14), 0.012), 0.004)
		f.pop_tint()
	# tiers of drooping needle sprays: [y_base, radius, droop, count, colour, length]
	var tiers := [
		[0.66, 0.9, 0.55, 11, n_dark, 0.78],
		[0.82, 0.82, 0.45, 10, n_dark.lerp(n_mid, 0.4), 0.72],
		[1.0, 0.7, 0.35, 9, n_mid, 0.6],
		[1.2, 0.58, 0.3, 9, n_mid.lerp(n_top, 0.4), 0.5],
		[1.45, 0.44, 0.25, 8, n_top, 0.4],
		[1.7, 0.32, 0.2, 7, n_top, 0.3],
		[1.95, 0.2, 0.15, 6, n_top.lerp(dry, 0.25), 0.2],
		[2.2, 0.11, 0.1, 5, n_top.lerp(dry, 0.35), 0.12],
	]
	for ti in tiers.size():
		var t: Array = tiers[ti]
		var y: float = t[0]
		var r: float = t[1]
		for j in int(t[3] * 1.15):
			var a := TAU * (j + rng.randf_range(-0.25, 0.25)) / int(t[3] * 1.15) + ti * 0.37
			var d := Vector3(cos(a), 0, sin(a))
			var len: float = t[5] * rng.randf_range(0.8, 1.1)
			if rng.randf() < 0.12 and ti < 5:
				# a dead branch: bare grey twig with side spurs
				var p0 := d * 0.05 + Vector3(0, y, 0)
				var p1 := p0 + d * len * 0.6 + Vector3(0, -0.02, 0)
				var p2 := p0 + d * len + Vector3(0, -0.1, 0)
				f.push_tint(dead)
				f.tube("organic", [p0, p1, p2], [0.016, 0.01, 0.003], 5, true)
				var side := d.cross(Vector3.UP)
				f.tube("organic", [p1, p1 + (d + side * 0.8).normalized() * 0.16 + Vector3(0, 0.03, 0)], [0.007, 0.002], 4, true)
				f.pop_tint()
				continue
			var col: Color = t[4]
			col = col.lerp(dry, rng.randf_range(0.0, 0.35))
			var c1 := col.lerp(dry, 0.45)
			# branch twig under the spray
			k.push_tint(bark_d)
			k.tube("organic", [d * 0.04 + Vector3(0, y, 0), d * len * 0.55 + Vector3(0, y - t[2] * 0.12, 0), d * len * 0.9 + Vector3(0, y - t[2] * 0.35, 0)], [0.018, 0.01, 0.003], 5, true, [0.0, 0.3, 0.6])
			k.pop_tint()
			Flora.leaf(k, d * 0.04 + Vector3(0, y + 0.02, 0), d, len, r * 0.5, 0.12, t[2], col, c1, 6, "foliage", 0.55, 0.05)
			# a second, shorter spray crossing it
			var d2 := d.rotated(Vector3.UP, rng.randf_range(-0.35, 0.35))
			Flora.leaf(k, d2 * 0.04 + Vector3(0, y + 0.06, 0), d2, len * 0.75, r * 0.36, 0.2, t[2] * 0.8, col.darkened(0.08), c1, 5, "foliage", 0.6, 0.05)
	# broken stubs, a lightning-split scar on the windward side
	for i in 4:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var y := rng.randf_range(0.45, 1.6)
		f.push_tint(dead.darkened(0.15))
		f.rod("organic", d * 0.05 + Vector3(0, y, 0), d * 0.16 + Vector3(0, y + 0.03, 0), 0.014, 5, true, 0.006)
		f.pop_tint()
	f.push_tint(Color(0.62, 0.55, 0.42))
	f.box("organic", Vector3(0.0, 0.42, -0.085), Vector3(0.025, 0.28, 0.01), 0.003)
	f.pop_tint()
	# fallen cones and needle litter
	for i in 3:
		var p := Vector3(rng.randf_range(-0.6, 0.6), 0.06, rng.randf_range(-0.6, 0.6))
		f.push_tint(Color(0.38, 0.27, 0.15))
		f.sphere("organic", p, Vector3(0.03, 0.025, 0.045), 4, 6)
		f.pop_tint()
	for i in 14:
		var p := Vector3(rng.randf_range(-0.75, 0.75), 0.09, rng.randf_range(-0.75, 0.75))
		if p.length() < 0.2:
			continue
		f.push_tint(dry.darkened(rng.randf_range(0.0, 0.4)))
		var a := rng.randf() * TAU
		f.quad("foliage", p + Vector3(cos(a), 0, sin(a)) * 0.05, p + Vector3(cos(a + 0.2), 0.003, sin(a + 0.2)) * 0.05 + Vector3(0.004, 0, 0), p - Vector3(cos(a), 0, sin(a)) * 0.05 + Vector3(0.004, 0, 0), p - Vector3(cos(a), 0, sin(a)) * 0.05, -1.0)
		f.pop_tint()
	return {"visibility_end": 150.0, "detail_extras": [Kit.fine(f, "SAPIN", 50.0)]}


# ----------------------------------------------------------------------------------------------- helpers

## Plane frame on the XY plane facing +Z (or -Z when flip): for decals on vertical plates.
static func _pz(c: Vector3, flip := false) -> Transform3D:
	return PropKit.plane_xf(c, Vector3.LEFT if flip else Vector3.RIGHT, Vector3.FORWARD if flip else Vector3.BACK)


## Plane frame on the YZ plane facing +X (or -X when flip).
static func _px(c: Vector3, flip := false) -> Transform3D:
	return PropKit.plane_xf(c, Vector3.BACK if flip else Vector3.FORWARD, Vector3.LEFT if flip else Vector3.RIGHT)


## Plane frame on a horizontal face facing up, X along +X.
static func _py(c: Vector3) -> Transform3D:
	return PropKit.plane_xf(c, Vector3.RIGHT, Vector3.UP)


## Octahedral mine (TNT family): faceted shell, raised facet plates, an equator band in hazard paint with
## sensor lenses, contact horns at the six tips, rust blooms. c = centre, r = half extents.
static func _mine(k: MeshKit, f: MeshKit, rng: RandomNumberGenerator, c: Vector3, r: Vector3, col: Color, glow: Color) -> void:
	var tips := [Vector3(0, r.y, 0), Vector3(0, -r.y, 0), Vector3(r.x, 0, 0), Vector3(-r.x, 0, 0), Vector3(0, 0, r.z), Vector3(0, 0, -r.z)]
	var shell := 0.78
	var ring := [tips[2] * shell, tips[4] * shell, tips[3] * shell, tips[5] * shell]
	for sy in [0, 1]:
		var ytip: Vector3 = tips[sy] * shell
		for i in 4:
			var a: Vector3 = ring[i]
			var b: Vector3 = ring[(i + 1) % 4]
			k.push_tint(col)
			k.tri_out("hull", c + ytip, c + a, c + b, c, 0.0)
			k.pop_tint()
			# raised facet plate with a bolt
			var m := (ytip + a + b) / 3.0
			var n := (a - ytip).cross(b - ytip).normalized()
			if n.dot(m) < 0.0:
				n = -n
			k.push_tint(col.darkened(0.2))
			k.tri_out("grimy", c + m.lerp(ytip, 0.55) + n * 0.006, c + m.lerp(a, 0.55) + n * 0.006, c + m.lerp(b, 0.55) + n * 0.006, c)
			k.pop_tint()
			PropKit.bolt_row(f, c + m + n * 0.01, c + m + n * 0.011, 1, 0.014)
	# equator band (hazard yellow), sensor lenses in it
	var er := Vector2(r.x, r.z) * shell * 0.55
	k.push_tint(PropKit.mute(Parts.HAZARD, 0.35))
	k.push(Transform3D(Basis.from_scale(Vector3(er.x, 1, er.y)), c))
	k.lathe("grimy", [Vector2(1.0, -0.03), Vector2(1.08, -0.012), Vector2(1.08, 0.012), Vector2(1.0, 0.03)], 16, true)
	k.pop()
	k.pop_tint()
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var p := c + Vector3(cos(a) * er.x * 1.08, 0, sin(a) * er.y * 1.08)
		Kit.lamp(f, p, (p - c).normalized(), glow, 0.016, "glow_blink")
	# contact horns at the tips
	for t in tips:
		var tv: Vector3 = t
		k.push_tint(Kit.GUNMETAL)
		k.rod("steel", c + tv * shell * 0.92, c + tv * 0.97, 0.02, 8, true, 0.011)
		k.pop_tint()
		k.push_tint(Color(0.6, 0.45, 0.22))
		k.rod("steel", c + tv * 0.97, c + tv, 0.011, 6, true, 0.005)
		k.pop_tint()
	for i in 7:
		var a := rng.randf() * TAU
		var p := c + Vector3(cos(a) * r.x * 0.36, rng.randf_range(-0.25, 0.25) * r.y, sin(a) * r.z * 0.36)
		f.push_tint(Kit.RUST.lerp(col, 0.25))
		f.sphere("rust", p, Vector3(0.022, 0.018, 0.022), 2, 5)
		f.pop_tint()


# =====================================================================================================
# PIGEON (M1_00, by each PORTAIL1 gate, 0.62 m up): the original's vertical diamond (0.75 x 0.5 m, a gradient
# fill framed in green, both sides drawn) = the gate's emblem / call plate: an armoured diamond plate on a short
# post, green edge light strips, a stylised bird glyph in relief (the name), a call grille and lamp, a conduit
# down the post, grime, rust runs and scratches on both faces.
static func pigeon(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M1_00"
	var plate := Kit.mpal(210, L, 0.45).lerp(Color(0.35, 0.37, 0.42), 0.5)
	var green := Kit.pal(2, L).lerp(Color(0.4, 1.0, 0.5), 0.3)
	var f := Kit.kit()
	var d := [Vector3(0.375, 0, 0), Vector3(0, 0.25, 0), Vector3(-0.375, 0, 0), Vector3(0, -0.25, 0)]
	k.push_tint(Kit.GUNMETAL)
	k.box("grimy", Vector3(0, -0.43, 0), Vector3(0.07, 0.4, 0.07), 0.01)
	k.box("grimy", Vector3(0, -0.615, 0), Vector3(0.2, 0.02, 0.2), 0.005)
	k.pop_tint()
	PropKit.bolt_row(f, Vector3(-0.07, -0.6, -0.07), Vector3(0.07, -0.6, 0.07), 2, 0.016)
	Kit.skirt(f, rng, Vector3(0, -0.625, 0), 0.14, 0.14, Kit.DIRT, 0.12)
	k.push_tint(plate)
	var front := []
	var back := []
	for p in d:
		front.append(p + Vector3(0, 0, -0.025))
		back.append(p + Vector3(0, 0, 0.025))
	k.poly("hull", [front[0], front[3], front[2], front[1]])
	k.poly("hull", [back[0], back[1], back[2], back[3]])
	k.pop_tint()
	k.push_tint(Kit.GUNMETAL.darkened(0.1))
	for i in 4:
		var a: Vector3 = d[i]
		var b: Vector3 = d[(i + 1) % 4]
		k.beam("grimy", a * 1.02, b * 1.02, 0.035, 0.06, 0.008, Vector3.BACK)
	k.pop_tint()
	k.push_tint(green)
	for zs in [-1.0, 1.0]:
		for i in 4:
			var a: Vector3 = d[i] * 0.86
			var b: Vector3 = d[(i + 1) % 4] * 0.86
			k.beam("glow_soft", a + Vector3(0, 0, zs * 0.03), b + Vector3(0, 0, zs * 0.03), 0.012, 0.004, 0.0, Vector3.BACK)
	k.pop_tint()
	for zs in [-1.0, 1.0]:
		k.push(_pz(Vector3(0, 0, zs * 0.027), zs < 0.0))
		k.push_tint(plate.lightened(0.18))
		k.poly("grimy", [Vector3(-0.17, 0.05, 0.004), Vector3(-0.02, -0.02, 0.004), Vector3(-0.01, 0.02, 0.004)])
		k.poly("grimy", [Vector3(0.17, 0.05, 0.004), Vector3(0.01, 0.02, 0.004), Vector3(0.02, -0.02, 0.004)])
		k.box("grimy", Vector3(0, 0.0, 0.006), Vector3(0.035, 0.09, 0.008), 0.004)
		k.pop_tint()
		k.pop()
		f.push(_pz(Vector3(0, 0, zs * 0.027), zs < 0.0))
		Kit.weather(f, rng, 0.3, 0.2, plate, 0.003, 0.6)
		f.pop()
	f.push(_pz(Vector3(0, 0, -0.027), true))
	PropKit.grille(f, 0.0, -0.13, 0.14, 0.04, 0.002)
	PropKit.led(f, 0.0, 0.14, Color(1.0, 0.6, 0.2), 0.016, 0.002, "glow_blink")
	f.pop()
	Kit.cable(f, Vector3(0.04, -0.2, 0.03), Vector3(0.05, -0.62, 0.05), 0.012, 0.02)
	return {"visibility_end": 90.0, "no_shadow": true, "detail_extras": [Kit.fine(f, "PIGEON", 35.0)]}


# =====================================================================================================
# PISTOFRO (the freeze pistol, item 817): a cryo pistol on the original's wedge: the receiver widening back to
# a cryo tank (0.62 m across, the original's rear face), the stubby barrel at +X with frost rings, two frost
# prongs sweeping forward past the muzzle (the original's side fins to x 0.62), a dorsal vent fin, the grip
# below; a frosted coolant window glowing ice blue, hoses, LEDs, scuffed black / blue / brown paint.
static func pistofro(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M4_00"
	var body := Kit.mpal(10, L, 0.3).lerp(Color(0.3, 0.29, 0.28), 0.4)
	var dark := Color(0.1, 0.1, 0.11)
	var blue := Kit.pal(3, L).lerp(Color(0.25, 0.4, 0.7), 0.5)
	var ice := Color(0.55, 0.85, 1.0)
	var f := Kit.kit()
	k.push_tint(body)
	Parts.hexa(k, "hull", [Vector3(-0.5, 0.125, -0.3), Vector3(0.19, 0.13, -0.12), Vector3(0.19, 0.13, 0.12), Vector3(-0.5, 0.125, 0.3),
		Vector3(-0.5, 0.25, -0.3), Vector3(0.19, 0.25, -0.12), Vector3(0.19, 0.25, 0.12), Vector3(-0.5, 0.25, 0.3)], 1.0)
	k.pop_tint()
	k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-0.43, 0.2, 0)))
	k.push_tint(blue)
	k.cyl("hull", Vector3(0, -0.33, 0), 0.085, 0.085, 0.66, 14)
	k.pop_tint()
	k.push_tint(Kit.GUNMETAL)
	for zz in [-0.3, -0.12, 0.12, 0.3]:
		k.cyl("steel", Vector3(0, zz - 0.012, 0), 0.093, 0.093, 0.024, 14)
	k.pop_tint()
	k.pop()
	k.push_tint(ice)
	k.box("glow_soft", Vector3(-0.43, 0.2, 0.0), Vector3(0.05, 0.035, 0.2))
	k.pop_tint()
	k.box("grimy_glass", Vector3(-0.43, 0.2, 0), Vector3(0.12, 0.13, 0.22), 0.01)
	k.push(Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3(0.15, 0.19, 0)))
	k.push_tint(dark)
	k.cyl("steel", Vector3.ZERO, 0.05, 0.045, 0.32, 12)
	k.pop_tint()
	k.push_tint(blue.lightened(0.1))
	for i in 4:
		k.cyl("steel", Vector3(0, 0.08 + i * 0.055, 0), 0.062, 0.062, 0.018, 12)
	k.pop_tint()
	k.push_tint(ice)
	k.disc("glow", Vector3(0, 0.322, 0), 0.03, 10, true)
	k.pop_tint()
	k.pop()
	for zs in [-1.0, 1.0]:
		k.push_tint(body.darkened(0.15))
		var fin := [Vector3(-0.5, 0.25, zs * 0.31), Vector3(-0.25, 0.14, zs * 0.25), Vector3(0.0, 0.2, zs * 0.25), Vector3(0.625, 0.25, zs * 0.31)]
		if zs < 0.0:
			fin.reverse()
		Kit.slab(k, "hull", fin, 0.02)
		k.pop_tint()
		k.push_tint(ice)
		k.beam("glow_soft", Vector3(-0.1, 0.255, zs * 0.3), Vector3(0.55, 0.255, zs * 0.31), 0.01, 0.006)
		k.pop_tint()
		for i in 3:
			f.push_tint(Color(0.8, 0.92, 1.0))
			f.sphere("chitin", Vector3(0.45 + i * 0.05, 0.26, zs * 0.31), Vector3(0.015, 0.01, 0.012), 2, 5)
			f.pop_tint()
	k.push_tint(blue.darkened(0.2))
	Kit.slab(k, "hull", [Vector3(-0.3, 0.25, -0.015), Vector3(0.02, 0.25, -0.015), Vector3(-0.125, 0.438, -0.015), Vector3(-0.2, 0.42, -0.015)], 0.03)
	k.pop_tint()
	k.push(Transform3D(Basis(Vector3.BACK, -0.25), Vector3(-0.25, 0.07, 0)))
	k.push_tint(dark)
	k.box("rubber", Vector3.ZERO, Vector3(0.085, 0.15, 0.08), 0.02)
	k.pop_tint()
	k.pop()
	k.push_tint(Kit.GUNMETAL)
	k.tube("steel", [Vector3(-0.2, 0.125, 0), Vector3(-0.12, 0.05, 0), Vector3(-0.06, 0.08, 0), Vector3(-0.05, 0.125, 0)], [0.008, 0.008, 0.008, 0.008], 6, false)
	k.box("steel", Vector3(-0.14, 0.1, 0), Vector3(0.015, 0.04, 0.012))
	k.pop_tint()
	for zs in [-1.0, 1.0]:
		PropKit.hose(f, [Vector3(-0.38, 0.27, zs * 0.06), Vector3(-0.1, 0.29, zs * 0.08), Vector3(0.12, 0.25, zs * 0.05)], 0.011, Color(0.12, 0.13, 0.16), 0.025)
	f.push(_py(Vector3(-0.2, 0.252, 0.0)))
	for i in 3:
		PropKit.led(f, -0.1 + i * 0.04, 0.12, ice if i < 2 else Color(0.2, 0.25, 0.3), 0.01, 0.0, "glow")
	PropKit.digits(f, "817", 0.05, -0.06, 0.035, PropKit.STENCIL, 0.001)
	PropKit.scratches(f, rng, 0.15, 0.0, 0.3, 0.15, 6, 0.002)
	f.pop()
	return {"visibility_end": 70.0, "no_shadow": true, "detail_extras": [Kit.fine(f, "PISTOFRO", 25.0)]}


# =====================================================================================================
# PROJECT (the original's red projectile line, 0.375 m long at 0.31 m): a bolt of red light: a white-hot core,
# a red glow sleeve and an additive halo (shot look, no shadow).
static func project(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var red := Color(1.0, 0.18, 0.1)
	k.push(Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3(-0.19, 0.312, 0)))
	k.push_tint(Color(1.0, 0.9, 0.8))
	k.lathe("glow", [Vector2(0.0, 0.0), Vector2(0.012, 0.03), Vector2(0.014, 0.3), Vector2(0.0, 0.375)], 10, true)
	k.pop_tint()
	k.push_tint(red)
	k.lathe("glow_soft", [Vector2(0.0, -0.02), Vector2(0.028, 0.04), Vector2(0.032, 0.3), Vector2(0.0, 0.4)], 12, true)
	k.pop_tint()
	k.push_tint(red.darkened(0.2))
	k.lathe("laser", [Vector2(0.0, -0.12), Vector2(0.06, 0.05), Vector2(0.07, 0.3), Vector2(0.0, 0.45)], 12, true)
	k.pop_tint()
	k.pop()
	return {"visibility_end": 120.0, "no_shadow": true, "lods": false}


# =====================================================================================================
# RADIO (item 839): a battered field transceiver on the original: a flared skid base (0.375 -> 0.625 m), the
# ridged casing whose roof slopes to a ridge (the original's tent faces, y 0.19), the loop antenna (rhombus
# to 0.62 m) on an insulated mast and the red whip / handle; speaker grille, dials, an amber band display, a
# handset on a coiled cord, bolts, dents, scuffs and rust.
static func radio(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M4_00"
	var base := Kit.mpal(4, L, 0.4).lerp(Color(0.3, 0.26, 0.2), 0.4)
	var casing := Kit.mpal(7, L, 0.45).lerp(Color(0.5, 0.45, 0.3), 0.45)
	var roof := Kit.mpal(6, L, 0.4).lerp(Color(0.42, 0.35, 0.25), 0.4)
	var blue := Kit.pal(3, L).lerp(Color(0.2, 0.25, 0.4), 0.55)
	var red := Kit.pal(1, L).lerp(Color(0.5, 0.15, 0.1), 0.5)
	var f := Kit.kit()
	# skid base: frustum from 0.375 square at the ground to 0.625 at 0.0625
	k.push_tint(base)
	Parts.hexa(k, "hull", [Vector3(-0.19, 0, -0.19), Vector3(0.19, 0, -0.19), Vector3(0.19, 0, 0.19), Vector3(-0.19, 0, 0.19),
		Vector3(-0.31, 0.0625, -0.31), Vector3(0.31, 0.0625, -0.31), Vector3(0.31, 0.0625, 0.31), Vector3(-0.31, 0.0625, 0.31)], 1.0)
	k.pop_tint()
	k.push_tint(Color(0.1, 0.1, 0.1))
	for zs in [-0.24, 0.24]:
		k.box("rubber", Vector3(0, 0.07, zs), Vector3(0.6, 0.02, 0.05), 0.006)
	k.pop_tint()
	# casing: roofed box, ridge along Z (-0.25 .. 0.19) at y 0.19, eaves at 0.0625 + 0.06
	var y0 := 0.0625
	var ye := 0.13
	k.push_tint(casing)
	k.box("hull", Vector3(0, (y0 + ye) * 0.5, -0.03), Vector3(0.54, ye - y0, 0.5), 0.01)
	k.pop_tint()
	k.push_tint(roof)
	for xs in [-1.0, 1.0]:
		var pts := [Vector3(xs * 0.28, ye, -0.29), Vector3(xs * 0.28, ye, 0.23), Vector3(0, 0.2, 0.19), Vector3(0, 0.2, -0.25)]
		if xs < 0.0:
			pts.reverse()
		Kit.slab(k, "grimy", pts, 0.015)
	k.pop_tint()
	k.push_tint(casing.darkened(0.1))
	k.tri_out("hull", Vector3(-0.28, ye, -0.29), Vector3(0.28, ye, -0.29), Vector3(0, 0.2, -0.25), Vector3(0, 0.1, 0))
	k.tri_out("hull", Vector3(-0.28, ye, 0.23), Vector3(0.28, ye, 0.23), Vector3(0, 0.2, 0.19), Vector3(0, 0.1, 0))
	k.pop_tint()
	# front panel (-Z): speaker grille, two dials, band display, toggles
	f.push(_pz(Vector3(0, 0.095, -0.28), true))
	PropKit.grille(f, -0.13, 0.0, 0.16, 0.05, 0.0)
	PropKit.gauge(f, 0.05, 0.0, 0.022, rng, 0.0)
	PropKit.gauge(f, 0.12, 0.0, 0.022, rng, 0.0)
	PropKit.led(f, 0.2, 0.015, Color(0.3, 1.0, 0.4), 0.01, 0.0, "glow_blink")
	f.pop()
	k.push(_pz(Vector3(0, 0.18, -0.255), true) * Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3.ZERO))
	k.panel("screen_worn_amber", Vector3(-0.08, -0.015, 0.004), Vector3(0.16, 0, 0), Vector3(0, 0.03, 0))
	k.pop()
	# loop antenna (the original rhombus) on an insulated mast, the red whip / handle
	var lp := [Vector3(0, 0.19, 0.19), Vector3(-0.31, 0.44, 0.25), Vector3(0, 0.625, 0.125), Vector3(0.31, 0.44, 0.25)]
	k.push_tint(blue)
	for i in 4:
		k.rod("steel", lp[i], lp[(i + 1) % 4], 0.012, 8)
	k.pop_tint()
	k.push_tint(Color(0.75, 0.7, 0.6))
	for p in lp:
		k.sphere("plastic", p, Vector3.ONE * 0.018, 3, 6)
	k.pop_tint()
	k.push_tint(red)
	k.rod("paint", Vector3(0, 0.375, 0.125), Vector3(0, 0.19, -0.25), 0.012, 8)
	k.pop_tint()
	k.push_tint(Color(0.12, 0.12, 0.12))
	k.rod("rubber", Vector3(0, 0.33, 0.04), Vector3(0, 0.24, -0.14), 0.02, 8)
	k.pop_tint()
	# handset on a coiled cord, bolts, scuffs, rust
	k.push_tint(Color(0.12, 0.12, 0.12))
	k.box("plastic", Vector3(0.24, 0.16, 0.05), Vector3(0.05, 0.03, 0.17), 0.012)
	k.pop_tint()
	var coil := []
	var rad := []
	for i in 15:
		var t := float(i) / 14.0
		coil.append(Vector3(0.27 + t * 0.03, 0.15 - t * 0.06 + sin(t * TAU * 4.0) * 0.008, 0.13 + cos(t * TAU * 4.0) * 0.008))
		rad.append(0.004)
	f.push_tint(Color(0.08, 0.08, 0.08))
	f.tube("rubber", coil, rad, 5, false)
	f.pop_tint()
	PropKit.bolt_row(f, Vector3(-0.27, 0.135, -0.285), Vector3(0.27, 0.135, -0.285), 6, 0.012)
	f.push(_px(Vector3(0.28, 0.095, -0.03)))
	PropKit.digits(f, "839", 0.0, 0.0, 0.03, PropKit.STENCIL_Y, 0.001)
	Kit.weather(f, rng, 0.45, 0.06, casing, 0.002, 0.5)
	f.pop()
	return {"visibility_end": 70.0, "no_shadow": true, "detail_extras": [Kit.fine(f, "RADIO", 25.0)]}


## RECHENER / RECHVIE: an energy cartridge (red) / life cell (green): the original's flat core (0.125 x 0.25 x
## 0.375 m, 4..7 browns) between two faceted caps (to x +-0.19): framed core with grip ribs, label plates and
## contacts; each cap a crystal in a steel cage glowing in the cell's colour; a cross (life) or a bolt (energy).
static func _cell(k: MeshKit, rng: RandomNumberGenerator, model: String, glow: Color, life: bool) -> Dictionary:
	var L := "M1_00"
	var frame := Kit.mpal(5, L, 0.4).lerp(Color(0.35, 0.3, 0.25), 0.4)
	var plate := Kit.mpal(7, L, 0.45)
	var f := Kit.kit()
	k.push_tint(frame)
	k.box("hull", Vector3(0, 0.312, 0), Vector3(0.125, 0.25, 0.375), 0.012)
	k.pop_tint()
	k.push_tint(plate)
	for xs in [-1.0, 1.0]:
		k.box("grimy", Vector3(xs * 0.064, 0.312, 0), Vector3(0.006, 0.17, 0.28), 0.003)
	k.pop_tint()
	k.push_tint(Kit.GUNMETAL)
	for i in 5:
		k.box("steel", Vector3(0, 0.44, -0.15 + i * 0.075), Vector3(0.1, 0.012, 0.03), 0.003)
		k.box("steel", Vector3(0, 0.184, -0.15 + i * 0.075), Vector3(0.1, 0.012, 0.03), 0.003)
	k.pop_tint()
	for xs in [-1.0, 1.0]:
		# cap: faceted crystal (the original's pyramid to x +-0.19) in a steel cage
		var tip := Vector3(xs * 0.19, 0.312, 0)
		var q := [Vector3(xs * 0.075, 0.2, -0.17), Vector3(xs * 0.075, 0.2, 0.17), Vector3(xs * 0.075, 0.425, 0.17), Vector3(xs * 0.075, 0.425, -0.17)]
		k.push_tint(glow.darkened(0.25))
		for i in 4:
			k.tri_out("chitin", tip, q[i], q[(i + 1) % 4], Vector3(0, 0.312, 0))
		k.pop_tint()
		k.push_tint(glow)
		k.sphere("glow", Vector3(xs * 0.12, 0.312, 0), Vector3(0.03, 0.06, 0.08), 3, 8)
		k.pop_tint()
		k.push_tint(Kit.GUNMETAL.darkened(0.15))
		for i in 4:
			k.rod("steel", q[i] + Vector3(xs * 0.004, 0, 0), tip + Vector3(xs * 0.01, 0, 0), 0.006, 5)
		k.box("steel", Vector3(xs * 0.07, 0.312, 0), Vector3(0.012, 0.24, 0.36), 0.003)
		k.pop_tint()
	# label plates: cross or bolt pictogram, contacts, scuffs
	for zs in [-1.0, 1.0]:
		f.push(PropKit.plane_xf(Vector3(0, 0.312, zs * 0.188), Vector3(-zs, 0, 0), Vector3(0, 0, zs)))
		f.push_tint(Color(0.82, 0.8, 0.72))
		PropKit.flat(f, "grimy", -0.05, -0.1, 0.05, 0.1, 0.002)
		f.pop_tint()
		f.push_tint(glow.darkened(0.35))
		if life:
			PropKit.flat(f, "grimy", -0.012, -0.04, 0.012, 0.04, 0.003)
			PropKit.flat(f, "grimy", -0.035, -0.012, 0.035, 0.012, 0.0032)
		else:
			PropKit.bolt_icon(f, "grimy", 0.0, 0.0, 0.08, 0.003)
		f.pop_tint()
		PropKit.scratches(f, rng, 0.0, 0.0, 0.1, 0.22, 4, 0.0035)
		f.pop()
	PropKit.bolt_row(f, Vector3(-0.04, 0.45, 0.17), Vector3(0.04, 0.45, 0.17), 2, 0.01)
	return {"visibility_end": 70.0, "no_shadow": true, "detail_extras": [Kit.fine(f, model, 25.0)]}


static func rechener(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _cell(k, rng, "RECHENER", Color(1.0, 0.3, 0.15), false)


static func rechvie(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _cell(k, rng, "RECHVIE", Color(0.35, 1.0, 0.4), true)


# =====================================================================================================
# SPHERO (the spherogel launcher, item 816): on the original: the long tapered stock to the -X point (0.62 m),
# the square receiver tube (x 0.06 .. 0.375), a big square blast shield at x 0.25 (0.62 m) and the blue
# pyramid nozzle to x 0.56. Gel reservoir globe with a frosted window, pump rings, grip, sight, hoses.
static func sphero(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M2_00"
	var shield := Kit.mpal(7, L, 0.45).lerp(Color(0.5, 0.4, 0.25), 0.35)
	var body := Kit.mpal(6, L, 0.4).lerp(Color(0.38, 0.3, 0.22), 0.4)
	var stock := Kit.mpal(9, L, 0.35).lerp(Color(0.2, 0.25, 0.22), 0.4)
	var blue := Kit.pal(3, L).lerp(Color(0.25, 0.35, 0.6), 0.45)
	var gel := Color(0.45, 0.85, 1.0)
	var f := Kit.kit()
	# stock: four faces from the receiver's back (x 0.06) to the point (-0.62, 0.31)
	var pt := Vector3(-0.625, 0.312, 0)
	var q := [Vector3(0.062, 0.188, -0.1), Vector3(0.062, 0.188, 0.1), Vector3(0.062, 0.438, 0.1), Vector3(0.062, 0.438, -0.1)]
	k.push_tint(stock)
	for i in 4:
		k.tri_out("hull", pt, q[i], q[(i + 1) % 4], Vector3(-0.2, 0.312, 0))
	k.pop_tint()
	k.push_tint(Color(0.1, 0.1, 0.1))
	k.box("rubber", Vector3(-0.58, 0.312, 0), Vector3(0.05, 0.06, 0.05), 0.01)
	k.pop_tint()
	# receiver tube and grip
	k.push_tint(body)
	k.box("hull", Vector3(0.22, 0.312, 0), Vector3(0.31, 0.25, 0.25), 0.02)
	k.pop_tint()
	k.push(Transform3D(Basis(Vector3.BACK, 0.3), Vector3(-0.05, 0.13, 0)))
	k.push_tint(Color(0.1, 0.1, 0.1))
	k.box("rubber", Vector3.ZERO, Vector3(0.07, 0.17, 0.07), 0.02)
	k.pop_tint()
	k.pop()
	# blast shield (0.625 square at x 0.25), ribbed, with a port for the nozzle
	k.push_tint(shield)
	k.box("hull", Vector3(0.25, 0.312, 0), Vector3(0.03, 0.625, 0.625), 0.008)
	k.pop_tint()
	k.push_tint(shield.darkened(0.2))
	for i in 4:
		var y := 0.06 + i * 0.165
		k.box("grimy", Vector3(0.235, y, 0), Vector3(0.012, 0.025, 0.58), 0.004)
	k.pop_tint()
	PropKit.bolt_row(f, Vector3(0.267, 0.02, -0.29), Vector3(0.267, 0.02, 0.29), 6, 0.014)
	PropKit.bolt_row(f, Vector3(0.267, 0.605, -0.29), Vector3(0.267, 0.605, 0.29), 6, 0.014)
	f.push(_px(Vector3(0.266, 0.312, 0)))
	PropKit.stripes(f, -0.29, 0.22, 0.58, 0.05, 0.002)
	Kit.weather(f, rng, 0.55, 0.55, shield, 0.003, 0.8)
	f.pop()
	# nozzle pyramid (blue) with a gel aperture
	var tip := Vector3(0.562, 0.312, 0)
	var nq := [Vector3(0.375, 0.188, -0.125), Vector3(0.375, 0.188, 0.125), Vector3(0.375, 0.438, 0.125), Vector3(0.375, 0.438, -0.125)]
	k.push_tint(blue)
	for i in 4:
		k.tri_out("hull", tip, nq[i], nq[(i + 1) % 4], Vector3(0.45, 0.312, 0))
	k.pop_tint()
	k.push(Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3(0.53, 0.312, 0)))
	k.push_tint(Kit.GUNMETAL)
	k.cyl("steel", Vector3.ZERO, 0.035, 0.03, 0.045, 10)
	k.pop_tint()
	k.push_tint(gel)
	k.disc("glow", Vector3(0, 0.046, 0), 0.02, 10, true)
	k.pop_tint()
	k.pop()
	# gel reservoir globe on top of the receiver, pump rings, sight
	k.push_tint(Kit.GUNMETAL)
	k.cyl("steel", Vector3(0.14, 0.43, 0), 0.06, 0.07, 0.03, 12)
	k.pop_tint()
	k.push_tint(gel.darkened(0.4))
	k.sphere("chitin", Vector3(0.14, 0.52, 0), Vector3(0.075, 0.07, 0.075), 6, 12)
	k.pop_tint()
	k.push_tint(gel)
	k.sphere("glow_soft", Vector3(0.14, 0.51, 0), Vector3(0.045, 0.04, 0.045), 4, 8)
	k.pop_tint()
	k.push_tint(Kit.GUNMETAL.darkened(0.2))
	for i in 3:
		k.rod("steel", Vector3(0.1 + i * 0.03, 0.188, -0.13), Vector3(0.1 + i * 0.03, 0.188, 0.13), 0.01, 6)
	k.box("steel", Vector3(0.0, 0.46, 0), Vector3(0.12, 0.03, 0.02), 0.004)
	k.pop_tint()
	PropKit.hose(f, [Vector3(0.14, 0.45, 0.05), Vector3(0.3, 0.44, 0.1), Vector3(0.42, 0.4, 0.06)], 0.01, Color(0.12, 0.13, 0.16), 0.022)
	f.push(_pz(Vector3(0.22, 0.31, 0.126)))
	for i in 3:
		PropKit.led(f, -0.1 + i * 0.03, 0.09, gel if i < 2 else Color(0.3, 0.1, 0.1), 0.008, 0.0, "glow")
	PropKit.digits(f, "816", 0.0, 0.0, 0.04, PropKit.STENCIL, 0.001)
	PropKit.scratches(f, rng, 0.0, 0.0, 0.28, 0.2, 5, 0.002)
	f.pop()
	return {"visibility_end": 70.0, "no_shadow": true, "detail_extras": [Kit.fine(f, "SPHERO", 25.0)]}


# =====================================================================================================
# TELEPOR (the personal teleporter, item 847, laid in front of the administration building in M1_00 among the
# three indicator lamps TRIBLAN / TRIVER / TRIBLU): on the original's crossed planes: a hub at 0.25 m on four
# struts from a ground spike, four arms (the blue lines) ending in green arrow-head emitters (the green
# triangles) pointing out; a field coil round the hub, an amber status ring, cables, scorch on the ground.
static func telepor(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M1_00"
	var blue := Kit.pal(3, L).lerp(Color(0.22, 0.28, 0.45), 0.5)
	var green := Kit.pal(2, L).lerp(Color(0.4, 1.0, 0.55), 0.35)
	var f := Kit.kit()
	var hub := Vector3(0, 0.25, 0)
	k.push_tint(Kit.GUNMETAL)
	k.cyl("steel", hub - Vector3(0, 0.04, 0), 0.06, 0.06, 0.08, 12)
	k.pop_tint()
	k.push_tint(Color(0.55, 0.35, 0.15))
	k.cyl("steel", hub - Vector3(0, 0.025, 0), 0.075, 0.075, 0.05, 14)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.65, 0.25))
	k.cyl("glow_blink", hub + Vector3(0, 0.04, 0), 0.03, 0.03, 0.01, 10)
	k.pop_tint()
	k.push_tint(Kit.GUNMETAL.darkened(0.2))
	k.rod("steel", Vector3(0, 0, 0), hub - Vector3(0, 0.04, 0), 0.012, 6, true, 0.02)
	k.pop_tint()
	for i in 4:
		var a := i * PI * 0.5
		var d := Vector3(cos(a), 0, sin(a))
		# arm (blue), strut from the ground spike, arrow emitter
		k.push_tint(blue)
		k.beam("hull", hub + d * 0.05, hub + d * 0.2, 0.03, 0.025, 0.006)
		k.pop_tint()
		k.push_tint(Kit.GUNMETAL)
		k.rod("steel", Vector3(0, 0.02, 0), hub + d * 0.188 - Vector3(0, 0.06, 0), 0.008, 5)
		k.pop_tint()
		var side := d.cross(Vector3.UP)
		var tip := hub + d * 0.312
		var b0 := hub + d * 0.19 + Vector3(0, 0.062, 0)
		var b1 := hub + d * 0.19 - Vector3(0, 0.062, 0)
		k.push_tint(green.darkened(0.45))
		Kit.slab(k, "grimy", [tip + side * 0.012, b0 + side * 0.012, b1 + side * 0.012], 0.024)
		k.pop_tint()
		k.push_tint(green)
		k.tri("glow_soft", tip + side * 0.014, b0.lerp(tip, 0.25) + side * 0.014, b1.lerp(tip, 0.25) + side * 0.014)
		k.tri("glow_soft", tip - side * 0.014, b1.lerp(tip, 0.25) - side * 0.014, b0.lerp(tip, 0.25) - side * 0.014)
		k.pop_tint()
		Kit.cable(f, hub + d * 0.06 - Vector3(0, 0.03, 0), hub + d * 0.18 - Vector3(0, 0.02, 0), 0.005, 0.015)
	# field coil round the hub
	k.push_tint(Color(0.6, 0.38, 0.16))
	k.push(Transform3D(Basis.IDENTITY, hub))
	k.lathe("steel", [Vector2(0.09, -0.012), Vector2(0.1, 0.0), Vector2(0.09, 0.012)], 16, true)
	k.pop()
	k.pop_tint()
	PropKit.scorch(f, 0.0, 0.0, 0.18, rng, Kit.SOOT, 0.0)
	return {"visibility_end": 60.0, "no_shadow": true, "detail_extras": [Kit.fine(f, "TELEPOR", 25.0)]}


# =====================================================================================================
# TNT / TNT2 / TNT3: mines (items 801 / 802 / 807-808). TNT and TNT2 are floating proximity mines on the
# original's blue octahedron (0.62 m; TNT sits 3.1 m out at the tip of a TOURN01 boom, TNT2 hovers at 1.25 ..
# 1.87 m), TNT3 the flat yellow ground mine (0.62 x 0.81 x 0.375 m) on three feet.
static func tnt(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var f := Kit.kit()
	var c := Vector3(3.125, 0.625, 0)
	_mine(k, f, rng, c, Vector3(0.312, 0.312, 0.312), Kit.mpal(3, "M2_00", 0.5).lerp(Color(0.2, 0.25, 0.4), 0.35), Color(1.0, 0.3, 0.1))
	# hanging shackle on top (it hangs from the boom's claw)
	k.push_tint(Kit.GUNMETAL)
	k.rod("steel", c + Vector3(0, 0.31, 0), c + Vector3(0, 0.36, 0), 0.02, 6)
	k.pop_tint()
	return {"visibility_end": 90.0, "no_shadow": true, "detail_extras": [Kit.fine(f, "TNT", 35.0)]}


static func tnt2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var f := Kit.kit()
	var c := Vector3(0, 1.562, 0)
	_mine(k, f, rng, c, Vector3(0.312, 0.312, 0.312), Kit.mpal(3, "M2_00", 0.5).lerp(Color(0.2, 0.25, 0.4), 0.35), Color(1.0, 0.3, 0.1))
	# repulsor disc under it (it hovers)
	k.push_tint(Kit.GUNMETAL)
	k.cyl("steel", c - Vector3(0, 0.29, 0), 0.07, 0.05, 0.03, 12)
	k.pop_tint()
	k.push_tint(Color(0.5, 0.8, 1.0))
	k.disc("glow_soft", c - Vector3(0, 0.292, 0), 0.045, 12, false)
	k.pop_tint()
	return {"visibility_end": 90.0, "no_shadow": true, "detail_extras": [Kit.fine(f, "TNT2", 35.0)]}


static func tnt3(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var f := Kit.kit()
	var c := Vector3(0, 0.19, 0.03)
	_mine(k, f, rng, c, Vector3(0.312, 0.18, 0.41), Kit.mpal(7, "M2_00", 0.4).lerp(Color(0.6, 0.48, 0.2), 0.3), Color(1.0, 0.25, 0.1))
	k.push_tint(Kit.GUNMETAL.darkened(0.2))
	for i in 3:
		var a := TAU * i / 3.0
		k.rod("steel", c + Vector3(cos(a) * 0.12, -0.08, sin(a) * 0.15), Vector3(cos(a) * 0.2, 0.0, sin(a) * 0.25 + 0.03), 0.012, 5, true, 0.02)
	k.pop_tint()
	Kit.skirt(f, rng, Vector3(0, 0, 0.03), 0.3, 0.38, Kit.DUST, 0.15)
	return {"visibility_end": 90.0, "no_shadow": true, "detail_extras": [Kit.fine(f, "TNT3", 35.0)]}


# =====================================================================================================
# TRACEUR (the tracer beacon, item 835): on the original: a tapered sled base (1.25 x 0.75 m -> 0.375 at
# 0.25 m) with the red top band, two raised side cowlings (to 0.5 m, 0.88 x 1.12 m) and the antenna mast
# (0.62 -> 1.06 m). Armoured housing, beacon lamp, telescopic aerial with a dish, vents, cables, stencils.
static func traceur(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M4_00"
	var side := Kit.mpal(12, L, 0.35).lerp(Color(0.45, 0.4, 0.33), 0.3)
	var cowl := Kit.mpal(11, L, 0.35).lerp(Color(0.38, 0.33, 0.27), 0.3)
	var under := Kit.mpal(10, L, 0.35).darkened(0.1)
	var red := Kit.pal(1, L).lerp(Color(0.5, 0.15, 0.1), 0.45)
	var f := Kit.kit()
	# sled base (the original's 14..21 box): bottom 1.25 x 0.75, top 1.25 x 0.375 at 0.25
	k.push_tint(side)
	Parts.hexa(k, "hull", [Vector3(-0.625, 0, -0.375), Vector3(0.625, 0, -0.375), Vector3(0.625, 0, 0.375), Vector3(-0.625, 0, 0.375),
		Vector3(-0.625, 0.25, -0.188), Vector3(0.625, 0.25, -0.188), Vector3(0.625, 0.25, 0.188), Vector3(-0.625, 0.25, 0.188)], 1.0)
	k.pop_tint()
	k.push_tint(red)
	k.box("grimy", Vector3(0, 0.255, 0), Vector3(1.2, 0.012, 0.36), 0.003)
	k.pop_tint()
	# side cowlings: from the base's lower corners up to 0.5 m and out to z +-0.56
	for zs in [-1.0, 1.0]:
		var p := [Vector3(-0.625, 0.0, zs * 0.375), Vector3(0.625, 0.0, zs * 0.375), Vector3(0.438, 0.5, zs * 0.562), Vector3(-0.438, 0.5, zs * 0.562)]
		if zs > 0.0:
			p.reverse()
		k.push_tint(cowl)
		Kit.slab(k, "hull", p, 0.03)
		k.pop_tint()
		k.push_tint(under)
		k.tri_out("hull", Vector3(0.625, 0.0, zs * 0.375), Vector3(0.438, 0.5, zs * 0.562), Vector3(0.625, 0.25, zs * 0.188), Vector3(0, 0.25, 0))
		k.tri_out("hull", Vector3(-0.625, 0.0, zs * 0.375), Vector3(-0.438, 0.5, zs * 0.562), Vector3(-0.625, 0.25, zs * 0.188), Vector3(0, 0.25, 0))
		k.pop_tint()
		k.push_tint(Kit.GUNMETAL)
		k.beam("grimy", Vector3(-0.438, 0.5, zs * 0.562), Vector3(0.438, 0.5, zs * 0.562), 0.04, 0.03, 0.008)
		k.pop_tint()
		# vents and stencils on the cowling
		var c := Vector3(0, 0.25, zs * 0.47)
		var n := Vector3(0, 0.37, zs * 0.25).normalized()
		f.push(PropKit.plane_xf(c + n * 0.016, Vector3(-zs, 0, 0), n))
		PropKit.grille(f, -0.25, 0.0, 0.3, 0.12, 0.0)
		PropKit.digits(f, "835", 0.2, 0.0, 0.07, PropKit.STENCIL_Y, 0.002)
		Kit.weather(f, rng, 1.0, 0.45, cowl, 0.003, 0.8)
		f.pop()
	# mast housing, telescopic aerial (0.62 -> 1.06), dish and beacon
	k.push_tint(Kit.GUNMETAL)
	k.cyl("steel", Vector3(0, 0.25, 0), 0.09, 0.07, 0.2, 12)
	k.pop_tint()
	k.push_tint(Kit.STEEL)
	k.cyl("steel", Vector3(0, 0.45, 0), 0.035, 0.03, 0.25, 10)
	k.cyl("steel", Vector3(0, 0.7, 0), 0.022, 0.018, 0.25, 8)
	k.rod("steel", Vector3(0, 0.95, 0), Vector3(0, 1.062, 0), 0.008, 6)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.25, 0.15))
	k.sphere("glow_blink", Vector3(0, 1.07, 0), Vector3.ONE * 0.018, 3, 6)
	k.pop_tint()
	k.push(Transform3D(Basis(Vector3.RIGHT, -0.7), Vector3(0, 0.62, -0.05)))
	k.push_tint(Color(0.6, 0.6, 0.58))
	k.lathe("grimy", [Vector2(0.0, 0.0), Vector2(0.08, 0.02), Vector2(0.12, 0.05)], 14, true)
	k.pop_tint()
	k.pop()
	k.push_tint(Color(1.0, 0.55, 0.15))
	k.sphere("glow_blink", Vector3(0.45, 0.3, 0), Vector3(0.03, 0.025, 0.03), 3, 8)
	k.pop_tint()
	k.sphere("grimy_glass", Vector3(0.45, 0.3, 0), Vector3(0.045, 0.04, 0.045), 4, 10)
	for xs in [-0.5, 0.3]:
		Kit.cable(f, Vector3(xs, 0.26, 0.1), Vector3(xs + 0.15, 0.26, -0.12), 0.01, 0.0)
	PropKit.bolt_row(f, Vector3(-0.6, 0.26, -0.17), Vector3(0.6, 0.26, -0.17), 8, 0.012)
	PropKit.bolt_row(f, Vector3(-0.6, 0.26, 0.17), Vector3(0.6, 0.26, 0.17), 8, 0.012)
	Kit.skirt(f, rng, Vector3.ZERO, 0.7, 0.45, Kit.DUST, 0.2)
	return {"visibility_end": 110.0, "no_shadow": true, "detail_extras": [Kit.fine(f, "TRACEUR", 35.0)]}


# =====================================================================================================
# TRIBLAN / TRIBLU / TRIVER (M1_00, the three indicator lamps round the teleporter spot in front of the
# administration): the original's inverted triangle (0.62 m wide at 0.5 m, apex on the ground, 6 cm in front
# of the origin) = a triangular signal lamp: steel frame with a frosted glowing face front and back in the
# lamp's colour (15 white, 3 blue, 2 green), a ground spike and footplate at the apex, cable, grime.
static func _tri_lamp(k: MeshKit, rng: RandomNumberGenerator, model: String, col: Color) -> Dictionary:
	var f := Kit.kit()
	var z := 0.062
	var a := Vector3(-0.312, 0.5, z)
	var b := Vector3(0.312, 0.5, z)
	var c := Vector3(0.0, 0.04, z)
	# frame: three beams
	k.push_tint(Kit.GUNMETAL)
	for e in [[a, b], [b, c], [c, a]]:
		k.beam("grimy", e[0], e[1], 0.04, 0.07, 0.008, Vector3.BACK)
	k.pop_tint()
	# lamp faces (front and back), dim rim
	var inset := 0.055
	var ci := (a + b + c) / 3.0
	var ai := a.lerp(ci, inset * 3.0)
	var bi := b.lerp(ci, inset * 3.0)
	var cc := c.lerp(ci, inset * 3.0)
	k.push_tint(col)
	k.tri("glow_soft", ai + Vector3(0, 0, -0.02), bi + Vector3(0, 0, -0.02), cc + Vector3(0, 0, -0.02))
	k.tri("glow_soft", ai + Vector3(0, 0, 0.02), cc + Vector3(0, 0, 0.02), bi + Vector3(0, 0, 0.02))
	k.pop_tint()
	# backbox behind the lens
	k.push_tint(Kit.GUNMETAL.darkened(0.25))
	Kit.slab(k, "grimy", [ai.lerp(ci, 0.2) + Vector3(0, 0, 0.018), cc.lerp(ci, 0.2) + Vector3(0, 0, 0.018), bi.lerp(ci, 0.2) + Vector3(0, 0, 0.018)], 0.036)
	k.pop_tint()
	# spike and footplate at the apex, a cable into the ground
	k.push_tint(Kit.GUNMETAL.darkened(0.1))
	k.rod("steel", c, Vector3(0, 0.0, z), 0.02, 6)
	k.box("grimy", Vector3(0, 0.006, z), Vector3(0.14, 0.012, 0.14), 0.003)
	k.pop_tint()
	PropKit.bolt_row(f, Vector3(-0.05, 0.013, z - 0.05), Vector3(0.05, 0.013, z + 0.05), 2, 0.012)
	Kit.cable(f, Vector3(0.2, 0.36, z + 0.03), Vector3(0.12, 0.0, z + 0.2), 0.008, 0.06)
	f.push(_pz(Vector3(0, 0.44, z + 0.035)))
	PropKit.scratches(f, rng, 0.0, 0.0, 0.5, 0.05, 4, 0.001)
	f.pop()
	PropKit.streak(f, 0.0, 0.3, 0.03, 0.18, Kit.RUST, 0.03)
	Kit.skirt(f, rng, Vector3(0, 0, z), 0.12, 0.12, Kit.DIRT, 0.1)
	var light := Kit.light(Vector3(0, 0.3, z - 0.25), col, 0.25, 1.6, 30.0)
	return {"visibility_end": 80.0, "no_shadow": true, "detail_extras": [Kit.fine(f, model, 30.0)], "extras": [light]}


static func triblan(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _tri_lamp(k, rng, "TRIBLAN", Color(0.95, 0.95, 0.9))


static func triblu(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _tri_lamp(k, rng, "TRIBLU", Color(0.3, 0.5, 1.0))


static func triver(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _tri_lamp(k, rng, "TRIVER", Color(0.3, 1.0, 0.4))


# =====================================================================================================
# REPERE (M2_00, over the landing platform PLATINT in the craft bunker, 1.25 m up): the original's flat
# diamond-and-cross line marker (1.25 m, gradient ramp) = a holographic landing target: glowing diamond and
# cross lines, a faint disc, four small emitter pods at the tips (worn steel, blinking), flicker by the glow
# shader's phase.
static func repere(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var col := Color(1.0, 0.4, 0.25)
	var tips := [Vector3(0.625, 0, 0), Vector3(0, 0, -0.625), Vector3(-0.625, 0, 0), Vector3(0, 0, 0.625)]
	k.push_tint(col)
	for i in 4:
		k.beam("glow_soft", tips[i], tips[(i + 1) % 4], 0.018, 0.004)
	k.beam("glow_soft", tips[0], tips[2], 0.012, 0.004)
	k.beam("glow_soft", tips[1], tips[3], 0.012, 0.004)
	k.pop_tint()
	k.push_tint(col.darkened(0.3))
	for i in 4:
		k.beam("laser", tips[i], tips[(i + 1) % 4], 0.07, 0.01)
	k.disc("laser", Vector3(0, -0.002, 0), 0.3, 24, true)
	k.disc("laser", Vector3(0, -0.002, 0), 0.3, 24, false)
	k.pop_tint()
	for t in tips:
		var p: Vector3 = t * 1.06
		k.push_tint(Kit.GUNMETAL)
		k.sphere("grimy", p, Vector3(0.035, 0.025, 0.035), 4, 8)
		k.cyl("steel", p - Vector3(0, 0.05, 0), 0.012, 0.02, 0.03, 6)
		k.pop_tint()
		k.push_tint(col)
		k.sphere("glow_blink", p + Vector3(0, 0.012, 0), Vector3(0.015, 0.012, 0.015), 3, 6)
		k.pop_tint()
	return {"visibility_end": 80.0, "no_shadow": true, "lods": false}


# =====================================================================================================
# STAND02 (a market stall, M1_00 / M2_00 / M3_00 / M4_00): on the original: the trapezoid front (1.88 m at the
# ground, 0.62 m at 0.94 m, 4) = a timber counter facade, the roof sloping from it to the ground at the back
# (7) = a patched canvas tarp, the side wings flaring back to 1.56 m at 0.5 m (5 / 6) = awnings on poles with
# guy ropes. Goods on the counter (pots, crates, sacks, a scale), a hanging lamp, rags, dirt, litter.
static func stand02(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M1_00"
	var wood := Kit.mpal(4, L, 0.35).lerp(Color(0.38, 0.27, 0.17), 0.45)
	var canvas := Kit.mpal(7, L, 0.5).lerp(Color(0.62, 0.52, 0.36), 0.5)
	var canvas2 := Kit.mpal(6, L, 0.5).lerp(Color(0.5, 0.36, 0.24), 0.5)
	var canvas3 := Kit.mpal(5, L, 0.5).lerp(Color(0.42, 0.3, 0.22), 0.5)
	var f := Kit.kit()
	var v := [Vector3(-0.312, 0.938, -0.625), Vector3(0.312, 0.938, -0.625), Vector3(0.938, 0.0, -0.625), Vector3(-0.938, 0.0, -0.625),
		Vector3(-0.938, 0.0, 0.0), Vector3(0.938, 0.0, 0.0), Vector3(1.562, 0.5, 0.5), Vector3(-1.562, 0.5, 0.5)]
	# front facade: planks across the trapezoid
	for i in 7:
		var y0 := i * 0.134
		var y1 := y0 + 0.124
		var w0 := lerpf(0.938, 0.312, y0 / 0.938)
		var w1 := lerpf(0.938, 0.312, y1 / 0.938)
		k.push_tint(wood.darkened(rng.randf_range(0.0, 0.25)))
		Kit.slab(k, "organic", [Vector3(w0, y0, -0.625), Vector3(-w0, y0, -0.625), Vector3(-w1, y1, -0.625), Vector3(w1, y1, -0.625)], 0.03)
		k.pop_tint()
	# corner posts and the ridge beam
	k.push_tint(wood.darkened(0.3))
	k.beam("organic", v[3], v[0], 0.07, 0.07, 0.01)
	k.beam("organic", v[2], v[1], 0.07, 0.07, 0.01)
	k.beam("organic", v[0] + Vector3(-0.05, 0.03, 0), v[1] + Vector3(0.05, 0.03, 0), 0.07, 0.07, 0.01)
	k.beam("organic", v[0], v[4], 0.05, 0.05, 0.008)
	k.beam("organic", v[1], v[5], 0.05, 0.05, 0.008)
	k.pop_tint()
	# roof tarp (front top edge down to the ground at z 0), sagging, two colours of patches
	var rows := 5
	for i in rows:
		var t0 := float(i) / rows
		var t1 := float(i + 1) / rows
		var sag0 := sin(t0 * PI) * 0.06
		var sag1 := sin(t1 * PI) * 0.06
		var a0: Vector3 = v[0].lerp(v[4], t0) + Vector3(0, -sag0 + 0.035, 0)
		var b0: Vector3 = v[1].lerp(v[5], t0) + Vector3(0, -sag0 + 0.035, 0)
		var a1: Vector3 = v[0].lerp(v[4], t1) + Vector3(0, -sag1 + 0.035, 0)
		var b1: Vector3 = v[1].lerp(v[5], t1) + Vector3(0, -sag1 + 0.035, 0)
		k.push_tint(canvas.darkened(rng.randf_range(0.0, 0.15)))
		k.quad("cloth", a0, b0, b1, a1, -1.0)
		k.quad("cloth", a0, a1, b1, b0, -1.0)
		k.pop_tint()
	# side awnings (the wings): canvas from the front post line out to the wing tips on poles
	for xs in [-1.0, 1.0]:
		var top: Vector3 = v[1] if xs > 0 else v[0]
		var bot: Vector3 = v[2] if xs > 0 else v[3]
		var back: Vector3 = v[5] if xs > 0 else v[4]
		var tip: Vector3 = v[6] if xs > 0 else v[7]
		var col := canvas2 if xs > 0 else canvas3
		k.push_tint(col)
		for tri in [[tip, bot, top], [back, top, tip]]:
			var m: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0 + Vector3(0, -0.04, 0)
			for e in 3:
				var p0: Vector3 = tri[e]
				var p1: Vector3 = tri[(e + 1) % 3]
				k.tri("cloth", p0, p1, m)
				k.tri("cloth", p1, p0, m)
		k.pop_tint()
		# pole under the wing tip, guy rope to a peg
		k.push_tint(wood.darkened(0.35))
		k.rod("organic", Vector3(tip.x, 0, tip.z), tip, 0.022, 6)
		k.pop_tint()
		f.push_tint(Color(0.6, 0.55, 0.42))
		f.tube("cloth", [tip, tip.lerp(Vector3(tip.x * 1.25, 0, tip.z + 0.3), 0.5) + Vector3(0, -0.04, 0), Vector3(tip.x * 1.2, 0.02, tip.z + 0.3)], [0.005, 0.005, 0.005], 4, false)
		f.box("organic", Vector3(tip.x * 1.2, 0.03, tip.z + 0.3), Vector3(0.025, 0.06, 0.025))
		f.pop_tint()
		# torn hem rags hanging from the wing edge
		for r in 4:
			var p: Vector3 = bot.lerp(tip, 0.2 + r * 0.2)
			f.push_tint(col.darkened(0.2))
			f.quad("cloth", p + Vector3(-0.03, 0, 0), p + Vector3(0.03, 0, 0), p + Vector3(0.02, -0.08 - rng.randf() * 0.06, 0.01), p + Vector3(-0.02, -0.07, 0.01), -1.0)
			f.pop_tint()
	# counter top board in front, goods: pots, crates, sacks, a balance scale
	k.push_tint(wood.lightened(0.05))
	k.box("organic", Vector3(0, 0.62, -0.72), Vector3(1.2, 0.04, 0.22), 0.008)
	k.pop_tint()
	k.push_tint(wood.darkened(0.4))
	for xs in [-0.5, 0.5]:
		k.box("organic", Vector3(xs, 0.31, -0.74), Vector3(0.05, 0.62, 0.05), 0.006)
	k.pop_tint()
	for i in 5:
		var p := Vector3(-0.48 + i * 0.22 + rng.randf_range(-0.03, 0.03), 0.64, -0.72 + rng.randf_range(-0.04, 0.04))
		if i == 2:
			# scale
			f.push_tint(Color(0.6, 0.45, 0.2))
			f.rod("steel", p, p + Vector3(0, 0.16, 0), 0.006, 5)
			f.rod("steel", p + Vector3(-0.1, 0.16, 0), p + Vector3(0.1, 0.16, 0), 0.004, 5)
			f.cyl("steel", p + Vector3(-0.1, 0.08, 0), 0.04, 0.035, 0.012, 8)
			f.cyl("steel", p + Vector3(0.1, 0.09, 0), 0.04, 0.035, 0.012, 8)
			f.pop_tint()
			continue
		k.push_tint(Color(0.5, 0.33, 0.22).darkened(rng.randf() * 0.3))
		k.push(Transform3D(Basis.IDENTITY, p))
		k.lathe("stucco", [Vector2(0.03, 0.0), Vector2(0.06, 0.04), Vector2(0.05, 0.1), Vector2(0.025, 0.13), Vector2(0.03, 0.15)], 10, true)
		k.pop()
		k.pop_tint()
	for i in 3:
		var p := Vector3(rng.randf_range(-0.8, 0.8), 0.0, rng.randf_range(-0.95, -0.8))
		if i == 0:
			ArchKit.crate(f, rng, p + Vector3(0, 0.13, 0), Vector3(0.3, 0.26, 0.26), rng.randf() * 0.4)
		else:
			f.push_tint(Color(0.55, 0.47, 0.33).darkened(rng.randf() * 0.2))
			f.sphere("cloth", p + Vector3(0, 0.13, 0), Vector3(0.14, 0.13, 0.12), 5, 8)
			f.pop_tint()
	# hanging lamp under the ridge, a cloth hanging off the counter, dirt and litter
	Kit.lamp(f, Vector3(0, 0.85, -0.5), Vector3.DOWN, Color(1.0, 0.7, 0.35), 0.05, "glow_flicker")
	f.push_tint(Color(0.4, 0.15, 0.12))
	f.quad("cloth", Vector3(-0.3, 0.64, -0.83), Vector3(0.1, 0.64, -0.83), Vector3(0.08, 0.35, -0.84), Vector3(-0.28, 0.4, -0.84), -1.0)
	f.pop_tint()
	Kit.skirt(f, rng, Vector3(0, 0, -0.3), 1.1, 0.75, Kit.DIRT, 0.3)
	for i in 6:
		f.push_tint(Color(0.4, 0.35, 0.25).darkened(rng.randf() * 0.4))
		f.box("cloth", Vector3(rng.randf_range(-1.2, 1.2), 0.008, rng.randf_range(-1.1, -0.7)), Vector3(0.06, 0.004, 0.04), 0.0)
		f.pop_tint()
	f.push(_pz(Vector3(0, 0.3, -0.66), true))
	Kit.weather(f, rng, 1.2, 0.5, wood, 0.0, 0.8)
	f.pop()
	return {"visibility_end": 130.0, "detail_extras": [Kit.fine(f, "STAND02", 45.0)]}


# =====================================================================================================
# TOURN01 (M2_00, five in the mine field, each carrying a TNT mine at its tip 3.1 m out): the original's two
# lines = a slanted mast from the ground to (-0.62, 1.25 m) and a boom down to the mine at (3.12, 0.62 m):
# a turret bearing on a bolted base, a lattice mast, a lattice boom with a claw cradle at the tip, a
# counterweight behind the mast, stay cables, a motor box, rust and soot.
static func tourn01(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M2_00"
	var paint := Kit.mpal(4, L, 0.4).lerp(Color(0.42, 0.25, 0.16), 0.4)
	var f := Kit.kit()
	var top := Vector3(-0.625, 1.25, 0)
	var tip := Vector3(3.125, 0.625 + 0.36, 0)
	# base: concrete pad, bearing ring, motor box
	k.push_tint(Parts.CONCRETE.darkened(0.3))
	k.cyl("concrete", Vector3(0, 0, 0), 0.45, 0.42, 0.1, 14)
	k.pop_tint()
	k.push_tint(Kit.GUNMETAL)
	k.cyl("steel", Vector3(0, 0.1, 0), 0.26, 0.26, 0.08, 16)
	k.pop_tint()
	k.push_tint(paint)
	k.box("hull", Vector3(-0.1, 0.27, 0.0), Vector3(0.36, 0.18, 0.3), 0.02)
	k.pop_tint()
	PropKit.bolt_row(f, Vector3(-0.38, 0.105, 0), Vector3(0.38, 0.105, 0), 8, 0.02)
	# lattice mast from the base to the top (three chords)
	var mast_b := Vector3(-0.1, 0.36, 0)
	var dirm := (top - mast_b).normalized()
	var sidev := Vector3(0, 0, 1)
	var up2 := dirm.cross(sidev).normalized()
	var chords := [sidev * 0.1 + up2 * 0.06, -sidev * 0.1 + up2 * 0.06, -up2 * 0.08]
	k.push_tint(paint)
	for c in chords:
		k.rod("steel", mast_b + c, top + c * 0.6, 0.022, 6)
	k.pop_tint()
	k.push_tint(paint.darkened(0.2))
	for i in 5:
		var t0 := i / 5.0
		var t1 := (i + 1) / 5.0
		for j in 3:
			var c0: Vector3 = chords[j]
			var c1: Vector3 = chords[(j + 1) % 3]
			k.rod("steel", mast_b.lerp(top, t0) + c0 * lerpf(1.0, 0.6, t0), mast_b.lerp(top, t1) + c1 * lerpf(1.0, 0.6, t1), 0.01, 5)
	k.pop_tint()
	# boom: from behind the mast top (counterweight) down to the tip, a lattice of two chords + diagonals
	var bstart := top + Vector3(-0.35, 0.08, 0)
	var bdir := (tip - bstart)
	k.push_tint(paint.lightened(0.05))
	for zs in [-1.0, 1.0]:
		k.beam("hull", bstart + Vector3(0, 0, zs * 0.07), tip + Vector3(-0.08, 0.02, zs * 0.04), 0.035, 0.05, 0.008)
	k.pop_tint()
	k.push_tint(paint.darkened(0.25))
	for i in 10:
		var p0 := bstart + bdir * (i / 10.0)
		var p1 := bstart + bdir * ((i + 1) / 10.0)
		var w0 := lerpf(0.07, 0.04, i / 10.0)
		var w1 := lerpf(0.07, 0.04, (i + 1) / 10.0)
		k.rod("steel", p0 + Vector3(0, 0, -w0), p1 + Vector3(0, 0, w1), 0.008, 4)
		k.rod("steel", p0 + Vector3(0, -0.02, 0), p1 + Vector3(0, 0.03, 0), 0.008, 4)
	k.pop_tint()
	# counterweight blocks at the rear end
	k.push_tint(Parts.CONCRETE.darkened(0.4))
	k.box("concrete", bstart + Vector3(-0.08, -0.12, 0), Vector3(0.26, 0.24, 0.24), 0.02)
	k.pop_tint()
	# stays from a king post over the mast top to the boom tip and the counterweight
	var king := top + Vector3(0, 0.45, 0)
	k.push_tint(paint)
	k.rod("steel", top, king, 0.02, 6)
	k.pop_tint()
	Kit.cable(f, king, tip + Vector3(-0.1, 0.03, 0), 0.008, 0.05, Color(0.2, 0.2, 0.2))
	Kit.cable(f, king, bstart + Vector3(-0.08, 0.0, 0), 0.008, 0.01, Color(0.2, 0.2, 0.2))
	# claw cradle at the tip (holds the mine's shackle)
	k.push_tint(Kit.GUNMETAL)
	k.box("steel", tip + Vector3(-0.05, 0.03, 0), Vector3(0.14, 0.06, 0.1), 0.01)
	for zs in [-1.0, 1.0]:
		k.tube("steel", [tip + Vector3(0, 0.0, zs * 0.03), tip + Vector3(0.05, -0.06, zs * 0.09), tip + Vector3(0.02, -0.14, zs * 0.1)], [0.012, 0.01, 0.006], 5, true)
	k.pop_tint()
	Kit.lamp(f, tip + Vector3(-0.15, -0.02, 0), Vector3.DOWN, Color(1.0, 0.25, 0.1), 0.025, "glow_blink")
	# weathering: rust on the motor box, soot from its exhaust
	f.push(_pz(Vector3(-0.1, 0.27, 0.152)))
	Kit.weather(f, rng, 0.32, 0.16, paint, 0.002, 0.6)
	PropKit.warning(f, 0.08, 0.02, 0.07, 0.003)
	f.pop()
	Kit.skirt(f, rng, Vector3.ZERO, 0.45, 0.45, Kit.DUST, 0.25)
	return {"visibility_end": 120.0, "detail_extras": [Kit.fine(f, "TOURN01", 45.0)]}


# =====================================================================================================
# TERMITE (M2_00, five mounds): the original's two stacked frustums (1.88 m square base, 1.25 m at 1.25 m,
# 0.62 m at 2.5 m; orange-brown 6 below, 5 above) = an alien termite mound: lumpy baked clay built up in
# rings, buttress ridges at the corners, chimney vents with dark mouths, cracked crust, pale salt crust,
# rubble and spoil at the foot.
static func termite(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M2_00"
	var lo := Kit.mpal(6, L, 0.4).lerp(Color(0.55, 0.38, 0.25), 0.45)
	var hi := Kit.mpal(5, L, 0.4).lerp(Color(0.45, 0.3, 0.2), 0.45)
	var f := Kit.kit()
	var half := func(y: float) -> float:
		return lerpf(0.938, 0.625, y / 1.25) if y < 1.25 else lerpf(0.625, 0.312, (y - 1.25) / 1.25)
	# core: lathe-like rounded square rings
	var rings := 12
	var prof := []
	for i in rings + 1:
		var y := 2.5 * float(i) / rings
		prof.append(Vector2(half.call(y) * 1.05, y))
	k.push_tint(lo)
	k.push(Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO))
	k.lathe("rock", prof, 8, false)
	k.pop()
	k.pop_tint()
	# lumpy clay ring layers
	for i in 22:
		var y := rng.randf_range(0.05, 2.35)
		var a := rng.randf() * TAU
		var hr: float = half.call(y)
		var d := Vector3(cos(a), 0, sin(a))
		var corner := maxf(absf(d.x), absf(d.z))
		var p := d / corner * hr * 0.92 + Vector3(0, y, 0)
		k.push_tint((lo if y < 1.25 else hi).darkened(rng.randf_range(-0.05, 0.15)))
		Kit.rock(k, rng, "rock", p, Vector3(0.16, 0.11, 0.16) * rng.randf_range(0.7, 1.3), 4, 6)
		k.pop_tint()
	# buttress ridges on the four corners
	for i in 4:
		var a := PI * 0.25 + i * PI * 0.5
		var d := Vector3(cos(a), 0, sin(a)) * sqrt(2.0)
		var pts := []
		var rad := []
		for j in 6:
			var y := 0.05 + j * 0.45
			pts.append(d * half.call(y) * 0.95 + Vector3(0, y, 0))
			rad.append(lerpf(0.16, 0.05, j / 5.0))
		k.push_tint(lo.darkened(0.08))
		k.tube("rock", pts, rad, 6, true)
		k.pop_tint()
	# chimney vents near the top and on the shoulders, dark mouths
	for i in 5:
		var y := 1.0 + i * 0.35
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var p: Vector3 = d * half.call(y) * 0.95 + Vector3(0, y, 0)
		k.push_tint(hi.lightened(0.05))
		k.cyl("rock", p, 0.07, 0.05, 0.14, 7)
		k.pop_tint()
		f.push_tint(Color(0.05, 0.04, 0.03))
		f.disc("rock", p + Vector3(0, 0.142, 0), 0.04, 7, true)
		f.pop_tint()
	k.push_tint(hi)
	k.cyl("rock", Vector3(0, 2.45, 0), 0.2, 0.08, 0.2, 8)
	k.pop_tint()
	# salt crust streaks, cracks, spoil and rubble at the foot
	for i in 8:
		var a := rng.randf() * TAU
		var y := rng.randf_range(0.3, 2.2)
		var d := Vector3(cos(a), 0, sin(a))
		var p: Vector3 = d * half.call(y) * 1.0 + Vector3(0, y, 0)
		f.push(PropKit.plane_xf(p + d * 0.05, d.cross(Vector3.UP), d))
		PropKit.streak(f, 0.0, 0.0, 0.08, rng.randf_range(0.2, 0.5), Color(0.75, 0.68, 0.55), 0.0)
		f.pop()
	for i in 10:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.95, 1.3)
		f.push_tint(lo.darkened(rng.randf_range(0.0, 0.3)))
		Kit.rock(f, rng, "rock", Vector3(cos(a) * r, 0.03, sin(a) * r), Vector3(0.08, 0.05, 0.07) * rng.randf_range(0.6, 1.4), 3, 5)
		f.pop_tint()
	Kit.skirt(f, rng, Vector3.ZERO, 0.95, 0.95, lo.darkened(0.2), 0.4)
	return {"visibility_end": 150.0, "detail_extras": [Kit.fine(f, "TERMITE", 55.0)]}


# =====================================================================================================
# PYRAM01 (M2_00, two, each under a hovering PYRAM02 crystal): the original's truncated three-sided pyramid
# (2.5 m base triangle, flat top at 1.25 m; teal 9 / 11 / 12) = a weathered stone beacon pylon: dressed stone
# courses, a bronze-capped top with an emitter dish glowing up at the crystal, conduit up the edges, glyph
# marks, cracks, streaks, sand banked against the faces.
static func pyram01(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M2_00"
	var cols := [Kit.mpal(11, L, 0.45), Kit.mpal(9, L, 0.45), Kit.mpal(12, L, 0.45)]
	var stone := Color(0.55, 0.52, 0.46)
	var f := Kit.kit()
	var b := [Vector3(-1.25, 0, 1.25), Vector3(1.25, 0, 1.25), Vector3(0, 0, -1.25)]
	var t := [Vector3(-0.438, 1.25, 0.438), Vector3(0.438, 1.25, 0.438), Vector3(0, 1.25, -0.438)]
	var ctr := Vector3(0, 0.5, 0.15)
	# courses of stone: 5 bands, each slightly stepped
	for c in 5:
		var y0 := c * 0.25
		var y1 := y0 + 0.25
		var s0 := y0 / 1.25
		var s1 := y1 / 1.25
		for i in 3:
			var j := (i + 1) % 3
			var p00: Vector3 = (b[i] as Vector3).lerp(t[i], s0)
			var p01: Vector3 = (b[j] as Vector3).lerp(t[j], s0)
			var p10: Vector3 = (b[i] as Vector3).lerp(t[i], s1)
			var p11: Vector3 = (b[j] as Vector3).lerp(t[j], s1)
			var col: Color = (cols[i] as Color).lerp(stone, 0.15).lightened(0.25).darkened(rng.randf_range(0.0, 0.1))
			k.push_tint(col)
			k.tri_out("grime_stucco", p00, p01, p11, ctr, 0.0)
			k.tri_out("grime_stucco", p00, p11, p10, ctr, 0.0)
			k.pop_tint()
			# course joint (dark groove)
			var n := (p01 - p00).cross(p10 - p00).normalized()
			if n.dot((p00 + p11) * 0.5 - ctr) < 0.0:
				n = -n
			f.push_tint(Color(0.15, 0.14, 0.12))
			f.quad("grimy", p10 + n * 0.004 + Vector3(0, -0.006, 0), p11 + n * 0.004 + Vector3(0, -0.006, 0), p11 + n * 0.004 + Vector3(0, 0.006, 0), p10 + n * 0.004 + Vector3(0, 0.006, 0), -1.0, false)
			f.quad("grimy", p10 + n * 0.004 + Vector3(0, -0.006, 0), p10 + n * 0.004 + Vector3(0, 0.006, 0), p11 + n * 0.004 + Vector3(0, 0.006, 0), p11 + n * 0.004 + Vector3(0, -0.006, 0), -1.0, false)
			f.pop_tint()
	# top slab and bronze cap with the emitter dish
	k.push_tint(stone.darkened(0.1))
	k.poly("grime_stucco", [t[0], t[1], t[2]])
	k.pop_tint()
	k.push_tint(Color(0.45, 0.35, 0.2))
	k.cyl("steel", Vector3(0, 1.25, 0.15), 0.3, 0.26, 0.06, 12)
	k.lathe("steel", [Vector2(0.06, 1.31), Vector2(0.2, 1.36), Vector2(0.24, 1.4)], 12, true)
	k.pop_tint()
	k.push_tint(Color(0.4, 1.0, 0.9))
	k.disc("glow_soft", Vector3(0, 1.335, 0.15), 0.1, 12, true)
	k.pop_tint()
	# conduits up the three edges, glyph marks, streaks
	for i in 3:
		var p0: Vector3 = (b[i] as Vector3).lerp(t[i], 0.05)
		var p1: Vector3 = (b[i] as Vector3).lerp(t[i], 0.97)
		f.push_tint(Color(0.35, 0.3, 0.22))
		f.rod("steel", p0 + Vector3(0, 0.03, 0), p1 + Vector3(0, 0.03, 0), 0.02, 6)
		f.pop_tint()
		var j := (i + 1) % 3
		var mid: Vector3 = ((b[i] as Vector3).lerp(t[i], 0.5) + (b[j] as Vector3).lerp(t[j], 0.5)) * 0.5
		var n: Vector3 = ((b[j] as Vector3) - b[i]).cross((t[i] as Vector3) - b[i]).normalized()
		if n.dot(mid - ctr) < 0.0:
			n = -n
		var xd: Vector3 = ((b[j] as Vector3) - b[i]).normalized()
		f.push(PropKit.plane_xf(mid + n * 0.01, xd, n))
		f.push_tint(Color(0.3, 0.75, 0.65))
		for g in 3:
			PropKit.ring(f, "glow_soft", -0.25 + g * 0.25, 0.1, 0.05, 0.07, 0.002, 10)
		f.pop_tint()
		ArchKit.crack(f, rng, 0.4, -0.2, 0.4, rng.randf_range(-1.0, 1.0), 0.003)
		for s in 3:
			PropKit.streak(f, rng.randf_range(-0.6, 0.6), 0.4, 0.06, rng.randf_range(0.3, 0.6), Color(0.25, 0.22, 0.17), 0.002)
		f.pop()
	# sand banked against the faces
	for i in 3:
		var j := (i + 1) % 3
		var a: Vector3 = b[i]
		var c: Vector3 = b[j]
		var out := ((a + c) * 0.5 - Vector3(0, 0, 0.42)).normalized()
		out.y = 0
		k.push_tint(Color(0.6, 0.5, 0.38))
		k.tri_out("rock", a.lerp(c, 0.1) + Vector3(0, 0.005, 0), a.lerp(c, 0.9) + Vector3(0, 0.005, 0), (a + c) * 0.5 + out * 0.3 + Vector3(0, 0.004, 0), (a + c) * 0.5 + Vector3(0, -1, 0))
		k.tri_out("rock", a.lerp(c, 0.2) + Vector3(0, 0.005, 0), a.lerp(c, 0.8) + Vector3(0, 0.005, 0), (a + c) * 0.5 + Vector3(0, 0.12, 0) - out * 0.12, (a + c) * 0.5 + Vector3(0, -1, 0))
		k.pop_tint()
	return {"visibility_end": 170.0, "detail_extras": [Kit.fine(f, "PYRAM01", 60.0)]}


# =====================================================================================================
# PYRAM02 (M2_00 / M2_09, hovering 1.56 .. 1.87 m over the PYRAM01 pylons): the original's three-faced
# tetrahedron (red 1, teal 10 / 11) = a hovering energy crystal: faceted glassy shell, a glowing core, a red
# fractured face, a bronze collar with tiny repulsor vanes, shards orbiting under it.
static func pyram02(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M2_00"
	var apex := Vector3(0, 1.875, 0)
	var q := [Vector3(-0.312, 1.562, 0.312), Vector3(0.312, 1.562, 0.312), Vector3(0.156, 1.562, -0.312)]
	var ctr := Vector3(0, 1.64, 0.1)
	var cols := [Kit.pal(10, L).lerp(Color(0.3, 0.6, 0.55), 0.3), Kit.pal(11, L).lerp(Color(0.4, 0.7, 0.65), 0.3), Kit.pal(1, L).lerp(Color(0.8, 0.2, 0.15), 0.3)]
	for i in 3:
		k.push_tint(cols[i])
		k.tri_out("chitin", apex, q[i], q[(i + 1) % 3], ctr)
		k.pop_tint()
	k.push_tint(Color(0.2, 0.35, 0.33))
	k.tri_out("chitin", q[0], q[1], q[2], apex)
	k.pop_tint()
	k.push_tint(Color(0.5, 1.0, 0.9))
	k.sphere("glow", ctr + Vector3(0, -0.02, -0.02), Vector3(0.07, 0.06, 0.07), 4, 8)
	k.pop_tint()
	k.push_tint(Color(0.3, 0.9, 0.8))
	k.sphere("laser", ctr, Vector3(0.28, 0.2, 0.28), 5, 10)
	k.pop_tint()
	# bronze collar round the base with three vanes
	k.push_tint(Color(0.42, 0.32, 0.18))
	for i in 3:
		var a: Vector3 = q[i]
		var b: Vector3 = q[(i + 1) % 3]
		k.beam("steel", a + Vector3(0, -0.01, 0), b + Vector3(0, -0.01, 0), 0.03, 0.025, 0.005)
		k.beam("steel", a, a + (a - ctr).normalized() * 0.08 + Vector3(0, -0.05, 0), 0.012, 0.03, 0.003)
	k.pop_tint()
	# orbiting shards beneath
	for i in 5:
		var a := TAU * i / 5.0 + rng.randf() * 0.3
		var p := Vector3(cos(a) * 0.2, 1.42 + rng.randf_range(-0.05, 0.05), sin(a) * 0.2 + 0.05)
		k.push_tint(cols[i % 2].lightened(0.1))
		k.tri_out("chitin", p + Vector3(0, 0.05, 0), p + Vector3(0.03, -0.02, 0.0), p + Vector3(-0.02, -0.02, 0.025), p)
		k.tri_out("chitin", p + Vector3(0, 0.05, 0), p + Vector3(-0.02, -0.02, 0.025), p + Vector3(-0.01, -0.02, -0.03), p)
		k.pop_tint()
	var light := Kit.light(ctr, Color(0.4, 1.0, 0.85), 0.5, 3.0, 50.0)
	return {"visibility_end": 200.0, "no_shadow": true, "extras": [light]}


# =====================================================================================================
# Sprite scenery (no geometry in the original: its sprite frames stay in the classic look). Sized from the
# sprite's remake size (the median slot size, as SpriteBillboard draws it), anchored at the origin.

# POIREAU (M4_00): an orange bulb plant 0.38 m: a ribbed glowing-orange seed bulb on a curved stalk, strappy
# leaves at the foot (rust-brown, dry tips), a dirt tuft.
static func poireau(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M4_00"
	var bulb := Kit.pal(7, L).lerp(Color(0.85, 0.45, 0.12), 0.4)
	var stalk := Kit.mpal(5, L, 0.35)
	var leaf := Kit.mpal(4, L, 0.3).lerp(Color(0.4, 0.3, 0.12), 0.4)
	var f := Kit.kit()
	var top := Vector3(0.02, 0.26, 0.0)
	Flora.stem(k, [Vector3(0, 0, 0), Vector3(-0.01, 0.1, 0), Vector3(0.0, 0.2, 0), top], [0.015, 0.012, 0.01, 0.01], stalk, "organic", 6, 0.3)
	# bulb: ribbed lathe with a glowing core showing between the ribs
	k.push(Transform3D(Basis.IDENTITY, top))
	k.push_tint(bulb)
	k.lathe("organic_glow", [Vector2(0.01, 0.0), Vector2(0.05, 0.02), Vector2(0.065, 0.06), Vector2(0.05, 0.1), Vector2(0.015, 0.12)], 12, true)
	k.pop_tint()
	k.push_tint(bulb.darkened(0.4))
	for i in 8:
		var a := TAU * i / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		k.tube("organic", [d * 0.012 + Vector3(0, 0.005, 0), d * 0.06 + Vector3(0, 0.035, 0), d * 0.066 + Vector3(0, 0.065, 0), d * 0.04 + Vector3(0, 0.105, 0), Vector3(0, 0.122, 0)], [0.005, 0.007, 0.007, 0.006, 0.003], 4, false)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.6, 0.2))
	k.sphere("glow_soft", Vector3(0, 0.12, 0), Vector3.ONE * 0.01, 2, 5)
	k.pop_tint()
	k.pop()
	for i in 7:
		var a := TAU * i / 7.0 + rng.randf() * 0.4
		var d := Vector3(cos(a), 0, sin(a))
		Flora.leaf(k, d * 0.01, d, rng.randf_range(0.14, 0.22), 0.025, 0.7, 0.75, leaf, leaf.lerp(Color(0.55, 0.42, 0.25), 0.6), 5, "foliage", 0.6, 0.05)
	Kit.skirt(f, rng, Vector3.ZERO, 0.1, 0.1, Color(0.4, 0.3, 0.2), 0.08)
	return {"visibility_end": 70.0, "no_shadow": true, "idle_style": 2, "detail_extras": [Kit.fine(f, "POIREAU", 25.0)]}


# POTO2 (M2_00): a small tripod sensor beacon 0.36 x 0.19 m: teal body, white dome cap, three splayed legs, a
# white antenna, a green status lamp, grime.
static func _tripod(k: MeshKit, f: MeshKit, rng: RandomNumberGenerator, body: Color, cap: Color, h: float, w: float, legs: int, glow: Color) -> void:
	var hub := Vector3(0, h * 0.62, 0)
	k.push_tint(body)
	k.lathe("hull", [Vector2(0.0, h * 0.35), Vector2(w * 0.22, h * 0.4), Vector2(w * 0.26, h * 0.62), Vector2(w * 0.22, h * 0.78)], 12, true)
	k.pop_tint()
	k.push_tint(cap)
	k.push(Transform3D(Basis.IDENTITY, Vector3(0, h * 0.76, 0)))
	k.lathe("grimy", [Vector2(w * 0.25, 0.0), Vector2(w * 0.24, h * 0.1), Vector2(w * 0.16, h * 0.2), Vector2(0.0, h * 0.24)], 12, true)
	k.pop()
	k.pop_tint()
	for i in legs:
		var a := TAU * i / legs + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		k.push_tint(body.darkened(0.3))
		k.tube("steel", [hub + d * w * 0.2, hub + d * w * 0.4 + Vector3(0, h * 0.05, 0), d * w * 0.5 + Vector3(0, 0.0, 0)], [0.012, 0.01, 0.008], 6, true)
		k.pop_tint()
		k.push_tint(Kit.GUNMETAL)
		k.cyl("steel", d * w * 0.5, 0.02, 0.016, 0.01, 6)
		k.pop_tint()
	k.push_tint(Color(0.8, 0.8, 0.78))
	k.rod("steel", Vector3(0, h * 0.95, 0), Vector3(0.0, h * 1.25, 0), 0.004, 4)
	k.pop_tint()
	Kit.lamp(f, Vector3(w * 0.25, h * 0.6, 0), Vector3.RIGHT, glow, 0.012, "glow_blink")
	Kit.skirt(f, rng, Vector3.ZERO, w * 0.45, w * 0.45, Kit.DUST, 0.08)


static func poto2(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var f := Kit.kit()
	# the sprite's saturated teal body and white cap (audit 2026-10-08: was dark blue-grey)
	_tripod(k, f, rng, Color(0.12, 0.85, 0.74), Color(0.95, 0.97, 0.95), 0.2, 0.36, 3, Color(0.3, 1.0, 0.4))
	return {"visibility_end": 70.0, "no_shadow": true, "idle_style": 2, "root_script": Kit.PROP_SCRIPT, "detail_extras": [Kit.fine(f, "POTO2", 25.0)]}


# POTO3 (M1_00): a tethered beacon pod 0.64 x 0.31 m: lilac pod under an orange lamp dome, four splayed legs
# with guy wires pegged out to the sprite's wide footprint.
static func poto3(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var f := Kit.kit()
	# the sprite's lilac pod and saturated orange dome (audit 2026-10-08: was dark navy / brown)
	_tripod(k, f, rng, Color(0.88, 0.68, 0.98), Color(1.0, 0.5, 0.05), 0.3, 0.45, 4, Color(1.0, 0.6, 0.2))
	k.push_tint(Color(1.0, 0.6, 0.2))
	k.sphere("glow_blink", Vector3(0, 0.3, 0), Vector3(0.03, 0.02, 0.03), 3, 6)
	k.pop_tint()
	for i in 4:
		var a := TAU * i / 4.0 + 0.3 + PI / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		Kit.cable(f, Vector3(0, 0.2, 0) + d * 0.08, d * 0.32, 0.003, 0.01, Color(0.6, 0.55, 0.65))
		f.push_tint(Kit.GUNMETAL)
		f.box("steel", d * 0.32 + Vector3(0, 0.015, 0), Vector3(0.012, 0.04, 0.012))
		f.pop_tint()
	return {"visibility_end": 70.0, "no_shadow": true, "idle_style": 2, "root_script": Kit.PROP_SCRIPT, "detail_extras": [Kit.fine(f, "POTO3", 25.0)]}


# QUARTZ (M4_00): a cluster of smoky quartz crystals 0.82 x 0.34 m lying in the sand: long hexagonal prisms
# with pointed terminations, brown-amber, glossy, chipped, in a dusty matrix rock.
static func _crystal(k: MeshKit, base: Vector3, dir: Vector3, l: float, r: float, col: Color) -> void:
	var y := dir.normalized()
	var x := y.cross(Vector3.UP if absf(y.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	k.push(Transform3D(Basis(x, y, z), base))
	k.push_tint(col)
	k.lathe("chitin", [Vector2(r * 0.9, 0.0), Vector2(r, l * 0.1), Vector2(r, l * 0.78), Vector2(0.0, l)], 6, false)
	k.pop_tint()
	k.pop()


static func quartz(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M4_00"
	var col := Kit.pal(6, L).lerp(Color(0.45, 0.3, 0.18), 0.4)
	var f := Kit.kit()
	k.push_tint(Color(0.45, 0.38, 0.3))
	Kit.rock(k, rng, "rock", Vector3(-0.05, 0.03, 0), Vector3(0.22, 0.08, 0.16), 4, 7)
	k.pop_tint()
	var crys := [[Vector3(-0.15, 0.04, 0), Vector3(-1.0, 0.75, 0.05), 0.55, 0.06], [Vector3(0.0, 0.05, 0.02), Vector3(0.1, 1.0, -0.1), 0.34, 0.045],
		[Vector3(0.05, 0.04, -0.03), Vector3(0.9, 0.5, -0.2), 0.32, 0.04], [Vector3(0.08, 0.03, 0.05), Vector3(1.0, 0.25, 0.3), 0.38, 0.035],
		[Vector3(-0.05, 0.05, 0.06), Vector3(-0.3, 1.0, 0.4), 0.22, 0.03], [Vector3(0.12, 0.03, -0.05), Vector3(0.6, 0.9, -0.4), 0.18, 0.025]]
	for c in crys:
		_crystal(k, c[0], c[1], c[2], c[3], col.darkened(rng.randf_range(-0.1, 0.2)))
	for i in 6:
		var p := Vector3(rng.randf_range(-0.4, 0.4), 0.01, rng.randf_range(-0.2, 0.2))
		_crystal(f, p, Vector3(rng.randf_range(-1, 1), 0.3, rng.randf_range(-1, 1)), rng.randf_range(0.04, 0.09), 0.012, col.lightened(0.1))
	Kit.skirt(f, rng, Vector3.ZERO, 0.35, 0.22, Kit.DUST, 0.15)
	return {"visibility_end": 90.0, "no_shadow": true, "idle_style": 2, "root_script": Kit.PROP_SCRIPT, "detail_extras": [Kit.fine(f, "QUARTZ", 30.0)]}


# ROCHE (M4_00): an orange rock pile 0.81 x 0.39 m: a big boulder and a smaller one, strata, pebbles.
static func roche(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var L := "M4_00"
	# the sprite's saturated orange (audit 2026-10-08: was dark brown)
	var col := Color(0.88, 0.42, 0.04).lerp(Kit.mpal(5, L, 0.3), 0.12)
	var f := Kit.kit()
	k.push_tint(col)
	Kit.rock(k, rng, "rock", Vector3(-0.1, 0.16, 0), Vector3(0.28, 0.22, 0.24), 6, 9)
	k.pop_tint()
	k.push_tint(col.lightened(0.12))
	Kit.rock(k, rng, "rock", Vector3(0.26, 0.09, 0.05), Vector3(0.16, 0.11, 0.14), 5, 8)
	k.pop_tint()
	for i in 9:
		f.push_tint(col.darkened(rng.randf_range(-0.1, 0.3)))
		Kit.rock(f, rng, "rock", Vector3(rng.randf_range(-0.45, 0.45), 0.02, rng.randf_range(-0.28, 0.28)), Vector3.ONE * rng.randf_range(0.02, 0.05), 3, 5)
		f.pop_tint()
	f.push_tint(col.darkened(0.3))
	for i in 3:
		f.box("rock", Vector3(-0.1 + rng.randf_range(-0.1, 0.1), 0.1 + i * 0.07, -0.22), Vector3(0.3, 0.012, 0.04), 0.004)
	f.pop_tint()
	Kit.skirt(f, rng, Vector3.ZERO, 0.42, 0.3, Kit.DUST, 0.15)
	return {"visibility_end": 90.0, "no_shadow": true, "idle_style": 2, "root_script": Kit.PROP_SCRIPT, "detail_extras": [Kit.fine(f, "ROCHE", 30.0)]}
