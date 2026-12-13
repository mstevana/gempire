class_name Model3D
extends RefCounted
## Loader for original Galactic Empire .3D models (see reveng ge/README.md).
##
## Layout (little-endian int16):
##   hdr[10]: -1, 3, nVerts, nFaces, nGroups, ...
##   nVerts * (x, y, z)          Y points down
##   nFaces * 12 bytes: u16 n (2 = line), u8 idx[4], u8 scratch[4], u8 flag, u8 colour
##   groups: u16 first, u16 last, u16 refVertex..., -1   (painter's sort buckets, unused here)
##
## AGE models (Advanced Galactic Empire, header word 1 = version 5; reveng age/docs/format_3d.md §1) take
## separate branches (`version >= 5`); a GE (version 3) model is parsed and built exactly as before:
##   * colour byte = a VGA palette index (0..15 flat, the level's CLT) or, >= 16, a vertical GRADIENT on the
##     ramp colour & 0xF0 whose mode is the face flag's high nibble (0x00 row/2, 0xC0 row/4, 0x40 reversed,
##     other = ping-pong); flag & 3 = sidedness;
##   * groups are 8 bytes {first face, last face, ref vertex, distance cut-off (-1 none)};
##   * header w6 / w8 = LOD: beyond view depth w6 only group w8 is drawn, nearer it is skipped;
##   * SPRITE models: word 2 = -1, 58 bytes (8 distance slots {max depth, frame of the world sprite sheet},
##     radius, draw limit, sheet name); drawn as billboards (SpriteBillboard), no polygons.
## The v5 mesh carries the colour INDEX in UV (x = index, y = gradient position 0 top .. 1 bottom) and the
## gradient mode in UV2.x, so the AGE materials (AgePalette) look the colour up in the level's live palette
## (day / night, PALETTE op); COLOR holds the colour of `vga_palette` (set by the AGE host) for plain use.

## The current game's model folder (GameDefinition.data_dir + "models/"); GE: res://data/models/.
static func model_dir() -> String:
	return Game.data("models/")


## Drops the parsed models (the current game changed).
static func clear_cache() -> void:
	_cache.clear()
	_gradient_meshes.clear()


## AGE art scenes keep the original model as their root mesh (the F2 look, the collision hull), baked with
## build_mesh(); a baked hull without the per-face corners (CUSTOM0..2, added 2026-10-04 for the classic look's
## per-row gradient banding) gets the current build instead (one mesh per model), so every v5 mesh drawn with
## the palette materials has the same vertex format (one pipeline per material for AgeArtWarmup).
static var _gradient_meshes := {}


static func _gradient_hull(n: Node, model_name: String) -> void:
	var mi := n as MeshInstance3D
	if mi == null or not mi.has_meta("art_replacement") or mi.mesh == null or mi.mesh.get_surface_count() == 0:
		return
	if (mi.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0) != 0:
		return
	var m := load_model(model_name)
	if m == null or m.version < 5 or m.is_sprite():
		return
	if not _gradient_meshes.has(m.name):
		_gradient_meshes[m.name] = m.build_mesh_v5()
	mi.mesh = _gradient_meshes[m.name]

## Metres per original unit: doors are 33 units (~2.06 m), walls 35 units (~2.2 m).
static var unit_scale := 1.0 / 16.0

static var _cache := {}

var name: String
var header: PackedInt32Array
var vertices: PackedVector3Array
var faces: Array[PackedInt32Array] = []
var face_colors: PackedInt32Array
## AGE (version 5) only: the format version, each face's flag byte (sidedness | gradient mode << 4), the groups
## [{first, last, ref, cutoff}] and, for a sprite model, its slots {"dist": [8], "frame": [8], "radius",
## "draw_limit", "w26", "sheet"} (empty for polygon models).
var version := 3
var face_flags: PackedInt32Array
var groups: Array = []
var sprite := {}
## The VGA palette (256 colours) v5 meshes take their COLOR from; set by the AGE host from the level's CLT.
## Empty: the EGA palette (GE's colours) is used for indices < 16.
static var vga_palette := PackedColorArray()
## The material an AGE (v5) blockout gets in `instantiate` (AgePalette's lit palette material); null = the
## shared blockout material.
static var vga_material: Material


