extends RefCounted
## ArchKit: the detail / weathering parts of the architecture detail pass (user request 2026-10-02: buildings,
## walls, doors, gates, fence posts much more detailed; art direction "gritty and dirty": used and neglected,
## heavy grime, soot and rust streaks, sand at the base, chipped and patched paint, mismatched repair panels,
## exposed cables and pipes, unreadable spray marks, failing lamps, muted colours, low specular).
## Used by models_arch.gd, models_city.gd and models_doors.gd.
##
## Conventions (as parts.gd): wall-space parts draw in the kit's current transform with X along the wall,
## Y up and +Z out of the wall; "z" arguments are the wall surface's local z (decal-like layers sit a few mm in
## front of it, at least `LAYER` apart, see the coplanar-faces rule in the main README).
## Small parts (bolts, stencils, keypads, cables, interiors) go into a second kit drawn by `fine()`: a child
## "Fine" of Detail with a short visibility range and no shadow, so the detail costs nothing far away.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const Mats := preload("res://scripts/art/materials.gd")
const ArtBuilder := preload("res://scripts/art/art_builder.gd")

## clean material key -> weathered variant (materials.gd "grime_*")
const GRIT_MAP := {"paint": "grime_paint", "paint_panel": "grime_panel", "steel": "grime_steel",
	"concrete": "grime_concrete", "stucco": "grime_stucco"}
const GRADE := 0.3          # MeshKit.grade: muted, slightly darkened tints
const LAYER := 0.004        # minimum gap between stacked decal layers (as Model3D.LAYER_STEP)

const SAND := Color(0.55, 0.49, 0.4)       # dirt colour of stains (the drifts themselves: GROUND, below)
const GROUND := Color(0.93, 0.93, 0.93)    # drift vertex tint: the hue comes from the planet's sand material
const SOOT := Color(0.05, 0.045, 0.04)
const DIRT := Color(0.15, 0.12, 0.09)
const RUST := Color(0.34, 0.17, 0.07)
const WATER := Color(0.12, 0.11, 0.1)
const VERDIGRIS := Color(0.28, 0.45, 0.38)
## spray-can colours for the unreadable marks (muted)
const SPRAY := [Color(0.6, 0.17, 0.13), Color(0.18, 0.42, 0.48), Color(0.8, 0.78, 0.72), Color(0.76, 0.6, 0.18),
	Color(0.1, 0.1, 0.1), Color(0.34, 0.5, 0.24), Color(0.5, 0.25, 0.55)]


# ------------------------------------------------------------------------------------------- kits

## Switches a kit to the weathered materials and the muted grade.
static func grit(k: MeshKit, grade := GRADE) -> MeshKit:
	k.key_map = GRIT_MAP.duplicate()
	k.grade = grade
	return k


## A new weathered kit (for fine-detail kits and the door rigs' moving parts).
static func kit(grade := GRADE) -> MeshKit:
	return grit(MeshKit.new(), grade)


