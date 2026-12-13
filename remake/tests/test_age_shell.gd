extends Node
## AGE presentation shell (games/age/scripts/shell/): the shell data, the HUD in its three modes (modern,
## classic = the original 2OMPTEUR dashboard on the indexed screen, remade = the 3D set), F2 (cycle, saved per
## game, the host's classic look), readouts (bars, compass, message strip, radar), pointer-mode labels and
## buttons, the message line, sounds (every WAV loads, the SOUND numbering and priorities), the save payload
## (round trip incl. the per-level cache, the player pose, stats and selector), the Esc menu made game-aware,
## the documentation computer (pages in the five languages, every section in both looks), the intro (IMD
## videos decode, the ANI scenes, the cockpit menu).
## Run: godot --headless --path . res://tests/test_age_shell.tscn -- --game=age

var failures := 0
var checks := 0
const MIN_CHECKS := 116


func _ready() -> void:
	await get_tree().process_frame
	_check("game picked: age (%s)" % Game.id, Game.id == "age")
	_data()
	_font()
	_sounds()
	var host := await _host()
	if host:
		await _modes(host)
		await _classic(host)
		await _remade(host)
		await _pointer(host)
		_message(host)
		await _save(host)
		_menu(host)
		_low_health(host)
		await _docs(host)
	await _intro()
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


# ------------------------------------------------------------------ data

func _data() -> void:
	var d := AgeShellData.data()
	_check("shell.json loads (format %s)" % d.get("format", "?"), d.get("format", "") == "age-shell-1")
	for n in ["2OMPTEUR", "2OM", "2OMODO", "2CRANDOC", "2ORMEC", "2ORMEC2", "2SYSTEME", "2CARTES", "2OGTOM",
			"2FOND1", "2FOND2", "2PLANET", "2SCROLL", "2TITRE", "2TITRE1", "2VAISSO"]:
		_check("sheet %s: 320x200 indices" % n, AgeShellData.sheet(n).size() == 64000)
	var hud := AgeShellData.section("hud")
	_check("HUD layout: 34 HELP.RXY rects, 1OMPTEUR strips [0..30] / [32..111]", hud.get("help_rects_lrtb", []).size() == 34
		and str(hud.strip_rects_lrtb.map(func(r): return r.map(func(v): return int(v)))) == str([[0, 319, 0, 30], [0, 319, 32, 111]]))
	_check("palettes: 2OMPTEUR and the five video CLTs (256 6-bit entries)", AgeShellData.palette6("2OMPTEUR").size() == 256
		and ["DIO", "DISK", "CLA", "PUCE", "TOM"].all(func(v): return AgeShellData.palette6(v).size() == 256))
	var sc: Dictionary = AgeShellData.section("docs").get("scenes", {})
	_check("docs scenes FORMEC / ARMES / 2SYSTEME / 2CARTES with ANI fps", sc.size() == 4
		and sc.values().all(func(s): return not s.ani.is_empty() and int(s.ani[0].fps) > 0))
	_check("intro anims JSCROLL / JVAISSO / 2TITRE", AgeShellData.section("intro").get("anims", {}).size() == 3)


