extends RefCounted
## FORMEC01, the body of every human NPC (and the player's own pod): the WARHOUND, an armoured military hover
## gunship (user decision 2026-10-02: design v1 of the four proposals; it replaced the box-cover "hover car").
##
## Back to the ORIGINAL FORMEC01.3D silhouette (33 vertices): a hull that flares out from a narrow belly to a
## flat deck the full width, a sloped glacis from a low nose lip up to the deck, a cabin whose sides lean in
## (tumblehome) to a flat roof, a raked windscreen, and the original's dorsal peak as the roof turret.
## Gunmetal-hard faceted armour: applique plates bolted on the flanks, a skirt plate, a glacis plate, an
## armoured canopy with two vision slits of dark amber glass (opaque: nobody is seen inside) and side vision
## blocks, slit headlights in the nose lip, red running lights along the waist crease, a scanner bar across the
## windscreen top (formec_signal, colour and pattern per role), a turret ring on the roof carrying a swappable
## weapon turret (by the pod's weapon: Turret child, scripts/art/formec_pod.gd), a sensor mast, exhaust grilles
## and tail light bars at the stern, four skirted hover emitters with an amber plasma field.
##
## Bodies are lofts of flat facets (`_loft`: half-profiles at a few z stations, mirrored), so they read as hard,
## machined armour; glass, stripes, slits and plates are laid onto those facets (`_fq` / `_sub` / `_slab`).
##
## Role variants share the body and differ by markings and kit (one mesh per role, shared by every NPC of it):
##   soldier   gunmetal; faction colour (livery C) on the shoulder stripe and a glacis chevron; chin guns,
##             smoke dischargers; sweeping scanner in the faction colour; heavy armour kit (Armour child) if
##             armour class >= 5
##   customs   dark teal; yellow / black chevron band over the flank plates, gold insignia on the glacis, amber
##             light bar on the scanner, scanner dish on the rear roof, stun projector under the nose
##   police    black; black / white checker band, red / blue light bar, bull bar, searchlight, loudhailer,
##             door shields, stun projector
##   merchant  weathered ochre; rear cargo platform (+ Cargo child), side panniers, lantern, amber beacon,
##             pennant
##   citizen   the cover's pale silver-white with a red band over the plates, pennant, spare oxygen bottle
## Colours come from per-instance shader parameters (formec_pod.gd): vertex colour channels select livery A
## (role paint), B (the NPC's EGA colour: unit marks, number plate) and C (the role's accent); signal lights
## likewise. Turrets (one mesh per weapon family) and the Armour / Cargo kits are separate shared meshes.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const Mats := preload("res://scripts/art/materials.gd")
const ArtBuilder := preload("res://scripts/art/art_builder.gd")
const Pod := preload("res://scripts/art/formec_pod.gd")

const MODELS := {
	"FORMEC01": "formec01",
}

const ROLES := ["citizen", "soldier", "customs", "police", "merchant"]

# vertex-colour channel selectors for formec_livery / formec_signal
const LA := Color(1, 0, 0)
const LA_DARK := Color(0.72, 0, 0)
const LA_DEEP := Color(0.5, 0, 0)
const LB := Color(0, 1, 0)
const LC := Color(0, 0, 1)
const SIG_A := Color(1, 0, 0)
const SIG_B := Color(0, 1, 0)

const EMIT := Color(1.0, 0.62, 0.32)        # amber plasma emitters (the hover field: materials.gd formec_hover)
const UNDER := Color(0.07, 0.075, 0.085)
const BLACK := Color(0.03, 0.033, 0.04)
const RED := Color(1.0, 0.06, 0.03)
const HEADLAMP := Color(0.85, 0.92, 1.0)
const GLASS := Color(1, 1, 1)
const HAZARD := Color(0.95, 0.72, 0.1)
const COPPER := Color(0.72, 0.42, 0.2)

# ---- body (metres, +Y up, front -Z; the blockout = collision spans x +-0.62, z -0.75..0.62, y 0..1.25)
## Hull half-profiles [z, [belly centre, belly edge, bottom chamfer, flank foot, flank top, shoulder, deck]].
## Edges: 0 belly, 1 bottom chamfer, 2 lower chamfer (skirt), 3 flank (applique plates), 4 shoulder chamfer
## (accent stripe), 5 deck (the glacis in the nose sections). Gaps: 0 nose lip, 1 glacis, 2 main body,
## 3 tail taper, 4 tail.
const W_HULL := [
	[-0.77, [Vector2(0, 0.25), Vector2(0.28, 0.25), Vector2(0.44, 0.26), Vector2(0.49, 0.28), Vector2(0.49, 0.31), Vector2(0.46, 0.325), Vector2(0, 0.33)]],
	[-0.67, [Vector2(0, 0.17), Vector2(0.29, 0.165), Vector2(0.51, 0.22), Vector2(0.575, 0.33), Vector2(0.575, 0.41), Vector2(0.535, 0.445), Vector2(0, 0.455)]],
	[-0.53, [Vector2(0, 0.13), Vector2(0.3, 0.13), Vector2(0.545, 0.22), Vector2(0.615, 0.37), Vector2(0.615, 0.555), Vector2(0.575, 0.6), Vector2(0, 0.61)]],
	[0.36, [Vector2(0, 0.13), Vector2(0.3, 0.13), Vector2(0.545, 0.22), Vector2(0.615, 0.37), Vector2(0.615, 0.555), Vector2(0.575, 0.6), Vector2(0, 0.61)]],
	[0.52, [Vector2(0, 0.16), Vector2(0.3, 0.16), Vector2(0.545, 0.235), Vector2(0.615, 0.38), Vector2(0.615, 0.555), Vector2(0.575, 0.6), Vector2(0, 0.61)]],
	[0.625, [Vector2(0, 0.27), Vector2(0.27, 0.27), Vector2(0.49, 0.31), Vector2(0.58, 0.4), Vector2(0.58, 0.54), Vector2(0.545, 0.58), Vector2(0, 0.59)]],
]
## Cabin half-profiles [z, [wall base, wall top, roof edge, roof centre]]. Edges: 0 wall, 1 upper side
## chamfer (side vision blocks), 2 roof. Gaps: 0 windscreen (raked, vision slits), 1 cabin, 2 rear slope.
const W_CAB := [
	[-0.46, [Vector2(0.5, 0.6), Vector2(0.495, 0.612), Vector2(0.47, 0.622), Vector2(0, 0.628)]],
	[-0.12, [Vector2(0.58, 0.6), Vector2(0.55, 0.79), Vector2(0.33, 0.93), Vector2(0, 0.945)]],
	[0.28, [Vector2(0.58, 0.6), Vector2(0.55, 0.79), Vector2(0.33, 0.93), Vector2(0, 0.945)]],
	[0.56, [Vector2(0.55, 0.6), Vector2(0.5, 0.72), Vector2(0.25, 0.8), Vector2(0, 0.81)]],
]
## Bottom of the cabin skirt (inside the hull below the deck / shoulder chamfer): seals the cabin onto the hull.
const CAB_FOOT_Y := 0.57
## Flank applique plates (v ranges on the main-body flank facet, gap 2 edge 3).
const PLATES := [[0.02, 0.33], [0.355, 0.66], [0.685, 0.98]]
## Applique plate thickness: role markings on the plates sit just above it.
const PLATE_T := 0.018
## Sensor mast on the left rear roof slope (pennants hang from it).
const MAST_FOOT := Vector3(-0.2, 0.885, 0.38)
const MAST_TOP := Vector3(-0.2, 1.24, 0.38)


static func formec01(k: MeshKit, _rng: RandomNumberGenerator) -> Dictionary:
	for role in ROLES:
		var rk := MeshKit.new()
		build_role(rk, role)
		var mesh := ArtBuilder.save_mesh(rk.commit(Mats.all(), true), "formec01_%s.res" % role)
		print("  formec01_%s tris=%d" % [role, ArtBuilder._tris(mesh)])
	for key in Pod.TURRETS:
		var tk := MeshKit.new()
		build_turret(tk, key)
		var tm := ArtBuilder.save_mesh(tk.commit(Mats.all(), true), "formec01_turret_%s.res" % key)
		print("  formec01_turret_%s tris=%d" % [key, ArtBuilder._tris(tm)])
	var parts := {
		"armour": func(kk: MeshKit) -> void: _armour(kk),
		"cargo0": func(kk: MeshKit) -> void: _cargo(kk, 0),
		"cargo1": func(kk: MeshKit) -> void: _cargo(kk, 1),
		"cargo2": func(kk: MeshKit) -> void: _cargo(kk, 2),
	}
	for key in parts:
		var pk := MeshKit.new()
		parts[key].call(pk)
		var m := ArtBuilder.save_mesh(pk.commit(Mats.all(), false), "formec01_%s.res" % key)
		print("  formec01_%s tris=%d" % [key, ArtBuilder._tris(m)])
	# the scene's default Detail = the plain civilian pod (configure() swaps the role mesh and adds the turret)
	var jets_at := build_role(k, "citizen")

	var glow := MeshInstance3D.new()
	glow.name = "HoverGlow"
	glow.mesh = ArtBuilder.save_mesh(_ground_glow(), "formec01_glow.res")
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.visibility_range_end = 60.0
	var jets := MeshInstance3D.new()
	jets.name = "Jets"
	jets.mesh = ArtBuilder.save_mesh(_jets(jets_at), "formec01_jets.res")
	jets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jets.visibility_range_end = 60.0
	return {"visibility_end": 160.0, "extras": [glow], "detail_extras": [jets],
		"script": "res://scripts/art/formec_pod.gd", "metas": {"design": "Warhound"}}


# =====================================================================================================
# faceted loft helpers

## Mean y of a half profile (the loft's inside reference).
static func _cy(p: Array) -> float:
	var y := 0.0
	for q in p:
		y += (q as Vector2).y
	return y / p.size()