## The fine-detail mesh as a child of Detail: drawn up to `vis_end` m, no shadow. Mesh: art/meshes/<model>_<suffix>.res.
static func fine(f: MeshKit, rng: RandomNumberGenerator, vis_end := 70.0, suffix := "fine") -> MeshInstance3D:
	var model := String(rng.get_meta("model", "arch")).to_lower()
	var mesh := f.commit(Mats.all(), true)
	ArtBuilder.save_mesh(mesh, "%s_%s.res" % [model, suffix])
	var mi := MeshInstance3D.new()
	mi.name = "Fine" if suffix == "fine" else suffix.capitalize().replace(" ", "")
	mi.mesh = mesh
	mi.visibility_range_end = vis_end
	mi.visibility_range_end_margin = 5.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Fine-detail mesh + the ground-contact layer (every "sand" surface of `k`, moved into its own child "Ground"
## that takes the planet's soil colour at runtime, scripts/art/ground_tint.gd), for "detail_extras".
static func extras(k: MeshKit, f: MeshKit, rng: RandomNumberGenerator, vis_end := 70.0) -> Array:
	var out := [fine(f, rng, vis_end)]
	var g := ground(k, rng)
	if g:
		out.append(g)
	var sc := scatter(k, rng)
	if sc:
		out.append(sc)
	return out


static func ground(k: MeshKit, rng: RandomNumberGenerator, vis_end := 180.0) -> MeshInstance3D:
	if not k._st.has("sand"):
		return null
	var g := MeshKit.new()
	g._st["sand"] = k._st["sand"]
	k._st.erase("sand")
	var model := String(rng.get_meta("model", "arch")).to_lower()
	var mesh := g.commit(Mats.all(), true)
	ArtBuilder.save_mesh(mesh, "%s_ground.res" % model)
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = mesh
	mi.visibility_range_end = vis_end
	mi.visibility_range_end_margin = 5.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_script(load("res://scripts/art/ground_tint.gd"))
	return mi


## Loose ground scatter (rubble, debris) outside a model: drawn into a side kit of `k` (same material map, grade
## and current transform) that `extras()` / `scatter()` turn into the "Scatter" child of Detail. Each piece is
## recorded (meta `scatter_pieces`) so scatter_clip.gd can drop the pieces of each placement that would lie inside
## a building or solid object (user request 2026-10-03).
static func rubble(k: MeshKit, center: Vector3, radius: float, n: int, rng: RandomNumberGenerator, col := Color(0.45, 0.4, 0.34)) -> void:
	Parts.rubble(_scatter_side(k), center, radius, n, rng, col, k.get_meta("scatter_pieces"))


## `debris()` (cans, scrap, offcuts, stones) as loose ground scatter, see `rubble`.
static func ground_debris(k: MeshKit, rng: RandomNumberGenerator, center: Vector3, radius: float, n: int, keep_clear: Array = []) -> void:
	debris(_scatter_side(k), rng, center, radius, n, keep_clear, k.get_meta("scatter_pieces"))


static func _scatter_side(k: MeshKit) -> MeshKit:
	if not k.has_meta("scatter_kit"):
		var s := MeshKit.new()
		s.key_map = k.key_map.duplicate()
		s.grade = k.grade
		k.set_meta("scatter_kit", s)
		k.set_meta("scatter_pieces", [])
	var sk: MeshKit = k.get_meta("scatter_kit")
	sk.xf = k.xf
	sk.color = k.color
	return sk


## The "Scatter" child of Detail from `k`'s scatter side kit (art/meshes/<model>_scatter.res, no shadow, meta
## `scatter_pieces` = Vector4(centre, radius) per piece in Detail space), or null when `k` has none.
static func scatter(k: MeshKit, rng: RandomNumberGenerator, vis_end := 150.0) -> MeshInstance3D:
	if not k.has_meta("scatter_kit"):
		return null
	var s: MeshKit = k.get_meta("scatter_kit")
	var pieces: Array = k.get_meta("scatter_pieces")
	k.remove_meta("scatter_kit")
	k.remove_meta("scatter_pieces")
	if pieces.is_empty():
		return null
	var model := String(rng.get_meta("model", "arch")).to_lower()
	var mesh := s.commit(Mats.all(), true)
	ArtBuilder.save_mesh(mesh, "%s_scatter.res" % model)
	var mi := MeshInstance3D.new()
	mi.name = "Scatter"
	mi.mesh = mesh
	mi.visibility_range_end = vis_end
	mi.visibility_range_end_margin = 5.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("scatter_pieces", PackedVector4Array(pieces))
	return mi


static func _lin(k: MeshKit, c: Color) -> Color:
	k.push_tint(c)
	var l := k.color
	k.pop_tint()
	l.a = 0.0
	return l


# ------------------------------------------------------------------------------------------- weathering decals
# Soft stains drawn in the wall's own material: the rim vertices take the wall colour, the core the stain colour,
# so the stain fades into the wall and the surface texture runs on across it.

## Irregular smudge (soot above a vent / lamp, oil, scorch) centred at (cx, cy), radii rx, ry.
static func smudge(k: MeshKit, rng: RandomNumberGenerator, key: String, wall: Color, stain: Color, cx: float, cy: float, rx: float, ry: float, z: float, strength := 0.85) -> void:
	var cw := _lin(k, wall)
	var cs := cw.lerp(_lin(k, stain), strength)
	var n := Vector3(0, 0, 1)
	var c := Vector3(cx + rng.randf_range(-0.15, 0.15) * rx, cy + rng.randf_range(-0.15, 0.15) * ry, z)
	var seg := 12
	var pts := []
	for i in seg:
		var a := TAU * i / seg
		var r := rng.randf_range(0.7, 1.15)
		pts.append(Vector3(cx + cos(a) * rx * r, cy + sin(a) * ry * r, z))
	# inner ring (half strength) for a softer falloff
	var mid := []
	for p in pts:
		mid.append(c.lerp(p, 0.5))
	var cm := cw.lerp(cs, 0.6)
	for i in seg:
		var j := (i + 1) % seg
		k.tri_n(key, c, mid[i], mid[j], n, n, n, cs, cm, cm)
		k.tri_n(key, mid[i], pts[i], pts[j], n, n, n, cm, cw, cw)
		k.tri_n(key, mid[i], pts[j], mid[j], n, n, n, cm, cw, cm)


## Streak running down from (x, ytop): rust under a bolt / sill, water under a ledge, soot under a vent.
static func streak(k: MeshKit, rng: RandomNumberGenerator, key: String, wall: Color, stain: Color, x: float, ytop: float, length: float, w: float, z: float, strength := 0.8) -> void:
	var cw := _lin(k, wall)
	var cs := cw.lerp(_lin(k, stain), strength)
	var n := Vector3(0, 0, 1)
	var rows := 5
	var xs := x
	var prev := []
	for r in rows + 1:
		var t := float(r) / rows
		var y := ytop - length * t
		var hw := w * 0.5 * lerpf(1.0, 0.25, t) * rng.randf_range(0.8, 1.2)
		if r > 0:
			xs += rng.randf_range(-0.012, 0.012)
		var col := cs.lerp(cw, pow(t, 0.8))
		var row := [Vector3(xs - hw, y, z), Vector3(xs, y, z), Vector3(xs + hw, y, z)]
		var cols := [cw.lerp(col, 0.35), col, cw.lerp(col, 0.35)]
		if r > 0:
			for i in 2:
				var a: Vector3 = row[i]
				var b: Vector3 = row[i + 1]
				var c: Vector3 = prev[0][i + 1]
				var d: Vector3 = prev[0][i]
				# a, b bottom; d, c top: CCW seen from +Z
				k.tri_n(key, a, b, c, n, n, n, cols[i], cols[i + 1], prev[1][i + 1])
				k.tri_n(key, a, c, d, n, n, n, cols[i], prev[1][i + 1], prev[1][i])
		prev = [row, cols]


## A row of streaks under a ledge (window sill, coping, eave, bolts) between x0 and x1.
static func streaks(k: MeshKit, rng: RandomNumberGenerator, key: String, wall: Color, stain: Color, x0: float, x1: float, ytop: float, length: float, n: int, z: float, strength := 0.7) -> void:
	for i in n:
		var x := lerpf(x0, x1, (i + rng.randf_range(0.2, 0.8)) / n)
		streak(k, rng, key, wall, stain, x, ytop, length * rng.randf_range(0.5, 1.1), rng.randf_range(0.08, 0.26), z, strength * rng.randf_range(0.7, 1.0))


## Stain band rising from the ground (splashed dirt, sand scour, damp) between x0 and x1, ragged top edge.
static func base_stain(k: MeshKit, rng: RandomNumberGenerator, key: String, wall: Color, stain: Color, x0: float, x1: float, h: float, z: float, strength := 0.75) -> void:
	var cw := _lin(k, wall)
	var cs := cw.lerp(_lin(k, stain), strength)
	var n := Vector3(0, 0, 1)
	var cnt := maxi(1, int((x1 - x0) / 0.35))
	var tops := []
	for i in cnt + 1:
		tops.append(h * rng.randf_range(0.6, 1.3))
	for i in cnt:
		var xa := lerpf(x0, x1, float(i) / cnt)
		var xb := lerpf(x0, x1, float(i + 1) / cnt)
		var ya: float = tops[i]
		var yb: float = tops[i + 1]
		var a := Vector3(xa, 0.0, z)
		var b := Vector3(xb, 0.0, z)
		var bm := Vector3(xb, yb * 0.45, z)
		var am := Vector3(xa, ya * 0.45, z)
		var c := Vector3(xb, yb, z)
		var d := Vector3(xa, ya, z)
		var cmid := cw.lerp(cs, 0.65)
		k.tri_n(key, a, b, bm, n, n, n, cs, cs, cmid)
		k.tri_n(key, a, bm, am, n, n, n, cs, cmid, cmid)
		k.tri_n(key, am, bm, c, n, n, n, cmid, cmid, cw)
		k.tri_n(key, am, c, d, n, n, n, cmid, cw, cw)


## Thin dark crack (a wandering ribbon) from (x, y) going `len` in direction `ang` (radians, 0 = +X).
static func crack(k: MeshKit, rng: RandomNumberGenerator, x: float, y: float, length: float, ang: float, z: float, col := Color(0.08, 0.07, 0.06)) -> void:
	var pts := [Vector2(x, y)]
	var p := Vector2(x, y)
	var segs := maxi(3, int(length / 0.12))
	var a := ang
	for i in segs:
		a += rng.randf_range(-0.6, 0.6)
		p += Vector2(cos(a), sin(a)) * (length / segs)
		pts.append(p)
		if i == segs / 2 and rng.randf() < 0.6:
			# a short branch
			var q := p
			var b := a + rng.randf_range(0.6, 1.1) * (1.0 if rng.randf() < 0.5 else -1.0)
			var br := [q]
			for j in 3:
				q += Vector2(cos(b), sin(b)) * (length / segs) * 0.7
				br.append(q)
			ribbon(k, "matte", br, 0.008, z + LAYER, col)
	ribbon(k, "matte", pts, 0.012, z, col)


# ------------------------------------------------------------------------------------------- flat marks

## Flat ribbon along a 2D polyline on the plane z (wall space), width w, facing +Z.
static func ribbon(k: MeshKit, key: String, pts: Array, w: float, z: float, col: Color) -> void:
	k.push_tint(col)
	for i in pts.size() - 1:
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[i + 1]
		var d := (q - p)
		if d.length() < 1e-4:
			continue
		d = d.normalized()
		var nn := Vector2(-d.y, d.x) * w * 0.5
		var e := d * w * 0.3   # overlap the joints a little
		k.quad(key, Vector3(p.x - nn.x - e.x, p.y - nn.y - e.y, z), Vector3(q.x - nn.x + e.x, q.y - nn.y + e.y, z),
			Vector3(q.x + nn.x + e.x, q.y + nn.y + e.y, z), Vector3(p.x + nn.x - e.x, p.y + nn.y - e.y, z), -1.0, false)
	k.pop_tint()


## Unreadable spray marks in the box (cx, cy, w, h): loops, zigzags, arrows, tallies, glyph circles. No text.
static func graffiti(k: MeshKit, rng: RandomNumberGenerator, cx: float, cy: float, w: float, h: float, z: float, tags := 2) -> void:
	for t in tags:
		var col: Color = SPRAY[rng.randi() % SPRAY.size()]
		col = col.lerp(Color(0.4, 0.38, 0.35), rng.randf_range(0.15, 0.4))  # faded
		var zz := z + t * LAYER
		var ox := cx + rng.randf_range(-0.3, 0.3) * w
		var oy := cy + rng.randf_range(-0.25, 0.25) * h
		var s := minf(w, h) * rng.randf_range(0.35, 0.6)
		var lw := clampf(s * 0.07, 0.018, 0.05)
		var kind := rng.randi() % 5
		var pts := []
		match kind:
			0:  # looping scribble with a tail
				var n := 26
				for i in n:
					var a := TAU * 1.6 * i / n
					var r := s * (0.35 + 0.15 * sin(i * 0.9)) * (1.0 + 0.3 * float(i) / n)
					pts.append(Vector2(ox + cos(a) * r * 1.6, oy + sin(a) * r))
				pts.append(Vector2(ox + s * 1.2, oy - s * 0.5))
			1:  # zigzag bolt
				var n := 6
				for i in n:
					pts.append(Vector2(ox - s + 2.0 * s * i / (n - 1), oy + (s * 0.4 if i % 2 == 0 else -s * 0.4) + rng.randf_range(-0.05, 0.05) * s))
			2:  # arrow
				var a := rng.randf_range(-0.5, 0.5) + (PI if rng.randf() < 0.5 else 0.0)
				var d := Vector2(cos(a), sin(a))
				var p0 := Vector2(ox, oy) - d * s
				var p1 := Vector2(ox, oy) + d * s
				pts = [p0, p1]
				ribbon(k, "matte", [p1, p1 - d.rotated(0.5) * s * 0.45], lw, zz, col)
				ribbon(k, "matte", [p1, p1 - d.rotated(-0.5) * s * 0.45], lw, zz, col)
			3:  # tally marks struck through
				for i in 4:
					var x := ox - s * 0.5 + i * s * 0.3
					ribbon(k, "matte", [Vector2(x, oy - s * 0.45), Vector2(x + rng.randf_range(-0.03, 0.03), oy + s * 0.45)], lw, zz, col)
				pts = [Vector2(ox - s * 0.7, oy - s * 0.35), Vector2(ox + s * 0.7, oy + s * 0.3)]
			_:  # glyph circle with a cross
				var n := 18
				for i in n + 1:
					var a := TAU * i / n
					pts.append(Vector2(ox + cos(a) * s * 0.5, oy + sin(a) * s * 0.5))
				ribbon(k, "matte", [Vector2(ox - s * 0.35, oy - s * 0.35), Vector2(ox + s * 0.35, oy + s * 0.35)], lw, zz, col)
				ribbon(k, "matte", [Vector2(ox - s * 0.35, oy + s * 0.35), Vector2(ox + s * 0.35, oy - s * 0.35)], lw, zz, col)
		ribbon(k, "matte", pts, lw, zz, col)
		# drips under the heaviest strokes
		for i in rng.randi_range(1, 3):
			var p: Vector2 = pts[rng.randi() % pts.size()]
			ribbon(k, "matte", [p, p - Vector2(rng.randf_range(-0.01, 0.01), rng.randf_range(0.06, 0.25))], lw * 0.4, zz, col)


## 7-segment stencil digits (bay / unit numbers) with stencil bridges, left edge at x, baseline y, height s.
static func stencil_digits(k: MeshKit, digits: String, x: float, y: float, s: float, z: float, col := Color(0.82, 0.8, 0.72)) -> void:
	const SEG := {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc",
		"7": "abc", "8": "abcdefg", "9": "abcdfg", "-": "g"}
	var w := s * 0.55
	var t := s * 0.13
	k.push_tint(col)
	for i in digits.length():
		var ch := digits[i]
		var x0 := x + i * (w + s * 0.25)
		var segs: String = SEG.get(ch, "")
		for sg in segs:
			var r := Rect2()
			match sg:
				"a": r = Rect2(x0 + t, y + s - t, w - 2 * t, t)
				"g": r = Rect2(x0 + t, y + s * 0.5 - t * 0.5, w - 2 * t, t)
				"d": r = Rect2(x0 + t, y, w - 2 * t, t)
				"f": r = Rect2(x0, y + s * 0.5 + t * 0.4, t, s * 0.5 - t * 1.2)
				"b": r = Rect2(x0 + w - t, y + s * 0.5 + t * 0.4, t, s * 0.5 - t * 1.2)
				"e": r = Rect2(x0, y + t * 0.8, t, s * 0.5 - t * 1.2)
				"c": r = Rect2(x0 + w - t, y + t * 0.8, t, s * 0.5 - t * 1.2)
			k.quad("matte", Vector3(r.position.x, r.position.y, z), Vector3(r.end.x, r.position.y, z), Vector3(r.end.x, r.end.y, z), Vector3(r.position.x, r.end.y, z), -1.0, false)
	k.pop_tint()


## Stencilled chevrons / arrow band (direction marks), centred at (cx, cy), pointing +X (dir = 1) or -X (-1).
static func stencil_chevrons(k: MeshKit, cx: float, cy: float, s: float, n: int, dir: float, z: float, col := Color(0.8, 0.7, 0.3)) -> void:
	for i in n:
		var x := cx + (i - (n - 1) * 0.5) * s * 0.6
		ribbon(k, "matte", [Vector2(x - dir * s * 0.2, cy + s * 0.4), Vector2(x + dir * s * 0.2, cy), Vector2(x - dir * s * 0.2, cy - s * 0.4)], s * 0.16, z, col)


## Hazard pictogram (triangle with a lightning zig-zag), no text. Centred at (cx, cy), size s.
static func hazard_sign(k: MeshKit, cx: float, cy: float, s: float, z: float) -> void:
	k.push_tint(Color(0.82, 0.66, 0.16))
	k.poly("plastic", [Vector3(cx - s * 0.5, cy - s * 0.4, z), Vector3(cx + s * 0.5, cy - s * 0.4, z), Vector3(cx, cy + s * 0.48, z)])
	k.pop_tint()
	ribbon(k, "matte", [Vector2(cx - s * 0.5, cy - s * 0.4), Vector2(cx + s * 0.5, cy - s * 0.4), Vector2(cx, cy + s * 0.48), Vector2(cx - s * 0.5, cy - s * 0.4)], s * 0.07, z + LAYER, Color(0.08, 0.08, 0.08))
	ribbon(k, "matte", [Vector2(cx + s * 0.06, cy + s * 0.26), Vector2(cx - s * 0.1, cy - s * 0.02), Vector2(cx + s * 0.08, cy - s * 0.02), Vector2(cx - s * 0.06, cy - s * 0.3)], s * 0.06, z + LAYER, Color(0.08, 0.08, 0.08))


# ------------------------------------------------------------------------------------------- physical details

## Mismatched repair plate (bolted, a little skewed) in wall space, plate back on the surface z.
static func patch(k: MeshKit, rng: RandomNumberGenerator, x: float, y: float, w: float, h: float, z: float, col := Color(-1, 0, 0), key := "paint") -> void:
	if col.r < 0.0:
		col = [Color(0.45, 0.43, 0.38), Color(0.36, 0.4, 0.34), Color(0.5, 0.36, 0.26), Color(0.32, 0.34, 0.38), Color(0.55, 0.52, 0.45)][rng.randi() % 5]
	k.push(Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.05, 0.05)), Vector3(x, y, z)))
	k.push_tint(col)
	k.box(key, Vector3(0, 0, 0.008), Vector3(w, h, 0.016), 0.006)
	k.pop_tint()
	k.push_tint(Parts.STEEL.darkened(0.3))
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			k.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(sx * (w * 0.5 - 0.05), sy * (h * 0.5 - 0.05), 0.016)))
			k.cyl("steel", Vector3.ZERO, 0.014, 0.011, 0.01, 6, true, false)
			k.pop()
	k.pop_tint()
	# weld bead along the top edge
	k.push_tint(Color(0.25, 0.22, 0.2))
	k.rod("steel", Vector3(-w * 0.5, h * 0.5, 0.004), Vector3(w * 0.5, h * 0.5, 0.004), 0.008, 5)
	k.pop_tint()
	k.pop()


