extends Node
## AGE DOSBox check, step 2 (2026-10-04; README "AGE DOSBox check step 2", reveng age/docs/player_travel_story.md
## §6): the fixes that came out of comparing the remake with the original in DOSBox.
##   * the player's camera is the view in a scripted 3D level (the scripts' CutsceneCamera stole it);
##   * classic look: the original's 20-copy segment-repeater pool (vertical segments, a view range x p32 / 16 box)
##     and the view-range culling of objects (|dx|, |dz| < view range + radius);
##   * the 16 base colours of a 3D level from EMPIRE.EXE's planet tables; entries 4..14 dimmed at night;
##   * sub-levels (M1_01, M4_01, M2_09...) draw a flat sky / ground of base colours [+0x36] / [+0x38];
##   * the player's hit flash = the palette x 36/20, 52/20, 68/20 on 0x10..0xDF, not a red veil;
##   * the classic dashboard's selector screen is red while a weapon is armed;
##   * classic radar (1DEE:0000): a black box, one-pixel dots heading-up at 64 units a pixel within 1728 units, the
##     red centre; the info line = the selector item's name (1DEE:0AA4); gradient faces band per screen row
##     (350F:04DF: the v5 mesh carries each face's corners, AgeShell feeds the row grid to the flat material);
##   * the dashboard's 3D object views (1DEE:0AA4 -> 083A): the selector / preselected items' models, unrotated,
##     at (-mean x, -mean y, R x 16 or 32 / 2), in the views DS:094C / 0954 / 095C over their fill; M3_00's 3D band
##     bands gradient faces per row too (README "AGE DOSBox check step 4").
##   * far objects interlaced (2B22:0531 -> 350F:0CB4): depth - radius > view range x 12 >> 4 sets the classic
##     shader's per-instance `far_interlace` (odd view rows only, colour & 15 flat); M4_01's start COLONE 600 ahead.
##   * step 6: the dashboard views' frame is the identity nudged to 16382 (318F:000A), so positive model coordinates
##     lose one unit: four items' DOSBox pixel bounds (selector screen) match (README "AGE DOSBox check step 6").
## Run: godot --headless --path . res://tests/test_age_dosbox2.tscn -- --game=age   (run_tests.sh adds --game=age)

var failures := 0
var checks := 0
const MIN_CHECKS := 58


func _ready() -> void:
	await get_tree().process_frame
	if Game.id != "age":
		_check("run with -- --game=age (current game: %s)" % Game.id, false)
		_finish()
		return
	_palette()
	await _host_m1_00()
	await _sub_levels()
	await _hit_flash()
	await _radar_info_bands()
	await _item_views()
	_item_frame()
	await _band_rows()
	await _far_interlace()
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


static func _six(c: Color) -> Vector3i:
	return Vector3i(roundi(c.r * 63.0), roundi(c.g * 63.0), roundi(c.b * 63.0))


# ------------------------------------------------------------------ palette

func _palette() -> void:
	var p := AgePalette.for_level("M1_00")
	_check("M1_00 base colours = planet 1's built-in table: 10 = (27, 15, 29), 13 = (47, 39, 54) (DOSBox road, laser)",
		_six(p.color(10)) == Vector3i(27, 15, 29) and _six(p.color(13)) == Vector3i(47, 39, 54) and _six(p.color(1)) == Vector3i(63, 0, 0))
	var sky_day := p.color(0xE0)
	p.set_weight(32)
	_check("night (w 32): entries 4..14 halved (10 -> (13, 7, 14) as DOSBox at clock 270), 1 and 15 not, the sky blended",
		_six(p.color(10)) == Vector3i(13, 7, 14) and _six(p.color(13)) == Vector3i(23, 19, 27)
		and _six(p.color(1)) == Vector3i(63, 0, 0) and _six(p.color(15)) == Vector3i(56, 56, 56) and p.color(0xE0) != sky_day)
	p.set_weight(16)
	_check("dusk (w 16): x 48 / 64 (10 -> (20, 11, 21))", _six(p.color(10)) == Vector3i(20, 11, 21))
	p.set_entry(10, Color8(40 * 255 / 63, 20 * 255 / 63, 60 * 255 / 63))
	p.set_weight(32)
	_check("a PALETTE op's colour is the saved colour the night dims (40, 20, 60) -> (20, 10, 30)", _six(p.color(10)) == Vector3i(20, 10, 30))
	var p4 := AgePalette.for_level("M4_01")
	_check("M4_01: planet 4's colour 9 = (14, 6, 0), its road colour (DOSBox W401: (56, 24, 0))", _six(p4.color(9)) == Vector3i(14, 6, 0))
	var p2 := AgePalette.for_level("M2_00")
	_check("M2_00: planet 2's table (10 = (4, 23, 21))", _six(p2.color(10)) == Vector3i(4, 23, 21))