## Loft of flat facets: `secs` = [[z, [Vector2(x, y) ...]], ...] half profiles (x >= 0, the same count in every
## section), mirrored to the left. Edge i (pts[i] -> pts[i+1]) uses `styles[i]` = [material key, tint]; `over`
## overrides single facets: {"si:i": [key, tint]} (si = section gap index). Caps close the first / last section.
static func _loft(k: MeshKit, secs: Array, styles: Array, over := {}, cap_front: Array = [], cap_rear: Array = []) -> void:
	var n: int = (secs[0][1] as Array).size()
	for si in secs.size() - 1:
		for i in n - 1:
			var st: Array = over.get("%d:%d" % [si, i], styles[i])
			k.push_tint(st[1])
			for s in [1.0, -1.0]:
				var q := _fq(secs, si, i, s)
				var cen: Vector3 = q[5]
				k.tri_out(st[0], q[0], q[1], q[2], cen, 0.0)
				k.tri_out(st[0], q[0], q[2], q[3], cen, 0.0)
			k.pop_tint()
	if not cap_front.is_empty():
		_cap(k, secs[0][0], secs[0][1], cap_front, true)
	if not cap_rear.is_empty():
		_cap(k, secs[-1][0], secs[-1][1], cap_rear, false)


static func _cap(k: MeshKit, z: float, pts: Array, style: Array, front: bool) -> void:
	var ring: Array = []
	for p in pts:
		ring.append(Vector3(p.x, p.y, z))
	for i in range(pts.size() - 1, -1, -1):
		if pts[i].x > 1e-4:
			ring.append(Vector3(-pts[i].x, pts[i].y, z))
	var cen := Vector3.ZERO
	for p in ring:
		cen += p
	cen /= ring.size()
	var inside := cen + Vector3(0, 0, 1.0 if front else -1.0)
	k.push_tint(style[1])
	for i in ring.size():
		k.tri_out(style[0], cen, ring[i], ring[(i + 1) % ring.size()], inside, 0.0)
	k.pop_tint()


## Facet (section gap si, edge i, side s): [a, b, c, d, outward normal, loft inside point]; a/b at the first
## section (b = pts[i+1]), d/c at the next one. Facet coordinates: u along the profile (a -> b), v along z (a -> d).
static func _fq(secs: Array, si: int, i: int, s: float) -> Array:
	var z0: float = secs[si][0]
	var z1: float = secs[si + 1][0]
	var p0: Array = secs[si][1]
	var p1: Array = secs[si + 1][1]
	var a := Vector3(p0[i].x * s, p0[i].y, z0)
	var b := Vector3(p0[i + 1].x * s, p0[i + 1].y, z0)
	var c := Vector3(p1[i + 1].x * s, p1[i + 1].y, z1)
	var d := Vector3(p1[i].x * s, p1[i].y, z1)
	var cen := Vector3(0, (_cy(p0) + _cy(p1)) * 0.5, (z0 + z1) * 0.5)
	var n := (b - a).cross(d - a)
	if n.length_squared() < 1e-10:
		n = (c - b).cross(d - b)
	if n.length_squared() < 1e-10:
		n = (c - a).cross(d - b)
	n = n.normalized()
	if n.dot((a + b + c + d) * 0.25 - cen) < 0.0:
		n = -n
	return [a, b, c, d, n, cen]


static func _bil(q: Array, u: float, v: float) -> Vector3:
	var a: Vector3 = q[0]
	var b: Vector3 = q[1]
	var c: Vector3 = q[2]
	var d: Vector3 = q[3]
	return a.lerp(b, u).lerp(d.lerp(c, u), v)


## Flat quad laid onto a facet (u0..u1, v0..v1), `off` metres out along the facet normal.
static func _sub(k: MeshKit, key: String, q: Array, u0: float, u1: float, v0: float, v1: float, off := 0.002, e := 0.0) -> void:
	var n: Vector3 = q[4]
	var A := _bil(q, u0, v0) + n * off
	var B := _bil(q, u1, v0) + n * off
	var C := _bil(q, u1, v1) + n * off
	var D := _bil(q, u0, v1) + n * off
	var cen := (A + B + C + D) * 0.25 - n
	k.tri_out(key, A, B, C, cen, e)
	k.tri_out(key, A, C, D, cen, e)


## Raised plate on a facet: top face `t` out, side walls down into the facet (armour, frames, slats).
static func _slab(k: MeshKit, key: String, q: Array, u0: float, u1: float, v0: float, v1: float, t: float, inset := 0.0) -> void:
	var n: Vector3 = q[4]
	var base := [_bil(q, u0, v0) - n * 0.003, _bil(q, u1, v0) - n * 0.003, _bil(q, u1, v1) - n * 0.003, _bil(q, u0, v1) - n * 0.003]
	var mid: Vector3 = (base[0] + base[1] + base[2] + base[3]) * 0.25
	var top: Array = []
	for p in base:
		var pp: Vector3 = p
		top.append(pp + n * (t + 0.003) + (mid - pp) * inset)
	var cen: Vector3 = mid + n * (t * 0.5)
	k.tri_out(key, top[0], top[1], top[2], cen - n * 2.0, 0.0)
	k.tri_out(key, top[0], top[2], top[3], cen - n * 2.0, 0.0)
	for j in 4:
		var j1 := (j + 1) % 4
		k.tri_out(key, base[j], base[j1], top[j1], cen, 1.0)
		k.tri_out(key, base[j], top[j1], top[j], cen, 1.0)


## Point on a section profile (index i, side s).
static func _sp(secs: Array, si: int, i: int, s := 1.0) -> Vector3:
	var p: Vector2 = secs[si][1][i]
	return Vector3(p.x * s, p.y, secs[si][0])


## Local frame at `o` with +Z along `n` (lamps, lenses, emblems).
static func _frame(o: Vector3, n: Vector3) -> Transform3D:
	var z := n.normalized()
	var x := Vector3.UP.cross(z)
	if x.length() < 0.1:
		x = Vector3.RIGHT
	x = x.normalized()
	return Transform3D(Basis(x, z.cross(x), z), o)


## Rectangular lamp / light strip: bezel box + emissive face.
static func _rlamp(k: MeshKit, o: Vector3, n: Vector3, w: float, h: float, col: Color, key := "glow", bezel := BLACK) -> void:
	k.push(_frame(o, n))
	k.push_tint(bezel)
	k.box("paint", Vector3(0, 0, -0.004), Vector3(w + 0.014, h + 0.014, 0.016), 0.003)
	k.pop_tint()
	k.push_tint(col)
	k.box(key, Vector3(0, 0, 0.005), Vector3(w, h, 0.004))
	k.pop_tint()
	k.pop()


## Hover emitter under the belly at `c` (c.y = belly): housing ring, glowing disc, stator vanes.
static func _emitter(k: MeshKit, c: Vector3, r: float, col: Color, housing := Color(0.16, 0.17, 0.19)) -> void:
	k.push_tint(housing)
	k.cyl("steel", c + Vector3(0, -0.05, 0), r * 1.22, r * 1.12, 0.06, 14, false)
	k.pop_tint()
	k.push_tint(housing.lightened(0.2))
	k.push(Transform3D(Basis.IDENTITY, c + Vector3(0, -0.056, 0)))
	k.lathe("steel", [Vector2(r * 0.95, 0.02), Vector2(r * 1.3, 0.0), Vector2(r * 1.32, 0.012)], 14, true)
	k.pop()
	k.pop_tint()
	k.push_tint(col)
	k.disc("formec_emitter", c + Vector3(0, -0.042, 0), r, 14, false)
	k.pop_tint()
	k.push_tint(Color(0.08, 0.08, 0.09))
	for i in 3:
		k.push(Transform3D(Basis(Vector3.UP, i * PI / 3), c + Vector3(0, -0.048, 0)))
		k.box("steel", Vector3.ZERO, Vector3(r * 1.9, 0.008, 0.008))
		k.pop()
	k.pop_tint()


## Convex polygon facing `out` (a direction).
static func _poly_out(k: MeshKit, key: String, pts: Array, out: Vector3) -> void:
	var cen := Vector3.ZERO
	for p in pts:
		cen += p
	cen /= pts.size()
	for i in range(1, pts.size() - 1):
		k.tri_out(key, pts[0], pts[i], pts[i + 1], cen - out)


## Diagonal stripes on a facet region: background (key_bg / col_bg) with `n_str` slanted stripes (key_fg /
## col_fg) along v (hazard stripes, customs chevrons).
static func _stripes(k: MeshKit, q: Array, u0: float, u1: float, v0: float, v1: float, n_str: int, off: float,
		key_bg: String, col_bg: Color, key_fg: String, col_fg: Color) -> void:
	k.push_tint(col_bg)
	_sub(k, key_bg, q, u0, u1, v0, v1, off)
	k.pop_tint()
	k.push_tint(col_fg)
	var n: Vector3 = q[4]
	var w := (v1 - v0) / (n_str * 2.0)
	for j in n_str:
		var a := v0 + w * (2 * j) + w * 0.5
		var A := _bil(q, u0, a) + n * (off + 0.001)
		var B := _bil(q, u1, minf(a + w, v1)) + n * (off + 0.001)
		var C := _bil(q, u1, minf(a + 2.0 * w, v1)) + n * (off + 0.001)
		var D := _bil(q, u0, minf(a + w, v1)) + n * (off + 0.001)
		var cen := (A + B + C + D) * 0.25 - n
		k.tri_out(key_fg, A, B, C, cen)
		k.tri_out(key_fg, A, C, D, cen)
	k.pop_tint()


## Small bolt head on a surface point.
static func _bolt(k: MeshKit, p: Vector3) -> void:
	k.sphere("steel", p, Vector3(0.008, 0.008, 0.008), 2, 6)


# =====================================================================================================
# the pod

## Builds one role mesh; returns the jet tops (the hover-field cones hang below them).
static func build_role(k: MeshKit, role: String) -> Array:
	var jets := _hull(k)
	_scanner(k, role)
	match role:
		"soldier": _kit_soldier(k)
		"customs": _kit_customs(k)
		"police": _kit_police(k)
		"merchant": _kit_merchant(k)
		_: _kit_citizen(k)
	return jets


