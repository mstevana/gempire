extends Node
## AGE leftovers (2026-10-03): the missile camera (AgeMissile: the original's F2 flight from 07B9:02F8 / 04F3 /
## 14D0:05A4, the remake key T / pad LT + A, the right button ending it, Save greyed, the radar, the FORMEC shown,
## no sprites in the classic look, Beings and the environment paused, free shots without range, the player's own
## FORMEC hittable), the shot range limit outside missile mode, the objective / journal / optional hints (5
## languages, saved with the game), the sprite animation frames of the render hook 1631:3D2D (Beings idle / blink /
## wind-up, creatures' walk / attack) drawn in the classic look, and the remake look of every AGE weapon, NPC shot,
## thrown item and explosion (ShotFX families, interpolated flying shots, only warmed materials), the classic hit
## picture (2OM rect 0x39).
## Run: godot --headless --path . res://tests/test_age_play.tscn -- --game=age   (run_tests.sh adds --game=age)

var failures := 0
var checks := 0
const MIN_CHECKS := 145


func _ready() -> void:
	await get_tree().process_frame
	if Game.id != "age":
		_check("run with -- --game=age (current game: %s)" % Game.id, false)
		_finish()
		return
	_missile_logic()
	_texts()
	_journal_logic()
	_controls()
	var host := await _host()
	if host:
		await _missile_host(host)
		_anim(host)
		await _billboard()
		await _shots(host)
		await _grenade_blast(host)
		await _journal_host(host)
		await _aim_ray(host)
		await _pointer_click(host)
		await _click_arming(host)
		await _inventory(host)
		host.queue_free()
		await get_tree().process_frame
	_finish()


func _finish() -> void:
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


func _host() -> AgeMain:
	var st := Game.state() as AgeState
	st.new_game()
	AgeJournal.reset()
	var host := AgeMain.new()
	host.manual = true
	add_child(host)
	host.build("M1_00")
	await get_tree().process_frame
	await get_tree().process_frame
	_check("host M1_00 built with gameplay and shell", host.gameplay != null and host.shell != null)
	if host.shell:
		host.shell.test_mode = true
	return host


# ------------------------------------------------------------------ missile camera: logic

func _missile_logic() -> void:
	var m := AgeMissile.new()
	m.params = AgeData.level("M1_00").get("params", [])
	_check("M1_00 params: altitude +0x34 = 105, speed +0x36 = 30", m.altitude() == 105 and int(m.params[27]) == 30)
	var pm := WorldLoader.yaw_basis(90)   # the player faces +x (east)
	var off := m.start(Vector3(1000, -15, 2000), pm, 12, 2)
	_check("start with a laser switched on: no switch-off, laser flight, max speed 30", not off and m.laser and m.max_speed() == 30)
	_check("start: 50 units behind the player on his forward axis, y = -15 (07B9:0392..0466): %s" % m.pos,
		m.pos.is_equal_approx(Vector3(950, -15, 2000)))
	_check("start: the flight starts along the PLAYER'S heading (07B9:05F7 copies [0x2620] = his matrix into the camera): heading %d" % m.heading(),
		m.m.is_equal_approx(pm) and m.move_m.is_equal_approx(pm) and m.heading() == 90)
	m.stop()
	# DOSBox 2026-10-04: from the M1_00 start (-3744, 3206), heading 180, the first launch flew straight at EGLISE
	m.start(Vector3(-3744, -15, 3206), WorldLoader.yaw_basis(180), 12, 2)
	for k in 60:
		m.tick()
	_check("a launch at heading 180 flies along it (x stays %d, z %d -> toward EGLISE at z -3070), heading %d, level flight" % [int(m.pos.x), int(m.pos.z), m.heading()],
		absi(int(m.pos.x) + 3744) <= 1 and m.pos.z < 3206 - 200 and m.heading() == 180 and m.bank() == 0 and m.m.y.is_equal_approx(Vector3.UP))
	m.stop()
	_check("no laser (a tool switched on): the item is switched off first, speed 3 / 8 = 11", m.start(Vector3.ZERO, Basis.IDENTITY, 2, 1)
		and not m.laser and m.max_speed() == 11)
	m.stop()
	m.start(Vector3(0, -15, 0), Basis.IDENTITY, 13, 2)
	var speeds := []
	for k in 12:
		m.tick()
		speeds.append(m.speed)
	_check("speed +1 every 4th tick from 0 (07B9:05D7): %s" % [speeds], speeds == [0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3])
	_check("climbs 1 unit a tick toward -(params +0x34): y %d after 12 ticks" % int(m.pos.y), int(m.pos.y) == -27)
	for k in 200:
		m.tick()
	_check("altitude reached and held at -105, speed at its maximum 30", int(m.pos.y) == -105 and m.speed == 30)
	var z0 := m.pos.z
	m.tick()
	_check("moves speed units a tick along the camera's forward axis (heading 0 = +z): dz %d" % int(m.pos.z - z0), int(m.pos.z - z0) == 30)
	# steering
	m.pointer_x = 160 + 60
	m.tick()
	_check("pointer 60 px right: steer (x - 160) / 6 = 10, then the decay -> %d; yaw 9 / 4 = 2 degrees (heading %d)" % [m.steer, m.heading()],
		m.steer == 9 and m.heading() == 2)
	_check("the drawn view banks by the steering word: %d degrees (07B9:06D4, after [0x2620] took the yaw)" % _bank_of(m),
		m.bank() == 9 and _bank_of(m) == 9 and m.move_m.y.is_equal_approx(Vector3.UP))
	m.pointer_x = 160
	var h := []
	var banks := []
	for k in 25:
		m.tick(1)
		h.append(m.steer)
		banks.append(_bank_of(m))
	_check("right arrow: +1 a tick, clamped to 18, the pointer back at 160", h.back() == 18 and m.pointer_x == 160)
	_check("the bank follows the steering word, no corkscrew (held at the clamp: %s)" % [banks.slice(-4)],
		banks == h and m.move_m.y.is_equal_approx(Vector3.UP))
	var decay := []
	for k in 30:
		m.tick()
		decay.append(_bank_of(m))
	_check("no input: the steering decays to 0 and the view is level again (bank %s)" % [decay.slice(0, 4)],
		m.steer == 0 and m.bank() == 0 and decay.back() == 0 and decay[0] == 17 and m.m.is_equal_approx(m.move_m))
	_check("radar: oxygen spheres colour 15 and the FORMEC colour 6 only, scaled into the HUD's box", _radar_ok())
	var t := m.godot_transform(1.0)
	_check("view transform: WorldObj's axis change (original +z forward -> Godot -Z view)", (-t.basis.z).dot(WorldLoader.to_godot([m.m.z.x, m.m.z.y, m.m.z.z]).normalized()) > 0.99)


## The levels' A(WORLD, 1) scripts CALL 98, whose PALETTE ops set entries 4..14 to greys (r = g = b), 9 to 6 6 6.
func _grey_launch() -> bool:
	for lv in ["M1_00", "M2_00", "M4_00"]:
		var calls := false
		var greys := {}
		for t in AgeData.level(lv).get("triggers", []):
			var sc: Array = t.get("script", [])
			if int(t.get("key", 0)) == -999 and int(t.get("param", 0)) == 1:
				calls = sc.any(func(l): return String(l).ends_with("CALL 98"))
			elif String(t.get("event", "")) == "label" and int(t.get("key", 0)) == 98:
				for l in sc:
					var w := String(l).split(" ", false)
					if w.size() >= 6 and w[1] == "PALETTE" and int(w[3]) == int(w[4]) and int(w[4]) == int(w[5]):
						greys[int(w[2])] = int(w[3])
		for i in range(4, 15):
			if not greys.has(i):
				return false
		if not calls or greys[9] != 6:
			return false
	return true