## Rust / water streaks below a patch-sized area, convenience for builders.
static func rust_under(k: MeshKit, rng: RandomNumberGenerator, key: String, wall: Color, x: float, y: float, w: float, z: float, length := 0.6) -> void:
	streaks(k, rng, key, wall, RUST, x - w * 0.5, x + w * 0.5, y, length, maxi(1, int(w / 0.25)), z, 0.75)


## Sagging cable between two points (model or wall space).
static func cable(k: MeshKit, a: Vector3, b: Vector3, sag: float, r := 0.012, col := Color(0.07, 0.07, 0.075)) -> void:
	var pts := []
	var rad := []
	for i in 9:
		var t := i / 8.0
		pts.append(a.lerp(b, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0))
		rad.append(r)
	k.push_tint(col)
	k.tube("rubber", pts, rad, 5, false)
	k.pop_tint()


## A loose bundle of n cables (mixed colours) with clips at both ends.
static func cable_bundle(k: MeshKit, rng: RandomNumberGenerator, a: Vector3, b: Vector3, n: int, sag: float, spread := Vector3(0, 0.03, 0.025)) -> void:
	var cols := [Color(0.07, 0.07, 0.075), Color(0.3, 0.1, 0.08), Color(0.12, 0.2, 0.3), Color(0.45, 0.4, 0.15), Color(0.2, 0.2, 0.2)]
	for i in n:
		var off := Vector3(0, spread.y * (i - n * 0.5), spread.z * rng.randf_range(-1, 1))
		cable(k, a + off, b + off, sag * rng.randf_range(0.7, 1.4), rng.randf_range(0.008, 0.016), cols[i % cols.size()])
	k.push_tint(Parts.DARK_STEEL)
	k.box("steel", a, Vector3(0.05, spread.y * n + 0.04, 0.06), 0.008)
	k.box("steel", b, Vector3(0.05, spread.y * n + 0.04, 0.06), 0.008)
	k.pop_tint()