static func load_model(model_name: String) -> Model3D:
	model_name = model_name.to_upper()
	if _cache.has(model_name):
		return _cache[model_name]
	var bytes := FileAccess.get_file_as_bytes(model_dir() + model_name)
	if bytes.is_empty():
		push_warning("Model3D: missing %s" % model_name)
		return null
	var m := Model3D.new()
	m.name = model_name
	m._parse(bytes)
	_cache[model_name] = m
	return m


func _parse(b: PackedByteArray) -> void:
	header.resize(10)
	for i in 10:
		header[i] = b.decode_s16(i * 2)
	version = header[1]
	if version >= 5:
		_parse_v5(b)
		return
	var nv := header[2]
	var nf := header[3]
	var p := 20
	for i in nv:
		# original is Y-down; (x, -y, -z) = 180° about X, keeps handedness
		vertices.append(Vector3(b.decode_s16(p), -b.decode_s16(p + 2), -b.decode_s16(p + 4)))
		p += 6
	for i in nf:
		# 12 bytes: u16 count, up to 8 vertex bytes, a flag byte, the colour. The grid builder walks all
		# `count` indices (1F65:0964..0A55: k -> k+1, then last -> first), so the 5-vertex faces (PONT00/01,
		# BLIND01/02, PLATER/PLATEF, figures; mostly "a b c c d") are quads with a repeated corner. A cap at 4
		# dropped their last corner: the raised drawbridge was half a deck (user report 2026-10-03).
		var n := b.decode_u16(p)
		var idx := PackedInt32Array()
		for k in mini(n, 8):
			idx.append(b[p + 2 + k])
		faces.append(idx)
		face_flags.append(b[p + 10])  # sidedness: 1 one-sided, 2 double-sided, 3 never drawn (2701:0D28 / 112A)
		face_colors.append(b[p + 11])
		p += 12


## AGE .3D v5 (31D2:0001): a sprite model (word 2 = -1, 31D2:00B2..022B) or a polygon model with face flags
## and 8-byte groups (format_3d.md §1).
func _parse_v5(b: PackedByteArray) -> void:
	if header[2] == -1:
		var dist := PackedInt32Array()
		var frame := PackedInt32Array()
		for k in 4:
			dist.append(b.decode_s16(6 + k * 2))
		for k in 4:
			frame.append(b.decode_s16(14 + k * 2))
		for k in 4:
			dist.append(b.decode_s16(26 + k * 2))
		for k in 4:
			frame.append(b.decode_s16(34 + k * 2))
		var sheet := ""
		for k in 14:
			var c := b[44 + k] if 44 + k < b.size() else 0
			if c == 0:
				break
			sheet += char(c)
		sprite = {"dist": dist, "frame": frame, "radius": b.decode_s16(22), "draw_limit": b.decode_s16(24),
			"w26": b.decode_s16(42), "sheet": sheet}
		return
	var nv := header[2]
	var nf := header[3]
	var ng := header[4]
	var p := 20
	for i in nv:
		vertices.append(Vector3(b.decode_s16(p), -b.decode_s16(p + 2), -b.decode_s16(p + 4)))
		p += 6
	for i in nf:
		var n := b.decode_u16(p)
		var idx := PackedInt32Array()
		# Same 12-byte face record as v3: up to 8 vertex bytes. A cap at 4 (until 2026-10-08) cut the
		# 5..8-vertex faces of CENTRIF (octagon roof), COIN, EGLISE, GARNIS, USINE, ... (audit 2026-10-08).
		for k in mini(n, 8):
			idx.append(b[p + 2 + k])
		faces.append(idx)
		face_flags.append(b[p + 10])
		face_colors.append(b[p + 11])
		p += 12
	for i in ng:
		if p + 8 > b.size():
			break
		groups.append({"first": b.decode_u16(p), "last": b.decode_u16(p + 2), "ref": b.decode_u16(p + 4),
			"cutoff": b.decode_s16(p + 6)})
		p += 8


