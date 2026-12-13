class_name AgeItemView
extends TextureRect
## A dashboard screen's 3D view of an item: the selector screen and the two preselected objects (EMPIRE.EXE
## 1DEE:083A, called by the selector redraw 1DEE:0AA4; reveng age/docs/gameplay_ge_age.md §7.4). A tiny SubViewport
## in its own world renders the item's model; this TextureRect shows it.
##
## Classic look (F2, `classic = true`), as the original:
##   * the view is the screen's clip rect (DS:094C / 0954 / 095C: selector 234..302 x 135..181, preselected
##     125..139 / 169..183 x 131..146), rendered at the original's pixel size and scaled with whole pixels; the
##     projection centre is (w >> 1, h >> 1) of that rect (2B22:0174..01AB, pitch word [0xD30] forced to 0), the
##     focal the level's ([0xD2E], .3DW header w3C, SpriteBillboard.focal);
##   * the model is the item's own (ALL.DAT record +0 -> the model table), all its faces (model +0x18 = w6 forced
##     to 0: no LOD switch; +0x14 = w7 forced to -1: no draw limit), in the level's live palette (the classic flat
##     material, its gradient faces banded per row of this view), NOT rotated: the instance's frame is the
##     identity (31D2:051C type 0) and nothing turns it; the screens are redrawn only when the selection changes
##     ([0x967]);
##   * placed at x = -(sum x / n), y = -(sum y / n) (vertex means, truncated), z = R x scale / 2, R = the largest
##     |coordinate| of its vertices (31D2:06E8), scale = 16 for the selector, 32 for the preselected objects;
##     the frame is the identity nudged to 16382 by the re-orthonormalisation, so positive coordinates lose one
##     unit (classic_frame_coord; DOSBox check step 6);
##   * under it the screen's fill: colour 1 (red) while the selector item is switched on ([0x813] != 0), else 0
##     (the composite shader paints the empty pixels with that palette entry, so the HUD's pointer can lie on top).
## Remake looks (`classic = false`): the item's remade art (Model3D.instantiate: the art scene, else the lit
## palette model), lit, framed on its bounds and turning slowly (a remake choice).

const SPIN := 0.7   # radians a second, remake looks

var classic := true
## Classic look, the inventory screen's grid (1A7E:0A94..0C2B): the model is centred on its vertex mean (x, y and z)
## and turned every pass, unlike the dashboard screens. Remake looks always turn.
var spin := false
var model_name := ""
## Classic: the clip rect [l, r, t, b] in screen pixels and the distance factor (1DEE:0AA4's scale argument).
var lrtb: Array = [234, 302, 135, 181]
var scale_word := 16
## Classic: the fill's palette entry (0 or 1) and the live palette texture.
var fill_index := 0
var sub: SubViewport
var camera: Camera3D
var holder: Node3D
var _model_node: Node3D
var _composite: ShaderMaterial
var _flat: ShaderMaterial
var _flat_src: ShaderMaterial
var _light: DirectionalLight3D
var _env: Environment
var _built := ""
static var _meshes := {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sub = SubViewport.new()
	sub.name = "ItemView"
	sub.own_world_3d = true
	sub.transparent_bg = true
	Display.register_aa(sub, Display.AA_ROLE_DETAIL, classic)   # classic: none; remake: the setting (DETAIL)
	Display.aa_changed.connect(_on_aa_changed)
	sub.size = Vector2i(69, 47)
	sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(sub)
	camera = Camera3D.new()
	camera.near = 0.01
	camera.far = 1000.0
	_env = Environment.new()
	_env.background_mode = Environment.BG_CLEAR_COLOR
	camera.environment = _env
	sub.add_child(camera)
	holder = Node3D.new()
	sub.add_child(holder)
	_light = DirectionalLight3D.new()
	_light.rotation_degrees = Vector3(-40, 30, 0)
	sub.add_child(_light)
	texture = sub.get_texture()
	_composite = ShaderMaterial.new()
	_composite.shader = load("res://games/age/scripts/shell/age_item_view.gdshader")
	material = _composite
	_apply_look()


## Classic setup: the clip rect, the distance factor, the level's flat palette material and its live palette.
func setup_classic(p_lrtb: Array, p_scale: int) -> void:
	classic = true
	lrtb = p_lrtb
	scale_word = p_scale
	sub.size = Vector2i(int(lrtb[1]) - int(lrtb[0]) + 1, int(lrtb[3]) - int(lrtb[2]) + 1)
	_apply_look()
	_built = ""


## The level's classic flat material (AgePalette.material(false)): duplicated so this view has its own row grid.
func set_flat_material(m: ShaderMaterial) -> void:
	if m == _flat_src:
		return
	_flat_src = m
	_flat = m.duplicate() if m else null
	if _flat:
		_flat.set_shader_parameter("classic_rows", float(sub.size.y))
		_flat.set_shader_parameter("classic_row0", 0.0)
		_composite.set_shader_parameter("palette", m.get_shader_parameter("palette"))
	_built = ""


## Remake looks: the view's pixel size (the dashboard screen's size on the window).
func setup_remade(px_size: Vector2i) -> void:
	classic = false
	sub.size = Vector2i(maxi(px_size.x, 8), maxi(px_size.y, 8))
	_apply_look()
	_built = ""


func _apply_look() -> void:
	Display.set_viewport_classic(sub, classic)
	_composite.set_shader_parameter("classic", classic)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if classic else CanvasItem.TEXTURE_FILTER_LINEAR
	_light.visible = not classic
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if classic else Environment.TONE_MAPPER_FILMIC
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED if classic else Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.55, 0.55, 0.6)
	_env.ambient_light_energy = 0.6