## Conduit run (wall space or model space) with saddle clips every ~0.8 m.
static func conduit(k: MeshKit, pts: Array, r := 0.022, col := Color(0.32, 0.33, 0.3)) -> void:
	Parts.pipe(k, pts, r, col, "steel", true)


## Door keypad (wall space, on the surface z): housing, 3x4 buttons, small screen, status LED.
static func keypad(k: MeshKit, x: float, y: float, z: float, led := Color(1.0, 0.25, 0.1)) -> void:
	k.push_tint(Color(0.16, 0.17, 0.18))
	k.box("plastic", Vector3(x, y, z + 0.02), Vector3(0.15, 0.24, 0.04), 0.01)
	k.pop_tint()
	k.push_tint(Color(0.45, 0.44, 0.4))
	for r in 4:
		for c in 3:
			k.box("plastic", Vector3(x - 0.036 + c * 0.036, y - 0.075 + r * 0.032, z + 0.043), Vector3(0.026, 0.022, 0.008), 0.003)
	k.pop_tint()
	k.push_tint(Color(0.3, 0.8, 0.55))
	k.box("glow_soft", Vector3(x, y + 0.075, z + 0.041), Vector3(0.1, 0.035, 0.004), 0.0)
	k.pop_tint()
	k.push_tint(led)
	k.box("glow", Vector3(x + 0.055, y + 0.105, z + 0.041), Vector3(0.012, 0.012, 0.004), 0.0)
	k.pop_tint()
	# cable from the housing down into the wall
	k.push_tint(Color(0.07, 0.07, 0.075))
	k.tube("rubber", [Vector3(x, y - 0.12, z + 0.02), Vector3(x + 0.01, y - 0.2, z + 0.03), Vector3(x + 0.02, y - 0.32, z + 0.012)], [0.008, 0.008, 0.008], 5, false)
	k.pop_tint()