# ------------------------------------------------------------------ M1_00: camera, repeater pool, view range

func _host_m1_00() -> void:
	var st := Game.state() as AgeState
	st.new_game()
	var m: AgeMain = load("res://games/age/scenes/age_main.tscn").instantiate()
	m.manual = true
	m.scripts_on = true
	add_child(m)
	m.build("M1_00")
	for i in 3:
		await get_tree().process_frame
	_check("scripted M1_00: the player's camera is the view (not the CutsceneCamera)",
		m.scripts != null and get_viewport().get_camera_3d() == m.player.camera)
	m.set_classic_look(true)
	var n := m.update_repeater_pool(true)
	var spots := []
	for c in m.repeater_pool.get_children():
		if (c as Node3D).visible:
			var o := WorldLoader.to_original(c.global_position)
			spots.append(Vector2i(roundi(o.x), roundi(o.z)))
	# the copies the original shows from the start (DOSBox, headings 180 and 126): on the vertical segments x = -3528
	# (z 2800, 2900), x = -3684 (z 2800), x = -3480 (z 2900..3300 + 3400?) and x = -3928 (z 3000..3300), none on
	# the horizontal z = 2900 edge (x -3800 / -3700)
	var want := [Vector2i(-3528, 2800), Vector2i(-3528, 2900), Vector2i(-3684, 2800), Vector2i(-3928, 3000)]
	var has_all := true
	for w in want:
		has_all = has_all and spots.has(w)
	_check("classic repeater pool at the start: %d copies (<= 20) incl. %s, none on the horizontal edge z = 2900" % [n, want],
		n > 0 and n <= 20 and n == spots.size() and has_all and not spots.has(Vector2i(-3800, 2900))
		and not spots.has(Vector2i(-3700, 2900)) and not m.repeaters.visible and m.repeater_pool.visible)
	var inside := true
	for s in spots:
		inside = inside and absi(s.x + 3744) < 450 and absi(s.y - 3206) < 450
	_check("every pooled copy lies within the 450-unit box (view range 900 x p32 8 >> 4)", inside and m._pool_half == 450)
	var far: WorldObj = null
	var near: WorldObj = null
	for e in m._range_objs:
		var wo: WorldObj = e[0]
		if not bool(e[1]) or wo.hidden:
			continue
		var d := maxf(absf(wo.pos.x + 3744), absf(wo.pos.z - 3206))
		if d > 1500 and far == null:
			far = wo
		if d < 300 and near == null:
			near = wo
	_check("classic view range: an object 1500+ units away is not drawn, one nearby is",
		far != null and near != null and not far.visual.visible and near.visual.visible)
	m.set_classic_look(false)
	_check("remake look: every copy and every object drawn again", m.repeaters.visible and not m.repeater_pool.visible
		and far.visual.visible)
	m.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------------ sub-levels

func _sub_levels() -> void:
	var m := AgeMain.new()
	m.manual = true
	add_child(m)
	m.build("M4_01")
	await get_tree().process_frame
	_check("M4_01 (sub-level): flat black sky and ground (base colours [+0x36] = 0, [+0x38] = 0; DOSBox W401)",
		m.sub_flat.size() == 2 and _six(m.sub_flat[0]) == Vector3i.ZERO and _six(m.sub_flat[1]) == Vector3i.ZERO)
	var b := AgePalette.base16(2)
	var f: Array = m.sub_level_flat("M2_09")
	m.queue_free()
	await get_tree().process_frame
	_check("M2_09: sky = planet 2's colour 8, ground colour 5", f.size() == 2 and f[0] == b[8] and f[1] == b[5])
	var m0 := AgeMain.new()
	m0.manual = true
	add_child(m0)
	m0.build("M1_00")
	await get_tree().process_frame
	_check("M1_00 (outdoor, sub 0): the JOUR / NUIT ramps, no flat sky", m0.sub_flat.is_empty())
	m0.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------------ hit flash, selector

