extends RefCounted
## Projectiles and shot models (the original's hard-coded effect models, loaded at start, 1E5D:018D): what
## NPCs, animals and turrets fire (CombatSystem.MODELS / TURRET_MODEL) and what a player shot flies on screen
## (PlayerShot.MODELS). Each keeps its blockout's origin, axes and size; a projectile flies along -Z
## (CombatSystem._place / PlayerShot look_at), so the front of every shot is -Z. Colours follow what the
## original showed through the planet palette (index 4 pale ice blue, 5 green, 6 red, 8 black, 15 white).
## Mostly self-lit (glow / laser) so a shot reads in any light; no shadows.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")

const MODELS := {
	"FROID": "froid",
	"GAZ": "gaz",
	"ARACH": "arach",
	"FUSIONP": "fusionp",
	"FLAMME": "flamme",
	"AIGUIL": "aiguil",
	"ETOUR": "etour",
	"ROBOTT": "robott",
	"MISSIL": "missil",
	"LAZER02R": "lazer02r",
}

## Centre of the shared 3 x 3 x 3-unit "ball" blockout (FROID, GAZ, ARACH, FUSIONP, FLAMME):
## x -2..1, y 0..3, z -1..2 units.
const BALL := Vector3(-0.03125, 0.09375, 0.03125)
const OPTS := {"visibility_end": 90.0, "no_shadow": true}


static func _dir(rng: RandomNumberGenerator) -> Vector3:
	var v := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
	return v.normalized() if v.length() > 0.05 else Vector3.UP


## Evenly spread unit directions (golden spiral).
static func _spread(n: int) -> Array:
	var out := []
	for i in n:
		var y := 1.0 - (i + 0.5) * 2.0 / n
		var r := sqrt(maxf(0.0, 1.0 - y * y))
		var a := i * 2.399963
		out.append(Vector3(cos(a) * r, y, sin(a) * r))
	return out