## Pull handle (wall / leaf space) from y0 to y1 at x, standing off the surface z.
static func handle(k: MeshKit, x: float, y0: float, y1: float, z: float) -> void:
	k.push_tint(Parts.STEEL.darkened(0.2))
	k.box("steel", Vector3(x, y0, z + 0.025), Vector3(0.03, 0.04, 0.05), 0.006)
	k.box("steel", Vector3(x, y1, z + 0.025), Vector3(0.03, 0.04, 0.05), 0.006)
	k.rod("steel", Vector3(x, y0, z + 0.05), Vector3(x, y1, z + 0.05), 0.014, 8)
	k.pop_tint()


## Wall lamp in wall space: arm + caged shade; state 0 lit, 1 flickering (glow_flicker), 2 broken (dark, hanging).
static func lamp(k: MeshKit, x: float, y: float, z: float, state := 0, light := Parts.WARM_LIGHT) -> void:
	k.push_tint(Parts.DARK_STEEL)
	k.box("paint", Vector3(x, y, z + 0.02), Vector3(0.12, 0.16, 0.04), 0.01)
	k.beam("steel", Vector3(x, y + 0.04, z + 0.03), Vector3(x, y + 0.08, z + 0.24), 0.03, 0.03, 0.005)
	k.pop_tint()
	var head := Transform3D(Basis.IDENTITY, Vector3(x, y + 0.06, z + 0.26))
	if state == 2:
		head = Transform3D(Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.BACK, 0.35), Vector3(x + 0.02, y + 0.03, z + 0.25))
	k.push(head)
	k.push_tint(Color(0.3, 0.32, 0.3))
	k.lathe("paint", [Vector2(0.03, 0.04), Vector2(0.06, 0.03), Vector2(0.11, -0.04), Vector2(0.115, -0.05)], 10, true)
	k.lathe("paint", [Vector2(0.11, -0.05), Vector2(0.105, -0.04), Vector2(0.055, 0.025), Vector2(0.025, 0.035)], 10, true)
	k.pop_tint()
	if state == 2:
		k.push_tint(Color(0.12, 0.12, 0.11))
		k.disc("plastic", Vector3(0, -0.045, 0), 0.095, 10, false)
		k.pop_tint()
	else:
		k.push_tint(light)
		k.disc("glow" if state == 0 else "glow_flicker", Vector3(0, -0.045, 0), 0.095, 10, false)
		k.pop_tint()
	k.push_tint(Parts.DARK_STEEL)
	for i in 4:
		var a := i * PI / 2 + PI / 4
		k.rod("steel", Vector3(cos(a) * 0.1, -0.05, sin(a) * 0.1), Vector3(cos(a) * 0.04, -0.12, sin(a) * 0.04), 0.005, 4)
	k.pop_tint()
	k.pop()


# ------------------------------------------------------------------------------------------- ground contact

## Wind-blown sand drift along the ground line a -> b (model space, y = 0), piled against the face whose
## outward horizontal normal is `out`; `depth` how far it runs out, `height` up the face. Tapers at both ends.
static func sand_drift(k: MeshKit, rng: RandomNumberGenerator, a: Vector3, b: Vector3, out: Vector3, depth: float, height: float, col := GROUND) -> void:
	var len := a.distance_to(b)
	if len < 0.2:
		return
	out = Vector3(out.x, 0, out.z).normalized()
	var n := maxi(3, int(len / 0.3))
	var prof := 4
	var rows := []
	for i in n + 1:
		var t := float(i) / n
		var taper := sin(PI * t)
		taper = pow(taper, 0.6)
		var h := height * taper * rng.randf_range(0.6, 1.25)
		var d := depth * (0.3 + 0.7 * taper) * rng.randf_range(0.7, 1.2)
		var base := a.lerp(b, t)
		var row := []
		for j in prof + 1:
			var u := float(j) / prof
			# concave-up dune profile: steep against the wall, long tail
			var y := h * pow(1.0 - u, 1.8) - 0.03 * u
			row.append(base + out * (d * u - 0.03) + Vector3(0, y, 0))
		rows.append(row)
	var inside := (a + b) * 0.5 - out * 0.6 + Vector3(0, -0.6, 0)
	for i in n:
		var c0 := col.darkened(rng.randf_range(0.0, 0.12))
		k.push_tint(c0)
		for j in prof:
			var p00: Vector3 = rows[i][j]
			var p10: Vector3 = rows[i + 1][j]
			var p11: Vector3 = rows[i + 1][j + 1]
			var p01: Vector3 = rows[i][j + 1]
			k.tri_out("sand", p00, p10, p11, inside)
			k.tri_out("sand", p00, p11, p01, inside)
		k.pop_tint()


