class_name Rooms
extends RefCounted
## House interiors ("rooms", list A of the .DAT, `collision_box_ids` in the entities JSON). Decoded from
## 20C2:06AC (boxes), 20C2:045C / 031E (room byte), 20C2:02DB (list B), 20C2:0AE7 (player's room) and
## 1585:0F13..0F44 (NPC fire gate); see reveng ge/docs/audit_world.md M9.
##
## A room is the world-space XZ bounding box of a list-A object (every vertex rotated by its matrix, plus
## its position), stored in quarter units (>> 2). An object's room byte is the first room (k + 1) whose
## visible owner's box contains it, 0 outside; the owner house itself is 0. List-B objects are 0xFF
## ("everywhere"). Bytes are set at load, then only for NPCs (every AI tick) and items dropped by NPCs.
##
## Uses: an NPC fires only if its byte is 0xFF or equals the player's room + 1; the original draws only the
## player's room (outside: bytes 0/0xFF; inside room r: its owner, 0xFF and r + 1) and "player near" (97),
## sound sources and hit sounds need the object to have been drawn. The remake keeps drawing everything
## (the remade houses have windows) but applies the same `drawn()` rule to event 97.

const EVERYWHERE := 0xFF

var boxes: Array = []   # {x1, z1, x2, z2 (quarter units, inclusive), owner: WorldObj}


func build(objects: Array[WorldObj], list_a: Array, list_b: Array) -> void:
	boxes.clear()
	for id in list_a:
		for wo in objects:
			if wo.id == int(id) and wo.model != null and not wo.model.vertices.is_empty():
				boxes.append(_box(wo))
	for wo in objects:
		if not wo.hidden:
			wo.room = room_of(wo)
	var everywhere := list_b.map(func(x): return int(x))  # JSON numbers are floats: 5 in [5.0] is false
	for wo in objects:
		if wo.id in everywhere:
			wo.room = EVERYWHERE


static func _box(wo: WorldObj) -> Dictionary:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in wo.model.vertices:
		# Model3D keeps vertices in Godot axes (y, z negated); the original rotates its own (x, y, z)
		var r: Vector3 = (wo.m * Vector3(v.x, -v.y, -v.z)).floor()
		lo = Vector2(minf(lo.x, r.x), minf(lo.y, r.z))
		hi = Vector2(maxf(hi.x, r.x), maxf(hi.y, r.z))
	return {"x1": floori((lo.x + wo.pos.x) / 4.0), "z1": floori((lo.y + wo.pos.z) / 4.0),
		"x2": floori((hi.x + wo.pos.x) / 4.0), "z2": floori((hi.y + wo.pos.z) / 4.0), "owner": wo}


## Room byte for an object at its current position (20C2:045C).
func room_of(wo: WorldObj) -> int:
	var px := floori(wo.pos.x / 4.0)
	var pz := floori(wo.pos.z / 4.0)
	for k in boxes.size():
		var b: Dictionary = boxes[k]
		if b.owner == wo:
			return 0
		if not b.owner.hidden and px >= b.x1 and px <= b.x2 and pz >= b.z1 and pz <= b.z2:
			return k + 1
	return 0


## Recomputes an object's byte, like the original does for NPCs and dropped items (hidden: unchanged).
func update(wo: WorldObj) -> void:
	if not wo.hidden and wo.room != EVERYWHERE:
		wo.room = room_of(wo)


## The player's room index (0-based), or -1 outside (20C2:0AE7, no owner exclusion).
func player_room(p: Vector3) -> int:
	var px := floori(p.x / 4.0)
	var pz := floori(p.z / 4.0)
	for k in boxes.size():
		var b: Dictionary = boxes[k]
		if not b.owner.hidden and px >= b.x1 and px <= b.x2 and pz >= b.z1 and pz <= b.z2:
			return k
	return -1


## Would the original draw this object with the player in room `proom` (2877 room filter)?
func drawn(wo: WorldObj, proom: int) -> bool:
	if proom < 0:
		return wo.room == 0 or wo.room == EVERYWHERE
	return wo == boxes[proom].owner or wo.room == EVERYWHERE or wo.room == proom + 1


## NPC fire gate (1585:0F13..0F44): same room as the player, or tagged "everywhere".
static func can_fire(wo: WorldObj, proom: int) -> bool:
	return wo.room == EVERYWHERE or wo.room == proom + 1