func _font() -> void:
	_check("font EMPIRE8.LET 6x8, 0x20..0xE1", AgeShellData.font().size() > 4 and AgeShellData.font()[0] == 6 and AgeShellData.font()[1] == 8)
	_check("font codes: ASCII, CP437 letters (é 0x82, ß 0xE1), « 0xAE, ° = '#', marks {robot}",
		Array(AgeShellData.codes("Aé")) == [0x41, 0x82] and AgeShellData.codes("ß")[0] == 0xE1
		and AgeShellData.codes("«")[0] == 0xAE and AgeShellData.codes("°")[0] == 0x23
		and Array(AgeShellData.codes("{robot}")) == [0xC8] and Array(AgeShellData.codes("{robot} A{robot}")) == [0xC8, 0x20, 0x41, 0xC7]
		and Array(AgeShellData.codes("╚ A!Ã")) == [0xC8, 0x20, 0x41, 0x21, 0xC7])
	# DOSBox 2026-10-04: one face per mark byte (0xC8 opens a row, 0xC7 elsewhere), and the level texts' "Ã" is 0xC7
	_check("glyph 'A' has pixels", range(8).any(func(y): return AgeShellData.glyph_row(0x41, y) != 0))
	_check("compass text: '%s'" % AgeHudState.compass_text(100), AgeHudState.compass_text(100) == " E 100 SE"
		and AgeHudState.compass_text(0) == " N 000 NE")
	# the original's table (0A2D:080A..09B1, DS:023E): DOSBox shows "E 180 W" and "S 216 SW"
	var ct := [0, 30, 45, 60, 90, 120, 135, 150, 180, 216, 225, 250, 270, 300, 315, 330].map(
		func(h): return AgeHudState.compass_text_original(h))
	_check("original compass text table (%s)" % [ct], ct == ["W  000  E", "N  030 NE", "N  045  E", "NE 060  E",
		"N  090  S", "E  120 SE", "E  135  S", "ES 150  S", "E  180  W", "S  216 SW", "S  225  W", "SW 250  W",
		"S  270  N", "W  300 NW", "W  315  N", "NW 330  N"])


# ------------------------------------------------------------------ sounds

func _sounds() -> void:
	var names := ["CHOC", "CHOC1", "CHOCMOU", "CLIK1", "ETOU", "EXPLO", "LASER5", "LERT", "REAC2"]
	_check("the nine in-game WAVs load", names.all(func(n): return ResourceLoader.exists(AgeSound.path_of(n)) and load(AgeSound.path_of(n)) is AudioStreamWAV))
	var intro := ["AGE1", "AGE2", "AGE3", "CLIK", "COME", "DEBUT", "EXPLO", "FUSEE"]
	_check("the eight intro WAVs load", intro.all(func(n): return load("res://games/age/data/sounds/intro/%s.wav" % n) is AudioStreamWAV))
	_check("intro songs AGE / EMPIRE2 load", load("res://games/age/data/music/AGE.wav") is AudioStreamWAV
		and load("res://games/age/data/music/EMPIRE2.wav") is AudioStreamWAV)
	_check("table entry parse: 4CHOC1.SND -> CHOC1 priority 4", AgeSound.parse("4CHOC1.SND") == ["CHOC1", 4])


# ------------------------------------------------------------------ host + HUD

func _host() -> AgeMain:
	var st := Game.state() as AgeState
	st.new_game()
	var host := AgeMain.new()
	host.manual = true
	add_child(host)
	host.build("M1_00")
	await get_tree().process_frame
	await get_tree().process_frame
	var shell: AgeShell = host.shell
	_check("AgeMain.build attaches the shell (AgeShell, 3D)", shell != null and not shell.is_2d)
	if shell == null:
		return null
	shell.test_mode = true
	_check("three HUDs present (modern, classic, remade) and the Esc menu", shell.modern_hud != null and shell.classic_hud != null
		and shell.remade_hud != null and shell.menu is PauseMenu)
	_check("the host's placeholder title / message hidden", not (host.get_node("Hud").get_child(0) as CanvasItem).visible)
	var snd := shell.sound
	snd.log.clear()
	var ok := snd.play(100)
	_check("SOUND 100 = ALL list CLIK1 (played)", ok and snd.log.size() == 1)
	var lvl := snd.entry(2)
	_check("SOUND 2 = the level's table (%s)" % lvl, lvl.ends_with("LASER5.SND"))
	snd.stop()
	snd.play_named("LERT", 7)
	_check("a lower-priority sample does not interrupt (CLIK1 6 under LERT 7)", not snd.play(100) and snd.is_playing())
	_check("a music-driver effect (> 0x7F) is silent", not snd.play(0x90))
	snd.stop()
	return host