## Sand drifts all round a rectangular footprint (model space, axis aligned, outer half-extents), leaving the
## spans in `gaps` (Array of [side, u0, u1], side 0 = -Z, 1 = +X, 2 = +Z, 3 = -X; u along the side from its
## left end seen from outside) free, e.g. the door.
static func drifts_around(k: MeshKit, rng: RandomNumberGenerator, x0: float, x1: float, z0: float, z1: float, depth: float, height: float, gaps: Array = [], col := GROUND) -> void:
	var sides := [[Vector3(x1, 0, z0), Vector3(x0, 0, z0), Vector3(0, 0, -1)], [Vector3(x1, 0, z1), Vector3(x1, 0, z0), Vector3(1, 0, 0)],
		[Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3(0, 0, 1)], [Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3(-1, 0, 0)]]
	for s in 4:
		var a: Vector3 = sides[s][0]
		var b: Vector3 = sides[s][1]
		var spans := [[0.0, a.distance_to(b)]]
		for g in gaps:
			if int(g[0]) != s:
				continue
			var nsp := []
			for sp in spans:
				if g[2] <= sp[0] or g[1] >= sp[1]:
					nsp.append(sp)
					continue
				if g[1] > sp[0]:
					nsp.append([sp[0], g[1]])
				if g[2] < sp[1]:
					nsp.append([g[2], sp[1]])
			spans = nsp
		var dir := (b - a).normalized()
		for sp in spans:
			# skip the corners (the plinth / posts) a little
			var u0: float = sp[0] + 0.15
			var u1: float = sp[1] - 0.15
			if u1 - u0 < 0.5:
				continue
			# a few separate drifts per span
			var u := u0
			while u < u1 - 0.4:
				var l := minf(rng.randf_range(1.2, 3.0), u1 - u)
				if rng.randf() < 0.8:
					sand_drift(k, rng, a + dir * u, a + dir * (u + l), sides[s][2], depth * rng.randf_range(0.6, 1.1), height * rng.randf_range(0.6, 1.1), col)
				u += l + rng.randf_range(0.1, 0.6)


## Small debris scatter on the ground (stones, scraps, cans): model space, avoids `keep_clear` rects (x0, z0, x1, z1).
static func debris(k: MeshKit, rng: RandomNumberGenerator, center: Vector3, radius: float, n: int, keep_clear: Array = [], pieces = null) -> void:
	var placed := 0
	var tries := 0
	while placed < n and tries < n * 6:
		tries += 1
		var a := rng.randf() * TAU
		var d := radius * sqrt(rng.randf())
		var p := center + Vector3(cos(a) * d, 0, sin(a) * d)
		var blocked := false
		for r in keep_clear:
			if p.x > r[0] and p.x < r[2] and p.z > r[1] and p.z < r[3]:
				blocked = true
		if blocked:
			continue
		placed += 1
		if pieces is Array:
			var w := k.xf * p
			pieces.append(Vector4(w.x, w.y, w.z, 0.2))
		var kind := rng.randi() % 4
		k.push(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))
		match kind:
			0:  # crushed can
				k.push_tint([Color(0.5, 0.2, 0.15), Color(0.2, 0.35, 0.4), Color(0.6, 0.58, 0.5)][rng.randi() % 3])
				k.push(Transform3D(Basis(Vector3.BACK, PI / 2 + rng.randf_range(-0.2, 0.2)), Vector3(0, 0.03, 0)))
				k.cyl("paint", Vector3(0, -0.06, 0), 0.03, 0.033, 0.11, 8)
				k.pop()
				k.pop_tint()
			1:  # bent sheet scrap
				k.push_tint(Color(0.4, 0.36, 0.3))
				k.push(Transform3D(Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)), Vector3(0, 0.01, 0)))
				k.box("rust", Vector3.ZERO, Vector3(rng.randf_range(0.15, 0.35), 0.006, rng.randf_range(0.1, 0.25)), 0.0)
				k.pop()
				k.pop_tint()
			2:  # bolt / pipe offcut
				k.push_tint(Parts.STEEL.darkened(0.3))
				k.rod("steel", Vector3(-0.1, 0.02, 0), Vector3(0.12, 0.02, 0.02), 0.02, 6)
				k.pop_tint()
			_:  # stones
				k.push_tint(Color(0.42, 0.38, 0.33))
				var s := rng.randf_range(0.04, 0.1)
				k.sphere("rock", Vector3(0, s * 0.3, 0), Vector3(s, s * 0.6, s * 0.8), 3, 5)
				k.pop_tint()
		k.pop()


# ------------------------------------------------------------------------------------------- roof kit (model space)

## Tilted solar panel on a frame, centre of the base at c, panel w x d, tilted `tilt` rad about local X, yawed.
static func solar(k: MeshKit, c: Vector3, w: float, d: float, tilt := 0.35, yaw := 0.0, broken := -1) -> void:
	k.push(Transform3D(Basis(Vector3.UP, yaw), c))
	var top := 0.35 + d * 0.5 * sin(tilt)
	# legs
	k.push_tint(Parts.DARK_STEEL)
	for sx in [-1.0, 1.0]:
		k.beam("steel", Vector3(sx * w * 0.42, 0, -d * 0.4), Vector3(sx * w * 0.42, top - d * 0.4 * sin(tilt) - 0.02, -d * 0.4 * cos(tilt)), 0.04, 0.04, 0.005)
		k.beam("steel", Vector3(sx * w * 0.42, 0, d * 0.4), Vector3(sx * w * 0.42, top + d * 0.4 * sin(tilt) - 0.02, d * 0.4 * cos(tilt)), 0.04, 0.04, 0.005)
	k.pop_tint()
	k.push(Transform3D(Basis(Vector3.RIGHT, -tilt), Vector3(0, top, 0)))
	k.push_tint(Color(0.55, 0.56, 0.55))
	k.box("steel", Vector3(0, -0.02, 0), Vector3(w + 0.04, 0.04, d + 0.04), 0.008)
	k.pop_tint()
	var nx := maxi(2, int(w / 0.3))
	var nz := maxi(2, int(d / 0.3))
	var cw := (w - 0.04) / nx
	var cd := (d - 0.04) / nz
	for i in nx:
		for j in nz:
			var idx := i * nz + j
			var col := Color(0.07, 0.1, 0.2) if idx != broken else Color(0.3, 0.32, 0.35)
			k.push_tint(col.lerp(Color(0.25, 0.22, 0.18), 0.25 if (i + j) % 3 == 0 else 0.1))  # dust
			k.box("plastic", Vector3(-w * 0.5 + 0.02 + (i + 0.5) * cw, 0.006, -d * 0.5 + 0.02 + (j + 0.5) * cd), Vector3(cw - 0.012, 0.012, cd - 0.012), 0.0)
			k.pop_tint()
	k.pop()
	k.pop()


