extends Node
## Headless checks of the ported world logic on the real planet data.
## Run: godot --headless --path . res://tests/test_logic.tscn

const MainScene := preload("res://scenes/main.tscn")
const MorphArt := preload("res://scripts/art/morph_art.gd")

var failures := 0
var checks := 0
## A script error that aborts part of the suite runs fewer checks: that fails too.
const MIN_CHECKS := 80


## Hang diagnostics (tests/stall_watch.gd): prints a STALL line if one step makes no progress for 60 s.
var _watch := StallWatch.new()
var _current := ""


func _ready() -> void:
	_watch.start(60.0)
	GameState.set_language("fr")
	_step("_collision_grid")
	await _collision_grid()
	_step("_actor_vm")
	await _actor_vm()
	_step("_planet1")
	await _planet1()
	_step("_teleporters")
	await _teleporters()
	_step("_traps")
	await _traps()
	_step("_wall_bump")
	await _wall_bump()
	_step("_presence")
	await _presence()
	_step("_fx_decay")
	await _fx_decay()
	_step("_rooms")
	await _rooms()
	_step("_sound_sources")
	await _sound_sources()
	_step("_sound_channel")
	await _sound_channel()
	_step("_danger_cordons")
	await _danger_cordons()
	_step("_hazard_fx")
	await _hazard_fx()
	_step("_radius_rules")
	await _radius_rules()
	_step("_drawbridge")
	await _drawbridge()
	_step("_service_bay")
	await _service_bay()
	_step("_ramp_edges")
	await _ramp_edges()
	_language()
	_coplanar_stacks()
	_art_coverage()
	_wall_art_cover()
	_service_bay_art()
	_step("_scatter_clip")
	_scatter_clip()
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	_watch.stop()
	Music.quit(failures)


func _exit_tree() -> void:
	_watch.stop()


func _step(name: String) -> void:
	_current = name
	_watch.mark(name)


## One planet scene at a time: a world a step left in the tree (or only queued for deletion) is torn down and
## freed before the next one loads, so two worlds never tick against the same GameState tables.
func _spawn(planet: int) -> Node:
	var old := get_children().filter(func(n): return n.scene_file_path == MainScene.resource_path)
	for n in old:
		n.tear_down()
		remove_child(n)
		n.free()
	if not old.is_empty():
		await get_tree().process_frame
	_watch.mark("%s: planet %d loading" % [_current, planet])
	var m := MainScene.instantiate()
	m.planet = planet
	m.test_mode = true
	m.auto_answer = 1
	add_child(m)
	_watch.mark("%s: planet %d first frame" % [_current, planet])
	await get_tree().process_frame
	_watch.mark("%s: planet %d checks" % [_current, planet])
	return m


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _planet1() -> void:
	var m = await _spawn(1)
	_check("planet 1 triggers loaded (%d)" % m.vm.triggers.size(), m.vm.triggers.size() > 100)
	var meat: Array = [15, 21, 22, 23, 24].map(func(i): return GameState.item_name(i))
	_check("planet 1 meat slots are named Steak, not KENAVO (%s)" % ", ".join(meat),
		meat.all(func(n): return n == I18n.ui("steak")))
	_check("planet 1 actors bound (%d)" % m.actors.actors.size(), m.actors.actors.size() > 20)
	var lasers: Array = m.loader.resolve(162)
	_check("startup script: laser fences solid (%d)" % lasers.size(), lasers.size() > 0 and lasers.all(func(o): return o.solid))

	# behaviour scripts run one instruction per tick: let the door set-up scripts (16; 1C; 1D; 09) run
	await _wait(0.5)
	# door id 154: T29 opens it (SOLID_OFF, ACTOR_GOTO label 1 -> morph, SET_VAR 1); again closes it
	var door: WorldObj = m.loader.resolve(154)[0]
	m.vm.object_event(EventVM.Ev.ACTION, door, 99)
	await _wait(2.0)
	_check("door opens: var=1, not solid, morph %s -> %s at end (frame %.0f of 0..31)" % [
			door.morph_src.name if door.morph_src else "?", door.morph_dst.name if door.morph_dst else "?", door.morph_frame],
		door.var_byte == 1 and not door.solid and door.morph_frame >= WorldObj.MORPH_MAX
		and door.morph_src != null and door.morph_dst != null and door.morph_src != door.morph_dst)
	m.vm.object_event(EventVM.Ev.ACTION, door, 99)
	await _wait(2.0)
	# C4: T29 closes with ACTOR_GOTO 2 + ACTOR_FWD; the script's `09` makes the door solid again (mode 6)
	_check("door closes: var=0, morph back at 0 (frame %.0f), solid again after its stop (C4: %s)" % [door.morph_frame, door.solid],
		door.var_byte == 0 and door.morph_frame <= 0.0 and door.solid)
	# C5: all 8 PORTE3 doors (script 158: 16; 1C 751,752; 19 0; 09) stay closed at startup
	var porte3: Array = m.loader.resolve(158)
	_check("C5: the %d PORTE3 doors start closed (frames %s) and solid" % [porte3.size(), porte3.map(func(o): return int(o.morph_frame))],
		porte3.size() == 8 and porte3.all(func(o): return o.morph_frame == 0.0 and o.solid))

	# script -39 parks object 39 (reset; stop_self) until the game jumps it to label 1: then it patrols
	var walker: WorldObj = m.loader.objects[39]
	var p0 := walker.pos
	await _wait(0.5)
	var parked := walker.pos.distance_to(p0) < 1.0
	m.actors.goto_label(walker, 1)
	await _wait(1.5)
	_check("object 39 parked, then patrols after ACTOR_GOTO 1 (%.0f units)" % walker.pos.distance_to(p0),
		parked and walker.pos.distance_to(p0) > 10.0)
	m.queue_free()
	await get_tree().process_frame


## C2: the collision grid holds exactly the objects with 99 < id < 800 (1F65:0A91); NPC bodies block
## with a creature box only; hiding an object doesn't change its collision.
func _collision_grid() -> void:
	var m = await _spawn(1)
	var bad := []
	for wo: WorldObj in m.world.objects:
		if wo.collision == null or wo.in_store:
			continue
		var expect := wo.id > 99 and wo.id < 800 and wo.ground_model() != null
		if wo.index == m.world.player_start_index or wo.id in [162, 163, 168]:
			continue  # the laser fences: made solid by the start script (SOLID_ON)
		if wo.solid != expect:
			bad.append("%s#%d id %d" % [wo.model_name, wo.index, wo.id])
	_check("C2/W1: solid exactly for 99 < id < 800 with a ground-touching edge (mode 2) at load (mismatches: %s)" % [bad.slice(0, 5)], bad.is_empty())
	var off_ground := []
	for name in ["MA.3D", "JFENETRE.3D", "TAB01.3D", "PLATER.3D", "FLECHE.3D", "VOLANT.3D", "RADHUMAN.3D"]:
		for o: WorldObj in m.world.objects:
			if o.model_name == name and not o.in_store and o.solid:
				off_ground.append("%s#%d" % [name, o.index])
	var houses: Array = m.world.objects.filter(func(o): return o.model_name in ["MAISON.3D", "MURH.3D"] and not o.in_store)
	_check("W1: MA/JFENETRE/TAB/PLATER/FLECHE/VOLANT/RADHUMAN not solid at load (solid: %s), houses and walls (x%d) are" % [off_ground, houses.size()],
		off_ground.is_empty() and houses.size() > 0 and houses.all(func(o): return o.solid and o._col_ground))
	var inv: Array = m.world.objects.filter(func(o): return o.model_name == "MURINVIS.3D" and not o.in_store)
	var lien: Array = m.world.objects.filter(func(o): return o.model_name == "LIEN.3D" and not o.in_store)
	var blocking := inv.size() > 0 and lien.size() > 0
	for o: WorldObj in inv + lien:
		blocking = blocking and o.solid and not o.collision.disabled and (o.root.collision_layer & WorldLoader.WALL_LAYER) != 0
	_check("C2: invisible walls (MURINVIS x%d) and LIEN (x%d) block (wall layer)" % [inv.size(), lien.size()], blocking)
	var item_obj: WorldObj = null
	for it in GameState.items:
		var w := int(it.world_obj)
		if w > 0 and w < m.world.objects.size() and m.world.objects[w].id >= 850 and not m.world.objects[w].in_store:
			item_obj = m.world.objects[w]
			break
	_check("C2: items are not solid (%s id %d): pick-only shape" % [item_obj.model_name if item_obj else "?", item_obj.id if item_obj else 0],
		item_obj != null and not item_obj.solid and item_obj.root.collision_layer == WorldLoader.PICK_LAYER)
	var npc: Dictionary = GameState.npc_table.filter(func(n): return not m.world.objects[int(n.obj_index)].in_store)[0]
	var body: WorldObj = m.world.objects[int(npc.obj_index)]
	_check("C2/M20: NPC body has no grid shape, a 35-unit creature box instead",
		body.collision == null and body.creature_box != null and not body.creature_box.disabled
		and absf(body.creature_box.shape.size.x / 2.0 + WorldLoader.PLAYER_RADIUS - 35.0 * Model3D.unit_scale) < 0.01)
	var fence: WorldObj = m.loader.resolve(162)[0]
	fence.hidden = true
	fence.sync()
	_check("hiding an object keeps its collision (the grid ignores visibility)", not fence.collision.disabled)
	fence.hidden = false
	fence.sync()
	# SOLID_ON on an object already solid with its load-time ground-edge shape (mode 2) rasterises the full
	# shape (0E4F:1232..127A -> 1F65:067C mode 1); a plain sync keeps the ground shape
	var house: WorldObj = houses[0]
	var faces0: int = house.collision.shape.get_faces().size()
	house.sync()
	var kept: bool = house._col_ground and house.collision.shape.get_faces().size() == faces0
	m.vm.code = PackedByteArray([0x1F, 0, 0, 0x00])
	m.vm.code.encode_s16(1, -house.index)
	m.vm.run(0, null)
	var faces1: int = house.collision.shape.get_faces().size()
	_check("SOLID_ON on %s#%d (solid with its ground-edge shape) switches to the full shape (%d -> %d faces, ground shape kept by a sync: %s)" % [
			house.model_name, house.index, faces0 / 3, faces1 / 3, kept],
		kept and house.solid and not house._col_ground and faces1 > faces0)
	m.queue_free()
	await get_tree().process_frame
	await _filvert()


