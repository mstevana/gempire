extends Node
## End-to-end route check: planet 1 -> 4 -> 2 -> 4 -> ending, through the real game systems
## (dialogue engine, combat and drops, pickups, event scripts, teleporters, inventory carry-over).
## Where the original allows several ways (talk / fight), the talk route is tried first and the
## route actually used is printed. Run: godot --headless --path . res://tests/test_walkthrough.tscn

const MainScene := preload("res://scenes/main.tscn")

var failures := 0
var checks := 0
## A script error that aborts part of the suite runs fewer checks: that fails too.
const MIN_CHECKS := 18
var m  # current main.gd instance


func _ready() -> void:
	GameState.reset_new_game()
	GameState.set_version("B")
	await _planet1()
	await _planet4_first()
	await _planet2()
	await _planet4_second()
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	Music.quit(failures)


# ------------------------------------------------------------------ helpers

func _enter(planet: int) -> void:
	if m:
		m.queue_free()
		await get_tree().process_frame
	m = MainScene.instantiate()
	m.planet = planet
	m.test_mode = true
	m.auto_answer = 1
	add_child(m)
	await get_tree().process_frame
	m.stats.godmode = true


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _has(item: int) -> bool:
	return int(GameState.item(item).in_inventory) != 0


func _npc_holding(item: int) -> Dictionary:
	for n in GameState.npc_table:
		if int(n.item) == item:
			return n
	return {}


func _stand_near(wo: WorldObj, d := 40.0) -> void:
	m.player.global_position = WorldLoader.to_godot(wo.pos + Vector3(d, 0, 0)) + Vector3(0, 0.1, 0)
	await get_tree().physics_frame


## Talks to an NPC like a careful player: each line picks the tone that best calms the NPC
## (lowest A+P after the mood delta), except the topic menu where INFO is asked once calm.
func _talk_for(npc: Dictionary, item: int, conversations := 8) -> bool:
	for c in conversations:
		if _has(item) or not Conversation.can_talk(npc):
			break
		var conv := Conversation.new()
		conv.start(m.dialogue_db, npc)
		var guard := 0
		while not conv.ended and guard < 300:
			guard += 1
			if not conv.waiting_yes_no.is_empty():
				conv.answer_yes_no(true)
			elif conv.is_player_turn():
				conv.choose(_best_tone(conv))
			else:
				conv.npc_turn()
	return _has(item)


func _best_tone(conv: Conversation) -> int:
	if conv.step == 4 and conv.scene in [0, 1] and conv.npc_cell() == 0:
		return 0  # topic menu: INFO, which leads to the clue / gift
	var best := 0
	var best_score := 999
	for b in Conversation.BUTTONS:
		if conv.preview(b) == "":
			continue
		var d: Vector2i = conv.db.mood_delta(conv.group, b, conv.npc.A, conv.npc.P)
		var score := clampi(int(conv.npc.A) + d.x, 0, 10) + clampi(int(conv.npc.P) + d.y, 0, 10)
		if score < best_score:
			best_score = score
			best = b
	return best


## Fight route: shoot the NPC with the best weapon the player carries until it drops the item.
func _kill_for(npc: Dictionary, item: int) -> bool:
	var best_kind := -1
	var best_mult := 0
	for it in GameState.player_items():
		if int(it.holder) == 1:
			var k := int(it.kind)
			var mul: int = m.combat.mult(int(npc.armour_class), k)
			if mul > best_mult:
				best_mult = mul
				best_kind = k
	if best_kind < 0:
		return false
	for i in 200:
		if int(npc.hp) <= 0:
			break
		m.combat.hurt_npc(npc, int(GameState.params.get("damage_base", 5)), best_kind)
	return await _pick_up_dropped(item)


func _pick_up_dropped(item: int) -> bool:
	var it := GameState.item(item)
	var w := int(it.world_obj)
	if w <= 0 or int(it.holder) >= 10:
		return _has(item)
	var drop: WorldObj = m.world.objects[w]
	await _stand_near(drop, 30.0)
	m._on_interact(drop.root)
	return _has(item)


func _obtain(item: int, label: String) -> void:
	var npc := _npc_holding(item)
	var route := "already carried"
	if not _has(item) and not npc.is_empty():
		await _stand_near(m.world.objects[int(npc.obj_index)])
		if await _talk_for(npc, item):
			route = "dialogue with %s (A=%d P=%d)" % [npc.title, npc.A, npc.P]
		elif await _kill_for(npc, item):
			route = "defeated %s, picked up the drop" % npc.title
	_check("%s: get %s via %s" % [label, GameState.item_name(item), route], _has(item))