func _hit_flash() -> void:
	var p := AgePalette.for_level("M1_00")
	var ramp6 := _six(p.color(0x78))
	p.set_flash(36)
	var img: Image = p._image
	var lit := _six(img.get_pixel(0x78, 0))
	_check("hit flash step 36/20: 0x78 %s -> %s (x 1.8, clamped to 63), entry 10 and the sky unchanged, colours[] kept" % [ramp6, lit],
		lit == Vector3i(mini(ramp6.x * 36 / 20, 63), mini(ramp6.y * 36 / 20, 63), mini(ramp6.z * 36 / 20, 63))
		and _six(img.get_pixel(10, 0)) == _six(p.color(10)) and _six(img.get_pixel(0xE0, 0)) == _six(p.color(0xE0))
		and _six(p.color(0x78)) == ramp6)
	p.set_flash(20)
	_check("flash off: the texture is the palette again", _six(p._image.get_pixel(0x78, 0)) == ramp6)
	var st := Game.state() as AgeState
	st.new_game()
	var m := AgeMain.new()
	m.manual = true
	add_child(m)
	m.build("M1_00")
	await get_tree().process_frame
	m.set_classic_look(true)
	var g: AgeGameplay = m.gameplay
	g._on_player_hit(5, 12, null)
	var seen := []
	for i in 12:
		await get_tree().process_frame
		seen.append(m.palette.flash_k)
	_check("classic: a hit runs the palette flash (steps seen %s) and ends at 20, no veil" % [seen],
		seen.has(36) or seen.has(52) or seen.has(68))
	_check("... and ends back at 20 with the veil transparent", m.palette.flash_k == 20 and g._flash.color.a == 0.0)
	m.set_classic_look(false)
	g._on_player_hit(5, 12, null)
	_check("remake look: a warm-white veil, not red", g._flash.color.a > 0.0 and g._flash.color.r > 0.9 and g._flash.color.g > 0.8)
	# the classic selector screen while a weapon is armed
	var hud := AgeClassicHud.new()
	add_child(hud)
	await get_tree().process_frame
	hud.hud_state.selector = 6
	hud.hud_state.active = 2
	hud.redraw()
	var armed: int = hud.pixels[150 * 320 + 236]
	hud.hud_state.active = 0
	hud.redraw()
	var off: int = hud.pixels[150 * 320 + 236]
	_check("classic selector screen: red (colour 1) while a weapon is armed (DOSBox: 232..302 x 135..181), not when off (%d / %d)" % [armed, off],
		armed == AgeClassicHud.C_FONT and off != AgeClassicHud.C_FONT)
	m.queue_free()
	hud.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------------ classic radar, info line, gradient bands

