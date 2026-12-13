extends RefCounted
## Low-count pickups, built by three parametric builders driven by each blockout's bounding box and its
## dominant EGA colours (so every item keeps its size, silhouette proportions and colour identity):
##   _weapon   hand weapons lying on the ground (receiver, barrel/emitter, stock, grip, power cell, sight rail)
##   _device   protective screens / field generators / trackers (plinth, sloped casing, emitter array, glowing core)
##   _remaster small odd objects: the original polygons as bevelled enamel plates + a status light
## Detail pass 2026-10-03 ("gritty and dirty"): every builder draws through `_gritty()` (paint -> "grimy",
## panelled paint -> "hull", screens -> "screen_worn": chipped, grimy, low specular), weapons got a trigger guard,
## a scope with grimy glass, shroud vents, charge LEDs, a stencil and a sooty muzzle; devices an LED row, a warning
## plate, bolts, a cable and a stencil. The emitter colours stay bright so the pickups still read at a glance.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const Decor := preload("res://scripts/art/models_decor.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")

const MODELS := {
	"LANCEGAZ": "weapon", "LANCFLA": "weapon", "LAZLEGER": "weapon", "ARACNOPI": "weapon", "FUSIGAU": "weapon",
	"FUSION": "weapon", "PISTOFRO": "weapon", "LANCAIGU": "weapon", "LASERLOU": "weapon",
	"ECLAZER": "device", "ECHOC": "device", "ECRANFEU": "device", "ECRANSON": "device", "ECRGAZ": "device",
	"PSYCHO": "device", "CHAMTRAC": "device", "TRACEUR": "device", "AIRCON": "device",
	"SORTIE": "remaster", "PIEGE": "remaster", "CLE": "remaster", "PASSE": "remaster", "POID": "remaster",
	"PIGEON": "remaster", "LOSANGE": "remaster", "DECO": "remaster",
}

## Emitter colour per item (what it shoots / shields against).
const ENERGY := {
	"LANCEGAZ": Color(0.5, 1.0, 0.3), "LANCFLA": Color(1.0, 0.45, 0.1), "LAZLEGER": Color(1.0, 0.2, 0.15),
	"ARACNOPI": Color(0.8, 0.3, 1.0), "FUSIGAU": Color(0.3, 0.7, 1.0), "FUSION": Color(1.0, 0.8, 0.3),
	"PISTOFRO": Color(0.5, 0.9, 1.0), "LANCAIGU": Color(0.9, 0.9, 0.6), "LASERLOU": Color(1.0, 0.15, 0.1),
	"ECLAZER": Color(1.0, 0.25, 0.2), "ECHOC": Color(0.4, 0.6, 1.0), "ECRANFEU": Color(1.0, 0.5, 0.1),
	"ECRANSON": Color(0.6, 0.4, 1.0), "ECRGAZ": Color(0.5, 1.0, 0.3), "PSYCHO": Color(1.0, 0.3, 0.9),
	"CHAMTRAC": Color(0.3, 1.0, 0.9), "TRACEUR": Color(0.3, 1.0, 0.4), "AIRCON": Color(0.6, 0.9, 1.0),
}


## Switch a builder to the worn material variants.
static func _gritty(k: MeshKit) -> void:
	k.key_map = {"paint": "grimy", "paint_panel": "hull", "screen": "screen_worn"}


static func _name(rng: RandomNumberGenerator) -> String:
	return String(rng.get_meta("model", ""))


## Face colours sorted by total area (most used first), as muted realistic tints.
static func _palette(m: Model3D) -> Array:
	var area := {}
	var s := Model3D.unit_scale
	for fi in m.faces.size():
		var f: PackedInt32Array = m.faces[fi]
		if f.size() < 3:
			continue
		var a := 0.0
		for i in range(1, f.size() - 1):
			a += ((m.vertices[f[i]] - m.vertices[f[0]]) * s).cross((m.vertices[f[i + 1]] - m.vertices[f[0]]) * s).length() * 0.5
		var c := m.face_colors[fi] & 15
		area[c] = area.get(c, 0.0) + a
	var keys := area.keys()
	keys.sort_custom(func(x, y): return area[x] > area[y])
	var out := []
	for c in keys:
		out.append(Parts.ega(c))
	while out.size() < 3:
		out.append(Parts.DARK_STEEL if out.size() == 1 else Parts.STEEL)
	return out


