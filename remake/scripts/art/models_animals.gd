extends RefCounted
## OEUF (the egg two animals lay when they breed) and STEAK (the meat a dead animal leaves, pickable).
## Same builder signature as the other models_*.gd (static func name(k: MeshKit, rng) -> Dictionary), saved
## by build_art.gd (it is in SOURCES) and by scenes/art_preview_animals.tscn -- --build.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const Mats := preload("res://scripts/art/materials.gd")
const ArtBuilder := preload("res://scripts/art/art_builder.gd")

const MODELS := {"OEUF": "oeuf", "STEAK": "steak"}


static func _lin(c: Color, a := 0.0) -> Color:
	var l := c.srgb_to_linear()
	return Color(l.r, l.g, l.b, a)


## OEUF: a 3 m leathery alien egg (original: octagonal, brown base, red / white side bands, blue / white cap)
## with 8 ridged lobes, sitting in a nest of fibrous roots.
static func oeuf(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var S := 1.0 / 16.0
	var prof := [Vector2(13.6, 0.0), Vector2(16.5, 2.5), Vector2(19.8, 7.0), Vector2(22.4, 13.5), Vector2(23.4, 20.0),
		Vector2(23.0, 24.5), Vector2(21.0, 29.5), Vector2(17.4, 35.0), Vector2(12.6, 40.0), Vector2(7.6, 44.3),
		Vector2(3.4, 47.3), Vector2(1.0, 48.6), Vector2(0.0, 49.0)]
	var segs := 48
	# (leftover detail pass: the original band colours kept but muted to fleshy, leathery tones)
	var red := Parts.ega(4).lerp(Color(0.5, 0.17, 0.13), 0.6)
	var white := Parts.ega(15).lerp(Color(0.76, 0.69, 0.53), 0.65)
	var blue := Parts.ega(1).lerp(Color(0.22, 0.26, 0.42), 0.55)
	var brown := Parts.ega(6)
	var col_at := func(th: float, y: float) -> Color:
		var lobe := int(floor(th / TAU * 8.0 + 0.5)) % 8
		var f := fposmod(th / TAU * 8.0 + 0.5, 1.0)
		var edge := smoothstep(0.0, 0.12, f) * smoothstep(1.0, 0.88, f)   # darker seams between lobes
		var band: Color = red if lobe % 2 == 0 else white
		var cap: Color = white if lobe % 2 == 0 else blue   # as the original: white cap over red, blue over white
		var c: Color = band.lerp(cap, smoothstep(20.0, 25.0, y))
		c = c.lerp(brown, smoothstep(4.0, 0.0, y))
		# leathery speckles
		var sp := fposmod(sin(th * 91.7 + y * 12.3) * 43758.5453, 1.0)
		if sp > 0.86:
			c = c.darkened(0.25)
		# organic mottling (blotchy veining in the leather)
		var mot := 0.5 + 0.5 * sin(th * 7.3 + y * 0.61) * sin(th * 3.1 - y * 0.37 + 1.7)
		c = c.lerp(c.darkened(0.35).lerp(Color(0.35, 0.3, 0.2), 0.3), mot * 0.45)
		return c.darkened(0.25 * (1.0 - edge))
	var rings := []
	for i in prof.size():
		var p: Vector2 = prof[i]
		var ring := []
		for j in segs:
			var th := TAU * j / segs
			var lobe := 1.0 + 0.045 * cos(th * 8.0) * sin(clampf(p.y / 49.0, 0.0, 1.0) * PI)
			lobe += 0.012 * sin(th * 23.0 + p.y * 0.9) * sin(clampf(p.y / 49.0, 0.0, 1.0) * PI)
			var r := p.x * lobe
			var pos := Vector3(cos(th) * r, p.y, sin(th) * r) * S
			ring.append([pos, th, p.y])
		rings.append(ring)
	# smooth normals from the ring grid
	for i in prof.size() - 1:
		for j in segs:
			var jn := (j + 1) % segs
			var q := [rings[i][j], rings[i][jn], rings[i + 1][jn], rings[i + 1][j]]
			var ns := []
			var cs := []
			for e in q:
				var pp: Vector3 = e[0]
				var n := Vector3(pp.x, 0, pp.z).normalized() * 0.9 + Vector3(0, 0.35 * (1.0 if e[2] > 22.0 else -0.25), 0)
				if e[2] > 45.0:
					n = n.lerp(Vector3.UP, 0.6)
				ns.append(n.normalized())
				cs.append(_lin(col_at.call(e[1], e[2])))
			k.tri_n("slime", q[0][0], q[2][0], q[1][0], ns[0], ns[2], ns[1], cs[0], cs[2], cs[1])
			k.tri_n("slime", q[0][0], q[3][0], q[2][0], ns[0], ns[3], ns[2], cs[0], cs[3], cs[2])
	# veins over the shell (slightly raised, faintly bioluminescent), wandering across the lobes
	k.tint(Color(0.4, 0.5, 0.55), 0.0)
	for v in 6:
		var th0 := TAU * v / 6.0 + rng.randf_range(0.1, 0.4)
		var pts := []
		var radii := []
		for s in 9:
			var y := lerpf(4.0, 44.0, s / 8.0)
			var r := _egg_r(prof, y) + 0.25
			var th := th0 + sin(s * 0.9 + v * 2.0) * 0.22
			pts.append(Vector3(cos(th) * r, y, sin(th) * r) * S)
			radii.append(0.014 if s < 7 else 0.008)
		k.tube("organic_glow", pts, radii, 5, true)
	# nest of fibrous roots around the base
	for n in 14:
		var th := TAU * n / 14.0 + rng.randf_range(-0.2, 0.2)
		var r0 := rng.randf_range(15.0, 20.0)
		var pts := []
		var radii := []
		for s in 7:
			var f := s / 6.0
			var a := th + f * rng.randf_range(0.6, 1.1)
			var r := lerpf(r0 + 5.0, r0 - 1.0, f)
			var y := sin(f * PI) * rng.randf_range(2.0, 5.5) + 0.4
			pts.append(Vector3(cos(a) * r, y, sin(a) * r) * S)
			radii.append(lerpf(0.09, 0.03, f))
		k.tint(brown.lerp(Color(0.3, 0.22, 0.14), rng.randf()), 0.0)
		k.tube("organic", pts, radii, 6, true)
	for n in 22:
		var th := rng.randf() * TAU
		var r := rng.randf_range(12.0, 26.0) * S
		k.tint(brown.darkened(rng.randf_range(0.0, 0.4)), 0.0)
		k.sphere("organic", Vector3(cos(th) * r, 0.03, sin(th) * r), Vector3(rng.randf_range(0.08, 0.2), 0.06, rng.randf_range(0.08, 0.2)), 4, 6)
	# leftover detail pass (2026-10-03): organic and slimy. Warty nodules over the lower lobes, glossy mucus runs
	# from the crown down the seams (each ending in a hanging bead), a wet sheen band, mucus strings to the nest,
	# a slime pool round the base with bubbles ("slime": glossy, a little backlight)
	var slime := Color(0.42, 0.46, 0.22)
	for n in 70:
		var th := rng.randf() * TAU
		var y := rng.randf_range(3.0, 24.0)
		var r := _shell_r(prof, th, y) + 0.05
		var s := rng.randf_range(0.25, 0.7) * S
		k.tint(col_at.call(th, y).darkened(0.18), 0.0)
		k.sphere("skin", Vector3(cos(th) * r, y, sin(th) * r) * S, Vector3(s, s * 0.8, s), 3, 6)
	for d in 11:
		var th := TAU * d / 11.0 + rng.randf_range(-0.12, 0.12)
		var y0 := rng.randf_range(38.0, 46.0)
		var y1 := rng.randf_range(10.0, 30.0)
		var pts := []
		var radii := []
		for s in 9:
			var f := s / 8.0
			var y := lerpf(y0, y1, f)
			var tth := th + sin(f * 3.0 + d) * 0.05
			var r := _shell_r(prof, tth, y) + 0.12
			pts.append(Vector3(cos(tth) * r, y, sin(tth) * r) * S)
			radii.append(lerpf(0.032, 0.016, f) * (1.0 + 0.35 * sin(f * 11.0 + d)))
		k.tint(slime.lerp(Color(0.55, 0.5, 0.3), rng.randf() * 0.5), 0.0)
		k.tube("slime", pts, radii, 6, true)
		var last: Vector3 = pts[pts.size() - 1]
		k.sphere("slime", last + Vector3(last.x, 0, last.z).normalized() * 0.01 - Vector3(0, 0.02, 0), Vector3(0.028, 0.04, 0.028), 4, 6)
	# wet sheen band where the lobes meet the base
	k.tint(slime.darkened(0.2), 0.0)
	var band := []
	var bandr := []
	for j in 49:
		var th := TAU * j / 48.0
		var y := 4.5 + sin(th * 3.0) * 1.2
		var r := _shell_r(prof, th, y) + 0.1
		band.append(Vector3(cos(th) * r, y, sin(th) * r) * S)
		bandr.append(0.03 + 0.015 * sin(th * 5.0))
	k.tube("slime", band, bandr, 5, false)
	# mucus strings sagging from the shell down to the roots
	for m in 9:
		var th := rng.randf() * TAU
		var y := rng.randf_range(5.0, 12.0)
		var a := Vector3(cos(th) * (_shell_r(prof, th, y) + 0.1), y, sin(th) * (_shell_r(prof, th, y) + 0.1)) * S
		var b := Vector3(cos(th + 0.25) * 21.0, 0.6, sin(th + 0.25) * 21.0) * S
		var pts := []
		var radii := []
		for s in 7:
			var f := s / 6.0
			pts.append(a.lerp(b, f) + Vector3(0, -0.12 * 4.0 * f * (1.0 - f), 0))
			radii.append(lerpf(0.012, 0.006, sin(f * PI)))
		k.tint(slime.lightened(0.1), 0.0)
		k.tube("slime", pts, radii, 4, false)
	# slime pool round the base (irregular, slightly domed) with bubbles
	k.tint(slime.darkened(0.3), 0.0)
	var ring := []
	for j in 24:
		var th := TAU * j / 24.0
		ring.append(Vector3(cos(th), 0, sin(th)) * rng.randf_range(1.0, 1.3) + Vector3(0, 0.012, 0))
	for j in 24:
		var a: Vector3 = ring[j]
		var b: Vector3 = ring[(j + 1) % 24]
		k.tri_n("slime", Vector3(0, 0.02, 0), b, a, Vector3.UP, Vector3.UP, Vector3.UP)
	for bi in 18:
		var th := rng.randf() * TAU
		var r := rng.randf_range(0.9, 1.15)
		var s := rng.randf_range(0.008, 0.025)
		k.tint(slime.lightened(0.2), 0.0)
		k.sphere("slime", Vector3(cos(th) * r, 0.012 + s * 0.4, sin(th) * r), Vector3(s, s * 0.7, s), 3, 6)
	# hatching cracks (scripts/art/egg_art.gd shows them stage by stage): light leaking through the shell
	var cracks := _cracks(prof, rng)
	var extras := []
	for i in cracks.size():
		var mi := MeshInstance3D.new()
		mi.name = "Crack%d" % (i + 1)
		mi.mesh = ArtBuilder.save_mesh((cracks[i] as MeshKit).commit(Mats.all(), false), "oeuf_crack%d.res" % (i + 1))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		extras.append(mi)
	return {"morph_mode": "static", "script": "res://scripts/art/egg_art.gd", "detail_extras": extras}


## Shell radius (units) at height y and angle th, with the same lobes as the shell mesh.
static func _shell_r(prof: Array, th: float, y: float) -> float:
	var sy := sin(clampf(y / 49.0, 0.0, 1.0) * PI)
	return _egg_r(prof, y) * (1.0 + 0.045 * cos(th * 8.0) * sy + 0.012 * sin(th * 23.0 + y * 0.9) * sy)


## Three stages of jagged cracks running down from the crown: stage 1 = short crown cracks, stage 2 = they
## run on and new ones start, stage 3 = long cracks with side branches. One MeshKit per stage.
static func _cracks(prof: Array, rng: RandomNumberGenerator) -> Array:
	var S := 1.0 / 16.0
	var kits := [MeshKit.new(), MeshKit.new(), MeshKit.new()]
	var on_shell := func(th: float, y: float) -> Vector3:
		var r: float = _shell_r(prof, th, y) + 0.35
		return Vector3(cos(th) * r, y, sin(th) * r) * S
	# a split in the shell: dark broken edges with the glowing inside showing through
	var seg := func(k: MeshKit, a: Vector3, b: Vector3, w: float) -> void:
		var out := Vector3(a.x + b.x, 0.0, a.z + b.z).normalized()
		var side := (b - a).cross(out).normalized() * w * 1.25
		k.tint(Color(0.14, 0.09, 0.06), 0.0)
		for sg in [-1.0, 1.0]:
			k.tube("skin", [a + side * sg, b + side * sg], [w * 0.75, w * 0.7], 4, false)
		k.tint(Color(1.0, 0.8, 0.4), 0.0)
		k.tube("glow_soft", [a, b], [w, w * 0.9], 4, false)
	for c in 5:
		var th := TAU * c / 5.0 + rng.randf_range(-0.3, 0.3)
		var y := rng.randf_range(44.0, 46.5)
		var first_stage := 0 if c < 3 else 1
		var pts := [on_shell.call(th, y)]
		var steps := 11
		for i in steps:
			th += rng.randf_range(-0.16, 0.16)
			y -= rng.randf_range(2.0, 3.2)
			pts.append(on_shell.call(th, y))
			# which stage this segment belongs to: the crack grows downwards
			var st := mini(2, first_stage + int(i / 4))
			var w := lerpf(0.03, 0.012, float(i) / steps)
			seg.call(kits[st], pts[i], pts[i + 1], w)
			if st == 2 and i % 3 == 1:
				# side branch
				var bth := th
				var by := y
				var bp: Vector3 = pts[i + 1]
				var sgn := 1.0 if rng.randf() < 0.5 else -1.0
				for b in 3:
					bth += sgn * rng.randf_range(0.06, 0.12)
					by -= rng.randf_range(0.8, 1.6)
					var np: Vector3 = on_shell.call(bth, by)
					seg.call(kits[2], bp, np, w * 0.6)
					bp = np
	return kits


static func _egg_r(prof: Array, y: float) -> float:
	for i in prof.size() - 1:
		if y <= prof[i + 1].y:
			var f: float = (y - prof[i].y) / maxf(prof[i + 1].y - prof[i].y, 0.001)
			return lerpf(prof[i].x, prof[i + 1].x, f)
	return 0.0


## STEAK: a raw hunk of alien meat on a bone (original: brown lump with grey bone ends), ~0.8 m:
## wet dark-red muscle with dried crust patches, a fat cap, marbling, a cut face with muscle rings.
static func steak(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	var S := 1.0 / 16.0
	var meat := Color(0.46, 0.08, 0.07)
	var crust := Color(0.3, 0.07, 0.05)
	var fat := Color(0.9, 0.83, 0.7)
	var bone := Color(0.82, 0.78, 0.69)
	# muscle mass: flattened overlapping lobes along x (-2.5 .. 10), thickest near the bone end
	var lumps := [[Vector3(0.6, 5.4, -0.3), Vector3(4.2, 3.4, 4.1), 0.15], [Vector3(4.6, 4.6, 0.1), Vector3(4.6, 2.9, 4.0), 0.35],
		[Vector3(8.0, 3.9, 0.0), Vector3(2.6, 2.5, 3.3), 0.55], [Vector3(2.4, 7.0, 0.9), Vector3(3.0, 1.7, 2.6), 0.7],
		[Vector3(5.2, 5.9, -1.6), Vector3(2.8, 1.6, 2.2), 0.4]]
	for L in lumps:
		k.tint(meat.lerp(crust, L[2]), 0.0)
		k.push(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), L[0] * S))
		k.sphere("skin", Vector3.ZERO, L[1] * S, 8, 14)
		k.pop()
	# fat cap along the back side
	k.tint(fat.darkened(0.12), 0.0)
	k.sphere("skin", Vector3(3.4, 5.4, 2.9) * S, Vector3(5.6, 1.5, 1.1) * S, 5, 14)
	# marbling: thin cream lenses on the surface
	for n in 18:
		var L: Array = lumps[rng.randi() % 4]
		var th := rng.randf_range(-PI * 0.9, PI * 0.9)
		var ph := rng.randf_range(-0.4, 1.0)
		var c: Vector3 = L[0]
		var r: Vector3 = L[1]
		var p := c + Vector3(cos(th) * cos(ph) * r.x, sin(ph) * r.y, sin(th) * cos(ph) * r.z) * 0.98
		k.tint(fat.darkened(rng.randf_range(0.0, 0.2)), 0.0)
		k.push(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p * S))
		k.sphere("skin", Vector3.ZERO, Vector3(rng.randf_range(0.7, 1.6), 0.2, rng.randf_range(0.2, 0.45)) * S, 3, 8)
		k.pop()
	# cut face at the thin end: fat ring, dark muscle, lighter core
	k.tint(fat, 0.0)
	k.sphere("skin", Vector3(10.2, 3.9, 0.0) * S, Vector3(0.5, 2.3, 2.9) * S, 5, 14)
	k.tint(meat.lightened(0.05), 0.0)
	k.sphere("skin", Vector3(10.45, 3.9, 0.0) * S, Vector3(0.45, 1.9, 2.4) * S, 5, 14)
	k.tint(Color(0.66, 0.2, 0.2), 0.0)
	k.sphere("skin", Vector3(10.7, 3.9, -0.3) * S, Vector3(0.35, 1.0, 1.3) * S, 4, 10)
	# bone: short shaft out of the thick end with a knobbed joint, marrow at the other end
	k.tint(bone, 0.0)
	k.tube("skin", [Vector3(-1.0, 7.4, -1.6) * S, Vector3(-3.0, 8.4, -2.8) * S, Vector3(-4.2, 9.0, -3.4) * S], [0.05, 0.048, 0.05], 10, false)
	k.sphere("skin", Vector3(-4.5, 9.3, -3.3) * S, Vector3(1.05, 0.85, 0.9) * S, 6, 10)
	k.sphere("skin", Vector3(-4.2, 8.6, -4.1) * S, Vector3(0.85, 0.8, 0.8) * S, 6, 10)
	return {"morph_mode": "static", "visibility_end": 120.0}