## The Warhound body shared by every role.
static func _hull(k: MeshKit) -> Array:
	var hs := [["paint", UNDER], ["paint", Color(0.1, 0.105, 0.11)], ["formec_livery", LA_DARK], ["formec_livery", LA],
		["formec_livery", LA], ["formec_livery", LA]]
	_loft(k, W_HULL, hs, {}, ["formec_livery", LA_DEEP], ["formec_livery", LA_DEEP])
	var cs := [["formec_livery", LA_DARK], ["formec_livery", LA], ["formec_livery", LA]]
	_loft(k, W_CAB, cs, {}, ["formec_livery", LA_DARK], ["formec_livery", LA_DARK])
	# Seal the cabin onto the hull (bug fix 2026-10-03, "gap between base and cockpit at eye level"): the cabin is
	# an open-bottomed shell, so without the front cap the windscreen's lower edge (y 0.6 at the corners up to
	# 0.628 on the centre line) left a slit above the deck (0.61) that, seen level from the player's eye (0.625),
	# showed the background through the empty cabin; and where the deck dips aft of z 0.52 (0.592 at the rear
	# corners) the wall base (0.6) floated over it. The front cap closes the slit; a skirt below every wall base
	# reaches down into the hull (hidden inside the shoulder chamfer), so there is no see-through seam at any bob.
	var foot: Array = []
	for sec in W_CAB:
		var wb: Vector2 = sec[1][0]
		foot.append([sec[0], [Vector2(wb.x, CAB_FOOT_Y), wb]])
	_loft(k, foot, [["formec_livery", LA_DARK]])

	for s in [1.0, -1.0]:
		# armoured canopy: two vision slits of dark amber glass across the windscreen and its corner facets
		var ws := _fq(W_CAB, 0, 2, s)
		var wc := _fq(W_CAB, 0, 1, s)
		k.push_tint(GLASS)
		for band in [[0.5, 0.6], [0.7, 0.77]]:
			_sub(k, "formec_glass", ws, 0.0, 0.96, band[0], band[1], 0.003)
			_sub(k, "formec_glass", wc, 0.08, 1.0, band[0], band[1], 0.003)
		k.pop_tint()
		k.push_tint(Color(0.9, 0.05, 0.02))
		_sub(k, "glow_soft", ws, 0.0, 0.96, 0.505, 0.52, 0.0045)
		_sub(k, "glow_soft", wc, 0.08, 1.0, 0.505, 0.52, 0.0045)
		k.pop_tint()
		# side vision block
		var side := _fq(W_CAB, 1, 1, s)
		k.push_tint(BLACK)
		_slab(k, "paint", side, 0.1, 0.62, 0.06, 0.42, 0.006)
		k.pop_tint()
		k.push_tint(GLASS)
		_sub(k, "formec_glass", side, 0.18, 0.54, 0.1, 0.38, 0.0105)
		k.pop_tint()
		# applique armour on the flanks (three bevelled, bolted plates) + a lower skirt plate
		var fl := _fq(W_HULL, 2, 3, s)
		for zr in PLATES:
			k.push_tint(LA_DARK)
			_slab(k, "formec_livery", fl, 0.06, 0.94, zr[0], zr[1], PLATE_T, 0.03)
			k.pop_tint()
			k.push_tint(Color(0.3, 0.31, 0.32))
			for uu in [0.2, 0.8]:
				for vv in [zr[0] + 0.03, zr[1] - 0.03]:
					_bolt(k, _bil(fl, uu, vv) + (fl[4] as Vector3) * (PLATE_T + 0.004))
			k.pop_tint()
		# unit mark (livery B, the NPC's own colour) on the front plate
		k.push_tint(LB)
		_sub(k, "formec_livery", fl, 0.22, 0.42, PLATES[0][0] + 0.05, PLATES[0][0] + 0.1, PLATE_T + 0.0025)
		k.pop_tint()
		var lf := _fq(W_HULL, 2, 2, s)
		k.push_tint(Color(0.12, 0.125, 0.13))
		_slab(k, "paint", lf, 0.35, 0.9, 0.03, 0.97, 0.012)
		k.pop_tint()
		# accent stripe (livery C) along the shoulder chamfer, main body and tail taper
		k.push_tint(LC)
		for si in [2, 3]:
			_sub(k, "formec_livery", _fq(W_HULL, si, 4, s), 0.2, 0.8, 0.0, 1.0, 0.0015)
		k.pop_tint()
		# red running lights along the waist crease
		k.push_tint(RED)
		k.rod("glow", _sp(W_HULL, 1, 3, s) + Vector3(0.006 * s, 0, 0.0), _sp(W_HULL, 2, 3, s) + Vector3(0.006 * s, 0, 0.04), 0.006, 6)
		k.pop_tint()
		# glacis armour plate + slit headlights in the nose lip
		var gl := _fq(W_HULL, 0, 5, s)
		k.push_tint(LA_DARK)
		_slab(k, "formec_livery", _fq(W_HULL, 1, 5, s), 0.05, 0.9, 0.08, 0.92, 0.014, 0.04)
		k.pop_tint()
		_rlamp(k, Vector3(0.3 * s, 0.29, -0.772), Vector3(0, 0.1, -1), 0.13, 0.018, HEADLAMP)
		_rlamp(k, _bil(gl, 0.25, 0.5) + (gl[4] as Vector3) * 0.002, gl[4], 0.05, 0.02, HEADLAMP)
		# rear: tail light bars + exhaust grilles
		k.push_tint(RED)
		k.box("glow", Vector3(0.4 * s, 0.47, 0.625), Vector3(0.16, 0.03, 0.01))
		k.pop_tint()
		k.push_tint(BLACK)
		k.box("paint", Vector3(0.2 * s, 0.37, 0.625), Vector3(0.18, 0.12, 0.03), 0.006)
		k.pop_tint()
		k.push_tint(Color(0.22, 0.23, 0.24))
		for j in 4:
			k.box("steel", Vector3(0.2 * s, 0.33 + j * 0.027, 0.64), Vector3(0.16, 0.01, 0.012))
		k.pop_tint()
		k.push_tint(Color(1.0, 0.4, 0.1))
		k.box("glow_soft", Vector3(0.2 * s, 0.37, 0.636), Vector3(0.15, 0.1, 0.004))
		k.pop_tint()
	# number plate (livery B) between the exhausts
	k.push_tint(BLACK)
	k.box("paint", Vector3(0, 0.52, 0.622), Vector3(0.16, 0.06, 0.01), 0.004)
	k.pop_tint()
	k.push_tint(LB)
	k.box("formec_livery", Vector3(0, 0.52, 0.627), Vector3(0.14, 0.045, 0.004))
	k.pop_tint()
	# turret ring on the roof (the original's dorsal peak): the Turret child turns on it
	var ring := Vector3(Pod.TURRET_PIVOT.x, 0.925, Pod.TURRET_PIVOT.z)
	k.push_tint(Color(0.1, 0.105, 0.11))
	k.cyl("paint", ring, 0.2, 0.19, 0.045, 20)
	k.pop_tint()
	k.push_tint(Color(0.26, 0.27, 0.28))
	for i in 8:
		var a := TAU * i / 8.0
		_bolt(k, ring + Vector3(cos(a) * 0.192, 0.047, sin(a) * 0.192))
	k.pop_tint()
	# sensor mast on the rear roof slope, with a red tip light
	k.push_tint(Color(0.15, 0.15, 0.16))
	k.box("paint", MAST_FOOT + Vector3(0, 0.01, 0), Vector3(0.06, 0.04, 0.06), 0.008)
	k.rod("steel", MAST_FOOT, MAST_TOP, 0.008, 6)
	k.pop_tint()
	k.push_tint(RED)
	k.sphere("glow", MAST_TOP + Vector3(0, 0.005, 0), Vector3(0.012, 0.012, 0.012), 3, 8)
	k.pop_tint()
	# deck vents behind the cabin
	k.push_tint(BLACK)
	k.box("paint", Vector3(0, 0.61, 0.6), Vector3(0.5, 0.02, 0.03))
	k.pop_tint()
	# skirted emitter nacelles
	var jets := []
	for s in [1.0, -1.0]:
		for z in [-0.34, 0.2]:
			var c := Vector3(s * 0.19, 0.13, z)
			k.push_tint(Color(0.12, 0.125, 0.13))
			k.box("paint", c, Vector3(0.24, 0.05, 0.24), 0.015)
			k.pop_tint()
			_emitter(k, c, 0.075, EMIT)
			jets.append(c + Vector3(0, -0.05, 0))
	return jets


## Scanner bar across the windscreen top (formec_signal; colour / flash pattern per role, formec_pod.gd);
## customs and police carry their light bars on it.
static func _scanner(k: MeshKit, role: String) -> void:
	k.push_tint(BLACK)
	k.box("paint", Vector3(0, 0.915, -0.15), Vector3(0.62, 0.06, 0.08), 0.012)
	k.pop_tint()
	if role == "police":
		for s in [-1.0, 1.0]:
			k.push_tint(SIG_A if s < 0.0 else SIG_B)
			k.box("formec_signal", Vector3(0.13 * s, 0.915, -0.191), Vector3(0.25, 0.016, 0.004))
			k.pop_tint()
	else:
		k.push_tint(SIG_A)
		k.box("formec_signal", Vector3(0, 0.915, -0.191), Vector3(0.52, 0.016, 0.004))
		k.pop_tint()
	if role != "police" and role != "customs":
		return
	# light bar on top of the scanner housing: 8 cells, red / blue halves (police) or all amber (customs)
	k.push_tint(Color(0.12, 0.12, 0.13))
	k.box("paint", Vector3(0, 0.95, -0.15), Vector3(0.62, 0.012, 0.08), 0.004)
	k.pop_tint()
	for i in 8:
		var x := -0.3 + (i + 0.5) * 0.075
		k.push_tint(SIG_A if role == "customs" or x < 0.0 else SIG_B)
		k.box("formec_signal", Vector3(x, 0.975, -0.15), Vector3(0.066, 0.04, 0.07), 0.012)
		k.pop_tint()
	k.push_tint(Color(0.9, 0.9, 0.9))
	k.box("plastic", Vector3(0, 0.975, -0.15), Vector3(0.03, 0.045, 0.072), 0.008)
	k.pop_tint()