# =====================================================================================================
static func weapon(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	_gritty(k)
	var n := _name(rng)
	var m := Model3D.load_model(n + ".3D")
	var box := m.aabb()
	var pal := _palette(m)
	var energy: Color = ENERGY.get(n, Color(1, 0.5, 0.2))
	# muzzle = the thinner end along X
	var s := Model3D.unit_scale
	var lo := 0.0
	var hi := 0.0
	for v in m.vertices:
		var p := v * s
		if p.x < box.position.x + box.size.x * 0.25:
			lo = maxf(lo, p.y)
		if p.x > box.end.x - box.size.x * 0.25:
			hi = maxf(hi, p.y)
	var dir := -1.0 if lo <= hi else 1.0          # direction from the butt towards the muzzle
	var L := box.size.x
	var H := maxf(box.size.y, 0.2)
	var W := clampf(box.size.z, 0.12, 0.5)
	var cx := box.get_center().x
	var cz := box.get_center().z
	var X := func(t: float) -> float: return cx + dir * (t - 0.5) * L   # t 0 = butt, 1 = muzzle
	var body: Color = (pal[0] as Color).lerp(Color(0.32, 0.33, 0.35), 0.45)
	var trim: Color = (pal[1] as Color).lerp(Color(0.3, 0.3, 0.3), 0.35)
	var yb := H * 0.55
	# receiver
	k.push_tint(body)
	k.box("paint", Vector3((X.call(0.3) + X.call(0.72)) * 0.5, yb, cz), Vector3(L * 0.42, H * 0.42, W * 0.7), 0.025)
	k.pop_tint()
	k.push_tint(trim)
	k.box("paint_panel", Vector3((X.call(0.34) + X.call(0.68)) * 0.5, yb + H * 0.02, cz), Vector3(L * 0.3, H * 0.3, W * 0.74), 0.015)
	k.pop_tint()
	# barrel / emitter with shroud rings
	var r := clampf(H * 0.1, 0.02, 0.07)
	var b0 := Vector3(X.call(0.7), yb + H * 0.05, cz)
	var b1 := Vector3(X.call(1.0), yb + H * 0.05, cz)
	k.push_tint(Color(0.18, 0.18, 0.2))
	k.rod("steel", b0, b1, r, 12)
	k.pop_tint()
	k.push_tint(trim.lightened(0.1))
	for i in 3:
		var p := b0.lerp(b1, 0.2 + i * 0.25)
		k.rod("steel", p - Vector3(dir * 0.015, 0, 0), p + Vector3(dir * 0.015, 0, 0), r * 1.45, 12)
	k.pop_tint()
	k.push_tint(energy)
	k.push(Transform3D(Basis(Vector3.BACK, PI / 2 * dir), b1))
	k.disc("glow", Vector3(0, 0.002, 0), r * 0.7, 12, true)
	k.pop()
	k.pop_tint()
	# stock (tapered) and grip
	k.push_tint((pal[2] as Color).lerp(Color(0.2, 0.18, 0.16), 0.5))
	var sx0: float = X.call(0.32)
	var sx1: float = X.call(0.02)
	Parts.hexa(k, "plastic", [Vector3(sx0, yb - H * 0.15, cz - W * 0.25), Vector3(sx1, H * 0.12, cz - W * 0.22), Vector3(sx1, H * 0.12, cz + W * 0.22), Vector3(sx0, yb - H * 0.15, cz + W * 0.25),
		Vector3(sx0, yb + H * 0.15, cz - W * 0.25), Vector3(sx1, H * 0.55, cz - W * 0.22), Vector3(sx1, H * 0.55, cz + W * 0.22), Vector3(sx0, yb + H * 0.15, cz + W * 0.25)], 1.0)
	k.pop_tint()
	k.push_tint(Color(0.1, 0.1, 0.1))
	k.push(Transform3D(Basis(Vector3.BACK, dir * 0.35), Vector3(X.call(0.36), yb - H * 0.3, cz)))
	k.box("rubber", Vector3.ZERO, Vector3(L * 0.06, H * 0.42, W * 0.5), 0.015)
	k.pop()
	k.pop_tint()
	# power cell / canister under the barrel
	k.push_tint((pal[1] as Color).lerp(Color(0.5, 0.5, 0.5), 0.3))
	k.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(X.call(0.62), yb - H * 0.22, cz)))
	k.cyl("paint", Vector3(0, -L * 0.1, 0), H * 0.13, H * 0.13, L * 0.2, 12)
	k.pop()
	k.pop_tint()
	k.push_tint(energy)
	k.box("glow_soft", Vector3(X.call(0.5), yb + H * 0.22, cz - W * 0.36), Vector3(L * 0.18, H * 0.04, 0.006))
	k.pop_tint()
	# sight rail
	k.push_tint(Color(0.15, 0.15, 0.16))
	k.box("steel", Vector3(X.call(0.52), yb + H * 0.24, cz), Vector3(L * 0.3, H * 0.05, W * 0.2), 0.005)
	k.cyl("steel", Vector3(X.call(0.45), yb + H * 0.26, cz), 0.03, 0.03, H * 0.12, 8)
	k.pop_tint()
	# scope on the rail: tube, mounts, grimy lenses
	var so := Vector3(X.call(0.44), yb + H * 0.36, cz)
	var se := Vector3(X.call(0.62), yb + H * 0.36, cz)
	var sr := clampf(H * 0.07, 0.015, 0.04)
	k.push_tint(Color(0.12, 0.12, 0.13))
	k.rod("grimy", so, se, sr, 10)
	k.rod("grimy", so - (se - so).normalized() * 0.01, so + (se - so).normalized() * 0.02, sr * 1.3, 10)
	k.pop_tint()
	for e in [so, se]:
		var d: Vector3 = (e - (se + so) * 0.5).normalized()
		k.push(Transform3D(Basis(Vector3.BACK, -d.x * PI / 2), e + d * 0.001))
		k.disc("grimy_glass", Vector3.ZERO, sr * 0.85, 10, true)
		k.pop()
	# trigger guard and trigger
	var tg0 := Vector3(X.call(0.33), yb - H * 0.2, cz)
	var tg1 := Vector3(X.call(0.48), yb - H * 0.2, cz)
	k.push_tint(Color(0.1, 0.1, 0.1))
	k.tube("steel", [tg0, tg0 + Vector3(dir * L * 0.02, -H * 0.18, 0), tg1 + Vector3(0, -H * 0.18, 0), tg1], [0.006, 0.006, 0.006, 0.006], 5, false)
	k.box("steel", Vector3(X.call(0.4), yb - H * 0.28, cz), Vector3(0.01, H * 0.12, 0.012))
	k.pop_tint()
	# shroud vents and charge LEDs on both sides of the receiver, a stencil, scuffs
	for sd in [-1.0, 1.0]:
		var zf: float = cz + sd * W * 0.372
		k.push_tint(Color(0.03, 0.03, 0.03))
		for i in 4:
			k.box("rubber", Vector3(X.call(0.56 + i * 0.03), yb + H * 0.05, zf), Vector3(L * 0.012, H * 0.18, 0.004))
		k.pop_tint()
		for i in 3:
			k.push_tint(energy if i < 2 else Color(0.08, 0.08, 0.08))
			k.box("glow_soft" if i < 2 else "rubber", Vector3(X.call(0.38 + i * 0.03), yb + H * 0.12, cz + sd * W * 0.371), Vector3(L * 0.012, L * 0.012, 0.004))
			k.pop_tint()
		k.push(PropKit.plane_xf(Vector3(X.call(0.5), yb - H * 0.08, cz + sd * W * 0.371), Vector3(sd, 0, 0), Vector3(0, 0, sd)))
		PropKit.digits(k, str(100 + hash(n) % 900), 0.0, 0.0, H * 0.1, PropKit.STENCIL, 0.002)
		PropKit.streak(k, L * 0.08, H * 0.05, L * 0.04, H * 0.15, PropKit.DIRT, 0.0025)
		k.pop()
	# sooty muzzle
	k.push_tint(Color(0.08, 0.07, 0.06))
	k.rod("soot", b1 - Vector3(dir * L * 0.06, 0, 0), b1 + Vector3(dir * 0.003, 0, 0), r * 1.12, 12)
	k.pop_tint()
	return {"visibility_end": 70.0}