## The anti-aliasing setting changed: draw the view again (it renders on demand).
func _on_aa_changed() -> void:
	if sub.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		sub.render_target_update_mode = SubViewport.UPDATE_ONCE


## Shows item model `name` ("" = none). Returns whether a model is shown.
func show_model(name: String) -> bool:
	name = name.to_upper()
	model_name = name
	_composite.set_shader_parameter("fill_index", fill_index)
	var key := "%s|%s|%s|%d" % [name, classic, sub.size, _flat.get_instance_id() if _flat else 0]
	if key != _built:
		_built = key
		_rebuild()
	return _model_node != null


func _rebuild() -> void:
	if _model_node:
		_model_node.queue_free()
		holder.remove_child(_model_node)
		_model_node = null
	holder.transform = Transform3D.IDENTITY
	var m := Model3D.load_model(model_name) if model_name != "" else null
	if m == null or m.is_sprite() or m.vertices.is_empty():
		return
	if classic:
		var p := classic_placement(m, scale_word)
		if int(p.r) <= 0 or _flat == null:
			return
		var mi := MeshInstance3D.new()
		var key := "%s|%d" % [m.name, int(p.pos.z)]
		if not _meshes.has(key):
			# w6 forced to 0 by 1DEE:09DD: every group drawn; the vertices through the view's nudged frame; lines
			# one pixel wide (27B1), not the 3D levels' 0.64-unit quads (2 px at this depth)
			_meshes[key] = classic_frame_model(m).build_mesh_v5("all", classic_line_w(int(p.pos.z)))
		mi.mesh = _meshes[key]
		mi.material_override = _flat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_model_node = mi
		holder.add_child(mi)
		var o: Vector3i = p.pos
		holder.position = Vector3(o.x, -o.y, -o.z) * Model3D.unit_scale
		if spin:
			var mean := Vector3.ZERO
			for v in m.vertices:
				mean += v
			mean /= float(m.vertices.size())
			mi.position = -mean * Model3D.unit_scale
			holder.position = Vector3(0, 0, -o.z) * Model3D.unit_scale
		_frame_classic()
	else:
		var n := Model3D.instantiate(model_name)
		_model_node = n
		holder.add_child(n)
		if n.has_method("set_classic_look"):
			n.set_classic_look.call_deferred(false)
		_frame_remade(m)