## Pennant on the sensor mast (livery B, the NPC's colour).
static func _pennant(k: MeshKit) -> void:
	var top := MAST_TOP + Vector3(0, -0.03, 0)
	k.push_tint(LB)
	for s in [1.0, -1.0]:
		var o := Vector3(0.002 * s, 0, 0)
		k.tri_out("formec_livery", top + o, top + Vector3(0, -0.09, 0) + o, top + Vector3(0, -0.045, 0.16) + o, top - Vector3(s, 0, 0))
	k.pop_tint()


## Stun projector under the nose (customs, police).
static func _stun_gun(k: MeshKit) -> void:
	var p := Vector3(0, 0.19, -0.7)
	k.push_tint(Color(0.12, 0.125, 0.13))
	k.box("paint", p + Vector3(0, 0.0, 0.1), Vector3(0.09, 0.06, 0.16), 0.014)
	k.pop_tint()
	k.push_tint(Parts.STEEL)
	k.rod("steel", p, p + Vector3(0, 0, -0.11), 0.014, 8)
	k.pop_tint()
	k.push_tint(Color(0.4, 0.7, 1.0))
	k.sphere("glow", p + Vector3(0, 0, -0.115), Vector3.ONE * 0.016, 3, 8)
	k.pop_tint()


# =====================================================================================================
# role kits

static func _kit_soldier(k: MeshKit) -> void:
	for s in [1.0, -1.0]:
		# chin guns
		k.push_tint(Color(0.1, 0.105, 0.11))
		k.box("paint", Vector3(0.36 * s, 0.2, -0.55), Vector3(0.1, 0.085, 0.26), 0.012)
		k.pop_tint()
		k.push_tint(Color(0.16, 0.16, 0.17))
		k.rod("steel", Vector3(0.36 * s, 0.2, -0.66), Vector3(0.36 * s, 0.2, -0.84), 0.016, 8)
		k.box("steel", Vector3(0.36 * s, 0.2, -0.82), Vector3(0.045, 0.045, 0.05), 0.006)
		k.pop_tint()
		# faction chevron (livery C) on the glacis plate: a slanted bar each side, a V pointing forward
		var gp := _fq(W_HULL, 1, 5, s)
		var gn: Vector3 = gp[4]
		var off := gn * 0.0185
		k.push_tint(LC)
		_poly_out(k, "formec_livery", [_bil(gp, 0.98, 0.18) + off, _bil(gp, 0.98, 0.38) + off,
			_bil(gp, 0.45, 0.78) + off, _bil(gp, 0.45, 0.58) + off], gn)
		k.pop_tint()
		# smoke dischargers on the rear side chamfers of the cabin (three tubes each)
		var rq := _fq(W_CAB, 2, 1, s)
		var n: Vector3 = rq[4]
		k.push_tint(Color(0.12, 0.125, 0.13))
		k.push(_frame(_bil(rq, 0.45, 0.25) + n * 0.02, n))
		k.box("paint", Vector3.ZERO, Vector3(0.12, 0.06, 0.04), 0.008)
		k.pop()
		k.pop_tint()
		k.push_tint(Color(0.08, 0.08, 0.085))
		for i in 3:
			var p := _bil(rq, 0.3 + i * 0.15, 0.25) + n * 0.03
			k.rod("steel", p, p + (n + Vector3(0, 0.6, -0.3)).normalized() * 0.07, 0.014, 6)
		k.pop_tint()


static func _kit_customs(k: MeshKit) -> void:
	_stun_gun(k)
	for s in [1.0, -1.0]:
		# yellow / black chevron band over the flank plates
		var fl := _fq(W_HULL, 2, 3, s)
		for zr in PLATES:
			_stripes(k, fl, 0.55, 0.82, zr[0] + 0.02, zr[1] - 0.02, 5, PLATE_T + 0.002, "paint", BLACK, "formec_livery", LC)
	# gold insignia (shield + star) on the glacis, on the centre line
	var gp := _fq(W_HULL, 1, 5, 1.0)
	var o := _bil(gp, 1.0, 0.5) + (gp[4] as Vector3) * 0.019   # u 1 = the centre line, on the plate
	k.push(_frame(o, Vector3(0, gp[4].y, gp[4].z)))
	k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	k.push_tint(Color(0.85, 0.64, 0.2))
	k.prism("steel", [Vector2(-0.05, 0.045), Vector2(-0.05, -0.02), Vector2(0.0, -0.065), Vector2(0.05, -0.02), Vector2(0.05, 0.045)], -0.004, 0.008, true, false, 1.0)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.85, 0.4))
	var star := []
	for i in 10:
		var a := PI / 2 - i * TAU / 10
		var r := 0.03 if i % 2 == 0 else 0.013
		star.append(Vector2(cos(a) * r, -sin(a) * r))
	k.prism("glow_soft", star, 0.008, 0.011, true, false)
	k.pop_tint()
	k.pop()
	k.pop()
	# scanner dish on a short mast on the rear roof slope (right)
	var foot := Vector3(0.22, 0.88, 0.4)
	var top := foot + Vector3(0.03, 0.2, 0.02)
	k.push_tint(Color(0.18, 0.19, 0.2))
	k.box("paint", foot + Vector3(0, 0.01, 0), Vector3(0.07, 0.04, 0.08), 0.01)
	k.rod("steel", foot, top, 0.012, 8)
	k.sphere("steel", top, Vector3.ONE * 0.022, 4, 8)
	k.pop_tint()
	k.push_tint(Color(0.86, 0.86, 0.84))
	k.push(Transform3D(Basis(Vector3.UP, -0.5) * Basis(Vector3.RIGHT, -PI / 2 + 0.4), top + Vector3(0, 0.01, -0.015)))
	k.lathe("paint", [Vector2(0.015, 0.0), Vector2(0.07, 0.025), Vector2(0.11, 0.055), Vector2(0.115, 0.062)], 16, true)
	k.lathe("paint", [Vector2(0.115, 0.062), Vector2(0.11, 0.055), Vector2(0.07, 0.025), Vector2(0.015, 0.0)], 16, true)
	k.pop_tint()
	k.push_tint(Color(0.2, 0.2, 0.2))
	k.rod("steel", Vector3.ZERO, Vector3(0, 0.11, 0), 0.005, 5)
	k.pop_tint()
	k.push_tint(Color(0.6, 1.0, 0.4))
	k.sphere("glow", Vector3(0, 0.118, 0), Vector3.ONE * 0.013, 3, 6)
	k.pop_tint()
	k.pop()


static func _kit_police(k: MeshKit) -> void:
	_stun_gun(k)
	for s in [1.0, -1.0]:
		# black / white checker band (livery C = white) over the flank plates
		var fl := _fq(W_HULL, 2, 3, s)
		for zr in PLATES:
			var cells := 7
			var dv: float = (zr[1] - zr[0] - 0.04) / cells
			for row in 2:
				for j in cells:
					var white := (row + j) % 2 == 0
					k.push_tint(LC if white else BLACK)
					_sub(k, "formec_livery" if white else "paint", fl, 0.56 + row * 0.13, 0.69 + row * 0.13,
						zr[0] + 0.02 + j * dv, zr[0] + 0.02 + (j + 1) * dv, PLATE_T + 0.002)
					k.pop_tint()
		# shield emblem on the cabin wall
		var wall := _fq(W_CAB, 1, 0, s)
		k.push(_frame(_bil(wall, 0.5, 0.62) + (wall[4] as Vector3) * 0.003, wall[4]))
		k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
		k.push_tint(Color(0.85, 0.85, 0.83))
		k.prism("paint", [Vector2(-0.045, 0.035), Vector2(-0.045, -0.035), Vector2(0.0, -0.07), Vector2(0.045, -0.035), Vector2(0.045, 0.035)], -0.003, 0.004, true, false, 1.0)
		k.pop_tint()
		k.push_tint(Color(0.85, 0.7, 0.25))
		k.prism("steel", [Vector2(-0.018, 0.02), Vector2(0.0, -0.035), Vector2(0.018, 0.02)], 0.0, 0.006, true, false)
		k.pop_tint()
		k.pop()
		k.pop()
	# bull bar in front of the nose
	k.push_tint(Color(0.14, 0.14, 0.15))
	var bars := [Vector3(-0.38, 0.2, -0.83), Vector3(-0.32, 0.41, -0.8), Vector3(0.32, 0.41, -0.8), Vector3(0.38, 0.2, -0.83)]
	k.tube("steel", bars, [0.02, 0.02, 0.02, 0.02], 8, true)
	for p in [bars[0], bars[3]]:
		k.sphere("steel", p, Vector3.ONE * 0.021, 4, 8)
	k.rod("steel", Vector3(-0.36, 0.3, -0.835), Vector3(0.36, 0.3, -0.835), 0.018, 8)
	for x in [-0.16, 0.16]:
		k.rod("steel", Vector3(x, 0.41, -0.8), Vector3(x, 0.24, -0.83), 0.015, 6)
		k.rod("steel", Vector3(x, 0.3, -0.83), Vector3(x, 0.3, -0.76), 0.015, 6)
	k.pop_tint()
	# searchlight on the right A-pillar, loudhailer on the left
	k.push_tint(BLACK)
	k.cyl("paint", Vector3(0.6, 0.79, -0.14), 0.02, 0.02, 0.05, 8)
	k.cyl("paint", Vector3(-0.6, 0.79, -0.14), 0.02, 0.02, 0.05, 8)
	k.pop_tint()
	k.push_tint(Color(0.85, 0.86, 0.88))
	k.rod("steel", Vector3(0.6, 0.86, -0.08), Vector3(0.6, 0.86, -0.2), 0.032, 12)
	k.rod("paint", Vector3(-0.6, 0.86, -0.1), Vector3(-0.6, 0.86, -0.24), 0.022, 12, true, 0.05)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.97, 0.85))
	k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0.6, 0.86, -0.201)))
	k.disc("glow", Vector3.ZERO, 0.028, 12, true)
	k.pop()
	k.pop_tint()
	k.push_tint(Color(0.08, 0.08, 0.08))
	k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(-0.6, 0.86, -0.241)))
	k.disc("rubber", Vector3.ZERO, 0.046, 12, true)
	k.pop()
	k.pop_tint()