func _teleport(obj: int, label: String, to: int) -> void:
	var tele: WorldObj = m.world.objects[obj]
	await _stand_near(tele, 30.0)
	m.last_teleport = 0
	m._on_interact(tele.root)
	await _wait(0.5)
	_check("%s: teleporter -> planet %d" % [label, to], m.last_teleport == to)
	GameState.prepare_carry()  # what main.teleport() does before reloading


## Laser-fence pylons close their corners (beams stop 24 units short of a pylon): the player's capsule, cast
## along both diagonals through every pylon, is stopped by the pylon itself (WorldObj.footprint_prism). On
## planet 1 also: the passage of red laser 192 between pylons 187/188 is open once the laser is SOLID_OFF.
func _check_posts(label: String, model: String) -> void:
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.25
	q.shape = cap
	q.collision_mask = WorldLoader.WALL_LAYER
	## obj_index of the first wall hit (-1 if none); walls other than `only` (>= 0) are passed through
	var cast := func(a: Vector3, b: Vector3, only := -1) -> int:
		q.exclude = []
		for tries in 8:
			q.transform = Transform3D(Basis.IDENTITY, WorldLoader.to_godot(a) + Vector3(0, 0.63, 0))
			q.motion = WorldLoader.to_godot(b) - WorldLoader.to_godot(a)
			var r := space.cast_motion(q)
			if r[1] >= 1.0:
				return -1
			q.transform.origin += q.motion * r[1]
			q.motion = Vector3.ZERO
			var info := space.get_rest_info(q)
			var body = instance_from_id(info.collider_id) if info.has("collider_id") else null
			var hit := int(body.get_meta("obj_index", -2)) if body else -2
			if only < 0 or hit == only or not info.has("rid"):
				return hit
			q.exclude = q.exclude + [info.rid]  # another wall crossing the diagonal (a beam running past, a house)
		return -2
	var posts: Array = m.world.objects.filter(func(o): return o.model_name == model and not o.in_store)
	var leaks := []
	for o: WorldObj in posts:
		for dz in [-1.0, 1.0]:
			var hit: int = cast.call(o.pos + Vector3(-45, 0, -45 * dz), o.pos + Vector3(45, 0, 45 * dz), o.index)
			if hit != o.index:
				leaks.append("%d:%d" % [o.index, hit])
	var passage := ""
	if label == "planet 1":
		var red: WorldObj = m.world.objects[192]
		var was := red.solid
		red.solid = false
		red.sync()
		await get_tree().physics_frame
		var hit: int = cast.call(Vector3(0, 0, -830), Vector3(0, 0, -920))
		red.solid = was
		red.sync()
		passage = ", red laser 192 off: passage between 187/188 %s" % ("open" if hit == -1 else "blocked by %d" % hit)
		if hit != -1:
			leaks.append("192 passage")
	_check("%s: %d fence pylons (%s) block both diagonals (leaks: %s)%s" % [label, posts.size(), model.get_basename(), leaks, passage],
		posts.size() > 0 and leaks.is_empty())


# ------------------------------------------------------------------ route

func _planet1() -> void:
	await _enter(1)
	await _check_posts("planet 1", "MURINVIS.3D")
	await _obtain(38, "planet 1")          # Badge de sortie
	await _teleport(348, "planet 1", 4)


