extends Node
## Headless checks of NPC AI, combat and animals on the real planet data.
## Run: godot --headless --path . res://tests/test_ai.tscn

const MainScene := preload("res://scenes/main.tscn")

var failures := 0
var checks := 0
## A script error that aborts part of the suite runs fewer checks: that fails too.
const MIN_CHECKS := 94


func _ready() -> void:
	GameState.set_language("fr")  # the detector lookups below use the French item names
	await _npcs()
	await _animals()
	await _breeding()
	await _animal_asm()
	await _radar()
	await _radar_shapes()
	await _explosions()
	await _shot_fx()
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	Music.quit(failures)


func _spawn(planet: int) -> Node:
	var m := MainScene.instantiate()
	m.planet = planet
	m.test_mode = true
	m.auto_answer = 1
	add_child(m)
	await get_tree().process_frame
	m.stats.godmode = true
	return m


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Puts the player `d` original units from object `wo`, on the first side (+x first) with no wall or
## fence in between.
## `escape` > 0 also wants that many units clear on the far side (room for a fleeing NPC).
func _player_near(m, wo: WorldObj, d: float, escape := 0.0) -> void:
	var off := Vector3(d, 0, 0)
	for k in 16:
		var o := Vector3(d, 0, 0).rotated(Vector3.UP, k * PI / 8.0)
		if not m.combat.blocked(wo.pos, wo.pos + o) 				and (escape <= 0.0 or not m.combat.blocked(wo.pos, wo.pos - o.normalized() * escape)):
			off = o
			break
	m.player.global_position = WorldLoader.to_godot(wo.pos + off) + Vector3(0, 0.1, 0)


func _armed_npc(m) -> Dictionary:
	for npc in GameState.npc_table:
		if int(npc.weapon_type) > 0 and int(npc.hp) > 0 and int(npc.move_speed) > 0:
			return npc
	return {}


func _npcs() -> void:
	var m = await _spawn(1)
	var npc := _armed_npc(m)
	var wo: WorldObj = m.world.objects[int(npc.obj_index)]

	# hunt + shoot; N5: NPC shots fly 6 units per tick (range 30 ticks)
	npc.A = 10
	npc.P = 0
	npc.aim_tolerance = 127  # (a signed byte) don't depend on the exact facing for this test
	_player_near(m, wo, 120)
	m.stats.godmode = false
	var life0: int = m.stats.life
	var steps := {}
	for i in 45:
		await get_tree().create_timer(0.07).timeout
		for p in m.combat.projectiles:
			if p.shooter is Dictionary and p.shooter == npc:
				steps[p.step] = true
	_check("A=10: NPC hunts (state %d) and its shots hurt the player (life %d -> %d)" % [npc.ai_state, life0, m.stats.life],
		int(npc.ai_state) >= 1 and int(npc.ai_state) < 20 and m.stats.life < life0)
	# N5 / W-minor: forward x 6 >> 14, floored (1585:0F70): whole units, 4.2..7.1 per tick
	var floored := not steps.is_empty()
	for s in steps:
		floored = floored and s.x == floorf(s.x) and s.z == floorf(s.z) and s.length() > 4.2 and s.length() < 7.1
	_check("N5: NPC shots move %s units per tick (6 x forward >> 14), range %d ticks" % [steps.keys(), CombatSystem.PROJ_TTL],
		floored and CombatSystem.PROJ_TTL == 30)
	_check("an NPC shot in view plays sound 11 at 3000 Hz (1585:0F68)", m.sound_log.has([11, 3000]))
	m.stats.godmode = true
	# N8: hunting is permanent (nothing writes the state back to 0)
	npc.A = 0
	_player_near(m, wo, 200)
	await _wait(0.5)
	_check("N8: a hunter keeps hunting with A=0 and the player out of sight (state %d)" % npc.ai_state,
		int(npc.ai_state) >= 1 and int(npc.ai_state) < 20)

	# flee: from outside the 50-unit box the NPC opens the gap
	npc.A = 0
	npc.P = 10
	npc.ai_state = 0
	m.world.place(wo, wo.init_pos)
	_player_near(m, wo, 120, 150)
	await get_tree().physics_frame
	var d0 := CombatSystem._xz(wo.pos, WorldLoader.to_original(m.player.global_position))
	# up to 10 s: the flee turns away from walls and fences on the way (each turn takes up to 18 ticks)
	# the farthest it got: bouncing off the compound's fences, it may later turn back towards the player
	var d1 := d0
	for i in 50:
		await _wait(0.2)
		d1 = maxf(d1, CombatSystem._xz(wo.pos, WorldLoader.to_original(m.player.global_position)))
		if d1 > d0 + 25.0:
			break
	_check("P=10: NPC flees (state %d, distance %.0f -> %.0f)" % [npc.ai_state, d0, d1],
		int(npc.ai_state) >= 20 and d1 > d0 + 10.0)  # floored steps (m*speed >> 14) and the axis-biased aim make the escape wobble: 138..158 seen

	# stun gun (kind 9): the stun adds up
	npc.P = 0
	npc.ai_state = 0
	var st0 := int(npc.stun)
	m.combat.hurt_npc(npc, 0, 9)
	_check("stun gun paralyses the NPC (%d -> %d ticks)" % [st0, int(npc.stun)], int(npc.stun) >= st0 + 90)

	# N8: stunning a patrolling NPC suspends its path; on release the saved orientation comes back
	var walker: Dictionary = {}
	for n in GameState.npc_table:
		var b: WorldObj = m.world.objects[int(n.obj_index)]
		if n != npc and int(n.hp) > 0 and not b.in_store and not n.engaged and m.combat.mult(int(n.armour_class), 9) != 0 \
				and m.actors.actors_of(b).any(func(a): return a.running):
			walker = n
			break
	var wb: WorldObj = m.world.objects[int(walker.obj_index)]
	# out of its sight box (180) but inside the view range (225) where NPCs are processed
	m.player.global_position = WorldLoader.to_godot(wb.pos + Vector3(205, 0, 0)) + Vector3(0, 0.1, 0)
	m.combat.hurt_npc(walker, 0, 9, 0, false)
	await _wait(0.3)
	var p1: Vector3 = wb.pos
	var s: Array = walker.saved_m
	var m0 := Basis(Vector3(s[0], s[1], s[2]), Vector3(s[3], s[4], s[5]), Vector3(s[6], s[7], s[8])) if s.size() == 9 else Basis()
	await _wait(1.0)
	var held: bool = wb.pos == p1 and m.actors.is_disabled(wb) and walker.engaged
	# release on hand-driven AI ticks and look at once: once enabled, the patrol script (and any spin it
	# kept while suspended) turns the body again on its next actor tick, so a real-time wait races it
	m.npc_ai.set_process(false)
	walker.stun = 1
	m.npc_ai.tick()  # the last stun tick
	m.npc_ai.tick()  # out of sight, engaged: released (1585:068A..0722)
	m.npc_ai.set_process(true)
	_check("N8: a stunned patrol stops (path suspended: %s), resumes on release with its saved orientation (%s)" % [held,
			wb.m.is_equal_approx(m0)],
		held and not walker.engaged and not m.actors.is_disabled(wb) and wb.m.is_equal_approx(m0))

	# N3: death drops the carried item, and the death event runs while the body still has id 88, so the
	# id-88 death handler (T84: FX 99/9/1/12/11) shrinks it
	var carrier: Dictionary = {}
	for n in GameState.npc_table:
		if int(n.item) != GameState.NO_ITEM and int(n.hp) > 0 and int(GameState.item(int(n.item)).world_obj) > 0:
			carrier = n
			break
	var item_i := int(carrier.item)
	var it := GameState.item(item_i)
	var cwo: WorldObj = m.world.objects[int(carrier.obj_index)]
	_player_near(m, cwo, 40)  # close: it may stand inside a house (only drawn from the same room)
	await _wait(0.15)  # the player's room byte follows on the next game tick
	var drawn: bool = m.is_drawn(cwo)
	m.sound_log.clear()
	for k in 20:
		m.combat.hurt_npc(carrier, 50, 12)
	_check("NPC in view (%s, room %d, player room %d, d %s): hit sound 3 at 4500 Hz (1585:1F80), death sound 3 at 3500 Hz (1585:206D): %s" % [drawn,
			cwo.room, m.player_room, cwo.pos - WorldLoader.to_original(m.player.global_position), m.sound_log],drawn and m.sound_log.has([3, 4500]) and m.sound_log.has([3, 3500]))
	var drop: WorldObj = m.world.objects[int(it.world_obj)]
	_check("killed NPC (%s) drops %s on its body, its +0xB flag cleared (1585:2132)" % [carrier.title, it.name],
		int(carrier.hp) == 0 and int(it.holder) < 10 and drop.distance_to(cwo.pos) < 1.0 and not drop.in_store
		and int(it.in_inventory) == 0)
	_check("N3: death event before the id is cleared: id-88 handler ran (fx %x), id now %d, no creature box" % [cwo.fx, cwo.id],
		(cwo.fx & (1 << 11)) != 0 and cwo.id == 0 and cwo.creature_box.disabled)
	_check("N14: no laser-fence shock (fences are plain walls)", not m.combat.has_method("_fences"))
	m.queue_free()
	await get_tree().process_frame
	await _turrets()
	await _combat_order()


