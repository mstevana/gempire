extends RefCounted
## AGE art group 4: build helpers (saving into AGE's own art folder, colours from AGE's VGA palettes, fine /
## ground meshes, small gritty parts). Shared GE kits are used as they are (MeshKit, PropKit, ArchKit's decal
## helpers, Parts, materials); nothing here writes into GE's res://art/.
##
## Scene contract (games/age/art/<model>.tscn, script age_g4_art.gd on the root):
##   <NAME> (MeshInstance3D, layers 0, mesh = the original AGE blockout = collision / classic look)
##           or Node3D (sprite models: no geometry; the classic look's SpriteBillboard is added at runtime)
##     Detail (MeshInstance3D, the remake art, LODs, fades out)
##       Fine (MeshInstance3D, small parts, short range, no shadow)       optional
##       Rig / parts (Beings: animated parts; morph rigs: moving parts)    optional
##     ...extras (lights: meta remake_only, hidden in the classic look)

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Mats := preload("res://scripts/art/materials.gd")
const PropKit := preload("res://scripts/art/prop_kit.gd")
const ArchKit := preload("res://scripts/art/arch_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")
const ROOT_SCRIPT := "res://scripts/art/age/age_g4_art.gd"
## Sprite models use group 1's SpriteBillboard root (shared): see _save_sprite.
const BEING_SCRIPT := "res://scripts/art/age/age_g1_being.gd"
const PROP_SCRIPT := "res://scripts/art/age/age_g4_sprite_prop.gd"

const ART_DIR := "res://games/age/art/"
const MESH_DIR := "res://games/age/art/meshes/"

## Weathered material map (as ArchKit.GRIT_MAP, props pass keys kept).
const GRIT := {"paint": "grime_paint", "paint_panel": "grime_panel", "steel": "grime_steel",
	"concrete": "grime_concrete", "stucco": "grime_stucco"}

const SOOT := Color(0.05, 0.045, 0.04)
const OIL := Color(0.09, 0.07, 0.05)
const RUST := Color(0.36, 0.18, 0.08)
const DIRT := Color(0.3, 0.26, 0.2)
const DUST := Color(0.55, 0.5, 0.42)
const GUNMETAL := Color(0.27, 0.28, 0.29)
const STEEL := Color(0.5, 0.51, 0.52)

static var _pal := {}


## The level's day palette colour i (sRGB) - the base tint the remake art takes from the original.
static func pal(i: int, level := "M1_00") -> Color:
	if not _pal.has(level):
		_pal[level] = AgePalette.for_level(level)
	return (_pal[level] as AgePalette).color(i)


## pal() muted towards a dusty grey (gritty look), amount 0..1.
static func mpal(i: int, level := "M1_00", amount := 0.35) -> Color:
	return PropKit.mute(pal(i, level), amount)


## A weathered kit: GE's gritty material map and colour grade.
static func kit(grade := 0.25) -> MeshKit:
	var k := MeshKit.new()
	k.key_map = GRIT.duplicate()
	k.grade = grade
	return k


