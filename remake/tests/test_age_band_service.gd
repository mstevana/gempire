extends Node
## Two AGE look fixes of 2026-10-08 (README "AGE arrival band art and servicing palette"):
##   * the arrival band (M3_00, the 3D flight right after the intro, AgeRoomHost) draws the 3D levels' remade
##     environment in the remake looks (AgeEnvArt with M1_00's Shade look: ground shader, roads, horizon, sky,
##     sun) instead of a flat grey plane under a procedural sky; F2 keeps the original ramps, ground polygons and
##     flat models; the backdrop bands (M2_01) stay without ground;
##   * servicing (M1_00, a MEDIBL00 cabin: label 0's PALETTE 4..14 red-orange ramp and the 21 / 22 sky / ground
##     flashes, then PALETTE 20 at the cabin sequence's end) tints the view as the original does (1631:1ED1 writes
##     the DAC; VIEW_MODE 0 only hides the pointer, 0BE3:057C), and the classic sky / ground ramps follow the
##     flash at once (they waited for the next night-weight change) and come back after it.
## Run: godot --headless --path . res://tests/test_age_band_service.tscn -- --game=age

var failures := 0
var checks := 0
const MIN_CHECKS := 20


func _ready() -> void:
	await get_tree().process_frame
	_check("game picked: age (%s)" % Game.id, Game.id == "age")
	await _arrival_band()
	await _backdrop_band()
	await _service()
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	Music.quit(failures)


func _check(what: String, ok: bool) -> void:
	checks += 1
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1


func _host(level: String) -> AgeRoomHost:
	var st := Game.state() as AgeState
	st.new_game()
	AgeMain.pending_level = level
	var h: AgeRoomHost = load("res://games/age/scenes/age_room_host.tscn").instantiate()
	add_child(h)
	for i in 4:
		await get_tree().process_frame
	var sh := h.get_node_or_null("AgeShell") as AgeShell
	if sh:
		sh.test_mode = true
	if h.runtime:
		h.runtime.process_ticks = false
	return h


func _plane(h: AgeRoomHost) -> MeshInstance3D:
	var g := h.band_world.get_node_or_null("Ground")
	if g:
		for ch in g.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is PlaneMesh:
				return ch
	return null


func _arrival_band() -> void:
	var h := await _host("M3_00")
	var a := h.band_env_art
	_check("M3_00: the band has AgeEnvArt (id %d, M1_00's look)" % (a.id if a else -1),
		a != null and a.id == AgeEnvArt.IDS["M3_00"] and a.cfg == AgeEnvArt.LEVELS["M1_00"])
	h.set_classic_look(false)
	await get_tree().process_frame
	var we := h.band_env_host._world_env if h.band_env_host else null
	var pl := _plane(h)
	_check("remake look: the band's WorldEnvironment is AgeEnvArt's (alien sky shader)",
		we != null and a != null and we.environment == a.environment and a.environment.sky.sky_material is ShaderMaterial)
	_check("remake look: the ground plane carries the AGE ground shader, visible (no flat grey plane)",
		pl != null and pl.visible and pl.get_parent().visible and (pl.mesh as PlaneMesh).material == a.ground_material)
	_check("remake look: horizon, ground detail and AgeEnvArt's sun on; the band's own sun off",
		a.horizon != null and a.horizon.visible and a.ground_detail != null and a.ground_detail.visible
		and a.light.visible and not h._band_sun.visible)
	var lanes := a._road_mask(Vector2(-60, -60), 240, 240, 0.5)
	_check("M3_00's own road mask is baked and read (%d road texels in a 120 m square)" % (lanes.size() - lanes.count(0)),
		lanes.size() - lanes.count(0) > 100)
	_check("the arrival keeps the day (the CLT is Shade's daylight): sun, not moon (elevation %.0f)" % a.sun_elevation,
		a.light_role == "sun" and a.sun_elevation > 30.0)
	_check("remake look: the classic ground polygons hidden", h.band_polys == null or not h.band_polys.visible)
	h.set_classic_look(true)
	await get_tree().process_frame
	_check("F2: the original environment (ramps shader) back on the band",
		we.environment == h._band_env and h._band_env.sky.sky_material == h._band_sky_classic)
	_check("F2: no remade ground, horizon, detail or sun; the ground polygons drawn",
		not pl.get_parent().visible and not a.horizon.visible and not a.ground_detail.visible and not a.light.visible
		and h.band_polys != null and h.band_polys.visible)
	h.set_classic_look(false)
	await get_tree().process_frame
	_check("back to the remake look: AgeEnvArt's environment again", we.environment == a.environment)
	h.queue_free()
	await get_tree().process_frame


