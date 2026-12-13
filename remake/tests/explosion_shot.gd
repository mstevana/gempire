extends Node
## Visual check and measurement (not a test suite): the remake's mine explosion (ExplosionFX).
## Run (windowed, real renderer):
##   godot --path . res://tests/explosion_shot.tscn -- [--world=2] [--shots=<dir>] [--no-warmup]
## Without --shots it measures: frame times (vsync off) for 120 frames before the first blast of the run, the
## first blast's frames (a real mine set off through CombatSystem.mine_test: event script, sound, effect) and a
## later blast (pooled instance reused). --no-warmup skips the shader warm-up (A/B: what the warm-up saves).
## With --shots it saves a sequence of one mine blast to <dir>/mine_explosion_<n>_<t>s.png, plus the classic
## look of another blast (the original's FX only).

const MainScene := preload("res://scenes/main.tscn")
const TIMES := [0.05, 0.15, 0.35, 0.7, 1.4, 2.5, 4.5, 7.5, 14.0]


func _ready() -> void:
	var planet := 2
	var shots := ""
	var pick := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--world="):
			planet = int(a.substr(8))
		elif a.begins_with("--shots="):
			shots = a.substr(8)
		elif a.begins_with("--mine="):
			pick = int(a.substr(7))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var m := MainScene.instantiate()
	m.planet = planet
	m.test_mode = true
	add_child(m)
	await get_tree().process_frame
	m.stats.godmode = true
	ShaderWarmup.run(m)  # as in play (main skips it in test_mode); --no-warmup skips it
	for i in 300:  # warm-up, arrival bands, briefing
		await get_tree().process_frame
	m.npc_ai.set_process(false)
	if m.animals:
		m.animals.set_process(false)
	var mines: Array = m.combat.mines.filter(func(o: WorldObj) -> bool: return not o.hidden and not o.in_store)
	if mines.size() < 2:
		print("EXPLOSION no mines on planet %d" % planet)
		get_tree().quit()
		return
	var mine: WorldObj = mines[pick % mines.size()]
	_view(m, mine, 14.0)
	for i in 30:
		await get_tree().process_frame
	if shots != "":
		await _shots(m, mine, mines[(pick + 1) % mines.size()], shots)
		get_tree().quit()
		return
	var base := await _frames(120)
	var pooled_before: bool = m.get_node_or_null("ExplosionPool") != null
	var warmed := ExplosionFX.warm_count
	var t0 := Time.get_ticks_usec()
	var fired := false
	if "--fx-only" in OS.get_cmdline_user_args():  # the effect alone (no event script / sound / FX look)
		ExplosionFX.blast(m, WorldLoader.to_godot(mine.pos), ExplosionFX.MINE_SIZE, 0.0, mine)
	else:
		mine.var_byte |= 1
		fired = m.combat.mine_test(mine.pos)
	var setup_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var first := await _frames(20)
	for i in 400:
		await get_tree().process_frame
	t0 = Time.get_ticks_usec()
	ExplosionFX.blast(m, WorldLoader.to_godot(mine.pos), ExplosionFX.MINE_SIZE)
	var setup2 := (Time.get_ticks_usec() - t0) / 1000.0
	var later := await _frames(20)
	var warm := "--no-warmup" not in OS.get_cmdline_user_args()
	print("EXPLOSION planet %d warm-up %s (pool built before the blast %s, warm frames %d), mine fired %s, pool %d" % [
			planet, warm, pooled_before, warmed, fired, ExplosionPool.of(m).fx.size()])
	print("EXPLOSION before: median %.2f ms, max %.2f ms (120 frames)" % [_median(base), base.max()])
	print("EXPLOSION first blast: call %.2f ms; frames %s ms; max %.2f" % [setup_ms, _fmt(first.slice(0, 8)), first.max()])
	print("EXPLOSION later blast: call %.2f ms; frames %s ms; max %.2f" % [setup2, _fmt(later.slice(0, 8)), later.max()])
	get_tree().quit()


## Stands the player `d` metres from `wo` (a side with a free line of sight), looking at it slightly down.
func _view(m, wo: WorldObj, d: float, pitch := 4.0) -> void:
	var off := Vector3(d * 16.0, 0, 0)
	for k in 16:
		var o := Vector3(d * 16.0, 0, 0).rotated(Vector3.UP, k * PI / 8.0)
		if not m.combat.blocked(wo.pos, wo.pos + o):
			off = o
			break
	var at := WorldLoader.to_godot(wo.pos + off)
	m.player.global_position = at + Vector3(0, 0.1, 0)
	var target := WorldLoader.to_godot(wo.pos)
	m.player.look_at(Vector3(target.x, m.player.global_position.y, target.z), Vector3.UP)
	m.player.camera.rotation.x = deg_to_rad(pitch)


func _frames(n: int) -> Array:
	var out := []
	var t := Time.get_ticks_usec()
	for i in n:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		out.append((now - t) / 1000.0)
		t = now
	return out


func _shots(m, mine: WorldObj, other: WorldObj, dir: String) -> void:
	mine.var_byte |= 1
	m.combat.mine_test(mine.pos)
	var fx: ExplosionFX = null
	for f in ExplosionPool.of(m).fx:
		if f.active:
			fx = f
	for k in TIMES.size():
		# the effect's own clock (saving a shot stalls the frame), the player kept in place
		var wall := Time.get_ticks_msec()
		while fx._t < TIMES[k] and (fx.active or Time.get_ticks_msec() - wall < (TIMES[k] - fx._t) * 1000.0):
			if k == TIMES.size() - 1:
				_view(m, mine, 11.0, -30.0)  # the scorch mark, from closer and above (a raised camera:
				m.player.camera.position.y = Player.EYE_HEIGHT + 5.0  # at eye height the ground is edge-on)
			else:
				_view(m, mine, 14.0)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var p := "%s/mine_explosion_%d_%.2fs.png" % [dir, k + 1, TIMES[k]]
		get_viewport().get_texture().get_image().save_png(p)
		print("EXPLOSION shot ", p)
	var dc: Decal = ExplosionPool.of(m).decals[0]
	print("EXPLOSION decal visible %s at %s size %s alpha %.2f, on screen at %s, camera %s" % [dc.visible,
			dc.global_position, dc.size, dc.modulate.a, m.player.camera.unproject_position(dc.global_position),
			m.player.camera.global_position])
	# the classic look: the original's FX script only (no remake explosion)
	m.hud.cockpit.set_mode(Cockpit.Mode.CLASSIC)
	_view(m, other, 14.0)
	for i in 30:
		await get_tree().process_frame
	other.var_byte |= 1
	var t0 := Time.get_ticks_msec()
	m.combat.mine_test(other.pos)
	while (Time.get_ticks_msec() - t0) < 150:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var c := "%s/mine_explosion_classic_0.15s.png" % dir
	get_viewport().get_texture().get_image().save_png(c)
	print("EXPLOSION shot ", c)


static func _median(a: Array) -> float:
	var s := a.duplicate()
	s.sort()
	return s[s.size() / 2]


static func _fmt(a: Array) -> String:
	return ", ".join(a.map(func(x: float) -> String: return "%.1f" % x))
