extends Node
## AGE art pass (rooms / ground / sky; art/README.md "AGE rooms, ground and sky"): the remade room backdrops and
## animation sheets exist at 6x and keep the original geometry (sizes, rect scale), the room hands remade pieces
## to the shader and still marks the logical mask; every 3D level gets AgeEnvArt (alien sky on its own
## Environment, horizon without bodies beyond the play area, GroundDetail with the level preset, roads in its lane
## field where the level has them), the light is the sun by day and the moon by night with a darker sky, and
## F2's classic look hands back AgeMain's original environment with everything hidden.
## Run: godot --headless --path . res://tests/test_age_art_env.tscn -- --game=age

var failures := 0
var checks := 0
const MIN_CHECKS := 97
const ROOMS := ["M6_00", "M6_01", "M6_02", "M6_03", "M6_04", "M5_00", "M2_01", "M9_00"]
const LEVELS := ["M1_00", "M1_01", "M2_00", "M2_09", "M4_00", "M4_01"]


func _ready() -> void:
	await get_tree().process_frame
	_check("game picked: age (%s)" % Game.id, Game.id == "age")
	await _rooms()
	for lv in LEVELS:
		await _level(lv)
	_clock()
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


func _rooms() -> void:
	for lv: String in ROOMS:
		var r := AgeRoom.new()
		add_child(r)
		r.load_room(lv)
		var p := AgeRoom.remade_backdrop_path(lv)
		var tex: Texture2D = load(p) if p != "" else null
		_check("%s: remade backdrop %s at 6x (%s)" % [lv, p, tex.get_size() if tex else "-"],
			tex != null and tex.get_width() == 1920 and tex.get_height() == r.data.view_height * 6)
		_check("%s: every animation sheet remade at the backdrop's scale (%d of %d)" % [lv, r.remade_sheets.size(), r.data.sheets.size()],
			r.remade_scale == 6 and r.remade_sheets.size() == r.data.sheets.size())
		if not r.data.layers.is_empty():
			r.enter()
			await get_tree().process_frame
			r._compose()
			var n := int(r._remake_view.material.get_shader_parameter("piece_count"))
			var drawn := r.mask.count(255)
			_check("%s: %d visible pieces go to the shader from the remade sheets, the logical mask still marks %d px, none left to the original pixels" % [lv, n, drawn],
				(n > 0) == (drawn > 0) and r._shader_mask.count(255) == 0)
		r.queue_free()
		await get_tree().process_frame