## The drawn matrix's roll about the flight's forward axis, in whole degrees (positive: steering right).
func _bank_of(m: AgeMissile) -> int:
	var x := m.m.x
	return roundi(rad_to_deg(atan2(x.dot(m.move_m.y), x.dot(m.move_m.x))))


func _radar_ok() -> bool:
	var m := AgeMissile.new()
	m.start(Vector3(0, -15, 0), Basis.IDENTITY, 12, 2)
	var objs := []
	for spec in [[0, 1, Vector3(0, -15, 50)], [1, 650, Vector3(0, -100, 1000)], [2, 31, Vector3(10, -15, 30)], [3, 650, Vector3(9000, -100, 0)]]:
		var o := WorldObj.new()
		o.index = spec[0]
		o.id = spec[1]
		o.pos = spec[2]
		objs.append(o)
	var d := m.radar_dots(objs, 0, 260.0)
	var cols := d.map(func(e): return int(e.colour))
	return cols == [6, 15] and absf(float(d[1].z) - (1000.0 - m.pos.z) * 260.0 / 6912.0) < 0.01


# ------------------------------------------------------------------ texts (5 languages)

func _texts() -> void:
	var stages := AgeText.stages()
	var miss := []
	for s in stages:
		for l in ["en", "fr", "de", "it", "es"]:
			if AgeText.t("obj_" + s, l) == "obj_" + s or AgeText.t("obj_" + s, l) == "":
				miss.append("obj_%s/%s" % [s, l])
			for n in AgeText.hint_count(s):
				var k := "hint_%s_%d" % [s, n + 1]
				if not AgeText.has(k) or AgeText.t(k, l) == "":
					miss.append(k + "/" + l)
	_check("objective stages %d, each with its text and 1-2 hints in en / fr / de / it / es (missing %s)" % [stages.size(), miss],
		stages.size() == 17 and miss.is_empty() and stages.all(func(s): return AgeText.hint_count(s) >= 1))
	var keys := ["journal_title", "journal_objective", "journal_hints", "journal_clues", "journal_hint_next", "menu_objective"]
	var ok := true
	for k in keys:
		var seen := {}
		for l in ["en", "fr", "de", "it", "es"]:
			seen[AgeText.t(k, l)] = true
		ok = ok and AgeText.has(k) and (seen.size() >= 3 or k == "journal_title")
	for lv in Game.def.levels:
		ok = ok and AgeText.has("lvl_" + lv)
	_check("journal UI and the 14 level names in five languages", ok)
	var act_ok := true
	for l in ["en", "fr", "de", "it", "es"]:
		GameState.language = l
		act_ok = act_ok and I18n.ui("act_missile_camera") != "act_missile_camera" and I18n.ui("actdesc_missile_camera") != "actdesc_missile_camera"
	var it_name := ""
	GameState.language = "it"
	it_name = I18n.ui("act_missile_camera")
	GameState.language = "en"
	_check("the missile camera action is named in all five languages (it: %s)" % it_name, act_ok and it_name == "Telecamera missile")


# ------------------------------------------------------------------ objective / journal logic

func _journal_logic() -> void:
	var st := AgeState.new()
	st.new_game()
	var seq := []
	st.level = "M3_00"
	seq.append(AgeJournal.stage(st))
	st.level = "M1_00"
	seq.append(AgeJournal.stage(st))
	# the variables as the level scripts set them, step by step, with the level they are set in (checked against
	# every SET_GVAR of the listings 2026-10-04): bar, Teknos, bar (Mother Lio), church 1 (no variable), ship and
	# desert, Monh 1, church 2, palace (Lonasi), prison -> church (entry resets gvar24), the freed priest's
	# blessing, Monh 2 (the DARC), the robots, the ship back (clears gvar45), the Teknos (the bomb), the ship
	for step in [["M6_00", {20: 1, 22: 1}], ["M6_01", {21: 1, 20: 2}], ["M6_00", {20: 3}], ["M6_04", {}],
			["M5_00", {}], ["M4_00", {}], ["M4_00", {23: 1}], ["M6_04", {23: 2, 25: 1, 22: 4, 20: 4, 14: 1}],
			["M6_02", {23: 3, 24: 2}], ["M1_01", {23: 3}], ["M6_04", {24: 0}], ["M6_04", {25: 2}],
			["M4_00", {21: 2}], ["M4_01", {45: 1}], ["M5_00", {}], ["M6_01", {45: 0}], ["M6_01", {21: 3}],
			["M5_00", {100: 1}]]:
		st.level = step[0]
		for v in step[1]:
			st.set_var(v, step[1][v])
		var s := AgeJournal.stage(st)
		if seq.back() != s:
			seq.append(s)
	st.level = "M2_00"
	st.set_var(18, 1)
	seq.append(AgeJournal.stage(st))
	st.set_var(18, 2)
	seq.append(AgeJournal.stage(st))
	st.level = "M2_01"
	seq.append(AgeJournal.stage(st))
	_check("objective stages follow the story order: %s" % [seq], seq == ["arrival", "bar", "factory", "bar_again", "church",
		"hermit", "back_church", "palace", "prison", "freed", "monh", "robots", "darc_back", "to_fortress", "fortress",
		"fortress_arm", "fortress_drop", "done"])
	_check("no objective after the end; objective text otherwise", AgeJournal.objective(st) == "" and AgeJournal.objective(st, "M1_00") != "")
	# AGE DOSBox check step 6 (2026-10-04): the complete global variables read from the original's saves (and its
	# Display Vars page) at each stage of a replay from the bar to the fortress, with the level they were in
	var dos := [
		["M1_00", {95: 99}, "bar"],
		["M1_00", {20: 1, 22: 1, 95: 50}, "factory"],
		["M1_00", {20: 2, 21: 1, 22: 1, 95: 50}, "bar_again"],
		["M1_00", {20: 3, 21: 1, 22: 1, 95: 52}, "church"],
		["M4_00", {20: 3, 21: 1, 22: 1, 41: 1, 95: 50}, "hermit"],
		["M4_00", {20: 3, 21: 1, 22: 1, 41: 1, 43: 1, 95: 50}, "hermit"],
		["M1_00", {14: 1, 20: 4, 21: 1, 22: 4, 23: 2, 25: 1, 27: 1, 43: 1, 95: 51}, "palace"],
		["M1_01", {14: 1, 20: 4, 21: 1, 22: 4, 23: 3, 24: 2, 25: 1, 27: 1, 43: 1}, "prison"],
		["M4_00", {14: 1, 20: 4, 21: 1, 22: 4, 23: 3, 25: 2, 27: 1, 28: 1, 30: 1, 43: 1, 95: 53}, "monh"],
		["M4_00", {14: 1, 20: 4, 21: 2, 22: 4, 23: 3, 25: 2, 27: 1, 28: 2, 30: 1, 43: 1, 95: 53}, "robots"],
		["M4_01", {14: 1, 20: 4, 21: 2, 22: 4, 23: 3, 25: 2, 27: 2, 28: 2, 30: 1, 43: 1, 95: 53}, "robots"],
		["M2_00", {14: 1, 20: 4, 21: 3, 22: 4, 23: 3, 25: 2, 27: 2, 28: 2, 30: 1, 43: 1, 95: 52}, "fortress"]]
	var dos_ok := true
	var dos_seen := []
	for d in dos:
		var s2 := AgeState.new()
		s2.new_game()
		s2.level = d[0]
		for v in d[1]:
			s2.set_var(v, d[1][v])
		dos_seen.append(AgeJournal.stage(s2))
		dos_ok = dos_ok and dos_seen.back() == d[2]
	_check("objective stages on the original's own variables (DOSBox replay, step 6; the fortress with gvar100 = 0): %s" % [dos_seen], dos_ok)
	AgeJournal.reset()
	AgeJournal.add("M1_00", "npc", "«Hello there!»")
	AgeJournal.add("M1_00", "npc", "«Hello there!»")
	AgeJournal.add("M6_00", "", "╚ A\\message!Ã")
	_check("journal: each line once per level, the glyphs dropped ('%s', '%s')" % [AgeJournal.entries[0].text, AgeJournal.entries[1].text],
		AgeJournal.entries.size() == 2 and AgeJournal.entries[0].text == "Hello there!" and AgeJournal.entries[1].text == "A message!")
	var d := AgeJournal.to_dict()
	AgeJournal.reset()
	AgeJournal.from_dict(d)
	_check("journal dict round trip", AgeJournal.entries.size() == 2 and AgeJournal.entries[1].lv == "M6_00")
	st.load_level("M1_00")
	var lvmsg: String = String(st.level_data.messages[2]) if st.level_data.messages.size() > 2 else ""
	_check("story lines: Beings / computer lines and the level's own messages, not the engine's ALL strings",
		AgeJournal.is_story_line(st, "npc", "x") and AgeJournal.is_story_line(st, "", lvmsg)
		and not AgeJournal.is_story_line(st, "", st.global_message(52) + "12"))
	_check("hints are off by default ([assist] hints)", not AgeJournal.hints_enabled())
	AgeJournal.hints_seen = {}
	st.level = "M1_00"
	for v in [18, 20, 21, 22, 23, 24, 25, 45, 100]:
		st.set_var(v, 0)
	var n0 := AgeJournal.hints(st).size()
	var r1 := AgeJournal.reveal_hint(st)
	var r2 := AgeJournal.reveal_hint(st)
	var r3 := AgeJournal.reveal_hint(st)
	_check("hints revealed one at a time for the stage (bar: 2): %d -> %d, then none" % [n0, AgeJournal.hints(st).size()],
		n0 == 0 and r1 and r2 and not r3 and AgeJournal.hints(st).size() == 2)