## N13: planet 2 laser turrets fire at once on entering, along yaw - 34°, 5 units per tick, reload 8
## (the counter is the object's var byte).
func _turrets() -> void:
	var m = await _spawn(2)
	var zone: Dictionary = {}
	for z in m.world.zones:
		if z.id >= 300 and z.id < 1000 and z.id - 300 != 460:  # 460 = the spinning LOSANGE
			zone = z
			break
	var t: WorldObj = m.world.objects[zone.id - 300]
	t.hidden = false
	t.in_store = false
	t.var_byte = 0
	var c := Vector3((zone.x1 + zone.x2) / 2.0, 0, (zone.z1 + zone.z2) / 2.0)
	m.player.global_position = WorldLoader.to_godot(c) + Vector3(0, 0.1, 0)
	await get_tree().physics_frame
	# W10/M4: the turret is part of the player's movement routine: not while resting or tractor-locked
	# (driven by hand through main's player tick; nothing else runs in between)
	var body: WorldObj = m.player_obj()
	t.var_byte = 0
	m.combat.projectiles.clear()
	m.set("_zone_p", c)  # the zone loop tests the pre-move position
	m.stats.resting = true
	m._game_tick(c, body)
	var rest_quiet: bool = m.combat.projectiles.is_empty() and t.var_byte == 0
	m.stats.resting = false
	m._locked_body = body
	m._game_tick(c, body)
	var lock_quiet: bool = m.combat.projectiles.is_empty() and t.var_byte == 0
	m._locked_body = null
	_check("W10: no turret while resting (%s) or tractor-locked (%s)" % [rest_quiet, lock_quiet], rest_quiet and lock_quiet)
	m._game_tick(c, body)
	var ok: bool = m.combat.projectiles.size() == 1
	var step := Vector3.ZERO
	if ok:
		step = m.combat.projectiles[0].step
	var want := CombatSystem.heading_step(CombatSystem.turret_yaw(t) - 34.0, 5)
	_check("N13: turret %d fires on the first player tick (%s), step %s = (sin, cos)(yaw %.0f - 34) x 5 >> 14 %s, counter %d" % [
			t.index, ok, step, CombatSystem.turret_yaw(t), want, t.var_byte],
		ok and step == want and t.var_byte == 8)
	m.queue_free()
	await get_tree().process_frame


## W6 aim search, floored step vectors, projectile pool and boxes, NPC AI before projectiles, mines,
## room bytes, needle aim x2, hit freeze (planet 1). Each block runs synchronously between frames.
func _combat_order() -> void:
	# floored vectors: forward x speed >> 14 (1585:0764, 0F70)
	var s0 := CombatSystem.heading_step(0, 6)
	var sp := CombatSystem.heading_step(10, 6)
	var sn := CombatSystem.heading_step(-10, 6)
	_check("floored step vectors: 0° %s, +10° %s, -10° %s (want (0,6), (1,5), (-2,5))" % [s0, sp, sn],
		s0 == Vector3(0, 0, 6) and sp == Vector3(1, 0, 5) and sn == Vector3(-2, 0, 5))
	# W6: 5° L1 search on an L1-radius circle (dx, dz = NPC - player): due +x -> 90; (100, 50) -> 70 (atan2
	# 63.4); (100, 100) -> 30 (atan2 45: the 300° / 330° candidates tie, the first wins)
	var h1 := posmod(NpcAI.aim_heading(-100, 0), 360)
	var h2 := posmod(NpcAI.aim_heading(-100, -50), 360)
	var h3 := posmod(NpcAI.aim_heading(-100, -100), 360)
	_check("W6: aim search headings %d / %d / %d (want 90 / 70 / 30)" % [h1, h2, h3], h1 == 90 and h2 == 70 and h3 == 30)

	var m = await _spawn(1)
	var npc := _armed_npc(m)
	var wo: WorldObj = m.world.objects[int(npc.obj_index)]
	await get_tree().physics_frame
	# NPC AI then projectiles in the same tick (1B7D:02E3/02E8): the shot fired this tick has already moved
	_player_near(m, wo, 120)
	await get_tree().physics_frame
	var pp := WorldLoader.to_original(m.player.global_position)
	var hd := posmod(NpcAI.aim_heading(wo.pos.x - pp.x, wo.pos.z - pp.z), 360)
	m.npc_ai._engage(npc, wo)
	npc.yaw = hd
	wo.m = WorldLoader.yaw_basis(hd)
	npc.ai_state = 1
	npc.A = 10
	npc.cool = 0
	npc.stun = 0
	npc.aim_tolerance = 127
	m.player_room = m.rooms.player_room(pp)
	m.combat.projectiles.clear()
	m._env_tick()
	var mine: Array = m.combat.projectiles.filter(func(p): return p.shooter is Dictionary and p.shooter == npc)
	_check("NPC AI before projectiles: the new shot moved in its first tick (%d shots, ttl %s)" % [mine.size(),
			mine[0].ttl if mine.size() > 0 else "-"],
		mine.size() == 1 and int(mine[0].ttl) == CombatSystem.PROJ_TTL - 1 and mine[0].pos == mine[0].prev + mine[0].step)
	m.combat.projectiles.clear()

	# the pool: the 20th shot drops the lowest-TTL one at once, the last moves into its slot (1585:1B63)
	var far := wo.pos + Vector3(5000, 0, 5000)
	for k in 19:
		m.combat.fire(far, Vector3.ZERO, 12, 0, "turret")
		m.combat.projectiles[k].ttl = 3 if k == 5 else 10 + k
	var last: Dictionary = m.combat.projectiles[18]
	m.combat.fire(far, Vector3.ZERO, 12, 0, "turret")
	var ttls: Array = m.combat.projectiles.map(func(p): return int(p.ttl))
	_check("full pool: the 20th shot drops the lowest TTL at once and takes its slot (%d shots, slot 5 ttl %d)" % [ttls.size(), ttls[5]],
		ttls.size() == 19 and not ttls.has(3) and ttls[5] == CombatSystem.PROJ_TTL and m.combat.projectiles[18] == last)
	m.combat.projectiles.clear()

	# one shot hits every NPC in its box (no break, 1585:143B..165F)
	var others: Array = GameState.npc_table.filter(func(n): return n != npc and int(n.hp) > 2)
	var b1: Dictionary = others[0]
	var b2: Dictionary = others[1]
	var w1: WorldObj = m.world.objects[int(b1.obj_index)]
	var w2: WorldObj = m.world.objects[int(b2.obj_index)]
	var keep1 := w1.pos
	var keep2 := w2.pos
	w1.pos = wo.pos + Vector3(2000, 0, 0)
	w2.pos = w1.pos + Vector3(20, 0, 0)
	var hp1 := int(b1.hp)
	var hp2 := int(b2.hp)
	var at := w1.pos + Vector3(10, 0, 0)
	at.y = w1.pos.y
	m.combat.fire(at - Vector3(1, 0, 0), Vector3(1, 0, 0), -1, 1, "turret")
	m.combat.tick()
	_check("one shot hits both NPCs in its box (hp %d -> %d, %d -> %d)" % [hp1, int(b1.hp), hp2, int(b2.hp)],
		int(b1.hp) < hp1 and int(b2.hp) < hp2 and m.combat.projectiles.is_empty())
	w1.pos = keep1
	w2.pos = keep2

	# mines: an NPC only in its AI pass after the stun check (1585:0386); the player only outside the rest
	# loop (1B7D:1D31)
	var fake := WorldObj.new()
	fake.index = AnimalSystem.PROXY_INDEX
	fake.id = 0
	fake.var_byte = 1
	m.combat.mines.append(fake)
	var victim: Dictionary = {}
	for n in GameState.npc_table:
		if int(n.hp) > 20 and m.combat.mult(int(n.armour_class), 8) != 0 and not m.world.objects[int(n.obj_index)].in_store:
			victim = n
			break
	var vw: WorldObj = m.world.objects[int(victim.obj_index)]
	_player_near(m, vw, 150)
	await get_tree().physics_frame
	fake.pos = vw.pos
	m.npc_ai.set_process(false)
	var vhp := int(victim.hp)
	victim.stun = 5
	m.npc_ai.tick()
	var stunned_safe: bool = int(victim.hp) == vhp
	victim.stun = 0
	m.npc_ai.tick()
	_check("NPC mine: none while stunned (%s), then hit in its AI pass (hp %d -> %d)" % [stunned_safe, vhp, int(victim.hp)],
		stunned_safe and int(victim.hp) < vhp)
	# a mine that kills the NPC doesn't end its pass (1585:03A9 -> 03AC): the rest runs on the fresh corpse,
	# with the regen guarded by hp != 0 (1585:0406)
	victim.hp = 1
	victim.ai_state = 5
	victim.regen_rate = 18
	fake.pos = vw.pos
	m.npc_ai.tick()
	_check("NPC killed by a mine: its AI pass goes on (state 5 -> %d), no regen on the corpse (hp %d)" % [
			int(victim.ai_state), int(victim.hp)],
		int(victim.hp) == 0 and int(victim.ai_state) in [4, 10])
	m.npc_ai.set_process(true)
	var me := WorldLoader.to_original(m.player.global_position)
	fake.pos = me
	m._hit_freeze = 0.0
	m.stats.resting = true
	m._game_tick(me, m.player_obj())
	var rest_safe: bool = m._hit_freeze == 0.0
	m.stats.resting = false
	m._game_tick(me, m.player_obj())
	_check("player mine: not while resting (%s), then it goes off and the hit freezes the game %.3f s (1585:1E4A)" % [
			rest_safe, m._hit_freeze], rest_safe and m._hit_freeze > 0.08)
	m.combat.mines.erase(fake)

	# room bytes of every living NPC each tick, processed or not (1585:10F3)
	var remote: Dictionary = {}
	for n in GameState.npc_table:
		var nw: WorldObj = m.world.objects[int(n.obj_index)]
		if int(n.hp) > 0 and not nw.hidden and nw.room != Rooms.EVERYWHERE and nw.distance_to(me) > 2.0 * ViewRange.current:
			remote = n
			break
	var rw: WorldObj = m.world.objects[int(remote.obj_index)] if not remote.is_empty() else null
	if rw:
		rw.room = -77
		m.npc_ai.tick()
	_check("an out-of-range NPC's room byte is refreshed too (%s)" % (rw.room if rw else "none"), rw != null and rw.room != -77)

	# needle aim x2 is a byte: 64 -> 128, read signed (-128) by the fire gate (1585:1FD7, 0EE8)
	var needle: Dictionary = {}
	for n in GameState.npc_table:
		if int(n.hp) > 20 and m.combat.mult(int(n.armour_class), 2) != 0:
			needle = n
			break
	needle.aim_tolerance = 64
	m.combat.hurt_npc(needle, 0, 2, 4, false)
	var tol0 := int(needle.aim_tolerance)
	m.combat.hurt_npc(needle, 0, 2, 4, false)
	_check("needle aim x2 wraps as a byte (64 -> %d -> %d)" % [tol0, int(needle.aim_tolerance)],
		tol0 == 128 and int(needle.aim_tolerance) == 0)
	m.queue_free()
	await get_tree().process_frame