## W1: the planet 2 FILVERT green fences (id 188) stand above the ground, so the load-time grid (mode 2)
## leaves them out; the generator scripts only hide them (FX_OBJ -166 0 0), so a hidden one never blocks;
## SOLID_ON (mode 1, full shape) would make one solid.
func _filvert() -> void:
	var m = await _spawn(2)
	await get_tree().physics_frame
	var fence: WorldObj = m.world.objects[166]
	# does this fence itself block a wall-layer ray across it (at the CombatSystem.blocked heights)?
	var across := func() -> bool:
		var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
		var c := WorldLoader.to_godot(fence.pos)
		for d in [Vector3(4.5, 0, 0), Vector3(0, 0, 4.5)]:
			for h in CombatSystem.BLOCK_HEIGHTS:
				var q := PhysicsRayQueryParameters3D.create(c - d + Vector3(0, h, 0), c + d + Vector3(0, h, 0), WorldLoader.WALL_LAYER)
				q.hit_back_faces = true
				var hit := space.intersect_ray(q)
				while not hit.is_empty() and hit.collider != fence.root:
					q.exclude = q.exclude + [hit.rid]
					hit = space.intersect_ray(q)
				if not hit.is_empty():
					return true
		return false
	var load_ok: bool = fence.model_name == "FILVERT.3D" and fence.id == 188 and not fence.solid \
		and (fence.root.collision_layer & WorldLoader.WALL_LAYER) == 0 and not across.call()
	_check("W1: FILVERT fence #166 not solid at load (solid %s, layer %d)" % [fence.solid, fence.root.collision_layer], load_ok)
	fence.hidden = true  # the generator's FX_OBJ -166 0 0
	fence.sync()
	await get_tree().physics_frame
	_check("W1: a hidden FILVERT fence doesn't block (layer %d)" % fence.root.collision_layer,
		not across.call() and fence.root.collision_layer == 0)
	fence.hidden = false
	fence.solid = true  # SOLID_ON -166 (0E4F:1232: mode 1, the full shape)
	fence.sync()
	await get_tree().physics_frame
	_check("W1: SOLID_ON makes the FILVERT fence solid (full shape)", across.call() and not fence._col_ground)
	m.queue_free()
	await get_tree().process_frame
	var m4 = await _spawn(4)
	var grotte: Array = m4.world.objects.filter(func(o): return o.model_name == "GROTTE.3D")
	_check("W1: planet 4 GROTTE (id 750) not solid at load", grotte.size() == 1 and not grotte[0].solid)
	# the hint mural (object 228): the remake look bakes the remake ROBOT and TETE03 models into a relief on the slab,
	# inside the original footprint; the hidden root keeps the original model (collision, classic look)
	var gv: MeshInstance3D = grotte[0].visual if grotte.size() == 1 else null
	var gd: MeshInstance3D = gv.get_node_or_null("Detail") if gv else null
	var gbox: AABB = gd.mesh.get_aabb() if gd and gd.mesh else AABB()
	var gfoot := AABB(Vector3(-2.56, 0.25, -0.4), Vector3(5.12, 2.6, 0.52))
	_check("W1: GROTTE 228 hint mural shows the remake ROBOT and TETE03 (%s, aabb %s)" % [gv.get_meta("mural_relief", []) if gv else "-", gbox],
		grotte.size() == 1 and grotte[0].index == 228 and gd != null and gv.get_meta("mural_relief", []) == ["ROBOT", "TETE03"]
		and gfoot.encloses(gbox) and gbox.size.x > 4.5 and gd.mesh.get_surface_count() >= 5
		and gv.mesh != null and is_equal_approx(gv.mesh.get_aabb().size.x, grotte[0].model.aabb().size.x))
	m4.queue_free()
	await get_tree().process_frame


## N9-N12 on synthetic scripts driven tick by tick (2A8E:030B).
func _actor_vm() -> void:
	var m = await _spawn(1)
	var acts: ActorSystem = m.actors
	acts.set_process(false)
	var wo: WorldObj = m.world.objects[m.world.player_start_index]
	var mk := func(code: Array) -> ActorSystem.Actor:
		var a := ActorSystem.Actor.new()
		a.obj = wo
		a.code = code.map(func(c): return {"op": c[0], "a": c[1], "b": c[2], "c": c[3], "d": c[4]})
		return a
	# N9: one instruction per tick; `04 d` = d+1 ticks; labels cost a tick of their own
	wo.pos = Vector3.ZERO
	var a: ActorSystem.Actor = mk.call([[0x03, 1, 0, 0, 0], [0x04, 0, 0, 0, 2], [0x03, 10, 0, 0, 0], [0x08, 0, 0, 0, 1],
		[0x03, 100, 0, 0, 0], [0x09, 0, 0, 0, 0]])
	var xs := []
	for t in 7:
		acts.tick_actor(a)
		xs.append(int(wo.pos.x))
	_check("N9: one instruction per tick, wait d = d+1 ticks (x per tick %s)" % [xs], xs == [1, 1, 1, 1, 11, 11, 111])
	# N12: a stopped actor keeps its velocity but doesn't integrate; ACTOR_START resumes it
	wo.pos = Vector3.ZERO
	a = mk.call([[0x01, 2, 0, 0, 0], [0x09, 0, 0, 0, 0]])
	for t in 4:
		acts.tick_actor(a)
	var stopped_x := wo.pos.x
	a.wait = 0  # what ACTOR_START does
	a.pc = 1
	acts.tick_actor(a)  # executes 09 again: stop
	var kept := a.velocity == Vector3(2, 0, 0)
	a.wait = 0
	a.code = [{"op": 0x04, "a": 0, "b": 0, "c": 0, "d": 5}]
	a.pc = 0
	acts.tick_actor(a)
	acts.tick_actor(a)
	_check("N12: stop keeps velocity without integrating (x %.0f after 4 ticks), start resumes (x %.0f)" % [stopped_x, wo.pos.x],
		stopped_x == 2.0 and kept and wo.pos.x == 6.0)
	# N12: a disabled actor (NPC-owned) ignores ACTOR_START/GOTO
	a.disabled = true
	wo.pos = Vector3.ZERO
	a.wait = 0
	acts.tick_actor(a)
	_check("N12: disabled actor stays put under ACTOR_START", wo.pos == Vector3.ZERO)
	a.disabled = false
	# N10: 0x02 acceleration, 0x10 oscillating velocity, 0x11 angular velocity
	wo.pos = Vector3.ZERO
	a = mk.call([[0x02, 1, 0, 0, 0], [0x04, 0, 0, 0, 100]])
	for t in 4:
		acts.tick_actor(a)
	var accel_x := wo.pos.x  # velocity 1, 2, 3, 4 -> x 10
	wo.pos = Vector3.ZERO
	a = mk.call([[0x10, 3, 0, 0, 2], [0x04, 0, 0, 0, 100]])
	var osc := []
	for t in 6:
		acts.tick_actor(a)
		osc.append(int(wo.pos.x))
	wo.m = Basis.IDENTITY
	a = mk.call([[0x11, 0, 4, 0, 0], [0x04, 0, 0, 0, 100]])
	for t in 10:
		acts.tick_actor(a)
	var f: Vector3 = wo.forward()
	var yaw := rad_to_deg(atan2(f.x, f.z))
	_check("N10: accel (x %.0f), oscillation (x %s), spin 4°/tick (yaw %.0f after 10 ticks)" % [accel_x, osc, yaw],
		accel_x == 10.0 and osc == [3, 0, -3, 0, 3, 0] and absf(yaw - 40.0) < 0.5)
	wo.m = wo.init_m
	wo.pos = wo.init_pos
	wo.sync()
	# N11: op 0x24 blocks the script until the morph (32 frames) reaches its end
	var door: WorldObj = m.loader.resolve(154)[0]
	var da := ActorSystem.Actor.new()
	da.obj = door
	da.code = [{"op": 0x1C, "a": 888, "b": 889, "c": 0, "d": 0}, {"op": 0x1D, "a": 0, "b": 0, "c": 0, "d": 0},
		{"op": 0x24, "a": 0, "b": 0, "c": 0, "d": 4}, {"op": 0x03, "a": 1, "b": 0, "c": 0, "d": 0},
		{"op": 0x09, "a": 0, "b": 0, "c": 0, "d": 0}]
	var p0: Vector3 = door.pos
	var ticks := 0
	while door.pos == p0 and ticks < 40:
		acts.tick_actor(da)
		ticks += 1
	_check("N11: `24 4` blocks the script until frame 31 (next instruction ran on tick %d, frame %.0f)" % [ticks, door.morph_frame],
		ticks == 11 and door.morph_frame == WorldObj.MORPH_MAX)
	# N10: planet 2 LOSANGE (object 460, script 205 `11 0,4,0`) spins 4°/tick: the zone-760 turret sweeps
	m.queue_free()
	await get_tree().process_frame
	m = await _spawn(2)
	var los: WorldObj = m.world.objects[460]
	await _wait(0.3)
	var y0 := CombatSystem.turret_yaw(los)
	await _wait(0.7)
	var y1 := CombatSystem.turret_yaw(los)
	_check("N10: planet 2 LOSANGE turret spins (yaw %.0f -> %.0f)" % [y0, y1], absf(fposmod(y1 - y0 + 180.0, 360.0) - 180.0) > 10.0)
	m.queue_free()
	await get_tree().process_frame