static func _kit_merchant(k: MeshKit) -> void:
	# rear cargo platform: grating deck on struts behind the stern
	k.push_tint(Color(0.3, 0.3, 0.3))
	k.box("steel", Vector3(0, 0.43, 0.85), Vector3(0.9, 0.03, 0.42), 0.01)
	for i in 6:
		k.box("steel", Vector3(0, 0.448, 0.67 + i * 0.07), Vector3(0.88, 0.008, 0.02))
	for s in [-1.0, 1.0]:
		k.rod("steel", Vector3(s * 0.42, 0.42, 1.05), Vector3(s * 0.3, 0.3, 0.6), 0.016, 6)
		k.rod("steel", Vector3(s * 0.44, 0.44, 1.05), Vector3(s * 0.44, 0.68, 1.05), 0.014, 6)
		k.rod("steel", Vector3(s * 0.44, 0.68, 1.05), Vector3(s * 0.44, 0.68, 0.67), 0.014, 6)
	k.rod("steel", Vector3(-0.44, 0.68, 1.05), Vector3(0.44, 0.68, 1.05), 0.014, 6)
	k.pop_tint()
	# side panniers hanging over the flank plates, with straps over the shoulder
	for s in [1.0, -1.0]:
		var c := Vector3(s * 0.7, 0.4, 0.12)
		k.push_tint(Color(0.45, 0.36, 0.24))
		k.push(Transform3D(Basis(Vector3.FORWARD, s * 0.1), c))
		k.box("cloth", Vector3.ZERO, Vector3(0.1, 0.22, 0.4), 0.04)
		k.box("cloth", Vector3(s * 0.055, -0.02, -0.08), Vector3(0.035, 0.13, 0.13), 0.018)
		k.box("cloth", Vector3(s * 0.055, -0.02, 0.1), Vector3(0.035, 0.13, 0.13), 0.018)
		k.pop()
		k.pop_tint()
		k.push_tint(Color(0.15, 0.12, 0.1))
		for z in [-0.0, 0.26]:
			k.beam("rubber", Vector3(s * 0.56, 0.615, z), Vector3(s * 0.74, 0.5, z), 0.03, 0.008, 0.0, Vector3(s, 1, 0).normalized())
		k.pop_tint()
	# lantern on a hook arm off the left side of the cabin
	var la := Vector3(-0.5, 0.86, 0.3)
	var lb := Vector3(-0.68, 0.92, 0.3)
	k.push_tint(Color(0.2, 0.18, 0.15))
	k.rod("steel", la, lb, 0.008, 5)
	k.rod("steel", lb, lb + Vector3(0, -0.08, 0), 0.004, 4)
	k.cyl("steel", lb + Vector3(0, -0.09, 0), 0.03, 0.02, 0.02, 8)
	k.cyl("steel", lb + Vector3(0, -0.18, 0), 0.03, 0.03, 0.012, 8)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.72, 0.35))
	k.cyl("glow_soft", lb + Vector3(0, -0.168, 0), 0.024, 0.024, 0.078, 8)
	k.pop_tint()
	_pennant(k)


static func _kit_citizen(k: MeshKit) -> void:
	_pennant(k)
	# the cover's red band (livery C) over the flank plates, with a pinstripe in the NPC's colour (livery B)
	for s in [1.0, -1.0]:
		var fl := _fq(W_HULL, 2, 3, s)
		for zr in PLATES:
			k.push_tint(LC)
			_sub(k, "formec_livery", fl, 0.56, 0.8, zr[0] + 0.02, zr[1] - 0.02, PLATE_T + 0.002)
			k.pop_tint()
			k.push_tint(LB)
			_sub(k, "formec_livery", fl, 0.46, 0.5, zr[0] + 0.02, zr[1] - 0.02, PLATE_T + 0.002)
			k.pop_tint()
	# a spare oxygen bottle across the rear deck
	var bz := 0.6
	k.push_tint(Parts.ega(11).lerp(Color(0.7, 0.75, 0.75), 0.3))
	k.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(0, 0.67, bz)))
	k.cyl("paint", Vector3(0, -0.17, 0), 0.04, 0.04, 0.34, 14)
	k.sphere("paint", Vector3(0, 0.17, 0), Vector3.ONE * 0.04, 4, 14)
	k.sphere("paint", Vector3(0, -0.17, 0), Vector3.ONE * 0.04, 4, 14)
	k.pop()
	k.pop_tint()
	k.push_tint(Color(0.15, 0.15, 0.15))
	for x in [-0.11, 0.11]:
		k.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(x, 0.67, bz)))
		k.lathe("rubber", [Vector2(0.043, -0.01), Vector2(0.043, 0.01)], 12, true)
		k.pop()
	k.pop_tint()


# =====================================================================================================
# turrets (Turret child of Detail, one mesh per weapon family, model space at zero aim; formec_pod.gd turns
# it about Pod.TURRET_PIVOT). Each starts with a rotating drum on the roof ring and ends at its muzzle
# Pod.TURRET_MUZZLE[key] (the NPC shot's visual start).

static func build_turret(k: MeshKit, key: String) -> void:
	var m: Vector3 = Pod.TURRET_MUZZLE[key]
	if key != "sensor":
		_drum(k)
	match key:
		"sensor": _t_sensor(k, m)
		"laser": _t_laser(k, m)
		"heavy_laser": _t_heavy_laser(k, m)
		"needle": _t_needle(k, m)
		"gas": _t_gas(k, m)
		"grenade": _t_grenade(k, m)
		"web": _t_web(k, m)
		"fusion": _t_fusion(k, m)
		"gauss": _t_gauss(k, m)
		"flamer": _t_flamer(k, m)
		"missile": _t_missile(k, m)
		"stunner": _t_stunner(k, m)
		"sonic": _t_sonic(k, m)
		"cryo": _t_cryo(k, m)
		_: push_error("models_formec: unknown turret %s" % key)


## Rotating drum on the roof ring.
static func _drum(k: MeshKit) -> void:
	var p: Vector3 = Pod.TURRET_PIVOT
	k.push_tint(LA_DARK)
	k.cyl("formec_livery", Vector3(p.x, 0.968, p.z), 0.175, 0.165, 0.034, 18)
	k.pop_tint()


## Faceted armoured housing (chamfered box loft) of half-width x from y0 to y1, z0 (front) to z1.
static func _housing(k: MeshKit, x: float, y0: float, y1: float, z0: float, z1: float, ch := 0.04) -> void:
	var secs := [
		[z0, [Vector2(x - ch, y0), Vector2(x - ch, y1 - ch * 1.2), Vector2(x - ch * 2.0, y1 - ch * 0.6), Vector2(0, y1 - ch * 0.5)]],
		[z0 + ch * 2.0, [Vector2(x, y0), Vector2(x, y1 - ch * 0.8), Vector2(x - ch * 1.4, y1), Vector2(0, y1 + 0.004)]],
		[z1 - ch, [Vector2(x, y0), Vector2(x, y1 - ch * 0.8), Vector2(x - ch * 1.4, y1), Vector2(0, y1 + 0.004)]],
		[z1, [Vector2(x - ch, y0), Vector2(x - ch, y1 - ch * 1.4), Vector2(x - ch * 2.0, y1 - ch * 0.9), Vector2(0, y1 - ch * 0.8)]],
	]
	_loft(k, secs, [["formec_livery", LA], ["formec_livery", LA], ["formec_livery", LA]], {},
		["formec_livery", LA_DARK], ["formec_livery", LA_DARK])


## Accent band (livery C) round a housing's top edge at z (role / faction colour on every turret).
static func _band(k: MeshKit, x: float, y: float, z: float) -> void:
	k.push_tint(LC)
	for s in [-1.0, 1.0]:
		k.box("formec_livery", Vector3(s * (x + 0.001), y, z), Vector3(0.004, 0.022, 0.05))
	k.pop_tint()


## Small sensor box with a red lens on top of a housing.
static func _sensor_box(k: MeshKit, c: Vector3) -> void:
	k.push_tint(Color(0.13, 0.135, 0.14))
	k.box("paint", c, Vector3(0.08, 0.045, 0.09), 0.01)
	k.pop_tint()
	k.push_tint(RED)
	k.box("glow", c + Vector3(0, 0, -0.047), Vector3(0.05, 0.012, 0.004))
	k.pop_tint()


## No weapon: a bare sensor head on the ring.
static func _t_sensor(k: MeshKit, m: Vector3) -> void:
	var p: Vector3 = Pod.TURRET_PIVOT
	k.push_tint(Color(0.12, 0.125, 0.13))
	k.cyl("paint", Vector3(p.x, 0.968, p.z), 0.09, 0.08, 0.03, 12)
	k.pop_tint()
	k.push_tint(LA_DARK)
	k.box("formec_livery", Vector3(m.x, m.y, p.z), Vector3(0.18, 0.075, 0.15), 0.02)
	k.pop_tint()
	k.push_tint(BLACK)
	k.box("paint", Vector3(m.x, m.y, m.z + 0.006), Vector3(0.14, 0.04, 0.012), 0.004)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.15, 0.08))
	k.sphere("glow", m + Vector3(-0.035, 0, 0), Vector3(0.014, 0.014, 0.005), 3, 8)
	k.sphere("glow", m + Vector3(0.035, 0, 0), Vector3(0.008, 0.008, 0.004), 3, 8)
	k.pop_tint()
	k.push_tint(Color(0.15, 0.15, 0.16))
	k.rod("steel", Vector3(0.06, m.y + 0.03, p.z + 0.04), Vector3(0.06, m.y + 0.16, p.z + 0.06), 0.005, 5)
	k.pop_tint()