## An animal of variant v at `off` original units from the player; the random spawner is stopped.
func _fresh_animals(m) -> void:
	m.animals.spawning = false
	for a in m.animals.animals.duplicate():
		m.animals._remove(a)
	for e in m.animals.eggs.duplicate():  # the slots' egg counters and egg objects
		m.animals._remove_egg(e)


func _in_front(m, d: float) -> Vector3:
	var g: Vector3 = m.player.global_position - m.player.global_basis.z * d * Model3D.unit_scale
	var o := WorldLoader.to_original(g)
	return Vector3(o.x, 0, o.z)


func _animals() -> void:
	var m = await _spawn(4)
	_fresh_animals(m)
	var v: Dictionary = GameState.world_data.animal_variants_e[0]
	var me := WorldLoader.to_original(m.player.global_position)
	var a: Dictionary = m.animals._spawn_at(me + Vector3(150, 0, 0), v)
	_check("planet 4 animal assembled from %s" % ", ".join(v.models), a.proxy.visual.mesh != null)
	# N6: random stats from the spawn code
	var in_range := func(x): return x >= 2 and x <= 12
	_check("N6: stats acc %d / dmg %d / third %d in 2..12, hp %d = 6 x sum, spawn age %d" % [a.acc, a.dmg, a.third, a.hp, a.age],
		in_range.call(a.acc) and in_range.call(a.dmg) and in_range.call(a.third)
		and a.hp == 6 * (a.acc + a.dmg + a.third) and a.hp_max == a.hp and a.age == 30)

	# feeding: a thrown steak within reach calms it (speed 0 keeps it next to the steak)
	a.speed = 0
	a.aggression = 8
	a.mood = 5
	var ag := WorldLoader.to_godot(a.proxy.pos)
	m.player.look_at(Vector3(ag.x, m.player.global_position.y, ag.z), Vector3.UP)  # in view: its sounds play
	m.sound_log.clear()
	m.animals.drop_steak(a.proxy.pos + Vector3(10, 0, 0), true)
	for i in 40:
		if m.animals.steaks.is_empty():
			break
		await _wait(0.1)
	_check("thrown steak eaten: aggression 8 -> %d, mood 5 -> %d" % [a.aggression, a.mood],
		a.aggression == 4 and a.mood == 15)
	_check("eating in view plays sound 9 at 5500 Hz (03A5:13C5)", m.sound_log.has([9, 5500]))

	# N7: animals shoot along their own orientation (accuracy 12 = no jitter), speed 5, damage = +4
	a.acc = 12
	a.yaw = 30.0
	a.proxy.m = WorldLoader.yaw_basis(30.0)
	m.combat.projectiles.clear()
	m.animals._shoot(a)
	var shot: Dictionary = m.combat.projectiles[0] if m.combat.projectiles.size() == 1 else {}
	# the per-tick vector is floored: -(14188·5 >> 14), 8192·5 >> 14 = (-4, 2) at yaw 30 (03A5:1CEA..1D4F)
	_check("N7: shot along its own heading %s (want (-4, 0, 2)), type %d, damage %d" % [shot.get("step", Vector3.ZERO),
			int(shot.get("dtype", 0)), int(shot.get("amount", 0))],
		not shot.is_empty() and shot.step == Vector3(-4, 0, 2)
		and int(shot.dtype) == int(a.attack) and int(shot.amount) == int(a.dmg))
	# accuracy 2: jittered by up to +-10000/16384 per component
	a.acc = 2
	var spread := 0.0
	m.sound_log.clear()
	for i in 20:
		m.combat.projectiles.clear()
		m.animals._shoot(a)
		spread = maxf(spread, m.combat.projectiles[0].step.distance_to(AnimalSystem.dir_of(30.0) * 5.0))
	# per component at most 10000·5/16384 + 1 (the floor) = 4.05, so up to 5.73 on the diagonal
	_check("N6: accuracy 2 jitters the shot (max deviation %.2f units/tick)" % spread, spread > 0.3 and spread < 5.8)
	var cries: int = m.sound_log.count([15, 0])
	_check("animal attack cry in view: sound 15 on random(10) > 3 (03A5:1CAD), %d of 20" % cries, cries >= 3 and cries < 20)
	m.combat.projectiles.clear()
	# "Attak" tests only aggression != 0 (03A5:1C4A), not the attack type: aggression 10 always passes the
	# random(81) < 81 roll, so even an attack type 0 fires
	var attack0 := int(a.attack)
	var gait0 := int(a.gait)
	a.attack = 0
	a.aggression = 10
	a.gait = 4
	for k in ["cool", "imob", "paral"]:
		a[k] = 0
	m.animals._ai(a, a.proxy.pos + Vector3(100, 0, 0))
	_check("Attak with attack type 0 and aggression 10 shoots (%d shots, cooldown %d)" % [m.combat.projectiles.size(), a.cool],
		m.combat.projectiles.size() == 1 and int(a.cool) == int(GameState.params.get("animal_state_timer", 30)))
	a.attack = attack0
	a.gait = gait0
	m.combat.projectiles.clear()

	# hunting: kill -> the death FX runs out -> steak -> pick it up
	m.animals.hurt(a, 10000, 12, true)
	_check("animal dies", a.dead)
	for i in 120:
		if not m.animals.animals.has(a):
			break
		await _wait(0.1)
	_check("dead animal became a steak (%d on the ground)" % m.animals.steaks.size(), m.animals.steaks.size() == 1 and not m.animals.animals.has(a))
	var steak: Dictionary = m.animals.steaks[0]
	m.player.global_position = WorldLoader.to_godot(steak.pos) + Vector3(0, 0.1, 0.5)
	m._on_interact(steak.node)
	var held := GameState.player_items().filter(func(i): return int(i.kind) == 21 and int(i.world_obj) == 0)
	_check("steak picked up as a meat item", held.size() == 1 and m.animals.steaks.is_empty())
	# zig-zag gait: same speed rhythm, displacement scaled by ZIGZAG_SCALE (peak 25 x 0.3 = 7.5 units per call)
	var zz: Dictionary = m.animals._spawn_at(me + Vector3(0, 0, 300), v)
	zz.gait = 1
	zz.speed = 5
	var peak := 0.0
	for i in 40:
		var p0: Vector3 = zz.proxy.pos
		zz.imob = 0
		m.animals._ai(zz, p0 + Vector3(0, 0, 260))  # in view range, out of react range
		peak = maxf(peak, Vector2(zz.proxy.pos.x - p0.x, zz.proxy.pos.z - p0.z).length())
	_check("zig-zag gait peaks at %.1f units per call (<= 8, the player walks ~4)" % peak, peak > 3.0 and peak <= 8.0)
	m.queue_free()
	await get_tree().process_frame
	await _fences()
	await _animal_rules()


## Laser-fence beams hang at 0.94 m: the mover wall test must still see them (they are grid walls).
func _fences() -> void:
	var m = await _spawn(1)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var n := 0
	var ok := 0
	for wo in m.world.objects:
		if wo.model_name.begins_with("FILASER") and wo.solid and not wo.in_store:
			var across: Vector3 = wo.m * Vector3(0, 0, 1)  # the beam runs along its local x
			across = Vector3(across.x, 0, across.z).normalized() * 30.0
			n += 1
			if m.combat.blocked(wo.pos - across, wo.pos + across):
				ok += 1
	_check("fence beams block movers and animals (%d / %d)" % [ok, n], n > 0 and ok == n)
	# LIEN chain fences: their ground line is a grid wall (y1 * y2 = 0, 1F65:02D0), drawn flat on the ground
	n = 0
	ok = 0
	for wo in m.world.objects:
		if wo.model_name == "LIEN.3D" and wo.solid and not wo.in_store:
			var across: Vector3 = wo.m * Vector3(0, 0, 1)  # the chain runs along its local x
			across = Vector3(across.x, 0, across.z).normalized() * 30.0
			n += 1
			if m.combat.blocked(wo.pos - across, wo.pos + across):
				ok += 1
	_check("LIEN chain fences block movers (%d / %d)" % [ok, n], n > 0 and ok == n)
	# the robot "Logimec gardien" (NPC 22, obj 301) hunts the player across its pen's LIEN line (z = 900)
	var robot: Dictionary = GameState.npc_table[22]
	var rb: WorldObj = m.world.objects[int(robot.obj_index)]
	m.player.global_position = WorldLoader.to_godot(Vector3(rb.pos.x, 0, 1000)) + Vector3(0, 0.1, 0)
	var zmax := rb.pos.z
	for i in 60:
		await _wait(0.07)
		zmax = maxf(zmax, rb.pos.z)
	_check("the hunting robot stays behind the LIEN fence (state %d, z max %.0f < 900)" % [robot.ai_state, zmax],
		int(robot.ai_state) >= 1 and zmax < 900.0)
	m.queue_free()
	await get_tree().process_frame