func _radar_info_bands() -> void:
	_check("radar sine table = EMPIRE.EXE DS:10BC (0, 285, 16384 at 90, 8192 at 30, 8191 at 150, -285 at 181, -8191 at 330)",
		[0, 1, 90, 30, 150, 181, 330, 270].map(func(d): return AgeShell.radar_sin(d)) == [0, 285, 16384, 8192, 8191, -285, -8191, -16384])
	var st := Game.state() as AgeState
	st.new_game()
	var m := AgeMain.new()
	m.manual = true
	add_child(m)
	m.build("M1_00")
	await get_tree().process_frame
	await get_tree().process_frame
	var sh: AgeShell = m.shell
	m.set_classic_look(true)
	sh.set_mode("classic", false)
	await get_tree().process_frame
	sh.hud.read(m)
	var dots := sh.radar_dots()
	var px := []
	for d in dots:
		px.append([27 + floori(float(d.x) / 64.0), 25 - floori(float(d.z) / 64.0), int(d.colour)])
	# DOSBox M1_00 start (heading 180): a green dot 3 px left / 10 px ahead (MEDUSE2, creature), a blue one 16 left /
	# 4 behind (MARCHAND, a Being), the red centre; MOTO2 (a Being 1712 units to the side) falls on column 0: not shown
	_check("M1_00 start radar dots (heading %d): %s include green (24, 15) and blue (11, 29), MOTO2 on column 0 dropped" % [roundi(sh.hud.heading), px],
		px.has([24, 15, 2]) and px.has([11, 29, 3]) and dots.size() <= AgeShell.RADAR_MAX)
	var c := sh.classic_hud
	c.hud_state.radar = dots
	c.hud_state.radar_on = true
	c.redraw(true)
	var grid := 0
	var green := c.get_pixel(16 + 24, 137 + 15)
	for y in range(137, 188):
		for x in range(17, 69):
			var v := c.get_pixel(x, y)
			if v != 0 and not (x == 16 + 27 and y == 137 + 25) and not px.any(func(q): return q[0] > 0 and q[0] <= 51 and x == 16 + q[0] and y == 137 + q[1]):
				grid += 1
	_check("classic radar: black box 17..68 x 137..187 (no 2OMPTEUR grid: %d stray pixels), dots single pixels, red centre" % grid,
		grid == 0 and green == 2 and c.get_pixel(16 + 11, 137 + 29) == 3 and c.get_pixel(16 + 27, 137 + 25) == AgeClassicHud.C_RED)
	c.hud_state.radar_on = false
	c.redraw(true)
	var lit := 0
	for y in range(137, 188):
		for x in range(17, 69):
			if c.get_pixel(x, y) != 0:
				lit += 1
	_check("classic radar switched off: the same box all black, no dots, no centre (%d lit)" % lit, lit == 0)
	c.hud_state.radar_on = true
	# info line: the selector item's name, red, centred on x 269 from row 188; the aimed object's label not there
	var laser := -1
	for i in 96:
		if st.item_name(i).to_lower().begins_with("laser"):
			laser = i
			break
	c.hud_state.selector = -1
	c.hud_state.active = 0
	c.hud_state.info = "Laser E"  # the aimed object's label (the remake HUDs' info line)
	c.redraw(true)
	_check("info line empty while the selector is empty (the aimed object's label not shown; DOSBox start)",
		_count(c, 224, 314, 188, 195, AgeClassicHud.C_FONT) == 0 and _count(c, 224, 314, 188, 195, 0) == 91 * 8)
	c.hud_state.selector = laser
	c.redraw(true)
	var nm := st.item_name(laser)
	var x0 := 269 - 3 * nm.length()
	_check("info line: the selector item '%s' in colour 1 from x %d, row 188 (1DEE:0BA7..0BCC)" % [nm, x0],
		laser >= 0 and _count(c, x0, x0 + 6 * nm.length() - 1, 188, 195, AgeClassicHud.C_FONT) > 20
		and _count(c, 224, x0 - 1, 188, 195, AgeClassicHud.C_FONT) == 0
		and _count(c, x0 + 6 * nm.length(), 314, 188, 195, AgeClassicHud.C_FONT) == 0)
	c.hud_state.active = 1
	c.redraw(true)
	_check("selector screen red with a tool switched on too ([0x813] != 0, 1DEE:0A0B)", c.get_pixel(236, 150) == AgeClassicHud.C_FONT)
	c.hud_state.active = 0
	c.hover_label = "Radar"
	c.redraw(true)
	_check("pointer mode: the hovered region's label replaces the name (remake addition)",
		_count(c, 269 - 15, 269 + 14, 188, 195, AgeClassicHud.C_FONT) > 10 and _count(c, 224, 269 - 16, 188, 195, AgeClassicHud.C_FONT) == 0)
	c.hover_label = ""
	# gradient faces: per-row banding data
	_check("gradient modes by flag nibble: 0x00 row/2, 0xC0 row/4, 0x40 reversed, others ping-pong, colour < 16 flat",
		Model3D.gradient_mode(208, 0x01) == Model3D.Grad.DOWN and Model3D.gradient_mode(208, 0xC0) == Model3D.Grad.DOWN4
		and Model3D.gradient_mode(208, 0x40) == Model3D.Grad.REVERSED and Model3D.gradient_mode(209, 0x11) == Model3D.Grad.PINGPONG
		and Model3D.gradient_mode(9, 0x11) == Model3D.Grad.FLAT)
	var eg := Model3D.load_model("EGLISE.3D")
	var mesh := eg.build_mesh_v5()
	var arr := mesh.surface_get_arrays(0)
	var fmt := mesh.surface_get_format(0)
	var ok_corners := false
	var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var c0: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	var c1: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM1]
	var c2: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM2]
	for i in verts.size():
		if int(uv2[i].x) == Model3D.Grad.PINGPONG:
			var corners := [Vector3(c0[4 * i], c0[4 * i + 1], c0[4 * i + 2]), Vector3(c1[4 * i], c1[4 * i + 1], c1[4 * i + 2]),
				Vector3(c2[4 * i], c2[4 * i + 1], c2[4 * i + 2]), Vector3(c0[4 * i + 3], c1[4 * i + 3], c2[4 * i + 3])]
			ok_corners = corners.any(func(q): return q.distance_to(verts[i]) < 0.001)
			break
	_check("EGLISE v5 mesh: CUSTOM0..2 hold each face's corners (the vertex is one of them), ping-pong faces present",
		(fmt & Mesh.ARRAY_FORMAT_CUSTOM0) != 0 and (fmt & Mesh.ARRAY_FORMAT_CUSTOM2) != 0 and ok_corners)
	var art := Model3D.instantiate("ROBOT1.3D")
	var hull := art as MeshInstance3D
	_check("an AGE art scene's root hull (F2's mesh) carries the corners too (ROBOT1: baked hull swapped)",
		hull != null and hull.has_meta("art_replacement") and (hull.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0) != 0)
	art.free()
	sh._update_camera()
	var mat: ShaderMaterial = m.palette.material(false)
	var rows := float(mat.get_shader_parameter("classic_rows"))
	var row0 := float(mat.get_shader_parameter("classic_row0"))
	var vp := sh.get_viewport().get_visible_rect().size
	var f := c.frame_rect
	var want_rows := vp.y * 200.0 / f.size.y
	var want_row0 := -(f.position.y * 200.0 / f.size.y + 31.0)
	_check("classic: the flat material gets the original row grid (%.2f rows, view row 0 at %.2f; want %.2f, %.2f)" % [rows, row0, want_rows, want_row0],
		f.size.y > 0.0 and absf(rows - want_rows) < 0.01 and absf(row0 - want_row0) < 0.01)
	sh.set_mode("remade", false)
	sh._update_camera()
	_check("remake looks: no row grid (the height-relative ramp)", float(mat.get_shader_parameter("classic_rows")) == 0.0)
	m.queue_free()
	await get_tree().process_frame