func _teleporters() -> void:
	for case in [[1, 348, 38, 4], [4, 124, 10, 2], [2, 491, 21, 4]]:
		var m = await _spawn(case[0])
		var tele: WorldObj = m.loader.objects[case[1]]
		# without the exit badge: refused
		m.vm.object_event(EventVM.Ev.ACTION, tele, 99)
		await _wait(0.2)
		var refused: bool = m.last_teleport == 0
		# with it: consumed, destination set
		GameState.item(case[2]).in_inventory = 1
		m.vm.object_event(EventVM.Ev.ACTION, tele, 99)
		await _wait(0.5)
		_check("planet %d teleporter: refused without badge, then -> planet %d (got %d), badge consumed" % [case[0], case[3], m.last_teleport],
			refused and m.last_teleport == case[3] and int(GameState.item(case[2]).in_inventory) == 0)
		m.queue_free()
		await get_tree().process_frame


func _traps() -> void:
	# planet 2 tractor beam: zone 112 grabs the player's body (lock) and carries it; then "captured"
	var m = await _spawn(2)
	m.vm.zone_event(EventVM.Ev.ZONE_ENTER, 112, m.player_obj())
	await _wait(0.5)
	var p0: Vector3 = m.player.global_position
	var locked: bool = m._locked_body != null and not m.player.controls_enabled
	await _wait(1.5)
	var moved: float = m.player.global_position.distance_to(p0)
	_check("tractor beam locks and carries the player (%.1f m)" % moved, locked and moved > 1.0)
	await _wait(6.0)
	_check("carried player ends up captured (life %d)" % m.stats.life, m.stats.life == 0)
	m.queue_free()
	await get_tree().process_frame

	# pushing wall (script -197): turning solid on top of the player crushes
	m = await _spawn(2)
	var wall: WorldObj = m.world.objects[197]
	m.player.global_position = WorldLoader.to_godot(wall.pos) + Vector3(0, 0.1, 0)
	await get_tree().physics_frame
	m._on_actor_event(wall, 2)
	_check("wall turning solid on the player crushes (solid %s, life %d)" % [wall.solid, m.stats.life],
		wall.solid and m.stats.life == 0)
	m._on_actor_event(wall, 3)
	_check("wall turns non-solid again", not wall.solid)
	m.queue_free()
	await get_tree().process_frame


## Walking into a wall costs 1 life per 70 ms tick of contact; walking in the open costs nothing.
func _wall_bump() -> void:
	var m = await _spawn(1)
	var wall: WorldObj = null
	for wo in m.world.objects:
		if wo.model_name.begins_with("MUR") and wo.model_name != "MURINVIS.3D" and not wo.in_store 				and not wo.hidden and wo.collision and wo.model.aabb().size.x > 3.0:
			wall = wo
			break
	if wall == null:
		_check("found a wall to walk into", false)
		m.queue_free()
		await get_tree().process_frame
		return
	# stand 1.5 m in front of the wall, facing it
	var wpos: Vector3 = wall.root.global_position + Vector3(0, 0, 0)
	var normal: Vector3 = wall.root.global_basis.z.normalized()
	m.player.global_position = wpos + normal * 1.5 + Vector3(0, 0.1, 0)
	m.player.look_at(Vector3(wpos.x, m.player.global_position.y, wpos.z), Vector3.UP)
	await get_tree().physics_frame
	var life0: int = m.stats.life
	m.sound_log.clear()
	Input.action_press("move_forward")
	await _wait(1.5)
	Input.action_release("move_forward")
	var lost_wall: int = life0 - m.stats.life
	var bumps: int = m.sound_log.count([1, 0])
	_check("each wall bump plays sound 1 at the file's rate (20C2:1572): %d bumps, %d lost" % [bumps, lost_wall],
		bumps >= 5 and bumps == lost_wall and not m.sound_log.has([1, 3500]))
	# open ground: turn around and walk away (let the last pending bump tick settle first); walls are
	# now the original's collision grid (invisible walls and fences included) and NPCs block with their
	# 35-unit creature box, so freeze the patrols and pick a free direction
	m.actors.set_process(false)
	m.npc_ai.set_process(false)
	var me := WorldLoader.to_original(m.player.global_position)
	for n in GameState.npc_table:
		var body: WorldObj = m.world.objects[int(n.obj_index)]
		if body.distance_to(me) < 200.0:
			body.pos.x += 3000.0  # out of the way (a creature box would cost life too)
			body.sync()
	m.player.rotate_y(PI)
	for k in 8:
		var from: Vector3 = m.player.global_position + Vector3(0, Player.EYE_HEIGHT, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from - m.player.global_basis.z * 6.0)
		q.exclude = [m.player.get_rid()]
		if m.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			break
		m.player.rotate_y(PI / 4.0)
	await _wait(0.2)
	life0 = m.stats.life
	Input.action_press("move_forward")
	await _wait(0.8)
	Input.action_release("move_forward")
	var lost_open: int = life0 - m.stats.life
	_check("walking into a wall costs life (%d lost), open ground doesn't (%d lost)" % [lost_wall, lost_open],
		lost_wall >= 5 and lost_open == 0)
	m.queue_free()
	await get_tree().process_frame


## Instance flag 0x8000 = "present": planet 4's startup SPECIAL 4 removes the terminal and the cave on the
## second visit only; ITEM_TAKE drops the item's object visibly at the player.
func _presence() -> void:
	GameState.planet4_visits = 1
	var m = await _spawn(4)
	var first: bool = not m.world.objects[124].hidden and not m.world.objects[228].hidden
	var first141: bool = m.world.objects[141].hidden
	m.queue_free()
	await get_tree().process_frame
	GameState.planet4_visits = 2
	m = await _spawn(4)
	var second: bool = m.world.objects[124].hidden and m.world.objects[228].hidden
	_check("planet 4: terminal and cave present on visit 1, removed on visit 2 (way to the Malkout opens)", first and second)
	# the start script's SPECIAL 4 141 124 / 4 228 0 clears the present flag of objects 141, 124, 228 and 0 by
	# index (0E4F:1DBB..1DED) once [0x3BA] >= 2
	_check("planet 4 visit 2: SPECIAL 4 also hides object 141 (%s#141, hidden on visit 1: %s, on visit 2: %s)" % [
			m.world.objects[141].model_name, first141, m.world.objects[141].hidden],
		m.world.objects[141].hidden and m.world.objects[0].hidden)
	# ITEM_TAKE (op 0x17 in the .DAT VM) on the carried stun gun
	var it := -1
	for x in GameState.items:
		if int(x.in_inventory) == 1 and int(x.world_obj) > 0:
			it = int(x.index)
			break
	if it < 0:
		it = 6
		GameState.item(it).in_inventory = 1
	var wo: WorldObj = m.world.objects[int(GameState.item(it).world_obj)]
	m.vm.code = PackedByteArray([0x17, it, 0x00])
	m.vm.run(0, null)
	var me := WorldLoader.to_original(m.player.global_position)
	_check("ITEM_TAKE drops the item visibly at the player (%s)" % GameState.item_name(it),
		int(GameState.item(it).in_inventory) == 0 and not wo.hidden and not wo.in_store and wo.distance_to(me) < 40)
	GameState.planet4_visits = 0
	m.queue_free()
	await get_tree().process_frame