func _level(lv: String) -> void:
	var st := Game.state() as AgeState
	st.set_clock(90)
	var host := AgeMain.new()
	host.manual = true
	add_child(host)
	host.build(lv)
	AgeArtWarmup.run(host)   # what AgeGameplay._warm_up starts at load (not headless); checked in _art_warmup
	host.set_classic_look(false)
	await get_tree().process_frame
	var a: AgeEnvArt = host.env_art
	_check("%s: AgeEnvArt attached (build %.0f ms)" % [lv, a.build_ms if a else -1.0], a != null)
	if a == null:
		host.queue_free()
		return
	var we: WorldEnvironment = host.get("_world_env")
	_check("%s: remake look draws the alien sky on AgeEnvArt's Environment" % lv,
		we.environment == a.environment and a.environment.sky.sky_material == a.sky_material
		and a.sky_material.shader == preload("res://shaders/alien_sky.gdshader") and a.light.visible)
	var bodies := 0
	var inner := 1e9
	for n in a.horizon.find_children("*", "", true, false):
		if n is CollisionObject3D:
			bodies += 1
	inner = float(a.horizon.get_meta("inner_radius", 0.0))
	_check("%s: horizon draw-only beyond the play area (%d bodies, inner %.0f m > radius %.0f m)" % [lv, bodies, inner, a.radius],
		bodies == 0 and inner > a.radius)
	var gd := a.ground_detail
	_check("%s: GroundDetail with the level preset (id %d, scatter %s)" % [lv, gd.planet if gd else -1, gd.counts() if gd else {}],
		gd != null and gd.planet == AgeEnvArt.IDS[lv] and gd.preset_cfg.has("density"))
	var roads := float(AgeEnvArt.LEVELS[lv].road.get("road_amount", 0.0)) > 0.0
	var lane_px := 0
	if gd:
		for b in gd.lane:
			if b > 200:
				lane_px += 1
	_check("%s: roads %s in the ground's lane field (%d texels)" % [lv, roads, lane_px], (lane_px > 0) == roads)
	if gd and roads:
		var here := Vector2(host.player.global_position.x, host.player.global_position.z)
		_check("%s: the start lies on a road (lane %.2f)" % [lv, gd.sample(here).y], lv == "M4_00" or gd.sample(here).y > 0.5)
	# night
	st.set_clock(260)
	_check("%s: night: the light is the moon (%s, energy %.2f), sun %.0f deg below" % [lv, a.light_role, a.light.light_energy, a.sun_elevation],
		a.light_role == "moon" and a.light.light_energy < 0.3 and a.sun_elevation < 0.0)
	var zen: Color = a.sky_material.get_shader_parameter("zenith_color")
	_check("%s: night sky dark (zenith %s), stars on" % [lv, zen], zen.get_luminance() < 0.12
		and float(a.sky_material.get_shader_parameter("star_amount")) > 0.0)
	var night_mid: Color = a.sky_material.get_shader_parameter("mid_color")
	st.set_clock(90)
	var day_mid: Color = a.sky_material.get_shader_parameter("mid_color")
	_check("%s: day: the sun high (%.0f deg), brighter sky (mid %.2f, night %.2f)" % [lv, a.sun_elevation, day_mid.v, night_mid.v],
		a.light_role == "sun" and a.sun_elevation > 45.0 and day_mid.v > night_mid.v + 0.05
		and float(a.sky_material.get_shader_parameter("star_amount")) == 0.0)
	# F2
	host.set_classic_look(true)
	_check("%s: classic look: AgeMain's own environment, art hidden" % lv, we.environment == host.environment
		and not a.light.visible and not a.horizon.visible and not gd.visible)
	host.set_classic_look(false)
	_check("%s: back to the remake look" % lv, we.environment == a.environment and a.horizon.visible and gd.visible)
	await _art_warmup(lv, host)
	host.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _clock() -> void:
	_check("sun up through the day: dawn %.0f, noon %.0f, dusk %.0f, night %.0f deg" % [AgeEnvArt.sun_angles(0).x,
		AgeEnvArt.sun_angles(90).x, AgeEnvArt.sun_angles(180).x, AgeEnvArt.sun_angles(260).x],
		AgeEnvArt.sun_angles(0).x > 0.0 and AgeEnvArt.sun_angles(90).x > 55.0 and AgeEnvArt.sun_angles(180).x > 0.0
		and AgeEnvArt.sun_angles(180).x < 30.0 and AgeEnvArt.sun_angles(260).x < 0.0 and AgeEnvArt.sun_angles(340).x < 0.0)
	_check("moon only between sunset and sunrise", AgeEnvArt.moon_fade(100) == 0.0 and AgeEnvArt.moon_fade(260) == 1.0
		and AgeEnvArt.moon_fade(200) == 0.0 and AgeEnvArt.moon_fade(350) == 0.0)


## AgeArtWarmup (started at load, right after build): every material any art node of the level can draw (art
## scenes with hidden animation / morph parts, LowDetail made by the classic switch, the palette materials,
## ground, horizon, ground-detail chunks) had its pipeline key drawn by the warm-up.
func _art_warmup(lv: String, host: AgeMain) -> void:
	var w: AgeArtWarmup = host.get_node_or_null("AgeArtWarmup")
	_check("%s: AgeArtWarmup ran at load" % lv, w != null)
	if w == null:
		return
	var t0 := Time.get_ticks_msec()
	while not w.done and Time.get_ticks_msec() - t0 < 3000:   # FRAMES frames and MIN_TIME 0.3 s
		await get_tree().process_frame
	var mats := {}
	var missing := []
	var art_nodes := 0
	for n in host.find_children("*", "GeometryInstance3D", true, false):
		if w.is_ancestor_of(n):
			continue
		var inside := false
		var p: Node = n
		while p and p != host:
			if p.has_meta("art_replacement") or p == host.env_art or p.name == "Ground":
				inside = true
				break
			p = p.get_parent()
		if not inside:
			continue
		art_nodes += 1
		for e in AgeArtWarmup.materials_of(n):
			var m: Material = e[0]
			mats[m] = true
			var k := AgeArtWarmup.key_of(m, e[1], "o")
			if not w.keys.has(k) and missing.size() < 6:
				missing.append("%s %s %s" % [n.get_path(), m.resource_name if m.resource_name != "" else m.get_class(), k])
	for lit in [true, false]:
		var pm: Material = host.palette.material(lit)
		if not w.seen.has(pm):
			missing.append("palette material %s" % lit)
	var st := {"copies": w.copies, "keys": w.keys.size(), "setup_ms": w._setup_ms}
	_check("%s: the warm-up drew every art material's pipeline (%d materials on %d art nodes; %d copies, %d keys, setup %.0f ms) %s"
		% [lv, mats.size(), art_nodes, st.get("copies", 0), st.get("keys", 0), st.get("setup_ms", 0.0), missing],
		w.done and missing.is_empty() and mats.size() > 0)
