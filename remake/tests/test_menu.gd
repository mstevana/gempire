extends Node
## Pause menu: "New game" and "Load" (slot picker, quick slot) reload the scene from inside the menu without errors and leave
## the game unpaused. Run: godot --headless --path . res://tests/test_menu.tscn

var failures := 0
var checks := 0
const SkyArt := preload("res://scripts/art/sky_art.gd")
## A script error that aborts part of the suite runs fewer checks: that fails too.
const MIN_CHECKS := 98  # + 4 GE DOSBox check step 5 (MURINVIS diamond interlace, aim axis, F2 view range pair, projectile radar trails); + 6 GE DOSBox check step 4 (interlace, sight, detector refresh); + 7 DOSBox check step 3 (GE classic look); + 3 sky / horizon (_sky_horizon, classic look); + 4 classic cockpit pointer / palette fade


func _ready() -> void:
	# saves and settings live in this run's private user folder (UserPaths), never the player's own
	await get_tree().process_frame
	await _check_button("menu_new_game")
	_check("quick save written", _is_main(get_tree().current_scene) and SaveGame.write(get_tree().current_scene, SaveGame.QUICK_SLOT))
	await _check_button("menu_load")
	await _dead_save()
	await _qol()
	await _debug_menu()
	await _hud_help_and_log()
	await _keys_screen()
	await _pad_menus()
	await _planet_switch()
	await _cockpit_buttons()
	await _classic_look()
	await _ground_detail()
	await _classic_talk()
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	Music.quit(failures)


func _check_button(key: String) -> void:
	# the game runs beside this node (a scene change would free the test)
	var cur := get_tree().current_scene
	if cur != self and cur != null:
		cur.queue_free()
	var inst: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(inst)
	get_tree().current_scene = inst
	await _frames(10)
	var main := get_tree().current_scene
	if not _is_main(main):
		_check("%s: main scene loaded" % key, false)
		return
	main.menu.open()
	var old := main
	main.menu._buttons[key].pressed.emit()
	if key == "menu_load":
		# the slot picker opens; its first slot is the quick slot, the autosaves come last
		await _frames(2)
		var slots: Array = main.menu._slot_box.get_children().filter(func(c): return c is Button)
		# (counted from the labels: another suite running in parallel may rotate the autosave files meanwhile)
		var autos := slots.filter(func(b): return b.text.begins_with(I18n.ui("menu_slot_auto") + " ")).size()
		_check("menu_load: slot picker lists quick + 8 slots + %d autosaves + back (%d), quick enabled" % [autos, slots.size()],
			main.menu._slot_box.visible and slots.size() == 10 + autos and autos <= SaveGame.AUTO_SLOTS and not slots[0].disabled)
		slots[0].pressed.emit()
	# (remake QoL) in play, New game and loading ask first
	_check("%s: asks for confirmation in play" % key, main.menu.is_confirming())
	main.menu._answer(true)
	await _frames(10)
	var now := get_tree().current_scene
	_check("%s: scene reloaded" % key, now != null and is_instance_valid(now) and now != old)
	# a new game plays the intro with the world paused (N5): then only the intro may hold the pause
	var intro: bool = now != null and is_instance_valid(now) and now.get_children().any(func(c): return c is IntroAnim)
	_check("%s: game unpaused%s" % [key, " (world waits under the intro)" if intro else ""], not get_tree().paused or intro)
	_check("%s: menu hidden" % key, now != null and now.menu != null and not now.menu.visible)


## Save is greyed out while dead (0C0D:1E8B).
func _dead_save() -> void:
	var main := get_tree().current_scene
	if not _is_main(main):
		return
	main._dead = true
	main.menu.open()
	_check("Save disabled while dead", main.menu._buttons["menu_save"].disabled and not main.save_game(3))
	main.menu.close()
	main._dead = false


## C+A+I debug menu: hidden until unlocked, then the five cheats work.
func _debug_menu() -> void:
	var main := get_tree().current_scene
	if not _is_main(main):
		return
	main.menu.open()
	var hidden_before: bool = not main.menu._buttons["menu_debug"].visible
	main.menu.close()
	await main.debug_tools._unlock()
	main.menu.open()
	var shown: bool = main.menu._buttons["menu_debug"].visible
	var life: bool = main.debug_tools.toggle(0) and main.stats.godmode
	var noclip: bool = main.debug_tools.toggle(3) and main.player.collision_mask == WorldLoader.GROUND_LAYER
	main.debug_tools.toggle(2)
	main.debug_tools.toggle(2)
	main.debug_tools.toggle(3)
	main.debug_tools.toggle(0)
	# "all objects": every class 0..9 item owned, its world copy hidden
	var ones: Array = GameState.items.filter(func(it): return int(it.holder) < 10 and not it.spare \
		and int(it.in_inventory) == 0 and int(it.world_obj) > 0)
	main.debug_tools.toggle(1)
	var left := ones.filter(func(it): return int(it.in_inventory) == 0 or not main.world.objects[int(it.world_obj)].hidden)
	_check("debug all objects: %d items owned, %d world copies left" % [ones.size(), left.size()], ones.size() > 0 and left.is_empty())
	main.menu.close()
	_check("debug menu: hidden %s, shown after C+A+I %s, unlimited life %s, no collision %s, restored %s" % [
			hidden_before, shown, life, noclip, main.player.collision_mask == 1 and not main.stats.godmode],
		hidden_before and shown and life and noclip and main.player.collision_mask == 1 and not main.stats.godmode)


## Esc menu -> Keys: every rebindable action is listed with its key and an explanation.
func _keys_screen() -> void:
	var main := get_tree().current_scene
	if not _is_main(main):
		return
	main.menu.open()
	main.menu._buttons["menu_keys"].pressed.emit()
	await _frames(2)
	var ks: KeysScreen = null
	for c in main.menu.get_children():
		if c is KeysScreen:
			ks = c
	var listed := []
	for g in KeysScreen.GROUPS:
		listed.append_array(g[1])
	var missing: Array = Controls.REBINDABLE.filter(func(a): return a not in listed)
	var undescribed: Array = listed.filter(func(a): return I18n.ui("actdesc_" + a) == "actdesc_" + a)
	_check("Keys screen opens, lists every action (%s missing), all explained (%s)" % [missing, undescribed],
		ks != null and missing.is_empty() and undescribed.is_empty())
	if ks:
		ks.close()
	main.menu.close()


## Planet switch race: two planet changes in one session with the outgoing scene still in the tree for a
## frame (queue_free before and after adding the new one). The new scene's _ready tears the old one down,
## so its combat / NPC AI / animals / VMs never tick against the new planet's tables.
func _planet_switch() -> void:
	for step in [[2, true], [4, false]]:
		var old := get_tree().current_scene
		if step[1] and old != self and old != null:
			old.queue_free()  # freed at frame end: it would otherwise run one more frame
		var main: Node = load("res://scenes/main.tscn").instantiate()
		main.planet = step[0]
		get_tree().root.add_child(main)
		get_tree().current_scene = main
		var stopped := true
		if _is_main(old):
			stopped = old.torn_down and not old.can_process() and not old.combat.can_process() \
				and not old.npc_ai.can_process() and not old.animals.can_process() and not old.vm.can_process() \
				and not old.actors.can_process() and not old.hud.can_process() and not old.player.can_process()
		if not step[1] and old != self and old != null:
			old.queue_free()
		await _frames(3)
		await get_tree().physics_frame
		_check("planet switch to %d: old scene stopped (%s), gone (%s), new scene running (%s)" % [step[0], stopped,
				not is_instance_valid(old), main.can_process()],
			stopped and not is_instance_valid(old) and is_instance_valid(main) and main.can_process()
			and GameState.planet == step[0])


## View-range keys (the original's Ctrl+O range arrows) and the classic cockpit's clickable buttons
## (HELP.RXY regions, .HLP tooltips).
func _cockpit_buttons() -> void:
	var cfg_path := ViewRange.SETTINGS
	var cur := get_tree().current_scene
	if cur != self and cur != null:
		cur.queue_free()
		await _frames(2)  # gone before planet 2's tables replace planet 1's
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.planet = 2  # no new-game intro (it takes the controls away)
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await _frames(10)
	var header := int(main.loader.data.header.get("view_range", 225))
	# keys: +2 / -2, constant mode, clamped to 30..999, saved
	ViewRange.set_constant(header)
	for up in [true, true, false]:
		var ev := InputEventAction.new()
		ev.action = "view_range_up" if up else "view_range_down"
		ev.pressed = true
		Input.parse_input_event(ev)
		await _frames(1)
	_check("view range keys (planet %d): %d -> %d, constant mode (%s), message '%s'" % [main.planet, header, ViewRange.current, not ViewRange.optimal,
		main.hud.current_message()], ViewRange.current == header + 2 and not ViewRange.optimal
		and main.hud.current_message().contains(str(header + 2)))
	ViewRange.set_constant(ViewRange.MIN + 1)
	main.step_view_range(false)
	main.step_view_range(false)
	var lo: int = ViewRange.current
	ViewRange.set_constant(ViewRange.MAX - 1)
	main.step_view_range(true, true)
	var hi: int = ViewRange.current
	var cfg := ConfigFile.new()
	cfg.load(cfg_path)
	_check("view range clamps to %d..%d (%d, %d), saved (%s, optimal %s)" % [ViewRange.MIN, ViewRange.MAX, lo, hi,
		cfg.get_value("display", "view_range"), cfg.get_value("display", "view_optimal")],
		lo == ViewRange.MIN and hi == ViewRange.MAX and int(cfg.get_value("display", "view_range", 0)) == ViewRange.MAX
		and cfg.get_value("display", "view_optimal", true) == false)
	# "Optimal mode" (1B7D:21BE): climbs by 30 (+30 again on fast frames) up to 2000, drops on slow frames
	ViewRange.current = 225
	ViewRange.set_optimal(true)
	ViewRange.frame(16.0, false)
	var fast: int = ViewRange.current
	ViewRange.frame(2000.0, false)
	var slow: int = ViewRange.current
	for i in 100:
		ViewRange.frame(16.0, false)
	_check("optimal mode: 225 -> %d fast, %d slow, max %d" % [fast, slow, ViewRange.current],
		fast == 285 and slow == 255 and ViewRange.current == ViewRange.OPT_MAX)
	# the NPC/animal/sound consumers read it
	var far: WorldObj = null
	var me := WorldLoader.to_original(main.player.global_position)
	for wo in main.world.objects:
		if not wo.hidden and not wo.in_store and absf(wo.pos.x - me.x) > 400 and absf(wo.pos.x - me.x) < 900 				and absf(wo.pos.z - me.z) < 300 and main.rooms.drawn(wo, main.player_room):
			far = wo
			break
	var drawn_far: bool = far != null and main.is_drawn(far)
	ViewRange.set_constant(ViewRange.MIN)
	_check("is_drawn follows the view range (at 2000: %s, at 30: %s)" % [drawn_far, far != null and main.is_drawn(far)],
		far != null and drawn_far and not main.is_drawn(far))

	# classic cockpit: pointer mode, tooltip from EMPIRE%c.HLP, a click does the key's action
	var ck: Cockpit = main.hud.cockpit
	ck.set_mode(Cockpit.Mode.CLASSIC)
	await _frames(2)
	ck.set_pointer(true)
	var rs: Array = ck.hotspots()
	var labels := Cockpit.help_labels()
	var zoom0: int = main.hud.radar.zoom
	var tip := ck.hotspot_text(Cockpit.HOTSPOT_ACTIONS.find("radar_zoom_in"))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = rs[11].get_center()
	ck._input(click)
	await _frames(2)
	_check("cockpit: pointer mode on, 22 regions, region 11 at its centre (%d), tooltip '%s'" % [ck.hotspot_at(rs[11].get_center()), tip],
		ck.pointer and rs.size() == 22 and labels.size() == 22 and labels.all(func(t): return t != "")
		and ck.hotspot_at(rs[11].get_center()) == 11 and tip.begins_with(labels[11]) and tip.contains(Controls.key_label("radar_zoom_in")))
	_check("cockpit: clicking radar + zooms the radar in (%d -> %d)" % [zoom0, main.hud.radar.zoom], main.hud.radar.zoom > zoom0)
	click.position = rs[21].get_center()
	ck._input(click)
	_check("cockpit: a click in the windscreen goes back to mouse look", not ck.pointer)
	ck.set_mode(Cockpit.Mode.MODERN)
	_remade_set()