func is_sprite() -> bool:
	return not sprite.is_empty()


## LOD switch (2B22:0AC5..0AF0, 0D5B..0D71): [switch depth w6, low-detail group w8]; [0, -1] = none.
func lod() -> Array:
	if version < 5 or header.size() < 9 or header[6] == 0:
		return [0, -1]
	return [header[6], header[8]]


## Index of the group holding face fi (-1 if none).
func group_of(fi: int) -> int:
	for gi in groups.size():
		if fi >= int(groups[gi].first) and fi <= int(groups[gi].last):
			return gi
	return -1


## Coplanar stacking (z-fighting fix). The original draws with a painter's algorithm, so a detail polygon lying
## in the same plane as an earlier face (a painting's shapes on its background, a figure's belt on its body)
## simply covers it in file order. With a depth buffer such pairs z-fight. `stack_offsets()` gives each polygon
## its layer in such a stack: 0 = no earlier coplanar face overlaps it, n = 1 + the highest layer of the earlier
## coplanar faces it overlaps (positive overlap area), as a vector: layer × the unit normal of the stack's plane,
## pointing to the viewing side. Callers move each face by offset × their own step, so later faces sit in front
## and the original draw order is kept. The viewing side is `front` when given (wall decorations: -Z), else away
## from the model's vertex centroid (decals on closed bodies), else -Z (original +z, the side TAB01's raised
## details are on). Faces' own winding is not used: the original's is inconsistent (TOM, TAB06 details are
## wound opposite to their background).
const LAYER_STEP := 0.004   # metres per stack layer in build_mesh()
const _PLANE_EPS := 0.5     # original units
const _MIN_OVERLAP := 0.5   # original units²

var _stack_cache: PackedVector3Array
var _stack_front := Vector3(INF, 0, 0)


func stack_offsets(front := Vector3.ZERO) -> PackedVector3Array:
	if _stack_front == front and _stack_cache.size() == faces.size():
		return _stack_cache
	var nf := faces.size()
	var out := PackedVector3Array()
	out.resize(nf)
	var normals := PackedVector3Array()
	normals.resize(nf)
	var dists := PackedFloat32Array()
	dists.resize(nf)
	var ok := PackedByteArray()
	ok.resize(nf)
	var layer := PackedInt32Array()
	layer.resize(nf)
	var centre := Vector3.ZERO
	for v in vertices:
		centre += v
	if not vertices.is_empty():
		centre /= vertices.size()
	for fi in nf:
		var f := faces[fi]
		if f.size() < 3:
			continue
		# Newell normal (robust for slightly non-planar quads)
		var n := Vector3.ZERO
		var c := Vector3.ZERO
		for k in f.size():
			var p := vertices[f[k]]
			var q := vertices[f[(k + 1) % f.size()]]
			n += Vector3((p.y - q.y) * (p.z + q.z), (p.z - q.z) * (p.x + q.x), (p.x - q.x) * (p.y + q.y))
			c += p
		if n.length() < 1e-6:
			continue
		n = n.normalized()
		normals[fi] = n
		dists[fi] = n.dot(c / f.size())
		ok[fi] = 1
	var any := false
	for j in nf:
		if ok[j] == 0:
			continue
		var nj := normals[j]
		var pj := PackedVector2Array()
		for i in j:
			if ok[i] == 0:
				continue
			var d := nj.dot(normals[i])
			if absf(d) < 0.999 or absf(dists[j] - signf(d) * dists[i]) > _PLANE_EPS:
				continue
			if pj.is_empty():
				pj = _project(faces[j], nj)
			var area := 0.0
			for poly in Geometry2D.intersect_polygons(pj, _project(faces[i], nj)):
				area += absf(_area(poly))
			if area > _MIN_OVERLAP:
				layer[j] = maxi(layer[j], layer[i] + 1)
				any = true
	if any:
		for fi in nf:
			if layer[fi] == 0:
				continue
			var n := normals[fi]
			var side := n.dot(front) if front != Vector3.ZERO else n.dot(vertices[faces[fi][0]] - centre)
			if absf(side) < 1e-4:
				side = -n.z if absf(n.z) > 1e-4 else 1.0
			out[fi] = n * float(layer[fi]) * (1.0 if side > 0.0 else -1.0)
	_stack_cache = out
	_stack_front = front
	return out


