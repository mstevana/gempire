extends Node
## AGE step 8 (README "AGE step 8"): the three leftovers of step 7.
##   * sidedness: the classic look draws a face on the side(s) its flag allows (face loop 2B22:0D4A..15E8: flag 0
##     one side, 1 the other, 2 both, 3 never, the gradient flags 16..19 / 33 both; no half-bright back faces):
##     Model3D.age_side_code, the v5 mesh's COLOR.a, age_palette_flat.gdshader; the M2_09 interlude leaves the
##     FLYMEC to the face flags in the classic look;
##   * 2D levels draw their world's objects over the backdrop (room loop 0357:0EFA..1225: backdrop, ground polygons,
##     animations, then the objects, 2CAA:000D): AgeRoomHost.wants_band, the transparent band over M2_01's / M5_00's
##     / M9_00's backdrops, the camera object, the classic culling (view range box) and far interlace in the band;
##   * the ending M2_01: DAG 900's empty last line leaves "Congratulations" on the 2D box (show("") draws nothing,
##     a 2D expiry does not clear, 0FA4:0C62); no timed menu: a click opens it (0357:0E82..0EB5), keys only once the
##     lines are over (remake addition).
## Run: godot --headless --path . res://tests/test_age_step8.tscn -- --game=age   (run_tests.sh adds --game=age)

var failures := 0
var checks := 0
const MIN_CHECKS := 30


func _ready() -> void:
	await get_tree().process_frame
	if Game.id != "age":
		_check("run with -- --game=age (current game: %s)" % Game.id, false)
		_finish()
		return
	_sidedness()
	_monologue_end()
	await _bands()
	await _ending_shell()
	_finish()


func _finish() -> void:
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	get_tree().quit(0 if failures == 0 else 1)


func _check(what: String, ok: bool) -> void:
	checks += 1
	if ok:
		print("  ok   " + what)
	else:
		failures += 1
		print("  FAIL " + what)


# ------------------------------------------------------------------ sidedness

## The sidedness code of every triangle of a v5 mesh (COLOR.a = 1 - code / 4), in build order.
static func _codes(mesh: ArrayMesh) -> Array:
	var out := []
	if mesh == null or mesh.get_surface_count() == 0:
		return out
	var arr := mesh.surface_get_arrays(0)
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	for t in range(0, cs.size(), 3):
		out.append(roundi((1.0 - cs[t].a) * 4.0))
	return out


## The codes build_mesh_v5 should write: one per non-degenerate triangle of each polygon face, 0 for each of a
## line's four triangles.
static func _expected_codes(m: Model3D) -> Array:
	var out := []
	for fi in m.faces.size():
		var f := m.faces[fi]
		if f.size() >= 3:
			for k in range(1, f.size() - 1):
				var a := m.vertices[f[0]]
				var n := (m.vertices[f[k]] - a).cross(m.vertices[f[k + 1]] - a)
				if n.normalized() != Vector3.ZERO:
					out.append(Model3D.age_side_code(m.face_flags[fi]))
		elif f.size() == 2:
			for k in 4:
				out.append(Model3D.AgeSide.BOTH)
	return out