func _planet4_first() -> void:
	await _enter(4)
	await _check_posts("planet 4", "MURINVIS.3D")
	_check("planet 4 (visit %d): teleporter terminal present" % GameState.planet4_visits,
		not m.world.objects[124].hidden)
	# The exit badge's guard (armour row 4) only takes needle damage (type 2, x180). No needle gun is
	# obtainable yet, but a needle-spitting animal's shot passing the guard kills it (shots hit NPCs within
	# a 40-unit box). Original rules (03A5): an animal attacks only while the player is within its
	# 180-unit react box and its cooldown is over, with probability (A-1)^2/81 per AI call, and it shoots
	# along its OWN heading (speed 5, 30 ticks, jittered by its random accuracy). So the player stands
	# 50 units behind the guard and waits for a needle animal that walks toward the guard; one that walks
	# past (or away) is let go and the next one is tried. Stats, gait, aggression are the race's own.
	var guard := _npc_holding(10)
	var gwo: WorldObj = m.world.objects[int(guard.obj_index)]
	# the matrix as 1585:1EC9 applies it (row = NPC byte +5, column = type - 1): only needles hurt him,
	# and an active shock shield (row 1) zeroes his own missiles (type 11), as 1585:1D3F applies it
	var immune := true
	for dt in range(1, 15):
		if dt != 2 and m.combat.mult(int(guard.armour_class), dt) != 0:
			immune = false
	_check("badge guard: only needles hurt him (x%d); the shock shield stops his missiles (x%d)"
			% [m.combat.mult(int(guard.armour_class), 2), m.combat.mult(1, int(guard.weapon_type))],
		immune and m.combat.mult(int(guard.armour_class), 2) * int(GameState.params.damage_base) > int(guard.hp)
			and m.combat.mult(1, int(guard.weapon_type)) == 0)
	var needle: Array = []
	for v in GameState.world_data.animal_variants_e:
		for r in GameState.world_data.animal_races_g:
			if int(r.race_obj) == int(v.part1_obj) and int(r.attack_kind) == 2:
				needle.append(v)
	_check("planet 4 has a needle-spitting animal race (%d variants)" % needle.size(), not needle.is_empty())
	# a line through the guard with no wall between the animal's start and the player
	var u := Vector3.RIGHT
	for k in 16:
		var dir := Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0))
		if not m.combat.blocked(gwo.pos - dir * 130.0, gwo.pos + dir * 60.0):
			u = dir
			break
	var attempts := 0
	var t := 0.0
	while int(guard.hp) > 0 and attempts < 12:
		attempts += 1
		var start: Vector3 = gwo.pos - u * 120.0
		var a: Dictionary = m.animals._spawn_at(start, needle[randi() % needle.size()])
		a.yaw = AnimalSystem.yaw_to(u)  # this one happens to be heading for the guard
		a.heading = a.yaw
		a.proxy.m = WorldLoader.yaw_basis(a.yaw)
		m.player.global_position = WorldLoader.to_godot(gwo.pos + u * 50.0) + Vector3(0, 0.1, 0)
		m.player.look_at(Vector3(WorldLoader.to_godot(start).x, m.player.global_position.y, WorldLoader.to_godot(start).z), Vector3.UP)
		var t0 := t
		while int(guard.hp) > 0 and t - t0 < 15.0 and m.animals.animals.has(a) and not a.dead 				and (a.proxy.pos - gwo.pos).dot(u) < 30.0:
			await _wait(0.25)
			t += 0.25
		if int(guard.hp) > 0 and m.animals.animals.has(a):
			m.animals._remove(a)  # walked past or away: try the next one
	_check("a needle animal's shot kills the badge guard (hp %d, lure %d, %.1f s)" % [guard.hp, attempts, t], int(guard.hp) <= 0)
	_check("planet 4: pick up the dropped exit badge", await _pick_up_dropped(10))
	await _teleport(124, "planet 4", 2)


func _planet2() -> void:
	await _enter(2)
	await _check_posts("planet 2", "MURM2.3D")
	await _obtain(48, "planet 2")          # Psycho
	await _obtain(21, "planet 2")          # Badge de sortie
	await _teleport(491, "planet 2", 4)


func _planet4_second() -> void:
	await _enter(4)
	_check("planet 4 (visit %d): terminal and cave removed" % GameState.planet4_visits,
		m.world.objects[124].hidden and m.world.objects[228].hidden)
	var psycho: Dictionary = {}
	for it in GameState.player_items():
		if int(it.kind) == 3:
			psycho = it
	_check("Psycho carried in and bound to object id 806 (id %d)" % int(psycho.get("obj_id", 0)),
		not psycho.is_empty() and int(psycho.obj_id) == 806)
	# switching the Psycho on (arming it in the tool hand) releases the Malkout (trigger T2)
	var mk: WorldObj = m.world.objects[173]
	var p0 := mk.pos
	while GameState.hand.tool != int(psycho.index):
		m._cycle_hand("tool")
	m._toggle_arm("tool")  # arming the tool fires "switched on" (84) (07A4:0816)
	await _wait(1.0)
	_check("switching the Psycho on brings the Malkout into the world (moved %.0f units)" % mk.pos.distance_to(p0),
		not mk.in_store and mk.pos.distance_to(p0) > 100)
	# use it on the Malkout -> T75 -> SPECIAL 3 (end of game)
	await _stand_near(mk, 60.0)
	m._on_use(mk.root)
	await _wait(0.5)
	_check("using the Psycho on the Malkout ends the game", m._ending)


func _check(what: String, ok: bool) -> void:
	checks += 1
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1