func _project(f: PackedInt32Array, n: Vector3) -> PackedVector2Array:
	var ax := n.abs().max_axis_index()
	var out := PackedVector2Array()
	for idx in f:
		var v := vertices[idx]
		match ax:
			0: out.append(Vector2(v.y, v.z))
			1: out.append(Vector2(v.x, v.z))
			_: out.append(Vector2(v.x, v.y))
	if _area(out) < 0.0:
		out.reverse()
	return out


static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		var q := p[(i + 1) % p.size()]
		a += p[i].x * q.y - q.x * p[i].y
	return a * 0.5


## Flat-shaded mesh with EGA vertex colours. Lines become thin boxes so they stay visible. Coplanar
## overlapping polygons are stacked LAYER_STEP apart in draw order (stack_offsets).
func build_mesh() -> ArrayMesh:
	if version >= 5:
		return build_mesh_v5()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := unit_scale
	var stack := stack_offsets()
	for fi in faces.size():
		var f := faces[fi]
		var col: Color = Palette.color(face_colors[fi])
		st.set_color(col)
		# UV2.x = the face's sidedness for the classic look (shaders/classic_model.gdshader): flag byte + 1
		# (1..4; 0 = unknown, drawn on both sides), lines 5
		st.set_uv2(Vector2(face_side_code(fi) if f.size() >= 3 else SIDE_LINE, 0.0))
		if f.size() >= 3:
			var off := stack[fi] * LAYER_STEP
			var a := vertices[f[0]] * s + off
			for k in range(1, f.size() - 1):
				var b := vertices[f[k]] * s + off
				var c := vertices[f[k + 1]] * s + off
				var n := (b - a).cross(c - a).normalized()
				if n == Vector3.ZERO:
					continue
				st.set_normal(n)
				st.add_vertex(a)
				st.add_vertex(b)
				st.add_vertex(c)
		elif f.size() == 2:
			_add_line(st, vertices[f[0]] * s, vertices[f[1]] * s, 0.02)
	return st.commit()


const SIDE_LINE := 5  # UV2.x of a line's boxes (always the face's own colour)


## The classic look's sidedness code of face `fi` (UV2.x of the v3 mesh): the face flag byte + 1. The renderer
## draws a face in pass 1 (2701:0D28) when its facing test (2F39:056F) is negative and the flag is 0 or 2, with
## colour + 0x80 (the half-bright entries, 2701:10C5..10E1), and in pass 2 (2701:112A) when the test is >= 0 and
## the flag is 1 or 2, with its own colour; flag 3 is never drawn. GE models use 1 (one-sided) and 2 (double).
func face_side_code(fi: int) -> int:
	return (face_flags[fi] & 3) + 1 if fi < face_flags.size() else 3


## AGE's classic-look sidedness (the v5 mesh's COLOR.a; age_palette_flat.gdshader). The face loop 2B22:0D4A..15E8
## draws each group in two passes. Pass 1 (2B22:0E22..0EAE) tests the FULL flag byte: 0 or 2 -> the facing test
## 3316:0598 (= GE's 2F39:056F): negative -> drawn now, >= 0 -> left for pass 2; 1 or 3 -> left for pass 2; any
## other byte (the gradient flags 16..19, 33) -> drawn now, untested. Pass 2 (2B22:121A..12B8) takes flag & 3:
## 1 or 2 and not drawn in pass 1 -> drawn when the test is >= 0; 0 or 3 -> never. So flag 0 = one side (the
## test's negative side = Godot's FRONT_FACING with these meshes, as GE's classic look, DOSBox-checked), 1 = the
## other side only, 2 = both, 3 = never, 16..19 / 33 = both; both passes pass the same colour word (flag << 8 |
## colour, 2B22:1197 / 15A2): no half-bright back faces (GE's pass 1 adds 0x80, AGE's does not). Lines and points
## are drawn in both passes. Codes: 0 both, 1 FRONT_FACING only, 2 back only, 3 never; COLOR.a = 1 - code / 4
## (1 = both, the default of meshes without the code).
enum AgeSide { BOTH, FRONT, BACK, NEVER }