## N4: FX timers and params (0E4F:047C, 07A4:2267), stepped by hand (no awaits in between).
func _fx_decay() -> void:
	var m = await _spawn(1)
	var objs: Array = m.world.objects.filter(func(o): return not o.hidden and not o.in_store and o.visual != null)
	var steps := func(o: WorldObj) -> int:
		for i in 200:
			if o.fx == 0:
				return i
			m.vm._fx_decay(o)
		return -1
	var a: WorldObj = objs[0]
	m.vm._fx(a, 6, 10)  # colour for 10 ticks (param 0: plain countdown)
	var na: int = steps.call(a)
	var b: WorldObj = objs[1]
	m.vm._fx(b, 10, 99)  # dissolve: param 0x80 - 0x20 per tick, hidden at the end
	var nb: int = steps.call(b)
	var c: WorldObj = objs[2]
	m.vm._fx(c, 11, 99)  # shrink: param 0x20 - 2 per tick (the 99 timer never counts)
	m.vm._fx_decay(c)
	var half: float = c.visual.scale.x
	var nc: int = steps.call(c) + 1
	var d: WorldObj = objs[3]
	m.vm._fx(d, 6, 99)  # 99 = permanent
	for i in 50:
		m.vm._fx_decay(d)
	_check("N4: FX 6/10 clears after %d ticks (10), FX 10 hides after %d (4, hidden %s), FX 11 shrinks (%.2f after 1) and hides after %d (16, hidden %s), FX 6/99 stays (%x)" % [
			na, nb, b.hidden, half, nc, c.hidden, d.fx],
		na == 10 and nb == 4 and b.hidden and nc == 16 and c.hidden and absf(half - 30.0 / 32.0) < 0.01 and d.fx == 1 << 6)
	# bit 0 sets no flag and keeps the param; FX n 0 zeroes the shared timer and the other looks stay on
	var e: WorldObj = objs[4]
	m.vm._fx(e, 3, 50)  # colour cycling, param 0x20
	m.vm._fx(e, 0, 1)   # "present": timer 1, no flag, param kept
	var e_fx := e.fx
	m.vm._fx(e, 6, 40)
	m.vm._fx(e, 6, 0)   # clears bit 6, timer 0: the decay stops, bit 3 stays
	for i in 20:
		m.vm._fx_decay(e)
	_check("N4: FX 0 sets no flag (%x), FX n 0 leaves the other bits on (%x, timer %d)" % [e_fx, e.fx, e.fx_timer],
		e_fx == 1 << 3 and e.fx == 1 << 3 and e.fx_timer == 0)
	m.queue_free()
	await get_tree().process_frame


## M9: rooms from list A (20C2:06AC), room bytes, the player's room and the NPC fire gate.
func _rooms() -> void:
	var m = await _spawn(1)
	var r: Rooms = m.rooms
	var b0: Dictionary = r.boxes[0] if r.boxes.size() > 0 else {}
	# room 1 = MAISON #44, raw X [645, 755], Z [-505, -400] (quarter units 161..188, -127..-100)
	var ok_box: bool = r.boxes.size() == 11 and b0.owner.index == 44 and b0.x1 == 161 and b0.x2 == 188 		and b0.z1 == -127 and b0.z2 == -100
	var npc5: Dictionary = GameState.npc_by_table_index(5)
	var wo5: WorldObj = m.world.objects[int(npc5.obj_index)]
	var owner: WorldObj = b0.owner
	_check("M9: planet 1 has %d rooms, room 1 = obj %d box %s..%s; NPC 5 in room %d (11); a house is in no room (%d)" % [
			r.boxes.size(), owner.index, Vector2(b0.x1, b0.z1), Vector2(b0.x2, b0.z2), wo5.room, owner.room],
		ok_box and wo5.room == 11 and owner.room == 0)
	var inside := Vector3((b0.x1 + b0.x2) * 2.0, 0, (b0.z1 + b0.z2) * 2.0)
	_check("M9: player room inside house 1 = %d, outside = %d; NPC 5 fires outside %s, from room 11 %s" % [
			r.player_room(inside), r.player_room(Vector3(0, 0, 0)), Rooms.can_fire(wo5, -1), Rooms.can_fire(wo5, 10)],
		r.player_room(inside) == 0 and r.player_room(Vector3(0, 0, 0)) == -1 and not Rooms.can_fire(wo5, -1)
		and Rooms.can_fire(wo5, 10))
	var list_b: Array = GameState.world_data.get("background_ids", []).map(func(x): return int(x))
	var b_objs: Array = m.world.objects.filter(func(o): return o.id in list_b)
	_check("M9: list-B objects are 'everywhere' (%d objects, all 0xFF: %s)" % [b_objs.size(), b_objs.all(func(o): return o.room == Rooms.EVERYWHERE)],
		b_objs.size() > 0 and b_objs.all(func(o): return o.room == Rooms.EVERYWHERE))
	# outside view: the crosshair ray passes the player's own capsule
	m.player.set_external(true)
	m.player.camera.rotation.x = -0.3
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check("outside view: the crosshair doesn't hit the player (%s)" % m.player.target(), m.player.target() != m.player)
	m.player.set_external(false)
	m.queue_free()
	await get_tree().process_frame
	m = await _spawn(2)
	var start := WorldLoader.to_original(m.player.global_position)
	_check("M9: planet 2 has %d rooms, the player starts in room index %d (17 = MAIMAIRE #414)" % [m.rooms.boxes.size(),
			m.rooms.player_room(start)], m.rooms.boxes.size() == 18 and m.rooms.player_room(start) == 17)
	m.queue_free()
	await get_tree().process_frame


## SOUND vs (20C2:0008): a source object plays only when it was drawn; 999 = anywhere.
func _sound_sources() -> void:
	var m = await _spawn(1)
	var snd := -1
	for i in m.vm.sounds.size():
		if i != 2 and m.vm.sounds[i] != "" and ResourceLoader.exists("res://data/sounds/%s.wav" % m.sound_file(m.vm.sounds[i])):
			snd = i
			break
	var count := func() -> int: return m.get_children().filter(func(c): return c is AudioStreamPlayer3D).size()
	var far: WorldObj = null
	var me := WorldLoader.to_original(m.player.global_position)
	for wo in m.world.objects:
		if not wo.hidden and not wo.in_store and absf(wo.pos.x - me.x) > 600:
			far = wo
			break
	var n0: int = count.call()
	m.vm._sound(snd, -(1000 + far.index), 0, null)  # far away: not drawn -> silent
	var n1: int = count.call()
	m.vm._sound(snd, 1999, 0, null)  # anywhere
	var n2: int = count.call()
	_check("SOUND: a far source is silent (%d -> %d), 999 plays anywhere (-> %d)" % [n0, n1, n2], snd >= 0 and n1 == n0 and n2 == n0 + 1)
	# armed tools play the item's sound on each tick they act (07A4:25D5): planet 1 item 19 is a recharger
	# with sound 11; a tool used on an object plays it too (07A4:20B2)
	var it := GameState.item(19)
	var tool_ok := int(it.kind) == 4 and int(it.sound) == 11
	GameState.hand.tool = 19
	it.charge = 5
	m.stats.charge = 10
	m._armed_hand = "tool"
	m.sound_log.clear()
	m._tool_tick()
	var ticked: bool = m.sound_log == [[11, 0]]
	m._armed_hand = ""
	var target := Node.new()
	target.set_meta("obj_index", far.index)
	m.player.global_position = far.root.global_position + Vector3(0, 0.1, 0)
	m.sound_log.clear()
	m._on_use(target)
	target.free()
	_check("tool sound: armed recharger tick %s, used on an object %s" % [ticked, m.sound_log],
		tool_ok and ticked and m.sound_log.has([11, 0]))
	m.queue_free()
	await get_tree().process_frame
	# planet 4's table has no "*NN" speaker prefix: every table entry must still resolve to a file
	for planet in [1, 2, 4]:
		m = await _spawn(planet)
		var missing: Array = m.vm.sounds.filter(func(s): return s != "" \
			and not ResourceLoader.exists("res://data/sounds/%s.wav" % m.sound_file(s)))
		m.sound_log.clear()
		m.play_sound(1, null, 0)
		_check("planet %d: every sound table entry resolves (missing %s), sound 1 plays" % [planet, missing],
			missing.is_empty() and m.sound_log == [[1, 0]])
		m.queue_free()
		await get_tree().process_frame


