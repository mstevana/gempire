class_name WorldObj
extends RefCounted
## One .3DW object instance. State is kept in ORIGINAL coordinates (Y down, 2.14 matrices applied as
## M·v) so the ported scripts behave exactly like the originals; `sync()` pushes it to the Godot node.
##
## Collision follows the original's collision grid, which is independent of visibility (no hide/show op,
## FX_OBJ ... 0 0 or SPECIAL 4, touches the grid: only SOLID_ON/OFF 0E4F:127A/12AE and op 0x17 2243:1CBC/1E6C/1E8C
## call 1F65:067C): an object is solid when `solid` is set (at load: 99 < id < 800 with an edge touching the
## ground, mode 2, WorldLoader.solid_at_load; later SOLID_ON/OFF and op 0x09 with a direction). The shape is
## the one the object had when it last turned solid (the grid is rasterised once, 1F65:067C); at load only
## the faces with a ground-touching edge (`ground_model`). NPC bodies (id 88) are never in the grid; they
## block with a creature box instead.

var index: int
var id: int
var model_name: String
var pos: Vector3            # original units / axes
var m := Basis.IDENTITY     # original-space orientation (columns = original matrix columns)
var init_pos: Vector3
var init_m := Basis.IDENTITY
var hidden := false         # instance flag 0x8000 clear (FX bit 0 / show-hide ops)
var solid := true
var var_byte := 0           # SET_VAR / IF_VAR
var fx := 0                 # FX flag word
var fx_timer := 0           # FX timer byte [0x2E90]: 0 = idle, 99 = never counts down
var fx_param := 0           # FX parameter byte [0x2E98] (decay step / shrink amount)
var in_store := false       # parked in the off-map store (not drawn until moved into the map)
var room := 0                # room byte, instance +0xB (Rooms): 0 outside, k+1 room k, 0xFF everywhere
var creature := false       # NPC body that currently blocks with its creature box (alive)
var lod_culled := false     # classic look: beyond the model's draw limit (main._classic_lod, 2877:02CD..034F)
var look_hidden := false    # remake looks only: removed by a user decision (main.REMAKE_REMOVED); F2 still draws it

var root: Node3D            # StaticBody3D (solid-capable) or Node3D
var visual: MeshInstance3D
var collision: CollisionShape3D
var creature_box: CollisionShape3D
var model: Model3D

# morph (doors etc.): blend between two models, frames 0..31 (2A8E:0A98, 2EF9:0204)
const MORPH_FRAMES := 32
const MORPH_MAX := 31.0     # last frame = the destination model
var morph_src: Model3D
var morph_dst: Model3D
var morph_frame := 0.0
var morph_frame_shown := 0.0  # the frame set_morph_frame last applied (morph_frame may already hold the next step)
var _col_on := false        # collision currently active
var _col_frame := -1.0      # morph frame the collision shape was built from (-1 = the plain model)
var _col_ground := false    # the shape is the load-time (mode 2) ground-edge shape, not the full one
var _morphed: Model3D       # the current morph blend (set_morph_frame), the shape a SOLID_ON rasterises

const C := Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, -1))


func sync() -> void:
	if root == null:
		return
	root.position = Vector3(pos.x, -pos.y, -pos.z) * Model3D.unit_scale
	root.basis = (C * m * C).orthonormalized()
	root.visible = not hidden and not in_store and not lod_culled and not look_hidden
	if collision:
		var on := solid and not in_store
		if on and not _col_on and (_col_frame != _shape_frame() or _col_ground):
			rebuild_collision()
		_col_on = on
		# the shape stays for the crosshair (PICK_LAYER) while the object is present but not solid
		collision.disabled = in_store or (hidden and not on)
		if root is CollisionObject3D:
			root.collision_layer = (1 | WorldLoader.WALL_LAYER | WorldLoader.PICK_LAYER) if on \
				else (0 if hidden else WorldLoader.PICK_LAYER)
	if creature_box:
		creature_box.disabled = not creature or hidden or in_store