## N16-N19 on planet 4.
func _animal_rules() -> void:
	var m = await _spawn(4)
	_fresh_animals(m)
	var vs: Array = GameState.world_data.animal_variants_e
	var v: Dictionary = vs.filter(func(x): return int(x.behaviour_mode) == 0)[0]
	# N16: on-screen animals think every tick, off-screen ones once per 20 ticks
	var front: Dictionary = m.animals._spawn_at(_in_front(m, 120), v)
	var back: Dictionary = m.animals._spawn_at(_in_front(m, -120), v)
	for x in [front, back]:
		x.speed = 0
		x.ai_calls = 0
	await _wait(1.4)
	_check("N16: AI calls in 1.4 s: on screen %d, off screen %d (round robin 1/20)" % [front.ai_calls, back.ai_calls],
		int(front.ai_calls) >= 14 and int(back.ai_calls) <= 2)
	_fresh_animals(m)
	# N19: more than 2 visible adults -> the farthest is killed (death event -> steak), not removed
	var near: Dictionary = m.animals._spawn_at(_in_front(m, 60), v)
	var mid: Dictionary = m.animals._spawn_at(_in_front(m, 90), v)
	var far: Dictionary = m.animals._spawn_at(_in_front(m, 140), v)
	await _wait(0.2)
	_check("N19: 3 visible adults: the farthest is killed (dead %s/%s/%s)" % [near.dead, mid.dead, far.dead],
		far.dead and not near.dead and not mid.dead and m.animals.animals.has(far))
	_fresh_animals(m)
	# N17: a young animal flees from an adult of another race; two adults of one race steer together
	var me := WorldLoader.to_original(m.player.global_position)
	var race_b: Dictionary = vs.filter(func(x): return int(x.part1_obj) != int(v.part1_obj))[0]
	var young: Dictionary = m.animals._spawn_at(me + Vector3(250, 0, 0), v, 15)
	var adult: Dictionary = m.animals._spawn_at(me + Vector3(250, 0, 100), race_b, 40)
	young.heading = 0.0
	m.animals._in_rules(young)
	_check("N17: a young animal flees an adult of another race (heading %.0f, cooldown %d)" % [young.heading, young.cool],
		young.heading == 180.0 and int(young.cool) == int(GameState.params.animal_state_timer))
	_fresh_animals(m)
	var a1: Dictionary = m.animals._spawn_at(me + Vector3(250, 0, 0), v, 40)
	var a2: Dictionary = m.animals._spawn_at(me + Vector3(250, 0, 100), v, 40)
	a1.heading = 0.0
	m.animals._in_rules(a1)
	# 03A5:0041: 10° search, a takes it, the partner takes it + 180 (both cooldowns 0)
	_check("N17: two adults of one race steer toward each other (headings %.0f / %.0f, want 90 / 270)" % [a1.heading, a2.heading],
		a1.heading == 90.0 and a2.heading == 270.0)
	# shots stop on every occupied animal slot, corpses and eggs included, <= 40 on all axes (1585:1676)
	_fresh_animals(m)
	var corpse: Dictionary = m.animals._spawn_at(me + Vector3(400, 0, 0), v, 40)
	m.animals._kill(corpse)
	var on_corpse: bool = m.animals.projectile_hits({"pos": corpse.proxy.pos + Vector3(40, 0, 40), "shooter": null,
		"amount": 1, "dtype": 12})
	var egg: Dictionary = m.animals._lay_egg(me + Vector3(0, 0, 400), v)
	var egg_pos: Vector3 = egg.proxy.pos if not egg.is_empty() else Vector3.ZERO
	var hp0 := int(egg.get("hp", 0))
	var on_egg: bool = m.animals.projectile_hits({"pos": egg_pos + Vector3(-40, 0, 0), "shooter": null, "amount": 1, "dtype": -1})
	var miss: bool = m.animals.projectile_hits({"pos": egg_pos + Vector3(-41, 0, 0), "shooter": null, "amount": 1, "dtype": 12})
	_check("a shot stops on a corpse (%s) and an egg (%s) at 40 units, not at 41 (%s)" % [on_corpse, on_egg, miss],
		on_corpse and on_egg and not miss)
	# the egg is its slot's animal: the shot hurts it like any other (hp %d -> %d)
	_check("a shot on an egg hurts its slot animal (hp %d -> %d)" % [hp0, int(egg.get("hp", 0))],
		hp0 > 0 and int(egg.get("hp", 0)) < hp0)
	m.queue_free()
	await get_tree().process_frame


func _breeding() -> void:
	var m = await _spawn(4)
	_fresh_animals(m)
	var vs: Array = GameState.world_data.animal_variants_e
	var va: Dictionary = vs.filter(func(x): return int(x.behaviour_mode) == 0)[0]
	# mates must be of the same race (head part) (03A5:2041); give them different bodies/legs
	var same_race := func(x): return int(x.part1_obj) == int(va.part1_obj) and int(x.behaviour_mode) == 0 and x.models != va.models
	var vb: Dictionary = vs.filter(same_race)[0]
	var me := WorldLoader.to_original(m.player.global_position)
	# out of the player's 180 react box, so the "In" rules run
	var a: Dictionary = m.animals._spawn_at(me + Vector3(250, 0, 0), va, 30, -1, {"acc": 10, "dmg": 4, "third": 7})
	var b: Dictionary = m.animals._spawn_at(me + Vector3(250, 0, 10), vb, 30, -1, {"acc": 5, "dmg": 9, "third": 12})
	for x in [a, b]:
		x.speed = 0
	m.animals.egg_ticks = 3
	for i in 400:
		if not m.animals.eggs.is_empty():
			break
		await get_tree().physics_frame
	_check("adults of one race that meet mate: egg laid, both age 90, the partner resting 50 (%d eggs, ages %d/%d, imob %d)" % [
			m.animals.eggs.size(), a.age, b.age, maxi(int(a.imob), int(b.imob))],
		m.animals.eggs.size() == 1 and a.age >= 90 and a.age <= 91 and b.age >= 90 and b.age <= 91 and maxi(int(a.imob), int(b.imob)) >= 45)
	# the egg is its slot's animal from the start (age 0, 03A5:2943); the egg object goes when the counter ends
	var egg_animals: Array = m.animals.animals.filter(func(x): return m.animals.is_egg(x))
	_check("the egg is its slot's animal at age 0 (%d egg animals, age %s)" % [egg_animals.size(),
			str(egg_animals[0].age) if not egg_animals.is_empty() else "-"],
		egg_animals.size() == 1 and int(egg_animals[0].age) <= 1 and int(egg_animals[0].slot) == int(m.animals.eggs[0].slot))
	for i in 80:
		if m.animals.eggs.is_empty():
			break
		await _wait(0.1)
	var young: Array = m.animals.animals.filter(func(x): return int(x.age) < 10)
	var ok := young.size() == 1
	var c: Dictionary = young[0] if ok else {}
	if ok:
		ok = (c.variant.models[0] in [va.models[0], vb.models[0]] and c.variant.models[1] in [va.models[1], vb.models[1]]
			and c.variant.models[2] in [va.models[2], vb.models[2]])
	_check("egg hatched (egg object gone: %s) into a young animal with its parents' parts (%s)" % [m.animals.eggs.is_empty(),
			", ".join(c.variant.models) if ok else "none"], ok and m.animals.eggs.is_empty())
	_check("W8: the young takes the maximum of its parents' stats (acc %d dmg %d third %d, hp %d)" % [
			c.get("acc", 0), c.get("dmg", 0), c.get("third", 0), c.get("hp", 0)],
		ok and c.acc == 10 and c.dmg == 9 and c.third == 12 and c.hp == 6 * 31)
	if ok:
		var legs := int(m.animals._parts.get(int(c.variant.part3_obj), 3))
		_check("W8: the young's speed is its legs' table-F value (%d, want %d)" % [c.speed, legs], int(c.speed) == legs)
		_check("hatchling drawn at (age + 1) / 10 (age %d, scale %.2f)" % [c.age, c.proxy.visual.scale.x],
			is_equal_approx(c.proxy.visual.scale.x, (int(c.age) + 1) / 10.0))
	else:
		_check("W8: no young to check the speed of", false)
		_check("hatchling scale: no young", false)
	m.queue_free()
	await get_tree().process_frame


func _detector(kind_name: String) -> int:
	for it in GameState.items:
		if int(it.holder) == 4 and String(it.name).begins_with(kind_name):
			return int(it.index)
	return -1