# ------------------------------------------------------------------ controls

func _controls() -> void:
	_check("missile_camera action: default key T (the original's F2 is the look toggle), pad LT + A",
		InputMap.has_action("missile_camera") and Controls.key_of("missile_camera") is InputEventKey
		and Controls.key_of("missile_camera").physical_keycode == KEY_T
		and Controls.default_pad("missile_camera") == Controls.PAD_COMBO + JOY_BUTTON_A)
	_check("AGE's rebindable list ends with missile_camera; a pad binding can be set", Controls.rebindable_actions().back() == "missile_camera"
		and Controls.pad_rebindable("missile_camera"))
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_K
	Controls.rebind("missile_camera", ev)
	var cfg := ConfigFile.new()
	cfg.load(Controls.CFG)
	var saved := int(cfg.get_value("keys", "missile_camera", -1))
	Controls.reset_bindings()
	_check("rebinding saves it in controls.cfg [keys] (%d) and reset restores T" % saved, saved == KEY_K
		and Controls.key_of("missile_camera").physical_keycode == KEY_T)
	var om := OptionsMenu.new()
	add_child(om)
	var listed: bool = om._bind_buttons.has("missile_camera")
	om.queue_free()
	var ks := KeysScreen.new()
	add_child(ks)
	var found := ks.find_children("*", "Label", true, false).any(func(l): return (l as Label).text == I18n.ui("act_missile_camera"))
	ks.queue_free()
	_check("Options -> controls and the Keys screen list it (AGE)", listed and found)


# ------------------------------------------------------------------ missile camera on the host

func _missile_host(host: AgeMain) -> void:
	var g := host.gameplay
	var s := host.shell
	g.stats.reset()
	g.selector.reset()
	g.selector.take(65)   # Laser B: kind 13
	g.selector.select(65)
	g.selector.toggle()
	var cam := host.player.camera
	var cam_before := cam.transform
	g.combat.events.clear()
	var ev := InputEventAction.new()
	ev.action = "missile_camera"
	ev.pressed = true
	g._unhandled_input(ev)
	_check("T launches the missile camera: A(WORLD, 1), laser flight, combat in missile mode, the FORMEC locked",
		g.missile.active and g.missile.laser and g.combat.missile_mode and host.player.locked
		and g.combat.events.has(["A", -999, 1]))
	var look0: bool = host.classic_look
	var mpos := WorldLoader.to_godot([g.missile.pos.x, g.missile.pos.y, g.missile.pos.z])
	host.set_classic_look(true)
	g._drive_missile_camera()
	_check("classic look: the view is the camera object (top level, at the missile's pose)", cam.top_level
		and cam.global_position.distance_to(mpos) < 0.01)
	_check("classic look: the missile is not drawn (the original never draws MISSIL.3D)",
		g.missile_node != null and g.missile_node.is_inside_tree() and not g.missile_node.visible)
	host.set_classic_look(false)
	g._drive_missile_camera()
	var mn := g.missile_node
	var chase := g.missile.godot_transform(1.0) * (AgeGameplay.CHASE * Model3D.unit_scale)
	_check("remake look: the MISSIL art flies at the missile's pose, shown, the view CHASE behind it",
		mn != null and mn.is_inside_tree() and mn.visible and mn.global_position.distance_to(mpos) < 0.01
		and mn.find_children("*", "MeshInstance3D", true, false).size() > 0
		and cam.global_position.distance_to(chase) < 0.01)
	var fx := ShotFX.of(host)
	_check("remake look: ShotFX tracks its exhaust (the missile family: flame, glow, smoke trail, light)",
		fx._tracked.any(func(e): return e.node == mn.get_node("Exhaust") and e.fam == "missile"))
	_check("remake look in flight: the subtle camera feed (desaturated, scanlines) is over the 3D view, under the HUD",
		g.feed != null and g.feed.visible and (g.feed.get_parent() as CanvasLayer).layer < host.shell.layer.layer)
	host.set_classic_look(true)
	host._process(0.0)
	g._drive_missile_camera()
	var sky_mat: ShaderMaterial = host.environment.sky.sky_material
	var fc := AgeMissile.flat_colours(host.loader.data.get("header", {}))
	var want_sky := host.palette.color(int(fc[0])).srgb_to_linear()
	var got_sky: Vector3 = sky_mat.get_shader_parameter("flat_sky")
	_check("F2 in flight: 327B:0000's flat sky / ground (world colours %s: sky blue) instead of the gradients, no feed" % [fc],
		bool(sky_mat.get_shader_parameter("flat_mode")) and fc == [3, 9]
		and got_sky.is_equal_approx(Vector3(want_sky.r, want_sky.g, want_sky.b)) and want_sky.b > 0.9 and want_sky.r < 0.01
		and not g.feed.visible)
	var want_gr := host.palette.color(int(fc[1])).srgb_to_linear()
	var got_gr: Vector3 = sky_mat.get_shader_parameter("flat_ground")
	_check("F2 in flight: the flat ground is the live palette's colour 9 (grey once the launch script ran)",
		got_gr.is_equal_approx(Vector3(want_gr.r, want_gr.g, want_gr.b)))
	_check("F2 in flight: each launch script (A(WORLD, 1), M1_00 / M2_00 / M4_00) calls label 98: PALETTE 4..14 greys (9 = 6 6 6), the grey models", _grey_launch())
	host.set_classic_look(look0)
	host._process(0.0)
	_check("the player's own FORMEC (object 1) is shown during the flight", not host.player_obj().hidden)
	_check("classic look: no sprite is drawn during the flight ([0x85D] = 0)", SpriteBillboard.hidden_all)
	s.hud.read(host)
	_check("Save greyed in missile mode (hud.missile), the radar forced on and showing the spheres / FORMEC",
		s.hud.missile and not s.can_save() and s.hud.radar_on and s.hud.radar.all(func(e): return int(e.colour) in [6, 15]))
	# Beings stand still, environment paused, shots free and unlimited
	var n := g.combat.npc_of(197)
	var o := g.combat._obj(197)
	n["rt_dormant"] = 0
	var p0 := o.pos
	var o2 := g.stats.oxygen()
	var dose := g.stats.dose()
	g.missile.pointer_x = 250   # steer: the orientation changes
	for k in 40:
		g.tick()
	g._drive_missile_camera()
	# drawn between the last two tick poses (remake look) or at the tick pose (classic), as the view
	var mp2 := g.missile.godot_transform(1.0 if host.classic_look else clampf(g._acc / AgeGameplay.TICK, 0.0, 1.0)).origin
	_check("the missile node follows the flight every frame (moved %.1f m, at the drawn pose)" % mn.global_position.distance_to(mpos),
		is_instance_valid(mn) and g.missile_node == mn and mn.global_position.distance_to(mp2) < 0.01 and mp2.distance_to(mpos) > 1.0)
	_check("in flight the Beings are not run (14D0:0257) and no oxygen is used (14D0:0109)", o.pos == p0 and g.stats.oxygen() == o2)
	var hp := int(n.hp)
	var shot := g.combat.fire(197)
	_check("a shot in flight costs no dose and has no range limit (Being 197 hit far away: %d -> %d)" % [hp, int(n.hp)],
		shot and g.stats.dose() == dose and int(n.hp) < hp)
	g.stats.set_stat(AgeStats.SCREEN, 0)   # no protection: 8 x (power +9 = 1 - 0)
	var surv := g.stats.survival()
	g.combat.fire(g.combat.player_index)
	_check("a shot at the player's own FORMEC hits the player (1A7E:2A41): survival %d -> %d" % [surv, g.stats.survival()],
		g.stats.survival() < surv)
	g.stats.reset()
	# the right button ends it (the shell), the view and controls come back
	g.combat.events.clear()
	var rb := InputEventMouseButton.new()
	rb.button_index = MOUSE_BUTTON_RIGHT
	rb.pressed = true
	s._input(rb)
	_check("the right button ends the flight: A(WORLD, 2), the view back on the FORMEC, controls back",
		not g.missile.active and not g.combat.missile_mode and not cam.top_level and cam.transform.is_equal_approx(cam_before)
		and not host.player.locked and g.combat.events.has(["A", -999, 2]) and not SpriteBillboard.hidden_all)
	host._process(0.0)
	_check("after the flight: no camera feed, the classic sky back to its gradients",
		not g.feed.visible and (not host.classic_look or not bool(host.environment.sky.sky_material.get_shader_parameter("flat_mode"))))
	_check("the missile node is gone when the flight ends", g.missile_node == null
		and (not is_instance_valid(mn) or not mn.is_inside_tree()))
	await get_tree().process_frame
	_check("... and freed (no Missile node left on the host)", not is_instance_valid(mn) and host.get_node_or_null("Missile") == null)
	# the dashboard button launches it too, again along the player's heading (the last flight turned the camera);
	# the key ends it again
	var turned := g.missile.heading()
	host.player.rotation_degrees.y = -270.0   # the player faces heading 270
	host._process(0.0)
	s.press_hotspot(20)
	var on := g.missile.active
	var head := g.missile.heading()
	var along: bool = g.missile.m.is_equal_approx(host.player_obj().m)
	g._unhandled_input(ev)
	_check("the dashboard's missile button (HELP 20) launches it, the key ends it", on and not g.missile.active)
	_check("every launch starts along the player's heading (last flight ended at %d, this one starts at %d)" % [turned, head],
		along and head == 270 and turned != 270)
	host.player.rotation_degrees.y = 0.0
	host._process(0.0)
	# without a laser: the switched-on tool goes off
	g.selector.reset()
	g.selector.take(54)   # oxygen
	g.selector.select(54)
	g.selector.toggle()
	g.start_missile()
	_check("launched with a tool switched on: switched off first (07B9:035B), the slower flight", g.selector.armed == 0 and not g.missile.laser)
	g.end_missile()