static func age_side_code(flag: int) -> int:
	match flag:
		0: return AgeSide.FRONT
		1: return AgeSide.BACK
		3: return AgeSide.NEVER
	return AgeSide.BOTH


static func age_side_alpha(flag: int) -> float:
	return 1.0 - age_side_code(flag) * 0.25


## Gradient modes (UV2.x of the v5 mesh), the fill 350F:04DF by the face flag's high nibble: 0 flat (colour < 16),
## 1 DOWN = 0x00 (row / 2: two rows a step, top bright -> dark, then the darkest), 2 REVERSED = 0x40 (15 down to
## 0, two rows a step, then the brightest), 3 PINGPONG = any other nibble (0, 1 .. 15, 14 .. 1, 0, ... one row a
## step, period 30), 4 DOWN4 = 0xC0 (row / 4). The classic shader counts the rows on screen from the face's first
## drawn row (age_palette_flat.gdshader); the remake look spreads the ramp over the face's height.
enum Grad { FLAT, DOWN, REVERSED, PINGPONG, DOWN4 }


static func gradient_mode(colour: int, flag: int) -> int:
	if colour < 16:
		return Grad.FLAT
	match flag & 0xF0:
		0x00: return Grad.DOWN
		0xC0: return Grad.DOWN4
		0x40: return Grad.REVERSED
	return Grad.PINGPONG


## The colour of index i in the VGA palette (vga_palette), else the EGA colour (indices & 15).
static func vga_color(i: int) -> Color:
	return vga_palette[i] if i >= 0 and i < vga_palette.size() else Palette.color(i)