func _radar() -> void:
	# planet 2: the human ("formec") detector lists living NPCs only
	var m = await _spawn(2)
	var d := _detector("Détecteur de formecs")
	GameState.item(d).in_inventory = 1
	m._cycle_radar()
	var mode: Dictionary = m.hud.radar.mode()
	var alive := GameState.npc_table.filter(func(n): return int(n.hp) > 0 and not m.world.objects[int(n.obj_index)].in_store).size()
	var pts: Array = m.hud.radar._points(int(mode.min_id), int(mode.max_id))
	_check("human detector: mode ids %d-%d, %d blips for %d living NPCs" % [mode.min_id, mode.max_id, pts.size(), alive],
		int(mode.min_id) == 88 and pts.size() == alive and alive > 0)
	var victim: Dictionary = GameState.npc_table.filter(func(n): return int(n.hp) > 0 and not m.world.objects[int(n.obj_index)].in_store)[0]
	m.combat.hurt_npc(victim, 999, -1)  # generic damage (x2): some armour rows are immune to lasers
	var pts2: Array = m.hud.radar._points(88, 88)
	_check("killed NPC disappears from the detector (hp %d, %d -> %d)" % [victim.hp, pts.size(), pts2.size()],
		int(victim.hp) == 0 and pts2.size() == pts.size() - 1)
	# Traceur: thrown at an NPC, it flies 6 ticks (dtype 0xFF), tags the NPC it meets (colour 6 on the
	# detectors) and is used up (07A4:0CB7, 1585:15AA)
	var tr := -1
	for x in GameState.items:
		if int(x.holder) == 0 and int(x.kind) == 1 and String(x.name).begins_with("Traceur"):
			tr = int(x.index)
	var target: Dictionary = GameState.npc_table.filter(func(n): return int(n.hp) > 0 and not m.world.objects[int(n.obj_index)].in_store)[0]
	var two: WorldObj = m.world.objects[int(target.obj_index)]
	GameState.item(tr).in_inventory = 1
	GameState.hand.tool = tr
	m._current_hand = "tool"
	m._armed_hand = "tool"
	_player_near(m, two, 60.0)
	m.player.look_at(WorldLoader.to_godot(two.pos) + Vector3(0, m.player.global_position.y, 0))
	m.player.rotation.x = 0.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	m._drop_item()
	var flying: bool = m.combat.projectiles.any(func(p): return int(p.dtype) == CombatSystem.THROWN)
	var early: bool = target.get("traced", false)
	await _wait(0.6)
	var tagged: Array = m.hud.radar._points(88, 88).filter(func(p): return p[3])
	var trw: WorldObj = m._item_world_obj(tr)
	_check("Traceur flies (%s, not at once: %s), tags the NPC (%s), one tagged blip (%d), used up (%s)" % [flying,
			not early, target.get("traced", false), tagged.size(), trw == null or trw.hidden],
		tr >= 0 and flying and not early and target.get("traced", false) and tagged.size() == 1
		and (trw == null or trw.hidden) and int(GameState.item(tr).in_inventory) == 0)
	# a tagged instance (NPC or animal, flag 0x4000) shows on any detector whatever its id range (2243:06CA)
	var on_other: int = m.hud.radar._points(1, 1).filter(func(p): return p[3]).size()
	var beasts: Array = m.animals.animals.filter(func(x): return not x.dead)
	var fake := beasts.is_empty()  # none alive here: a stand-in record (only dead/traced/proxy are read)
	if fake:
		m.animals.animals.append({"dead": false, "proxy": two})
		beasts = [m.animals.animals[-1]]
	beasts[0]["traced"] = true
	var with_animal: int = m.hud.radar._points(1, 1).filter(func(p): return p[3]).size()
	_check("tagged NPC on another detector (%d), tagged animal too (%d)" % [on_other, with_animal],
		on_other == 1 and with_animal == 2)
	if fake:
		m.animals.animals.pop_back()
	else:
		beasts[0].erase("traced")
	# an armed mine thrown stays armed: no A(item, 85) on eject (07A4:0CD0..0CF8)
	var mine := -1
	for x in GameState.items:
		var mw: int = int(x.world_obj)
		if int(x.holder) == 1 and mw > 0 and m.world.objects[mw].id == 87 and not x.spare:
			mine = int(x.index)
			break
	var mwo: WorldObj = m._item_world_obj(mine)
	GameState.item(mine).in_inventory = 1
	GameState.hand.weapon = mine
	m._current_hand = "weapon"
	m._armed_hand = "weapon"
	mwo.var_byte = 1
	m.player.rotate_y(PI)
	await get_tree().physics_frame
	m._drop_item()
	_check("armed mine thrown stays armed (var %d, hand off: %s)" % [mwo.var_byte, m._armed_hand == ""],
		mwo.var_byte & 1 == 1 and m._armed_hand == "")
	await _wait(0.6)
	mwo.var_byte = 0
	# any other item lands where its flight stops and can be picked up again
	var gen := -1
	for x in GameState.items:
		if int(x.holder) == 0 and int(x.world_obj) > 0 and int(x.kind) not in [1, 21] and not x.spare 				and int(x.in_inventory) == 0 and not bool(x.get("held_by_npc", false)):
			gen = int(x.index)
			break
	var gw: WorldObj = m._item_world_obj(gen)
	GameState.item(gen).in_inventory = 1
	GameState.hand.tool = gen
	m._current_hand = "tool"
	m._armed_hand = ""
	var start := WorldLoader.to_original(m.player.global_position)
	m._drop_item()
	var hidden_in_flight := gw.hidden
	await _wait(0.6)
	var flown := Vector2(gw.pos.x - start.x, gw.pos.z - start.z).length()
	m.player.global_position = WorldLoader.to_godot(gw.pos) + Vector3(0, 0.1, 0.5)
	await get_tree().physics_frame
	var landed := not gw.hidden and int(GameState.item(gen).in_inventory) == 0
	m._on_interact(gw.root)
	_check("thrown %s: hidden in flight (%s), lands %.0f units ahead (<= 70), picked up again (%s)" % [
			GameState.item(gen).name, hidden_in_flight, flown, int(GameState.item(gen).in_inventory) == 1],
		gen >= 0 and hidden_in_flight and landed and flown > 5.0 and flown <= 71.0
		and int(GameState.item(gen).in_inventory) == 1)
	# enemy projectile models by shot type (1585:1CCF), turrets LAZER02R (1F65:1095); player shot frames
	var mods := CombatSystem.MODELS
	_check("shot models: 9 %s, 8/10/12/13 %s, 14 %s, turret %s; player shot frames %d/%d/%d" % [mods[9],
			[mods[8], mods[10], mods[12], mods[13]], mods[14], CombatSystem.TURRET_MODEL, PlayerShot.frames_for(15),
			PlayerShot.frames_for(100), PlayerShot.frames_for(555)],
		mods[9] == "ETOUR.3D" and [mods[8], mods[10], mods[12], mods[13]].all(func(x): return x == "AIGUIL.3D")
		and mods[14] == "FUSIONP.3D" and CombatSystem.TURRET_MODEL == "LAZER02R.3D"
		and PlayerShot.frames_for(15) == 4 and PlayerShot.frames_for(100) == 10 and PlayerShot.frames_for(555) == 55)
	m.hud.radar.zoom = 60
	for i in 30:
		m.hud.radar.zoom_by(-1)
	_check("zoom-out clamps at planet 2 minimum (%d)" % m.hud.radar.zoom, m.hud.radar.zoom == 20)
	m.queue_free()
	await get_tree().process_frame

	# planet 4: the animal detector sees a spawned animal
	m = await _spawn(4)
	d = _detector("Détecteur d'animaux")
	GameState.item(d).in_inventory = 1
	m._cycle_radar()
	var me := WorldLoader.to_original(m.player.global_position)
	m.animals._spawn_at(me + Vector3(80, 0, 0), GameState.world_data.animal_variants_e[0])
	var apts: Array = m.hud.radar._points(99, 99)
	_check("animal detector sees the spawned animal (%d blips)" % apts.size(), apts.size() >= 1)
	m.queue_free()
	await get_tree().process_frame