func _count(c: AgeClassicHud, l: int, r: int, t: int, b: int, colour: int) -> int:
	var n := 0
	for y in range(t, b + 1):
		for x in range(l, r + 1):
			if c.get_pixel(x, y) == colour:
				n += 1
	return n


# ------------------------------------------------------------------ dashboard 3D object views, M3_00 band rows

func _item_views() -> void:
	var lz := Model3D.load_model("LAZLEGER.3D")
	var p16 := AgeItemView.classic_placement(lz, 16)
	var p32 := AgeItemView.classic_placement(lz, 32)
	# LAZLEGER: 15 vertices, sum x = -42, sum y = -35 (trunc -2 each), largest |coordinate| 10 (31D2:06E8)
	_check("LAZLEGER in the selector: R 10, at (2, 2, 80) (x, y = -mean truncated, z = R x 16 / 2); preselected z 160 (%s / %s)" % [p16, p32],
		int(p16.r) == 10 and p16.pos == Vector3i(2, 2, 80) and p32.pos == Vector3i(2, 2, 160))
	var st := Game.state() as AgeState
	st.new_game()
	var m := AgeMain.new()
	m.manual = true
	add_child(m)
	m.build("M1_00")
	await get_tree().process_frame
	var sh: AgeShell = m.shell
	sh.set_mode("classic", false)
	await get_tree().process_frame
	await get_tree().process_frame
	var c := sh.classic_hud
	var laser := 7
	_check("item 7 = Laser E, model LAZLEGER.3D (ALL.DAT, OBJ.3DW)", st.item_name(laser) == "Laser E" and AgeHudState.item_model(laser) == "LAZLEGER.3D")
	c.hud_state.selector = laser
	c.hud_state.pre1 = 1
	c.hud_state.pre2 = -1
	c.hud_state.active = 2
	c.redraw(true)
	var sv := c.item_views[0]
	var sel_ok := sv.visible and sv.model_name == "LAZLEGER.3D" and sv.sub.size == Vector2i(69, 47) and sv.fill_index == AgeClassicHud.C_FONT
	# the fill 232..302 x 135..181 red; the view 234..302 is a window in the HUD's pixels (the view under it)
	var opaque_cols := c.mask[150 * AgeScreen.SW + 232] == 255 and c.mask[150 * AgeScreen.SW + 233] == 255
	var window := c.mask[150 * AgeScreen.SW + 234] == 0 and c.mask[181 * AgeScreen.SW + 302] == 0 and c.mask[134 * AgeScreen.SW + 260] == 255
	_check("classic selector, Laser E armed: fill colour 1 on 232..302 x 135..181, the 69 x 47 view 234..302 x 135..181 shows LAZLEGER over it",
		sel_ok and opaque_cols and window and c.get_pixel(232, 135) == AgeClassicHud.C_FONT and c.get_pixel(302, 181) == AgeClassicHud.C_FONT)
	var cam := sv.camera
	var axis := cam.unproject_position(Vector3(0, 0, -10))
	_check("selector view: focal 200 over 47 rows, the axis on pixel (34, 23) of the view (%.2f, %.2f), the model unrotated" % [axis.x * 69.0 / sv.sub.size.x, axis.y],
		cam.projection == Camera3D.PROJECTION_FRUSTUM and absf(cam.size - cam.near * 47.0 / SpriteBillboard.focal) < 1e-6
		and absf(axis.x - 34.5) < 0.01 and absf(axis.y - 23.5) < 0.01 and sv.holder.basis.is_equal_approx(Basis.IDENTITY)
		and sv.holder.position.is_equal_approx(Vector3(2, -2, -80) * Model3D.unit_scale))
	var pv := c.item_views[1]
	var paxis := pv.camera.unproject_position(Vector3(0, 0, -10))
	_check("preselected 1 (Oxygen): the 15 x 16 view 125..139 x 131..146 filled 0, axis on (7, 8) (%.2f, %.2f)" % [paxis.x, paxis.y],
		pv.visible and pv.model_name == "OXYGENE.3D" and pv.sub.size == Vector2i(15, 16) and pv.fill_index == 0
		and c.get_pixel(125, 131) == 0 and c.mask[131 * AgeScreen.SW + 125] == 0 and absf(paxis.x - 7.5) < 0.01 and absf(paxis.y - 8.5) < 0.01)
	_check("empty preselected 2: the fill (colour 0) only, opaque, no view",
		not c.item_views[2].visible and c.get_pixel(176, 140) == 0 and c.mask[140 * AgeScreen.SW + 176] == 255)
	var vm: ShaderMaterial = sv.get("_flat")
	_check("the views draw with a copy of the level's flat palette material, their own row grid (47 rows from the view's top)",
		vm != null and vm != m.palette.material(false) and float(vm.get_shader_parameter("classic_rows")) == 47.0
		and float(vm.get_shader_parameter("classic_row0")) == 0.0 and vm.get_shader_parameter("palette") == m.palette.texture)
	c.hud_state.active = 0
	c.pointer_at = Vector2i(260, 150)
	c.redraw(true)
	_check("selector item switched off: fill 0; the pointer stays on top of the view (opaque pixels at its hot spot)",
		c.get_pixel(232, 150) == 0 and sv.fill_index == 0 and c.mask[150 * AgeScreen.SW + 260] == 255)
	c.pointer_at = Vector2i(-1, -1)
	c.hud_state.selector = -1
	c.redraw(true)
	_check("empty selector: the fill only (colour 0), no view, no info line", not sv.visible and c.get_pixel(260, 150) == 0
		and c.mask[150 * AgeScreen.SW + 260] == 255)
	sh.set_mode("remade", false)
	var asel := AgeSelector.of(st)
	asel.selector = laser
	asel.pre1 = 1
	var r := sh.remade_hud
	await get_tree().process_frame
	await get_tree().process_frame
	var rv: AgeItemView = r.item_views[0]
	var b0 := rv.holder.basis
	await get_tree().process_frame
	_check("remade cockpit: the selector screen shows the item's remade art (art scene), turning",
		rv.visible and not rv.classic and rv.model_name == "LAZLEGER.3D" and rv.get("_model_node") != null
		and (rv.get("_model_node") as Node).has_meta("art_replacement") and not rv.holder.basis.is_equal_approx(b0))
	m.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------------ step 6: the views' nudged frame