func _press_f2() -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F2
	ev.keycode = KEY_F2
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame


func _setting() -> String:
	var cfg := ConfigFile.new()
	cfg.load(Game.settings_path())
	return str(cfg.get_value("display", "cockpit", "modern"))


func _modes(host: AgeMain) -> void:
	var s: AgeShell = host.shell
	s.set_mode("modern")
	await get_tree().process_frame
	_check("modern: floating HUD only, perspective camera", s.modern_hud.visible and not s.classic_hud.visible
		and not s.remade_hud.visible and host.player.camera.projection == Camera3D.PROJECTION_PERSPECTIVE)
	await _press_f2()
	_check("F2 -> classic (saved '%s'), the host's classic look on" % _setting(), s.mode == "classic" and _setting() == "classic"
		and s.classic_hud.visible and host.classic_look)
	_check("classic: off-axis frustum on the 3D window", host.player.camera.projection == Camera3D.PROJECTION_FRUSTUM)
	# DOSBox 2026-10-04: standing in M1_00 the horizon is on screen row 64 = view row 33 (45 + (-32 * 45 >> 7))
	var v := s.view_rect()
	var row := (s.aim_point().y - v.position.y) / v.size.y * 89.0
	await get_tree().process_frame
	var cam := host.player.camera
	var ax := cam.unproject_position(cam.global_position - cam.global_transform.basis.z * 100.0)
	var arow := (ax.y - v.position.y) / v.size.y * 89.0
	_check("classic: projection centre on view row 33 (pitch -32; aim %.1f, axis %.1f)" % [row, arow],
		s.classic_centre_row() == 33 and absf(row - 33.5) < 0.6 and absf(arow - 33.5) < 1.0)
	_check("classic: the road polygons drawn flat (AgeGroundPolys, %d tris)" % (host.ground_polys.mesh.get_faces().size() / 3 if host.ground_polys else 0),
		host.ground_polys != null and host.ground_polys.visible)
	await _press_f2()
	_check("F2 -> remade (saved), remake look (no flat road polygons)", s.mode == "remade" and _setting() == "remade" and s.remade_hud.visible
		and not host.classic_look and not host.ground_polys.visible)
	await _press_f2()
	_check("F2 -> modern again", s.mode == "modern" and _setting() == "modern")


