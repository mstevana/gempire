extends Node
## Visual check and measurement (not a test suite): the remake's weapon shot looks (ShotFX) and the projectiles'
## drawing between ticks (CombatSystem.interpolate).
## Run (windowed, real renderer):
##   godot --path . --quit-after 40000 res://tests/shots_fx_shot.tscn -- [--world=1] [--shots=<dir>] [--no-warmup]
## Without --shots it measures (vsync off): frame times before any shot; the first shot of every family in the run
## (NPC / turret projectiles, the player's beams and flying shots: fire, flight, impact) and the same shots again
## later; a heavy load (18 projectiles of mixed families in flight plus a laser beam every 0.2 s, 4 s); and the
## drawn position of one projectile every frame (interpolation: monotonic along its path, per-frame steps against
## the 70 ms tick's jump).
## With --shots it saves every family in flight and on impact to <dir>/shots_<family>_{flight,impact}.png (NPC /
## turret projectiles), <dir>/shots_player_<family>_{flight,impact}.png (the player's shots) and the classic look's
## original drawing for comparison (<dir>/shots_classic_*.png).

const MainScene := preload("res://scenes/main.tscn")
## NPC / turret projectiles: [dtype, shooter]
const NPC_SHOTS := [[5, "npc"], [6, "npc"], [1, "npc"], [2, "npc"], [3, "npc"], [4, "npc"], [9, "npc"], [11, "npc"],
	[7, "npc"], [12, "turret"]]
const PLAYER_KINDS := [9, 10, 12, 13, 5, 6, 1, 2, 3, 4, 11]

var m
var P := Vector3.ZERO   # player position (Godot)
var F := Vector3.FORWARD
var R := Vector3.RIGHT
var D := 5.5            # distance to the wall in front


func _ready() -> void:
	var planet := 1
	var shots := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--world="):
			planet = int(a.substr(8))
		elif a.begins_with("--shots="):
			shots = a.substr(8)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	m = MainScene.instantiate()
	m.planet = planet
	m.test_mode = true
	add_child(m)
	await get_tree().process_frame
	m.stats.godmode = true
	if "--no-warmup" not in OS.get_cmdline_user_args():
		ShaderWarmup.run(m)  # main skips it in test_mode
	for i in 300:  # warm-up, arrival bands, briefing
		await get_tree().process_frame
	m.npc_ai.set_process(false)
	if m.animals:
		m.animals.set_process(false)
	if not _find_spot():
		print("SHOTS no wall in reach on planet %d" % planet)
		get_tree().quit()
		return
	_pose()
	for i in 30:
		await get_tree().process_frame
	if "--spot-only" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[-1])
		get_tree().quit()
		return
	if shots != "":
		await _screenshots(shots)
	else:
		await _measure()
	get_tree().quit()


# ------------------------------------------------------------------ setup

## A spot with a wall 5..10 m in front (facing back) and free space to the left, at or near the player start.
func _find_spot() -> bool:
	var start: Vector3 = m.player.global_position
	var cands := [start]
	for r in [6.0, 12.0, 20.0, 30.0, 45.0]:
		for k in 12:
			cands.append(start + Vector3(r, 0, 0).rotated(Vector3.UP, k * PI / 6.0))
	for c: Vector3 in cands:
		var best := -1.0
		for k in 32:
			var dir := Vector3(0, 0, -1).rotated(Vector3.UP, k * TAU / 32.0)
			var h := _ray(c, dir, 14.0)
			if h.is_empty():
				continue
			var d := c.distance_to(Vector3(h.position.x, c.y, h.position.z))
			if d < 4.0 or d > 8.0 or (h.normal as Vector3).dot(-dir) < 0.85:
				continue
			if not _drawn_wall(h.collider):
				continue
			# a solid building face (not a laser fence): hit at knee and roof height too, at the same distance
			var solid := true
			for y in [0.4, 3.2]:
				var h2 := _ray(c, dir, 14.0, y)
				if h2.is_empty() or absf(c.distance_to(Vector3(h2.position.x, c.y, h2.position.z)) - d) > 0.3:
					solid = false
			# and wide: the face spans 2 m to each side
			var right0 := dir.cross(Vector3.UP).normalized()
			for side in [-2.0, -1.0, 1.0, 2.0]:
				var h3 := _ray(c + right0 * side, dir, 14.0)
				if h3.is_empty() or absf((c + right0 * side).distance_to(Vector3(h3.position.x, c.y, h3.position.z)) - d) > 0.5:
					solid = false
			if not solid:
				continue
			var right := dir.cross(Vector3.UP).normalized()
			if not _ray(c + dir * 2.5, -right, 3.5).is_empty() or not _ray(c, -dir, 1.0).is_empty():
				continue
			if best < 0.0 or absf(d - 5.5) < absf(best - 5.5):
				best = d
				P = Vector3(c.x, 0.0, c.z)
				F = dir
				R = right
				D = d
		if best > 0.0:
			var hw := _ray(P, F, 14.0)
			print("SHOTS spot %s facing %s, wall at %.1f m: %s" % [P, F, D, m.loader.objects[int(hw.collider.get_meta("obj_index"))].model_name])
			return true
	return false