## The selector view's pixel bounds of model `name` as the original draws it: every vertex a face uses through
## the nudged frame (AgeItemView.classic_frame_coord), placed by classic_placement (scale 16), projected with
## focal 200 on the axis pixel (268, 158) of the screen (234 + 69 >> 1, 135 + 47 >> 1), idiv truncation (3316:039F).
func _selector_bounds(name: String, frame := true) -> Rect2i:
	var m := Model3D.load_model(name)
	var p := AgeItemView.classic_placement(m, 16)
	var used := {}
	for f in m.faces:
		for k in f:
			used[k] = true
	var lo := Vector2i(9999, 9999)
	var hi := Vector2i(-9999, -9999)
	for k in used:
		if k >= m.vertices.size():
			continue
		var v := m.vertices[k]
		var o := Vector3i(roundi(v.x), -roundi(v.y), -roundi(v.z))
		if frame:
			o = Vector3i(AgeItemView.classic_frame_coord(o.x), AgeItemView.classic_frame_coord(o.y), AgeItemView.classic_frame_coord(o.z))
		var x: int = o.x + p.pos.x
		var y: int = o.y + p.pos.y
		var z: int = o.z + p.pos.z
		var sx := 268 + int(200 * x / z) if 200 * x >= 0 else 268 - int(-200 * x / z)
		var sy := 158 + int(200 * y / z) if 200 * y >= 0 else 158 - int(-200 * y / z)
		lo = Vector2i(mini(lo.x, sx), mini(lo.y, sy))
		hi = Vector2i(maxi(hi.x, sx), maxi(hi.y, sy))
	return Rect2i(lo, hi - lo)