func _classic(host: AgeMain) -> void:
	var s: AgeShell = host.shell
	s.set_mode("classic")
	await get_tree().process_frame
	var c := s.classic_hud
	var st := AgeScriptStats.of(host.state)
	st.set_stat(3, 215)
	st.set_stat(2, 39)
	st.set_stat(5, 39)
	st.set_stat(6, 10)
	s.hud.read(host)
	c.redraw(true)
	var sheet := AgeShellData.sheet("2OMPTEUR")
	_check("classic: top strip = 2OMPTEUR rows 0..30 (pixel 66,2 / 316,2)", c.get_pixel(66, 2) == sheet[2 * 320 + 66] and c.get_pixel(316, 2) == sheet[2 * 320 + 316])
	_check("classic: panel = 2OMPTEUR rows 32..111 at row 120 (pixel 100,150)", c.get_pixel(100, 150) == sheet[(150 - 88) * 320 + 100])
	_check("classic: the 3D view rows 31..119 are see-through", c.mask[70 * 320 + 160] == 0 and c.mask[31 * 320] == 0
		and c.mask[119 * 320 + 319] == 0 and c.mask[120 * 320] == 255 and c.mask[30 * 320] == 255)
	var surv := 0
	for x in range(96, 312):
		if c.get_pixel(x, 13) == AgeClassicHud.C_GREEN:
			surv += 1
	_check("classic: survival 215 fills the bar (%d px green)" % surv, surv == 216)
	st.set_stat(3, 100)
	s.hud.read(host)
	c.redraw(true)
	surv = 0
	for x in range(96, 312):
		if c.get_pixel(x, 13) == AgeClassicHud.C_GREEN:
			surv += 1
	_check("classic: survival 100 -> %d px" % surv, surv == 100)
	var oxy := range(168, 208).filter(func(x): return c.get_pixel(x, 4) == AgeClassicHud.C_BLUE).size()
	_check("classic: oxygen 39 -> 40 px of colour 3 (%d)" % oxy, oxy == 40)
	var blue := range(171, 191).filter(func(y): return c.get_pixel(200, y) == AgeClassicHud.C_BLUE).size()
	var red := range(172, 191).filter(func(y): return c.get_pixel(210, y) == AgeClassicHud.C_RED).size()
	_check("classic: stasis screen 10 -> %d blue rows, weapon power 9 -> %d red rows" % [blue, red], blue == 11 and red == 9)
	var base := c.pixels.duplicate()
	s.set_message("TEST LINE")
	s.hud.message = s.message
	c.redraw(true)
	var drawn := 0
	for y in range(21, 30):
		for x in range(16, 304):
			if c.get_pixel(x, y) == AgeClassicHud.C_FONT:
				drawn += 1
	_check("classic: the message strip shows the line (%d text pixels)" % drawn, drawn > 30)
	var comp := 0
	for y in range(4, 12):
		for x in range(5, 65):
			if c.get_pixel(x, y) == AgeClassicHud.C_FONT:
				comp += 1
	_check("classic: compass text at (5, 4) in the font's colour 1, as the original (%d px)" % comp, comp > 40)
	s.hud.radar = [{"x": 0.0, "z": 640.0, "colour": 3}, {"x": 640.0, "z": 0.0, "colour": 2}]
	c.redraw(true)
	_check("classic: radar dots heading-up, 64 units a pixel (ahead above the centre, right of it)", c.get_pixel(16 + 27, 137 + 25 - 10) == 3
		and c.get_pixel(16 + 27 + 10, 137 + 25) == 2 and c.get_pixel(16 + 27, 137 + 25) == AgeClassicHud.C_RED)
	st.set_stat(2, 2)
	s.hud.read(host)
	c.redraw(false)
	var lamp := range(149, 167).any(func(x): return range(1, 9).any(func(y): return c.get_pixel(x, y) < 0x70))
	_check("classic: the oxygen counter blinks off below 5", not lamp)
	c.redraw(true, true)
	var lamp_on := range(149, 167).any(func(x): return range(1, 9).any(func(y): return c.get_pixel(x, y) < 0x70))
	_check("classic: the stat alarm blinks on its own phase, every 70 ms tick (0A2D:0515: %.2f s)" % AgeClassicHud.STAT_BLINK_S,
		lamp_on and AgeClassicHud.STAT_BLINK_S == 0.07)
	st.set_stat(2, 39)
	_check("classic: the dashboard uses the level's live palette (day / night ramp 0x70..0x7F)", c.view.material.get_shader_parameter("palette") == host.palette.texture)
	var hs := c.hotspots()
	_check("classic: 34 hotspots, the view region 13 matches the window", hs.size() == 34 and hs[13].has_point(c.view_rect().get_center()))