func _sidedness() -> void:
	var codes := {}
	for fl in [0, 1, 2, 3, 16, 17, 18, 19, 33]:
		codes[fl] = Model3D.age_side_code(fl)
	_check("face flag -> side (2B22:0E2E / 121A): 0 front only, 1 back only, 2 both, 3 never, 16..19 / 33 both (%s)" % codes,
		codes == {0: 1, 1: 2, 2: 0, 3: 3, 16: 0, 17: 0, 18: 0, 19: 0, 33: 0})
	_check("COLOR.a = 1 - code / 4 (1 = both: meshes without the code draw both sides)",
		Model3D.age_side_alpha(2) == 1.0 and Model3D.age_side_alpha(0) == 0.75 and Model3D.age_side_alpha(1) == 0.5
		and Model3D.age_side_alpha(3) == 0.25)
	for name in ["FLYMEC01", "LAZLEGER", "BAR", "VAISSEAU", "TUNNEL"]:
		var m := Model3D.load_model(name + ".3D")
		var got := _codes(m.build_mesh_v5("all"))
		var want := _expected_codes(m)
		var hist := {}
		for c in got:
			hist[c] = int(hist.get(c, 0)) + 1
		_check("%s: each triangle carries its face's code (%d triangles, codes %s)" % [name, got.size(), hist],
			got.size() > 0 and got == want)
	var sh: Shader = load("res://shaders/age_palette_flat.gdshader")
	var code := sh.code
	_check("age_palette_flat.gdshader: `sidedness` on by default, discards by FRONT_FACING and the code (flag 0 = front)",
		code.contains("uniform bool sidedness = true") and code.contains("(side_code == 1) != FRONT_FACING")
		and code.contains("side_code == 3"))
	_check("no half-bright back faces in AGE (both passes pass flag << 8 | colour, 2B22:1197 / 15A2)",
		not code.contains("0x80") and not code.contains("back["))
	var lit: Shader = load("res://shaders/age_palette.gdshader")
	_check("the remake look's lit shader is untouched (the art and lit models stay double-sided)",
		not lit.code.contains("FRONT_FACING"))


# ------------------------------------------------------------------ the ending's last line

func _monologue_end() -> void:
	for two_d in [true, false]:
		var mono := AgeMonologue.new()
		mono.load_dialogue("A")
		mono.is_2d = two_d
		var r: Dictionary = mono.records.get(900, {})
		var lines: Array = r.get("lines", [])
		var last_text := AgeMonologue._line_text(lines[6]) if lines.size() > 6 else "?"
		mono.say(900, 10000, Vector3.ZERO)
		var shown_at := []
		for i in 2000:   # 140 s of 70 ms ticks: the seven lines take 7 x 6 s in 2D
			mono.advance(70.0)
		shown_at = mono.shown
		if two_d:
			_check("DAG 900 ends with an empty line (all five languages' record: 7 lines + \"\")",
				lines.size() == 8 and AgeMonologue.is_empty_line(lines[7]) and not AgeMonologue.is_empty_line(lines[6]))
			_check("2D (the ending M2_01): the seven lines shown, the last (\"%s\") stays on the box for good (the 2D expiry "
				% last_text + "does not clear, show(\"\") draws nothing; DOSBox step 7)",
				shown_at.size() == 7 and mono.text == last_text and mono.queue.is_empty() and mono.left_ms == 0.0)
		else:
			_check("3D: the same record's strip is cleared at the last line's expiry (0FA4:0C70)", shown_at.size() == 7 and mono.text == "")
	var m2 := AgeMonologue.new()
	m2.load_dialogue("A")
	m2.is_2d = true
	m2.say(500, 10000, Vector3.ZERO)
	for i in 2000:
		m2.advance(70.0)
	_check("2D, a record without the empty line (the arrival's 500): the box clears after its last line (next_line on "
		+ "an empty queue: show(NULL))", m2.text == "" and m2.shown.size() > 0)


# ------------------------------------------------------------------ 3D objects over the backdrops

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


func _ticks(h: AgeRoomHost, n: int) -> void:
	for i in n:
		await h.runtime.step()
	await get_tree().process_frame