## Closed ring (torus) of radius `r`, tube radius `t`, in the plane with normal `n`, centred on `c`.
static func _ring(k: MeshKit, key: String, c: Vector3, n: Vector3, r: float, t: float, segs := 20, jag := 0.0, rng: RandomNumberGenerator = null, sides := 5) -> void:
	var u := n.cross(Vector3.UP if absf(n.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u)
	var pts := []
	var radii := []
	for i in segs + 1:
		var a := TAU * i / segs
		var off := 0.0
		if jag > 0.0 and rng and i % segs != 0:
			off = rng.randf_range(-jag, jag)
		pts.append(c + (u * cos(a) + v * sin(a)) * (r + off) + n * (off * 0.6 if i % 2 == 0 else -off * 0.6))
		radii.append(t)
	k.tube(key, pts, radii, sides, false)


## A jagged arc (electric discharge) from a to b.
static func _arc(k: MeshKit, key: String, a: Vector3, b: Vector3, r: float, jag: float, n: int, rng: RandomNumberGenerator) -> void:
	var pts := [a]
	var radii := [r * 0.5]
	var side := (b - a).cross(Vector3.UP if absf((b - a).normalized().dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross((b - a).normalized())
	for i in range(1, n):
		var t := float(i) / n
		pts.append(a.lerp(b, t) + side * rng.randf_range(-jag, jag) + up * rng.randf_range(-jag, jag))
		radii.append(r)
	pts.append(b)
	radii.append(r * 0.5)
	k.tube(key, pts, radii, 4, true)


## A tapering flame tongue / spike from `a` along `d` (length l), base radius r, in coloured segments.
static func _tongue(k: MeshKit, key: String, a: Vector3, d: Vector3, l: float, r: float, cols: Array, bend := Vector3.ZERO) -> void:
	var n: int = cols.size()
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var p0 := a + d * l * t0 + bend * t0 * t0
		var p1 := a + d * l * t1 + bend * t1 * t1
		k.push_tint(cols[i])
		k.rod(key, p0, p1, r * (1.0 - t0 * 0.92), 7, i == 0, r * (1.0 - t1 * 0.92) if i < n - 1 else 0.0005)
		k.pop_tint()


## Additive glow halo along a segment: two crossed quads with UV.y across (the `laser` shader).
static func _halo(k: MeshKit, a: Vector3, b: Vector3, w: float) -> void:
	var d := (b - a).normalized()
	for side in [Vector3.RIGHT, Vector3.UP]:
		var s: Vector3 = (side - d * side.dot(d)).normalized() * w * 0.5
		k.tri("laser", a - s, b - s, b + s, -1.0, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1))
		k.tri("laser", a - s, b + s, a + s, -1.0, Vector2(0, 0), Vector2(1, 1), Vector2(0, 1))


# =====================================================================================================
# FROID: the Sphérogel's freezing gel ball (EGA 4 = the planet palette's pale ice blue, 15 white facets):
# a glassy gel shell around a pale blue glowing core, bristling with hexagonal frost crystals.
static func froid(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var c := BALL
	k.push_tint(Color(0.5, 0.72, 1.0))
	k.sphere("glow_soft", c, Vector3.ONE * 0.045, 8, 12)
	k.pop_tint()
	k.push_tint(Color(0.85, 0.93, 1.0))
	k.sphere("glass", c, Vector3.ONE * 0.066, 10, 16)
	k.pop_tint()
	# frost crystals: slim six-sided needles growing out of the gel, white to pale blue, glossy; clusters of
	# two or three from one root
	for d0 in _spread(16):
		var n := 1 + rng.randi_range(0, 2)
		for j in n:
			var d: Vector3 = ((d0 as Vector3) + _dir(rng) * (0.15 + 0.25 * j)).normalized()
			var l := rng.randf_range(0.022, 0.045) * (1.0 - 0.3 * j)
			var r := rng.randf_range(0.0035, 0.006)
			k.push_tint(Color(0.94, 0.97, 1.0).lerp(Color(0.6, 0.76, 1.0), rng.randf()))
			var base: Vector3 = c + d * 0.05
			k.rod("chitin", base, base + d * l, r, 6, false, r * 0.9)
			k.rod("chitin", base + d * l, base + d * (l + r * 3.0), r * 0.9, 6, false, 0.0003)
			k.pop_tint()
	# rime: small frost grains on the gel
	k.push_tint(Color(0.95, 0.98, 1.0))
	for d in _spread(22):
		k.sphere("chitin", c + (d as Vector3) * 0.066, Vector3.ONE * rng.randf_range(0.004, 0.007), 3, 5)
	k.pop_tint()
	return OPTS.duplicate()


# =====================================================================================================
# GAZ: the gas launcher's gas canister (EGA 5 = the palette's green): an olive canister with a hazard band
# (nose -Z) venting a plume of yellow-green gas behind it (+Z), with glowing pockets in the plume.
static func gaz(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var c := BALL + Vector3(0, 0, -0.02)
	# the canister (nose -Z): olive shell, yellow hazard band, steel nose cap and tail ring, a glowing sight strip
	k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), c))   # lathe +Y -> -Z
	k.push_tint(Parts.ega(2).lerp(Color(0.25, 0.3, 0.18), 0.5).darkened(0.2))
	k.lathe("plastic", [Vector2(0.024, -0.03), Vector2(0.03, -0.022), Vector2(0.031, 0.012), Vector2(0.026, 0.026)], 16, true)
	k.pop_tint()
	k.push_tint(Parts.HAZARD)
	k.cyl("paint", Vector3(0, -0.012, 0), 0.0315, 0.0315, 0.01, 16, false)
	k.pop_tint()
	k.push_tint(Parts.STEEL)
	k.lathe("steel", [Vector2(0.026, 0.026), Vector2(0.02, 0.036), Vector2(0.01, 0.043), Vector2(0.0, 0.045)], 16, true)
	k.cyl("steel", Vector3(0, -0.036, 0), 0.026, 0.024, 0.008, 16, true)
	k.pop_tint()
	k.push_tint(Color(0.45, 1.0, 0.2))
	k.cyl("glow_soft", Vector3(0, 0.002, 0), 0.0312, 0.0312, 0.004, 16, false)
	k.disc("glow_soft", Vector3(0, -0.0365, 0), 0.016, 12, false)
	k.pop_tint()
	k.pop()
	# the gas venting from the tail: a plume of lumpy puffs, growing and paling towards the rear (+Z)
	for i in 9:
		var t := float(i) / 8.0
		var d := _dir(rng)
		var p := c + Vector3(d.x * (0.012 + 0.03 * t), d.y * (0.012 + 0.03 * t), 0.045 + 0.055 * t)
		var r := lerpf(0.017, 0.034, t) * rng.randf_range(0.85, 1.1)
		k.push_tint(Color(0.5, 0.75, 0.2).lerp(Color(0.74, 0.82, 0.48), t))
		k.sphere("organic_glow", p, Vector3(r, r * rng.randf_range(0.8, 1.0), r * rng.randf_range(0.9, 1.2)), 6, 10)
		k.pop_tint()
	# glowing pockets in the plume
	for i in 4:
		var t := rng.randf_range(0.1, 0.7)
		var d := _dir(rng)
		k.push_tint(Color(0.5, 1.0, 0.22))
		k.sphere("glow_soft", c + Vector3(d.x * 0.03 * t + d.x * 0.01, d.y * 0.03 * t + d.y * 0.01, 0.05 + 0.05 * t), Vector3.ONE * 0.008, 3, 6)
		k.pop_tint()
	return OPTS.duplicate()


# =====================================================================================================
# ARACH: the arachno-pistol's web glob (EGA 15 white): a wet, lumpy silk ball wrapped in strands, with
# sticky threads and droplets trailing behind (+Z).
static func arach(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var c := BALL + Vector3(0, 0, -0.01)
	var silk := Color(0.9, 0.9, 0.84)
	k.push_tint(silk)
	k.sphere("skin", c, Vector3(0.05, 0.047, 0.055), 8, 12)
	for i in 5:
		var d := _dir(rng)
		k.sphere("skin", c + d * 0.03, Vector3.ONE * rng.randf_range(0.024, 0.032), 5, 8)
	k.pop_tint()
	# wrapping strands: rings at random tilts hugging the ball
	for i in 9:
		k.push_tint(silk.lerp(Color(0.98, 0.98, 0.95), rng.randf()))
		_ring(k, "skin", c, _dir(rng), rng.randf_range(0.049, 0.056), 0.0018, 22, 0.0018, rng, 4)
		k.pop_tint()
	# loose threads spraying back and out, each ending in a droplet
	for i in 8:
		var d := _dir(rng)
		d.z = absf(d.z) + 0.6
		d = d.normalized()
		var a := c + d * 0.045
		var l := rng.randf_range(0.03, 0.06)
		var sag := Vector3(0, -rng.randf_range(0.0, 0.01), 0)
		var pts := [a, a + d * l * 0.5 + sag * 0.6, a + d * l + sag]
		k.push_tint(silk)
		k.tube("skin", pts, [0.0035, 0.0022, 0.0016], 4, false)
		k.sphere("skin", pts[2], Vector3.ONE * 0.005, 3, 6)
		k.pop_tint()
	return OPTS.duplicate()


# =====================================================================================================
# FUSIONP: the fusion rifle's plasma bolt (EGA 6 = the palette's red): a white-hot core held in three
# glowing containment rings, with solar-flare spikes licking out of it.
static func fusionp(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var c := BALL
	k.push_tint(Color(1.0, 0.9, 0.62))
	k.sphere("glow", c, Vector3.ONE * 0.034, 8, 12)
	k.pop_tint()
	# boiling plasma skin: hot lumps just out of the core
	for d in _spread(12):
		k.push_tint(Color(1.0, 0.55, 0.15).lerp(Color(1.0, 0.3, 0.05), rng.randf()))
		k.sphere("glow_soft", c + (d as Vector3) * 0.03, Vector3.ONE * rng.randf_range(0.012, 0.017), 4, 6)
		k.pop_tint()
	var tilts := [Vector3(0, 0, 1), Vector3(1, 0.4, 0.2), Vector3(-0.5, 1, 0.3)]
	for i in tilts.size():
		k.push_tint(Color(1.0, 0.22, 0.05).lerp(Color(1.0, 0.45, 0.1), i * 0.4))
		_ring(k, "glow_soft", c, (tilts[i] as Vector3).normalized(), 0.07 - i * 0.008, 0.0035, 28)
		k.pop_tint()
	for d in _spread(8):
		var dd: Vector3 = ((d as Vector3) + _dir(rng) * 0.35).normalized()
		_tongue(k, "glow_soft", c + dd * 0.03, dd, rng.randf_range(0.035, 0.055), 0.008,
			[Color(1.0, 0.6, 0.2), Color(1.0, 0.32, 0.08), Color(0.85, 0.12, 0.04)], _dir(rng) * 0.01)
	return OPTS.duplicate()


# =====================================================================================================
# FLAMME: the flamethrower's fireball (EGA 6 = red): a yellow-white core at the front, licking tongues of
# flame streaming back (+Z) from yellow through orange to deep red. (A player's flame shot leaves a trail of
# these, PlayerShot.trail.)
static func flamme(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var c := BALL + Vector3(0, 0, -0.03)
	k.push_tint(Color(1.0, 0.93, 0.7))
	k.sphere("glow", c, Vector3(0.03, 0.028, 0.034), 8, 12)
	k.pop_tint()
	var cols := []
	for i in 7:   # yellow -> orange -> deep red, in small steps
		var t := i / 6.0
		cols.append(Color(1.0, 0.76, 0.26).lerp(Color(1.0, 0.42, 0.07), minf(t * 2.0, 1.0)).lerp(Color(0.55, 0.07, 0.02), maxf(t * 2.0 - 1.0, 0.0)))
	# a mantle of flame round the core, then tongues streaming back (+Z), curling up a little
	for d in _spread(14):
		var dd := d as Vector3
		if dd.z < -0.6:
			continue
		var dir := (dd * 0.5 + Vector3(0, 0.05, 1.0)).normalized()
		var a := c + dd * 0.024
		_tongue(k, "glow_soft", a, dir, rng.randf_range(0.06, 0.11), rng.randf_range(0.014, 0.02), cols,
			Vector3(rng.randf_range(-0.015, 0.015), rng.randf_range(0.0, 0.02), 0))
	# sparks / embers
	for i in 8:
		var d := _dir(rng)
		k.push_tint(Color(1.0, 0.55, 0.15))
		k.sphere("glow", c + Vector3(d.x * 0.06, d.y * 0.05 + 0.01, 0.03 + absf(d.z) * 0.1), Vector3.ONE * 0.0045, 2, 4)
		k.pop_tint()
	return OPTS.duplicate()


# =====================================================================================================
# AIGUIL: the needle launcher's sleep dart (and the NPCs' needle / stand-in shots), a 4-unit diamond in the
# blockout (EGA 6 red): a steel hypodermic needle (tip -Z) on a glass ampoule of glowing sedative, with a
# collar and four red stabiliser vanes at the tail.
static func aiguil(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	k.push_tint(Parts.STEEL.lightened(0.2))
	k.rod("steel", Vector3(0, 0, -0.125), Vector3(0, 0, -0.04), 0.0015, 6, false, 0.0035)
	k.rod("steel", Vector3(0, 0, -0.04), Vector3(0, 0, -0.03), 0.0035, 8, false, 0.008)
	k.pop_tint()
	# ampoule: glass barrel with the glowing dose inside, steel end caps
	k.push_tint(Color(0.4, 1.0, 0.75))
	k.rod("glow_soft", Vector3(0, 0, -0.028), Vector3(0, 0, 0.02), 0.0075, 10, true)
	k.pop_tint()
	k.push_tint(Color(0.9, 0.95, 1.0))
	k.rod("glass", Vector3(0, 0, -0.03), Vector3(0, 0, 0.03), 0.011, 12, false)
	k.pop_tint()
	k.push_tint(Parts.DARK_STEEL)
	k.rod("steel", Vector3(0, 0, -0.034), Vector3(0, 0, -0.028), 0.012, 12, true)
	k.rod("steel", Vector3(0, 0, 0.028), Vector3(0, 0, 0.04), 0.012, 12, true, 0.009)
	k.rod("steel", Vector3(0, 0, 0.04), Vector3(0, 0, 0.115), 0.005, 8, true)
	k.pop_tint()
	# vanes: thin red fins, swept back, in the + pattern
	k.push_tint(Color(0.72, 0.1, 0.07))
	for i in 4:
		var a := i * PI / 2 + PI / 4
		var s := Vector3(cos(a), sin(a), 0)
		var t := Vector3(-sin(a), cos(a), 0) * 0.0012
		var p0 := Vector3(0, 0, 0.055) + s * 0.004
		var p1 := Vector3(0, 0, 0.12) + s * 0.004
		var p2 := Vector3(0, 0, 0.122) + s * 0.05
		var p3 := Vector3(0, 0, 0.09) + s * 0.05
		k.quad("plastic", p0 + t, p1 + t, p2 + t, p3 + t, -1.0, false)
		k.quad("plastic", p3 - t, p2 - t, p1 - t, p0 - t, -1.0, false)
		k.quad("plastic", p3 + t, p2 + t, p2 - t, p3 - t, 1.0, false)
		k.quad("plastic", p2 + t, p1 + t, p1 - t, p2 - t, 1.0, false)
	k.pop_tint()
	return OPTS.duplicate()


# =====================================================================================================
# ETOUR: an NPC stunner's charge (blockout: a 4-unit diamond, EGA 6): a blue-white electric ball with a cage
# of crackling arcs and short discharges reaching out of it, like the Etourdisseur's emitter (models_props).
static func etour(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	k.push_tint(Color(0.85, 0.93, 1.0))
	k.sphere("glow", Vector3.ZERO, Vector3.ONE * 0.034, 6, 10)
	k.pop_tint()
	k.push_tint(Color(0.35, 0.6, 1.0))
	_halo(k, Vector3(0, 0, -0.03), Vector3(0, 0, 0.03), 0.13)
	k.pop_tint()
	# crackling cage: jagged rings
	for i in 4:
		k.push_tint(Color(0.6, 0.82, 1.0).lerp(Color(0.95, 0.97, 1.0), rng.randf()))
		_ring(k, "glow", Vector3.ZERO, _dir(rng), rng.randf_range(0.065, 0.085), 0.0022, 14, 0.012, rng)
		k.pop_tint()
	# discharges out to the diamond's tips
	for d in [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, -0.7, -0.7), Vector3(0, 0.7, 0.7), Vector3(0, 0.7, -0.7)]:
		var dd: Vector3 = (d + _dir(rng) * 0.2).normalized()
		k.push_tint(Color(0.75, 0.88, 1.0))
		_arc(k, "glow", dd * 0.04, dd * rng.randf_range(0.1, 0.122), 0.0025, 0.01, 5, rng)
		k.pop_tint()
	return OPTS.duplicate()


# =====================================================================================================
# ROBOTT: the original loads it with the other shot models but nothing in the game fires it (a 4-unit diamond
# like AIGUIL / ETOUR, EGA 6). Remade as a robot sentry's blaster bolt: a hot orange-red slug (nose -Z) with a
# white-hot tip, an additive glow sheath and a ring of heat at the tail.
static func robott(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	k.push_tint(Color(1.0, 0.42, 0.15))
	k.sphere("glow", Vector3(0, 0, 0.01), Vector3(0.018, 0.018, 0.1), 6, 10)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.92, 0.75))
	k.sphere("glow", Vector3(0, 0, -0.07), Vector3(0.014, 0.014, 0.035), 6, 10)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.3, 0.1))
	_ring(k, "glow", Vector3(0, 0, 0.06), Vector3.BACK, 0.03, 0.004, 16)
	_ring(k, "glow", Vector3(0, 0, 0.095), Vector3.BACK, 0.02, 0.003, 14)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.35, 0.12))
	_halo(k, Vector3(0, 0, -0.1), Vector3(0, 0, 0.11), 0.09)
	k.pop_tint()
	return OPTS.duplicate()