func _item_frame() -> void:
	_check("the views' frame: (c x 16382) >> 14 keeps 0 and negative coordinates, positive ones lose one unit (%d %d %d %d)" % [
		AgeItemView.classic_frame_coord(4), AgeItemView.classic_frame_coord(1), AgeItemView.classic_frame_coord(0), AgeItemView.classic_frame_coord(-4)],
		AgeItemView.classic_frame_coord(4) == 3 and AgeItemView.classic_frame_coord(1) == 0 and AgeItemView.classic_frame_coord(0) == 0
		and AgeItemView.classic_frame_coord(-4) == -4 and AgeItemView.classic_frame_coord(-10) == -10)
	# DOSBox 2026-10-04 (cycles 4000, selector screen, x left..right / y top..bottom drawn pixels): Tekno pass in
	# the M1_00 selector 256..277 x 146..170; Rachnou pass 248..284 x 146..170; D.A.R.C (M4_01, armed) 247..292 x
	# 148..165. Without the frame the right edges were 280 / 288 / 294.
	for e in [["BADGTECH.3D", Rect2i(256, 146, 21, 24), 280], ["BADGRACH.3D", Rect2i(248, 146, 36, 24), 288],
			["PISTOFRO.3D", Rect2i(247, 148, 45, 17), 294]]:
		var b := _selector_bounds(e[0])
		var b0 := _selector_bounds(e[0], false)
		_check("%s in the selector screen: %d..%d x %d..%d as DOSBox (without the nudged frame the right edge %d)" % [e[0],
			b.position.x, b.end.x, b.position.y, b.end.y, b0.end.x], b == e[1] and b0.end.x == e[2])
	# LAZLEGER (step 4's capture, armed: its red lines vanish on the red fill): the body's right edge, the polygon
	# vertex (3, y, -3) -> 2 + 2 = 4 at depth 77: 268 + 10 = 278, its right edge exclusive: 277 as DOSBox (was 281)
	_check("LAZLEGER's body vertex (3, _, -3): x 278 with the frame (exclusive right edge: last pixel 277, DOSBox 277)",
		268 + int(200 * (AgeItemView.classic_frame_coord(3) + 2) / (AgeItemView.classic_frame_coord(-3) + 80)) == 278)
	var px := AgeItemView.classic_line_w(64) / Model3D.unit_scale * 200.0 / 64.0   # M1_00: focal 200
	_check("the views' lines one pixel wide (half-width %.2f px at the selector's depth; the 3D levels' quads were 2 px here)" % px,
		absf(px - 0.45) < 0.001)
	var mm := AgeItemView.classic_frame_model(Model3D.load_model("BADGTECH.3D"))
	var bb := mm.aabb()
	_check("the view's mesh model: BADGTECH x -4..3 after the frame (aabb %s), the original's vertices untouched" % [bb],
		is_equal_approx(bb.position.x / Model3D.unit_scale, -4.0) and is_equal_approx(bb.end.x / Model3D.unit_scale, 3.0)
		and is_equal_approx(Model3D.load_model("BADGTECH.3D").aabb().end.x / Model3D.unit_scale, 4.0))


