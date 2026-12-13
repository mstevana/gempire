class_name DangerCordon
extends Node3D
## Remake addition: a red-and-transparent hazard band (red diagonal stripes and edge lines, the ground showing
## between the stripes) painted on the ground around every restricted zone that harms the player, so the danger
## can be seen before stepping in (the original shows nothing).
##
## The zones come from the trigger data (not a hard-coded list): a zone_contact / zone_enter / zone_leave
## trigger (events 0x01/0x1A/0x1B) on an event zone (id 100..199) is dangerous if its whole script segment
## (hidden branches included) does any of:
##   - MSG with a "forbidden" warning (INTERDIT / UNTERSAGT / VERBOTEN, French and German data),
##   - ACTOR_START on an NPC's object (a soldier starts hunting),
##   - ACTOR_GOTO on the player's pod (a tractor beam carries the player away),
##   - SET_VAR != 0 on a mine (id 87: contact arms the mines),
##   - STAT_SUB with no STAT_ADD / STAT_SET / yes-no prompt in the segment (a pure drain; the medi-blocs
##     subtract too but refill).
## For zone_leave triggers the danger is outside the rectangle: the band is painted just outside it,
## otherwise just inside. Every .3DW zone record with that id gets its own band (one mesh each, one
## shared material). A band shows while its zone record is enabled: ZONE_OFF (id + 100, event_vm.gd
## _zone_set) hides it and ZONE_ON shows it again; the zone dictionaries are polled every frame.
##
## Hook: main.gd `DangerCordon.build(loader, GameState.world_data)` after the world is dressed.

const WIDTH := 0.7            # metres
const LIFT := 0.02            # metres above the ground (the planets' ground plane is y = 0)
const MINE_ID := 87
const FORBIDDEN_WORDS := ["INTERDIT", "UNTERSAGT", "VERBOTEN"]
const ZONE_EVENTS := [0x01, 0x1A, 0x1B]
const ZONE_LEAVE := 0x1B

static var _material: ShaderMaterial

## One entry per zone record: {zone: Dictionary (the loader's live record), id: int, mesh: MeshInstance3D}
var bands: Array[Dictionary] = []


## Builds the cordons of a loaded world under `loader` and returns the node (null if there are none).
static func build(loader: WorldLoader, entities: Dictionary) -> DangerCordon:
	var danger := hazard_zones(entities, loader.data)
	if danger.is_empty():
		return null
	var node := DangerCordon.new()
	node.name = "DangerCordons"
	var ground := loader.get_node_or_null("Ground") as Node3D
	var y := (ground.position.y if ground else 0.0) + LIFT
	for z in loader.zones:
		var id := int(z.id)
		if not danger.has(id):
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Cordon_%d" % id
		mi.mesh = band_mesh(z, bool(danger[id]), y)
		mi.material_override = material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
		node.bands.append({"zone": z, "id": id, "mesh": mi})
	loader.add_child(node)
	return node


## The zone records' ids whose band is showing (tests).
func shown_ids() -> Array[int]:
	var out: Array[int] = []
	for b in bands:
		if b.mesh.visible:
			out.append(int(b.id))
	return out


func _process(_delta: float) -> void:
	for b in bands:
		b.mesh.visible = int(b.zone.id) == int(b.id)


## Dangerous zone ids of a world -> true when the danger is outside the rectangle (zone_leave trigger).
## `entities` = MONDE{n}{B,E}_entities.json, `world` = MONDE{n}.json (object ids).
static func hazard_zones(entities: Dictionary, world: Dictionary) -> Dictionary:
	var code: PackedByteArray = String(entities.get("script_code_hex", "")).hex_decode()
	var triggers: Array = entities.get("triggers", [])
	var messages: Array = entities.get("messages", [])
	var objects: Array = world.get("objects", [])
	var npc_objs := {}
	for e in entities.get("entities", []):
		npc_objs[int(e.obj_index)] = true
	var player_obj := int(entities.get("player_start", {}).get("obj_index", -1))
	var offsets: Array[int] = []
	for t in triggers:
		offsets.append(int(t.script_offset))
	offsets.sort()
	var out := {}
	for t in triggers:
		var ev := int(t.event_code)
		var zid := int(t.key)
		if ev not in ZONE_EVENTS or zid < 100 or zid >= 200:
			continue
		var start := int(t.script_offset)
		var stop := code.size()
		for o in offsets:
			if o > start:
				stop = o
				break
		if _segment_harms(code, start, stop, messages, objects, npc_objs, player_obj):
			out[zid] = bool(out.get(zid, false)) or ev == ZONE_LEAVE
	return out


