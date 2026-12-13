class_name WorldLoader
extends Node3D
## Builds a planet from the JSON exported by reveng ge/tools/world3dw.py (format: reveng ge/docs/format_3dw.md).
## AGE worlds (.3DW version 15, reveng age/tools/world3dw_age.py, same schema plus roads / segments /
## sequences) load through the same code with a few switches on the file's version (`age`): the player start
## is the first object with id 1 (VEHIC01, "Moi introuvable.", 116C:1E2C), objects 99 < id < 600 are solid at
## load (0600:1B1B..1B66; GameDefinition.rules.solid_id_max), item placeholders (ids >= 800, NULOS) draw their
## catalogue model (`item_model`, OBJ.3DW), and GE's item binding / carry-over is skipped (AgeState owns the
## global items).
##
## Coordinates: original is Y-down; we map (x, y, z) -> (x, -y, -z) * unit_scale, a 180° rotation
## about X, so orientation matrices become C*M*C with C = diag(1, -1, -1). Object state lives in
## WorldObj (original space) so the ported scripts can drive it.

const BOUNDARY_ZONE := 99
## The first .3DW object with this id is the player start (1B7D:1211); it isn't drawn. AGE: AGE_PLAYER_ID.
const PLAYER_START_ID := 99
const AGE_PLAYER_ID := 1
## Objects with x below this (original units) are the off-map "store" of item/creature templates.
## Picked from the gap in object x positions of each world.
const STORE_X := {"MONDE1": -1312, "MONDE2": -1450, "MONDE4": -2500}
## Collision layers. Walls (the original's collision grid) are on WALL_LAYER as well as layer 1 (the
## player's mask); creature boxes (NPC bodies, animals) on CREATURE_LAYER and layer 1. Movers and
## projectiles test walls only (the grid + zones, 1F65:12E0), never creatures.
const WALL_LAYER := 4
const CREATURE_LAYER := 2
## Non-solid but present objects (items, tables, ...) keep their shape on this layer only, so the
## crosshair ray can target them while the player walks through them (CombatSystem.setup adds it to
## the player's InteractRay mask).
const PICK_LAYER := 8
## The ground alone (debug no-collision: the player keeps standing on it).
const GROUND_LAYER := 16
## Creature blocking box (1F65:0B0A, 0C3A/0DAB `cmp 0x23`): |dx| < 35 and |dz| < 35 from the player.
const CREATURE_BOX := 35.0
const PLAYER_RADIUS := 0.35  # metres (player.gd capsule), subtracted from the creature box


## The load-time collision grid (1F65:0A91) rasterises every object with 99 < id < 800 in mode 2
## (1F65:0AEB -> 067C; EMP2 1E15:0B2A, EMP3 1D34:07F5), which skips each edge whose two ends lie on the same
## side of the ground plane (world y1 * y2 > 0, 1F65:02D0..02F1). So only an object with an edge touching or
## crossing y = 0 is solid at load, with only those edges' footprint (WorldObj.ground_model); SOLID_ON and
## op 0x17 later rasterise the full shape (mode 1). Not solid at load: the planet 2 FILVERT green fences, GROTTE,
## LOSANGE, DECO, TAB*, the id 750 decorations, VOLANT, FLECHE, RADHUMAN, PLATER/PLATEF, BETON, PLANCA02, and the
## laser fences until the start script's SOLID_ON.
static func solid_at_load(id: int) -> bool:
	return id > 99 and id < int(Game.def.rules.get("solid_id_max", 800) if Game.def else 800)

var data: Dictionary
var objects: Array[WorldObj] = []   # by .3DW object index
var zones: Array[Dictionary] = []    # {x1,z1,x2,z2,id} in original units; id += 100 when disabled
var bounds := Rect2()
var player_start := Transform3D.IDENTITY
var player_start_index := -1
var _store_x := -INF
## The world is an AGE .3DW (version >= 15).
var age := false