func _remade(host: AgeMain) -> void:
	var s: AgeShell = host.shell
	s.set_mode("remade")
	for i in 3:
		await get_tree().process_frame
	var r := s.remade_hud
	_check("remade: the 3D set is built (AgeRemadeScene with a camera and a mesh)", r._scene != null and r._scene.get_node_or_null("Set") is MeshInstance3D)
	var mi: MeshInstance3D = r._scene.get_node("Set")
	var mats_ok := true
	for i in mi.mesh.get_surface_count():
		if mi.mesh.surface_get_material(i) == null:
			mats_ok = false
	_check("remade: %d surfaces, each with its material" % mi.mesh.get_surface_count(), mi.mesh.get_surface_count() >= 8 and mats_ok)
	var vr := r.view_rect()
	var vp := get_viewport().get_visible_rect()
	_check("remade: windscreen inside the window, centre above the middle", vp.encloses(vr) and vr.get_center().y < vp.get_center().y)
	var hs := r.hotspots()
	_check("remade: 34 housings in HELP.RXY order", hs.size() == 34 and hs[14].has_area() and hs[17].has_area() and hs[24].has_area())
	_check("remade: off-axis frustum centred on the windscreen", host.player.camera.projection == Camera3D.PROJECTION_FRUSTUM)
	var labels := s.hotspot_label(24)
	_check("pointer labels = the docs computer's TABLEAU titles ('%s')" % labels, labels == "DOCUMENTATION")


func _pointer(host: AgeMain) -> void:
	var s: AgeShell = host.shell
	s.set_mode("classic")
	await get_tree().process_frame
	var st := AgeScriptStats.of(host.state)
	st.set_stat(6, 10)
	s.press_hotspot(26)
	_check("dashboard: screen + (HELP 26) raises the stasis screen", st.get_stat(6) == 11)
	s.press_hotspot(27)
	_check("dashboard: screen - (HELP 27) lowers it", st.get_stat(6) == 10)
	s.press_hotspot(14)
	_check("dashboard: radar button toggles the radar", not s.radar_on)
	s.press_hotspot(14)
	s.press_hotspot(24)
	_check("dashboard: documentation button opens the docs computer", s.docs != null and s.docs.is_open())
	s.docs.close()
	_check("docs closed -> the game runs again", not get_tree().paused)


func _message(host: AgeMain) -> void:
	var s: AgeShell = host.shell
	var n := MessageLog.entries.size()
	host.show_message("HELLO")
	_check("host.show_message -> the shell's line (3 s) and the message log", s.message == "HELLO" and s._msg_left > 2.9 and MessageLog.entries.size() == n + 1)
	_check("2D box rows: speaker marks, split at '\\'", AgeShell.message_rows("A\\B", "npc") == ["«A", "B»"]
		and AgeShell.message_rows("X\\Y", "computer") == ["{robot} X{robot}", "{robot} Y{robot}"]
		and AgeShell.message_rows("Z", "computer_alert") == ["{alert} Z{alert}"])


# ------------------------------------------------------------------ save / load