## PC-speaker effects (EMPIRE.MUS via 2FCC:007B), the repeat count (driver cs:[7F0]), one channel
## ([0x1968]) and the suffocation cadence (every 4th 20C2:0FE0 call).
func _sound_channel() -> void:
	# the ISR port against reveng ge/tools/music.py speaker_effect_freqs: ticks per effect and effect 1's sum
	var f1 := SpeakerFx.freqs(1)
	var sum := 0.0
	for f in f1:
		sum += f
	var lens := [0, 1, 6].map(func(i): return SpeakerFx.freqs(i).size())
	_check("speaker effects: ticks %s (144/607/2544), effect 1 sum %.1f (197670.7), first tone %.1f Hz" % [lens, sum, f1[0]],
		lens == [144, 607, 2544] and absf(sum - 197670.7) < 1.0 and absf(f1[0] - 495.1) < 0.1)
	var s1 := SpeakerFx.stream(1)
	_check("effect 1 renders %.3f s" % s1.get_length(), absf(s1.get_length() - 0.607) < 0.01)
	var m = await _spawn(1)
	var music0: bool = Music.enabled
	var players := func() -> Array: return get_tree().get_nodes_in_group("game_sound")
	# sound 255 plays speaker effect 1 with the music on too (remake: the original is silent with AdLib)
	Music.enabled = true
	m.stop_sound()
	m.sound_log.clear()
	m.play_sound(255, null, 0)
	var fx: Array = players.call()
	_check("item sound 255 plays speaker effect 1 with music on %s" % [m.sound_log],
		m.sound_log == [[255, 0]] and fx.size() == 1 and fx[0] is AudioStreamPlayer
		and fx[0].stream == SpeakerFx.stream(1) and m.sound_playing())
	# one channel: a new sample cuts the effect, then the sample before it
	m.play_sound(1, null, 0)
	m.play_sound(11, null, 3000)
	var one: Array = players.call()
	_check("one channel: %d sound(s) left after three" % one.size(),
		one.size() == 1 and one[0] is AudioStreamPlayer3D and m.sound_playing())
	# repeat count: 1 = once; the SOUND digit 3 plays three times; 0 = 0x7FFF (loop until cut)
	m.vm._sound(4, 3999, 0, null)
	var p: Node = players.call()[0]
	var left0: int = p.get_meta("plays_left")
	p.stop()
	p.finished.emit()
	var replayed: bool = p.playing and p.get_meta("plays_left") == 2
	m.play_sound(4, null, 0, 0)
	var looping: int = players.call()[0].get_meta("plays_left")
	var q: Node = players.call()[0]
	q.set_meta("plays_left", 1)
	q.stop()
	q.finished.emit()
	_check("repeat count: SOUND 4 3999 plays %d times (replayed %s), count 0 -> %d, freed after the last %s" % [left0, replayed, looping, not m.sound_playing()],
		left0 == 3 and replayed and looping == 0x7FFF and not m.sound_playing() and players.call().is_empty())
	Music.enabled = music0
	# suffocation: every 4th stat update (two a tick) with no oxygen costs 1 life and a tone
	var st: SurvivalStats = m.stats
	st.set_process(false)
	st.oxygen = 0
	st.temperature = 10
	st.resting = false
	st.moving = false
	st.oxygen_interval = 1000
	st.fatigue = 50  # no heal from fatigue dropping below 0
	var life0: int = st.life
	var n0: int = st.suffocated
	for i in 20:
		st.tick()
	_check("suffocation: 20 ticks -> %d tones, life -%d (every 2nd tick)" % [st.suffocated - n0, life0 - st.life],
		st.suffocated - n0 == 10 and life0 - st.life == 10)
	m.queue_free()
	await get_tree().process_frame


## Remake: hazard bands around the harmful zones (scripts/art/danger_cordon.gd), derived from the trigger
## data; the German data gives the same set; ZONE_OFF hides a zone's bands, ZONE_ON shows them again.
func _danger_cordons() -> void:
	var expected := {1: [106, 111], 2: [112, 115, 117], 4: [113, 115]}
	for planet: int in expected:
		var m = await _spawn(planet)
		var node: DangerCordon = m.loader.get_node_or_null("DangerCordons")
		await get_tree().process_frame
		var ids: Array = []
		var records := 0
		for z in m.loader.zones:
			if int(z.id) in expected[planet]:
				records += 1
		if node:
			for b in node.bands:
				if int(b.id) not in ids:
					ids.append(int(b.id))
		ids.sort()
		var de_path := "res://data/worlds/MONDE%dE_entities.json" % planet
		var de: Dictionary = DangerCordon.hazard_zones(JSON.parse_string(FileAccess.get_file_as_string(de_path)), m.loader.data)
		var de_ids: Array = de.keys().map(func(k): return int(k))
		de_ids.sort()
		_check("planet %d danger cordons for zones %s (%d bands, %d records), German data %s" % [planet, ids,
				node.bands.size() if node else 0, records, de_ids],
			node != null and ids == expected[planet] and node.bands.size() == records and de_ids == expected[planet]
			and node.shown_ids().size() == records)
		var zid: int = expected[planet][0]
		m.vm._zone_set(zid, true)  # ZONE_OFF
		await get_tree().process_frame
		var hidden: bool = zid not in node.shown_ids() and node.shown_ids().size() > 0
		m.vm._zone_set(zid, false)  # ZONE_ON
		await get_tree().process_frame
		_check("planet %d zone %d cordon hidden after ZONE_OFF, shown after ZONE_ON" % [planet, zid],
			hidden and zid in node.shown_ids())
		m.queue_free()
		await get_tree().process_frame


## Remake: looks on the objects whose "player near" (ACTION 97) trigger harms the player (scripts/art/hazard_fx.gd),
## derived from the trigger data; the German data gives the same set; an effect hides with its object and when
## an id-keyed trigger can no longer fire. Planet 1: the three PLATER plates (life -2/tick), box half = model
## radius 1 (.3D header word 5) + 50 = 51 (1B7D:1DB7), about the plate's own edge (50).
func _hazard_fx() -> void:
	# planet -> {object index: look}
	var expected := {
		1: {59: "electric", 92: "electric", 93: "electric"},
		2: {401: "electric", 402: "electric", 403: "electric", 404: "electric", 405: "electric", 406: "electric",
			407: "electric", 408: "electric", 409: "electric", 410: "electric", 411: "electric", 462: "electric",
			463: "electric", 464: "electric", 447: "gas", 448: "heat", 449: "cold", 450: "heat"},
		4: {},
	}
	for planet: int in expected:
		var m = await _spawn(planet)
		var node: HazardFX = m.loader.get_node_or_null("HazardFX")
		await get_tree().process_frame
		var got := {}
		var sizes: Array = []
		if node:
			for e in node.effects:
				got[int(e.obj.index)] = String(e.kind)
				sizes.append("%d:%.0f" % [int(e.obj.index), HazardFX.near_half(e.obj)])
		var de_path := "res://data/worlds/MONDE%dE_entities.json" % planet
		var fr: Dictionary = HazardFX.hazards(GameState.world_data)
		var de: Dictionary = HazardFX.hazards(JSON.parse_string(FileAccess.get_file_as_string(de_path)))
		var want: Dictionary = expected[planet]
		_check("planet %d hazard looks %s (box half %s), German data %s" % [planet, got, sizes, de],
			got == want and fr == de and (node == null) == want.is_empty()
			and (node == null or node.shown().size() == want.size()))
		if node == null:
			m.queue_free()
			await get_tree().process_frame
			continue
		if planet == 1:
			var plates: Array = [59, 92, 93].map(func(i): return HazardFX.near_half(m.loader.objects[i]))
			var bolts: MeshInstance3D = node.effects[0].node.get_node("Bolts")
			var ext: float = bolts.mesh.get_aabb().size.x / Model3D.unit_scale / 2.0
			_check("planet 1 PLATER boxes half %s (radius 1 + margin 50), lightning spans the box (%.1f)" % [plates, ext],
				plates.all(func(h): return is_equal_approx(h, 51.0)) and is_equal_approx(ext, 51.0))
		if planet == 2:
			var halves: Array = node.effects.map(func(e): return HazardFX.near_half(e.obj))
			_check("planet 2 hazard boxes (PLATEF, NULOS radius 1) all half 51: %s" % [halves],
				halves.all(func(h): return is_equal_approx(h, 51.0)))
		var first: Dictionary = node.effects[0]
		var wo: WorldObj = first.obj
		wo.hidden = true
		await get_tree().process_frame
		var hid: bool = wo.index not in node.shown() and not first.node.visible
		wo.hidden = false
		wo.in_store = true
		await get_tree().process_frame
		var stored: bool = wo.index not in node.shown()
		wo.in_store = false
		var id0 := wo.id
		wo.id = 0
		await get_tree().process_frame
		var id_gone: bool = int(first.key) < 0 or wo.index not in node.shown()
		wo.id = id0
		await get_tree().process_frame
		_check("planet %d hazard look of obj %d hidden with the object, in the store, without its id; back after" % [planet, wo.index],
			hid and stored and id_gone and wo.index in node.shown())
		m.queue_free()
		await get_tree().process_frame


## N1/W2: the original's model radius is .3D header word 5 (model+0x12, 2CB1:0150), a designer value.
## Touch reach |d| - R/2 < 75 per axis, strict (07A4:1F00..2053); "player near" |d| < R + 50 (1B7D:1DB7..1E04);
## crush |d| - 20 < R/2 (2243:1D6B..1E1D); talk per axis |d| < 75, no radius (07A4:09BD).
func _radius_rules() -> void:
	var m = await _spawn(2)
	var door: WorldObj = m.world.objects.filter(func(o): return o.model_name == "PORTE.3D" and not o.in_store)[0]
	var at := func(o: WorldObj, dx: float) -> void:
		m.player.global_position = WorldLoader.to_godot(Vector3(o.pos.x + dx, 0, o.pos.z))
	at.call(door, 89.0)
	var in89: bool = m._in_reach(door)
	at.call(door, 90.0)
	var in90: bool = m._in_reach(door)
	_check("reach: PORTE radius %d, |dx| 89 in reach, 90 not (75 + R/2 strict): %s %s" % [door.model.radius(), in89, in90],
		door.model.radius() == 30 and in89 and not in90)
	var beton: WorldObj = m.world.objects[30]
	var p := beton.pos
	var crush := [m._in_footprint(beton, p + Vector3(46.5, 0, 0)), m._in_footprint(beton, p + Vector3(47, 0, 0))]
	_check("crush: BETON radius %d, |dx| 46.5 crushed, 47 not: %s" % [beton.model.radius(), crush],
		beton.model_name == "BETON.3D" and beton.model.radius() == 55 and crush == [true, false])
	var obel_r: int = Model3D.load_model("OBELISQU.3D").radius()
	_check("radius = header word 5 (PLATER %d, PLATEF %d, OBELISQU %d, FILVERT %d)" % [Model3D.load_model("PLATER.3D").radius(),
		Model3D.load_model("PLATEF.3D").radius(), obel_r, Model3D.load_model("FILVERT.3D").radius()],
		Model3D.load_model("PLATER.3D").radius() == 1 and Model3D.load_model("PLATEF.3D").radius() == 1 and obel_r == 1
		and Model3D.load_model("FILVERT.3D").radius() == 80)
	m.queue_free()
	await get_tree().process_frame