## The original's placement of a model in a dashboard screen (1DEE:0890..09A9, 31D2:06E8), in original units
## (x right, y down, z ahead): {pos: Vector3i, r: R}.
static func classic_placement(m: Model3D, p_scale: int) -> Dictionary:
	var n := m.vertices.size()
	if n == 0:
		return {"pos": Vector3i.ZERO, "r": 0}
	var sx := 0
	var sy := 0
	var r := 0
	for v in m.vertices:
		# Model3D keeps (x, -y, -z); the original's are (x, y, z)
		var ox := roundi(v.x)
		var oy := -roundi(v.y)
		var oz := -roundi(v.z)
		sx += ox
		sy += oy
		r = maxi(r, maxi(absi(ox), maxi(absi(oy), absi(oz))))
	# 0000:27C5 = signed long division (truncated)
	var ax := int(sx / n) if sx >= 0 else -int(-sx / n)
	var ay := int(sy / n) if sy >= 0 else -int(-sy / n)
	return {"pos": Vector3i(-ax, -ay, r * p_scale / 2), "r": r}


## The scratch instance's frame is not an exact identity: 318F:00CA re-orthonormalises it with 318F:000A, which
## nudges a row of length >= 16384 down by v >> 13 (16384 -> 16382), and the vertex transform keeps
## (c x 16382) >> 14, an arithmetic shift (floor). So every POSITIVE model coordinate loses one unit and the
## negative ones and 0 are kept (|c| < 8192). In a dashboard screen one unit is 3..5 pixels: DOSBox 2026-10-04,
## four items (LAZLEGER, BADGTECH, BADGRACH, PISTOFRO) match to the pixel with it, their right edges were 3..5 px
## too far right without it (AGE DOSBox check step 6). In original axes (x right, y down, z ahead).
static func classic_frame_coord(c: int) -> int:
	return (c * 16382) >> 14


## A copy of `m` with every vertex through classic_frame_coord (Model3D keeps (x, -y, -z)); placement and R are
## still computed from the model's own vertices (classic_placement), as the original does.
static func classic_frame_model(m: Model3D) -> Model3D:
	var c := Model3D.new()
	c.name = m.name
	c.header = m.header
	c.faces = m.faces
	c.face_colors = m.face_colors
	c.face_flags = m.face_flags
	c.groups = m.groups
	c.version = m.version
	c.sprite = m.sprite
	var vs := PackedVector3Array()
	for v in m.vertices:
		vs.append(Vector3(classic_frame_coord(roundi(v.x)), -classic_frame_coord(-roundi(v.y)),
			-classic_frame_coord(-roundi(v.z))))
	c.vertices = vs
	return c


## A line's half-width (world units) for a dashboard view at depth `z` (original units): 0.45 pixel at focal f,
## so the line covers one pixel column / row as the original's (DOSBox step 6: the Tekno pass's cross).
static func classic_line_w(z: int) -> float:
	return 0.45 * float(z) / maxf(SpriteBillboard.focal, 1.0) * Model3D.unit_scale


## The original's projection in this view: focal f pixels, the axis on pixel (w >> 1, h >> 1) (its centre:
## + 0.5), Godot's frustum offset in near-plane units.
func _frame_classic() -> void:
	var w := float(sub.size.x)
	var h := float(sub.size.y)
	var f := maxf(SpriteBillboard.focal, 1.0)
	camera.transform = Transform3D.IDENTITY
	camera.projection = Camera3D.PROJECTION_FRUSTUM
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = camera.near * h / f
	var cx := float(int(w) >> 1) + 0.5
	var cy := float(int(h) >> 1) + 0.5
	camera.frustum_offset = Vector2(-(cx - w * 0.5), cy - h * 0.5) * camera.near / f


func _frame_remade(m: Model3D) -> void:
	var box := m.aabb()
	var c := box.get_center()
	var rad := maxf(box.size.length() * 0.5, 0.05)
	_model_node.position = -c
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.fov = 30.0
	var aspect := float(sub.size.x) / maxf(float(sub.size.y), 1.0)
	var half := deg_to_rad(camera.fov) * 0.5
	var d := rad / sin(minf(half, atan(tan(half) * aspect))) * 1.05
	camera.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-18), 0, 0)), Vector3.ZERO)
	camera.position = camera.transform.basis.z * d


func _process(delta: float) -> void:
	var on := is_visible_in_tree() and _model_node != null
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if on and (not classic or spin):
		holder.rotate_y(SPIN * delta)