# =====================================================================================================
# MISSIL: the missile (weapon type 11; police pods fire it). Blockout: a 10-unit diamond fuselage plate (EGA 8)
# with two delta wings (EGA 6) spanning 8 units. Dark grey fuselage (nose -Z) with a seeker dome, a red band,
# red delta wings at mid-body, four tail fins, a steel nozzle and a glowing exhaust.
static func missil(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var body := Parts.ega(8).darkened(0.25)
	var red := Color(0.7, 0.12, 0.08)
	k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))   # lathe Y -> +Z (tail)
	k.push_tint(body)
	k.lathe("paint", [Vector2(0.0, -0.3125), Vector2(0.012, -0.305), Vector2(0.024, -0.285), Vector2(0.032, -0.255),
		Vector2(0.035, -0.22), Vector2(0.035, 0.27), Vector2(0.031, 0.285)], 16, true)
	k.pop_tint()
	k.push_tint(Color(0.15, 0.17, 0.2))
	k.sphere("glass", Vector3(0, -0.3, 0), Vector3.ONE * 0.012, 4, 8)
	k.pop_tint()
	k.push_tint(red)
	k.cyl("paint", Vector3(0, -0.2, 0), 0.0355, 0.0355, 0.03, 16, false)
	k.pop_tint()
	k.push_tint(Parts.ega(14))
	k.cyl("paint", Vector3(0, -0.168, 0), 0.0355, 0.0355, 0.006, 16, false)
	k.pop_tint()
	k.push_tint(Parts.DARK_STEEL)
	k.lathe("steel", [Vector2(0.026, 0.28), Vector2(0.03, 0.3), Vector2(0.033, 0.31)], 14, true)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.6, 0.25))
	k.disc("glow", Vector3(0, 0.301, 0), 0.024, 14, true)
	k.pop_tint()
	k.pop()
	# exhaust plume (additive) behind the nozzle
	k.push_tint(Color(1.0, 0.45, 0.15))
	_halo(k, Vector3(0, 0, 0.31), Vector3(0, 0, 0.42), 0.05)
	k.pop_tint()
	# delta wings at mid-body (the blockout's wings: 4 units out at z 0, tapering to the body at +-5)
	k.push_tint(red)
	for s in [-1.0, 1.0]:
		_plate(k, [Vector3(s * 0.03, 0, -0.14), Vector3(s * 0.25, 0, 0.0), Vector3(s * 0.25, 0, 0.03), Vector3(s * 0.03, 0, 0.12)], 0.005)
	k.pop_tint()
	# tail fins (+ pattern)
	k.push_tint(body.lightened(0.1))
	for s in [-1.0, 1.0]:
		_plate(k, [Vector3(0, s * 0.03, 0.18), Vector3(0, s * 0.11, 0.26), Vector3(0, s * 0.11, 0.29), Vector3(0, s * 0.03, 0.28)], 0.004)
		_plate(k, [Vector3(s * 0.03, 0, 0.2), Vector3(s * 0.09, 0, 0.265), Vector3(s * 0.09, 0, 0.29), Vector3(s * 0.03, 0, 0.28)], 0.004)
	k.pop_tint()
	# a white stencil stripe on each wing
	k.push_tint(Color(0.85, 0.85, 0.8))
	for s in [-1.0, 1.0]:
		k.box("paint", Vector3(s * 0.2, 0.0, 0.0), Vector3(0.02, 0.0062, 0.05), 0.0)
	k.pop_tint()
	var o := OPTS.duplicate()
	o.erase("no_shadow")
	return o


