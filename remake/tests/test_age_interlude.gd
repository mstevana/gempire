extends Node
## AGE step 7: the M2_09 fortress interlude (EMPIRE.EXE 0357:000D; README "AGE step 7"), played by level travel
## when gvar100 is set (M5_00's drop at the fortress), then the target level.
##   * data: the 1BIT01 backdrop (shell sheet 2BIT01) and palette 2BIT01.CLT; the definition's systems.interlude;
##   * the timeline (AgeInterludePlay, headless): object 0 and the camera (id 1) hidden, the camera at keyframe 0;
##     FLYMEC01 hidden until its script shows it; op 0x17 d = 1 -> the slide (180 steps, the top strip -80 -> 0,
##     the panel 300 -> 120), object 8 hidden, the 90-row view with pitch 0xA9 (the same axis row as the band's);
##     sequence 4's end -> the 50-frame tilt (pitch (49 - i) x 143 / 50 + 26, the backdrop rows + i); the length
##     at the remake pace vs DOSBox's ~8.5 s (20000 cycles);
##   * travel: AgeTravel.enter with gvar100 plays it (history M2_09, then the level) and consumes gvar100; the
##     ship's fortress route (M5_00 T7) does; without gvar100 nothing; AgeInterlude.wanted;
##   * the scene (AgeInterlude): classic layout (band rows 25..174, backdrop, strips, dashboard with only the
##     compass and meters, the 90-row view at row 31, the backdrop rows of the tilt, the frustum's axis row),
##     the remake look (full window, AgeEnvArt's environment and ground, a red sky from the backdrop, cinema bars
##     opening with the slide), F2, skipping (Esc / a key: `finished` with the target).
## Run: godot --headless --path . res://tests/test_age_interlude.tscn -- --game=age

var failures := 0
var checks := 0
const MIN_CHECKS := 50


func _ready() -> void:
	await get_tree().process_frame
	if Game.id != "age":
		_check("run with -- --game=age (current game: %s)" % Game.id, false)
		_finish()
		return
	_data()
	await _timeline()
	await _travel()
	await _scene()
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


func _data() -> void:
	var src := AgeShellData.sheet(AgeInterludePlay.BACKDROP)
	_check("1BIT01 backdrop: 320 x 200 colour indices (shell sheet 2BIT01)", src.size() == 64000)
	_check("palette 2BIT01.CLT: 256 entries in the shell data and the palettes", AgeShellData.palette6("2BIT01").size() == 256
		and AgePalette.clt("2BIT01.CLT")[1] == Color8(255, 0, 0))
	var gd: GameDefinition = Game.get_def("age")
	_check("definition: systems.interlude = the interlude scene", String(gd.systems.get("interlude", "")).ends_with("age_interlude.tscn")
		and ResourceLoader.exists(String(gd.systems.get("interlude", ""))))
	var r := AgeInterlude.backdrop_ramps(src, AgeShellData.palette6("2BIT01"))
	var red := true
	for i in range(2, 15):
		var c: Color = r[0][i]
		red = red and c.r > c.g * 2.0 and c.r > c.b * 2.0 and c.r > 0.15
	var g: Color = r[1][4]
	_check("remake sky ramp from the backdrop: red clouds (%s), ground grey-blue (%s)" % [r[0][8], g], red and absf(g.r - g.g) < 0.15)


# ------------------------------------------------------------------ the timeline (headless)