# ------------------------------------------------------------------ sprite animation (render hook)

func _anim(host: AgeMain) -> void:
	var c := host.gameplay.combat
	var o := c._obj(197)   # MOTO2: idle 16, blink 14, wind-up 15
	var n := c.npc_of(197)
	n["rt_freeze"] = 0
	n["rt_fire_delay"] = 0
	n["mode"] = 0
	c.anim_rng.seed = 11
	c.model_frame0.clear()
	var drawn := []
	for k in 300:
		drawn.append(int(c.anim_pass([o]).get(197, -1)))
	var blinks := drawn.count(14)
	var single := true
	for k in range(1, drawn.size()):
		if drawn[k] == 14 and drawn[k - 1] == 14:
			single = false
	_check("Being idle: frame 16 (+0x1F), a blink frame 14 (+0x20 - 1) about 1 pass in 10, one pass long (%d / 300)" % blinks,
		drawn[0] == AgeCombat.file_frame0(o) and blinks > 12 and blinks < 45 and single and drawn.all(func(f): return f in [14, 16]))
	n["rt_fire_delay"] = 6
	var w1 := int(c.anim_pass([o]).get(197, -1))
	var w2 := int(c.anim_pass([o]).get(197, -1))
	_check("wind-up: the attack frame 15 (+0x20), shown from the next pass (the model's frame is rewritten after the blit)", w2 == 15 and w1 != 15)
	n["mode"] = 2
	c.anim_pass([o])
	_check("a wind-up of a Being that is not hostile is dropped (+0x19 = 0) and it shows idle", int(n.rt_fire_delay) == 0
		and int(c.model_frame0[o.model_name]) == 16)
	n["mode"] = 0
	n["rt_freeze"] = 5
	c.anim_pass([o])
	_check("frozen: idle", int(c.model_frame0[o.model_name]) == 16)
	n["rt_freeze"] = 0
	# creatures: two-frame walk and the attack frame
	var cr: WorldObj = null
	for wo in host.loader.objects:
		if wo.id >= 2 and wo.id <= 30 and wo.model and wo.model.is_sprite() and not c.creature_of(wo.index).is_empty():
			var sp: Dictionary = c.species.get(wo.id, {})
			if int(sp.get("b0A_aggressive", 0)) != 0:
				cr = wo
				break
	if cr:
		var sp: Dictionary = c.species.get(cr.id, {})
		var idle := int(sp.b0A_aggressive)
		var atk := int(sp.b0B_anim)
		c.model_frame0.clear()
		var seq := []
		for k in 5:
			c.anim_pass([cr])
			seq.append(int(c.model_frame0[cr.model_name]))
		c.creature_of(cr.index)["rt_fire_delay"] = 3
		c.anim_pass([cr])
		var a := int(c.model_frame0[cr.model_name])
		c.creature_of(cr.index)["rt_fire_delay"] = 0
		_check("creature %s: walks %d / %d every pass (+0x0A, +0x0B - 1), attack frame %d: %s" % [cr.model_name, idle, atk - 1, atk, seq],
			seq[0] != seq[1] and seq[0] == seq[2] and idle in seq and (atk - 1) in seq and a == atk)
	else:
		_check("a creature with an idle frame in M1_00", false)
	c.missile_mode = true
	_check("no animation pass in missile mode", c.anim_pass([o]).is_empty())
	c.missile_mode = false
	_check("2OM explosion frames: frames params[0] .. +params[2] come from 2OM (M2_00 p 5 / 6: frame 7 -> rect 0x39 = %s)" % [AgeCombat.sheet_frame(7, [5, 12, 6])],
		AgeCombat.sheet_frame(7, [5, 12, 6]) == ["2OM", 0x39] and AgeCombat.sheet_frame(16, [0, 12, 7]) == ["world", 16])
	var frames := host.gameplay.anim_step()
	_check("the host's pass covers the drawn sprite objects (%d)" % frames.size(), frames.size() > 0)