## Remake looks only: hides the drawing of an object the user removed from the remake (collision unchanged).
func set_look_hidden(on: bool) -> void:
	look_hidden = on
	if root:
		root.visible = not hidden and not in_store and not lod_culled and not look_hidden


## Classic look only: hides the drawing (not the collision or the crosshair shape) beyond the model's draw limit.
func set_lod_culled(on: bool) -> void:
	if on == lod_culled:
		return
	lod_culled = on
	if root:
		root.visible = not hidden and not in_store and not lod_culled and not look_hidden


func _shape_frame() -> float:
	return morph_frame if morph_src != null and morph_dst != null else -1.0


## Rasterises the current (morphed) shape, like 1F65:067C does when an object turns solid.
func rebuild_collision() -> void:
	if collision == null or visual == null or visual.mesh == null:
		return
	var extra := ground_curtains() if _shape_frame() < 0.0 else ramp_curtains(_morphed if _morphed else model)
	collision.shape = WorldLoader.wall_shape(visual.mesh, extra)
	_col_frame = _shape_frame()
	_col_ground = false


## Ground lines: a line polygon (2 vertices) lying on the ground (world y = 0 at both ends) is a grid wall
## in the original (y1 * y2 = 0 passes the mode-2 test, 1F65:02D0..02F1; lines are rasterised like any
## polygon edge, 1F65:0936..0A55), but its drawn ribbon is flat on the ground, below every ray of
## `CombatSystem.blocked` (lowest 0.1 m) and under the player's capsule. Each one gets a low vertical
## curtain (`GROUND_LINE_H`) in the collision shape so movers stop at it: the LIEN chain fences of planet 1
## (e.g. the north-east exit's robot pen, z = 900). Only LIEN has such a line among the solid models.
const GROUND_LINE_H := 0.25
func ground_line_curtains() -> PackedVector3Array:
	var out := PackedVector3Array()
	if model == null:
		return out
	var up := (C * m * C).orthonormalized().inverse() * Vector3(0, GROUND_LINE_H, 0)  # local up, body space
	for f in model.faces:
		if f.size() != 2 or f[0] >= model.vertices.size() or f[1] >= model.vertices.size():
			continue
		var a: Vector3 = model.vertices[f[0]]
		var b: Vector3 = model.vertices[f[1]]
		if absf(pos.y + (m * Vector3(a.x, -a.y, -a.z)).y) > 0.5 or absf(pos.y + (m * Vector3(b.x, -b.y, -b.z)).y) > 0.5:
			continue
		a *= Model3D.unit_scale
		b *= Model3D.unit_scale
		out.append_array([a, b, b + up, a, b + up, a + up])
	return out


## Everything the shape adds under the object's ground geometry: line curtains, pylon footprints, plant prisms
## and ramp curtains.
func ground_curtains() -> PackedVector3Array:
	var out := ground_line_curtains()
	out.append_array(ramp_curtains(model))
	out.append_array(footprint_prism())
	out.append_array(flora_prism())
	return out