## Water / fuel tank on four legs with bands, a ladder and an outlet pipe; base centre c.
static func tank(k: MeshKit, rng: RandomNumberGenerator, c: Vector3, r: float, h: float, col := Color(0.5, 0.5, 0.46)) -> void:
	var leg := 0.45
	k.push_tint(Parts.DARK_STEEL)
	for i in 4:
		var a := i * PI / 2 + PI / 4
		var p := c + Vector3(cos(a), 0, sin(a)) * r * 0.75
		k.beam("steel", p, p + Vector3(0, leg + 0.05, 0), 0.06, 0.06, 0.006)
	k.box("steel", c + Vector3(0, leg, 0), Vector3(r * 1.6, 0.05, r * 1.6), 0.006)
	k.pop_tint()
	k.push_tint(col)
	k.push(Transform3D(Basis.IDENTITY, c + Vector3(0, leg + 0.03, 0)))
	k.lathe("paint", [Vector2(r * 0.9, 0.0), Vector2(r, 0.06), Vector2(r, h), Vector2(r * 0.85, h + r * 0.25), Vector2(r * 0.3, h + r * 0.4), Vector2(0.0, h + r * 0.42)], 16, true)
	k.pop()
	k.pop_tint()
	k.push_tint(col.darkened(0.25))
	for t in [0.25, 0.75]:
		k.cyl("steel", c + Vector3(0, leg + 0.03 + h * t - 0.03, 0), r + 0.012, r + 0.012, 0.06, 16)
	k.pop_tint()
	# ladder up the side (+X)
	k.push_tint(Parts.STEEL.darkened(0.2))
	var lx := c.x + r + 0.08
	for sz in [-0.15, 0.15]:
		k.rod("steel", Vector3(lx, c.y + leg, c.z + sz), Vector3(lx, c.y + leg + h + 0.1, c.z + sz), 0.012, 5)
	var rungs := int(h / 0.28)
	for i in rungs:
		var y := c.y + leg + 0.15 + i * 0.28
		k.rod("steel", Vector3(lx, y, c.z - 0.15), Vector3(lx, y, c.z + 0.15), 0.01, 4)
	k.pop_tint()
	# outlet pipe down to the roof
	Parts.pipe(k, [c + Vector3(-r * 0.5, leg + 0.03, r * 0.5), c + Vector3(-r * 0.5, 0.12, r * 0.5), c + Vector3(-r * 1.4, 0.12, r * 0.5)], 0.035, Color(0.4, 0.38, 0.34), "steel", false)
	# rust bleeding from the bands (thin vertical strips on the shell)
	k.push_tint(RUST)
	for i in 5:
		var a := rng.randf() * TAU
		var y0 := c.y + leg + 0.03 + h * rng.randf_range(0.3, 0.8)
		var p := c + Vector3(cos(a) * (r + 0.004), 0, sin(a) * (r + 0.004))
		var t := Vector3(-sin(a), 0, cos(a)) * 0.025
		k.quad("matte", Vector3(p.x, y0 - rng.randf_range(0.3, 0.7), p.z) - t * 0.3, Vector3(p.x, y0 - 0.5, p.z) + t * 0.3, Vector3(p.x, y0, p.z) + t, Vector3(p.x, y0, p.z) - t, -1.0, false)
	k.pop_tint()


## Vent stack: pipe through the roof with a collar and a rain cap; base centre c.
static func vent_stack(k: MeshKit, c: Vector3, r: float, h: float) -> void:
	k.push_tint(Color(0.4, 0.4, 0.38))
	k.cyl("steel", c, r * 1.8, r * 1.4, 0.08, 10)
	k.cyl("steel", c, r, r, h, 10)
	k.pop_tint()
	k.push_tint(Color(0.33, 0.32, 0.3))
	k.cyl("steel", c + Vector3(0, h + 0.06, 0), r * 2.0, r * 0.3, r * 1.2, 10)
	for i in 3:
		var a := i * TAU / 3
		k.rod("steel", c + Vector3(cos(a) * r * 0.8, h - 0.02, sin(a) * r * 0.8), c + Vector3(cos(a) * r * 1.2, h + 0.08, sin(a) * r * 1.2), 0.006, 4)
	k.pop_tint()
	k.push_tint(SOOT)
	k.disc("matte", c + Vector3(0, h + 0.059, 0), r * 1.9, 10, false)
	k.pop_tint()


## Railing along a polyline (model space, on the floor line), posts every ~1.2 m, top + mid rail, toe board.
static func railing(k: MeshKit, pts: Array, h := 1.0, col := Color(0.62, 0.56, 0.2)) -> void:
	k.push_tint(col)
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var n := maxi(1, int(ceil(a.distance_to(b) / 1.2)))
		for j in n + 1:
			if j == 0 and i > 0:
				continue
			var p := a.lerp(b, float(j) / n)
			k.rod("steel", p, p + Vector3(0, h, 0), 0.022, 6)
		k.rod("steel", a + Vector3(0, h, 0), b + Vector3(0, h, 0), 0.025, 6)
		k.rod("steel", a + Vector3(0, h * 0.5, 0), b + Vector3(0, h * 0.5, 0), 0.016, 6)
	k.pop_tint()


## Cable tray (model space) from a to b at its own height: a ladder tray with a few cables in it.
static func cable_tray(k: MeshKit, rng: RandomNumberGenerator, a: Vector3, b: Vector3, w := 0.25) -> void:
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP).normalized() * w * 0.5
	k.push_tint(Color(0.45, 0.46, 0.44))
	k.beam("steel", a + side, b + side, 0.012, 0.06, 0.0)
	k.beam("steel", a - side, b - side, 0.012, 0.06, 0.0)
	var n := int(a.distance_to(b) / 0.3)
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n) + Vector3(0, -0.025, 0)
		k.beam("steel", p - side, p + side, 0.02, 0.01, 0.0)
	k.pop_tint()
	for i in 3:
		var off := side * lerpf(-0.7, 0.7, i / 2.0) + Vector3(0, -0.005, 0)
		cable(k, a + off, b + off, 0.0, rng.randf_range(0.012, 0.02), [Color(0.07, 0.07, 0.075), Color(0.3, 0.12, 0.08), Color(0.15, 0.2, 0.3)][i])