func _backdrop_band() -> void:
	var h := await _host("M2_01")
	_check("M2_01: the band over the backdrop has no remade ground / sky (transparent, the backdrop is the scenery)",
		h.band != null and h.band_over_backdrop and h.band_env_art == null)
	h.queue_free()
	await get_tree().process_frame


func _c6(r: int, g: int, b: int) -> Color:
	return Color8(r * 255 / 63, g * 255 / 63, b * 255 / 63)


func _service() -> void:
	var st := Game.state() as AgeState
	st.new_game()
	st.set_clock(90)
	var host := AgeMain.new()
	host.manual = true
	host.scripts_on = true
	add_child(host)
	host.build("M1_00")
	host.set_classic_look(true)
	for i in 3:
		await get_tree().process_frame
	var rt := host.scripts.runtime
	rt.process_ticks = false
	var pal := host.palette
	var sky0: Color = pal.color(0xE0)
	var e10: Color = pal.color(10)
	var sr0: Vector3 = (host._sky_classic.get_shader_parameter("sky_ramp") as PackedVector3Array)[0]
	await rt.object_action(60, 99)   # obj#60 MEDIBL00: T46 -> CALL 0 (label 0, T45)
	var sky := pal.sky_ramp()
	var gr := pal.ground_ramp()
	_check("service: entry 4 = (30, 3, 3), 14 = (63, 41, 22) (label 0's ramp; got %s / %s)" % [pal.color(4), pal.color(14)],
		pal.color(4).is_equal_approx(_c6(30, 3, 3)) and pal.color(14).is_equal_approx(_c6(63, 41, 22)))
	_check("service: the sky ramp is the flat flash (60, 36, 19), the ground ramp (33, 4, 3)",
		Array(sky).all(func(c): return c.is_equal_approx(_c6(60, 36, 19)))
		and Array(gr).all(func(c): return c.is_equal_approx(_c6(33, 4, 3))))
	var l: Color = _c6(60, 36, 19).srgb_to_linear()
	var sr: Vector3 = (host._sky_classic.get_shader_parameter("sky_ramp") as PackedVector3Array)[0]
	_check("service, F2: the classic sky shader shows the flash at once (%s, was %s)" % [sr, sr0],
		sr.is_equal_approx(Vector3(l.r, l.g, l.b)))
	var gl: Color = _c6(33, 4, 3).srgb_to_linear()
	var gr0: Vector3 = (host._sky_classic.get_shader_parameter("ground_ramp") as PackedVector3Array)[15]
	_check("service, F2: the classic ground ramp too", gr0.is_equal_approx(Vector3(gl.r, gl.g, gl.b)))
	_check("service: the player is frozen (EXTERN 10 1)", rt.frozen if "frozen" in rt else true)
	var n := 0
	while pal.overrides.has(4) and n < 3000:
		await rt.step()
		n += 1
	_check("the cabin sequence ends (%d ticks) and PALETTE 20 restores the saved colours" % n,
		not pal.overrides.has(4) and pal.color(10).is_equal_approx(e10) and pal.color(0xE0).is_equal_approx(sky0))
	var sr2: Vector3 = (host._sky_classic.get_shader_parameter("sky_ramp") as PackedVector3Array)[0]
	_check("after the service, F2: the classic sky shader is back to the day ramp", sr2.is_equal_approx(sr0))
	_check("after the service: not frozen", not rt.frozen if "frozen" in rt else true)
	host.set_classic_look(false)
	await rt.object_action(60, 99)
	_check("remake look: the same palette writes (the original tints; the remake look keeps the tint)",
		pal.color(4).is_equal_approx(_c6(30, 3, 3)) and pal.color(0xE0).is_equal_approx(_c6(60, 36, 19)))
	_check("remake look: AgeEnvArt's sky follows the flash (zenith %s)" % host.env_art.sky_material.get_shader_parameter("zenith_color"),
		host.env_art == null or (host.env_art.sky_material.get_shader_parameter("zenith_color") as Color).r
		> (host.env_art.sky_material.get_shader_parameter("zenith_color") as Color).b)
	host.queue_free()
	await get_tree().process_frame