## Ramps: a face that reaches the ground and is flat enough to drive onto (`RAMP_NY`, under ~53 degrees). The
## original grid is flat: each ground edge of such a face (y1 * y2 <= 0, the edges mode 2 keeps) is a wall
## strip +-20 units thick whatever the face does above it (1F65:0066), but the remake's true-shape trimesh is a
## slope the player's capsule drives up (or under) and over. The raised drawbridge PONT00 (planet 2, obj 354,
## 39 degrees: its hinge on the ground, its sides rising to 4 m) was driven over without the key (user report
## 2026-10-03), and the badge gates' BLIND01 shields lying almost flat (9 degrees, 0.44 m) were driven over
## while closed. Each such edge gets a vertical curtain from the ground to `RAMP_H` (true shape, as for walls),
## so the drawbridge blocks along its hinge and both sides (the original's U of strips; the pocket under the
## raised deck stays open from the tip, where the edge is in the air) until SOLID_OFF clears the whole object.
## `src`: the shape being rasterised (the model, or the current morph blend for a SOLID_ON / op 09 shape).
const RAMP_H := 2.0
const RAMP_NY := 0.6
func ramp_curtains(src: Model3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	if src == null or src.vertices.is_empty():
		return out
	var r := (C * m * C).orthonormalized()  # body -> world-aligned
	var inv := r.inverse()
	var up := inv * Vector3(0, RAMP_H, 0)
	var base_y := -pos.y * Model3D.unit_scale  # the body's world height (original Y is down)
	var ys := PackedFloat32Array()  # original world y of each vertex (Y down, ground at 0)
	for v in src.vertices:
		ys.append(pos.y + (m * Vector3(v.x, -v.y, -v.z)).y)
	for f in src.faces:
		var n := f.size()
		if n < 3:
			continue
		var bad := false
		var nrm := Vector3.ZERO  # Newell normal, body space
		for k in n:
			if f[k] >= src.vertices.size():
				bad = true
				break
			var p := src.vertices[f[k]]
			var q := src.vertices[f[(k + 1) % n]] if f[(k + 1) % n] < src.vertices.size() else p
			nrm += Vector3((p.y - q.y) * (p.z + q.z), (p.z - q.z) * (p.x + q.x), (p.x - q.x) * (p.y + q.y))
		if bad or nrm.length() < 1e-6 or absf((r * nrm.normalized()).y) < RAMP_NY:
			continue
		for k in n:
			var ia := f[k]
			var ib := f[(k + 1) % n]
			if ia == ib or ys[ia] * ys[ib] > 0.0:
				continue
			var a := src.vertices[ia] * Model3D.unit_scale
			var b := src.vertices[ib] * Model3D.unit_scale
			a -= inv * Vector3(0, base_y + (r * a).y, 0)  # straight down to the ground
			b -= inv * Vector3(0, base_y + (r * b).y, 0)
			if (r * (b - a)).length() < 0.05:
				continue
			out.append_array([a, b, b + up, a, b + up, a + up])
	return out


## Planet 4 flora solid at load (HERBE 252, PLANTE 505, GRASS 501, VERDUR 500, PLANT 502): their ground geometry
## is a few blades / leaves leaning out of the ground (GRASS: one triangle 2 units tall), which the true-shape
## trimesh barely closes: every `blocked()` ray through HERBE or GRASS passed between them, so animals (and the
## player) walked straight through the plants, the hopping ones seemingly standing on them (user report
## 2026-10-03). In the original each of their ground edges with both ends at one height (the blade bases) or in
## one x cell is rasterised as a strip +-20 units thick (1F65:023C -> 0066), which closes the whole plant. The
## remake keeps its true-shape rule and adds a solid prism `FLORA_H` tall over the plant's own footprint (convex
## hull of the model on the ground plane), which lies inside the original's blocked area.
const FLORA := ["HERBE", "PLANTE", "GRASS", "VERDUR", "PLANT"]
const FLORA_H := 2.0
func flora_prism() -> PackedVector3Array:
	var out := PackedVector3Array()
	if model == null or model.vertices.size() < 3 or not model_name.get_basename().to_upper() in FLORA:
		return out
	var r := (C * m * C).orthonormalized()  # body -> world-aligned
	var pts := PackedVector2Array()
	for v in model.vertices:
		var w: Vector3 = r * (v * Model3D.unit_scale)
		pts.append(Vector2(w.x, w.z))
	var hull := Geometry2D.convex_hull(pts)  # closed: last == first
	if hull.size() < 4:
		return out
	var inv := r.inverse()
	var lo := func(p: Vector2) -> Vector3: return inv * Vector3(p.x, 0.0, p.y)
	var hi := func(p: Vector2) -> Vector3: return inv * Vector3(p.x, FLORA_H, p.y)
	for k in hull.size() - 1:
		var a: Vector2 = hull[k]
		var b: Vector2 = hull[k + 1]
		out.append_array([lo.call(a), lo.call(b), hi.call(b), lo.call(a), hi.call(b), hi.call(a)])
	for k in range(1, hull.size() - 2):
		out.append_array([hi.call(hull[0]), hi.call(hull[k]), hi.call(hull[k + 1])])
	return out


## Pylon footprints: an object whose only ground geometry is polygons lying flat on the ground (world y = 0 at
## every vertex) and no edge reaching up from the ground. Only the laser-fence pylons are like that, MURINVIS
## (id 161, planets 1 and 4) and MURM2 (id 185, planet 2): a flat diamond (tips 25 units out on the axes) under
## two raised triangles (PONT01 too, the lowered-drawbridge morph target, but it never leaves the off-map
## store; a morphing object's shape gets only ramp curtains). In the original the diamond is solid at load (99 < id < 800, y1 * y2 = 0 passes the
## mode-2 test) and its four edges, horizontal (y1 = y2), are rasterised as x strips +-20 units thick
## (1F65:0354..0372 -> 0066), a block about 50 x 90 units around the pylon. That block is what closes the fence
## corners: every beam (FILASER / FILASER1 / FILROUGE) stops 24 units short of its pylon (L1 distance <= 25, so
## inside the diamond), and the beams' own strips leave the corner cells free (checked by rasterising both
## grids, 2026-10-02: without the pylons nearly every post leaks diagonally). The remake's flat diamond lies
## under the player's capsule and every `blocked()` ray, so the shape adds the diamond as a solid prism
## `FOOTPRINT_H` tall (true shape, as for walls: the original's squared-off block is not reproduced). It
## doesn't reach into any beam's span, so a red laser turned off (SOLID_OFF) still opens its whole passage.
const FOOTPRINT_H := 2.0
func footprint_prism() -> PackedVector3Array:
	var out := PackedVector3Array()
	if model == null or model.vertices.is_empty():
		return out
	var on_ground := PackedByteArray()
	for v in model.vertices:
		var y := pos.y + (m * Vector3(v.x, -v.y, -v.z)).y  # Model3D vertices are in Godot axes
		on_ground.append(1 if absf(y) <= 0.5 else (2 if y > 0.0 else 0))  # original Y down: > 0 is below
	var flat: Array[PackedInt32Array] = []
	for f in model.faces:
		var n := f.size()
		var all_ground := n >= 3
		for k in n:
			if f[k] >= on_ground.size():
				return out
			var a := on_ground[f[k]]
			var b := on_ground[f[(k + 1) % n]]
			if a != 1:
				all_ground = false
			if a != b and (a == 1 or b == 1 or a + b == 2):
				return out  # an edge touching or crossing the ground: a real wall, not a pylon pad
		if all_ground:
			flat.append(f)
	if flat.is_empty():
		return out
	var up := (C * m * C).orthonormalized().inverse() * Vector3(0, FOOTPRINT_H, 0)  # local up, body space
	for f in flat:
		var n := f.size()
		for k in n:
			var a: Vector3 = model.vertices[f[k]] * Model3D.unit_scale
			var b: Vector3 = model.vertices[f[(k + 1) % n]] * Model3D.unit_scale
			out.append_array([a, b, b + up, a, b + up, a + up])
		var c0: Vector3 = model.vertices[f[0]] * Model3D.unit_scale + up
		for k in range(1, n - 1):
			out.append_array([c0, model.vertices[f[k]] * Model3D.unit_scale + up, model.vertices[f[k + 1]] * Model3D.unit_scale + up])
	return out


## SOLID_ON (0E4F:1232..127A) and op 0x17 "solid" call 1F65:067C in mode 1, which rasterises the full current
## shape whether or not the object is already solid: an object still holding its load-time ground-edge shape
## (mode 2) gets the full one (e.g. BLIND01 doors, SOLID_ON -46 / -50 on planets 1 / 2).
func turn_solid() -> void:
	if solid and _col_on and _col_ground:
		rebuild_collision()
	solid = true
	sync()


## The load-time grid (1F65:0AEB, mode 2): an edge is rasterised only when its ends are not both on the same
## side of the ground plane, world y1 * y2 > 0 skips it (1F65:02D0..02F1; y = object y + (M v).y in original
## axes). Returns the model reduced to the faces with at least one such edge (lines included), null if none.
## The grid's own rasteriser (1F65:0066) is not reproduced: it only draws edges with x1/4 == x2/4 or y1 == y2
## (1F65:0354..0372), each as an axis-aligned strip +-5 cells (20 units) thick along z at x1, or along x at
## z1; the remake's trimesh follows the true shape instead (see README, Collision).
func ground_model() -> Model3D:
	if model == null or model.vertices.is_empty():
		return null
	var ys := PackedFloat32Array()
	for v in model.vertices:
		ys.append(pos.y + (m * Vector3(v.x, -v.y, -v.z)).y)  # Model3D vertices are in Godot axes
	var out := Model3D.new()
	out.name = model.name
	out.vertices = model.vertices
	for fi in model.faces.size():
		var f: PackedInt32Array = model.faces[fi]
		var hit := false
		var n := f.size()
		for k in (n if n > 2 else n - 1):
			var a := f[k]
			var b := f[(k + 1) % n]
			if a < ys.size() and b < ys.size() and ys[a] * ys[b] <= 0.0:
				hit = true
				break
		if hit:
			out.faces.append(f)
			out.face_colors.append(model.face_colors[fi])
			out.face_flags.append(model.face_flags[fi] if fi < model.face_flags.size() else 2)
	return out if not out.faces.is_empty() else null


## World load (WorldLoader._spawn, object solid by id): installs the mode-2 ground-edge shape. Returns false
## when no edge touches the ground (the object is then not solid at load and keeps its full pick shape).
func init_ground_collision() -> bool:
	if collision == null:
		return true
	var g := ground_model()
	if g == null:
		return false
	var mesh := g.build_mesh()
	collision.shape = WorldLoader.wall_shape(mesh, ground_curtains())
	_col_ground = true
	_col_on = true
	return true


## Applies morph frame f (2EF9:0204): frame 0 = source model, 31 = destination, else src + (dst-src)*f/32.
func set_morph_frame(f: float) -> void:
	morph_frame = clampf(roundf(f), 0.0, MORPH_MAX)
	morph_frame_shown = morph_frame
	if morph_src == null or morph_dst == null or visual == null:
		return
	var t := 1.0 if morph_frame >= MORPH_MAX else morph_frame / float(MORPH_FRAMES)
	var blended := Model3D.new()
	_morphed = blended
	blended.faces = morph_src.faces
	blended.face_colors = morph_src.face_colors
	if morph_src.version >= 5:
		# AGE (v5): keep the source's format so build_mesh takes the v5 path (colour index in UV for the level's
		# VGA palette material, gradients from the face flags, LOD groups). A GE (v3) blend stays as before.
		blended.name = morph_src.name
		blended.version = morph_src.version
		blended.header = morph_src.header
		blended.face_flags = morph_src.face_flags
		blended.groups = morph_src.groups
	for i in morph_src.vertices.size():
		var b := morph_dst.vertices[i] if i < morph_dst.vertices.size() else morph_src.vertices[i]
		blended.vertices.append(morph_src.vertices[i].lerp(b, t))
	visual.mesh = blended.build_mesh()   # an art replacement keeps this as its invisible collision hull
	# door-art mode: an art replacement with a morph rig (scripts/art/morph_art.gd) poses its visible parts
	if visual.has_method("set_morph"):
		visual.set_morph(t, morph_src.name, morph_dst.name)


func forward() -> Vector3:
	# original "move forward" advances along (m02, m12, m22) = third column
	return m.z


func distance_to(p: Vector3) -> float:
	return Vector2(pos.x - p.x, pos.z - p.z).length()