func _timeline() -> void:
	var p := AgeInterludePlay.new()
	add_child(p)
	p.setup()
	var w := p.world
	_check("camera = the first id-1 object (index 1, VEHIC01), hidden; object 0 hidden", p.camera == w.objects[1]
		and p.camera.hidden and w.objects[0].hidden)
	_check("camera snapped to keyframe 0 by its script (sequence 1) in the three setup ticks: %s" % p.camera.pos,
		p.camera.pos.distance_to(Vector3(4450, -88, -4355)) < 0.5)
	_check("start: band view (row 25, 150 rows, backdrop 0..149), pitch 0x3D", p.view() == AgeInterludePlay.BAND_VIEW
		and p.pitch == 0x3D and p.stage == AgeInterludePlay.Stage.BAND)
	var fly: WorldObj = w.objects[8]
	var ship: WorldObj = w.objects[7]
	var fly_hidden_early := false
	var fly_shown_at := -1
	var slide_at := -1
	var stages := []
	p.stage_changed.connect(func(s): stages.append([s, p.passes]))
	var done := [false]
	p.finished.connect(func(): done[0] = true)
	var ship_at_fortress := false
	var steps := 0
	var pan_frames := []
	var cockpit_view_ok := true
	while p.stage != AgeInterludePlay.Stage.DONE and steps < 5000:
		var was: int = p.stage
		p.pass_step()
		steps += 1
		if p.passes == 100:
			fly_hidden_early = fly.hidden
		if fly_shown_at < 0 and not fly.hidden:
			fly_shown_at = p.passes
		if slide_at < 0 and p.stage == AgeInterludePlay.Stage.SLIDE:
			slide_at = p.passes
			ship_at_fortress = ship.pos.distance_to(Vector3(4225, -120, -3413)) < 2.0
		if was == AgeInterludePlay.Stage.PAN:
			pan_frames.append([p.frame.pitch, p.frame.back_row])
		if was == AgeInterludePlay.Stage.COCKPIT:
			cockpit_view_ok = cockpit_view_ok and p.frame.view == AgeInterludePlay.COCKPIT_VIEW and p.frame.pitch == 0xA9
	print("    stages %s; FLYMEC shown at pass %d; slide at pass %d; %d passes, %d slide steps, %.2f s" % [stages, fly_shown_at,
		slide_at, p.passes, p.slide_steps, p.length_s()])
	_check("FLYMEC01 (index 8) hidden by its own script, shown at pass %d (wait 185)" % fly_shown_at,
		fly_hidden_early and fly_shown_at > 150 and fly_shown_at < 220)
	_check("op 0x17 d = 1 (FLYMEC01 at the camera) -> the slide at pass %d; the ship hovers over the fortress then" % slide_at,
		slide_at > 250 and slide_at < 400 and ship_at_fortress)
	_check("slide: 180 steps, the top strip ends at 0 and the panel at 120", p.slide_steps == 180 and p.slide_top == 0
		and p.slide_panel == AgeInterludePlay.SLIDE_PANEL_TO)
	_check("after the slide: object 8 (the FLYMEC the player sits in) hidden", fly.hidden)
	_check("cockpit passes: the 90-row view at row 31 (backdrop 6..95), pitch 0xA9", cockpit_view_ok)
	_check("both views put the axis on the same backdrop row (25 + 110 = 31 + 104)",
		25 + AgeRoomHost.centre_row(0x3D, 150) == 31 + AgeRoomHost.centre_row(0xA9, 90))
	var seq: Array = stages.map(func(e): return e[0])
	_check("stages: band -> slide -> cockpit -> pan -> done %s" % [seq], seq == [AgeInterludePlay.Stage.SLIDE,
		AgeInterludePlay.Stage.COCKPIT, AgeInterludePlay.Stage.PAN, AgeInterludePlay.Stage.DONE] and done[0])
	var pan_ok: bool = pan_frames.size() == 50 and pan_frames[0] == [0xA9, 0]
	for i in range(1, pan_frames.size()):
		pan_ok = pan_ok and pan_frames[i] == [(49 - (i - 1)) * 143 / 50 + 26, i - 1]
	_check("the tilt: 50 frames, pitch 169 then (49 - i) x 143 / 50 + 26, the backdrop offset i (last %s)" % [pan_frames.back()], pan_ok)
	_check("sequence 4 (the ship flying off) ended it: the ship far from the fortress (%s)" % ship.pos,
		ship.pos.distance_to(Vector3(4817, -140, -4181)) < 2.0)
	_check("length at the remake pace %.1f s (DOSBox 20000 cycles: ~8.3 s from the first frame to Loading)" % p.length_s(), p.length_s() > 7.5 and p.length_s() < 9.5)
	_check("the slide at 35 Hz (two retrace waits per step, 276C:0213 x 2): %.2f s" % (p.slide_steps / AgeInterludePlay.SLIDE_HZ),
		AgeInterludePlay.SLIDE_HZ == 35.0 and absf(p.slide_steps / AgeInterludePlay.SLIDE_HZ - 5.14) < 0.05)
	# real-time advance: a pass every PASS_MS
	var q := AgeInterludePlay.new()
	add_child(q)
	q.setup()
	q.advance(0.352)
	_check("advance(0.35 s) = 50 passes at 7 ms (%d)" % q.passes, q.passes == 50)
	p.queue_free()
	q.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------------ travel