## The remade cockpit's 3D set (RemadeScene): one mesh, every surface with a material, and no vertex inside the
## windscreen (RemadeCockpit.VIEW) except the corner pillars and the camera pod that were always there.
func _remade_set() -> void:
	var rs := RemadeScene.new()
	rs.build(1)
	var mesh: ArrayMesh = (rs.get_node("Set") as MeshInstance3D).mesh
	var inside := 0
	var mats := true
	for s in mesh.get_surface_count():
		mats = mats and mesh.surface_get_material(s) != null
		for v: Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			var d := -v.z
			if d < 0.01:
				continue
			var p := Vector2(v.x / (d * rs.T), -v.y / (d * rs.T))
			if RemadeCockpit.VIEW.grow(-0.01).has_point(p) and not (absf(p.x) > 1.6 and p.y > -0.1) 					and not (absf(p.x) < 0.12 and p.y < -0.68):
				inside += 1
	_check("remade cockpit set: %d surfaces with materials, %d vertices in the windscreen" % [mesh.get_surface_count(), inside],
		mesh.get_surface_count() >= 8 and mats and inside == 0)
	rs.free()


## Sky / horizon pass (2026-10-03, SkyArt / HorizonArt): in the remake look the planet sky is the alien sky (also
## the ambient / reflection source) and the horizon ranges stand far outside the play area, draw-only (no physics
## body: no collision, picking or radar); the shader warm-up compiles both (sky viewport + horizon material).
func _sky_horizon(main: Node, horizon: Node3D) -> void:
	var env: Environment = main._world_env.environment
	var bodies := horizon.find_children("*", "CollisionObject3D", true, false) if horizon else []
	var meshes := horizon.find_children("*", "MeshInstance3D", true, false) if horizon else []
	var bounds: Rect2 = main.loader.bounds
	var r := bounds.size.length() * 0.5 * Model3D.unit_scale
	var near: float = horizon.get_meta("inner_radius", 0.0) if horizon else 0.0
	_check("sky / horizon: alien sky on the remake Environment (ambient + reflections from it), %d horizon meshes, none with a body, nearest at %.0f m > play radius %.0f m" % [meshes.size(), near, r],
		horizon != null and horizon.visible and env.sky.sky_material.shader == SkyArt.SHADER
		and env.ambient_light_source == Environment.AMBIENT_SOURCE_SKY and env.reflected_light_source == Environment.REFLECTION_SOURCE_SKY
		and meshes.size() > 30 and bodies.is_empty() and near > r)
	var sw := ShaderWarmup.run(main)
	for i in 4:
		await get_tree().process_frame
	var sky_vp := sw.find_child("SkyWarmup", true, false) as SubViewport if sw else null
	var hz := sw.find_child("HorizonWarmup", true, false) as MeshInstance3D if sw else null
	_check("sky / horizon: the shader warm-up draws the realistic sky (own viewport) and the horizon material",
		sky_vp != null and sky_vp.find_children("*", "WorldEnvironment", true, false)[0].environment == main.environment
		and hz != null and hz.material_override == main._env_art.horizon_material)
	if sw:
		sw.queue_free()
	await get_tree().process_frame


## Classic cockpit = the original look (user request 2026-10-02, main.set_classic_look / ClassicModels): the art
## replacements hide and their original blockouts show (layer 1, EGA material), FX looks go on the blockout,
## remake overlays and the realistic sky go; roots created meanwhile follow; switching back restores everything.
func _classic_look() -> void:
	var main := get_tree().current_scene
	if not _is_main(main):
		_check("classic look: main scene", false)
		return
	var ck: Cockpit = main.hud.cockpit
	var roots := ClassicModels.roots_under(main).filter(func(r): return r.get_viewport() == main.get_viewport())
	var morph := roots.filter(func(r): return r.has_method("set_morph"))
	var pods := roots.filter(func(r): return r.name.begins_with("FORMEC01"))
	var realistic_env: Environment = main._world_env.environment
	var art_ok := func(r: Node) -> bool:
		var d := r.get_node_or_null("Detail") as Node3D
		return not ClassicModels.shown(r) and (r.layers == 0 or (r.has_method("set_morph") and r._blockout)) 			and (d == null or d.visible or r.has_method("set_morph") and r._blockout)
	var classic_ok := func(r: Node) -> bool:
		var d := r.get_node_or_null("Detail") as Node3D
		return ClassicModels.shown(r) and r.layers == 1 and r.material_override != null and (d == null or not d.visible)
	_check("classic look: %d art roots (%d morph rigs, %d pods) drawn as art in the modern HUD" % [roots.size(), morph.size(), pods.size()],
		roots.size() > 50 and morph.size() > 0 and pods.size() > 0 and roots.all(art_ok) and not ClassicModels.active)
	# an FX outline on an art object, then F2 to the classic cockpit
	var fx_obj: WorldObj = null
	for wo in main.loader.objects:
		if wo.visual and wo.visual.has_meta("art_replacement") and not wo.visual.has_method("set_morph") and wo.fx == 0:
			fx_obj = wo
			break
	fx_obj.fx = 1 << 12
	main.apply_fx(fx_obj)
	var remake_range := ViewRange.current
	ck.set_mode(Cockpit.Mode.CLASSIC)
	await _frames(1)
	# F2's own view range pair (GE DOSBox check step 5, user decision): Optimal from the switch on
	var f2_optimal := ViewRange.classic and ViewRange.optimal
	ViewRange.frame(16.0, false)
	var f2_climbs := ViewRange.current > remake_range
	var vr_fixed := ViewRange.fixed
	ViewRange.fixed = true  # the classic checks below set the range themselves
	var bad := roots.filter(func(r): return not classic_ok.call(r))
	var overlays: Array = main._remake_overlays.filter(func(n): return n != null)
	_check("classic look: every art root shows its original model (%d wrong: %s)" % [bad.size(), bad.slice(0, 3)],
		ClassicModels.active and bad.is_empty())
	# anti-aliasing (README "Anti-aliasing"): F2 draws the original's pixels without any, whatever the setting
	var vp0 := main.get_viewport()
	_check("classic look: no anti-aliasing (classic_look %s, MSAA %d, screen-space %d, TAA %s; setting %s)" % [
			Display.classic_look, vp0.msaa_3d, vp0.screen_space_aa, vp0.use_taa, Display.AA_KEYS[Display.aa_mode]],
		Display.classic_look and vp0.msaa_3d == Viewport.MSAA_DISABLED
		and vp0.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED and not vp0.use_taa)
	_check("classic look: FX outline on the blockout root (%s), remake overlays hidden (%d), flat sky, no damage arcs" % [fx_obj.model_name, overlays.size()],
		fx_obj.visual.material_overlay != null and overlays.size() == 4 and overlays.all(func(n): return not n.visible)
		and main._world_env.environment != realistic_env and not main.hud.damage_dir.visible)
	# roots created while classic (an egg, a pod) start as original models; the talking head is the morph head
	var late := Model3D.instantiate("OEUF.3D")
	main.add_child(late)
	var late_pod := Model3D.instantiate("FORMEC01.3D")
	main.add_child(late_pod)
	var th := TalkingHead.new()
	main.add_child(th)
	var th_env := Environment.new()
	var remake_bg := th_env.background_color
	th_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	th.environment = th_env
	th.set_head(main.dialogue_db.head_for(int(GameState.npcs.values()[0].npc_type)))
	await _frames(2)
	_check("classic look: an egg and a pod added meanwhile show the original model; the talking head is the morph head",
		classic_ok.call(late) and classic_ok.call(late_pod) and not th.is_art())
	# the original head's colours: conversation palette DS:08A8 (17E4:292B), flat, unlit, black backdrop
	var head_mat := th._mesh_instance.material_override as ShaderMaterial
	var skin: Color = ClassicModels.dialogue_colour(15)
	_check("classic look: talking head in the conversation palette (unlit, both sides alike), black backdrop, linear tone map",
		th.is_classic() and head_mat == ClassicModels.dialogue_material() and head_mat.shader.code.contains("unshaded")
		and skin.r8 == 255 and skin.g8 == 215 and skin.b8 == 178 and ClassicModels.dialogue_colour(7) == Color.WHITE
		and head_mat.get_shader_parameter("front") == head_mat.get_shader_parameter("back")
		and th_env.background_color == Color.BLACK and th_env.tonemap_mode == Environment.TONE_MAPPER_LINEAR)
	await _classic_dosbox_ge(main, ck)
	await _classic_dosbox_ge4(main, ck)
	await _classic_dosbox_ge5(main, ck)
	await _classic_ground_dots(main)
	await _classic_horizon(main)
	var horizon: Node3D = main._env_art.get("backdrop_node")
	_check("classic look: the alien sky and the horizon ranges are gone (original flat sky, horizon root hidden)",
		horizon != null and not horizon.visible and main._world_env.environment.sky.sky_material.shader != SkyArt.SHADER)
	ViewRange.fixed = vr_fixed
	ck.set_mode(Cockpit.Mode.MODERN)
	await _frames(2)
	var rsub: SubViewport = ck.remade._sub if ck.remade else null
	_check("classic look off: anti-aliasing back (MSAA %d for %s); the remade cockpit set's view registered (%s: MSAA %d, FXAA %s)" % [
			vp0.msaa_3d, Display.AA_KEYS[Display.aa_mode], rsub != null and rsub.is_in_group(Display.AA_GROUP),
			rsub.msaa_3d if rsub else -1, rsub.screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA if rsub else false],
		not Display.classic_look and Display.aa_mode == Display.AA_DEFAULT and vp0.msaa_3d == Viewport.MSAA_4X
		and (rsub == null or (rsub.is_in_group(Display.AA_GROUP) and rsub.msaa_3d == Viewport.MSAA_4X
			and rsub.screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA)))
	_check("view range per look: F2 switched to its Optimal pair (%s, climbing %s), back in the modern HUD the remake's pair again (range %d, was %d)" % [
		f2_optimal, f2_climbs, ViewRange.current, remake_range],
		f2_optimal and f2_climbs and not ViewRange.classic and ViewRange.current == remake_range)
	_check("classic look off: the draw limit is lifted (no object culled), no far-object interlace flag left, no row grid",
		main.loader.objects.all(func(wo): return not wo.lod_culled) and main._far_state.is_empty()
		and float(ClassicModels.material().get_shader_parameter("classic_rows")) == 0.0)
	bad = roots.filter(func(r): return not art_ok.call(r))
	var detail := fx_obj.visual.get_node("Detail") as GeometryInstance3D
	_check("classic look off: art back on every root (%d wrong), late ones too, talking head art (%s), its backdrop back" % [bad.size(), th.is_art()],
		bad.is_empty() and art_ok.call(late) and art_ok.call(late_pod) and th.is_art() and not ClassicModels.active
		and not th.is_classic() and th_env.background_color == remake_bg and th_env.tonemap_mode == Environment.TONE_MAPPER_FILMIC)
	_check("classic look off: outline back on the Detail, not the root, overlays and sky back, damage arcs on",
		fx_obj.visual.material_overlay == null and detail.material_overlay != null and fx_obj.visual.material_override == null
		and overlays.all(func(n): return n.visible) and main._world_env.environment == realistic_env and main.hud.damage_dir.visible)
	await _sky_horizon(main, horizon)
	fx_obj.fx = 0
	main.apply_fx(fx_obj)
	for n in [late, late_pod, th]:
		n.queue_free()