func _save(host: AgeMain) -> void:
	var s: AgeShell = host.shell
	var st := host.state
	var stats := AgeScriptStats.of(st)
	st.set_var(7, 42)
	st.set_clock(200)
	stats.set_stat(3, 123)
	st.cache_level("M6_00", {"level": "M6_00", "objects": [], "zones": [], "marker": 1})
	var wo: WorldObj = null
	for o in host.loader.objects:
		if not o.hidden and o.index != host.loader.player_start_index:
			wo = o
			break
	var before := wo.pos
	wo.pos += Vector3(10, 0, 5)
	wo.hidden = false
	wo.sync()
	var p0 := host.player.global_position
	_check("save allowed in a 3D level, alive", s.can_save())
	var ok := s.save_game(3)
	var d := SaveGame.read(3)
	_check("saved under user://age/ (%s), game / version" % SaveGame.path(3), ok and SaveGame.path(3).contains("/age/save_03.json")
		and d.get("game", "") == "age" and int(d.get("version", 0)) == AgeSave.VERSION)
	_check("slot label names the level ('%s')" % PauseMenu.slot_label(3), PauseMenu.slot_label(3).contains("M1_00"))
	_check("payload: level, state (gvars, clock, cache), stats, current snapshot, player", d.get("level", "") == "M1_00"
		and int(d.state.gvars[7]) == 42 and int(d.state.clock) == 200 and d.state.cache.has("M6_00")
		and int(d.stats[3]) == 123 and d.current.objects.size() == host.loader.objects.size() and d.has("player"))
	# change everything, then load the slot's first half (state) and apply on the same host
	st.set_var(7, 1)
	st.set_clock(10)
	stats.set_stat(3, 5)
	st.cache.clear()
	wo.pos = before
	wo.sync()
	host.player.global_position += Vector3(30, 0, 30)
	var lv := AgeSave.prepare(d)
	_check("prepare: level M1_00, gvars / clock / stats / other levels' cache back", lv == "M1_00" and st.get_var(7) == 42
		and st.clock == 200 and stats.get_stat(3) == 123 and st.has_cache("M6_00") and int(st.cached("M6_00").marker) == 1)
	_check("prepare: the live level stored as the level's cache entry (restored on entry)", st.has_cache("M1_00"))
	# no runtime on a manual build: apply restores the objects itself
	var rt = s._find_runtime()
	if rt == null:
		AgeSave.apply(host, d)
		_check("apply: objects restored, cache entry consumed", wo.pos.is_equal_approx(before + Vector3(10, 0, 5)) and not st.has_cache("M1_00"))
	else:
		rt.restore(st.cached("M1_00"))
		st.cache.erase("M1_00")
		AgeSave.apply(host, d)
		_check("apply (runtime): objects restored", wo.pos.is_equal_approx(before + Vector3(10, 0, 5)))
	_check("apply: player back where saved", host.player.global_position.distance_to(p0) < 0.05)
	_check("autosave: written to the rotation (not in test mode); explicit write works", SaveGame.write_autosave(host) >= SaveGame.AUTO_FIRST
		and SaveGame.latest_autosave() >= SaveGame.AUTO_FIRST)
	s.dead = true
	_check("save refused while dead", not s.can_save())
	s.dead = false


func _menu(host: AgeMain) -> void:
	var s: AgeShell = host.shell
	var m := s.menu
	m.open(false)
	var title: Label = m._main_box.get_child(0)
	_check("Esc menu title is AGE's ('%s')" % title.text, title.text == "ADVANCED GALACTIC EMPIRE")
	_check("AGE's own objective line and Journal button (AgeShell.objective_line / open_journal, not GE's): '%s'" % m._objective.text,
		m._objective.visible and m._objective.text.length() > 3 and m._buttons["menu_journal"].visible)
	_check("Save enabled in play", not m._buttons["menu_save"].disabled)
	m.close()
	m.open(true)
	_check("death / ending menu: Load last autosave first, no Resume / Save", m._buttons["menu_autosave"].visible
		and not m._buttons["menu_resume"].visible and not m._buttons["menu_save"].visible)
	m.close()
	_check("menu closed: game runs", not get_tree().paused)


# ------------------------------------------------------------------ low-health vignette