## Animal rules checked against the disassembly (W7 race alarm, W9 heading, steak pool, egg gates, steering).
func _animal_asm() -> void:
	var m = await _spawn(4)
	_fresh_animals(m)
	var vs: Array = GameState.world_data.animal_variants_e
	var v: Dictionary = vs[0]
	var other: Array = vs.filter(func(x): return int(x.part1_obj) == int(v.part1_obj) and not is_same(x, v))
	var me := WorldLoader.to_original(m.player.global_position)
	# W9: a new animal's heading is its spawn yaw (03A5:2AFD)
	var t: Dictionary = m.animals._spawn_at(me + Vector3(700, 0, 0), v)
	_check("W9: heading %.0f = spawn yaw %.0f" % [t.heading, t.yaw], t.heading == t.yaw)
	# W7: the player's shot alarms every other slot of the same variant, corpses too (102F:1CB9..1E2C)
	var o1: Dictionary = m.animals._spawn_at(me + Vector3(710, 0, 0), v)
	var o2: Dictionary = m.animals._spawn_at(me + Vector3(720, 0, 0), v)
	var o3: Dictionary = m.animals._spawn_at(me + Vector3(730, 0, 0), v)
	var ov: Dictionary = m.animals._spawn_at(me + Vector3(740, 0, 0), other[0] if not other.is_empty() else vs[vs.size() - 1])
	o1.aggression = 0; o1.mood = 0
	o2.aggression = 9; o2.mood = 20
	o3.aggression = 11; o3.mood = 5
	o3.dead = true; o3.hp = 0
	ov.aggression = 3; ov.mood = 5
	t.aggression = 3; t.mood = 1
	m.animals.hurt(t, 1, 12, true)
	_check("W7: race alarm ((a+1)x6)/5 cap 10, 11 kept, mood -1 wrap, corpse included: %d/%d %d/%d %d/%d" % [
			o1.aggression, o1.mood, o2.aggression, o2.mood, o3.aggression, o3.mood],
		o1.aggression == 1 and o1.mood == 19 and o2.aggression == 10 and o2.mood == 20 and o3.aggression == 11 and o3.mood == 4)
	_check("W7: another variant of the race is not alarmed (%d/%d)" % [ov.aggression, ov.mood], ov.aggression == 3 and ov.mood == 5)
	_check("the shot animal: 2a+1, mood -3 wrapping (%d/%d)" % [t.aggression, t.mood], t.aggression == 7 and t.mood == 18)
	_fresh_animals(m)
	# steering (03A5:0041): far targets pick the 10° angle whose 5-unit point is nearest in L1
	_check("steering quirk: a target at (+100, +100) gives heading %d (want 120, not 135)" % AnimalSystem.aim(Vector3.ZERO, Vector3(100, 0, 100), 10, 5, true),
		AnimalSystem.aim(Vector3.ZERO, Vector3(100, 0, 100), 10, 5, true) == 120)
	var a1: Dictionary = m.animals._spawn_at(me + Vector3(250, 0, 0), v, 40)
	var a2: Dictionary = m.animals._spawn_at(me + Vector3(250, 0, 100), v, 40)
	a1.heading = 7.0
	a1.cool = 3
	a2.heading = 7.0
	m.animals._steer(a1, a2)
	_check("steering: a busy animal keeps its heading, its partner turns to face it (%.0f / %.0f)" % [a1.heading, a2.heading],
		a1.heading == 7.0 and a2.heading == 270.0)
	_fresh_animals(m)
	# steak pool: first free of 20 slots, all taken -> slot 0 is reused (07A4:23CD..23FA)
	for s in m.animals.steaks.duplicate():
		m.animals.take_steak(s)
	for i in 20:
		m.animals.drop_steak(me + Vector3(900 + i, 0, 0), false)
	m.animals.take_steak(m.animals.steaks[3])
	m.animals.drop_steak(me + Vector3(950, 0, 0), false)
	var ok3: bool = m.animals.steaks.size() == 20 and int(m.animals.steaks[3].slot) == 3 and m.animals.steaks[3].pos.x == me.x + 950
	m.animals.drop_steak(me + Vector3(960, 0, 0), false)
	_check("steak pool: freed slot 3 refilled, a full pool reuses slot 0 (%s, slot 0 x %+.0f)" % [ok3, m.animals.steaks[0].pos.x - me.x],
		ok3 and m.animals.steaks.size() == 20 and m.animals.steaks[0].pos.x == me.x + 960)
	for s in m.animals.steaks.duplicate():
		m.animals.take_steak(s)
	# eggs are their slot's animal (age 0): the counter runs inside its AI call, gated by view range + 100
	# and paralysis, and the rest of the call runs too (03A5:0D49, 2943)
	var c: Dictionary = m.animals._lay_egg(me + Vector3(250, 0, 0), v, {}, -1, 5)
	var e: Dictionary = m.animals.eggs[0]
	var n0 := int(e.ticks)
	m.animals._ai(c, c.proxy.pos + Vector3(float(ViewRange.current) + 150.0, 0, 0))
	_check("egg beyond view range + 100 doesn't count down (%d -> %d)" % [n0, e.ticks], int(e.ticks) == n0)
	c.paral = 1
	m.animals._ai(c, c.proxy.pos + Vector3(260, 0, 0))
	_check("a paralysed egg doesn't count down (%d -> %d)" % [n0, e.ticks], int(e.ticks) == n0 and int(c.paral) == 0)
	m.animals.drop_steak(c.proxy.pos + Vector3(10, -1, 0), true)
	c.hp = 1
	m.animals._ai(c, c.proxy.pos + Vector3(260, 0, 0))  # in view range, out of the react range
	_check("an egg counts down and runs the rest of its AI call: eats a steak in reach (ticks %d -> %d, steaks %d, hp %d)" % [
			n0, e.ticks, m.animals.steaks.size(), c.hp],
		int(e.ticks) == n0 - 1 and m.animals.steaks.is_empty() and int(c.hp) == 6)
	var mood0 := int(c.mood)
	m.animals.race_alarm({"variant": v, "vidx": m.animals.variant_index(v)})
	_check("W7: an egg of the variant is alarmed too (it is its slot's animal; mood %d -> %d)" % [mood0, c.mood],
		int(c.mood) != mood0 or mood0 == 20)
	# save round trip (SaveGame): the egg comes back as its slot's animal plus the slot's counter and egg object
	var snap: Dictionary = JSON.parse_string(JSON.stringify(GeSave._capture_animals(m.animals)))
	GeSave._apply_animals(m.animals, snap)
	var back: Array = m.animals.animals.filter(func(x): return int(x.slot) == 5)
	var eback: Dictionary = m.animals.eggs[0] if m.animals.eggs.size() == 1 else {}
	_check("egg save round trip: slot animal age %s, counter %s, egg object shown %s" % [
			str(back[0].age) if back.size() == 1 else "-", eback.get("ticks", "-"), eback.get("shown", "-")],
		back.size() == 1 and int(back[0].age) == int(c.age) and int(eback.get("ticks", -1)) == n0 - 1
		and bool(eback.get("shown", false)) and is_instance_valid(eback.get("node")) and eback.node.visible)
	c = back[0] if back.size() == 1 else c
	c.proxy.pos = me + Vector3(650, 0, 0)
	m.animals.tick()
	_check("egg beyond 600: its slot animal despawns, the slot's counter and egg object stay (03A5:368D; %d animals in slot 5, %d egg entries)" % [
			m.animals.animals.filter(func(x): return int(x.slot) == 5).size(), m.animals.eggs.size()],
		not m.animals.animals.has(c) and m.animals.eggs.size() == 1 and int(m.animals.eggs[0].ticks) == n0 - 1)
	# an animal spawned into that slot later counts the leftover egg down and hides the old egg object at 0
	var heir: Dictionary = m.animals._spawn_at(me + Vector3(250, 0, 0), v, 40, 5)
	for i in n0 - 1:
		heir.paral = 0
		m.animals._ai(heir, heir.proxy.pos + Vector3(260, 0, 0))
	_check("a later animal in the slot finishes the leftover egg counter; the egg object goes at 0 (%d egg entries)" % m.animals.eggs.size(),
		m.animals.eggs.is_empty())
	_animal_plants(m)
	await _animal_sight(m, v)
	m.queue_free()
	await get_tree().process_frame


## Planet 4 plants block like walls (WorldObj.flora_prism, user report 2026-10-03): an animal driven into a HERBE,
## PLANTE, GRASS, VERDUR or PLANT stops outside it, so a hopping one never stands on / floats over the plant.
func _animal_plants(m) -> void:
	_fresh_animals(m)
	var hop: Dictionary = {}
	for x in GameState.world_data.animal_variants_e:
		if int(x.behaviour_mode) == 2 and String(x.models[2]).begins_with("PIEDS"):
			hop = x
			break
	var worst := {}
	for mname in WorldObj.FLORA:
		var plant: WorldObj = null
		for o in m.loader.objects:
			if o.solid and not o.hidden and not o.in_store and o.model_name.get_basename() == mname:
				plant = o
				break
		if plant == null:
			continue
		var r := 0.0  # the plant's own reach on the ground (units)
		for vtx in plant.model.vertices:
			r = maxf(r, Vector2(vtx.x, vtx.z).length())
		var closest := INF
		var high_inside := false
		for side in [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, -1).normalized()]:
			var a: Dictionary = m.animals._spawn_at(plant.pos - side * (r + 30.0), hop, -1, 0)
			a.gait = 2
			for i in 80:
				a.heading = AnimalSystem.yaw_to(plant.pos - a.proxy.pos)
				a.yaw = a.heading
				a.proxy.m = WorldLoader.yaw_basis(a.yaw)
				for k in ["imob", "cool", "paral"]:
					a[k] = 0
				m.animals._ai(a, plant.pos + Vector3(0, 0, 400))  # in view range, out of react range
				var d := Vector2(a.proxy.pos.x - plant.pos.x, a.proxy.pos.z - plant.pos.z).length()
				closest = minf(closest, d)
				if d < r and a.proxy.pos.y < -2.0:
					high_inside = true
			m.animals._remove(a)
		worst[mname] = [snappedf(closest, 0.1), snappedf(r, 0.1), high_inside]
	_check("animals driven into each plant stop outside it, never above it: %s ([closest, plant reach, hopped inside])" % str(worst),
		worst.size() == WorldObj.FLORA.size() and worst.values().all(func(w): return w[0] > 12.0 and not w[2]))