## DOSBox check step 3 (GE, 2026-10-04; README "GE DOSBox check"): the classic look's sidedness (the original's
## facing test is Godot's back face), the per-model draw limit, the cockpit frame colours, meters, compass and
## control screen as EMPIRE.EXE draws them.
func _classic_dosbox_ge(main: Node, ck: Cockpit) -> void:
	# face flags: OBELISQU / MAIMAIRE double-sided (2), FORMEC01 one-sided (1); UV2.x = flag + 1 in the mesh
	var ob := Model3D.load_model("OBELISQU.3D")
	var fm := Model3D.load_model("FORMEC01.3D")
	var mesh := ob.build_mesh()
	var uv2: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var code: String = ClassicModels.material().shader.code
	_check("classic sidedness: face flags read (OBELISQU %s, FORMEC01 %s), UV2 = flag + 1 (%s), shader: pass 1 = FRONT_FACING half-bright, flag 3 never" % [
		Array(ob.face_flags), Array(fm.face_flags).slice(0, 3), uv2[0] if uv2.size() else null],
		Array(ob.face_flags).all(func(f): return f == 2) and Array(fm.face_flags).all(func(f): return f == 1)
		and uv2.size() > 0 and uv2[0].x == 3.0 and code.contains("ALBEDO = back[idx]") and code.contains("discard"))
	# the draw limit (.3D word 7, Less View): an object is culled when |dx| or |dz| from the camera reaches its
	# limit (e.g. OBELISQU 200, FILASER 300; MAISON 20000; -1 = none), the drawing only (the collision stays)
	await _frames(2)
	var me = main.player_obj()
	var cam: Camera3D = main.player.camera
	var c := WorldLoader.to_original(cam.global_position)
	var wrong := []
	var culled := 0
	for wo in main.loader.objects:
		if wo == me or wo.model == null or wo.root == null:
			continue
		var lim: int = wo.model.header[7] & 0xFFFF
		var want := lim != 0xFFFF and (absf(wo.pos.x - c.x) >= lim or absf(wo.pos.z - c.z) >= lim)
		if want and not wo.lod_culled or (lim == 0xFFFF and wo.lod_culled) or (wo.lod_culled and wo.root.visible):
			wrong.append(wo.model_name)
		culled += int(wo.lod_culled)
	_check("classic draw limit: %d objects culled (drawing only) by their .3D word 7 on planet %d, %d wrong %s" % [
		culled, main.planet, wrong.size(), wrong.slice(0, 4)], culled > 0 and wrong.is_empty() and me != null and not me.lod_culled)
	# meters / compass: the original's ramps and strings (20C2:0BB7, 1B7D:18B6..195F, 20C2:1539)
	var cc: ClassicCockpit = ck.classic
	var codes := func(d): return Array(ClassicCockpit.compass_codes(d))
	_check("classic compass: 'N 090 S' at 90 (DOSBox), 'E 108SE', 'S 198SW', 'W 000 E', 'N 006NE'; heading rounds",
		codes.call(90) == [0x9C, 0x20, 0x30, 0x39, 0x30, 0x20, 0x9A] and codes.call(108) == [0x9B, 0x20, 0x31, 0x30, 0x38, 0x9A, 0x9B]
		and codes.call(198) == [0x9A, 0x20, 0x31, 0x39, 0x38, 0x9A, 0x99] and codes.call(0) == [0x99, 0x20, 0x30, 0x30, 0x30, 0x20, 0x9B]
		and codes.call(6) == [0x9C, 0x20, 0x30, 0x30, 0x36, 0x9C, 0x9B] and codes.call(359)[5] == 0x20)
	_check("classic meters: heat E-ramp (row 189 red, 182 ffdbdb), oxygen D-ramp (188 red, 187 ff1400), charge F-ramp, energy 0 1 2 3 2 1",
		ClassicCockpit.RAMP_E[15] == ClassicCockpit.vga(63, 0, 0) and ClassicCockpit.RAMP_E[(182 - 170) * 15 / 19].to_html(false) == "ffdbdb"
		and ClassicCockpit.RAMP_D[(188 - 169) * 15 / 19] == ClassicCockpit.vga(63, 0, 0)
		and ClassicCockpit.RAMP_D[(187 - 169) * 15 / 19].to_html(false) == "ff1400"
		and ClassicCockpit.ramp_f(15).to_html(false) == "f30000" and ClassicCockpit.ramp_f(0).to_html(false) == "00f300"
		and ClassicCockpit.energy_colour(3, false).to_html(false) == "9e0000" and ClassicCockpit.energy_colour(7, false).to_html(false) == "df0000")
	# the frame texture is not multiplied twice (cockpit_pixel.gdshader: COLOR already holds the default read)
	var px_code: String = (cc.material as ShaderMaterial).shader.code
	_check("classic frame: textured draws = modulate x the sharp sample (not the default read squared)",
		px_code.contains("COLOR = modulate * texture"))
	# control screen: the current hand's item model, red while armed; empty hand = blue only
	var prev: String = main._current_hand
	main._current_hand = "weapon"
	await _frames(2)
	var shown_name: String = cc._hand_name
	main._current_hand = "tool" if GameState.hand.tool < 0 else prev
	await _frames(2)
	_check("classic control screen: the weapon hand's model shown (%s), an empty tool hand shows nothing" % shown_name,
		(GameState.hand.weapon < 0 or shown_name != "") and (GameState.hand.tool >= 0 or cc._hand_name == ""))
	main._current_hand = prev


## GE DOSBox check step 4 (README "GE DOSBox check step 4"): the far-object interlace (2701:058B..05A0: depth - R >
## range x [0x128C] 12 >> 4, odd view rows), the steer-mode sight (1B7D:1E68..1F1D) instead of a crosshair, and
## the detector panel's refresh rules (2243:03F7..05D3, 0E22..0E7B) with the VGA colours.
func _classic_dosbox_ge4(main: Node, ck: Cockpit) -> void:
	var saved_range := ViewRange.current
	ViewRange.current = 225
	await _frames(2)
	main._classic_frame()
	var cam: Camera3D = main.player.camera
	var c := WorldLoader.to_original(cam.global_position)
	var fwd := WorldLoader.to_original(cam.global_position - cam.global_basis.z) - c
	fwd.y = 0.0
	fwd = fwd.normalized()
	var wrong := []
	var far := 0
	var near := 0
	for wo in main.loader.objects:
		var gi := wo.visual as GeometryInstance3D
		if gi == null or not gi.is_visible_in_tree():
			continue
		var d: Vector3 = wo.pos - c
		var want := int(d.x * fwd.x + d.z * fwd.z) - int(main._radius(wo)) > 168
		var v = gi.get_instance_shader_parameter("far_interlace")
		if want != (v != null and float(v) > 0.5):
			wrong.append(wo.model_name)
		far += int(want)
		near += int(not want)
	_check("far interlace: threshold 225 x 12 >> 4 = %d; %d objects flagged, %d not, %d wrong %s" % [
		main.far_threshold(), far, near, wrong.size(), wrong.slice(0, 3)],
		main.far_threshold() == 168 and far > 0 and near > 0 and wrong.is_empty())
	var mat := ClassicModels.material()
	var rows := float(mat.get_shader_parameter("classic_rows"))
	var row0 := float(mat.get_shader_parameter("classic_row0"))
	var view: Rect2 = ck.view_rect()
	var vp := main.get_viewport().get_visible_rect().size
	var top := view.position.y / vp.y * rows + row0
	var bottom := view.end.y / vp.y * rows + row0
	var code: String = mat.shader.code
	_check("far interlace: the row grid puts view row 0 at the windscreen top (%.2f) and 90 at its bottom (%.2f); the shader keeps odd rows, lines never" % [top, bottom],
		rows > 0.0 and absf(top) < 0.01 and absf(bottom - 90.0) < 0.01 and code.contains("instance uniform float far_interlace")
		and code.contains("mod(vrow, 2.0) < 0.5") and code.contains("side != 5"))
	ViewRange.current = saved_range
	main._classic_frame()
	# the sight: 7x7 box at view (157..163, 42..48) = rows 73..79, edges 7 / 15 (sides drawn last), centre dot 6
	var cc: ClassicCockpit = ck.classic
	var was_pointer := ck.pointer
	ck.pointer = false
	var px := {}
	for p in cc.sight_pixels():
		px[Vector2i(p.x, p.y)] = p.z
	ck.pointer = true
	var in_pointer: Array = cc.sight_pixels()
	ck.pointer = was_pointer
	_check("classic sight: 7x7 box rows 73..79 x 157..163 (top / bottom 7, sides 15, dot 6 at 160,76; DOSBox), none in pointer mode",
		px.size() == 25 and px.get(Vector2i(160, 73)) == 7 and px.get(Vector2i(160, 79)) == 7 and px.get(Vector2i(157, 73)) == 15
		and px.get(Vector2i(163, 76)) == 15 and px.get(Vector2i(160, 76)) == 6 and not px.has(Vector2i(160, 80)) and in_pointer.is_empty())
	# detectors: the planet's Radar item (mode 1: ids 149/150..199, flags 24 = shapes "XOR" + black while moving)
	var radar: Radar = main.hud.radar
	var ri := -1
	for i in GameState.items.size():
		if int(GameState.items[i].get("holder", -1)) == 4 and int(GameState.items[i].get("param", -1)) == 1:
			ri = i
			break
	if ri < 0:
		_check("detectors: a Radar item (mode 1) on planet %d" % GameState.planet, false)
		return
	var saved_hand: int = GameState.hand.radar
	var saved_inv = GameState.items[ri].in_inventory
	var saved_param = GameState.items[ri].param
	var saved_zoom := radar.zoom
	GameState.items[ri].in_inventory = 1
	GameState.hand.radar = ri
	radar.zoom = 12
	var f := radar.frame()
	var bg := int(f.bg)
	var counts := {}
	for b in f.pixels:
		counts[b] = int(counts.get(b, 0)) + 1
	_check("detectors: 'XOR' shapes drawn in the plain colour 15 on 8 (VGA, DOSBox planet 2), never 15 ^ 8 (%s)" % [counts],
		bg == 8 and int(counts.get(15, 0)) > 0 and not counts.has(15 ^ 8))
	# flag 16: black (colour 0) while the position or heading changes, drawn again when standing
	cc._radar_head = -1
	cc.radar_tick()
	var still := cc.radar_shown.duplicate()
	var p0: Vector3 = main.player.global_position
	main.player.global_position = p0 + Vector3(1.0, 0, 0)
	cc.radar_tick()
	var moving := cc.radar_shown.duplicate()
	cc.radar_tick()
	var stopped := cc.radar_shown.duplicate()
	main.player.global_position = p0
	_check("detectors: flag 16 = the panel colour 0 while moving, the picture again once standing (2243:0445..04AB)",
		Array(still).any(func(v): return v == 15) and Array(moving).all(func(v): return v == 0) and Array(stopped).any(func(v): return v == 15))
	# flag 1 (animals, 19): redrawn every frame and copied to the screen on alternate rows (242D:067E); flag 4:
	# not cleared first while nothing changed (frame(keep))
	GameState.items[ri].param = 2
	cc.radar_tick()
	cc.radar_shown.fill(9)
	cc._radar_parity = 0
	cc.radar_tick()
	var even_new := true
	var odd_old := true
	for y in 32:
		for x in 48:
			var v := int(cc.radar_shown[y * 48 + x])
			if y % 2 == 0 and v == 9:
				even_new = false
			if y % 2 == 1 and v != 9:
				odd_old = false
	cc.radar_tick()
	var all_new := Array(cc.radar_shown).all(func(v): return v != 9)
	var keep := PackedByteArray()
	keep.resize(48 * 32)
	keep.fill(9)
	var kept: PackedByteArray = radar.frame(radar.mode(), false, keep).pixels
	_check("detectors: flag 1 copies even rows, then odd rows the next frame; flag 4's frame(keep) draws over the old picture",
		even_new and odd_old and all_new and Array(kept).count(9) > 1000 and Array(kept).has(14))
	# GE DOSBox check step 5: the projectile radar (mode 7, flags 31, ids 997 = the projectile pool slots,
	# 1B7D:0AE5): a projectile is a colour-6 dot, its earlier dots stay while standing (trails), turning or
	# moving clears the panel (DOSBox planet 4, the arrival hall: trails of shots from the south)
	GameState.items[ri].param = 7
	cc._radar_head = -1
	cc.radar_tick()
	var me := WorldLoader.to_original(main.player.global_position)
	var combat = main.combat
	combat.fire(me + Vector3(0, 0, 200), Vector3(0, 0, 6), 1, 0, "test")
	var pr: Dictionary = combat.projectiles.back()
	cc.radar_tick()
	cc.radar_tick()  # flag 1: even rows one frame, odd rows the next
	var one := Array(cc.radar_shown).count(6)
	pr.pos = me + Vector3(120, 0, 200)
	combat._place(pr)
	cc.radar_tick()
	cc.radar_tick()
	var two := Array(cc.radar_shown).count(6)
	main.player.global_position = p0 + Vector3(1.0, 0, 0)
	cc.radar_tick()
	var cleared := Array(cc.radar_shown).count(6)
	main.player.global_position = p0
	cc.radar_tick()
	cc.radar_tick()
	cc.radar_tick()
	var again := Array(cc.radar_shown).count(6)
	combat._end(pr)
	_check("step 5: projectile radar: a shot is a colour-6 dot (%d px with the heading tip), its old dot stays while standing (%d px, trail), moving clears it (%d), standing again shows the shot only (%d)" % [
		one, two, cleared, again], one >= 2 and two >= one + 1 and cleared == 0 and again >= 2 and again < two)
	GameState.items[ri].param = saved_param
	GameState.items[ri].in_inventory = saved_inv
	GameState.hand.radar = saved_hand
	radar.zoom = saved_zoom
	cc._radar_head = -1