func _billboard() -> void:
	var img16 := SpriteBillboard.frame_image("MOTO2", 16)
	var png := Image.load_from_file(ProjectSettings.globalize_path(Game.data("sprites/MOTO2/0_f16.png")))
	png.convert(Image.FORMAT_RGBA8)
	var same := img16 != null and png != null and img16.get_size() == png.get_size()
	if same:
		for y in png.get_height():
			for x in png.get_width():
				var a := img16.get_pixel(x, y)
				var b := png.get_pixel(x, y)
				if (a.a > 0.5) != (b.a > 0.5) or (b.a > 0.5 and not a.is_equal_approx(b)):
					same = false
	_check("frame picture = the world sheet with the model's band: MOTO2 frame 16 equals the export's slot-0 PNG", same)
	var img15 := SpriteBillboard.frame_image("MOTO2", 15)
	_check("the wind-up frame 15 has its own picture (%s)" % [img15.get_size() if img15 else null], img15 != null and img15.get_data() != img16.get_data())
	var b := SpriteBillboard.create(Model3D.load_model("MOTO2.3D"))
	add_child(b)
	SpriteBillboard.classic = true
	b.frame0 = 15
	b._set_slot(0)
	var t := b.sprite.texture
	b.frame0 = 16
	b._set_slot(0)
	var t2 := b.sprite.texture
	SpriteBillboard.classic = false
	b._set_slot(0)
	_check("classic look: the nearest slot shows the animation frame; the model's own frame / the remake look the slot PNG",
		t != null and t != t2 and t.get_height() == img15.get_height() and b.sprite.texture == t2)
	b.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------------ shot looks

func _shots(host: AgeMain) -> void:
	var g := host.gameplay
	# every AGE weapon type has its own look; every NPC / creature shot type of the data has one
	var player_kinds := []
	for it in (Game.state() as AgeState).items:
		if int(it["class"]) in [1, 2] and int(it.kind) != 8:
			player_kinds.append(int(it.kind))
	var looks := {}
	for k in player_kinds:
		looks[str(AgeGameplay.look_of(k).slice(0, 2))] = k
	var uniq := {}
	for k in player_kinds:
		uniq[k] = true
	_check("every player weapon type %s has its own remake look" % [uniq.keys()], looks.size() == uniq.size() and uniq.size() >= 6
		and uniq.keys().all(func(k): return AgeGameplay.LOOKS.has(k)))
	var npc_types := {}
	for lv in ["M1_00", "M1_01", "M2_00", "M4_00", "M4_01"]:
		var d := AgeData.level(lv)
		for e in d.get("entities", []):
			npc_types[int(e.get("shot_type", 0))] = true
		for sp in d.get("creature_species", []):
			npc_types[int(sp.get("b08_attack_type", 0))] = true
	var fam_ok := true
	for k in npc_types:
		var fam := String(AgeGameplay.look_of(k)[2])
		fam_ok = fam_ok and ShotFX.COL.has(fam) and fam in ["frost", "gas", "plasma", "grenade", "electric", "turret"]
	_check("every Being / creature shot type of the data %s maps to a ShotFX family with a trail" % [npc_types.keys()], fam_ok)
	# the warm-up copy, then every look fired: only warmed materials
	g._warm_up()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("warm-up: the shot pool and the explosion pool built, the warm copies render (%d / %d frames)" % [ShotFX.warm_count, ExplosionFX.warm_count],
		host.get_node_or_null("ShotFX") != null and ShotFX.warm_count > 0 and ShotFX.warmed.size() == ShotFX.LAYER_NAMES.size() + 4)
	var aw := AgeArtWarmup.last
	var mis_in := false
	if aw and is_instance_valid(aw) and aw._vp and is_instance_valid(aw._vp):
		for c in aw._vp.get_children():
			mis_in = mis_in or String(c.name).to_upper().begins_with("MISSIL")
	_check("warm-up: AgeArtWarmup started with the FX copies and the MISSIL art in its MSAA %d viewport (%d copies)" % [aw._vp.msaa_3d if aw and aw._vp else -1, aw.copies if aw else 0],
		aw != null and aw.host == host and mis_in and aw._vp.msaa_3d == get_viewport().msaa_3d)
	host.set_classic_look(false)
	var fx := ShotFX.of(host)
	ShotFX.used.clear()
	var before: Dictionary = fx.stats.duplicate()
	for k in [1, 3, 5, 9, 12, 13]:
		g._last_aim = {"obj": null, "point": host.player.camera.global_position - host.player.camera.global_basis.z * 20.0,
			"normal": Vector3.UP, "surface": "ground"}
		g._on_fired(0, k, null)
	_check("player shots: beams for the lasers / stunner (%d), flying gel / gas / plasma shots tracked (%d)" % [fx.stats.beams - before.beams, fx.stats.tracked - before.tracked],
		fx.stats.beams - before.beams == 3 and fx.stats.tracked - before.tracked == 3)
	var shooter := g.combat._obj(197)
	for k in [0, 1, 3, 5, 7, 9, 12, 13]:
		g._on_shot(shooter, k)
	_check("NPC / creature shots: a muzzle flash and a tracked shot each (%d)" % (fx.stats.tracked - before.tracked - 3), fx.stats.tracked - before.tracked - 3 == 8)
	for k in 30:
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	var covered: bool = ShotFX.used.keys().all(func(k) -> bool: return ShotFX.warmed.has(k))
	_check("the shots drew only warmed materials (used %s), impacts reached (%d)" % [ShotFX.used.keys(), fx.stats.impacts - before.impacts],
		covered and fx.stats.impacts - before.impacts >= 6)
	var shots_left := host.find_children("Shot", "Node3D", false, false).size()
	_check("flying shots are freed when they arrive (%d left)" % shots_left, shots_left == 0)
	# thrown items are drawn between ticks
	var st := g.state
	g.selector.reset()
	g.selector.take(54)
	g.selector.select(54)
	g.throw()
	g.tick()
	var thrown := int(g.combat.projectiles[0].obj) if not g.combat.projectiles.is_empty() else -1
	_check("a thrown item is interpolated between ticks like the Beings", thrown >= 0 and g._interp.has(thrown))
	# classic look: the original's two lines and the hit picture
	host.set_classic_look(true)
	var tex := AgeGameplay.hit_texture(host.palette)
	_check("classic hit picture: 2OM rect 0x39 (32 x 28)", tex != null and tex.get_width() == 32 and tex.get_height() == 28)
	g._last_aim = {"obj": shooter, "point": Vector3.ZERO, "normal": Vector3.ZERO, "surface": "creature"}
	g.combat.last_shot_in_range = true
	g._on_fired(0, 12, shooter)
	var lines := g._lines.get_child_count()
	var hit := g._layer.find_children("ClassicHit", "TextureRect", false, false).size()
	_check("classic look: two lines from the guns (%d) and the hit picture at the target (%d)" % [lines, hit], lines >= 2 and hit == 1)
	host.set_classic_look(false)
	st = null


# ------------------------------------------------------------------ the scripted grenade blast (EXPLOS01 / NBC)