## Remake addition (scripts/fx/low_health_vignette.gd): survival < 30 % of 215 tints the view's borders red, in the
## modern and remade looks only; hidden during the missile flight; off on death and on load.
func _low_health(host: AgeMain) -> void:
	var s: AgeShell = host.shell
	var v: LowHealthVignette = s.low_health
	_check("low health: a vignette on a layer under the HUD (%d < %d)" % [v.layer if v else -99, s.layer.layer],
		v != null and v.layer < s.layer.layer and v.rect.material is ShaderMaterial)
	if v == null:
		return
	var stats := AgeScriptStats.of(host.state)
	var surv0: int = stats.get_stat(3)
	var mode0 := s.mode
	s.set_mode("remade", false)
	var run := func(surv: int, seconds := 2.0) -> void:
		stats.set_stat(3, surv)
		s.hud.read(host)
		for i in roundi(seconds * 60.0):
			v.step(1.0 / 60.0, s.low_health_state())
	v.reset()
	run.call(65)   # 30.2 %
	var at30: float = v.strength
	run.call(64)   # 29.8 %
	_check("low health: off at 65/215 (%.3f), faint at 64/215 (%.3f)" % [at30, v.strength], at30 == 0.0
		and v.strength > 0.1 and v.strength < 0.25 and v.rect.visible)
	run.call(40)
	var s40: float = v.strength
	run.call(5)
	var view := s.view_rect()
	_check("low health: grows as survival falls (40: %.2f, 5: %.2f); on the remade windscreen %s" % [s40, v.strength, view],
		v.strength > s40 and s40 > 0.3 and v.strength > 0.9 and v.rect.position == view.position and v.rect.size == view.size)
	s.set_mode("classic", false)
	v.step(1.0 / 60.0, s.low_health_state())
	var f2_vis: bool = v.rect.visible
	s.set_mode("modern", false)
	run.call(5, 0.1)
	var modern_vis: bool = v.rect.visible
	Display.low_health_vignette = false
	v.step(1.0 / 60.0, s.low_health_state())
	var opt_vis: bool = v.rect.visible
	Display.low_health_vignette = true
	_check("low health: hidden in F2 (%s), shown in the modern HUD (%s), hidden with the option off (%s)" % [
			f2_vis, modern_vis, opt_vis], not f2_vis and modern_vis and not opt_vis)
	run.call(5)
	var before: float = v.strength
	host.gameplay.missile.active = true
	v.step(1.0 / 60.0, s.low_health_state())
	var mis_vis: bool = v.rect.visible
	host.gameplay.missile.active = false
	_check("low health: hidden during the missile flight (%s), strength kept (%.2f)" % [mis_vis, v.strength],
		not mis_vis and is_equal_approx(v.strength, before))
	s.dead = true
	v.step(1.0 / 60.0, s.low_health_state())
	var dead_s: float = v.strength
	s.dead = false
	run.call(5)
	v.reset()   # what a load does (AgeShell._apply_pending), the new level's shell also starts at 0
	_check("low health: off on death (%.2f) and on load (%.2f, shown %s)" % [dead_s, v.strength, v.rect.visible],
		dead_s == 0.0 and v.strength == 0.0 and not v.rect.visible)
	stats.set_stat(3, surv0)
	s.hud.read(host)
	s.set_mode(mode0, false)


# ------------------------------------------------------------------ documentation computer