func _travel() -> void:
	var tr := AgeTravel.new(AgeState.new())
	add_child(tr)
	tr.state.new_game()
	var played := []
	tr.interlude_played.connect(func(lv, n): played.append([lv, n]))
	tr.state.set_var(100, 1)
	_check("AgeInterlude.wanted: gvar100 set and the scene exists", AgeInterlude.wanted(tr.state))
	await tr.enter("M2_00")
	_check("AgeTravel.enter with gvar100: M2_09 played (%s), then M2_00; gvar100 consumed" % [played],
		tr.history.slice(-2) == ["M2_09", "M2_00"] and played.size() == 1 and played[0][0] == "M2_00"
		and int(played[0][1]) > 400 and tr.state.get_var(100) == 0 and tr.runtime.level == "M2_00")
	_check("AgeInterlude.wanted: false once consumed", not AgeInterlude.wanted(tr.state))
	await tr.enter("M1_00")
	_check("without gvar100 no interlude", tr.history.back() == "M1_00" and tr.history.count("M2_09") == 1 and played.size() == 1)
	tr.queue_free()
	# the ship's fortress route: M5_00 T7 sets gvar100 and EXTERN 5 -> M2_00
	var t2 := AgeTravel.new(AgeState.new())
	add_child(t2)
	t2.state.new_game()
	for v in {14: 1, 20: 4, 21: 3, 22: 4, 23: 3, 25: 2}:
		t2.state.set_var(v, {14: 1, 20: 4, 21: 3, 22: 4, 23: 3, 25: 2}[v])
	await t2.enter("M5_00")
	var n := 0
	while t2.runtime.level == "M5_00" and n < 3000:
		await t2.run(1)
		n += 1
	_check("ship to the fortress (M5_00 T7, %d ticks): history %s" % [n, t2.history.slice(-3)],
		t2.history.slice(-3) == ["M5_00", "M2_09", "M2_00"] and t2.state.get_var(100) == 0)
	t2.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------------ the scene