## Ground detail (user request 2026-10-03, GroundDetail): visual only (no physics body, the flat collision
## ground unchanged), the relief is 0 on every object footprint, no scatter instance near a footprint, on a mover
## lane, on a danger-cordon band or at the start, and the classic look hides it (with the ground plane).
func _ground_detail() -> void:
	var main := get_tree().current_scene
	var gd: GroundDetail = main.loader.get_node_or_null("GroundDetail") if _is_main(main) else null
	if gd == null:
		_check("ground detail: built", false)
		return
	gd.build_all()
	var bodies := gd.find_children("*", "CollisionObject3D", true, false)
	var space: PhysicsDirectSpaceState3D = main.get_viewport().world_3d.direct_space_state
	var hits := 0
	var probes := 0
	for q: Vector2 in (gd.placed["rock"] as PackedVector2Array).slice(0, 40):
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, 3.0, q.y), Vector3(q.x, -1.0, q.y), WorldLoader.GROUND_LAYER))
		probes += 1
		if not hit.is_empty() and absf(hit.position.y) < 0.001:
			hits += 1
	_check("ground detail: no physics bodies (%d), rays at %d rocks hit the flat ground at y = 0 (%d)" % [bodies.size(), probes, hits],
		bodies.is_empty() and probes > 10 and hits == probes)
	# relief 0 on every footprint (centre and corners): the mask's footprint distance there is below the 0.45 m
	# where the relief starts (gd_static_free = 0; the nearest texel is up to 0.36 m off the point)
	var bad_fp := 0
	for fp in gd.footprints:
		for k in [Vector2.ZERO, Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			var q: Vector2 = fp[0] + fp[1] * fp[3] * k.x * 0.999 + fp[2] * fp[4] * k.y * 0.999
			if gd.sample(q).x >= 0.45:
				bad_fp += 1
				break
	_check("ground detail: relief flat on all %d object footprints (%d not)" % [gd.footprints.size(), bad_fp],
		gd.footprints.size() > 100 and bad_fp == 0)
	# scatter clearance, exact: footprints bucketed in 8 m cells
	var cells := {}
	for fp in gd.footprints:
		var ext: float = absf(fp[1].x) * fp[3] + absf(fp[2].x) * fp[4] + 2.0
		var ezz: float = absf(fp[1].y) * fp[3] + absf(fp[2].y) * fp[4] + 2.0
		for cx in range(floori((fp[0].x - ext) / 8.0), floori((fp[0].x + ext) / 8.0) + 1):
			for cz in range(floori((fp[0].y - ezz) / 8.0), floori((fp[0].y + ezz) / 8.0) + 1):
				var k := Vector2i(cx, cz)
				if not cells.has(k):
					cells[k] = []
				cells[k].append(fp)
	var danger := DangerCordon.hazard_zones(GameState.world_data, main.loader.data)
	var zones: Array = main.loader.zones.filter(func(z): return danger.has(int(z.id)))
	var total := 0
	var near_fp := 0
	var on_lane := 0
	var on_band := 0
	var at_start := 0
	for kind in gd.placed:
		for q: Vector2 in gd.placed[kind]:
			total += 1
			for fp in cells.get(Vector2i(floori(q.x / 8.0), floori(q.y / 8.0)), []):
				if GroundDetail.footprint_distance(fp, q) < GroundDetail.CLEAR - 0.11:
					near_fp += 1
					break
			if gd.sample(q).y >= GroundDetail.LANE_MAX:
				on_lane += 1
			for z in zones:
				var a := WorldLoader.to_godot([z.x1, 0, z.z1])
				var e := WorldLoader.to_godot([z.x2, 0, z.z2])
				var dx := minf(absf(q.x - a.x), absf(q.x - e.x))
				var dz := minf(absf(q.y - a.z), absf(q.y - e.z))
				var inside_x := q.x > minf(a.x, e.x) - 1.4 and q.x < maxf(a.x, e.x) + 1.4
				var inside_z := q.y > minf(a.z, e.z) - 1.4 and q.y < maxf(a.z, e.z) + 1.4
				if (dx < 1.4 and inside_z) or (dz < 1.4 and inside_x):
					on_band += 1
					break
			if q.distance_to(gd.start_xz) < gd.start_r + 1.0:
				at_start += 1
	_check("ground detail: %d scatter instances (%s), none within %.1f m of a footprint (%d), on a lane (%d), a cordon band (%d) or the start (%d)" % [
		total, gd.counts(), GroundDetail.CLEAR - 0.1, near_fp, on_lane, on_band, at_start],
		total > 1000 and near_fp == 0 and on_lane == 0 and on_band == 0 and at_start == 0)
	# the patch follows the view by whole pairs of cells (its quad diagonals alternate: a one-cell move flipped
	# every quad's triangulation and the relief shimmered while walking), the fades follow the view smoothly
	var odd := 0
	var cam_now: Vector3 = main.get_viewport().get_camera_3d().global_position
	for i in 37:
		var v := cam_now + Vector3(i * 0.071, 0.0, i * -0.053)
		gd.follow(v)
		var cells_x := gd.patch.global_position.x / GroundDetail.PATCH_STEP
		var cells_z := gd.patch.global_position.z / GroundDetail.PATCH_STEP
		var view: Vector3 = gd.ground_patch.get_shader_parameter("gd_view")
		if absf(cells_x - 2.0 * roundf(cells_x * 0.5)) > 0.01 or absf(cells_z - 2.0 * roundf(cells_z * 0.5)) > 0.01 \
				or not view.is_equal_approx(Vector3(v.x, 0.0, v.z)) \
				or not gd.ground_patch.get_shader_parameter("gd_patch").is_equal_approx(gd.patch.global_position):
			odd += 1
	gd.follow(cam_now)
	_check("ground detail: patch snapped to whole cell pairs, fades on the unsnapped view (%d of 37 off)" % odd, odd == 0)
	# the classic look hides it all (the ground plane too: the original's flat ramps show)
	var ck: Cockpit = main.hud.cockpit
	ck.set_mode(Cockpit.Mode.CLASSIC)
	await _frames(1)
	var ground_meshes: Array[Node] = main.loader.get_node("Ground").find_children("*", "MeshInstance3D", true, false)
	var hidden: bool = not gd.visible and ground_meshes.all(func(n): return not n.visible)
	ck.set_mode(Cockpit.Mode.MODERN)
	await _frames(1)
	_check("ground detail: hidden in the classic look (with the ground plane), back after", hidden and gd.visible
		and gd.patch.visible and ground_meshes.all(func(n): return n.visible))


## Classic look: the original's ground-dot grid (2D3F:0091, ClassicGroundDots) only above view range 525
## ([0x2558]); a grid fixed to the world (2 m, plus a 1 m inner grid), the 0x10..0x2F ramp (2D3F:064E).
func _classic_ground_dots(main: Node) -> void:
	var hdr: Dictionary = main.loader.data.header
	var cam: Camera3D = main.player.camera
	var view: Rect2 = main.hud.cockpit.view_rect()
	var saved := ViewRange.current
	ViewRange.current = 525
	var off := ClassicGroundDots.update(main._env_art, cam, view, main.planet, hdr)
	ViewRange.current = 526
	var on := ClassicGroundDots.update(main._env_art, cam, view, main.planet, hdr)
	ViewRange.current = saved
	ClassicGroundDots.update(main._env_art, cam, view, main.planet, hdr)
	# nodes for a camera facing +z (original units) with a projection that keeps every node on screen
	var nodes_at := func(c: Vector3) -> Array:
		var got := []
		ClassicGroundDots.plot(hdr, c, Vector2(0, 1), func(p: Vector3) -> Vector2:
			got.append(Vector2i(int(p.x), int(p.z)))
			return Vector2(160, 45))
		return got
	var a: Array = nodes_at.call(Vector3(1000, -10, 2000))
	var b: Array = nodes_at.call(Vector3(1007, -10, 2005))   # same cells: the same world nodes
	var c: Array = nodes_at.call(Vector3(1032, -10, 2000))   # one 32-unit cell on: shifted by 32
	var shifted := a.map(func(v: Vector2i) -> Vector2i: return v + Vector2i(32, 0))
	var coarse := a.filter(func(v: Vector2i) -> bool: return v.x % 32 == 0 and v.y % 32 == 0)
	var ramp := ClassicGroundDots.ramp(1, {"colour_38": 1})
	_check("classic look: ground dots off at view range 525 (%d px), on at 526 (%d px); grid fixed to the world (%d nodes, 16/32-unit), planet 1 ramp %s..%s" % [off, on, a.size(), ramp[0].to_html(false), ramp[31].to_html(false)],
		off == 0 and on > 0 and ClassicGroundDots.threshold() == 525 and a == b and a.size() > 0
		and a.all(func(v: Vector2i) -> bool: return v.x % 16 == 0 and v.y % 16 == 0 and v.y > 2000)
		and coarse.size() > 100 and c == shifted and ramp[0] == Color8(0, 0, 162) and ramp[31] == Color8(32, 40, 60))


## GE DOSBox check step 5. (1) The flat MURINVIS diamond #338 at (125, 150) (radius 50) on planet 1 with range 225
## and Turbo Fog n = 1 (threshold 14): DOSBox, heading 90: striped from (50, 71) (depth 75: 25 > 14) and from
## (60, 71) (15 > 14), solid from (61, 71) (14, not > 14); step 4's "solid" shot was taken at x = 61, not 50.
## Checked here on the test planet's first MURINVIS with the same relative geometry.
## (2) The aim axis goes through the original's sight (row 45) in every look (user decision 2026-10-04).
func _classic_dosbox_ge5(main: Node, ck: Cockpit) -> void:
	var p: Player = main.player
	var cam: Camera3D = p.camera
	var saved_pos := p.global_position
	var saved_rot := p.rotation
	var saved_pitch := cam.rotation.x
	var saved_range := ViewRange.current
	var saved_fog: int = main.far_fog
	ViewRange.current = 225
	main.far_fog = 1
	# the rule on a drawn object of this planet (a MURINVIS if there is one): seen as #338 from x 50 / 60 / 61,
	# depth = R + 25 / 15 / 14 ahead (east), 79 to the left
	var diamond: WorldObj = null
	for wo in main.loader.objects:
		if wo.hidden or wo.in_store or wo.visual == null or not wo.visual.is_visible_in_tree() or int(main._radius(wo)) <= 0:
			continue
		if diamond == null or wo.model_name == "MURINVIS.3D":
			diamond = wo
		if wo.model_name == "MURINVIS.3D":
			break
	if diamond == null:
		_check("step 5: a drawn object on planet %d" % GameState.planet, false)
		return
	var r := int(main._radius(diamond))
	var east := WorldLoader.to_godot([1, 0, 0]) - WorldLoader.to_godot([0, 0, 0])
	p.rotation = Vector3(0.0, atan2(-east.x, -east.z), 0.0)
	cam.rotation.x = 0.0
	var res := {}
	for x in [50, 60, 61]:
		var g := WorldLoader.to_godot([diamond.pos.x - (r + 75 - x), 0, diamond.pos.z - 79])
		p.global_position = Vector3(g.x, saved_pos.y, g.z)
		await _frames(1)
		main._classic_frame()
		var v = (diamond.visual as GeometryInstance3D).get_instance_shader_parameter("far_interlace")
		res[x] = v != null and float(v) > 0.5
	_check("step 5: %s (R %d, threshold 225 x 1 >> 4 = %d) striped at depth R + 25 %s and R + 15 %s, solid at R + 14 %s (DOSBox: MURINVIS #338 from x 50 / 60 / 61)" % [
		diamond.model_name, r, main.far_threshold(), res[50], res[60], res[61]],
		main.far_threshold() == 14 and res[50] and res[60] and not res[61])
	ViewRange.current = saved_range
	main.far_fog = saved_fog
	p.global_position = saved_pos
	p.rotation = saved_rot
	# the aim axis through the sight: classic = the view's middle (row 45), 12 rows above the camera axis on
	# planet 1; remade / modern: the same direction (crosshair above the view's centre), the ray along it
	var out := []
	var mode0 := ck.mode
	for m in [Cockpit.Mode.CLASSIC, Cockpit.Mode.REMADE, Cockpit.Mode.MODERN]:
		ck.set_mode(m)
		await _frames(2)
		var aim := ck.aim_point()
		var lands := cam.unproject_position(cam.global_position + ck.aim_dir(cam) * 50.0)
		var ray: RayCast3D = p.interact_ray
		var along := ray.target_position.normalized().is_equal_approx(ck.aim_dir_local())
		var above := ck.projection_point().y - aim.y
		out.append([Cockpit.NAMES[m], aim.distance_to(lands) < 0.75, along, above > 1.0])
	ck.set_mode(mode0)
	cam.rotation.x = saved_pitch
	await _frames(2)
	var elev := rad_to_deg(atan(ck.aim_tan()))
	var rows := Cockpit.classic_centre_row(ck.classic_pitch) - 45
	_check("step 5: the aim axis %.2f degrees above the camera axis (atan(%d / 128)); per look [name, crosshair on the axis, ray along it, above the centre]: %s" % [elev, rows, out],
		rows >= 12 and absf(elev - rad_to_deg(atan(rows / 128.0))) < 0.01 and out.all(func(e): return e[1] and e[2] and e[3]))


## Classic look: the original's projection centre row 45 + (pitch * 45 >> 7) (world +0x3A: 36 -> row 57 on
## planet 1, 42 -> 59 on 2 / 4) for the models, the crosshair and the backdrop's horizon alike, focal 128 rows.
func _classic_horizon(main: Node) -> void:
	var ck: Cockpit = main.hud.cockpit
	var cam: Camera3D = main.player.camera
	var pitch_saved := cam.rotation.x
	cam.rotation.x = 0.0  # looking level
	await _frames(1)
	main._update_classic_sky()
	var view := ck.view_rect()
	var want := Cockpit.classic_centre_row(int(main.loader.data.header.get("w3A", 0)))
	var aim := ck.aim_point()
	var axis := cam.unproject_position(cam.global_position - cam.global_basis.z * 50.0)
	var mat: ShaderMaterial = main._env_art.get("classic_sky")
	var vp := main.get_viewport().get_visible_rect().size
	var h_row := floorf(((mat.get_shader_parameter("horizon") as float) - view.position.y / vp.y) / (view.size.y / vp.y) * 90.0)
	# a point 1 m below the axis 100 m ahead lands 128 / 100 rows lower (at the 75° setting)
	var below := cam.unproject_position(cam.global_position - cam.global_basis.z * 100.0 - cam.global_basis.y)
	var focal_rows := (below.y - axis.y) / (view.size.y / 90.0) * 100.0
	var focal_want := 128.0 * tan(deg_to_rad(37.5)) / tan(deg_to_rad(cam.fov) / 2.0)
	# the aim axis (DOSBox check step 5, user decision): through the original's sight at row 45, above the axis
	var aim_axis := cam.unproject_position(cam.global_position + ck.aim_dir(cam) * 50.0)
	var axis_row := (axis.y - view.position.y) / view.size.y * 90.0
	_check("classic look: projection centre row %d of 90 (rows 57/59/59 for pitch 36/42/42; camera axis at row %.2f), aim point %s at the sight row 45, the aim axis lands at %s, backdrop horizon row %d, focal %.1f rows (%.1f)" % [want, axis_row, aim, aim_axis, h_row, focal_rows, focal_want],
		want == 45 + int(main.loader.data.header.get("w3A", 0)) * 45 / 128 and Cockpit.classic_centre_row(36) == 57
		and Cockpit.classic_centre_row(42) == 59 and Cockpit.classic_centre_row(-160) == -12
		and absf(axis_row - want) < 0.05 and is_equal_approx((aim.y - view.position.y) / view.size.y * 90.0, 45.0)
		and is_equal_approx(aim.x, view.get_center().x) and aim.distance_to(aim_axis) < 0.5
		and h_row == want and absf(focal_rows - focal_want) < 0.5)
	cam.rotation.x = pitch_saved


## Remake QoL (IDEAS C1/C2/C4): meter numbers and the early warnings on the modern HUD (not on the message
## line), the message log key and the Esc menu's Messages entry.
func _hud_help_and_log() -> void:
	var main := get_tree().current_scene
	if not _is_main(main):
		return
	var hud: Hud = main.hud
	var s: SurvivalStats = main.player.stats
	var keep := [s.oxygen, s.temperature, Display.meter_numbers, Display.early_warnings]
	Display.meter_numbers = true
	Display.early_warnings = true
	var line_before := hud.current_message()
	s.oxygen = 3
	await _frames(2)
	var num: Label = hud._bar_numbers["oxygen"]
	_check("modern HUD: oxygen shows '%s', pulses as an early warning, message line untouched ('%s')" % [num.text, hud.current_message()],
		num.text.begins_with("3/19") and num.text.contains("s") and hud.warnings.get("oxygen", 0) == 1
		and hud.current_message() == line_before)
	Display.meter_numbers = false
	Display.early_warnings = false
	await _frames(1)
	_check("meter numbers and warnings can be turned off", not num.visible and hud.warnings.is_empty())
	s.oxygen = keep[0]; s.temperature = keep[1]
	Display.meter_numbers = keep[2]; Display.early_warnings = keep[3]
	MessageLog.clear()
	hud.show_message("LOG TEST")
	var ev := InputEventAction.new()
	ev.action = "message_log"
	ev.pressed = true
	hud._unhandled_input(ev)
	await _frames(1)
	var ml: MessageLog = null
	for c in hud.get_children():
		if c is MessageLog:
			ml = c
	_check("message log: L opens it paused, lists the message", ml != null and get_tree().paused
		and ml.text.get_parsed_text().contains("LOG TEST"))
	if ml:
		ml.close()
	await _frames(1)
	var unpaused := not get_tree().paused
	main.menu.open()
	main.menu._buttons["menu_log"].pressed.emit()
	await _frames(1)
	var from_menu: bool = main.menu.get_children().any(func(c): return c is MessageLog)
	for c in main.menu.get_children():
		if c is MessageLog:
			c.close()
	await _frames(1)
	_check("message log: closing resumes; Esc menu -> Messages opens it and returns to the paused menu",
		unpaused and from_menu and get_tree().paused and main.menu.visible)
	main.menu.close()
	MessageLog.clear()


## Gamepad / keyboard menus (IDEAS H1, MenuFocus): every menu takes the focus when it opens, ui_down moves it,
## ui_accept presses the focused button, pad B goes back like Esc and the focus returns to the button that
## opened the sub-panel; a closed menu leaves no focus behind for play keys to press.
func _pad_menus() -> void:
	var main := get_tree().current_scene
	if not _is_main(main):
		return
	var vp := get_viewport()
	var menu: PauseMenu = main.menu
	menu.open()
	await _frames(2)
	var first := vp.gui_get_focus_owner()
	var on_open: bool = first is Button and menu.is_ancestor_of(first) and first.is_visible_in_tree()
	_action("ui_down")
	await _frames(2)
	var second := vp.gui_get_focus_owner()
	_check("Esc menu: focus on its first button when opened ('%s'), ui_down moves on ('%s')" % [
			first.text if first is Button else "none", second.text if second is Button else "none"],
		on_open and second != first and second is Button and menu.is_ancestor_of(second))

	# Keys: opened by ui_accept on the focused button; pad B closes it; the focus comes back to "Keys"
	var keys_btn: Button = menu._buttons["menu_keys"]
	keys_btn.grab_focus()
	_action("ui_accept")
	await _frames(3)
	var ks: KeysScreen = null
	for c in menu.get_children():
		if c is KeysScreen:
			ks = c
	var ks_opened := ks != null
	var ks_focus: bool = ks != null and ks.is_ancestor_of(vp.gui_get_focus_owner())
	_pad_button(JOY_BUTTON_B)
	await _frames(4)
	_check("Keys screen: opened with ui_accept (%s), focus on its Back button (%s), pad B closes it (%s), focus back on Keys (%s)" % [
			ks_opened, ks_focus, not is_instance_valid(ks), vp.gui_get_focus_owner() == keys_btn],
		ks_opened and ks_focus and not is_instance_valid(ks) and vp.gui_get_focus_owner() == keys_btn and menu.visible)

	# Options
	var opt_btn: Button = menu._buttons["menu_options"]
	opt_btn.grab_focus()
	opt_btn.pressed.emit()
	await _frames(3)
	var om: OptionsMenu = null
	for c in menu.get_children():
		if c is OptionsMenu:
			om = c
	var om_focus := vp.gui_get_focus_owner()
	var om_ok: bool = om != null and om_focus != null and om.is_ancestor_of(om_focus)
	_action("ui_down")
	await _frames(2)
	var om_moved: bool = om != null and vp.gui_get_focus_owner() != om_focus and om.is_ancestor_of(vp.gui_get_focus_owner())
	_pad_button(JOY_BUTTON_B)
	await _frames(4)
	_check("Options: focus on its first control (%s), ui_down moves on (%s), pad B closes (%s), focus back on Options (%s)" % [
			om_ok, om_moved, not is_instance_valid(om), vp.gui_get_focus_owner() == opt_btn],
		om_ok and om_moved and not is_instance_valid(om) and vp.gui_get_focus_owner() == opt_btn)

	# slot picker (Load) and back
	var load_btn: Button = menu._buttons["menu_load"]
	load_btn.grab_focus()
	load_btn.pressed.emit()
	await _frames(2)
	var slot_focus := vp.gui_get_focus_owner()
	var slot_ok: bool = slot_focus is Button and menu._slot_box.is_ancestor_of(slot_focus) and not slot_focus.disabled
	_pad_button(JOY_BUTTON_B)
	await _frames(4)
	_check("slot picker: focus on an enabled slot (%s), pad B back to the menu with the focus on Load (%s)" % [
			slot_ok, vp.gui_get_focus_owner() == load_btn],
		slot_ok and not menu._slot_box.visible and vp.gui_get_focus_owner() == load_btn)

	# debug menu (unlocked by _debug_menu) and the death menu
	var debug_ok := true
	if menu._buttons["menu_debug"].visible:
		menu._buttons["menu_debug"].pressed.emit()
		await _frames(2)
		debug_ok = vp.gui_get_focus_owner() is CheckButton and menu._slot_box.is_ancestor_of(vp.gui_get_focus_owner())
		menu._hide_slots()
	menu.close()
	await _frames(2)
	var released: bool = vp.gui_get_focus_owner() == null
	menu.open(true)
	await _frames(2)
	var death := vp.gui_get_focus_owner()
	_check("debug menu focus on a cheat (%s); closed menu leaves no focus (%s); death menu focus on '%s' (Resume hidden)" % [
			debug_ok, released, death.text if death is Button else "none"],
		debug_ok and released and death is Button and death.is_visible_in_tree() and death != menu._buttons["menu_resume"])
	menu.close()
	await _frames(1)


## Sends an input action (press, then release) through Input, as a key or pad button would.
func _action(action: String) -> void:
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = pressed
		Input.parse_input_event(ev)


func _pad_button(b: int) -> void:
	for pressed in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b as JoyButton
		ev.pressed = pressed
		Input.parse_input_event(ev)


## Classic look: the original conversation screen (ClassicDialogue) and talking head (ClassicHead), checked
## against the asm (17E4:2824 target, 0F39 morph, 2576 blink / mouth / easing, 0007 parser, 19DA steps) and
## a Python port of the head renderer (1B4D:000F + 2DAF fill: same pixels for the same state).
func _classic_talk() -> void:
	var main := get_tree().current_scene
	if not _is_main(main):
		_check("classic talk: main scene", false)
		return
	# morph target and weights
	_check("classic head: target (A 7, P 3) = (19, 44); blend of 100/200/300/400 at (16, 48) = 275",
		ClassicHead.target_of(7, 3) == Vector2i(19, 44) and ClassicHead.blend(100, 200, 300, 400, 16, 48) == 275
		and ClassicHead.blend(-90, -110, -90, -110, 64, 0) == -110 and ClassicHead.blend(5, 9, 13, 21, 0, 64) == 13)
	var h := ClassicHead.new()
	h.setup({"library": "FIGUR.STL", "morph_targets": {"A_low_P_low": "FIGUR1.3D", "A_low_P_high": "FIGUR2.3D",
		"A_high_P_low": "FIGUR3.3D", "A_high_P_high": "FIGUR4.3D"}}, 0)
	# same pixels as the reference port for fixed states (checksum, non-backdrop pixel count)
	var ck := func(x: int, y: int, mouth: int, eye: int) -> Array:
		h.shown = Vector2i(x, y)
		h.mouth = mouth
		h.eye = eye
		h.buf.fill(8)
		h.render()
		var s := 0
		var n := 0
		for i in h.buf.size():
			s = (s + (i + 1) * h.buf[i]) % 1000000007
			n += int(h.buf[i] != 8)
		return [s, n]
	_check("classic head: rendered pixels match the reference (calm, angry+afraid with mouth open and eyes shut, mid)",
		ck.call(0, 0, 64, 0) == [148237196, 1846] and ck.call(64, 64, 0, 64) == [146405364, 1754]
		and ck.call(19, 44, 32, 16) == [147566110, 1812])
	# easing: 1 unit per frame toward the target (no jitter: seeded so rand(5) != 4 is not assumed; check bounds)
	h.shown = Vector2i(32, 32)
	h.target = Vector2i(0, 64)
	for i in 10:
		h.frame()
	_check("classic head: the face eases 1 unit per frame (32,32 -> %s after 10 frames toward 0,64)" % h.shown,
		h.shown == Vector2i(22, 42))
	# face-animation parser and steps
	var pa := ClassicHead.parse_face_anim("&A4a8x3C2*12,4")
	h.anim.clear()
	h.queue(ClassicHead.parse_face_anim("A2"))
	var m0 := h.matrix.duplicate()
	h.render()
	var one := h.anim.size() == 1 and int(h.anim[0][1]) == 1 and h.matrix != m0
	h.render()
	_check("classic head: & parser (%s) and one 3-degree step per frame" % [pa],
		pa == [["A", 4], ["a", 8], ["C", 2]] and one and h.anim.is_empty())
	# blink and mouth timers
	var b := ClassicHead.new()
	var eyes := []
	for i in 10:
		b._blink_and_mouth()
		eyes.append(b.eye)
	var wait_ok := b.eye_wait >= 20 and b.eye_wait <= 69
	b.talk = 12
	var mouths := []
	for i in 12:
		b._blink_and_mouth()
		mouths.append(b.mouth)
		if b.talk > 0:
			b.talk -= 1
	for i in 6:
		b._blink_and_mouth()
	_check("classic head: blink %s then a rand(50)+20 wait; mouth %s, closed again after the 12-frame timer" % [eyes, mouths],
		eyes == [16, 32, 48, 64, 64, 64, 48, 32, 16, 0] and wait_ok
		and mouths == [64, 48, 32, 16, 0, 16, 32, 48, 64, 48, 32, 16] and b.mouth == 64 and not b.mouth_on)
	# the original pointer (EMPFACC pieces, 1E5D:06C7 / 0880 / 089F) and the cockpit's frame steps (0A2F:083D)
	var s0 := ClassicPointer.sprite(0)
	var sx := ClassicPointer.sprite(ClassicPointer.CROSSHAIR)
	var st := ClassicPointer.sprite(ClassicPointer.TOOL)
	_check("classic pointer: 13 frames of 8x8 (hot spot 4,4: colour 15, corner transparent), crosshair 15x9 (8,5), tool 16x16 (8,8)",
		s0.size == Vector2i(8, 8) and s0.hot == Vector2i(4, 4) and s0.px[4 * 8 + 4] == 15 and s0.px[0] == 0
		and sx.size == Vector2i(15, 9) and sx.hot == Vector2i(8, 5) and st.size == Vector2i(16, 16) and st.hot == Vector2i(8, 8)
		and ClassicPointer.sprite(12).px[1] == 2 and ClassicPointer.sprite(12).px[7] == 0)
	var cf := func(f: int, ms: int, armed: String, held: bool, y: int) -> int:
		return ClassicPointer.cockpit_frame(f, ms, armed, held, Vector2i(160, y))
	_check("classic pointer: turns every > 100 ms (7 -> 0, not at 100), a click shows 8..11, armed: crosshair / tool over the view",
		cf.call(7, 101, "", false, 150) == 0 and cf.call(3, 100, "", false, 150) == 3 and cf.call(5, 20, "", true, 150) == 8
		and cf.call(8, 120, "", false, 150) == 9 and cf.call(11, 120, "", false, 150) == 0
		and cf.call(2, 500, "weapon", false, 60) == ClassicPointer.CROSSHAIR and cf.call(2, 500, "tool", false, 31) == ClassicPointer.TOOL
		and cf.call(ClassicPointer.CROSSHAIR, 500, "weapon", false, 121) == 0 and cf.call(2, 500, "mine", false, 60) == 2
		and cf.call(2, 500, "tool", false, 150) == 2)
	# the wipes' row bands (17E4:1DBE / 2128), on rows numbered by their value
	var src := PackedByteArray()
	src.resize(320 * 200)
	for y in 200:
		for x in 320:
			src[y * 320 + x] = y
	var wi := PackedByteArray()
	wi.resize(320 * 200)
	ClassicDialogue.wipe_in_step(wi, src, 100)
	var wo := src.duplicate()
	ClassicDialogue.wipe_out_step(wo, src, 150)
	var row := func(b: PackedByteArray, y: int) -> int: return b[y * 320 + 7]
	_check("classic talk: wipe bands (in at 100: rows 99 100 = 99 100, 101 = 138, 105 = 130, 115 = 120, 119 = 112; out at 150: 131 = 188, 149 = 162, 150 151 cleared)",
		[row.call(wi, 99), row.call(wi, 100), row.call(wi, 101), row.call(wi, 104), row.call(wi, 105), row.call(wi, 114),
			row.call(wi, 115), row.call(wi, 119), row.call(wi, 120)] == [99, 100, 138, 132, 130, 121, 120, 112, 0]
		and [row.call(wo, 130), row.call(wo, 131), row.call(wo, 149), row.call(wo, 150), row.call(wo, 151), row.call(wo, 152)]
			== [130, 188, 162, 0, 0, 152])
	# the font: the talk loads EMPIREB.LET while EMPIRE.STK is the open archive (17E4:29C5; 1E5D:05D1 opens it)
	var let := FileAccess.get_file_as_bytes("res://data/classic/EMPIREB.LET")
	var e0 := let.slice(4 + (0xE0 - 0x20) * 8, 4 + (0xE1 - 0x20) * 8)
	_check("classic talk: the conversation font is EMPIRE.STK's EMPIREB.LET (8x8, 0x20..0xE1, glyph 0xE0 drawn; FIXE.STK's is blank)",
		let.size() == 1556 and let.slice(0, 4) == PackedByteArray([8, 8, 0x20, 0xE1]) and e0.count(0) < 8)
	# the conversation screen
	var ckp: Cockpit = main.hud.cockpit
	ckp.set_mode(Cockpit.Mode.CLASSIC)
	await _frames(2)
	await _classic_cockpit_pointer(main, ckp)
	var npc_obj := -1
	for k in GameState.npcs:
		if int(GameState.npcs[k].hp) > 0 and Conversation.can_talk(GameState.npcs[k]):
			npc_obj = k
			break
	main._debug_talk = npc_obj
	main._start_talk(npc_obj)
	await _frames(1)
	var ui: DialogueUI = main._dialogue
	var cd: ClassicDialogue = ui.classic if ui else null
	if cd == null:
		_check("classic talk: the original conversation screen opens", false)
		main._debug_talk = -1
		ckp.set_mode(Cockpit.Mode.MODERN)
		return
	cd.set_process(false)
	# the opening transition (17E4:2B94..2D73), stepped per retrace here
	var fade_ok := cd.phase == ClassicDialogue.Phase.FADE_OUT and cd.cockpit_fade != null
	var guard := 0
	var pal1 := ClassicModels.palette(GameState.planet)
	var cmat := ClassicModels.material()
	var back0: PackedVector3Array = cmat.get_shader_parameter("back")
	var sky_mat: ShaderMaterial = main._env_art.get("classic_sky")
	var sky0: PackedVector3Array = sky_mat.get_shader_parameter("sky_ramp") if sky_mat else PackedVector3Array()
	var lin := func(c: Color) -> Vector3:
		var l := c.srgb_to_linear()
		return Vector3(l.r, l.g, l.b)
	var near := func(a: Vector3, b: Vector3) -> bool: return a.distance_to(b) < 1e-4
	while cd.phase == ClassicDialogue.Phase.FADE_OUT and guard < 100:
		cd.vsync()
		guard += 1
		var kk: int = cd.cockpit_fade.k if cd.cockpit_fade else -1
		if guard == 20 and kk > 0:   # ~20 retraces (the first frame may have stepped a few itself): entries 0..15 each channel - k; ramps, dots and back faces untouched
			var front: PackedVector3Array = cmat.get_shader_parameter("front")
			var mat := ckp.classic.material as ShaderMaterial
			var e15 := ClassicFade.fade6(pal1[15], kk)
			var sky_now: PackedVector3Array = sky_mat.get_shader_parameter("sky_ramp") if sky_mat else PackedVector3Array()
			var parts := [e15 == Color8(ClassicModels.dac8(maxi(56 - kk, 0)), ClassicModels.dac8(maxi(56 - kk, 0)), ClassicModels.dac8(63 - kk)),
				range(16).all(func(i): return near.call(front[i], lin.call(ClassicFade.fade6(pal1[i], kk))))
					and not near.call(front[15], lin.call(pal1[15])),
				cmat.get_shader_parameter("back") == back0, sky_mat != null and sky_now == sky0,
				mat.get_shader_parameter("fade_on") == true and mat.get_shader_parameter("fade_k") == kk
					and mat.get_shader_parameter("fade_in") == false and not ClassicCockpit.bare_frame()]
			_check("classic talk: the cockpit fade steps DAC entries 0..15 only (step %d: entry 15 %s -> %s; models' faces, cockpit screen; not the back faces 0x80.., sky / ground ramps 0x30.. / 0x40.., dots 0x10..) %s"
				% [kk, pal1[15].to_html(false), e15.to_html(false), parts], not false in parts and kk >= 20)
	var black := cd.display().count(0) == 320 * 200 and cd.pal6.all(func(c): return c == [0, 0, 0])
	var n_in := 0
	var at12 := []
	while cd.phase == ClassicDialogue.Phase.FADE_IN and n_in < 100:
		cd.vsync()
		n_in += 1
		if n_in == 12:
			at12 = [cd.pal6[0].duplicate(), cd.pal6[7].duplicate(), cd.pal6[15].duplicate()]
	var n_wipe := 0
	var half_ok := false
	while cd.phase == ClassicDialogue.Phase.WIPE_IN and n_wipe < 200:
		cd.vsync()
		n_wipe += 1
		if n_wipe == 60:   # b = 98 done: rows 0..98 are the screen, row 99 is row 136, rows 118.. still colour 0
			var d := cd.display()
			half_ok = d.slice(0, 99 * 320) == cd._wipe_src.slice(0, 99 * 320) \
				and d.slice(99 * 320, 100 * 320) == cd._wipe_src.slice(136 * 320, 137 * 320) \
				and d.slice(118 * 320, 200 * 320).count(0) == 82 * 320
	_check("classic talk: opening = cockpit fade to black, conversation palette from black in 63 retraces (step 12: %s), wipe in 110 (%d, %d)"
		% [at12, n_in, n_wipe],
		fade_ok and black and n_in == 63 and at12 == [[11, 12, 0], [12, 12, 12], [12, 12, 12]] and n_wipe == 110
		and half_ok and cd.phase == ClassicDialogue.Phase.RUN and cd.cockpit_fade == null
		and ClassicDialogue.phase_retraces(ClassicModels.palette(1)) == {"fade_out": 63, "fade_in": 63, "wipe_in": 110,
			"fade_0": 24, "wipe_out": 170})
	for i in 3:
		cd.tick()
	var px := func(x: int, y: int) -> int: return cd.screen[y * 320 + x]
	# the pointer: the original sprite over the screen (not in it), parked at (160, 40) -> drawn at (160, 66)
	cd.pointer_frame = 0
	var disp := cd.display()
	var diff := []
	for i in disp.size():
		if disp[i] != cd.screen[i]:
			diff.append(Vector2i(i % 320, i / 320))
	var in_box := diff.all(func(v): return v.x >= 156 and v.x <= 163 and v.y >= 66 and v.y <= 69)
	_check("classic talk: the original pointer (EMPFACC 16, hot spot 4,4) drawn at the parked (160, 66), clipped above row 66 (%d px)" % diff.size(),
		cd.parked and cd.shown_pointer() == Vector2i(160, 66) and disp[66 * 320 + 160] == 15 and in_box and diff.size() > 4
		and disp[65 * 320 + 160] == cd.screen[65 * 320 + 160])
	cd.move_pointer(Vector2i(100, 100))   # clamped to x 126: the sprite's columns left of 126 are not drawn
	disp = cd.display()
	_check("classic talk: the pointer stays in the panel (x 126) and is cut at its edge",
		cd.cursor == Vector2i(126, 100) and disp[100 * 320 + 126] == 15 and disp[100 * 320 + 125] == cd.screen[100 * 320 + 125]
		and disp[100 * 320 + 123] == cd.screen[100 * 320 + 123] and disp[100 * 320 + 127] == 4)
	_check("classic talk: EMPSPK screen, remake widgets hidden, head buffer at (232, 70), portrait in the left window",
		ui._remake_nodes.all(func(n): return not n.visible) and px.call(0, 0) == ClassicDialogue._empspk[0]
		and cd.screen.slice(70 * 320 + 232, 70 * 320 + 302) == cd.head.buf.slice(0, 70)
		and px.call(40, 90) == ClassicDialogue._sheet[(90 - 61) * 320 + 24])
	cd.move_pointer(ClassicDialogue.MASK_CENTRES[0])
	cd.tick()
	cd.tick()   # the portrait follows the box of the frame before (17E4:319E runs before the hit tests)
	var top_text := false
	for x in range(8, 312):
		for y in range(8, 24):
			top_text = top_text or px.call(x, y) == 10
	_check("classic talk: hovering a mask previews the line in the top bar (colour 10), the portrait smiles (grid 0)",
		top_text and cd.portrait_shown == 0 and cd.hover == 0)
	var step := cd.conv.step
	cd.click()
	for i in 3:
		cd.tick()
	_check("classic talk: a click says the line, the NPC answers at once (timer %d, pointer parked)" % cd.head.talk,
		cd.conv.step != step and (cd.head.talk > 0 or cd.conv.ended) and cd.parked)
	cd.click(2)
	for i in 30:
		cd.tick()
		if cd.mode == ClassicDialogue.Mode.END_PRESS or cd.mode == ClassicDialogue.Mode.WAIT_PRESS:
			cd.click()
		elif cd.head.talk == 0 and cd.mode == ClassicDialogue.Mode.MAIN:
			cd.click(2)
		if main._dialogue == null:
			break
	# the closing transition (17E4:3516..3687): beeps, colour 0 to black (2 retraces a step), the roll-up wipe
	var out_ok := cd.phase == ClassicDialogue.Phase.BEEPS and main._dialogue != null and not cd.pointer_shown
	var n_beep := 0
	while cd.phase == ClassicDialogue.Phase.BEEPS and n_beep < 100:
		cd.vsync()
		n_beep += 1
	var n_c0 := 0
	while cd.phase == ClassicDialogue.Phase.FADE_0 and n_c0 < 100:
		cd.vsync()
		n_c0 += 1
	var c0_black: bool = cd.pal6[0] == [0, 0, 0] and cd.pal6[7] == [63, 63, 63]
	var n_out := 0
	var rows_ok := false
	while cd.phase == ClassicDialogue.Phase.WIPE_OUT and n_out < 300:
		cd.vsync()
		n_out += 1
		if n_out == 100:   # b = 122 done: rows 122..199 cleared, rows above 102 untouched
			var d := cd.display()
			rows_ok = d.slice(122 * 320, 200 * 320).count(0) == 78 * 320 and d.slice(0, 102 * 320) == cd._wipe_src.slice(0, 102 * 320)
	var fade_in: ClassicFade = cd.cockpit_fade
	_check("classic talk: closing = beeps (%d retraces), colour 0 to black (%d), roll-up wipe (%d), cockpit fading in from black"
		% [n_beep, n_c0, n_out],
		out_ok and n_beep == 18 and n_c0 == 24 and c0_black and rows_ok and n_out == 170 and fade_in != null
		and fade_in.dir == ClassicFade.Dir.IN and fade_in.k == 0)
	if fade_in:
		fade_in.set_process(false)
		for i in 30:
			fade_in.step()
		var front_in: PackedVector3Array = cmat.get_shader_parameter("front")
		var bare := ClassicCockpit.bare_frame() and ClassicFade.level() == [30, true]
		var in_ok: bool = near.call(front_in[15], lin.call(ClassicFade.fade6(pal1[15], 30, true))) 			and ClassicFade.fade6(pal1[15], 30, true) == Color8(ClassicModels.dac8(30), ClassicModels.dac8(30), ClassicModels.dac8(30))
		fade_in.finish()
		await _frames(2)
		var front_end: PackedVector3Array = cmat.get_shader_parameter("front")
		_check("classic talk: the closing fade-in shows the bare frame (entries 0..15 min(channel, k)), then everything back at full colour",
			bare and in_ok and ClassicFade.current == null and not ClassicCockpit.bare_frame()
			and range(16).all(func(i): return near.call(front_end[i], lin.call(pal1[i])))
			and (ckp.classic.material as ShaderMaterial).get_shader_parameter("fade_on") == false)
	else:
		_check("classic talk: the closing fade-in", false)
	await _frames(2)
	_check("classic talk: a right click leaves (dialogue closed, game unpaused)", main._dialogue == null and not get_tree().paused)
	main._debug_talk = -1
	ckp.set_mode(Cockpit.Mode.MODERN)
	await _frames(1)


## The classic cockpit's own pointer (ClassicPointer) in pointer mode: the sprite the cockpit picks, put with its
## hot spot on the cursor in the planet palette; nothing in look mode.
func _classic_cockpit_pointer(main: Node, ckp: Cockpit) -> void:
	var cp: ClassicPointer = null
	for ch in ckp.classic.get_children():
		if ch is ClassicPointer:
			cp = ch
	if cp == null:
		_check("classic cockpit pointer: the cockpit has its pointer node", false)
		return
	var box := func(px: Array, f: int, at: Vector2i) -> bool:   # every pixel the sprite's, at its hot spot
		var s := ClassicPointer.sprite(f)
		var want := 0
		for c in s.px:
			want += int(c != 0)
		return px.size() == want and px.all(func(p: Vector3i):
			var sx: int = p.x - at.x + s.hot.x
			var sy: int = p.y - at.y + s.hot.y
			return sx >= 0 and sy >= 0 and sx < s.size.x and sy < s.size.y and s.px[sy * s.size.x + sx] == p.z)
	ckp.debug_point = Vector2i(100, 60)   # over the 3D view (rows 31..120)
	ckp.set_pointer(false)
	ClassicPointer.frame = 0
	var look_none := cp.pixels().is_empty()
	ckp.set_pointer(true)
	main._armed_hand = ""
	cp._last_ms = Time.get_ticks_msec()   # the 100 ms animation step not due
	cp._process(0.0)
	var f0 := ClassicPointer.frame
	var px0 := cp.pixels()
	var hot_px := px0.filter(func(p): return p.x == 100 and p.y == 60)
	_check("classic cockpit pointer: none in look mode; in pointer mode the cockpit draws sprite %d (EMPFACC 16, hot 4,4) at the cursor, planet palette (%d px)"
		% [f0, px0.size()],
		look_none and ckp.pointer and f0 == 0 and box.call(px0, 0, Vector2i(100, 60)) and hot_px.size() == 1
		and hot_px[0].z == 15 and cp.position_px() == Vector2i(100, 60) and cp.cc.pal == ClassicModels.palette(GameState.planet))
	main._armed_hand = "weapon"
	cp._process(0.0)
	var fw := ClassicPointer.frame
	var pw := cp.pixels()
	main._armed_hand = "tool"
	cp._process(0.0)
	var ft := ClassicPointer.frame
	var pt := cp.pixels()
	ckp.debug_point = Vector2i(100, 150)   # below the view: back to frame 0
	cp._process(0.0)
	var fb := ClassicPointer.frame
	_check("classic cockpit pointer: armed over the view the crosshair (hot 8,5) / tool symbol (hot 8,8), frame 0 below the view (%d %d %d)" % [fw, ft, fb],
		fw == ClassicPointer.CROSSHAIR and box.call(pw, ClassicPointer.CROSSHAIR, Vector2i(100, 60))
		and ft == ClassicPointer.TOOL and box.call(pt, ClassicPointer.TOOL, Vector2i(100, 60)) and fb == 0)
	main._armed_hand = ""
	ckp.debug_point = Vector2i(-1, -1)
	ckp.set_pointer(false)
	ClassicPointer.frame = 0


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _check(what: String, ok: bool) -> void:
	checks += 1
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1


func _is_main(n: Node) -> bool:
	return n != null and n.scene_file_path == "res://scenes/main.tscn"


## Remake QoL (README "Quality-of-life additions"): rotating autosave, "Load last autosave" on the death menu,
## confirmations (overwrite, quit, F9 twice), pause on focus loss, and the two Options toggles.
func _qol() -> void:
	var main := get_tree().current_scene
	if not _is_main(main):
		_check("qol: main scene", false)
		return
	await _frames(2)
	# rotation: 4 autosaves fill the 3 slots and replace the oldest; the newest is found by its sequence
	SaveGame.set_autosave_enabled(true)
	for slot in range(SaveGame.AUTO_FIRST, SaveGame.AUTO_FIRST + SaveGame.AUTO_SLOTS):
		if SaveGame.exists(slot):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path(slot)))
	var written := []
	for i in 4:
		written.append(main.autosave())
	_check("autosave rotation: slots %s, newest %d, %d kept" % [written, SaveGame.latest_autosave(), SaveGame.autosaves().size()],
		written[0] == SaveGame.AUTO_FIRST and written[3] == written[0] and written.slice(0, 3).all(func(s): return SaveGame.is_auto(s))
		and SaveGame.latest_autosave() == written[3] and SaveGame.autosaves().size() == 3
		and int(SaveGame.meta(written[3]).seq) == 4 and SaveGame.autosaves()[2] == written[1])
	SaveGame.set_autosave_enabled(false)
	var off: int = main.autosave()
	SaveGame.set_autosave_enabled(true)
	main._dead = true
	var dead: int = main.autosave()
	main._dead = false
	var cfg := ConfigFile.new()
	cfg.load(GameState.SETTINGS)
	_check("no autosave when off (%d) or dead (%d); toggle saved in settings.cfg" % [off, dead],
		off == -1 and dead == -1 and cfg.get_value("game", "autosave", false) == true)

	# death menu: "Load last autosave (Planet n, hh:mm)" is the first button
	main._dead = true
	main.menu.open(true)
	var first: Button = null
	for c in main.menu._main_box.get_children():
		if c is Button and c.visible:
			first = c
			break
	var want := PauseMenu.autosave_label(SaveGame.latest_autosave())
	_check("death menu: first button '%s'" % (first.text if first else "none"),
		first == main.menu._buttons["menu_autosave"] and first.text == want and want.contains(str(GameState.planet)))
	# while dead nothing asks
	var ran := []  # (lambdas capture locals by value)
	main.menu._ask("?", func(): ran.append(true))
	_check("no confirmation while dead", not ran.is_empty() and not main.menu.is_confirming())
	main.menu.close()
	main.menu.open(false)
	_check("in play the autosave button is hidden", not main.menu._buttons["menu_autosave"].visible)
	main.menu.close()

	# overwrite: slot 8 in use asks; No leaves it unchanged and goes back to the slot list
	main._dead = false
	SaveGame.write(main, 8)
	var before := FileAccess.get_file_as_string(SaveGame.path(8))
	main.menu.open()
	main.menu._buttons["menu_save"].pressed.emit()
	await _frames(1)
	var s8: Button = main.menu._slot_box.get_children().filter(func(c): return c is Button)[7]
	s8.pressed.emit()
	var asked: bool = main.menu.is_confirming() and main.menu._confirm_text.text.contains(PauseMenu.slot_label(8))
	main.menu._answer(false)
	_check("overwrite asks (%s), No keeps the slot (%s) and shows the list again" % [asked,
			FileAccess.get_file_as_string(SaveGame.path(8)) == before],
		asked and FileAccess.get_file_as_string(SaveGame.path(8)) == before and main.menu._slot_box.visible
		and main.menu.visible)
	# quit asks; No goes back to the main list
	main.menu._hide_slots()
	main.menu._buttons["menu_quit"].pressed.emit()
	var quit_asked: bool = main.menu.is_confirming()
	var ev := InputEventAction.new()
	ev.action = "toggle_mouse"
	ev.pressed = true
	main.menu._unhandled_input(ev)  # Esc = No
	_check("quit asks (%s); Esc answers No" % quit_asked, quit_asked and not main.menu.is_confirming()
		and main.menu._main_box.visible)
	main.menu.close()

	# pause on focus loss (default on): opens the menu once; off: nothing
	PauseMenu.set_pause_on_focus_loss(true)
	var opened: bool = main.pause_on_focus_loss()
	var paused: bool = get_tree().paused and main.menu.visible
	var again: bool = main.pause_on_focus_loss()
	main.menu.close()
	PauseMenu.set_pause_on_focus_loss(false)
	var off_opened: bool = main.pause_on_focus_loss()
	PauseMenu.set_pause_on_focus_loss(true)
	_check("focus loss opens the menu (%s, paused %s), not twice (%s), not when off (%s)" % [opened, paused, again, off_opened],
		opened and paused and not again and not off_opened and not main.menu.visible)

	# Options shows both toggles
	var om := OptionsMenu.new()
	main.menu.add_child(om)
	var labels: Array = om.find_children("*", "CheckBox", true, false).map(func(c): return c.text)
	_check("Options lists the autosave and focus-pause toggles", I18n.ui("opt_autosave") in labels
		and I18n.ui("opt_focus_pause") in labels)
	om.close()

	# F9: the first press in play only asks, the second (within 2 s) loads
	var old := main
	var first_f9: bool = main.quick_load()
	var msg: String = main.hud.current_message()
	var second_f9: bool = main.quick_load()
	await _frames(10)
	var now := get_tree().current_scene
	_check("F9 twice: first asks ('%s'), second loads (%s, reloaded %s)" % [msg, second_f9, now != old],
		not first_f9 and msg == I18n.ui("confirm_quick_load") and second_f9 and now != old and not get_tree().paused)
	# the death menu's autosave button loads the newest autosave
	main = get_tree().current_scene
	if not _is_main(main):
		return
	main._dead = true
	main.menu.open(true)
	old = main
	main.menu._buttons["menu_autosave"].pressed.emit()
	await _frames(10)
	now = get_tree().current_scene
	_check("death menu: Load last autosave reloads the scene, unpaused", now != old and _is_main(now)
		and not get_tree().paused and not now._dead)