## Remake look (user request 2026-10-03): a spawn the camera would see waits until its point is out of sight
## (AnimalSystem.pending / in_sight), then appears exactly as rolled; the classic look keeps the original's spawn
## in view; animals beyond the view range (no AI there, 03A5:0558) are still drawn.
func _animal_sight(m, v: Dictionary) -> void:
	_fresh_animals(m)
	var an: AnimalSystem = m.animals
	var me := WorldLoader.to_original(m.player.global_position)
	me.y = 0.0
	var dir := Vector3(1, 0, 0)
	for k in 16:  # a direction with a clear view 260 units out
		var d := Vector3(1, 0, 0).rotated(Vector3.UP, k * PI / 8.0)
		if not m.combat.blocked(me, me + d * 260.0):
			dir = d
			break
	var front := me + dir * 220.0
	var back := me - dir * 220.0
	var look := func(p: Vector3) -> void:
		var g := WorldLoader.to_godot(p)
		m.player.look_at(Vector3(g.x, m.player.global_position.y, g.z), Vector3.UP)
		m.player.camera.rotation.x = 0.0
	look.call(front)
	await get_tree().process_frame
	_check("in sight: a point 220 ahead with a clear view (%s); behind is not (%s)" % [an.in_sight(front), an.in_sight(back)],
		an.in_sight(front) and not an.in_sight(back))
	# a wall between the camera and the point hides it
	var wall := StaticBody3D.new()
	wall.collision_layer = WorldLoader.WALL_LAYER
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12, 8, 0.5)
	cs.shape = box
	wall.add_child(cs)
	m.add_child(wall)
	wall.global_position = WorldLoader.to_godot(me + dir * 120.0) + Vector3(0, 2, 0)
	wall.look_at(WorldLoader.to_godot(me) + Vector3(0, 2, 0), Vector3.UP)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check("in sight: occluded by a wall (wall-layer ray) is out of sight", not an.in_sight(front))
	wall.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	# a spawn in view is deferred, holding its slot, while the point stays in view
	var a: Dictionary = an.spawn_or_defer(0, front, v)
	var in_slot := func() -> Array: return an.animals.filter(func(x): return int(x.slot) == 0)
	_check("a spawn in view is deferred (no animal, slot 0 held)", a.is_empty() and an.pending.has(0)
		and in_slot.call().is_empty() and an._slot_used(0) and an._free_slot() != 0)
	for i in 5:
		an.tick()
	_check("still deferred after 5 ticks in view", an.pending.has(0) and in_slot.call().is_empty())
	look.call(back)
	await get_tree().process_frame
	an.tick()
	var s0: Array = in_slot.call()
	_check("out of view: it appears at the rolled point with the rolled variant (%s)" % [s0[0].proxy.pos if s0.size() == 1 else "-"],
		s0.size() == 1 and not an.pending.has(0) and is_same(s0[0].variant, v)
		and Vector2(s0[0].proxy.pos.x - front.x, s0[0].proxy.pos.z - front.z).length() < 30.0)
	_fresh_animals(m)
	# the original's despawn test drops a deferred spawn beyond 600
	look.call(front)
	await get_tree().process_frame
	an.spawn_or_defer(1, front, v)
	an.pending[1].at = me + dir * 650.0
	an.tick()
	_check("a deferred spawn beyond 600 is dropped like a despawn", not an.pending.has(1) and not an._slot_used(1))
	# animals beyond the view range: no AI (03A5:0558) but still drawn in the remake look
	var far_at := me + dir * (float(ViewRange.current) + 160.0)
	var far: Dictionary = an._spawn_at(far_at, v, -1, 2)
	for i in 3:
		an._ai(far, me)
	await get_tree().process_frame
	var detail: GeometryInstance3D = far.proxy.visual.get_node_or_null("Detail")
	var dist: float = m.player.camera.global_position.distance_to(far.proxy.root.global_position)
	_check("beyond the view range (%d + 160): no AI step, still drawn (visible %s, Detail fade at %.0f m > %.1f m)" % [
			ViewRange.current, far.proxy.root.is_visible_in_tree(), detail.visibility_range_end if detail else 0.0, dist],
		far.proxy.pos == far_at and far.proxy.root.is_visible_in_tree() and detail != null and detail.visible
		and detail.visibility_range_end > dist and m.player.camera.is_position_in_frustum(far.proxy.root.global_position + Vector3(0, 0.8, 0)))
	_fresh_animals(m)
	# classic look: the original's spawn, in view at once
	var mode0: int = m.hud.cockpit.mode
	m.hud.cockpit.set_mode(Cockpit.Mode.CLASSIC)
	await get_tree().process_frame
	var c: Dictionary = an.spawn_or_defer(3, front, v)
	_check("classic look: a spawn in view appears at once (the original's)", ClassicModels.active and not c.is_empty()
		and not an.pending.has(3) and not an.in_sight(front))
	m.hud.cockpit.set_mode(mode0)
	await get_tree().process_frame
	_fresh_animals(m)
	an.pending.clear()


func _check(what: String, ok: bool) -> void:
	checks += 1
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1


## Planet 1 "Radar" (ids 149-199, shapes): footprints are the objects' own model edges, rotated by their
## matrix, north-up at (dx·zoom >> 9, −(dz·zoom >> 9)) around (24, 16) of the 48 x 32 panel (2243:0003, 0A01).
func _radar_shapes() -> void:
	var m = await _spawn(1)
	var modes: Array = GameState.world_data.get("detector_modes_h", [])
	var r := -1
	for it in GameState.items:
		var p := int(it.get("param", 0))
		if GameState.pocket_of(it) == "radar" and p > 0 and p < modes.size() and int(modes[p].min_id) == 149:
			r = int(it.index)
	GameState.hand.radar = r
	var radar: Radar = m.hud.radar
	radar.zoom = 48
	var g := WorldLoader.to_godot([852, 0, 700])
	m.player.global_position = Vector3(g.x, m.player.global_position.y, g.z)
	m.player.rotation.y = 0.0
	var f: Dictionary = radar.frame()
	var k := 48.0 / 512.0
	# laser fence FILASER (725, 0, 775) yaw 0: x 649..801 at z 775; FILASER (825, 0, 675) yaw 90: x 825
	var fence_y := 16.0 - 75.0 * k
	var fence_x := 24.0 + (825.0 - 852.0) * k
	var horiz: bool = f.get("segs", []).any(func(s): return absf(s[0].y - fence_y) < 0.05 and absf(s[1].y - fence_y) < 0.05 		and absf(minf(s[0].x, s[1].x) - (24.0 + (649.0 - 852.0) * k)) < 0.05 and absf(maxf(s[0].x, s[1].x) - (24.0 + (801.0 - 852.0) * k)) < 0.05)
	var vert: bool = f.get("segs", []).any(func(s): return absf(s[0].x - fence_x) < 0.05 and absf(s[1].x - fence_x) < 0.05 		and absf(s[0].y - s[1].y) > 10.0)
	var row := 16 - int(floorf(75.0 * k))  # pixel row: 16 − floor(dz·zoom / 512)
	var lit: int = 0
	for x in range(6, 19):
		if f.pixels[row * 48 + x] == int(modes[1].blip_colour):  # "XOR" = the plain colour in VGA (DOSBox step 4)
			lit += 1
	m.player.rotation.y = -PI / 2.0  # facing east: the picture stays north-up, only the marker turns
	var f2: Dictionary = radar.frame()
	var same: bool = str(f2.get("segs", [])) == str(f.get("segs", [])) and f2.heading.distance_to(Vector2(1, 0)) < 0.01 		and f.heading.distance_to(Vector2(0, -1)) < 0.01
	_check("Radar shapes: fence z 775 as a line at y %.2f (%s), fence x 825 vertical (%s), raster row %d lit %d/13, north-up when turning (%s)" % [
			fence_y, horiz, vert, row, lit, same],
		r >= 0 and horiz and vert and lit == 13 and same)
	_check("Radar culls by object origin: the house (852, 925) is off the 0x2000/zoom half-depth (%d units)" % int(8192 / 48),
		not f.segs.any(func(s): return minf(s[0].y, s[1].y) < 16.0 - 220.0 * k))
	m.queue_free()
	await get_tree().process_frame


## The remake's mine explosion (ExplosionFX / ExplosionPool): the shader warm-up builds the pool and renders a
## playing copy; a mine blast (CombatSystem.mine_test) plays a pooled instance at the mine and reuses it once
## free; nothing in the classic look; gameplay unchanged (the mine's HIT 98 script still disarms it).
func _explosions() -> void:
	var m = await _spawn(1)
	var warm0 := ExplosionFX.warm_count
	var w := ShaderWarmup.run(m)  # main skips it in test_mode
	for i in 600:
		if not is_instance_valid(w):
			break
		await get_tree().process_frame
	var pool := m.get_node_or_null("ExplosionPool") as ExplosionPool
	var mats := ExplosionFX.materials()
	var shared: bool = pool != null and pool.fx.size() == ExplosionPool.SIZE 		and pool.fx[0]._core.material_override == mats[0] 		and (pool.fx[0]._fire.draw_pass_1 as QuadMesh).material == mats[1]
	_check("explosion in the shader warm-up: pool of %d built at load, warm copy rendered (%d frames), shared materials %s" % [
			pool.fx.size() if pool else 0, ExplosionFX.warm_count - warm0, shared],
		pool != null and ExplosionFX.warm_count > warm0 and shared and not is_instance_valid(w))
	# a mine blast through the real mine test (any walker: player, NPC, animal)
	var fake := WorldObj.new()
	fake.index = AnimalSystem.PROXY_INDEX
	fake.id = 87
	fake.var_byte = 1
	fake.pos = WorldLoader.to_original(m.player.global_position) + Vector3(400, 0, 0)
	m.combat.mines.append(fake)
	var played: int = pool.played
	var went := bool(m.combat.mine_test(fake.pos))
	var e: ExplosionFX = null
	for f in pool.fx:
		if f.active:
			e = f
	var at_mine: bool = e != null and e.global_position.distance_to(WorldLoader.to_godot(fake.pos)) < 0.01 		and is_equal_approx(e.size, ExplosionFX.MINE_SIZE)
	for f in pool.fx:
		f.stop()
	fake.var_byte = 1
	var again := ExplosionFX.blast(m, WorldLoader.to_godot(fake.pos), ExplosionFX.MINE_SIZE)
	_check("mine blast plays a pooled explosion at the mine (went off %s, played %d -> %d, at the mine %s, disarmed %s), reused (%s, pool %d)" % [
			went, played, pool.played, at_mine, (fake.var_byte & 1) == 0, again == pool.fx[0], pool.fx.size()],
		went and pool.played == played + 2 and at_mine and again == pool.fx[0] and pool.fx.size() == ExplosionPool.SIZE)
	m.classic_look = true
	var none := ExplosionFX.blast(m, WorldLoader.to_godot(fake.pos), ExplosionFX.MINE_SIZE)
	await get_tree().process_frame
	var hidden := pool.fx.all(func(f: ExplosionFX) -> bool: return not f.active and not f.visible)
	_check("classic look: no remake explosion (%s), running ones stopped (%s)" % [none == null, hidden],
		none == null and hidden and pool.played == played + 2)
	m.classic_look = false
	m.combat.mines.erase(fake)
	m.queue_free()