func _bands() -> void:
	var want := {"M2_01": true, "M3_00": true, "M5_00": true, "M9_00": true,
		"M6_00": false, "M6_01": false, "M6_02": false, "M6_03": false, "M6_04": false}
	var got := {}
	for lv in want:
		got[lv] = AgeRoomHost.wants_band(lv, lv == "M3_00")
	_check("a band for the 2D levels whose world has a model besides NULOS markers and the camera: %s" % got, got == want)

	# M2_01: the transport ship flies into the big ship's bay over the space backdrop
	var h := await _host("M2_01")
	var sh := h.get_node("AgeShell") as AgeShell
	sh.set_mode("classic", false)
	await get_tree().process_frame
	var vp := h.band.get_child(0) as SubViewport
	var ground := h.band_world.get_node_or_null("Ground") as Node3D
	_check("M2_01: a band over the backdrop (transparent, clear-colour background, drawn after the room, no ground plane)",
		h.band != null and h.band_over_backdrop and vp.transparent_bg and h.band.get_index() > h.room.get_index()
		and h._band_env.background_mode == Environment.BG_CLEAR_COLOR and (ground == null or not ground.visible))
	var cam := h.runtime.camera_obj()
	_check("M2_01: the camera is the first id-1 object (index 1, at the origin)",
		cam != null and h.runtime.world.objects.find(cam) == 1 and cam.pos == Vector3.ZERO)
	var r: Rect2 = h.room.band_rect()
	_check("M2_01: the band covers the room's 175 rows (%s)" % r, r.size.y > 0.0
		and absf(r.size.x / r.size.y - 320.0 / 175.0) < 0.02)
	var ship: WorldObj = h.band_world.objects[2]
	var start := ship.pos
	await _ticks(h, 30)
	var mid := ship.pos
	h._process(0.0)
	var on_band := not h.band_camera.is_position_behind(ship.visual.global_position)
	var px := h.band_camera.unproject_position(ship.visual.global_position) if on_band else Vector2(-1, -1)
	_check("M2_01: VAISSEAU flies its sequence (%s -> %s after 30 ticks) and is in the band (%s of %s)" % [start, mid, px, vp.size],
		mid.z > start.z + 300.0 and on_band and Rect2(Vector2.ZERO, Vector2(vp.size)).has_point(px)
		and ship.root.visible and ship.visual.visible)
	await _ticks(h, 120)
	h._process(0.0)
	var far := _far_of(ship.visual)
	_check("M2_01: at the bay (z %d, depth - radius > 10000 x 12 >> 4 = 7500) the ship gets the interlaced far fill"
		% int(ship.pos.z), ship.pos.z > 7600.0 and far == 1.0)
	_check("M2_01: the classic band uses the room CLT's flat palette material with the row grid (175 rows)",
		ship.visual.material_override == h.band_palette.material(false)
		and float(h.band_palette.material(false).get_shader_parameter("classic_rows")) == 175.0)
	sh.set_mode("modern", false)
	await get_tree().process_frame
	await get_tree().process_frame
	var detail := ship.visual.get_node_or_null("Detail") as Node3D
	_check("M2_01 remake look: the remade VAISSEAU art drawn, the lit material, far flags cleared, still no ground",
		detail != null and detail.visible and ship.visual.material_override == h.band_palette.material(true)
		and _far_of(ship.visual) == 0.0 and (ground == null or not ground.visible))
	h.queue_free()
	await get_tree().process_frame

	# M5_00: the ship's crossing over the map
	h = await _host("M5_00")
	(h.get_node("AgeShell") as AgeShell).set_mode("classic", false)
	await _ticks(h, 60)
	h._process(0.0)
	ship = h.band_world.objects[2]
	on_band = not h.band_camera.is_position_behind(ship.visual.global_position)
	px = h.band_camera.unproject_position(ship.visual.global_position) if on_band else Vector2(-1, -1)
	vp = h.band.get_child(0) as SubViewport
	_check("M5_00: VAISSEAU crosses the map over the backdrop (at %s, on the band %s of %s)" % [ship.pos, px, vp.size],
		h.band_over_backdrop and on_band and Rect2(Vector2.ZERO, Vector2(vp.size)).has_point(px) and ship.visual.visible)
	h.queue_free()
	await get_tree().process_frame

	# M9_00: the camera (the first id-1 object, x -14336) is out of the ship's view range: nothing drawn (DOSBox)
	h = await _host("M9_00")
	(h.get_node("AgeShell") as AgeShell).set_mode("classic", false)
	await get_tree().process_frame
	h._process(0.0)
	var vis := []
	for wo in h.band_world.objects:
		if wo.visual and wo.visual.is_visible_in_tree():
			vis.append(wo.model_name)
	_check("M9_00: VAISSEAU and VEHIC01 lie > view range + radius from the camera: culled, nothing drawn (%s)" % [vis],
		h.band != null and vis.is_empty())
	h.queue_free()
	await get_tree().process_frame

	# M3_00: the arrival's band now culls by view range (1400) and stripes far objects, as a 3D level
	h = await _host("M3_00")
	(h.get_node("AgeShell") as AgeShell).set_mode("classic", false)
	await get_tree().process_frame
	h._process(0.0)
	cam = h.runtime.camera_obj()
	var vr := int(h.band_world.data.header.view_range)
	var bad := []
	var culled := 0
	for wo in h.band_world.objects:
		if wo.visual == null or wo.model == null or wo.model_name.begins_with("NULOS"):
			continue
		var rad := wo.model.radius()
		var inside := absf(wo.pos.x - cam.pos.x) < vr + rad and absf(wo.pos.z - cam.pos.z) < vr + rad
		if not inside:
			culled += 1
		if wo.visual.visible != inside:
			bad.append(wo.model_name)
	_check("M3_00 classic: objects drawn iff |dx|, |dz| < view range %d + radius from the camera (%d culled at the "
		% [vr, culled] + "first key, as DOSBox's empty first frame; wrong: %s)" % [bad], culled > 0 and bad.is_empty())
	(h.get_node("AgeShell") as AgeShell).set_mode("modern", false)
	await get_tree().process_frame
	await get_tree().process_frame
	var all_vis := true
	for wo in h.band_world.objects:
		if wo.visual and wo.model and not wo.model_name.begins_with("NULOS") and not wo.visual.visible:
			all_vis = false
	_check("M3_00 remake look: no culling (everything drawn)", all_vis)
	h.queue_free()
	await get_tree().process_frame

	# M6_00: no band (only NULOS markers, item placeholders and the hidden FORMEC)
	h = await _host("M6_00")
	_check("M6_00: no 3D band", h.band == null)
	h.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------------ the ending: no timed menu, a click opens it