## Light laser (type 12): the Warhound's turret housing with twin cannons.
static func _t_laser(k: MeshKit, m: Vector3) -> void:
	var p: Vector3 = Pod.TURRET_PIVOT
	_housing(k, 0.17, 0.995, 1.11, p.z - 0.17, p.z + 0.2)
	_band(k, 0.17, 1.075, p.z + 0.1)
	k.push_tint(Color(0.13, 0.135, 0.14))
	k.box("paint", Vector3(0, m.y, p.z - 0.175), Vector3(0.24, 0.075, 0.03), 0.01)
	k.pop_tint()
	for s in [1.0, -1.0]:
		var x: float = 0.065 * s
		k.push_tint(Color(0.18, 0.18, 0.19))
		k.rod("steel", Vector3(x, m.y, p.z - 0.18), Vector3(x, m.y, m.z + 0.01), 0.014, 8)
		k.rod("steel", Vector3(x, m.y, p.z - 0.19), Vector3(x, m.y, p.z - 0.27), 0.021, 8)
		k.rod("steel", Vector3(x, m.y, m.z + 0.09), Vector3(x, m.y, m.z), 0.02, 8)
		k.pop_tint()
		k.push_tint(Color(1.0, 0.3, 0.15))
		k.sphere("glow", Vector3(x, m.y, m.z - 0.001), Vector3(0.012, 0.012, 0.004), 3, 8)
		k.pop_tint()
	_sensor_box(k, Vector3(0.09, 1.135, p.z + 0.08))


## Heavy laser (type 13): a bigger housing, one thick barrel with heat-sink rings and a glowing coil band.
static func _t_heavy_laser(k: MeshKit, m: Vector3) -> void:
	var p: Vector3 = Pod.TURRET_PIVOT
	_housing(k, 0.19, 0.995, 1.13, p.z - 0.18, p.z + 0.22, 0.045)
	_band(k, 0.19, 1.09, p.z + 0.12)
	k.push_tint(Color(0.16, 0.165, 0.17))
	k.rod("steel", Vector3(0, m.y, p.z - 0.17), Vector3(0, m.y, m.z + 0.02), 0.028, 10)
	for i in 5:
		var z := p.z - 0.22 - i * 0.045
		k.rod("steel", Vector3(0, m.y, z), Vector3(0, m.y, z - 0.014), 0.046, 10)
	k.rod("steel", Vector3(0, m.y, m.z + 0.08), Vector3(0, m.y, m.z), 0.038, 10)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.12, 0.05))
	k.rod("glow", Vector3(0, m.y, m.z + 0.13), Vector3(0, m.y, m.z + 0.1), 0.031, 10)
	k.pop_tint()
	k.push_tint(Color(0.04, 0.04, 0.04))
	k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), m + Vector3(0, 0, -0.001)))
	k.disc("rubber", Vector3.ZERO, 0.026, 10, true)
	k.pop()
	k.pop_tint()
	# coolant pipes along the housing sides into the barrel shroud
	k.push_tint(Color(0.22, 0.23, 0.24))
	for s in [1.0, -1.0]:
		k.tube("steel", [Vector3(0.17 * s, 1.03, p.z), Vector3(0.12 * s, 1.03, p.z - 0.2), Vector3(0.04 * s, m.y, p.z - 0.24)], [0.011, 0.011, 0.011], 6, true)
	k.pop_tint()
	_sensor_box(k, Vector3(-0.1, 1.155, p.z + 0.1))


## Needle gun (type 2): slim housing, a long open rail with a needle between the rails, side magazine.
static func _t_needle(k: MeshKit, m: Vector3) -> void:
	var p: Vector3 = Pod.TURRET_PIVOT
	_housing(k, 0.12, 0.995, 1.09, p.z - 0.12, p.z + 0.17, 0.03)
	_band(k, 0.12, 1.06, p.z + 0.08)
	k.push_tint(Color(0.17, 0.175, 0.18))
	for s in [1.0, -1.0]:
		k.box("steel", Vector3(0.024 * s, m.y, (p.z - 0.12 + m.z) * 0.5), Vector3(0.012, 0.03, p.z - 0.12 - m.z))
	k.box("steel", Vector3(0, m.y - 0.02, (p.z - 0.12 + m.z) * 0.5), Vector3(0.06, 0.008, p.z - 0.12 - m.z))
	k.box("steel", Vector3(0, m.y, m.z + 0.015), Vector3(0.07, 0.045, 0.03), 0.006)
	k.pop_tint()
	k.push_tint(Color(0.75, 0.95, 1.0))
	k.rod("glow", Vector3(0, m.y, p.z - 0.14), Vector3(0, m.y, m.z + 0.04), 0.004, 5, true, 0.0015)
	k.pop_tint()
	# magazine on the right side
	k.push_tint(LA_DARK)
	k.box("formec_livery", Vector3(0.15, 1.03, p.z), Vector3(0.06, 0.08, 0.15), 0.01)
	k.pop_tint()
	k.push_tint(Color(0.75, 0.95, 1.0))
	k.box("glow_soft", Vector3(0.181, 1.03, p.z), Vector3(0.003, 0.012, 0.1))
	k.pop_tint()


## Gas launcher (type 3): stubby wide-mouth tube between two green gas canisters.
static func _t_gas(k: MeshKit, m: Vector3) -> void:
	var p: Vector3 = Pod.TURRET_PIVOT
	_housing(k, 0.14, 0.995, 1.09, p.z - 0.1, p.z + 0.17, 0.035)
	_band(k, 0.14, 1.06, p.z + 0.09)
	k.push_tint(Color(0.17, 0.175, 0.18))
	k.rod("steel", Vector3(0, m.y, p.z - 0.1), Vector3(0, m.y, m.z), 0.06, 14, true, 0.075)
	k.pop_tint()
	k.push_tint(Color(0.04, 0.04, 0.04))
	k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), m + Vector3(0, 0, -0.002)))
	k.disc("rubber", Vector3.ZERO, 0.06, 14, true)
	k.pop()
	k.pop_tint()
	k.push_tint(Color(0.35, 1.0, 0.3))
	k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), m + Vector3(0, 0, -0.003)))
	k.lathe("glow_soft", [Vector2(0.045, 0.0), Vector2(0.06, 0.0)], 14, true)
	k.pop()
	k.pop_tint()
	for s in [1.0, -1.0]:
		var c := Vector3(0.19 * s, 1.035, p.z - 0.02)
		k.push_tint(Color(0.28, 0.5, 0.2))
		k.rod("paint", c + Vector3(0, 0, 0.13), c + Vector3(0, 0, -0.1), 0.042, 12)
		k.sphere("paint", c + Vector3(0, 0, -0.1), Vector3(0.042, 0.042, 0.03), 4, 12)
		k.pop_tint()
		k.push_tint(HAZARD)
		k.rod("paint", c + Vector3(0, 0, 0.06), c + Vector3(0, 0, 0.03), 0.044, 12)
		k.pop_tint()
		k.push_tint(Color(0.12, 0.12, 0.12))
		k.tube("rubber", [c + Vector3(-0.02 * s, 0.03, -0.1), Vector3(0.05 * s, m.y + 0.06, p.z - 0.14)], [0.008, 0.008], 5, true)
		k.pop_tint()


## Grenade launcher (types 7, 8): a revolver drum of six chambers behind a short wide barrel.
static func _t_grenade(k: MeshKit, m: Vector3) -> void:
	var p: Vector3 = Pod.TURRET_PIVOT
	_housing(k, 0.14, 0.995, 1.08, p.z - 0.04, p.z + 0.17, 0.03)
	_band(k, 0.14, 1.05, p.z + 0.09)
	var dz0 := p.z - 0.04
	var dz1 := p.z - 0.2
	k.push_tint(LA)
	k.rod("formec_livery", Vector3(0, m.y, dz0), Vector3(0, m.y, dz1), 0.085, 12)
	k.pop_tint()
	k.push_tint(Color(0.05, 0.05, 0.05))
	for i in 6:
		var a := TAU * i / 6.0 + PI / 6.0
		var c := Vector3(cos(a) * 0.055, m.y + sin(a) * 0.055, dz1 - 0.001)
		k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), c))
		k.disc("rubber", Vector3.ZERO, 0.017, 8, true)
		k.pop()
	k.pop_tint()
	k.push_tint(Color(0.17, 0.175, 0.18))
	k.rod("steel", Vector3(0, m.y, dz1), Vector3(0, m.y, m.z), 0.034, 12, true, 0.038)
	k.pop_tint()
	k.push_tint(Color(0.04, 0.04, 0.04))
	k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), m + Vector3(0, 0, -0.001)))
	k.disc("rubber", Vector3.ZERO, 0.028, 12, true)
	k.pop()
	k.pop_tint()
	k.push_tint(HAZARD)
	k.box("paint", Vector3(0, m.y + 0.086, (dz0 + dz1) * 0.5), Vector3(0.06, 0.004, 0.12))
	k.pop_tint()


## Arachnopistol (type 4): web spinner, a bulbous spinneret with three nozzles and a silk spool.
static func _t_web(k: MeshKit, m: Vector3) -> void:
	var p: Vector3 = Pod.TURRET_PIVOT
	_housing(k, 0.13, 0.995, 1.09, p.z - 0.04, p.z + 0.17, 0.03)
	_band(k, 0.13, 1.06, p.z + 0.09)
	var c := Vector3(0, m.y, p.z - 0.11)
	k.push_tint(LA)
	k.sphere("formec_livery", c, Vector3(0.085, 0.075, 0.1), 6, 12)
	k.pop_tint()
	k.push_tint(Color(0.2, 0.2, 0.21))
	for o in [Vector2(0, 0.03), Vector2(0.028, -0.017), Vector2(-0.028, -0.017)]:
		var a := Vector3(o.x, m.y + o.y, c.z - 0.08)
		k.rod("steel", a, Vector3(o.x * 0.6, m.y + o.y * 0.6, m.z + 0.01), 0.013, 8, true, 0.006)
	k.pop_tint()
	k.push_tint(Color(0.92, 0.92, 0.86))
	for o in [Vector2(0, 0.03), Vector2(0.028, -0.017), Vector2(-0.028, -0.017)]:
		k.sphere("glow_soft", Vector3(o.x * 0.6, m.y + o.y * 0.6, m.z + 0.008), Vector3.ONE * 0.007, 2, 6)
	k.pop_tint()
	# silk spool on the left side
	var sp := Vector3(-0.15, 1.04, p.z + 0.04)
	k.push_tint(Color(0.85, 0.85, 0.8))
	k.rod("cloth", sp, sp + Vector3(-0.05, 0, 0), 0.05, 12)
	k.pop_tint()
	k.push_tint(Color(0.2, 0.2, 0.21))
	for dx in [0.0, -0.055]:
		k.rod("steel", sp + Vector3(dx + 0.003, 0, 0), sp + Vector3(dx - 0.003, 0, 0), 0.062, 12)
	k.pop_tint()