func _band_rows() -> void:
	var st := Game.state() as AgeState
	st.new_game()
	AgeMain.pending_level = "M3_00"
	var a: AgeRoomHost = load("res://games/age/scenes/age_room_host.tscn").instantiate()
	add_child(a)
	for i in 3:
		await get_tree().process_frame
	(a.get_node("AgeShell") as AgeShell).set_mode("classic", false)
	await get_tree().process_frame
	await get_tree().process_frame
	var bm := a.band_palette.material(false)
	var h := float(a.room.data.view_height)
	_check("M3_00 band classic: its flat material bands gradient faces per row (%s rows, row 0 at the band's top; want %.0f)" % [bm.get_shader_parameter("classic_rows"), h],
		h > 0.0 and float(bm.get_shader_parameter("classic_rows")) == h and float(bm.get_shader_parameter("classic_row0")) == 0.0)
	(a.get_node("AgeShell") as AgeShell).set_mode("remade", false)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("M3_00 band remake look: no row grid", float(bm.get_shader_parameter("classic_rows")) == 0.0)
	a.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------------ far objects interlaced

func _far_interlace() -> void:
	for lvl in ["M4_01", "M1_00"]:
		var st := Game.state() as AgeState
		st.new_game()
		var m: AgeMain = load("res://games/age/scenes/age_main.tscn").instantiate()
		m.manual = true
		add_child(m)
		m.build(lvl)
		for i in 3:
			await get_tree().process_frame
		m.set_classic_look(true)
		await get_tree().process_frame
		await get_tree().process_frame
		var cam := get_viewport().get_camera_3d()
		var inv := cam.global_transform.affine_inverse()
		var vr := int(m.loader.data.header.view_range)
		var thr := m.far_threshold()
		var flagged := []
		var wrong := []
		var near_ok := 0
		var sprites_clear := true
		for wo in m.loader.objects:
			if wo.visual == null or wo.model == null:
				continue
			var depth := -(inv * wo.visual.global_position).z / Model3D.unit_scale
			var f := _far_of(wo.visual)
			if wo.model.is_sprite():
				sprites_clear = sprites_clear and f == 0.0
				continue
			var want: bool = wo.visual.is_visible_in_tree() and int(depth) - wo.model.radius() > thr
			if want != (f > 0.5):
				wrong.append("%d %s d=%d" % [wo.index, wo.model_name, int(depth)])
			if want:
				flagged.append("%d %s d=%d" % [wo.index, wo.model_name, int(depth)])
			elif wo.visual.is_visible_in_tree() and depth > 0.0:
				near_ok += 1
		print("    %s: threshold %d, flagged %s; pool copies flagged %d" % [lvl, thr, flagged, m.update_far_interlace() - flagged.size()])
		_check("%s: far threshold = view range %d x 12 >> 4 = %d (high detail [0xD32] = 12)" % [lvl, vr, thr], thr == (vr * 12) >> 4)
		_check("%s: every drawn polygon object flagged iff depth - radius > %d (%d flagged, %d nearer drawn; wrong: %s), sprites never" % [lvl, thr, flagged.size(), near_ok, wrong],
			wrong.is_empty() and (flagged.size() > 0 or lvl == "M1_00") and near_ok > 0 and sprites_clear)
		if lvl == "M4_01":
			var far_col: WorldObj = m.loader.objects[11]   # COLONE (-560, 160): 600 ahead of the start, DOSBox striped
			var near_col: WorldObj = m.loader.objects[6]   # COLONE (-560, 460): 300 ahead, solid
			var d_far := -(inv * far_col.visual.global_position).z / Model3D.unit_scale
			var d_near := -(inv * near_col.visual.global_position).z / Model3D.unit_scale
			_check("M4_01 start (DOSBox S W401): COLONE 11 at depth %d interlaced, COLONE 6 at depth %d not" % [int(d_far), int(d_near)],
				_far_of(far_col.visual) == 1.0
				and _far_of(near_col.visual) == 0.0
				and absf(d_far - 600.0) < 2.0 and absf(d_near - 300.0) < 2.0)
			var mesh := far_col.visual.mesh as ArrayMesh
			var arr := mesh.surface_get_arrays(0)
			var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
			var ok := uv2.size() > 0
			for v in uv2:
				ok = ok and v.y >= 9.0 and v.y <= 14.0
			_check("COLONE's mesh carries colour & 15 in UV2.y (its flat colours 9..14) for the far fill", ok)
			m.set_classic_look(false)
			_check("remake look: every far flag cleared", _far_of(far_col.visual) == 0.0)
		m.queue_free()
		await get_tree().process_frame


static func _far_of(gi: GeometryInstance3D) -> float:
	var v = gi.get_instance_shader_parameter("far_interlace")
	return float(v) if v != null else 0.0