## Thin flat plate from a convex outline (in one plane), thickness t, bevelled rim.
static func _plate(k: MeshKit, pts: Array, t: float) -> void:
	var n: Vector3 = ((pts[1] as Vector3) - pts[0]).cross((pts[2] as Vector3) - pts[0]).normalized() * t * 0.5
	var top := []
	var bot := []
	for p in pts:
		top.append(p + n)
		bot.append(p - n)
	k.poly("paint", top)
	var rb := bot.duplicate()
	rb.reverse()
	k.poly("paint", rb)
	for i in pts.size():
		var j := (i + 1) % pts.size()
		k.quad("paint", bot[i], bot[j], top[j], top[i], 1.0, false)


# =====================================================================================================
# LAZER02R: the laser turret's shot (two 3-unit red lines, 10 units up, at x -4 and -1): two bolts of red
# light, each a hot core with an additive halo.
static func lazer02r(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	for x in [-0.25, -0.0625]:
		var a := Vector3(x, 0.625, 0.1875)
		var b := Vector3(x, 0.625, 0.375)
		k.push_tint(Color(1.0, 0.5, 0.4))
		k.rod("glow", a + Vector3(0, 0, 0.01), b - Vector3(0, 0, 0.01), 0.005, 8, false)
		k.sphere("glow", a + Vector3(0, 0, 0.01), Vector3.ONE * 0.005, 3, 8)
		k.sphere("glow", b - Vector3(0, 0, 0.01), Vector3.ONE * 0.005, 3, 8)
		k.pop_tint()
		k.push_tint(Color(1.0, 0.12, 0.06))
		_halo(k, a - Vector3(0, 0, 0.012), b + Vector3(0, 0, 0.012), 0.04)
		k.pop_tint()
	return {"visibility_end": 120.0, "no_shadow": true, "lods": false}