static func _segment_harms(code: PackedByteArray, pc: int, stop: int, messages: Array, objects: Array,
		npc_objs: Dictionary, player_obj: int) -> bool:
	var harms := false
	var drains := false
	var refills := false
	while pc < stop and pc < code.size():
		var op := code[pc]
		if not EventVM.OPLEN.has(op):
			break
		var a := pc + 1
		match op:
			0x02:
				var i := code[a]
				var text := String(messages[i]).to_upper() if i < messages.size() else ""
				for w in FORBIDDEN_WORDS:
					if text.contains(w):
						harms = true
			0x1C:
				harms = harms or _targets(code.decode_s16(a), objects, func(idx): return npc_objs.has(idx))
			0x1E:
				harms = harms or _targets(code.decode_s16(a), objects, func(idx): return idx == player_obj)
			0x23:
				if code[a + 2] != 0:
					harms = harms or _targets(code.decode_s16(a), objects,
						func(idx): return idx < objects.size() and int(objects[idx].id) == MINE_ID)
			0x0A:
				drains = true
			0x09, 0x0B, 0x26:
				refills = true
		pc = a + int(EventVM.OPLEN[op])
	return harms or (drains and not refills)


## Script key convention: negative = one object index, positive = every object with that id.
static func _targets(key: int, objects: Array, pred: Callable) -> bool:
	if key < 0:
		return pred.call(-key)
	if key > 0:
		for o in objects:
			if int(o.id) == key and pred.call(int(o.index)):
				return true
	return false


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://shaders/danger_cordon.gdshader")
		_material.set_shader_parameter("band_width", WIDTH)
		# alpha blended: drawn first among the transparent things (lasers, glows stand above the ground)
		_material.render_priority = Material.RENDER_PRIORITY_MIN
	return _material


## A mitred band along the rectangle's border (original units), inside it or just outside it, at height y.
## UV.x runs along the perimeter in metres, UV.y across the band (0 at the zone edge, 1 away from it).
static func band_mesh(z: Dictionary, outside: bool, y: float) -> ArrayMesh:
	var s := Model3D.unit_scale
	# Godot corners: original (x, z) -> (x, -z)
	var x1 := float(z.x1) * s
	var x2 := float(z.x2) * s
	var za := -float(z.z2) * s
	var zb := -float(z.z1) * s
	var w := minf(WIDTH, minf(x2 - x1, zb - za) * 0.25) if not outside else WIDTH
	var edge := [Vector2(x1, za), Vector2(x2, za), Vector2(x2, zb), Vector2(x1, zb)]
	var d := w if outside else -w
	var off := [Vector2(x1 - d, za - d), Vector2(x2 + d, za - d), Vector2(x2 + d, zb + d), Vector2(x1 - d, zb + d)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var u := 0.0
	for i in 4:
		var j := (i + 1) % 4
		var e0: Vector2 = edge[i]
		var e1: Vector2 = edge[j]
		var o0: Vector2 = off[i]
		var o1: Vector2 = off[j]
		var dir := (e1 - e0).normalized()
		var len := e0.distance_to(e1)
		# u of each corner: its projection on the side, so the stripes stay straight across the mitre
		var quad := [[e0, u, 0.0], [e1, u + len, 0.0],
			[o1, u + (o1 - e0).dot(dir), 1.0], [o0, u + (o0 - e0).dot(dir), 1.0]]
		# clockwise seen from above (Godot front faces) for inside and outside bands
		var order := [0, 2, 1, 0, 3, 2] if outside else [0, 1, 2, 0, 2, 3]
		for k in order:
			var p: Vector2 = quad[k][0]
			st.set_uv(Vector2(quad[k][1], quad[k][2]))
			st.add_vertex(Vector3(p.x, y, p.y))
		u += len
	return st.commit()