# =====================================================================================================
static func device(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	_gritty(k)
	var n := _name(rng)
	var m := Model3D.load_model(n + ".3D")
	var box := m.aabb()
	var pal := _palette(m)
	var energy: Color = ENERGY.get(n, Color(0.4, 0.9, 1.0))
	var c := box.get_center()
	var hx := box.size.x * 0.5
	var hz := box.size.z * 0.5
	var H := box.size.y
	var body: Color = (pal[0] as Color).lerp(Color(0.45, 0.46, 0.48), 0.4)
	var trim: Color = (pal[1] as Color).lerp(Color(0.35, 0.35, 0.36), 0.35)
	# plinth
	k.push_tint(Parts.DARK_STEEL)
	k.box("paint", Vector3(c.x, 0.04, c.z), Vector3(hx * 2, 0.08, hz * 2), 0.02)
	k.pop_tint()
	# sloped casing
	var b := [Vector3(c.x - hx * 0.92, 0.08, c.z - hz * 0.92), Vector3(c.x + hx * 0.92, 0.08, c.z - hz * 0.92), Vector3(c.x + hx * 0.92, 0.08, c.z + hz * 0.92), Vector3(c.x - hx * 0.92, 0.08, c.z + hz * 0.92)]
	var t := [Vector3(c.x - hx * 0.6, H * 0.62, c.z - hz * 0.6), Vector3(c.x + hx * 0.6, H * 0.62, c.z - hz * 0.6), Vector3(c.x + hx * 0.6, H * 0.62, c.z + hz * 0.6), Vector3(c.x - hx * 0.6, H * 0.62, c.z + hz * 0.6)]
	for i in 4:
		var j := (i + 1) % 4
		k.push_tint(body if i % 2 == 0 else body.darkened(0.12))
		Parts.slab(k, "paint_panel", b[i], b[j], t[j], t[i], 0.04)
		k.pop_tint()
	k.push_tint(trim)
	k.box("paint", Vector3(c.x, H * 0.64, c.z), Vector3(hx * 1.3, 0.05, hz * 1.3), 0.015)
	k.pop_tint()
	# front vent + screen on the -Z slope
	var fx := Parts.wall_xf(b[1], b[0], t[1])
	k.push(fx * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.045)))
	var fw: float = (b[0] as Vector3).distance_to(b[1])
	Parts.vent(k, fw * 0.3, H * 0.2, fw * 0.3, H * 0.18, Parts.DARK_STEEL)
	k.panel("screen", Vector3(fw * 0.55, H * 0.12, 0.0), Vector3(fw * 0.3, 0, 0), Vector3(0, H * 0.22, 0))
	# status LEDs above the vent, one blinking in the item's colour
	for i in 3:
		PropKit.led(k, fw * (0.2 + i * 0.07), H * 0.36, energy if i == 0 else (Color(0.2, 1.0, 0.3) if i == 1 else Color(1.0, 0.3, 0.1)), minf(0.018, fw * 0.03), 0.0, "glow_blink" if i == 0 else "glow")
	PropKit.streak(k, fw * 0.75, H * 0.1, fw * 0.08, H * 0.12, PropKit.OIL, 0.003)
	k.pop()
	# warning plate on one side slope, a stencil on the back slope
	var sx := Parts.wall_xf(b[2], b[1], t[2])
	k.push(sx * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.045)))
	var sw: float = (b[1] as Vector3).distance_to(b[2])
	PropKit.warning(k, sw * 0.5, H * 0.25, minf(0.12, sw * 0.25))
	k.pop()
	var bx := Parts.wall_xf(b[3], b[2], t[3])
	k.push(bx * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.045)))
	PropKit.digits(k, str(hash(n) % 90 + 10), fw * 0.5, H * 0.25, minf(0.06, H * 0.12))
	k.pop()
	# plinth bolts and a power cable running off to the side
	PropKit.bolt_row(k, Vector3(c.x - hx * 0.9, 0.085, c.z - hz * 0.95), Vector3(c.x + hx * 0.9, 0.085, c.z - hz * 0.95), 4)
	PropKit.cable(k, Vector3(c.x + hx * 0.85, 0.12, c.z + hz * 0.5), Vector3(c.x + hx * 1.0, 0.0, c.z + hz * 0.95), 0.012, 0.02)
	# emitter array: a dish or a ring of prongs around a glowing core
	var top := Vector3(c.x, H * 0.66, c.z)
	var core_r := minf(hx, hz) * 0.28
	k.push_tint(Color(0.2, 0.2, 0.22))
	k.cyl("steel", top, core_r * 1.4, core_r * 1.1, H * 0.08, 14)
	k.pop_tint()
	k.push_tint(energy)
	k.sphere("glow", top + Vector3(0, H * 0.12, 0), Vector3.ONE * core_r * 0.8, 6, 12)
	k.pop_tint()
	var prongs := 3 + (hash(n) % 4)
	k.push_tint((pal[2] as Color).lerp(Color(0.6, 0.6, 0.6), 0.4))
	for i in prongs:
		var a := i * TAU / prongs
		var d := Vector3(cos(a), 0, sin(a))
		k.rod("steel", top + d * core_r * 1.2, top + d * core_r * 1.8 + Vector3(0, H * 0.3, 0), 0.015, 6, true, 0.008)
		k.push_tint(energy)
		k.sphere("glow", top + d * core_r * 1.8 + Vector3(0, H * 0.31, 0), Vector3.ONE * 0.018, 3, 6)
		k.pop_tint()
	k.pop_tint()
	# side handles
	k.push_tint(Parts.DARK_STEEL)
	for s in [-1.0, 1.0]:
		k.tube("steel", [Vector3(c.x + s * hx * 0.8, H * 0.25, c.z - hz * 0.25), Vector3(c.x + s * hx * 0.95, H * 0.3, c.z - hz * 0.2), Vector3(c.x + s * hx * 0.95, H * 0.3, c.z + hz * 0.2), Vector3(c.x + s * hx * 0.8, H * 0.25, c.z + hz * 0.25)],
			[0.015, 0.015, 0.015, 0.015], 6, false)
	k.pop_tint()
	return {"visibility_end": 90.0}


# =====================================================================================================
static func remaster(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	_gritty(k)
	var n := _name(rng)
	var m := Model3D.load_model(n + ".3D")
	Decor._from_blockout(k, m, "paint", 0.035, 0.02, 0.2, 0.0, Vector3.ZERO)
	var box := m.aabb()
	k.push_tint(Color(0.3, 0.9, 1.0))
	k.sphere("glow_blink", Vector3(box.get_center().x, box.end.y + 0.03, box.get_center().z), Vector3.ONE * 0.025, 4, 8)
	k.pop_tint()
	return {"visibility_end": 90.0}