## A wall drawn in the remake look (an object with visible art), not an invisible blocker.
func _drawn_wall(col) -> bool:
	if not (col is Node and (col as Node).has_meta("obj_index")):
		return false
	var wo: WorldObj = m.loader.objects[int(col.get_meta("obj_index"))]
	if wo.hidden or wo.visual == null or not wo.visual.is_visible_in_tree() or wo.model_name.begins_with("MAIMAIRE"):
		return false
	var det := wo.visual.get_node_or_null("Detail") as Node3D
	return det != null and det.is_visible_in_tree()


func _ray(from: Vector3, dir: Vector3, length: float, y := 1.2) -> Dictionary:
	var a := Vector3(from.x, y, from.z)
	var q := PhysicsRayQueryParameters3D.create(a, a + dir * length, WorldLoader.WALL_LAYER)
	return m.get_world_3d().direct_space_state.intersect_ray(q)


func _pose(aim := Vector3.ZERO, pitch := 1.0) -> void:
	m.player.global_position = P + Vector3(0, 0.1, 0)
	var at := P + F * D if aim == Vector3.ZERO else aim
	m.player.look_at(Vector3(at.x, m.player.global_position.y, at.z), Vector3.UP)
	m.player.camera.rotation.x = deg_to_rad(pitch)


## Fires NPC-style projectile `def` ([dtype, shooter]) across the view at the wall spot `k`. Returns it.
func _fire(def: Array, k: int, lateral := -2.6) -> Dictionary:
	var from_g := P + F * (D * 0.42) + R * lateral
	var to_g := P + F * D + R * (-1.5 + 0.25 * (k % 6))
	var from := WorldLoader.to_original(from_g)
	var to := WorldLoader.to_original(to_g)
	from.y = 0.0
	to.y = 0.0
	var turret: bool = def[1] == "turret"
	m.combat.fire(from, (to - from).normalized() * (5.0 if turret else 6.0), int(def[0]), 0, "turret" if turret else {})
	return m.combat.projectiles.back()


func _snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOTS shot ", path)