func _language() -> void:
	var before := GameState.language
	GameState.set_version("B")
	GameState.load_planet(1)
	var fr := GameState.startup_message()
	var fr_alias := GameState.player_alias
	GameState.set_version("E")
	GameState.load_planet(1)
	var de := GameState.startup_message()
	_check("language switch: German data loads a different startup message, alias %s -> %s" % [fr_alias, GameState.player_alias],
		fr != "" and de != "" and fr != de and fr_alias == "Marcel Fastoche" and GameState.player_alias == "Ted Fost"
		and DialogueDB.open(1, "E") != null)
	GameState.set_language(before)
	GameState.load_planet(1)


## Coplanar overlapping polygons (painter's-algorithm details, e.g. the TAB paintings behind message 66) are
## stacked in draw order so they don't z-fight (Model3D.stack_offsets).
func _coplanar_stacks() -> void:
	var t5 := Model3D.load_model("TAB05.3D").stack_offsets(Vector3.FORWARD)
	var tom := Model3D.load_model("TOM.3D").stack_offsets(Vector3.FORWARD)
	var t6 := Model3D.load_model("TAB06.3D").stack_offsets(Vector3.FORWARD)
	_check("stack: TAB05 detail f2 one layer in front (-Z) of its background, f0 and lines unmoved: %s" % [t5],
		t5[2].is_equal_approx(Vector3(0, 0, -1)) and t5[0] == Vector3.ZERO and t5[1] == Vector3.ZERO)
	var t0 := Time.get_ticks_usec()
	var worst := 0.0
	var stacked := 0
	for f in DirAccess.get_files_at("res://data/models/"):
		var m := Model3D.load_model(f) if f.ends_with(".3D") else null
		if m == null:
			continue
		for v in m.stack_offsets():
			worst = maxf(worst, v.length())
			stacked += 1 if v != Vector3.ZERO else 0
	_check("stack: TOM details and TAB06's reverse-wound f4 also go to -Z (%s %s %s); all models: %d stacked faces, max layer %d, %d ms" % [
		tom[1], tom[2], t6[4], stacked, roundi(worst), (Time.get_ticks_usec() - t0) / 1000],
		tom[1].z < -0.99 and tom[2].z < -0.99 and t6[4].z < -0.99 and stacked > 20 and worst <= 4.0)


## Every original model has remake art or a declared covering system (scripts/art/art_coverage.gd), every
## model the game draws in the remake looks (level objects, projectiles, shot models, animal parts) is covered,
## and a replacement still shows its original model in the classic look (ClassicModels).
func _art_coverage() -> void:
	var Cov = load("res://scripts/art/art_coverage.gd")
	var missing := []
	var all: PackedStringArray = Cov.all_models()
	for n in all:
		if Cov.covering(n) == "":
			missing.append(n)
	_check("art coverage: all %d original models have art or a declared covering system (missing: %s)" % [all.size(), missing],
		all.size() >= 180 and missing.is_empty())
	# what the remake draws: level objects of every planet, enemy / turret projectiles, player shot models,
	# animal parts of every variant (their parts must have the animal rig's mesh)
	var used := {}
	for w in [1, 2, 4]:
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/worlds/MONDE%d.json" % w))
		for o in d.objects:
			used[String(o.model).get_basename().to_upper()] = "MONDE%d" % w
		var e = JSON.parse_string(FileAccess.get_file_as_string("res://data/worlds/MONDE%dB_entities.json" % w))
		for v in e.get("animal_variants_e", []):
			for m in v.get("models", []):
				used[String(m).get_basename().to_upper()] = "animal"
	var shots := {}
	for m in CombatSystem.MODELS.values() + [CombatSystem.TURRET_MODEL] + PlayerShot.MODELS.values():
		shots[String(m).get_basename().to_upper()] = true
		used[String(m).get_basename().to_upper()] = "shot"
	var bad := []
	for n in used:
		var c: String = Cov.covering(n)
		var ok := c != ""
		if shots.has(n):
			ok = c == "art"
		elif used[n] == "animal":
			ok = c == "animal_rig" and ResourceLoader.exists("res://art/animals/%s.res" % load("res://scripts/art/animal_parts.gd").canonical(n).to_lower())
		if not ok:
			bad.append("%s(%s:%s)" % [n, used[n], c])
	_check("art coverage: the %d models drawn in the remake (incl. %d shot models) have art or their system: %s" % [used.size(), shots.size(), bad],
		used.size() > 100 and shots.size() >= 10 and bad.is_empty())
	# the shot models: original hull kept (collision / classic look), art near the blockout, classic look switch
	var wrong := []
	for n in shots:
		var root := Model3D.instantiate(n + ".3D")
		var detail := root.get_node_or_null("Detail") as MeshInstance3D
		var bb := Model3D.load_model(n + ".3D").aabb()
		var grown := bb.grow(0.02)
		grown = grown.grow(maxf(bb.size.x, maxf(bb.size.y, bb.size.z)) * 0.25)
		var ok := ClassicModels.is_art(root) and detail != null and detail.mesh != null and (root as MeshInstance3D).mesh != null
		if ok:
			var ab := detail.mesh.get_aabb()
			ok = grown.has_point(ab.get_center()) and ab.intersects(bb.grow(0.01))
		if ok:
			ClassicModels.apply(root, true)
			ok = (root as GeometryInstance3D).layers == 1 and not detail.visible
			ClassicModels.apply(root, false)
			ok = ok and (root as GeometryInstance3D).layers == 0 and detail.visible
		if not ok:
			wrong.append(n)
		root.free()
	_check("art coverage: shot models keep the blockout hull, sit on it and switch to the original in the classic look: bad %s" % [wrong],
		wrong.is_empty())


## No invisible walls in the remake looks: every object solid at load on planets 1, 2 and 4 (its mode-2 ground-edge
## collision, WorldObj.ground_model, up to 2 m) lies inside the AABB of its own visible art (Detail and the other
## drawn children, not the undrawn blockout root) grown by 0.3 m. Declared exception: MURH, the inner lining face
## of a planet 1 house side wall, draws nothing (models_arch.gd murh): its footprint must lie inside the art of a
## MAISON / MAISNEW house instead. (The laser pylons' and flora's added prisms are remake collision, not checked.)
func _wall_art_cover() -> void:
	const TOL := 0.3
	var art_box := {}
	var bad := []
	var lined := 0
	var checked := 0
	for w in [1, 2, 4]:
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/worlds/MONDE%d.json" % w))
		var store: float = WorldLoader.STORE_X.get("MONDE%d" % w, -INF)
		var objs := []
		for o in d.objects:
			if float(o.pos[0]) < store:
				continue
			var wo := WorldObj.new()
			wo.index = int(o.index)
			wo.id = int(o.id)
			wo.model_name = String(o.model).to_upper()
			wo.pos = Vector3(o.pos[0], o.pos[1], o.pos[2])
			if o.has("matrix"):
				var m: Array = o.matrix
				wo.m = Basis(Vector3(m[0][0], m[1][0], m[2][0]), Vector3(m[0][1], m[1][1], m[2][1]),
					Vector3(m[0][2], m[1][2], m[2][2])).orthonormalized()
			elif o.has("yaw"):
				wo.m = WorldLoader.yaw_basis(float(o.yaw))
			wo.model = Model3D.load_model(wo.model_name)
			var xf := Transform3D((WorldObj.C * wo.m * WorldObj.C).orthonormalized(), WorldLoader.to_godot(o.pos))
			if not art_box.has(wo.model_name):
				var r := Model3D.instantiate(wo.model_name)
				var acc := [null]
				_drawn_aabb(r, Transform3D.IDENTITY, r, acc)
				art_box[wo.model_name] = acc[0]
				r.free()
			var a = art_box[wo.model_name]
			objs.append({"wo": wo, "xf": xf, "art": (xf * (a as AABB)).grow(TOL) if a != null else null})
		for e in objs:
			var wo: WorldObj = e.wo
			var g := wo.ground_model() if WorldLoader.solid_at_load(wo.id) else null
			if g == null:
				continue
			checked += 1
			var foot = null
			for f in g.faces:
				for vi in f:
					var p: Vector3 = e.xf * (g.vertices[vi] * Model3D.unit_scale)
					p.y = clampf(p.y, 0.0, 2.0)
					foot = AABB(p, Vector3.ZERO) if foot == null else (foot as AABB).expand(p)
			if wo.model_name in ["MURH.3D", "MURH2.3D"]:
				var house := 0
				for h in objs:
					if h.wo.model_name in ["MAISON.3D", "MAISNEW.3D", "HOME2.3D"] and h.art != null and (h.art as AABB).encloses(foot):
						house += 1
				if e.art == null and house == 1:
					lined += 1
				else:
					bad.append("W%d %d %s (own art %s, houses %d)" % [w, wo.index, wo.model_name.get_basename(), e.art != null, house])
			elif e.art == null or not (e.art as AABB).encloses(foot):
				bad.append("W%d %d %s" % [w, wo.index, wo.model_name.get_basename()])
	_check("wall art: %d solid-at-load objects (planets 1, 2, 4) drawn over their collision footprint: bad %s" % [checked, bad],
		checked > 500 and bad.is_empty())
	_check("wall art: the %d MURH / MURH2 house linings (20 + 32) draw nothing and each lies in its house's art" % lined, lined == 52)