func _docs(host: AgeMain) -> void:
	var s: AgeShell = host.shell
	for l in ["A", "B", "C", "D", "E"]:
		var p := AgeDocsComputer.pages(l)
		_check("docs pages %s: menu 5, formec 6, weapons 7, planets 7, cities 4, dashboard help 34" % l,
			p.get("menu", []).size() == 5 and p.get("formec_menu", []).size() == 6 and p.get("weapons_menu", []).size() == 7
			and p.get("planets_menu", []).size() == 7 and p.get("cities_menu", []).size() == 4 and p.get("dashboard_help", []).size() == 34)
	s.open_docs()
	var dc := s.docs
	dc.open(true)
	_check("docs open: the game waits, classic screen", get_tree().paused and dc.screen.visible)
	var fr := AgeShellData.sheet("2CRANDOC")
	_check("classic: the ECRANDOC frame at row 31", dc.screen.get_pixel(2, 31 + 40) == fr[40 * 320 + 2])
	dc.click(Vector2i(140, 110))
	_check("the menu button pops the main menu (5 lines)", dc.menu_open and dc.menu_items().size() == 5)
	var r := dc.menu_rect()
	_check("pop-up box at x 160, centred on row 110, colour 4 inside", r.position.x == 160 and absi(r.get_center().y - 110) <= 1
		and dc.screen.get_pixel(r.end.x - 4, r.get_center().y) in [4, 6, 15])
	var bad := []
	for sec in 4:
		dc.section = "welcome"
		dc.choose(sec)
		var n: int = dc.menu_items().size()
		for i in mini(n, 4):
			dc.choose(i)
			dc.redraw()
			if dc.section in ["formec", "weapons", "systems", "maps"] and dc.text_lines().is_empty():
				bad.append("%s %d" % [dc.section, i])
	_check("every section / item has its text %s" % [bad], bad.is_empty())
	dc.section = "formec"
	dc.item = 0
	dc._anim_frame = 0
	dc.redraw()
	var px0 := dc.screen.pixels.duplicate()
	dc._anim_frame = 5
	dc.redraw()
	_check("FORMEC antigrav: the module's ANI animates", dc.screen.pixels != px0)
	var body := 0
	for y in range(31 + 32, 31 + 40):
		for x in range(24, 150):
			if dc.screen.get_pixel(x, y) == AgeDocsComputer.C_BODY:
				body += 1
	_check("section lines in colour 1 at (24, 63) (%d px)" % body, body > 20)
	dc.section = "initiation"
	dc.item = -1
	dc.pointer_at = Vector2i(30, 5)
	dc._hover()
	_check("initiation: hovering the compass shows its help ('%s')" % dc.text_lines()[0], dc.help_hover == 0 and dc.text_lines().size() >= 2)
	for l in ["A", "B", "C", "D", "E"]:
		var p := AgeDocsComputer.pages(l)
		dc.section = "weapons"
		dc.item = 0
		_check("weapons text in %s: '%s...'" % [l, String(p.weapons.LASER[0]).left(5)], not p.weapons.LASER.is_empty())
	dc.close()
	dc.open(false)
	dc.section = "welcome"
	dc._refresh_remake()
	await get_tree().process_frame
	_check("remake look: modern buttons (5 + back) and the picture", not dc.screen.visible and dc._remake.visible
		and dc._remake_buttons.get_child_count() >= 6)
	dc.choose(0)
	await get_tree().process_frame
	_check("remake: FORMEC submenu buttons (6 + back)", dc.section == "formec" and dc._remake_buttons.get_children().filter(func(b): return not b.is_queued_for_deletion()).size() == 7)
	dc.close()
	_check("docs closed", not dc.is_open() and not get_tree().paused)


# ------------------------------------------------------------------ intro

func _intro() -> void:
	var it := AgeIntro.new()
	add_child(it)
	await get_tree().process_frame
	_check("intro starts with the logo videos", it.stage == "videos" and it._imd.size() > 64000)
	var nz := it.screen.pixels.count(0)
	_check("IMD frame 0 decoded (%d of 64000 pixels non-zero)" % (64000 - nz), 64000 - nz > 1000)
	var px := it.screen.pixels.duplicate()
	for i in 10:
		it._video_step()
	_check("delta frames change the picture", it.screen.pixels != px)
	var counts := []
	for v in ["DIO", "DISK", "CLA", "PUCE", "TOM"]:
		var b := FileAccess.get_file_as_bytes(AgeShellData.DIR + "video/%s.IMD" % v)
		counts.append(b.decode_u16(0) - 1)
	_check("IMD frame counts %s" % [counts], counts == [80, 80, 270, 230, 110])
	it.set_stage("logo")
	_check("logo: 2OGTOM drawn", it.screen.pixels == AgeShellData.sheet("2OGTOM"))
	for st in ["scroll", "vaisso", "title"]:
		it.set_stage(st)
		var a := it.screen.pixels.duplicate()
		for i in 6:
			it._anim_steps += 1
			it._draw_anim()
		_check("%s: the ANI scene animates" % st, it.screen.pixels != a)
	it.set_stage("menu")
	it._t = 2.0
	it._draw_menu()
	_check("cockpit menu: lines from INTRO.ST<L> (%s)" % [it.menu_lines()], it.menu_lines().size() == 3)
	_check("menu line by pointer x: 50 tour, 250 game, 160 your turn", AgeIntro.line_for_x(50) == 0
		and AgeIntro.line_for_x(250) == 1 and AgeIntro.line_for_x(160) == 2)
	it.queue_free()
	await get_tree().process_frame