func _wait(s: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < s * 1000.0:
		await get_tree().process_frame


func _ticks(n: int) -> void:
	var t0: int = m.combat.tick_count
	while m.combat.tick_count - t0 < n:
		await get_tree().process_frame


## Waits until shot `p` has ended and its drawn model has finished its last tick (impact shown).
func _until_impact(p: Dictionary) -> void:
	var t := Time.get_ticks_msec()
	while (m.combat.projectiles.has(p) or m.combat.dying_count() > 0) and Time.get_ticks_msec() - t < 4000:
		await get_tree().process_frame


func _fam(def: Array) -> String:
	return ShotFX.family(int(def[0]), "turret" if def[1] == "turret" else {})


## The player shot of weapon type `kind` at wall spot `k`: aims there and plays it as main._on_fire does.
func _player_fire(kind: int, k: int) -> PlayerShot:
	var target := P + F * D + R * (-1.5 + 0.25 * (k % 6)) + Vector3(0, 0.6, 0)
	_pose(target, 1.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var ray: RayCast3D = m.player.interact_ray
	ray.force_raycast_update()
	var hit = ray.get_collision_point() if ray.is_colliding() else null
	var dist := -1.0
	if hit is Vector3:
		var a := WorldLoader.to_original(hit)
		var b := WorldLoader.to_original(m.player.global_position)
		dist = absf(a.x - b.x) + absf(a.z - b.z) + 10.0
	var before: Array = m.get_children().filter(func(c: Node) -> bool: return c is PlayerShot)
	PlayerShot.play(m, kind, "GRENADE.3D", dist, hit)
	for c in m.get_children():
		if c is PlayerShot and not before.has(c):
			return c
	return null


# ------------------------------------------------------------------ screenshots

func _screenshots(dir: String) -> void:
	var k := 0
	for def in NPC_SHOTS:
		var fam := _fam(def)
		var p := _fire(def, k)
		await _ticks(6)
		await _snap("%s/shots_%s_flight.png" % [dir, fam])
		await _until_impact(p)
		await _wait(0.035)
		await _snap("%s/shots_%s_impact.png" % [dir, fam])
		print("SHOTS %s impact %.3f s ago: %s, puffs %s, lights %d, decals %d" % [fam, ShotFX.of(m)._time - ShotFX.of(m).last_impact, ShotFX.of(m).stats, ShotFX.of(m).counts(), ShotFX.of(m).lights_on(), ShotFX.of(m).decals_on()])
		await _wait(1.8 if fam != "missile" else 3.0)
		k += 1
	for kind in PLAYER_KINDS:
		var fam := ShotFX.player_family(kind)
		var s: PlayerShot = await _player_fire(kind, k)
		if s == null:  # a beam
			await _snap("%s/shots_player_%s_flight.png" % [dir, fam])
			await _wait(0.06)
			await _snap("%s/shots_player_%s_impact.png" % [dir, fam])
		else:
			s.set_process(false)  # hold it half-way (the flight lasts only n / 70 s)
			var span := (s.n - 1) * PlayerShot.FRAME
			s._process(span * 0.55 - s._t)
			for i in 3:
				s._process(0.0)
				await get_tree().process_frame
			await _snap("%s/shots_player_%s_flight.png" % [dir, fam])
			s.set_process(true)
			while is_instance_valid(s):
				await get_tree().process_frame
			await _wait(0.03)
			await _snap("%s/shots_player_%s_impact.png" % [dir, fam])
		await _wait(1.2)
		k += 1
	# the classic look: the original's own drawing (no trail, glow, beam mesh or impact)
	_pose()
	m.hud.cockpit.set_mode(Cockpit.Mode.CLASSIC)
	await _wait(0.3)
	var p := _fire([5, "npc"], 3)
	await _ticks(6)
	await _snap("%s/shots_classic_plasma_flight.png" % dir)
	await _until_impact(p)
	await _wait(0.035)
	await _snap("%s/shots_classic_plasma_impact.png" % dir)
	await _player_fire(12, 5)
	await _snap("%s/shots_classic_player_laser_red.png" % dir)
	m.hud.cockpit.set_mode(Cockpit.Mode.MODERN)


# ------------------------------------------------------------------ measurements

func _frames(n: int) -> Array:
	var out := []
	var t := Time.get_ticks_usec()
	for i in n:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		out.append((now - t) / 1000.0)
		t = now
	return out


func _measure() -> void:
	var warm := "--no-warmup" not in OS.get_cmdline_user_args()
	var base := await _frames(150)
	print("SHOTS planet %d warm-up %s; baseline: median %.2f ms, max %.2f ms (150 frames)" % [m.planet, warm, _median(base), base.max()])
	var only := "--interp-only" in OS.get_cmdline_user_args()
	for pass_ in ([] if only else ["first", "later"]):
		var k := 0
		var rows := []
		for def in NPC_SHOTS:
			var tc := Time.get_ticks_usec()
			var p := _fire(def, k)
			var call_ms := (Time.get_ticks_usec() - tc) / 1000.0
			var fr := await _frames(6)
			await _until_impact(p)
			var fr2 := await _frames(6)  # the impact's frames
			rows.append("%s %.1f/%.1f (call %.1f)" % [_fam(def), fr.max(), fr2.max(), call_ms])
			await _wait(0.4)
			k += 1
		for kind in PLAYER_KINDS:
			await _player_fire(kind, k)
			var fr := await _frames(30)
			rows.append("player_%s %.1f" % [ShotFX.player_family(kind), fr.max()])
			await _wait(0.3)
			k += 1
		print("SHOTS %s shots, max frame ms (fire+flight / impact): %s" % [pass_, ", ".join(rows)])
		_pose()
		await _wait(3.0)
	# heavy load
	var fx := ShotFX.of(m)
	var times := []
	var peak := {}
	var lights := 0
	var t0 := Time.get_ticks_msec()
	var next_beam := 0
	var n := 0
	var tl := Time.get_ticks_usec()
	while not only and Time.get_ticks_msec() - t0 < 4000:
		while m.combat.projectiles.size() < 18:
			_fire(NPC_SHOTS[n % NPC_SHOTS.size()], n % 9, -2.6 - randf() * 1.5)
			n += 1
		if Time.get_ticks_msec() - t0 > next_beam:
			next_beam += 200
			var ray: RayCast3D = m.player.interact_ray
			PlayerShot.play(m, 12 if next_beam % 400 == 0 else 13, "", 100.0, ray.get_collision_point() if ray.is_colliding() else null)
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - tl) / 1000.0)
		tl = now
		var c: Dictionary = fx.counts()
		for key in c:
			peak[key] = maxi(int(peak.get(key, 0)), int(c[key]))
		lights = maxi(lights, fx.lights_on())
	var s := times.duplicate() if not only else [0.0]
	times = times if not only else [0.0]
	s.sort()
	print("SHOTS heavy load (%d shots fired, 18 in flight + beams 5/s, 4 s): median %.2f ms, p95 %.2f ms, max %.2f ms; peak puffs %s, lights %d/%d" % [
		n, _median(times), s[int(s.size() * 0.95)], times.max(), peak, lights, ShotFX.LIGHTS])
	m.combat.projectiles.clear()
	await _wait(2.5)
	# interpolation: one needle's drawn position every frame
	_pose()
	await _wait(0.2)
	var p := _fire([2, "npc"], 4, -2.6)
	var start: Vector3 = p.node.global_position
	var dirg := (WorldLoader.to_godot(p.step) - WorldLoader.to_godot(Vector3.ZERO)).normalized()
	var tick_len := (WorldLoader.to_godot(p.step) - WorldLoader.to_godot(Vector3.ZERO)).length()
	var along := []
	var tick_along := []
	while m.combat.projectiles.has(p):
		await RenderingServer.frame_pre_draw  # what is drawn (after this frame's _process placed it)
		if not is_instance_valid(p.node):
			break
		along.append(((p.node as Node3D).global_position - start).dot(dirg))
		tick_along.append(((p.vis_to as Vector3) - start).dot(dirg))
	var steps := []
	var mono := true
	for i in range(1, along.size()):
		steps.append(along[i] - along[i - 1])
		if along[i] < along[i - 1] - 5e-4:  # float noise of the lerp aside
			mono = false
			print("SHOTS backward step at frame %d of %d: %.4f -> %.4f" % [i, along.size(), along[i - 1], along[i]])
	var raw := []
	for i in range(1, tick_along.size()):
		raw.append(tick_along[i] - tick_along[i - 1])
	var mean := 0.0
	for x in steps:
		mean += x
	mean /= maxf(steps.size(), 1)
	print("SHOTS interpolation: %d frames, monotonic %s, per-frame step mean %.4f m, max %.4f m, min %.4f m; tick jump %.3f m (undrawn: steps of 0 or %.3f m, max %.3f)" % [
		steps.size(), mono, mean, steps.max(), steps.min(), tick_len, tick_len, raw.max()])
	print("SHOTS sampled positions (m along path): %s" % ", ".join(along.map(func(x: float) -> String: return "%.3f" % x)))


static func _median(a: Array) -> float:
	var s := a.duplicate()
	s.sort()
	return s[s.size() / 2]