## Level label 16 shows EXPLOS01 (603) at the triggering object and starts NBC: the remake look adds GE's explosion
## (ExplosionFX) there, sized from EXPLOS02; F2 adds nothing; the pooled instance is released when it is over.
func _grenade_blast(host: AgeMain) -> void:
	var g := host.gameplay
	var b := g.blast
	var kit: WorldObj = null
	var nbc: WorldObj = null
	for o in host.world.objects:
		if o and o.model_name.get_basename().to_upper() == "EXPLOS01":
			kit = o
		elif o and o.model_name.get_basename().to_upper().begins_with("NBC"):
			nbc = o
	_check("M1_00 has the explosion kit (EXPLOS01, NBC2) and the blast node, size from EXPLOS02 (%.2f m)" % (b.size if b else 0.0),
		b != null and kit != null and nbc != null and b.size > 2.0 and b.size < 4.0)
	if b == null or kit == null:
		return
	host.set_classic_look(false)
	var pool := ExplosionPool.of(host)
	var warmed := ExplosionFX.warm_count > 0 and pool.fx.size() >= ExplosionPool.SIZE
	for e in pool.fx:
		e.stop()
	# a lobbed grenade in flight (remake look: the original's instant hit drawn as a 0.35 s lob): label 16's blast
	# (at the hit, the original's timing) waits for the landing; the art keeps its own fireball until then
	kit.hidden = true
	nbc.hidden = true
	await _frames(2)
	var cam := host.player.camera
	var lob_to := cam.global_position - cam.global_basis.z * 25.0
	lob_to.y = 0.0
	var lob_at := WorldLoader.to_original(lob_to)
	var played0 := pool.played
	g._lob(cam.global_position - cam.global_basis.y * 0.3, lob_to)
	kit.pos = Vector3(lob_at.x + 8.0, 0.0, lob_at.z)  # the creature's origin, half a metre from the aim point
	nbc.pos = kit.pos
	kit.hidden = false
	nbc.hidden = false
	await _frames(2)
	var waiting := pool.played == played0 and kit.visual != null and kit.visual.get("_core") != null
	var t_lob := Time.get_ticks_msec()
	while pool.played == played0 and Time.get_ticks_msec() - t_lob < 1500:
		await get_tree().process_frame
	var dt := (Time.get_ticks_msec() - t_lob) / 1000.0
	var landed: ExplosionFX = null
	for e in pool.fx:
		if e.active:
			landed = e
	_check("grenade in flight: no blast at the hit (%s), one when it lands (%.2f s later, played %d) at the landing point, size %.2f; the art's fireball retired then (%s)" % [
		waiting, dt, pool.played - played0, landed.size if landed else 0.0, kit.visual.get("_core") == null if kit.visual else null],
		waiting and pool.played - played0 == 1 and dt > 0.15 and dt < 0.8 and landed != null
		and Vector2(landed.global_position.x - lob_to.x, landed.global_position.z - lob_to.z).length() < 0.01
		and is_equal_approx(landed.size, b.size) and kit.visual.get("_core") == null)
	for k in 10:
		await get_tree().process_frame
	_check("the lob's landing and the label's blast made one explosion (played %d)" % (pool.played - played0), pool.played - played0 == 1)
	for e in pool.fx:
		e.stop()
	# no grenade in flight (a scripted blast): label 16 plays at once
	kit.hidden = true
	nbc.hidden = true
	await _frames(2)
	var spot := WorldLoader.to_original(host.player.camera.global_position - host.player.camera.global_basis.z * 15.0)
	kit.pos = Vector3(spot.x, 0.0, spot.z)
	nbc.pos = kit.pos
	kit.hidden = false
	nbc.hidden = false
	var played := pool.played
	var fired := b.fired
	await _frames(2)
	var at := WorldLoader.to_godot([kit.pos.x, kit.pos.y, kit.pos.z])
	var live: Array = pool.fx.filter(func(e: ExplosionFX) -> bool: return e.active)
	var e0: ExplosionFX = live[0] if live.size() == 1 else null
	_check("remake look: EXPLOS01 shown -> one ExplosionFX at its spot, size %.2f (played %d, from the warmed pool %s)" % [b.size, pool.played - played, warmed],
		warmed and pool.played - played == 1 and b.fired - fired == 1 and e0 != null
		and Vector2(e0.global_position.x - at.x, e0.global_position.z - at.z).length() < 0.01 and is_equal_approx(e0.size, b.size))
	# the same event through its other hooks: NBC's frame steps, the kill's / grenade's own burst -> no second one
	b._on_sprite_frame(nbc.model_name, 1)
	g._blast_at(at + Vector3(0.5, 0, 0), 1.5)
	var art_core = kit.visual.get("_core") if kit.visual else null
	var has_art: bool = kit.visual != null and "_core" in kit.visual
	var core_off: bool = has_art and art_core == null and kit.visual.has_meta("blast_retired")
	_check("one blast per event: NBC's frame step and the grenade's burst merge into it (%d playing); the art's own fireball retired (%s)" % [
		pool.fx.filter(func(e: ExplosionFX) -> bool: return e.active).size(), core_off],
		pool.played - played == 1 and pool.fx.filter(func(e: ExplosionFX) -> bool: return e.active).size() == 1 and core_off)
	# F2: the original only (the morph, NBC blank): nothing added, the playing one stopped
	host.set_classic_look(true)
	await _frames(2)
	kit.hidden = true
	await _frames(2)
	kit.hidden = false
	await _frames(2)
	b._on_sprite_frame(nbc.model_name, 2)
	_check("classic look: no explosion added (played %d), none left playing" % (pool.played - played - 1),
		pool.played - played == 1 and pool.fx.all(func(e: ExplosionFX) -> bool: return not e.active and not e.visible))
	host.set_classic_look(false)
	kit.hidden = true
	await _frames(2)
	kit.hidden = false
	await _frames(2)
	var e1: ExplosionFX = null
	for e in pool.fx:
		if e.active:
			e1 = e
	# released afterwards (the pool's instance goes idle and hidden; nothing is left in the tree)
	var nodes := host.find_children("*", "ExplosionFX", true, false).size()
	Engine.time_scale = 8.0
	var waited := 0
	while e1 and e1.active and waited < 400:
		await get_tree().process_frame
		waited += 1
	Engine.time_scale = 1.0
	_check("the blast is released when over (active %s, visible %s, ExplosionFX nodes %d -> %d)" % [
		e1.active if e1 else null, e1.visible if e1 else null, nodes, host.find_children("*", "ExplosionFX", true, false).size()],
		e1 != null and not e1.active and not e1.visible and host.find_children("*", "ExplosionFX", true, false).size() == nodes)
	kit.hidden = true
	nbc.hidden = true


# ------------------------------------------------------------------ aim (2026-10-08)

## "The laser shoots far above the pointer": Camera3D.project_ray_normal ignores the frustum offset of the classic /
## remade cockpits, so the aim ray left the camera far above the aim point. The ray now goes through the
## projection matrix (AgeGameplay.view_ray_dir): in every look the aimed point projects back onto the aim point.
func _aim_ray(host: AgeMain) -> void:
	var sh := host.shell
	var g := host.gameplay
	for m in ["classic", "remade", "modern"]:
		sh.set_mode(m, false)
		await _frames(3)
		var cam: Camera3D = host.player.camera
		var s := sh.aim_point()
		var dir := AgeGameplay.view_ray_dir(cam, s)
		var back := cam.unproject_position(cam.global_position + dir * 20.0)
		var a := g.aim()
		var hit_back := cam.unproject_position(a.point)
		var old := cam.unproject_position(cam.global_position + cam.project_ray_normal(s) * 20.0)
		_check("%s look: the aim ray lands on the aim point %s (ray %s, aimed point %s; Godot's project_ray_normal: %s, %.0f px off; frustum offset %s)" % [m, s, back, hit_back, old, old.distance_to(s), cam.frustum_offset],
			back.distance_to(s) < 1.5 and hit_back.distance_to(s) < 1.5)
		if m == "remade":
			_check("remade look: the camera is off-axis (the case the old ray got wrong)", cam.projection == Camera3D.PROJECTION_FRUSTUM and cam.frustum_offset.length() > 0.0)


# ------------------------------------------------------------------ pointer-mode click in the 3D view (2026-10-08)