static func save_mesh(mesh: Mesh, file: String) -> Mesh:
	DirAccess.make_dir_recursive_absolute(MESH_DIR)
	var err := ResourceSaver.save(mesh, MESH_DIR + file, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("age_g4_kit: cannot save %s" % file)
	mesh.take_over_path(MESH_DIR + file)
	return mesh


## A child mesh node from a kit (saved as games/age/art/meshes/<file>).
static func mesh_node(k: MeshKit, file: String, node_name: String, vis_end := 0.0, shadow := true, lods := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = save_mesh(k.commit(Mats.all(), lods), file)
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = 4.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The fine-detail child (small parts), short range, no shadow.
static func fine(f: MeshKit, model: String, vis_end := 60.0) -> MeshInstance3D:
	if f.triangle_count() == 0:
		return null
	return mesh_node(f, "%s_fine.res" % model.to_lower(), "Fine", vis_end, false, true)


static func light(pos: Vector3, col: Color, energy := 0.5, rng_ := 2.0, fade := 40.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = "Light"
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng_
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = fade
	l.distance_fade_length = 10.0
	l.set_meta("remake_only", true)
	return l


## Saves games/age/art/<model>.tscn. opts: visibility_end, no_shadow, lods (true), detail_extras (children of
## Detail), extras (children of the root; lights get meta remake_only), metas (root metas), sprite (bool).
static func save_model(model: String, k: MeshKit, opts := {}) -> void:
	var lower := model.to_lower()
	DirAccess.make_dir_recursive_absolute(MESH_DIR)
	var m := Model3D.load_model(model.to_upper() + ".3D")
	var sprite: bool = m != null and m.is_sprite()
	if sprite:
		_save_sprite(model, k, opts)
		return
	var root: Node3D
	if sprite:
		root = Node3D.new()
		root.set_meta("sprite", true)
	else:
		var mi := MeshInstance3D.new()
		var hull: Mesh = m.build_mesh() if m else ArrayMesh.new()
		mi.mesh = save_mesh(hull, lower + "_hull.res")
		mi.layers = 0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root = mi
	root.name = model.to_upper()
	root.set_meta("art_replacement", true)
	root.set_meta("model", model.to_upper())
	root.set_meta("morph_mode", opts.get("morph_mode", "static"))
	root.set_meta("art_group", "age_g4")
	for key in opts.get("metas", {}):
		root.set_meta(key, opts.metas[key])
	var detail := MeshInstance3D.new()
	detail.name = "Detail"
	var mesh := k.commit(Mats.all(), opts.get("lods", true))
	detail.mesh = save_mesh(mesh, lower + ".res")
	if opts.has("visibility_end"):
		detail.visibility_range_end = opts.visibility_end
		detail.visibility_range_end_margin = 6.0
		detail.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if opts.get("no_shadow", false):
		detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(detail)
	detail.owner = root
	for extra in opts.get("detail_extras", []):
		if extra == null:
			continue
		detail.add_child(extra)
		_own(extra, root)
	for extra in opts.get("extras", []):
		root.add_child(extra)
		_own(extra, root)
	root.set_script(load(ROOT_SCRIPT))
	var ps := PackedScene.new()
	if ps.pack(root) != OK:
		push_error("age_g4_kit: pack failed for %s" % model)
	if ResourceSaver.save(ps, ART_DIR + lower + ".tscn") != OK:
		push_error("age_g4_kit: save failed for %s" % model)
	var tris := _tris(mesh)
	for extra in opts.get("detail_extras", []):
		if extra != null:
			tris += _sub_tris(extra)
	var bb := m.aabb() if m and not sprite else AABB()
	print("  %-9s tris=%-6d surfaces=%-2d art=%s orig=%s" % [model, tris, mesh.get_surface_count(), _fmt(mesh.get_aabb()), _fmt(bb)])
	root.free()


## A sprite model (no geometry): the root is a SpriteBillboard (scripts/art/age/age_g1_being.gd, shared with the
## other AGE art groups: F2 shows the original frames, the remake look the 3D parts, animated from the gameplay:
## idle / move / wind-up / hit / death). opts: idle_style (0 standing, 1 floating, 2 rooted), visibility_end,
## parts = [{name, kit, pivot (model space; the kit draws in model space), parent ("" = Detail), role?, no_shadow?}]
## (part names / roles: Body, Head, Jaw, ArmL, ArmR, LegL, LegR, Stalk*, Tent*, Spin, Charge, Glow, Hover),
## detail_extras (e.g. the Fine mesh). The main kit becomes the static part "Base".
static func _save_sprite(model: String, k: MeshKit, opts: Dictionary) -> void:
	var lower := model.to_lower()
	var root: Node3D = load(String(opts.get("root_script", BEING_SCRIPT))).new()
	root.name = model.to_upper()
	root.set_meta("art_replacement", true)
	root.set_meta("art_group", "age_g4")
	root.set("idle_style", int(opts.get("idle_style", 0)))
	var detail := Node3D.new()
	detail.name = "Detail"
	root.add_child(detail)
	detail.owner = root
	var vis_end: float = opts.get("visibility_end", 160.0)
	var all_parts: Array = opts.get("parts", []).duplicate()
	if k.triangle_count() > 0:
		all_parts.push_front({"name": "Base", "kit": k, "pivot": Vector3.ZERO, "parent": ""})
	var nodes := {"": detail}
	var pivots := {"": Vector3.ZERO}
	var tris := 0
	for p: Dictionary in all_parts:
		var pk: MeshKit = p.kit
		tris += pk.triangle_count()
		var mi := mesh_node(pk, "%s_%s.res" % [lower, String(p.name).to_lower()], String(p.name), vis_end, not p.get("no_shadow", false), true)
		if p.has("role"):
			mi.set_meta("role", p.role)
		var parent_name: String = p.get("parent", "")
		var parent: Node3D = nodes.get(parent_name, detail)
		mi.position = (p.pivot as Vector3) - (pivots.get(parent_name, Vector3.ZERO) as Vector3)
		parent.add_child(mi)
		mi.owner = root
		nodes[String(p.name)] = mi
		pivots[String(p.name)] = p.pivot
	for extra in opts.get("detail_extras", []):
		if extra == null:
			continue
		detail.add_child(extra)
		_own(extra, root)
		tris += _sub_tris(extra)
	root.set("art_model", model.to_upper())
	var frame := root.get_node_or_null("Frame")
	if frame:
		frame.owner = null
	var ps := PackedScene.new()
	if ps.pack(root) != OK:
		push_error("age_g4_kit: pack failed for %s" % model)
	if ResourceSaver.save(ps, ART_DIR + lower + ".tscn") != OK:
		push_error("age_g4_kit: save failed for %s" % model)
	print("  %-9s tris=%-6d parts=%d (sprite model, SpriteBillboard root)" % [model, tris, all_parts.size()])
	root.free()


## A kit for one moving part: draw in model space, the part node sits at `pivot`.
static func part_kit(pivot: Vector3, grade := 0.25) -> MeshKit:
	var p := kit(grade)
	p.push(Transform3D(Basis.IDENTITY, -pivot))
	return p


static func _own(n: Node, o: Node) -> void:
	n.owner = o
	for c in n.get_children():
		_own(c, o)


static func _sub_tris(n: Node) -> int:
	var t := 0
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		t += _tris((n as MeshInstance3D).mesh)
	for c in n.get_children():
		t += _sub_tris(c)
	return t


static func _tris(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var idx = arr[Mesh.ARRAY_INDEX]
		n += (idx as PackedInt32Array).size() / 3 if idx != null and (idx as PackedInt32Array).size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


static func _fmt(b: AABB) -> String:
	return "(%.2f,%.2f,%.2f)-(%.2f,%.2f,%.2f)" % [b.position.x, b.position.y, b.position.z, b.end.x, b.end.y, b.end.z]


# ------------------------------------------------------------------ geometry helpers

## Model vertex i of the original (metres, Godot axes).
static func ov(model: String, i: int) -> Vector3:
	var m := Model3D.load_model(model.to_upper() + ".3D")
	return m.vertices[i] * Model3D.unit_scale


## Slab (thickness t) on the convex polygon pts (CCW from the outside, normal = outward), extruded inwards.
static func slab(k: MeshKit, key: String, pts: Array, t: float, e := -1.0) -> void:
	var n: Vector3 = ((pts[1] as Vector3) - pts[0]).cross((pts[2] as Vector3) - pts[0]).normalized()
	var back := []
	for p in pts:
		back.append(p - n * t)
	k.poly(key, pts, e)
	var rb := back.duplicate()
	rb.reverse()
	k.poly(key, rb, e)
	for i in pts.size():
		var j := (i + 1) % pts.size()
		k.quad(key, back[i], back[j], pts[j], pts[i], 1.0, false)


## Frame on a planar face: origin c, X along a->b, +Z = outward normal n, +Y up the face (towards up_pt).
static func face(c: Vector3, a: Vector3, b: Vector3, n: Vector3, up_pt: Vector3) -> Transform3D:
	return PropKit.face_xf(c, a, b, n, up_pt)


## Dirt / soot / rust stains and scratches on a face frame of size w x h centred at the origin (plane frame).
static func weather(k: MeshKit, rng: RandomNumberGenerator, w: float, h: float, base: Color, z := 0.003, amount := 1.0) -> void:
	var P := PropKit
	# dirt rising from the bottom edge
	var n := int(3 * amount) + 1
	for i in n:
		P.blotch(k, "grimy", rng.randf_range(-w * 0.45, w * 0.45), -h * 0.5 + rng.randf_range(0.02, 0.12) * h, rng.randf_range(0.08, 0.2) * maxf(w, 0.4), rng, base.lerp(DIRT, 0.55).darkened(0.1), z, 0.5)
	# runs from the top edge
	for i in int(2 * amount) + 1:
		P.streak(k, rng.randf_range(-w * 0.45, w * 0.45), h * 0.5 - 0.01, rng.randf_range(0.03, 0.08), rng.randf_range(0.2, 0.55) * h, base.lerp(RUST if rng.randf() < 0.5 else SOOT, 0.6), z + 0.0005)
	P.scratches(k, rng, 0.0, 0.0, w * 0.8, h * 0.8, int(4 * amount) + 1, z + 0.001)


## Rivet / bolt grid along a line (plane frame).
static func rivets(k: MeshKit, a: Vector3, b: Vector3, n: int, s := 0.014) -> void:
	PropKit.bolt_row(k, a, b, n, s)


## A dusty ground skirt (irregular flat ring of dirt) around a footprint (centre c, radii rx, rz).
static func skirt(k: MeshKit, rng: RandomNumberGenerator, c: Vector3, rx: float, rz: float, col := DUST, width := 0.35) -> void:
	k.push_tint(col)
	var n := 16
	var inner := []
	var outer := []
	for i in n:
		var a := TAU * i / n
		var d := Vector3(cos(a) * rx, 0, sin(a) * rz)
		var dn := d.normalized()
		inner.append(c + d * 0.92 + Vector3(0, 0.006, 0))
		outer.append(c + d + dn * width * rng.randf_range(0.5, 1.3) + Vector3(0, 0.004, 0))
	for i in n:
		var j := (i + 1) % n
		k.tri("rock", inner[i], outer[j], outer[i], 0.0)
		k.tri("rock", inner[i], inner[j], outer[j], 0.0)
	k.pop_tint()


## A rock (noise-deformed ellipsoid) at c with radii r.
static func rock(k: MeshKit, rng: RandomNumberGenerator, key: String, c: Vector3, r: Vector3, rings := 5, segs := 7) -> void:
	var pts := []
	for i in rings + 1:
		var row := []
		var th := -PI / 2 + PI * i / rings
		for j in segs:
			var ph := TAU * j / segs
			var d := Vector3(cos(th) * cos(ph), sin(th), cos(th) * sin(ph))
			var f := rng.randf_range(0.78, 1.12) if i > 0 and i < rings else 1.0
			row.append(c + d * r * f)
		pts.append(row)
	for i in rings:
		for j in segs:
			var jj := (j + 1) % segs
			k.tri_out(key, pts[i][j], pts[i + 1][j], pts[i + 1][jj], c)
			k.tri_out(key, pts[i][j], pts[i + 1][jj], pts[i][jj], c)


## Sagging cable (rubber) between two points.
static func cable(k: MeshKit, a: Vector3, b: Vector3, r := 0.012, sag := 0.1, col := Color(0.07, 0.07, 0.07)) -> void:
	PropKit.cable(k, a, b, r, sag, col)


## Glowing lamp: dark housing + glow lens, facing `n` (outward normal) at p.
static func lamp(k: MeshKit, p: Vector3, n: Vector3, col: Color, s := 0.06, key := "glow") -> void:
	var xd := Vector3.RIGHT if absf(n.normalized().dot(Vector3.RIGHT)) < 0.9 else Vector3.UP
	k.push(PropKit.plane_xf(p, xd, n) * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	k.push_tint(GUNMETAL.darkened(0.2))
	k.cyl("grimy", Vector3.ZERO, s * 1.05, s * 0.95, s * 0.45, 10)
	k.pop_tint()
	k.push_tint(col)
	k.sphere(key, Vector3(0, s * 0.45, 0), Vector3(s * 0.8, s * 0.3, s * 0.8), 3, 10)
	k.pop_tint()
	k.pop()