func _ending_shell() -> void:
	var h := await _host("M2_01")
	var sh := h.get_node("AgeShell") as AgeShell
	sh.end_input_in_tests = true
	_check("M2_01: the shell knows the game has ended, with no menu timer (the original waits for the player)",
		sh.ended and sh._death_t <= 0.0 and not sh.menu.visible)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	var used := sh.end_input(esc)
	_check("M2_01, the lines still playing: Esc is swallowed and opens nothing (the original flushes the keys, 21A9:0E9B)",
		used and not sh.menu.visible and sh.end_menu_opens == 0 and not sh.end_lines_done())
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	sh.end_input(click)
	_check("M2_01: a click opens the ending menu at any time (0357:0E90: a mouse button -> the game menu 0FA4:00E2)",
		sh.menu.visible and sh.end_menu_opens == 1)
	sh.menu.close()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("M2_01: closed, the menu does not come back by itself", not sh.menu.visible)
	for i in 2000:
		h.runtime.monologue.advance(70.0)
	_check("M2_01: after the lines the last one stays (\"%s\") and the box still shows it" % h.runtime.monologue.text,
		sh.end_lines_done() and h.runtime.monologue.text != "" and sh.message == h.runtime.monologue.text)
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	sh.end_input(enter)
	_check("M2_01: once the lines are over, Enter (or Esc, Space, a pad button) opens the ending menu too (remake addition)",
		sh.menu.visible and sh.end_menu_opens == 2)
	sh.menu.close()
	h.queue_free()
	await get_tree().process_frame


static func _far_of(gi: GeometryInstance3D) -> float:
	var v = gi.get_instance_shader_parameter("far_interlace")
	return float(v) if v != null else 0.0