## Fusion rifle (type 5): a bulbous reactor chamber girdled by glowing rings, a flared emitter nozzle.
static func _t_fusion(k: MeshKit, m: Vector3) -> void:
	var p: Vector3 = Pod.TURRET_PIVOT
	_housing(k, 0.15, 0.995, 1.1, p.z - 0.06, p.z + 0.18, 0.035)
	_band(k, 0.15, 1.07, p.z + 0.1)
	var c := Vector3(0, m.y, p.z - 0.14)
	k.push_tint(Color(0.16, 0.165, 0.17))
	k.sphere("steel", c, Vector3(0.085, 0.085, 0.1), 6, 14)
	k.rod("steel", Vector3(0, m.y, c.z - 0.08), Vector3(0, m.y, m.z + 0.06), 0.03, 12)
	k.rod("steel", Vector3(0, m.y, m.z + 0.06), Vector3(0, m.y, m.z), 0.032, 12, true, 0.052)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.5, 0.12))
	for dz in [-0.045, 0.0, 0.045]:
		var r := 0.088 * sqrt(1.0 - pow(dz / 0.1, 2.0))
		k.rod("glow", Vector3(0, m.y, c.z + dz + 0.005), Vector3(0, m.y, c.z + dz - 0.005), r + 0.004, 14, false)
	k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), m + Vector3(0, 0, -0.002)))
	k.disc("glow", Vector3.ZERO, 0.042, 12, true)
	k.pop()
	k.pop_tint()


## Gauss rifle (type 14): a long coil rail, two rails with copper coils and a blue core.
static func _t_gauss(k: MeshKit, m: Vector3) -> void:
	var p: Vector3 = Pod.TURRET_PIVOT
	_housing(k, 0.15, 0.995, 1.1, p.z - 0.12, p.z + 0.18, 0.035)
	_band(k, 0.15, 1.07, p.z + 0.1)
	var z0 := p.z - 0.12
	k.push_tint(Color(0.12, 0.125, 0.13))
	for s in [1.0, -1.0]:
		k.box("steel", Vector3(0.032 * s, m.y, (z0 + m.z) * 0.5), Vector3(0.018, 0.05, z0 - m.z), 0.004)
	k.pop_tint()
	k.push_tint(COPPER)
	for i in 6:
		var z := z0 - 0.04 - i * 0.065
		k.rod("steel", Vector3(0, m.y, z), Vector3(0, m.y, z - 0.024), 0.052, 12)
	k.pop_tint()
	k.push_tint(Color(0.3, 0.6, 1.0))
	k.rod("glow", Vector3(0, m.y, z0), Vector3(0, m.y, m.z + 0.005), 0.009, 6)
	k.pop_tint()


## Flamethrower (type 6): a nozzle with a blue pilot light, fed from two red fuel tanks.
static func _t_flamer(k: MeshKit, m: Vector3) -> void:
	var p: Vector3 = Pod.TURRET_PIVOT
	_housing(k, 0.13, 0.995, 1.08, p.z - 0.08, p.z + 0.16, 0.03)
	_band(k, 0.13, 1.05, p.z + 0.08)
	k.push_tint(Color(0.17, 0.175, 0.18))
	k.rod("steel", Vector3(0, m.y, p.z - 0.08), Vector3(0, m.y, m.z + 0.1), 0.024, 10)
	k.rod("steel", Vector3(0, m.y, m.z + 0.1), Vector3(0, m.y, m.z), 0.036, 10, true, 0.042)
	k.pop_tint()
	k.push_tint(Color(0.05, 0.04, 0.03))
	k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), m + Vector3(0, 0, -0.001)))
	k.disc("rubber", Vector3.ZERO, 0.032, 10, true)
	k.pop()
	k.pop_tint()
	# pilot light under the nozzle mouth, a hot ring inside it
	k.push_tint(Color(0.3, 0.55, 1.0))
	k.sphere("glow", m + Vector3(0, -0.045, 0.02), Vector3(0.012, 0.012, 0.016), 3, 8)
	k.pop_tint()
	k.push_tint(Color(1.0, 0.5, 0.1))
	k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), m + Vector3(0, 0, -0.002)))
	k.lathe("glow", [Vector2(0.016, 0.0), Vector2(0.026, 0.0)], 10, true)
	k.pop()
	k.pop_tint()
	k.push_tint(Color(0.15, 0.15, 0.15))
	k.rod("steel", m + Vector3(0, -0.03, 0.12), m + Vector3(0, -0.045, 0.03), 0.006, 5)
	k.pop_tint()
	for s in [1.0, -1.0]:
		var c := Vector3(0.175 * s, 1.035, p.z)
		k.push_tint(Color(0.58, 0.1, 0.06))
		k.rod("paint", c + Vector3(0, 0, 0.15), c + Vector3(0, 0, -0.12), 0.045, 12)
		k.sphere("paint", c + Vector3(0, 0, -0.12), Vector3(0.045, 0.045, 0.03), 4, 12)
		k.sphere("paint", c + Vector3(0, 0, 0.15), Vector3(0.045, 0.045, 0.03), 4, 12)
		k.pop_tint()
		k.push_tint(HAZARD)
		k.rod("paint", c + Vector3(0, 0, 0.0), c + Vector3(0, 0, -0.025), 0.047, 12)
		k.pop_tint()
		k.push_tint(Color(0.1, 0.1, 0.1))
		k.tube("rubber", [c + Vector3(0, 0.0, -0.14), Vector3(0.03 * s, m.y, p.z - 0.2)], [0.009, 0.009], 5, true)
		k.pop_tint()


## Missile launcher (type 11): a box pod with 2 x 2 tubes, red warheads showing.
static func _t_missile(k: MeshKit, m: Vector3) -> void:
	var p: Vector3 = Pod.TURRET_PIVOT
	var zf := m.z + 0.01
	var zb := p.z + 0.17
	var c := Vector3(0, m.y, (zf + zb) * 0.5)
	# yoke: pedestal on the drum, side arms holding the box
	k.push_tint(Color(0.13, 0.135, 0.14))
	k.box("paint", Vector3(0, 1.005, p.z), Vector3(0.2, 0.03, 0.18), 0.008)
	k.pop_tint()
	k.push_tint(LA)
	k.box("formec_livery", c, Vector3(0.26, 0.15, zb - zf), 0.02)
	k.pop_tint()
	_band(k, 0.13, m.y + 0.035, c.z + 0.06)
	for ix in [-1.0, 1.0]:
		for iy in [-1.0, 1.0]:
			var t := Vector3(ix * 0.06, m.y + iy * 0.036, zf - 0.002)
			k.push_tint(Color(0.04, 0.04, 0.04))
			k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), t))
			k.disc("rubber", Vector3.ZERO, 0.027, 10, true)
			k.pop()
			k.pop_tint()
			k.push_tint(Color(0.8, 0.15, 0.08))
			k.sphere("paint", t + Vector3(0, 0, 0.012), Vector3(0.02, 0.02, 0.028), 3, 10)
			k.pop_tint()
	k.push_tint(HAZARD)
	k.box("paint", Vector3(0, m.y + 0.0755, c.z - 0.02), Vector3(0.2, 0.004, 0.05))
	k.pop_tint()


## Stunner (type 9): twin prongs with a copper coil between them and a pale arc ball at the tips.
static func _t_stunner(k: MeshKit, m: Vector3) -> void:
	var p: Vector3 = Pod.TURRET_PIVOT
	_housing(k, 0.13, 0.995, 1.09, p.z - 0.06, p.z + 0.17, 0.03)
	_band(k, 0.13, 1.06, p.z + 0.09)
	k.push_tint(Color(0.2, 0.2, 0.21))
	for s in [1.0, -1.0]:
		k.rod("steel", Vector3(0.05 * s, m.y, p.z - 0.06), Vector3(0.045 * s, m.y, m.z + 0.03), 0.012, 8, true, 0.008)
	k.box("steel", Vector3(0, m.y, p.z - 0.08), Vector3(0.14, 0.05, 0.04), 0.008)
	k.pop_tint()
	k.push_tint(COPPER)
	for i in 6:
		var z := p.z - 0.11 - i * 0.03
		k.rod("steel", Vector3(0, m.y, z), Vector3(0, m.y, z - 0.012), 0.032, 10)
	k.pop_tint()
	k.push_tint(Color(0.7, 0.85, 1.0))
	for s in [1.0, -1.0]:
		k.sphere("glow", Vector3(0.045 * s, m.y, m.z + 0.025), Vector3.ONE * 0.011, 3, 8)
	k.sphere("glow", m + Vector3(0, 0, 0.012), Vector3.ONE * 0.02, 4, 10)
	k.pop_tint()


## Sonic stunner (type 10): a dish with a central horn.
static func _t_sonic(k: MeshKit, m: Vector3) -> void:
	var p: Vector3 = Pod.TURRET_PIVOT
	_housing(k, 0.12, 0.995, 1.08, p.z - 0.04, p.z + 0.17, 0.03)
	_band(k, 0.12, 1.05, p.z + 0.09)
	var dc := Vector3(0, m.y, p.z - 0.07)
	k.push_tint(Color(0.82, 0.83, 0.84))
	k.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), dc))
	var prof := [Vector2(0.02, 0.0), Vector2(0.06, 0.012), Vector2(0.1, 0.035), Vector2(0.13, 0.07), Vector2(0.134, 0.08)]
	k.lathe("paint", prof, 16, true)
	prof.reverse()
	k.lathe("paint", prof, 16, true)
	k.pop()
	k.pop_tint()
	k.push_tint(Color(0.16, 0.16, 0.17))
	k.rod("steel", dc, Vector3(0, m.y, m.z + 0.02), 0.012, 8, true, 0.026)
	k.pop_tint()
	k.push_tint(Color(0.75, 0.75, 0.8))
	k.sphere("glow_soft", m + Vector3(0, 0, 0.018), Vector3(0.024, 0.024, 0.006), 3, 10)
	k.pop_tint()