## The original (07B9:1D37 with [0x809] set, from 1DEE:17D8..180B): in pointer mode a left click on the 3D view
## acts at the POINTER: an armed weapon fires at it (the beams run from the guns to the pointer), and pointer mode
## stays on; only the right button returns to steering. The remake used to leave pointer mode on that click.
func _pointer_click(host: AgeMain) -> void:
	var sh := host.shell
	var g := host.gameplay
	var st := Game.state() as AgeState
	var weapon := -1
	for i in st.items.size():
		var it: Dictionary = st.items[i]
		if int(it["class"]) in [1, 2] and int(it.kind) in [12, 13] and int(it.get("charge", 0)) <= 5:
			weapon = i
			break
	_check("pointer click: a laser to fire (item %d)" % weapon, weapon >= 0)
	if weapon < 0:
		return
	var shots := []
	var spy := func(_i: int, _k: int, _t) -> void:
		shots.append(g.aim_point())
	g.combat.player_fired.connect(spy)
	for m in ["classic", "remade"]:
		sh.set_mode(m, false)
		host.set_classic_look(m == "classic")
		await _frames(3)
		g.selector.reset()
		g.selector.take(weapon)
		g.selector.select(weapon)
		g.selector.armed = 2
		g.stats.raw_set(AgeStats.DOSE, AgeStats.DOSE_MAX)
		sh.set_pointer(true)
		var v := sh.view_rect()
		var p := v.position + v.size * Vector2(0.27, 0.3)
		_check("%s look: the click point is on the 3D view's region (%d)" % [m, sh.hotspot_at(p)], sh.hotspot_at(p) == AgeShell.VIEW_HOTSPOT)
		shots.clear()
		var lines0 := g._lines.get_child_count()
		await _click(p, true)
		await _click(p, false)
		_check("%s look: a pointer-mode click on the view fires once (%d shots)" % [m, shots.size()], shots.size() == 1)
		_check("%s look: ... at the pointer %s, not the view's aim point %s (aimed at %s)" % [m, p, sh.aim_point(), shots[0] if shots.size() else null],
			shots.size() == 1 and (shots[0] as Vector2).distance_to(p) < 0.5)
		if m == "classic":
			var ends := []
			for k in range(lines0, g._lines.get_child_count()):
				var l := g._lines.get_child(k) as Line2D
				if l and not l.is_queued_for_deletion():
					ends.append(l.points[1])
			_check("classic look: the two lines run from the guns to the pointer %s" % [ends],
				ends.size() >= 2 and ends.all(func(e) -> bool: return (e as Vector2).distance_to(p) < 0.5))
		_check("%s look: pointer mode stays on after the click (it used to drop back to steering)" % m, sh.pointer)
		_check("%s look: the aim is the view's aim point again after the click" % m, g.aim_point() == sh.aim_point())
		# nothing active and nothing under the pointer: nothing happens, pointer mode stays
		g.selector.armed = 0
		shots.clear()
		await _click(p, true)
		await _click(p, false)
		_check("%s look: with nothing armed the click fires nothing, pointer mode stays" % m, shots.is_empty() and sh.pointer)
		# the right button returns to steering, as the original (14D0:064E)
		await _send_action("pointer_mode")
		_check("%s look: the right button leaves pointer mode" % m, not sh.pointer)
	g.combat.player_fired.disconnect(spy)
	g.selector.reset()
	host.set_classic_look(false)


# ------------------------------------------------------------------ a click fires only an armed weapon (2026-10-13)

## User bug 2026-10-13: "in AGE, I have no weapon armed but I still shoot on click". The original fires only with
## [0x813] = 2 (a weapon switched on, F1): steering mode 07B9:0733..081D (the left button, at the view centre),
## pointer mode 07B9:1FBF (at the pointer); nothing arms on a click. Every look, both modes, the selector empty /
## a weapon not armed / a tool on / the weapon armed: shots (player_fired, the weapon's sound, the dose) only armed.
func _click_arming(host: AgeMain) -> void:
	var sh := host.shell
	var g := host.gameplay
	var st := Game.state() as AgeState
	var weapon := -1
	var tool := -1
	for i in st.items.size():
		var it: Dictionary = st.items[i]
		if weapon < 0 and int(it["class"]) in [1, 2] and int(it.kind) in [12, 13] and int(it.get("charge", 0)) <= 5:
			weapon = i
	tool = 54   # oxygen: a tool (it gives oxygen, not dose)
	_check("click arming: a laser (item %d) and a tool (item %d)" % [weapon, tool], weapon >= 0 and not g.selector.is_weapon(tool))
	if weapon < 0 or tool < 0:
		return
	var shots := []
	var snds := []
	var spy := func(i: int, _k: int, _t) -> void: shots.append(i)
	var snd_spy := func(i: int, _s: int) -> void: snds.append(i)
	g.combat.player_fired.connect(spy)
	g.combat.tool_sound.connect(snd_spy)
	for m in ["classic", "remade", "modern"]:
		sh.set_mode(m, false)
		host.set_classic_look(m == "classic")
		await _frames(3)
		for pointer in ([false, true] if m != "modern" else [false]):
			for state in ["empty", "weapon off", "tool on", "weapon armed"]:
				g.selector.reset()
				match state:
					"weapon off", "weapon armed":
						g.selector.take(weapon)
						g.selector.select(weapon)
						if state == "weapon armed":
							g.toggle_selector()
					"tool on":
						g.selector.take(tool)
						g.selector.select(tool)
						g.toggle_selector()
				g.stats.raw_set(AgeStats.DOSE, AgeStats.DOSE_MAX)
				var armed0: int = g.selector.armed
				sh.set_pointer(pointer)
				g.steering_in_tests = not pointer   # steering: the view has the mouse (headless cannot capture it)
				await _frames(1)
				var v: Rect2 = sh.view_rect()
				var p: Vector2 = v.position + v.size * (Vector2(0.4, 0.35) if pointer else Vector2(0.5, 0.5))
				shots.clear()
				snds.clear()
				var lines0: int = g._lines.get_child_count()
				await _click(p, true)
				await _click(p, false)
				var mode_name: String = "pointer" if pointer else "steering"
				var want: bool = state == "weapon armed"
				var no_shot_extras: bool = g.stats.dose() == AgeStats.DOSE_MAX and not snds.has(weapon) and g._lines.get_child_count() <= lines0
				if want:
					_check("%s look, %s mode, weapon armed: the click fires once (%d shots, dose %d)" % [m, mode_name, shots.size(), g.stats.dose()],
						shots.size() == 1 and g.stats.dose() < AgeStats.DOSE_MAX)
				else:
					_check("%s look, %s mode, %s: the click fires nothing (shots %d, dose %d, weapon sound %s, beams %d -> %d), arming unchanged (%d)" % [
						m, mode_name, state, shots.size(), g.stats.dose(), snds.has(weapon), lines0, g._lines.get_child_count(), g.selector.armed],
						shots.is_empty() and no_shot_extras and g.selector.armed == armed0 and not g.fire() and shots.is_empty())
		sh.set_pointer(false)
	# the `fire` action itself (the left button, RT on a pad): the same rule
	g.steering_in_tests = true
	g.selector.reset()
	g.selector.take(weapon)
	g.selector.select(weapon)
	shots.clear()
	await _send_action("fire")
	var off_shots := shots.size()
	g.toggle_selector()
	await _send_action("fire")
	_check("the fire action (left button / RT): nothing with the weapon not armed, one shot armed (%d, %d)" % [off_shots, shots.size()],
		off_shots == 0 and shots.size() == 1)
	g.steering_in_tests = false
	g.combat.player_fired.disconnect(spy)
	g.combat.tool_sound.disconnect(snd_spy)
	g.selector.reset()
	g.stats.reset()
	sh.set_mode("remade", false)
	host.set_classic_look(false)


# ------------------------------------------------------------------ inventory screen (2026-10-08)

func _send_action(a: String) -> void:
	var ev := InputEventAction.new()
	ev.action = a
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(1)
	var up := InputEventAction.new()
	up.action = a
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(2)