## AGE (v5) mesh. `which`: "near" (every face except the LOD low-detail group: the full-detail model, also the
## collision source), "low" (only the low-detail group w8), "all". Lines become thin boxes as in GE.
## The original fills a gradient face per screen row (row/2 etc. from the polygon's first drawn row, 350F:04DF):
## every vertex of a face carries the face's (up to 4) corners in CUSTOM0..2 (corner k's x, y, z in CUSTOMk.xyz,
## the 4th corner in the .w of all three), so the classic shader can find the face's top row on screen and band
## per original screen row; UV.y (0 top .. 1 bottom of the face) keeps the remake look's height-relative ramp.
## UV2 = (gradient mode, colour & 15): the classic shader's far-object fill (350F:0CB4) draws colour & 15 flat;
## lines carry UV2.y = -1 (never interlaced). `line_w`: a line's half-width in world units (its two crossed quads;
## the dashboard views pass about half a pixel at their depth: the original draws lines one pixel wide).
func build_mesh_v5(which := "near", line_w := 0.02) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ch in 3:
		st.set_custom_format(ch, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var s := unit_scale
	var low := int(lod()[1])
	var stack := stack_offsets()
	var any := false
	for fi in faces.size():
		var gi := group_of(fi)
		if which == "near" and low >= 0 and gi == low:
			continue
		if which == "low" and (low < 0 or gi != low):
			continue
		var f := faces[fi]
		var c := face_colors[fi]
		var mode := gradient_mode(c, face_flags[fi] if fi < face_flags.size() else 0)
		var base := c if mode == Grad.FLAT else (c & 0xF0)
		var top := -INF
		var bottom := INF
		for k in f:
			if k < vertices.size():
				top = maxf(top, vertices[k].y)
				bottom = minf(bottom, vertices[k].y)
		var h := maxf(top - bottom, 0.001)
		var col := vga_color(base)
		col.a = age_side_alpha(face_flags[fi] if fi < face_flags.size() else 2)
		if f.size() >= 3:
			var off := stack[fi] * LAYER_STEP
			var corner: Array[Vector3] = []
			for k in 4:
				corner.append(vertices[f[mini(k, f.size() - 1)]] * s + off)
			var cus: Array[Color] = []
			for k in 3:
				cus.append(Color(corner[k].x, corner[k].y, corner[k].z, corner[3][k]))
			for k in range(1, f.size() - 1):
				var tri := [f[0], f[k], f[k + 1]]
				var a: Vector3 = vertices[tri[0]] * s + off
				var b: Vector3 = vertices[tri[1]] * s + off
				var cc: Vector3 = vertices[tri[2]] * s + off
				var n := (b - a).cross(cc - a).normalized()
				if n == Vector3.ZERO:
					continue
				st.set_normal(n)
				for vi in tri:
					st.set_color(col)
					st.set_uv(Vector2(base, (top - vertices[vi].y) / h if mode != Grad.FLAT else 0.0))
					st.set_uv2(Vector2(mode, c & 0x0F))  # .y: the far-object fill's colour (350F:0CB4: colour & 15)
					for ch in 3:
						st.set_custom(ch, cus[ch])
					st.add_vertex(vertices[vi] * s + off)
					any = true
		elif f.size() == 2:
			st.set_color(vga_color(c))
			st.set_uv(Vector2(c, 0))  # a line: one colour (its exact index), no gradient
			st.set_uv2(Vector2(Grad.FLAT, -1))  # .y -1: lines are never interlaced (n = 2 goes to 27B1, not 350F:0CB4)
			for ch in 3:
				st.set_custom(ch, Color(0, 0, 0, 0))
			_add_line(st, vertices[f[0]] * s, vertices[f[1]] * s, line_w)
			any = true
	return st.commit() if any else ArrayMesh.new()


func _add_line(st: SurfaceTool, a: Vector3, b: Vector3, w: float) -> void:
	var d := (b - a)
	if d.length() < 0.0001:
		return
	var up := Vector3.UP if absf(d.normalized().dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var u := d.cross(up).normalized() * w
	var v := d.cross(u).normalized() * w
	var quads := [[a + u, b + u, b - u, a - u], [a + v, b + v, b - v, a - v]]
	for q in quads:
		st.set_normal((q[1] - q[0]).cross(q[3] - q[0]).normalized())
		for t in [[0, 1, 2], [0, 2, 3]]:
			for k in t:
				st.add_vertex(q[k])


## The model's "radius" in original units: .3D header word 5, a designer value (not computed from the
## vertices), copied to model+0x12 by the loader (2CB1:0103..0150: word 2 -> +0, 3 -> +6, 4 -> +0xC,
## 5 -> +0x12, 6 -> +0x18, 7 -> +0x14). The original uses it for the "player near" box (R + params 0x14,
## 1B7D:1DB7), the touch/use reach (|d| - R/2 < 75, 07A4:1F00), the crush test (|d| - 20 < R/2, 2243:1D6B)
## and the drawn test (|d| < R + view range, 2877:02DB). Word 7 (+0x14) is a per-model draw distance limit,
## not ported (detail is always at maximum).
func radius() -> int:
	return header[5] if header.size() > 5 else 0


func aabb() -> AABB:
	var box := AABB(vertices[0] * unit_scale, Vector3.ZERO) if vertices.size() > 0 else AABB()
	for v in vertices:
		box = box.expand(v * unit_scale)
	return box


## Returns a MeshInstance3D; `replacement` scenes (new realistic art, GameDefinition.art_scene: GE res://art/<model>.tscn)
## take priority.
static func instantiate(model_name: String) -> Node3D:
	var replacement := Game.def.art_scene(model_name)
	if ResourceLoader.exists(replacement):
		var art := (load(replacement) as PackedScene).instantiate()
		_gradient_hull(art, model_name)
		return art
	var m := load_model(model_name)
	if m and m.is_sprite():
		return SpriteBillboard.create(m)  # AGE sprite model: a billboard of its distance frames
	var mi := MeshInstance3D.new()
	mi.name = model_name.get_basename()
	if m:
		mi.mesh = m.build_mesh()
		mi.material_override = Palette.blockout_material if m.version < 5 or vga_material == null else vga_material
	return mi