# ------------------------------------------------------------------------------------------- interior props (model space, floor at y)

static func crate(k: MeshKit, rng: RandomNumberGenerator, c: Vector3, s: Vector3, yaw := 0.0) -> void:
	k.push(Transform3D(Basis(Vector3.UP, yaw), c))
	var col: Color = [Color(0.35, 0.38, 0.3), Color(0.45, 0.36, 0.24), Color(0.3, 0.32, 0.36), Color(0.52, 0.45, 0.2)][rng.randi() % 4]
	k.push_tint(col)
	k.box("paint", Vector3(0, s.y * 0.5, 0), s, 0.02)
	k.pop_tint()
	k.push_tint(col.darkened(0.3))
	for y in [0.12, s.y - 0.12]:
		k.box("paint", Vector3(0, y, 0), Vector3(s.x + 0.02, 0.05, s.z + 0.02), 0.008)
	k.pop_tint()
	stencil_digits_3d(k, Vector3(-s.x * 0.25, s.y * 0.35, -s.z * 0.5 - 0.011), s.y * 0.25, str(rng.randi_range(10, 99)))
	k.pop()


## Stencil digits on a -Z-facing face at p (helper for props).
static func stencil_digits_3d(k: MeshKit, p: Vector3, s: float, digits: String) -> void:
	k.push(Transform3D(Basis(Vector3.UP, PI), p))
	stencil_digits(k, digits, -s * 0.8, 0.0, s, 0.0, Color(0.78, 0.75, 0.66))
	k.pop()


## Metal shelf unit against a wall (back along +Z of its frame), with boxes and canisters.
static func shelf(k: MeshKit, rng: RandomNumberGenerator, c: Vector3, w: float, h: float, d: float, yaw := 0.0) -> void:
	k.push(Transform3D(Basis(Vector3.UP, yaw), c))
	k.push_tint(Color(0.4, 0.42, 0.42))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.box("steel", Vector3(sx * (w * 0.5 - 0.02), h * 0.5, sz * (d * 0.5 - 0.02)), Vector3(0.035, h, 0.035), 0.004)
	var levels := 4
	for i in levels:
		var y := 0.1 + i * (h - 0.15) / (levels - 1)
		k.box("steel", Vector3(0, y, 0), Vector3(w, 0.025, d), 0.004)
		# stuff on the shelf
		var x := -w * 0.5 + 0.06
		while x < w * 0.5 - 0.15 and i < levels - 1:
			var bw := rng.randf_range(0.12, 0.3)
			if rng.randf() < 0.75:
				var bh := rng.randf_range(0.1, (h - 0.15) / (levels - 1) - 0.06)
				k.push_tint([Color(0.5, 0.42, 0.3), Color(0.3, 0.34, 0.38), Color(0.6, 0.58, 0.52), Color(0.35, 0.4, 0.3), Color(0.55, 0.2, 0.15)][rng.randi() % 5])
				if rng.randf() < 0.3:
					k.cyl("plastic", Vector3(x + bw * 0.5, y + 0.012, 0), bw * 0.35, bw * 0.35, bh, 8)
				else:
					k.box("cloth" if rng.randf() < 0.5 else "plastic", Vector3(x + bw * 0.5, y + 0.012 + bh * 0.5, rng.randf_range(-0.03, 0.03)), Vector3(bw - 0.02, bh, d * 0.75), 0.01)
				k.pop_tint()
			x += bw
	k.pop_tint()
	k.pop()


## Ceiling light fixture (model space): housing + lens; state as `lamp`.
static func ceiling_light(k: MeshKit, c: Vector3, l: float, state := 0, light := Color(0.95, 0.97, 1.0)) -> void:
	k.push_tint(Color(0.36, 0.37, 0.37))
	k.box("paint", c + Vector3(0, -0.04, 0), Vector3(l + 0.08, 0.08, 0.2), 0.01)
	k.pop_tint()
	if state == 2:
		k.push_tint(Color(0.15, 0.15, 0.14))
		k.box("plastic", c + Vector3(0, -0.085, 0), Vector3(l, 0.01, 0.14), 0.0)
		k.pop_tint()
	else:
		k.push_tint(light)
		k.box("glow_soft" if state == 0 else "glow_flicker", c + Vector3(0, -0.085, 0), Vector3(l, 0.01, 0.14), 0.0)
		k.pop_tint()


## Row of lockers against a wall (doors face -Z of the frame), one hanging open.
static func lockers(k: MeshKit, rng: RandomNumberGenerator, c: Vector3, n: int, yaw := 0.0) -> void:
	k.push(Transform3D(Basis(Vector3.UP, yaw), c))
	var w := 0.42
	for i in n:
		var x := (i - (n - 1) * 0.5) * w
		var col := Color(0.32, 0.38, 0.36).lerp(Color(0.45, 0.4, 0.3), rng.randf() * 0.4)
		k.push_tint(col)
		k.box("paint", Vector3(x, 0.95, 0), Vector3(w - 0.01, 1.9, 0.48), 0.012)
		k.pop_tint()
		k.push_tint(col.darkened(0.35))
		for j in 4:
			k.box("paint", Vector3(x, 1.65 + j * 0.05 - 0.07, -0.243), Vector3(w * 0.6, 0.015, 0.006), 0.0)
		k.pop_tint()
		k.push_tint(Parts.STEEL)
		k.box("steel", Vector3(x + w * 0.32, 1.0, -0.252), Vector3(0.02, 0.12, 0.02), 0.004)
		k.pop_tint()
		k.push_tint(Color(0.85, 0.82, 0.7))
		k.box("plastic", Vector3(x, 1.5, -0.2425), Vector3(0.1, 0.05, 0.005), 0.0)
		k.pop_tint()
	k.pop()


## Rug / floor mat (thin box) at floor height y.
static func rug(k: MeshKit, c: Vector3, w: float, d: float, col: Color, yaw := 0.0) -> void:
	k.push(Transform3D(Basis(Vector3.UP, yaw), c))
	k.push_tint(col)
	k.box("cloth", Vector3(0, 0.006, 0), Vector3(w, 0.012, d), 0.004)
	k.pop_tint()
	k.push_tint(col.darkened(0.4))
	k.box("cloth", Vector3(0, 0.0125, 0), Vector3(w - 0.16, 0.001, d - 0.16), 0.0)
	k.pop_tint()
	k.pop()