func load_world(path: String) -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(path))
	name = data.get("_name", "World")
	_store_x = STORE_X.get(name, -INF)
	age = int(data.get("version", 10)) >= 15
	var start_id := AGE_PLAYER_ID if age else PLAYER_START_ID
	var first := true
	for o in data.objects:
		var wo := _spawn(o)
		objects.append(wo)
		if int(o.id) == start_id and player_start_index < 0:
			player_start_index = wo.index
			player_start = Transform3D((WorldObj.C * wo.m * WorldObj.C).orthonormalized(), to_godot(o.pos))
			wo.hidden = true
		if o.model == "NULOS.3D" and wo.visual and String(o.get("item_model", "")) == "":
			# (an AGE item placeholder draws its catalogue model, see _spawn: only the plain null marker hides)
			# "null" model: present (flag 0x8000 set, so proximity/sound sources work) but nothing to draw
			wo.visual.visible = false
		if not wo.in_store:
			var p := Vector2(o.pos[0], o.pos[2])
			bounds = Rect2(p, Vector2.ZERO) if first else bounds.expand(p)
			first = false
		wo.sync()
	for z in data.zones:
		zones.append({"x1": z.x1, "z1": z.z1, "x2": z.x2, "z2": z.z2, "id": int(z.id)})
	if not age:
		_bind_items()
	_add_ground()


## Items remember their world object's id; the inventory carried from the previous planet is re-created
## the way the original does (1B7D:0E2A..0F53): for each carried item, find the first item in this world
## whose object has the same id (the "template"), copy it into a new item slot, and give it a fresh
## dynamic object with the template's model and id. So a Psycho carried in keeps id 806 and its
## "switched on" trigger fires on planet 4.
func _bind_items() -> void:
	for it in GameState.items:
		var w := int(it.world_obj)
		it["obj_id"] = objects[w].id if w > 0 and w < objects.size() else 0
	var templates := GameState.items.duplicate()
	for c in GameState.take_carry():
		var t: Dictionary = {}
		if int(c.get("obj_id", 0)) != 0:
			for x in templates:
				if int(x.obj_id) == int(c.obj_id):
					t = x
					break
		var d: Dictionary = (t if not t.is_empty() else c).duplicate()
		d.index = GameState.items.size()
		d.in_inventory = 1
		d.spare = false
		# fields come from the new world's template, charge included (1B7D:0F7D..0F9E)
		if int(d.holder) >= 10:
			d.holder = int(d.holder) - 10
		if not t.is_empty():
			var src: WorldObj = objects[int(t.world_obj)]
			var wo := _spawn({"index": objects.size(), "id": src.id, "model": src.model_name,
				"pos": [player_start.origin.x, 0, player_start.origin.z]})
			wo.hidden = true
			wo.sync()
			objects.append(wo)
			d.world_obj = wo.index
			d.obj_id = src.id
		else:
			d.world_obj = 0
		GameState.items.append(d)


static func to_godot(p) -> Vector3:
	return Vector3(p[0], -p[1], -p[2]) * Model3D.unit_scale


static func to_original(g: Vector3) -> Vector3:
	return Vector3(g.x, -g.y, -g.z) / Model3D.unit_scale


func _spawn(o: Dictionary) -> WorldObj:
	var wo := WorldObj.new()
	wo.index = int(o.index)
	wo.id = int(o.id)
	wo.model_name = String(o.model).to_upper()
	if o.has("item_model") and String(o.item_model) != "":
		wo.model_name = String(o.item_model).to_upper()  # AGE item placeholder: its OBJ.3DW model
	wo.pos = Vector3(o.pos[0], o.pos[1], o.pos[2])
	wo.m = _orig_basis(o)
	wo.init_pos = wo.pos
	wo.init_m = wo.m
	wo.in_store = wo.pos.x < _store_x
	wo.model = Model3D.load_model(wo.model_name)

	var visual := Model3D.instantiate(wo.model_name)
	var body := StaticBody3D.new()
	body.add_child(visual)
	var npc_body := GameState.npcs.has(wo.index)
	wo.solid = solid_at_load(wo.id)
	if visual is MeshInstance3D:
		wo.visual = visual
	if npc_body:
		# NPC bodies are never in the collision grid (1F65:06C5 skips id 88): creature box only
		body.collision_layer = 1 | CREATURE_LAYER | PICK_LAYER
		wo.creature_box = creature_box_shape()
		body.add_child(wo.creature_box)
		wo.creature = int(GameState.npcs[wo.index].get("hp", 1)) > 0
		body.set_meta("npc_object", wo.index)
	elif wo.visual and wo.visual.mesh:
		body.collision_layer = 1 | WALL_LAYER
		var col := CollisionShape3D.new()
		col.shape = wall_shape(wo.visual.mesh)
		body.add_child(col)
		wo.collision = col
		if wo.solid:
			wo.solid = wo.init_ground_collision()
	body.name = "%s_%d" % [wo.model_name.get_basename(), wo.index]
	body.set_meta("obj_index", wo.index)
	add_child(body)
	wo.root = body
	return wo