func _click(p: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = p
	ev.global_position = p
	get_viewport().push_input(ev, true)   # viewport coordinates (the window may be scaled)
	await _frames(1)


func _inventory(host: AgeMain) -> void:
	var sh := host.shell
	var g := host.gameplay
	var sel := g.selector
	var st := Game.state() as AgeState
	sel.reset()
	var picks := []
	for it in st.items:
		if picks.size() < 3 and int(it["class"]) < 10 and String(it.get("model", "")) != "" and int(it.get("in_inventory", 0)) == 0:
			picks.append(int(it.index))
	for i in picks:
		sel.take(i)
	_check("inventory: three items carried, the first in the selector %s" % [picks], picks.size() == 3 and sel.selector == picks[0])
	var g0 := sel.sync_grid()
	_check("inventory: the carried items outside the slots fill the grid from cell 0 (1A7E:039E..056B) %s" % [g0.slice(0, 4)],
		g0[0] == picks[1] and g0[1] == picks[2] and not g0.has(picks[0]) and g0.count(-1) == 20 - (sel.carried().size() - 1))
	# the key (I = the inventory action), in every look
	for m in ["classic", "remade", "modern"]:
		sh.set_mode(m, false)
		await _frames(2)
		await _send_action("inventory")
		var inv := sh.get_node_or_null("Inventory") as AgeInventory
		_check("%s look: the inventory key opens the screen and stops the world" % m, sh.inventory_open() and get_tree().paused and inv != null)
		if m == "classic" and inv:
			var hud := sh.classic_hud
			hud.redraw()
			var cell5 := 8 * 320 + 160
			_check("classic: the original's frame (colour 7 at 5,3; 4 inside), cell 0 a window with its model, empty cell 5 filled with 4",
				hud.get_pixel(5, 3) == 7 and hud.get_pixel(9, 6) == 4 and hud.mask[8 * 320 + 12] == 0 and hud.pixels[cell5] == 4
				and hud.mask[cell5] == 255 and hud.inventory_views.size() == 20 and hud.inventory_views[0].visible)
		if m == "remade" and inv:
			_check("remade: the carried items' art in their cells (cell 0 %s, empty cell 5 %s)" % [inv._views[0].visible, inv._views[5].visible],
				inv._views[0].visible and inv._views[0].model_name != "" and not inv._views[5].visible)
			var t0: int = g.ticks
			var e0 := inv.env_ticks
			await get_tree().create_timer(0.3).timeout
			_check("while open only the environment tick runs (%d env ticks, gameplay ticks %d -> %d)" % [inv.env_ticks - e0, t0, g.ticks],
				inv.env_ticks - e0 >= 2 and g.ticks == t0)
		await _send_action("inventory")
		_check("%s look: the key again closes it, the world runs again" % m, not sh.inventory_open() and not get_tree().paused)
	# the pad: Y opens, B (ui_cancel) closes
	sh.set_mode("modern", false)
	await _frames(2)
	var y := InputEventJoypadButton.new()
	y.button_index = JOY_BUTTON_Y
	y.pressed = true
	Input.parse_input_event(y)
	await _frames(2)
	var y_up := InputEventJoypadButton.new()
	y_up.button_index = JOY_BUTTON_Y
	y_up.pressed = false
	Input.parse_input_event(y_up)
	await _frames(2)
	var pad_open := sh.inventory_open()
	await _send_action("ui_cancel")
	_check("pad: Y opens the screen (%s), B / Esc closes it" % pad_open, pad_open and not sh.inventory_open())
	# the dashboard's INVENT. button in pointer mode (classic and remade); in classic a click on it closes (1A7E:11DB)
	for m in ["classic", "remade"]:
		sh.set_mode(m, false)
		await _frames(2)
		sh.set_pointer(true)
		sh.press_hotspot(21)
		await _frames(2)
		_check("%s look: the INVENT. button opens the screen" % m, sh.inventory_open())
		var inv := sh.get_node_or_null("Inventory") as AgeInventory
		if m == "classic" and inv:
			var c: Vector2 = sh.hotspots()[21].get_center()
			await _click(c, true)
			await _click(c, false)
			await _frames(1)
			_check("classic: a click on INVENT. closes it and pointer mode comes back", not sh.inventory_open() and sh.pointer)
		elif inv:
			inv.close()
			await _frames(1)
	sh.set_pointer(false)
	# keyboard / pad: pick the selector item (switched on), put it in grid cell 8: the selector empties and is off
	sel.toggle()
	var was_on := sel.armed != 0
	var first: int = sel.selector
	sh.set_mode("remade", false)
	await _frames(2)
	sh.open_inventory()
	await _frames(2)
	var inv2 := sh.get_node_or_null("Inventory") as AgeInventory
	var focus0 := inv2.focus if inv2 else -1
	await _send_action("ui_accept")
	await _send_action("ui_up")
	await _send_action("ui_up")
	await _send_action("ui_accept")
	await _send_action("inventory")
	_check("keyboard: focus starts on the selector (%d), its item put in cell 8 -> selector empty, switched off (was on %s)" % [focus0, was_on],
		focus0 == 20 and sel.selector == -1 and sel.grid[8] == first and sel.armed == 0 and was_on)
	# the mouse: a drag from grid cell 0 to the selector, a click-click from cell 1 to preselected 1
	sh.open_inventory()
	await _frames(2)
	inv2 = sh.get_node_or_null("Inventory") as AgeInventory
	if inv2:
		var a0 := inv2.cell_rect(0).get_center()
		var s0 := inv2.cell_rect(20).get_center()
		await _click(a0, true)
		await _click(s0, false)
		var a1 := inv2.cell_rect(1).get_center()
		var p1 := inv2.cell_rect(21).get_center()
		await _click(a1, true)
		await _click(a1, false)
		await _click(p1, true)
		await _click(p1, false)
		inv2.close()
		await _frames(1)
	_check("mouse: drag cell 0 -> selector (%d), click cell 1 then preselected 1 (%d)" % [sel.selector, sel.pre1],
		sel.selector == picks[1] and sel.pre1 == picks[2] and not sel.grid.has(picks[1]) and not sel.grid.has(picks[2]))
	var d := sel.to_dict()
	var sel2 := AgeSelector.new()
	sel2.state = st
	sel2.from_dict(d)
	_check("the grid order is saved with the selector (%s)" % [d.get("grid", []).slice(0, 10)], sel2.grid == sel.grid and sel2.grid[8] == first)
	sh.set_mode("modern", false)
	await _frames(1)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


# ------------------------------------------------------------------ objective / journal in the shell

func _journal_host(host: AgeMain) -> void:
	var s := host.shell
	var st := host.state
	for v in [18, 20, 21, 22, 23, 24, 25, 45, 100]:
		st.set_var(v, 0)
	st.set_var(20, 1)
	var line := s.objective_line()
	_check("Esc menu objective (factory): '%s'" % line, line.begins_with(AgeText.t("menu_objective").split("%")[0]) and line.contains(AgeText.t("obj_factory")))
	AgeJournal.reset()
	s._on_line("Talk to me!", "npc")
	s._on_line(st.global_message(52) + "3", "")
	_check("the shell's message line feeds the journal (story lines only)", AgeJournal.entries.size() == 1 and AgeJournal.entries[0].lv == "M1_00")
	var d := AgeSave.capture(host)
	AgeJournal.reset()
	AgeSave.prepare(d)
	AgeSave.pending = {}
	_check("the journal is saved with the game (AgeSave 'journal')", d.has("journal") and AgeJournal.entries.size() == 1)
	var m := s.menu
	m.open(false)
	m._open_journal()
	var j := m.get_children().filter(func(c): return c is AgeJournal)
	_check("Esc -> Journal opens AGE's journal over the menu", j.size() == 1 and (j[0] as AgeJournal).from_menu)
	await get_tree().process_frame
	if j.size() == 1:
		var obj := (j[0] as AgeJournal).find_child("Objective", true, false) as Label
		_check("journal panel: the objective and the clue lines", obj != null and obj.text == AgeText.t("obj_factory")
			and (j[0] as AgeJournal).find_children("*", "Label", true, false).any(func(l): return (l as Label).text.contains("Talk to me!")))
		(j[0] as AgeJournal).close()
	m.close()
	var panel := s.open_journal()
	await get_tree().process_frame
	_check("J opens the journal (the game waits)", panel is AgeJournal and get_tree().paused)
	(panel as AgeJournal).close()
	_check("closing it resumes", not get_tree().paused)