## Weapon shot looks (ShotFX) and the projectiles' drawing between ticks (CombatSystem.interpolate): the drawn
## model glides monotonically and continuously between tick placements (muzzle start blend too) while the game
## positions stay on the tick; finished shots are drawn one more tick then show their impact; the classic look keeps
## the tick positions, the 2D beams and no effects; gameplay is the same in both looks; the warm-up renders every
## material the effects use; lights and decals stay within their pools.
func _shot_fx() -> void:
	var m = await _spawn(1)
	var w := ShaderWarmup.run(m)  # main skips it in test_mode
	for i in 600:
		if not is_instance_valid(w):
			break
		await get_tree().process_frame
	var fx := m.get_node_or_null("ShotFX") as ShotFX
	_check("shot looks in the shader warm-up: pool built at load (%s), warm copy rendered (%d frames), warmed %s" % [
			fx != null, ShotFX.warm_count, ShotFX.warmed.keys()],
		fx != null and ShotFX.warm_count > 0 and ShotFX.warmed.size() == ShotFX.LAYER_NAMES.size() + 4)
	m.npc_ai.set_process(false)
	m.combat.set_process(false)  # the test drives the ticks and the drawing itself
	if m.animals:
		m.animals.set_process(false)
	await get_tree().physics_frame
	var far := WorldLoader.to_original(m.player.global_position) + Vector3(4000, 0, 4000)
	far.y = 0.0  # drawn at SHOT_Y
	var step := Vector3(6, 0, 0)

	# drawn between ticks: sampled at alpha 0, 1/4 .. 1 of each tick, monotonic along the path and continuous
	# across ticks; the game position stays on the tick
	m.combat.projectiles.clear()
	m.combat.fire(far, step, 2, 0, "turret")
	var p: Dictionary = m.combat.projectiles.back()
	var n: Node3D = p.node
	var xs := []
	var cont := true
	var on_tick := true
	for k in 6:
		m.combat.tick()
		var at0 := -1.0
		for a in [0.0, 0.25, 0.5, 0.75, 1.0]:
			m.combat.interpolate(a)
			xs.append(n.position.x)
			if a == 0.0:
				at0 = n.position.x
		if k > 0 and absf(at0 - float(xs[xs.size() - 6])) > 1e-5:
			cont = false  # alpha 0 of this tick = alpha 1 of the last one
		if p.pos != far + step * (k + 1) or not n.position.is_equal_approx(WorldLoader.to_godot(p.pos) + Vector3(0, CombatSystem.SHOT_Y, 0)):
			on_tick = false
	var mono := true
	var max_step := 0.0
	for i in range(1, xs.size()):
		if float(xs[i]) < float(xs[i - 1]) - 1e-6:
			mono = false
		max_step = maxf(max_step, float(xs[i]) - float(xs[i - 1]))
	var tick_len := 6.0 * Model3D.unit_scale
	_check("projectile drawn between ticks: monotonic %s, continuous across ticks %s, quarter-tick steps <= %.3f m (tick %.3f m), game position on the tick %s" % [
			mono, cont, max_step, tick_len, on_tick],
		mono and cont and on_tick and max_step <= tick_len * 0.25 + 1e-4)
	# the muzzle-start blend (drawn from the turret's muzzle, joining the path over MUZZLE_TICKS) glides too
	m.combat.projectiles.clear()
	m.combat.fire(far, step, 5, 0, {})
	var q: Dictionary = m.combat.projectiles.back()
	q.vis_off = Vector3(0, 0.6, 0)  # as if the muzzle were 0.6 m above the path
	q.vis_k = CombatSystem.MUZZLE_TICKS
	q.muzzle = Vector3.ZERO  # (only its presence matters once vis_off is set)
	q.erase("vis_to")
	m.combat._place(q)
	var ys := []
	for k in CombatSystem.MUZZLE_TICKS + 1:
		m.combat.tick()
		for a in [0.0, 0.5, 1.0]:
			m.combat.interpolate(a)
			ys.append((q.node as Node3D).position.y)
	var ymono := true
	for i in range(1, ys.size()):
		if float(ys[i]) > float(ys[i - 1]) + 1e-6:
			ymono = false
	_check("muzzle start blend drawn smoothly: height %.3f -> %.3f m, never rising (%s), on the path at the end" % [ys[0], ys.back(), ymono],
		ymono and float(ys[0]) > float(ys.back()) + 0.1 and absf(float(ys.back()) - CombatSystem.SHOT_Y) < 1e-4)
	# a finished shot is drawn for its last tick, then freed with its impact
	m.combat.projectiles.clear()
	m.combat.fire(far, step, 5, 0, {})
	var r: Dictionary = m.combat.projectiles.back()
	r.ttl = 1
	var imp0: int = fx.stats.impacts
	m.combat.tick()
	m.combat.interpolate(0.5)
	var drawn_on: bool = m.combat.dying_count() == 1 and is_instance_valid(r.node) and not m.combat.projectiles.has(r)
	m.combat.tick()
	m.combat.interpolate(0.0)
	_check("finished shot drawn one more tick (%s), then freed with its impact (%d)" % [drawn_on, fx.stats.impacts - imp0],
		drawn_on and m.combat.dying_count() == 0 and fx.stats.impacts == imp0 + 1)

	# every family's trail, impact and the beams: only warmed materials; lights and decals within their pools
	m.combat.set_process(true)
	ShotFX.used.clear()
	for dtype in [1, 2, 3, 4, 5, 6, 7, 9, 11]:
		m.combat.fire(far, step, dtype, 0, {})
	m.combat.fire(far, step, 12, 0, "turret")
	for i in 3:
		m.combat.tick()
		m.combat.interpolate(0.5)
		fx._process(0.03)
	var pos: Vector3 = m.player.global_position + Vector3(0, 1, -3)
	for fam in ["frost", "needle", "gas", "web", "plasma", "flame", "electric", "turret", "laser_white", "laser_heavy"]:
		for k in 3:
			fx.impact(fam, pos, Vector3(0, 0, 1), "wall")
	PlayerShot.play(m, 13, "", 50.0, pos)
	fx._process(0.016)
	var covered: bool = ShotFX.used.keys().all(func(k) -> bool: return ShotFX.warmed.has(k))
	_check("shot looks use only warmed materials (used %s) and stay in their pools (lights %d <= %d, decals %d <= %d)" % [
			ShotFX.used.keys(), fx.lights_on(), ShotFX.LIGHTS, fx.decals_on(), ShotFX.DECALS],
		covered and ShotFX.used.size() >= 8 and fx.lights_on() <= ShotFX.LIGHTS and fx.lights_on() > 0
		and fx.decals_on() <= ShotFX.DECALS and fx.decals_on() > 0 and fx.stats.beams > 0)
	m.combat.projectiles.clear()

	# the classic look: tick positions, the original 2D beam lines, no effects; the same game in both looks
	var runs := []
	for classic in [false, true]:
		m.set_classic_look(classic)
		fx._process(0.016)
		var tracked0: int = fx.stats.tracked
		var beams0: int = fx.stats.beams
		var lines0: int = m.hud.get_children().filter(func(c: Node) -> bool: return c is Node2D and c.get_child_count() > 0 and c.get_child(0) is Line2D).size()
		m.combat.projectiles.clear()
		m.combat.fire(far, step, 6, 0, {})
		var s: Dictionary = m.combat.projectiles.back()
		var trace := []
		for k in 4:
			m.combat.tick()
			m.combat._process(0.0)
			trace.append([s.pos, s.ttl])
		var at_tick: bool = (s.node as Node3D).position.is_equal_approx(WorldLoader.to_godot(s.pos) + Vector3(0, CombatSystem.SHOT_Y, 0))
		PlayerShot.play(m, 12, "", 50.0, pos)
		var lines: int = m.hud.get_children().filter(func(c: Node) -> bool: return c is Node2D and c.get_child_count() > 0 and c.get_child(0) is Line2D).size()
		runs.append({"trace": trace, "tracked": fx.stats.tracked - tracked0, "beams": fx.stats.beams - beams0,
			"lines": lines - lines0, "at_tick": at_tick, "puffs": fx.counts().values().reduce(func(a, b): return a + b, 0)})
		m.combat.projectiles.clear()
	var rm: Dictionary = runs[0]
	var cl: Dictionary = runs[1]
	_check("classic look keeps the original shot drawing: tick positions %s, 2D beam lines %d, no tracked shots / 3D beams / puffs (%d / %d / %d); remake: %d tracked, %d 3D beam, %d lines" % [
			cl.at_tick, cl.lines, cl.tracked, cl.beams, cl.puffs, rm.tracked, rm.beams, rm.lines],
		cl.at_tick and cl.lines == 1 and cl.tracked == 0 and cl.beams == 0 and cl.puffs == 0
		and rm.tracked == 1 and rm.beams == 1 and rm.lines == 0)
	_check("same game in both looks: projectile positions and TTLs %s" % [str(rm.trace) == str(cl.trace)], str(rm.trace) == str(cl.trace))
	m.set_classic_look(false)
	m.queue_free()
	await get_tree().process_frame