## Planet 2 drawbridge PONT00 (obj 354, id 209): raised it blocks (its 5-vertex face is a whole deck, and the
## ground edges of that 39-degree ramp get curtains, WorldObj.ramp_curtains, as the original grid's strips) from
## both sides; the key (trigger 20: A on -354 with item kind 8) lowers it (ACTOR_GOTO label 1) and SOLID_OFFs
## it, after which the lowered deck is driven across both ways (user report 2026-10-03).
func _drawbridge() -> void:
	var m = await _spawn(2)
	m.npc_ai.set_process(false)
	await _wait(0.5)
	# user decision 2026-10-04: planet 2's green FILVERT fences stay drawn in every look (removal was reverted)
	for fi in [168, 228]:
		var fv: WorldObj = m.world.objects[fi]
		_check("planet 2 green fence obj %d (%s) drawn in the remake look" % [fi, fv.model.name], fv.root.visible)
	var br: WorldObj = m.world.objects[354]
	var deck :=br.model.faces.size() == 1 and br.model.faces[0].size() == 5
	var body := _driver(m)
	await get_tree().physics_frame
	# the hinge runs along z at x = 665 (z 848..952); the raised deck's tip is at x = 586, the lowered one at 561
	var east := Vector3(740, 0, 900)
	var west := Vector3(520, 0, 900)
	var e0 := _drive(body, east, west)
	var w0 := _drive(body, west, east)
	var blocked: bool = e0.x > 650.0 and w0.x < 665.0
	_check("drawbridge raised: 5-vertex deck face %s, solid %s, blocks from the east (stopped at x %.0f) and the west (x %.0f)" % [
			deck, br.solid, e0.x, w0.x], deck and br.solid and blocked)
	m.vm.object_event(EventVM.Ev.ACTION, br, 99)
	await _wait(0.5)
	_check("drawbridge: a plain use (trigger 19) keeps it raised and solid", br.solid and br.morph_frame <= 0.0)
	m.vm.object_event(EventVM.Ev.ACTION, br, 8)
	await _wait(3.0)
	await get_tree().physics_frame
	var e1 := _drive(body, east, west)
	var w1 := _drive(body, west, east)
	_check("drawbridge after the key: not solid, lowered (frame %.0f), driven across east -> west (x %.0f) and back (x %.0f)" % [
			br.morph_frame, e1.x, w1.x], not br.solid and br.morph_frame >= WorldObj.MORPH_MAX and e1.x < 560.0 and w1.x > 700.0)
	body.queue_free()
	m.queue_free()
	await get_tree().process_frame


## The service bay (MEDIBL01, id 206, zone 110 on planet 1): the original is a carved room open at one end
## (MEDIBL01.3D). A player-sized body drives in through the open end; standing inside asks for the service
## (auto-answered yes): the stats are refilled and the bay morphs MEDIBL01 -> MEDIBL02 (the walls close in, the
## art rig follows to t = 1); leaving morphs it back.
func _service_bay() -> void:
	var m = await _spawn(1)
	m.npc_ai.set_process(false)
	await _wait(0.5)
	var bays: Array = m.loader.resolve(206)
	var bay: WorldObj = bays[0] if not bays.is_empty() else null
	var body := _driver(m)
	await get_tree().physics_frame
	var e := _drive(body, Vector3(430, 0, 840), Vector3(280, 0, 840))
	_check("service bay: a body drives in through the open end and stops at the back wall (x %.0f, wall 310, opening 350)" % e.x,
		bay != null and bay.solid and e.x > 310.0 and e.x < 335.0)
	body.queue_free()
	m.stats.life = 20
	m.player.global_position = WorldLoader.to_godot([336, 0, 840]) + Vector3(0, 0.1, 0)
	await _wait(3.0)
	var t_in: float = bay.visual.morph_t() if bay and bay.visual and bay.visual.has_method("morph_t") else -1.0
	_check("service bay: standing inside -> service done (life 20 -> %d), morph %s -> %s at frame %.0f, art t %.2f" % [
			m.stats.life, bay.morph_src.name if bay.morph_src else "?", bay.morph_dst.name if bay.morph_dst else "?", bay.morph_frame, t_in],
		m.stats.life > 20 and bay.morph_frame >= WorldObj.MORPH_MAX and is_equal_approx(t_in, 1.0))
	m.player.global_position = WorldLoader.to_godot([440, 0, 840]) + Vector3(0, 0.1, 0)
	await _wait(3.0)
	var t_out: float = bay.visual.morph_t()
	_check("service bay: leaving opens it again (frame %.0f, art t %.2f)" % [bay.morph_frame, t_out],
		bay.morph_frame <= 0.0 and is_equal_approx(t_out, 0.0))
	m.queue_free()
	await get_tree().process_frame


## The service bay's art (models_doors.gd medibl) leaves the original's carved interior open at every morph t:
## no vertex of the art (Detail and every rig part posed at t) inside the bay's volume, which is the original's
## (inner faces x = +-37 -> +-22 units, back wall z = -20, open end z = +20, roof 35) less 0.15 m for wall
## equipment (0.25 m at the back wall, 0.2 m under the roof, 0.08 m over the floor); the service walls' inner
## faces stand on the original's planes.
func _service_bay_art() -> void:
	const U := 1.0 / 16.0
	var bad := []
	for model in ["MEDIBL01", "MEDIBL02"]:
		var r := Model3D.instantiate(model + ".3D")
		for t in [0.0, 0.25, 0.5, 0.75, 1.0]:
			var w := lerpf(37.0, 22.0, t) * U
			var lo := Vector3(-w + 0.15, 0.08, -20.0 * U + 0.25)
			var hi := Vector3(w - 0.15, 35.0 * U - 0.2, 20.0 * U)
			var pts := PackedVector3Array()
			var det := r.get_node_or_null("Detail") as Node3D
			if det:
				_posed_points(det, det.transform, t, pts)
			var inside := 0
			var ibox := AABB()
			var face := [0, 0]
			for p in pts:
				if p.x > lo.x and p.x < hi.x and p.y > lo.y and p.y < hi.y and p.z > lo.z and p.z < hi.z:
					ibox = AABB(p, Vector3.ZERO) if inside == 0 else ibox.expand(p)
					inside += 1
				if p.y > 0.05 and p.y < 25.0 * U and absf(absf(p.x) - w) < 0.012:
					face[0 if p.x < 0.0 else 1] += 1
			if inside > 0 or face[0] == 0 or face[1] == 0 or pts.size() < 1000:
				bad.append("%s t=%.2f: %d of %d points inside (%s), face points %s" % [model, t, inside, pts.size(), ibox, face])
		r.free()
	_check("service bay art: the original's interior stays open and the walls stand on its planes at t 0..1: bad %s" % [bad], bad.is_empty())