## Spherogel (type 1): a frosted cryo bulb on the housing, a barrel with frost fins and a cyan tip.
static func _t_cryo(k: MeshKit, m: Vector3) -> void:
	var p: Vector3 = Pod.TURRET_PIVOT
	_housing(k, 0.13, 0.995, 1.08, p.z - 0.08, p.z + 0.17, 0.03)
	_band(k, 0.13, 1.05, p.z + 0.09)
	k.push_tint(Color(0.55, 0.85, 1.0))
	k.sphere("glow_soft", Vector3(0, 1.13, p.z + 0.06), Vector3(0.055, 0.055, 0.055), 5, 12)
	k.pop_tint()
	k.push_tint(Color(0.2, 0.21, 0.22))
	k.cyl("steel", Vector3(0, 1.07, p.z + 0.06), 0.045, 0.04, 0.025, 12)
	k.rod("steel", Vector3(0, m.y, p.z - 0.08), Vector3(0, m.y, m.z), 0.026, 10)
	k.pop_tint()
	k.push_tint(Color(0.78, 0.86, 0.92))
	for i in 4:
		var z := p.z - 0.13 - i * 0.05
		k.rod("steel", Vector3(0, m.y, z), Vector3(0, m.y, z - 0.008), 0.046, 10)
	k.pop_tint()
	k.push_tint(Color(0.45, 0.9, 1.0))
	k.sphere("glow", m + Vector3(0, 0, 0.004), Vector3(0.022, 0.022, 0.008), 3, 10)
	k.pop_tint()


# =====================================================================================================
# child meshes (Armour, Cargo) in model space

## Heavy armour (soldiers with armour class >= 5): a hazard-striped ram plate in front of the nose, bars over
## the vision slits, thick plates on the cabin walls, a second skirt.
static func _armour(k: MeshKit) -> void:
	k.push(Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(0, 0.285, -0.8)))
	k.push_tint(Color(0.1, 0.105, 0.11))
	k.box("steel", Vector3.ZERO, Vector3(0.56, 0.15, 0.045), 0.012)
	k.pop_tint()
	k.push_tint(HAZARD)
	for j in 5:
		var x0 := -0.25 + j * 0.105
		_poly_out(k, "paint", [Vector3(x0, -0.06, -0.0235), Vector3(x0 + 0.045, -0.06, -0.0235), Vector3(x0 + 0.09, 0.06, -0.0235), Vector3(x0 + 0.045, 0.06, -0.0235)], Vector3(0, 0, -1))
	k.pop_tint()
	k.pop()
	k.push_tint(Color(0.15, 0.15, 0.16))
	for s in [1.0, -1.0]:
		k.beam("steel", Vector3(0.2 * s, 0.285, -0.79), Vector3(0.2 * s, 0.33, -0.7), 0.05, 0.05, 0.006)
	k.pop_tint()
	for s in [1.0, -1.0]:
		# bars across the vision slits
		var ws := _fq(W_CAB, 0, 2, s)
		var wc := _fq(W_CAB, 0, 1, s)
		k.push_tint(Color(0.12, 0.125, 0.13))
		for v in [0.55, 0.735]:
			k.rod("steel", _bil(ws, 0.0, v) + (ws[4] as Vector3) * 0.02, _bil(ws, 0.96, v) + (ws[4] as Vector3) * 0.02, 0.009, 6)
			k.rod("steel", _bil(wc, 0.08, v) + (wc[4] as Vector3) * 0.02, _bil(wc, 1.0, v) + (wc[4] as Vector3) * 0.02, 0.009, 6)
		k.pop_tint()
		# thick plates on the cabin walls
		var wall := _fq(W_CAB, 1, 0, s)
		k.push_tint(LA_DARK)
		_slab(k, "formec_livery", wall, 0.08, 0.92, 0.05, 0.95, 0.022, 0.03)
		k.pop_tint()
		k.push_tint(Color(0.3, 0.31, 0.32))
		for uu in [0.25, 0.75]:
			for vv in [0.12, 0.88]:
				_bolt(k, _bil(wall, uu, vv) + (wall[4] as Vector3) * 0.027)
		k.pop_tint()
		# second skirt over the lower chamfer
		var lf := _fq(W_HULL, 2, 2, s)
		k.push_tint(LA_DARK)
		_slab(k, "formec_livery", lf, 0.15, 0.95, 0.05, 0.95, 0.03, 0.02)
		k.pop_tint()


## Merchant cargo on the rear platform (3 load-outs).
static func _cargo(k: MeshKit, variant: int) -> void:
	var y := 0.445
	match variant:
		0:
			# wooden crates, strapped
			for it in [[Vector3(-0.2, y, 0.81), Vector3(0.36, 0.26, 0.3), Color(0.55, 0.4, 0.22)],
					[Vector3(0.2, y, 0.85), Vector3(0.34, 0.22, 0.28), Color(0.5, 0.36, 0.2)],
					[Vector3(-0.18, y + 0.26, 0.81), Vector3(0.24, 0.16, 0.22), Color(0.6, 0.46, 0.26)]]:
				var c: Vector3 = it[0]
				var sz: Vector3 = it[1]
				k.push_tint(it[2])
				k.box("organic", c + Vector3(0, sz.y * 0.5, 0), sz, 0.014)
				k.pop_tint()
				k.push_tint((it[2] as Color).darkened(0.35))
				for sx in [-1.0, 1.0]:
					k.box("organic", c + Vector3(sx * (sz.x * 0.5 - 0.02), sz.y * 0.5, 0), Vector3(0.03, sz.y + 0.006, sz.z + 0.006), 0.005)
				k.pop_tint()
			k.push_tint(Color(0.12, 0.1, 0.08))
			k.box("rubber", Vector3(0, y + 0.265, 0.83), Vector3(0.84, 0.01, 0.035))
			k.pop_tint()
		1:
			# fuel / water drums
			for it in [[Vector3(-0.26, y, 0.79), Color(0.3, 0.45, 0.6)], [Vector3(0.0, y, 0.91), Color(0.7, 0.45, 0.15)],
					[Vector3(0.26, y, 0.79), Color(0.3, 0.45, 0.6)]]:
				var c: Vector3 = it[0]
				k.push_tint(it[1])
				k.cyl("paint", c, 0.11, 0.11, 0.3, 14)
				k.pop_tint()
				k.push_tint(Color(0.3, 0.3, 0.3))
				for yy in [0.06, 0.24]:
					k.push(Transform3D(Basis.IDENTITY, c + Vector3(0, yy, 0)))
					k.lathe("steel", [Vector2(0.113, -0.01), Vector2(0.116, 0.0), Vector2(0.113, 0.01)], 14, true)
					k.pop()
				k.cyl("steel", c + Vector3(0.05, 0.3, 0), 0.02, 0.02, 0.02, 6)
				k.pop_tint()
		_:
			# sacks and a sealed container with a status light
			k.push_tint(Color(0.62, 0.56, 0.42))
			for it in [Vector3(-0.24, y + 0.08, 0.77), Vector3(-0.2, y + 0.08, 0.95), Vector3(-0.22, y + 0.22, 0.85)]:
				k.sphere("cloth", it, Vector3(0.14, 0.09, 0.1), 5, 10)
			k.pop_tint()
			k.push_tint(Color(0.28, 0.4, 0.3))
			k.box("paint_panel", Vector3(0.18, y + 0.14, 0.85), Vector3(0.36, 0.28, 0.3), 0.02)
			k.pop_tint()
			k.push_tint(Color(0.3, 1.0, 0.5))
			k.box("glow", Vector3(0.18, y + 0.2, 0.70), Vector3(0.06, 0.015, 0.006))
			k.pop_tint()
			k.push_tint(Color(0.12, 0.12, 0.12))
			for x in [0.06, 0.3]:
				k.box("rubber", Vector3(x, y + 0.14, 0.85), Vector3(0.025, 0.29, 0.31))
			k.pop_tint()


# =====================================================================================================
# additive hover-field meshes (hover_glow.gdshader, amber: materials.gd formec_hover)

static func _ground_glow() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := Vector2(0.95, 1.05)
	var y := 0.02
	var corners := [Vector3(-h.x, y, -h.y), Vector3(h.x, y, -h.y), Vector3(h.x, y, h.y), Vector3(-h.x, y, h.y)]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for t in [[0, 2, 1], [0, 3, 2]]:
		for i in t:
			st.set_color(Color(1, 1, 1, 0))
			st.set_uv(uvs[i])
			st.set_normal(Vector3.UP)
			st.add_vertex(corners[i])
	var m := st.commit()
	m.surface_set_material(0, Mats.get_mat("formec_hover"))
	return m


## Emitter jet cones hanging from `tops` (the emitter discs) to the ground.
static func _jets(tops: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 10
	for top_ in tops:
		var top: Vector3 = top_
		var r0 := 0.065
		var r1 := 0.11
		var h := top.y
		for j in segs:
			var a0 := TAU * j / segs
			var a1 := TAU * (j + 1) / segs
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var q := [top + d0 * r0, top + d1 * r0, top + d1 * r1 + Vector3(0, -h, 0), top + d0 * r1 + Vector3(0, -h, 0)]
			var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			var nr := [d0, d1, d1, d0]
			for t in [[0, 1, 2], [0, 2, 3]]:
				for i in t:
					st.set_color(Color(1, 1, 1, 1))
					st.set_uv(uv[i])
					st.set_normal(nr[i])
					st.add_vertex(q[i])
	var m := st.commit()
	m.surface_set_material(0, Mats.get_mat("formec_hover"))
	return m