## Collision of a wall/object mesh. Double-sided: the original grid has no sides, and without this a
## ray (mover wall test, projectiles) passes through any face seen from behind, e.g. one-sided fences.
## `extra`: more triangles (body space), e.g. `WorldObj.ground_curtains` (ground-line curtains, pylon footprints).
static func wall_shape(mesh: Mesh, extra := PackedVector3Array()) -> Shape3D:
	var s: ConcavePolygonShape3D = mesh.create_trimesh_shape()
	if not extra.is_empty():
		var faces := s.get_faces() if s else PackedVector3Array()
		faces.append_array(extra)
		s = ConcavePolygonShape3D.new()
		s.set_faces(faces)
	if s:
		s.backface_collision = true
	return s


## The 35-unit creature box as a Godot shape (player capsule radius taken off), ~2 m tall.
static func creature_box_shape() -> CollisionShape3D:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var half := maxf(CREATURE_BOX * Model3D.unit_scale - PLAYER_RADIUS, 0.2)
	box.size = Vector3(half * 2.0, 2.0, half * 2.0)
	col.shape = box
	col.position.y = 1.0
	return col


## Original-space orientation of an object (matrix columns), before any Godot conversion.
func _orig_basis(o: Dictionary) -> Basis:
	if o.has("matrix"):
		var m: Array = o.matrix
		var cols := []
		for c in 3:
			cols.append(Vector3(m[0][c], m[1][c], m[2][c]) / 16384.0)
		return Basis(cols[0], cols[1], cols[2]).orthonormalized()
	if o.has("yaw"):
		return yaw_basis(float(o.yaw))
	return Basis.IDENTITY


## The engine's yaw matrix: [[c,0,s],[0,1,0],[-s,0,c]] (2953:0004).
static func yaw_basis(deg: float) -> Basis:
	var r := deg_to_rad(deg)
	var c := cos(r)
	var s := sin(r)
	return Basis(Vector3(c, 0, -s), Vector3(0, 1, 0), Vector3(s, 0, c))


## Script key convention: negative = one object by index, positive = every object with that id.
func resolve(key: int, self_obj: WorldObj = null) -> Array[WorldObj]:
	var out: Array[WorldObj] = []
	if key == 0:
		if self_obj:
			out.append(self_obj)
	elif key < 0:
		if -key < objects.size():
			out.append(objects[-key])
	else:
		for wo in objects:
			if wo.id == key:
				out.append(wo)
	return out


func object_by_id(id: int) -> WorldObj:
	for wo in objects:
		if wo.id == id:
			return wo
	return null


## Moves an object; objects leaving the off-map store become visible.
func place(wo: WorldObj, p: Vector3) -> void:
	wo.pos = p
	wo.in_store = p.x < _store_x
	wo.sync()


## Event zones (enabled ids 100..199) containing p. Movers raise zone_contact in each of them every
## tick (1F65:12E0 -> 14AE); disabled zones (+100) are skipped.
func event_zones_at(p: Vector3) -> Array[int]:
	var out: Array[int] = []
	for z in zones:
		if z.id >= 100 and z.id < 200 and p.x >= z.x1 and p.x <= z.x2 and p.z >= z.z1 and p.z <= z.z2:
			out.append(z.id)
	return out


## zone_contact (event 0x01) for a mover at p (NPC, animal, projectile, spawn probe).
func raise_zone_contact(vm, p: Vector3, obj: WorldObj) -> void:
	if vm == null:
		return
	for zid in event_zones_at(p):
		vm.zone_event(EventVM.Ev.ZONE_CONTACT, zid, obj)


func zones_at(p: Vector3) -> Array[int]:
	var out: Array[int] = []
	for z in zones:
		if p.x >= z.x1 and p.x <= z.x2 and p.z >= z.z1 and p.z <= z.z2:
			out.append(z.id)
	return out


func _add_ground() -> void:
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	var size := bounds.size * Model3D.unit_scale if bounds.size != Vector2.ZERO else Vector2(400, 400)
	plane.size = size * 1.6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.37, 0.31)
	mat.roughness = 1.0
	plane.material = mat
	mi.mesh = plane
	ground.add_child(mi)
	var col := CollisionShape3D.new()
	col.shape = WorldBoundaryShape3D.new()
	ground.add_child(col)
	ground.collision_layer = 1 | GROUND_LAYER
	var c := to_godot([bounds.get_center().x, 0, bounds.get_center().y])
	ground.position = Vector3(c.x, 0, c.z)
	add_child(ground)