## Model-space vertices of every visible mesh under `n`, rig parts posed at morph t (morph_art.gd pose).
static func _posed_points(n: Node3D, xf: Transform3D, t: float, out: PackedVector3Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mesh: Mesh = (n as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			for v in mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
				out.append(xf * v)
	for c in n.get_children():
		if not c is Node3D:
			continue
		var local := (c as Node3D).transform
		if c.has_meta("morph"):
			var spec: Dictionary = c.get_meta("morph")
			if spec.has("show") and (t < (spec.show as Vector2).x or t > (spec.show as Vector2).y):
				continue
			var span: Vector2 = spec.get("span", Vector2(0, 1))
			var s := clampf((t - span.x) / maxf(span.y - span.x, 0.0001), 0.0, 1.0)
			if float(spec.get("ease", 1.0)) != 1.0:
				s = ease(s, float(spec.ease))
			local = MorphArt.pose(spec, s)
		_posed_points(c, xf * local, t, out)


## General rule (the drawbridge's root cause): on planets 1, 2 and 4, every solid object with a ramp (a face reaching
## the ground, flat enough to drive onto) blocks each of its axis-aligned ground edges (the edges the original
## grid rasterises, 1F65:0354..0372): a player-like body driven straight at the edge's middle from 45 units out,
## on each side, never crosses the edge within its span (BLIND01 badge-gate shields, PONT00, pylon pads, plants).
func _ramp_edges() -> void:
	var leaks := []
	var tested := 0
	var objs := 0
	for planet in [1, 2, 4]:
		var m = await _spawn(planet)
		m.npc_ai.set_process(false)
		await _wait(0.5)
		var body := _driver(m)
		await get_tree().physics_frame
		for wo: WorldObj in m.world.objects:
			if wo.in_store or wo.model == null or not wo.solid or wo.collision == null or wo.collision.disabled:
				continue
			if wo.ramp_curtains(wo.model).is_empty():
				continue
			objs += 1
			var wp := PackedVector3Array()
			for v in wo.model.vertices:
				wp.append(wo.pos + wo.m * Vector3(v.x, -v.y, -v.z))
			var done := {}
			for f in wo.model.faces:
				var n: int = f.size()
				for k in (n if n > 2 else n - 1):
					var a := wp[f[k]]
					var b := wp[f[(k + 1) % n]]
					var key := Vector2i(mini(f[k], f[(k + 1) % n]), maxi(f[k], f[(k + 1) % n]))
					var span := Vector2(b.x - a.x, b.z - a.z)
					if a.y * b.y > 0.0 or done.has(key) or span.length() < 6.0 							or not (int(a.x) / 4 == int(b.x) / 4 or int(a.z) == int(b.z)):
						continue
					done[key] = true
					var nrm := Vector2(-span.y, span.x).normalized()
					var mid := (a + b) * 0.5
					for sd in [1.0, -1.0]:
						var from := Vector3(mid.x + nrm.x * 45.0 * sd, 0, mid.z + nrm.y * 45.0 * sd)
						var to := Vector3(mid.x - nrm.x * 45.0 * sd, 0, mid.z - nrm.y * 45.0 * sd)
						if not _clear(body, from):
							continue
						tested += 1
						if _crosses(body, from, to, a, b):
							leaks.append("W%d %s#%d %s" % [planet, wo.model_name.get_basename(), wo.index, key])
		body.queue_free()
		m.queue_free()
		await get_tree().process_frame
	_check("ramp ground edges block: %d objects, %d crossings driven, leaks %s" % [objs, tested, leaks.slice(0, 6)],
		objs > 100 and tested > 150 and leaks.is_empty())


## A player-like body (the Player's capsule, mask 1) for driving tests.
func _driver(m: Node) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.25
	col.shape = cap
	col.position.y = 0.625
	body.add_child(col)
	body.collision_layer = 0
	body.collision_mask = 1
	m.add_child(body)
	return body


## Drives `body` from `from` towards `to` (original units) for 4 s at the player's speed (230 units); returns
## where it ends.
func _drive(body: CharacterBody3D, from: Vector3, to: Vector3) -> Vector3:
	body.global_position = WorldLoader.to_godot(from) + Vector3(0, 0.05, 0)
	body.velocity = Vector3.ZERO
	var dir := (WorldLoader.to_godot(to) - WorldLoader.to_godot(from)).normalized()
	for i in 240:
		_step_body(body, dir)
	var g := body.global_position / Model3D.unit_scale
	return Vector3(g.x, -g.y, -g.z)


func _step_body(body: CharacterBody3D, dir: Vector3) -> void:
	body.velocity.x = dir.x * 3.6
	body.velocity.z = dir.z * 3.6
	if not body.is_on_floor():
		body.velocity.y -= 18.0 / 60.0
	body.move_and_slide()


## True when the body, driven from `from` towards `to`, crosses the ground edge a-b (original units) within its span.
func _crosses(body: CharacterBody3D, from: Vector3, to: Vector3, a: Vector3, b: Vector3) -> bool:
	body.global_position = WorldLoader.to_godot(from) + Vector3(0, 0.05, 0)
	body.velocity = Vector3.ZERO
	var dir := (WorldLoader.to_godot(to) - WorldLoader.to_godot(from)).normalized()
	var ga := WorldLoader.to_godot(a)
	var gb := WorldLoader.to_godot(b)
	var ed := Vector2(gb.x - ga.x, gb.z - ga.z)
	var en := Vector2(-ed.y, ed.x).normalized()
	var side := func(p: Vector3) -> float: return Vector2(p.x - ga.x, p.z - ga.z).dot(en)
	var s0 := signf(side.call(body.global_position))
	for i in 150:
		var prev := body.global_position
		_step_body(body, dir)
		var cur := body.global_position
		var d1: float = side.call(cur)
		if d1 != 0.0 and signf(d1) != s0:
			var d0: float = side.call(prev)
			var c := prev.lerp(cur, d0 / (d0 - d1))
			var u := Vector2(c.x - ga.x, c.z - ga.z).dot(ed) / ed.length_squared()
			return u > 0.05 and u < 0.95
	return false


## No wall overlaps a slightly fattened capsule standing at `at` (original units).
func _clear(body: CharacterBody3D, at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.37
	cap.height = 1.25
	q.shape = cap
	q.collision_mask = 1
	q.transform = Transform3D(Basis.IDENTITY, WorldLoader.to_godot(at) + Vector3(0, 0.7, 0))
	return body.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Ground scatter stays out of buildings (user request 2026-10-03, art/README.md "Ground scatter stays out of
## buildings"): with every placement's art, ScatterClip leaves no Ground triangle / Scatter piece inside the ground
## outline of another solid-at-load object on planets 1, 2, 4; the LIEN rubble that fell in house 82 (LIEN 216) and
## in the planet 1 arrival hall (LIEN 272) lost those rocks.
func _scatter_clip() -> void:
	const Clip := preload("res://scripts/art/scatter_clip.gd")
	var left := []
	var clipped := 0
	var lien := {}
	for w in [1, 2, 4]:
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/worlds/MONDE%d.json" % w))
		var store: float = WorldLoader.STORE_X.get("MONDE%d" % w, -INF)
		var objs := []
		for o in d.objects:
			var wo := WorldObj.new()
			wo.index = int(o.index)
			wo.id = int(o.id)
			wo.model_name = String(o.model).to_upper()
			wo.pos = Vector3(o.pos[0], o.pos[1], o.pos[2])
			wo.in_store = float(o.pos[0]) < store
			if o.has("matrix"):
				var m: Array = o.matrix
				wo.m = Basis(Vector3(m[0][0], m[1][0], m[2][0]), Vector3(m[0][1], m[1][1], m[2][1]),
					Vector3(m[0][2], m[1][2], m[2][2])).orthonormalized()
			elif o.has("yaw"):
				wo.m = WorldLoader.yaw_basis(float(o.yaw))
			wo.model = Model3D.load_model(wo.model_name)
			var v := Model3D.instantiate(wo.model_name)
			if v is MeshInstance3D:
				wo.visual = v
			else:
				v.free()
			objs.append(wo)
		var stats: Dictionary = Clip.apply(objs)
		clipped += int(stats.instances)
		var blockers := Clip.blockers_of(objs)
		for wo: WorldObj in objs:
			if wo.visual == null or wo.in_store:
				continue
			var others := blockers.filter(func(b): return b.wo != wo)
			var xf := Clip.object_xf(wo)
			for mi in wo.visual.find_children("*", "MeshInstance3D", true, false):
				if not String(mi.name) in Clip.NAMES or mi.mesh == null:
					continue
				var nxf: Transform3D = xf * Clip._rel_xf(mi, wo.visual)
				if mi.name == "Scatter":
					var pieces = mi.get_meta("scatter_pieces", PackedVector4Array())
					var dropped: PackedInt32Array = mi.get_meta("scatter_dropped", PackedInt32Array())
					var kept := 0
					for i in pieces.size():
						if i in dropped:
							continue
						kept += 1
						var v: Vector4 = pieces[i]
						if Clip.blocked(others, nxf * Vector3(v.x, v.y, v.z), v.w):
							left.append("W%d %d %s piece" % [w, wo.index, wo.model_name.get_basename()])
					if w == 1 and wo.index in [216, 272]:
						lien[wo.index] = [kept, pieces.size()]
				else:
					for sidx in mi.mesh.get_surface_count():
						var arr: Array = mi.mesh.surface_get_arrays(sidx)
						var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
						var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
						for t in range(0, ix.size() - 2, 3):
							var c := (vs[ix[t]] + vs[ix[t + 1]] + vs[ix[t + 2]]) / 3.0
							if Clip.blocked(others, nxf * c, Clip.GROUND_MARGIN):
								left.append("W%d %d %s sand" % [w, wo.index, wo.model_name.get_basename()])
								break
		for wo: WorldObj in objs:
			if wo.visual:
				wo.visual.free()
	_check("scatter clip: %d placements clipped, no Ground / Scatter left inside another solid object's outline: %s" % [
		clipped, left.slice(0, 8)], clipped > 10 and left.is_empty())
	_check("scatter clip: LIEN 216 (house 82) and 272 (arrival hall) lost rubble (kept / pieces %s)" % [lien],
		lien.size() == 2 and lien.values().all(func(k): return k[0] < k[1]))


## AABB (in `root` space) of what an art scene draws in the remake looks: visible GeometryInstance3D children on
## a render layer (the art root itself holds the undrawn blockout).
static func _drawn_aabb(n: Node, xf: Transform3D, root: Node, acc: Array) -> void:
	if n is Node3D and not (n as Node3D).visible:
		return
	if n != root and n is GeometryInstance3D and (n as GeometryInstance3D).layers != 0:
		var bb := AABB()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			bb = (n as MeshInstance3D).mesh.get_aabb()
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
			bb = (n as MultiMeshInstance3D).multimesh.get_aabb()
		if bb.size != Vector3.ZERO:
			acc[0] = xf * bb if acc[0] == null else (acc[0] as AABB).merge(xf * bb)
	for c in n.get_children():
		if c is Node3D:
			_drawn_aabb(c, xf * (c as Node3D).transform, root, acc)


func _check(what: String, ok: bool) -> void:
	checks += 1
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1