func _scene() -> void:
	var st: AgeState = Game.state()
	st.new_game()
	AgeScriptStats.of(st).reset()
	st.set_var(100, 1)
	AgeInterlude.pending_target = "M2_00"
	var s: AgeInterlude = load("res://games/age/scenes/age_interlude.tscn").instantiate()
	s.auto_enter = false
	add_child(s)
	await get_tree().process_frame
	s.play.running = false
	_check("scene: target M2_00, gvar100 consumed at its start", s.target == "M2_00" and st.get_var(100) == 0)
	_check("scene: the remake look by default (cockpit setting 'modern' in a test folder)", not s.classic)
	DisplayServer.window_set_size(Vector2i(1280, 800))
	s.set_classic_look(true)
	await get_tree().process_frame
	var px: float = s.back.px
	print("    classic: px %.2f frame %s band %s" % [px, s.back.frame_rect, Rect2(s.band.position, s.band.size)])
	_check("classic: the band = screen rows 25..174 (150 rows of %.1f px)" % px, px > 0.0
		and absf(s.band.size.y - 150.0 * px) < 0.6 and absf(s.band.position.y - (s.back.frame_rect.position.y + 25.0 * px)) < 0.6)
	_check("classic: backdrop shown from row 0, transparent 3D background, no ground plane, no sky env",
		s.backdrop_clip.visible and absf(s.backdrop.position.y) < 0.01 and s.viewport.transparent_bg
		and not s.world.get_node("Ground").visible and s.env_host._world_env.environment == s.env_host.environment)
	_check("classic: frustum axis on band row 110 (pitch 0x3D, focal 200)",
		absf(s.camera.frustum_offset.y - s.camera.near * (110.0 - 75.0) / 200.0) < 1e-6
		and absf(s.camera.size - s.camera.near * 150.0 / 200.0) < 1e-6)
	_check("classic: the camera at the camera object (keyframe 0)",
		s.camera.position.distance_to(Vector3(4450, 88, 4355) * Model3D.unit_scale) < 0.01)
	_check("classic: no strips, no dashboard before the slide", not s.strips_clip.visible and not s.hud.visible)
	while s.play.stage == AgeInterludePlay.Stage.BAND:
		s.play.pass_step()
	for i in 90:
		s.play.pass_step()
	await get_tree().process_frame
	_check("slide: black from row 159 down to the panel (DOSBox)", s.slide_black.visible and absf(s.slide_black.position.y - 159.0 * px) < 0.6
		and absf(s.slide_black.size.y - (200.0 - 159.0) * px) < 0.6)
	var fly8: WorldObj = s.world.objects[8]
	_check("slide, classic: the FLYMEC the camera sits in is left to the face flags (node shown; step 8: its outer "
		+ "faces are flag 1, drawn from outside only; DOSBox shows none of it)", fly8.root.visible)
	s.set_classic_look(false)
	await get_tree().process_frame
	_check("slide, remake look: the FLYMEC node hidden (its art is drawn on both sides)", not fly8.root.visible)
	s.set_classic_look(true)
	await get_tree().process_frame
	_check("slide, back to classic: the FLYMEC node shown again", fly8.root.visible)
	_check("slide (90 steps): the strips over the band, the top strip at y = %d, the panel at y = %d" % [s.play.slide_top, s.play.slide_panel],
		s.strips_clip.visible and not s.hud.visible and s.play.slide_top == 0 and s.play.slide_panel == 210
		and absf(s.strip_panel.position.y - 210.0 * px) < 0.6 and absf(s.band.size.y - 150.0 * px) < 0.6)
	while s.play.stage == AgeInterludePlay.Stage.SLIDE:
		s.play.pass_step()
	s.play.pass_step()
	await get_tree().process_frame
	_check("cockpit: the 90-row view at row 31, the backdrop from row 6, the dashboard shown, no strips",
		absf(s.band.size.y - 90.0 * px) < 0.6 and absf(s.band.position.y - (s.back.frame_rect.position.y + 31.0 * px)) < 0.6
		and absf(s.backdrop.position.y + 6.0 * px) < 0.6 and s.hud.visible and not s.strips_clip.visible)
	_check("cockpit: frustum axis on view row 104 (pitch 0xA9)",
		absf(s.camera.frustum_offset.y - s.camera.near * (104.0 - 45.0) / 200.0) < 1e-6)
	s.hud.redraw()
	var base := AgeShellData.sheet("2OMPTEUR")
	var radar_kept := true
	for y in range(140, 186, 5):
		for x in range(18, 68, 5):
			radar_kept = radar_kept and s.hud.get_pixel(x, y) == base[(y - 120 + 32) * 320 + x]
	var compass := 0
	for y in range(4, 12):
		for x in range(5, 60):
			if s.hud.get_pixel(x, y) == AgeClassicHud.C_FONT:
				compass += 1
	_check("dashboard (0A2D:077E only): the compass printed (%d font pixels), the radar box left as the picture" % compass,
		compass > 20 and radar_kept and s.hud.hud_state.heading == 0.0 and AgeHudState.compass_text_original(0) == "W  000  E")
	_check("dashboard: the meters drawn (survival bar green at row 13)", s.hud.get_pixel(97, 13) == AgeClassicHud.C_GREEN)
	while s.play.stage != AgeInterludePlay.Stage.PAN:
		s.play.pass_step()
	for i in 30:
		s.play.pass_step()
	await get_tree().process_frame
	var br: int = s.play.frame.back_row
	_check("tilt: backdrop rows from 6 + %d, axis row of pitch %d" % [br, s.play.frame.pitch],
		br == 28 and absf(s.backdrop.position.y + (6.0 + br) * px) < 0.6
		and absf(s.camera.frustum_offset.y - s.camera.near * (AgeRoomHost.centre_row(s.play.frame.pitch, 90) - 45.0) / 200.0) < 1e-6)
	# the remake look
	s.set_classic_look(false)
	await get_tree().process_frame
	var win := s.get_viewport_rect().size
	_check("remake: full-window view, no backdrop / strips / dashboard, the ground and AgeEnvArt's environment",
		s.band.size == win and not s.backdrop_clip.visible and not s.hud.visible and s.world.get_node("Ground").visible
		and s.env_art != null and s.env_host._world_env.environment == s.env_art.environment and not s.viewport.transparent_bg)
	var sky: PackedColorArray = s.sky_palette.sky_ramp()
	_check("remake: the sky ramp the art reads is the backdrop's red (%s)" % sky[8], sky[8].r > 2.0 * sky[8].g)
	_check("remake: the virtual 150-row view, the axis on the tilt's row (6 + %.0f)" % AgeRoomHost.centre_row(s.play.frame.pitch, 90),
		absf(s.camera.size - s.camera.near * 150.0 / 200.0) < 1e-6
		and absf(s.camera.frustum_offset.y - s.camera.near * (6.0 + AgeRoomHost.centre_row(s.play.frame.pitch, 90) - 75.0) / 200.0) < 1e-6)
	_check("remake: the cinema bars open after the slide", not s.bars[0].visible and not s.bars[1].visible)
	# F2
	var before := s.classic
	s.cycle_mode()
	var cfg := ConfigFile.new()
	cfg.load(Game.settings_path())
	_check("F2: cycles the cockpit setting (now %s, saved) and the look" % cfg.get_value("display", "cockpit", "?"),
		String(cfg.get_value("display", "cockpit", "")) in AgeShell.MODES and s.classic == (String(cfg.get_value("display", "cockpit", "")) == "classic")
		and (s.classic != before or String(cfg.get_value("display", "cockpit", "")) == "remade"))
	# skipping
	var got := []
	s.finished.connect(func(t): got.append(t))
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.physical_keycode = KEY_ESCAPE
	ev.pressed = true
	s._unhandled_input(ev)
	_check("Esc skips: finished(M2_00) once", got == ["M2_00"])
	s._unhandled_input(ev)
	_check("a second key after the end does nothing", got == ["M2_00"])
	s.queue_free()
	await get_tree().process_frame
	# bands of the band stage in the remake look
	var s2: AgeInterlude = load("res://games/age/scenes/age_interlude.tscn").instantiate()
	s2.auto_enter = false
	add_child(s2)
	await get_tree().process_frame
	s2.play.running = false
	s2.set_classic_look(false)
	await get_tree().process_frame
	var w2 := s2.get_viewport_rect().size
	var want := maxf((w2.y - w2.x * 150.0 / 320.0) / 2.0, 0.0)
	_check("remake: cinema bars at the band's 320:150 shape before the slide (%.1f px each)" % want,
		want < 0.5 or (s2.bars[0].visible and absf(s2.bars[0].size.y - want) < 0.6))
	_check("remake: the band stage's axis on virtual row 110", absf(s2.camera.frustum_offset.y - s2.camera.near * (110.0 - 75.0) / 200.0) < 1e-6)
	s2.queue_free()
	await get_tree().process_frame

