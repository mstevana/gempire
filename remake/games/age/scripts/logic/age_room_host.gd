class_name AgeRoomHost
extends Control
## The host of AGE's 2D levels (the definition's `systems.rooms` scene, games/age/scenes/age_room_host.tscn):
## the room view (AgeRoom, games/age/rooms/) driven by the level's scripts (AgeLevelRuntime: event VM, timers,
## monologues), the 2D message box, the script sounds, the level's 3D world in the band (the arrival M3_00 over its
## sky / ground ramps; M2_01's, M5_00's and M9_00's ships over their backdrops; see `wants_band`), and the level changes (EXTERN 4/5, death, Esc in M3_00)
## through AgeMain.enter_level, which opens 3D levels in AgeMain and 2D ones here again.
##
## The room's clicks reach the VM through `fire_action(key, action)` (the adapter below); the VM drives the room
## with the runtime's signals (ANIM_START / SET / STOP / RESUME, HOTSPOT, SET_CLICK_ACTION) and the room's flag-8
## animation ends CALL their label (AgeRoom.anim_label_called). Esc: M3_00 skips to M1_00 (0357:0E4B); the
## epitaph (M9_00) goes back to the game selector when no shell is attached; the end (M2_01) is the shell's
## (AgeShell.end_input: a click opens the ending menu, as the original's game menu).
## Command line: --level=M6_00 (or --world=) starts a level directly (AgeMain.pending_level otherwise); not
## --room=, which makes AgeRoom run on its own (its viewer mode).

var level := ""
var state: Object
var room: Control          # AgeRoom
var runtime: AgeLevelRuntime
var strip: AgeMonologueStrip
var sound: AgeScriptSound
## The 3D band (SubViewport with the level's world and a camera on the runtime's camera object): M3_00 (no
## backdrop: the sky / ground ramps fill it) and the backdrop levels whose world holds a model (drawn over it).
var band: SubViewportContainer
var band_world: WorldLoader
var band_camera: Camera3D
## Remake looks: the band's objects and camera drawn between the 70 ms ticks (AgeTickLerp; F2 = the tick poses).
var tick_lerp: AgeTickLerp
var _leaving := false
## Diagnostics (tests/age_band_perf.tscn): milliseconds spent in each step of build() / _build_band().
var build_times := {}
var _bt := 0


class RoomVM extends RefCounted:
	var rt: AgeLevelRuntime

	func _init(p_rt: AgeLevelRuntime) -> void:
		rt = p_rt

	## AgeRoom's dispatch: a hotspot click A(-(1000 + i), click action), the right button A(WORLD, 0x46). The
	## room's entry (A(WORLD, 0x63)) is the runtime's own start, so it is not repeated here.
	func fire_action(key: int, action: int) -> void:
		if rt.vm and not (key == AgeEventVM.WORLD_KEY and action == AgeEventVM.ACT_FRESH):
			rt.vm.action(key, action)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# the band's camera after the runtime's tick (0) and the objects' drawing between ticks (AgeTickLerp, 60)
	process_priority = 61
	if prebuilding:
		return   # built step by step during the intro (prebuild_tick), started by adopt()
	_start()


## The host's start (from _ready, or from adopt() for a host prebuilt during the intro).
func _start() -> void:
	_lap("")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level=") or a.begins_with("--world="):
			level = a.substr(a.find("=") + 1).to_upper()
	if AgeMain.pending_level != "":
		level = AgeMain.pending_level
		AgeMain.pending_level = ""
	state = Game.state()
	if level == "":
		level = AgeTravel.START_LEVEL
	if "level" in state and state.level == "" and state.previous_level == "":
		state.new_game()
		AgeScriptStats.of(state).reset()
	Screenshot.maybe_capture(self, 60)
	build(level)


func build(p_level: String) -> void:
	level = p_level
	_lap("ready")
	var _keep := _take_preloaded()   # held until the band is built (its art scenes stay cached meanwhile)
	_lap("preloaded")
	if room == null:
		_make_room()
	_lap("room")
	runtime = AgeLevelRuntime.new()
	runtime.name = "Runtime"
	runtime.sequencer_attached = true
	add_child(runtime)
	if wants_band(level, room.needs_3d_band()):
		_build_band()   # (the parts a prebuild did are kept)
	runtime.setup(level, state, band_world)
	if band_world:
		# the arrival flight (and the ships over the backdrops) moved once per tick, i.e. 14 pictures a second in
		# the remake looks; drawn between ticks as the 3D levels (README "AGE drawing between ticks")
		tick_lerp = AgeTickLerp.new()
		tick_lerp.name = "TickLerp"
		tick_lerp.host = self
		tick_lerp.runtime = runtime
		tick_lerp.world = band_world
		tick_lerp.classic_prop = "band_classic"
		add_child(tick_lerp)
	_lap("runtime_setup")
	room.vm = RoomVM.new(runtime)
	runtime.anim_requested.connect(_on_anim)
	runtime.hotspot_changed.connect(func(i: int, on: bool): room.set_hotspot(i, on))
	runtime.click_action_changed.connect(func(c: int): room.set_click_action(c))
	# the pointer and the click test follow [0x2832] (VIEW_MODE), which the room loader clears (0357:0CCC) before
	# the entry action; the level script switches it on (AgeRoom.pointer_on)
	if "view_mode" in state:
		state.view_mode = 0
	room.set_pointer_on(false)
	runtime.view_mode_changed.connect(func(m: int, _sw: bool): room.set_pointer_on(m != 0))
	runtime.level_requested.connect(_on_level_requested)
	room.anim_label_called.connect(func(link: int): runtime.vm.label(link))
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	strip = AgeMonologueStrip.attach(runtime, layer)
	sound = AgeScriptSound.attach(runtime, self)
	runtime.process_ticks = true
	_lap("strip_sound")
	AgeShell.attach(self)  # the presentation shell: message box, sounds, Esc / death / ending menu, saves
	_lap("shell")
	var snap := AgeTravel.take_snapshot(state, level)
	_lap("snapshot")
	await runtime.start(snap)


## Threaded preload (2026-10-11): the intro asks for the arrival's scenes (this host's scene and the art scenes of
## the band's models) while it plays, so the cut from the intro to the flight does not load them on the main thread
## (measured, tests/age_arrival_perf.tscn: the band's world 330 -> 55 ms, the freeze ~0.8 -> ~0.5 s). build() takes
## them back (ResourceLoader.load_threaded_get waits for any still loading).
static var _preload_paths := PackedStringArray()


static func preload_level(lv: String) -> void:
	var def := Game.get_def("age")
	if def == null or not _preload_paths.is_empty():
		return
	var paths := PackedStringArray()
	var rooms := String(def.systems.get("rooms", ""))
	if rooms != "" and ResourceLoader.exists(rooms):
		paths.append(rooms)
	var wp := AgeMain.world_path(lv)
	if FileAccess.file_exists(wp):
		var d = JSON.parse_string(FileAccess.get_file_as_string(wp))
		if d is Dictionary:
			for o in d.get("objects", []):
				var m := String(o.get("item_model", ""))
				var p := def.art_scene(m if m != "" else String(o.get("model", "")))
				if not p in paths and ResourceLoader.exists(p):
					paths.append(p)
	for p in paths:
		if ResourceLoader.load_threaded_request(p) == OK:
			_preload_paths.append(p)


static func _take_preloaded() -> Array:
	var out := []
	for p in _preload_paths:
		if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			var r := ResourceLoader.load_threaded_get(p)
			if r:
				out.append(r)
	_preload_paths.clear()
	return out


func _on_anim(op: int, seq: int, flags: int, link: int) -> void:
	match op:
		0x33: room.anim_start(seq, flags, link)
		0x34: room.anim_set(seq, flags, link)
		0x35: room.anim_stop(seq)
		0x36: room.anim_resume(seq)


func _on_level_requested(target: String, cache_current: bool) -> void:
	if _leaving:
		return
	_leaving = true
	AgeTravel.leave.call_deferred(runtime, target, cache_current)


func _unhandled_input(event: InputEvent) -> void:
	if prebuilding or runtime == null:
		return
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		return
	get_viewport().set_input_as_handled()
	if level == AgeTravel.ARRIVAL_LEVEL:
		runtime.request_level(AgeTravel.ESC_TARGET, false)
	elif level == "M9_00":
		Game.to_selector()   # (the shell's menu takes Esc first when it is attached; M2_01: AgeShell.end_input)


# ------------------------------------------------------------------ the 3D band

## The room loop (0357:0EFA..1225) draws every 2D level's 3D world each pass: the behaviour tick (2ED1:093F), then
## the backdrop rows 0..h-1 into the 320 x h buffer [0x2436] (2524:044D; no backdrop, M3_00: the sky / ground
## ramps, 1DEE:1176), the world's ground polygons (33B9:01C4), the ANI layers (0357:06D4), and last the objects
## (2CAA:000D, the 3D levels' culling and painter with the camera [0x2446] = the first id-1 object, the world's
## focal w3C and pitch w3A): the objects are drawn OVER the backdrop and the animations. A band is built when the
## level has no backdrop or its world has a model to draw: anything but NULOS markers (one point, hidden as in
## the 3D levels) and the first id-1 object (the camera, hidden at load). M2_01 (VAISSEAU flying into the bay),
## M5_00 (VAISSEAU's three crossings) and M9_00 (VAISSEAU and VEHIC01) have one; M6_00..M6_04 hold only NULOS
## markers, items placeholders and the hidden camera FORMEC.
static func wants_band(p_level: String, no_backdrop: bool) -> bool:
	if no_backdrop:
		return true
	var f := FileAccess.open(AgeMain.world_path(p_level), FileAccess.READ)
	if f == null:
		return false
	var d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary):
		return false
	var cam_seen := false
	for o in d.get("objects", []):
		var id := int(o.get("id", 0))
		if id == 1 and not cam_seen:
			cam_seen = true
			continue
		var mname := String(o.get("model", "")).get_basename().to_upper()
		if mname != "" and mname != "NULOS":
			return true
	return false


## True when the band draws over the room's backdrop (transparent, no sky / ground).
var band_over_backdrop := false

## The band's palette: the 2D level's own CLT (M3_00: 2S3_00.CLT, byte-identical to JOUR_1.CLT, i.e. Shade's day
## sky and ground; the planet-3 JOUR / NUIT blend is not used: DOSBox 2026-10-04 shows exactly JOUR_1's ramps).
var band_palette: AgePalette
var band_classic := true
var _band_env: Environment
var _band_sky_classic: ShaderMaterial
var _band_sky_remake: ProceduralSkyMaterial
var _band_sun: DirectionalLight3D
var band_polys: MeshInstance3D
## Remake looks of a band with its own ground (M3_00, 2026-10-08): the remade ground, roads, acid, sky, horizon
## and sun of the 3D levels (AgeEnvArt on a host like the interlude's; M3_00 takes M1_00's Shade look) instead of
## the plain grey plane and the procedural ramp sky. F2 keeps the original ramps, ground polygons and flat models.
var band_env_host: AgeInterlude.EnvHost
var band_env_art: AgeEnvArt


## The arrival's fixed time of day for AgeEnvArt's sun and sky: its CLT (2S3_00 = JOUR_1) is Shade's daylight
## whatever the clock, so the light stays at the new game's clock (90, midday) instead of following AgeState.
class BandDay extends RefCounted:
	var clock := 90


func _build_band() -> void:
	if band == null:
		_build_band_world()
	if not _band_env_done:
		_build_band_env()


var _band_env_done := false


func _build_band_world() -> void:
	var pal := AgePalette.from_clt(room.data.palette_name if room.data.palette_name != "" else "JOUR_1.CLT")
	band_palette = pal
	Model3D.vga_palette = pal.colors
	Model3D.vga_material = pal.material(false)
	band = SubViewportContainer.new()
	band.name = "Band3D"
	band.stretch = true
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	band_over_backdrop = not room.needs_3d_band()
	vp.transparent_bg = band_over_backdrop
	Display.register_aa(vp)   # the main view's anti-aliasing; none in the classic look (Display.classic_look)
	band.add_child(vp)
	band_world = WorldLoader.new()
	vp.add_child(band_world)
	band_world.load_world(AgeMain.world_path(level))
	_lap("band_world")
	SpriteBillboard.focal = float(band_world.data.header.get("w3C", 200))
	band_polys = AgeGroundPolys.build(band_world.data, pal.material(false))  # the roads (classic look)
	if band_polys:
		band_world.add_child(band_polys)
	_band_env = Environment.new()
	_band_env.background_mode = Environment.BG_CLEAR_COLOR if band_over_backdrop else Environment.BG_SKY
	_band_env.sky = Sky.new()
	_band_env.ambient_light_color = Color(0.55, 0.55, 0.6)
	_band_sky_classic = ShaderMaterial.new()
	_band_sky_classic.shader = load("res://shaders/age_classic_sky.gdshader")
	_band_sky_remake = ProceduralSkyMaterial.new()
	var sky := pal.sky_ramp()
	var ground := pal.ground_ramp()
	var sr := PackedVector3Array()
	var gr := PackedVector3Array()
	for c in sky:
		var l := c.srgb_to_linear()
		sr.append(Vector3(l.r, l.g, l.b))
	for c in ground:
		var l := c.srgb_to_linear()
		gr.append(Vector3(l.r, l.g, l.b))
	_band_sky_classic.set_shader_parameter("sky_ramp", sr)
	_band_sky_classic.set_shader_parameter("ground_ramp", gr)
	_band_sky_classic.set_shader_parameter("rows", float(room.data.view_height))
	_band_sky_remake.sky_top_color = sky[0]
	_band_sky_remake.sky_horizon_color = sky[15]
	_band_sky_remake.ground_horizon_color = ground[0]
	_band_sky_remake.ground_bottom_color = ground[15]
	var we := WorldEnvironment.new()
	we.environment = _band_env
	vp.add_child(we)
	_band_sun = DirectionalLight3D.new()
	_band_sun.rotation_degrees = Vector3(-55, 35, 0)
	vp.add_child(_band_sun)
	band_camera = Camera3D.new()
	band_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	band_camera.projection = Camera3D.PROJECTION_FRUSTUM
	band_camera.near = 0.05
	band_camera.far = 4000.0
	vp.add_child(band_camera)
	band_camera.make_current()


func _build_band_env() -> void:
	_band_env_done = true
	var pal := band_palette
	var vp: SubViewport = band.get_child(0)
	var we: WorldEnvironment = null
	for ch in vp.get_children():
		if ch is WorldEnvironment:
			we = ch
	if not band_over_backdrop and AgeEnvArt.has_level(level):
		band_env_host = AgeInterlude.EnvHost.new()
		band_env_host.name = "BandEnv"
		band_env_host.level = level
		band_env_host.loader = band_world
		band_env_host.state = BandDay.new()
		band_env_host.palette = pal
		band_env_host.environment = _band_env
		band_env_host._world_env = we
		band_env_host._sun = _band_sun
		band_env_host.classic_look = band_classic
		vp.add_child(band_env_host)
		band_env_art = AgeEnvArt.attach(band_env_host)
	_lap("band_env")
	set_classic_look(band_classic)
	_lap("band_look")


func _lap(key: String) -> void:
	var now := Time.get_ticks_usec()
	if key != "" and _bt != 0:
		build_times[key] = (now - _bt) / 1000.0
	_bt = now


## The shell's look switch (F2): classic = the original's flat palette models, no art, the level's sky / ground
## ramps (age_classic_sky.gdshader, as AgeMain's classic look); remake = the art, lit models, a sky from the ramps.
func set_classic_look(on: bool) -> void:
	band_classic = on
	Display.set_classic_look(on)   # F2: no anti-aliasing (README "Anti-aliasing")
	if band_world == null:
		return
	var mat := band_palette.material(not on)
	Model3D.vga_material = mat
	for wo in band_world.objects:
		if wo.visual and wo.model and wo.model.version >= 5:
			wo.visual.material_override = mat
	SpriteBillboard.classic = on
	var g := band_world.get_node_or_null("Ground")
	if g:
		# the original draws the ramps and the ground polygons (as AgeMain's classic look); over a backdrop the
		# backdrop is the scenery (its remade picture in the remake look)
		g.visible = not on and not band_over_backdrop
	if band_polys:
		band_polys.visible = on
	if is_inside_tree():
		get_tree().call_group("age_art", "set_classic_look", on)
	_band_env.sky.sky_material = _band_sky_classic if on else _band_sky_remake
	_band_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if on else Environment.TONE_MAPPER_FILMIC
	_band_env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED if on 		else (Environment.AMBIENT_SOURCE_COLOR if band_over_backdrop else Environment.AMBIENT_SOURCE_SKY)
	_band_sun.visible = not on and band_env_art == null
	if band_env_art:
		band_env_host.classic_look = on
		band_env_art.set_classic(on)
	if not on:
		_update_band_culling(true)


## The original's projection centre row of a view `rows` high for the world's pitch word +0x3A (as GE's
## 45 + pitch * 45 >> 7 for its 90-row view, scaled to the band; Cockpit.classic_centre_row).
static func centre_row(pitch: int, rows: int) -> float:
	var half := rows / 2
	return half + ((pitch * half) >> 7)


func _process(_delta: float) -> void:
	if band == null or runtime == null or runtime.actors == null:
		return
	var r: Rect2 = room.band_rect()
	band.position = r.position
	band.size = r.size
	var c := runtime.camera_obj()
	if c:
		band_camera.transform = _band_camera_pose(c)
		var h := float(room.data.view_height)
		_band_frustum(h)
		_update_band_rows(h)
		_update_band_culling(not band_classic)
		if band_classic and not band_over_backdrop:
			var fwd := -band_camera.global_transform.basis.z
			fwd.y = 0.0
			var hz := 0.5
			if fwd.length() > 0.001:
				var far := band_camera.global_position + fwd.normalized() * 1000.0
				if not band_camera.is_position_behind(far):
					hz = band_camera.unproject_position(far).y / maxf(band.size.y, 1.0)
				else:
					hz = 0.0 if band_camera.rotation.x < 0.0 else 1.0
			_band_sky_classic.set_shader_parameter("horizon", clampf(hz, -1.0, 2.0))


## The camera object's drawn pose: its tick pose in F2 (the original draws one picture per tick); in the remake
## looks lerp(previous tick, last tick, AgeTickLerp.alpha()), one tick behind as the 3D levels' cut-scene camera,
## with a snap on a jump (several ticks in one frame, a move over JUMP_UNITS or a turn over JUMP_DEG, a pose
## changed outside the ticks).
var _cam_tick := -1
var _cam_prev := Transform3D.IDENTITY
var _cam_cur := Transform3D.IDENTITY


func _band_camera_pose(c: WorldObj) -> Transform3D:
	var x := AgeTickLerp.xform(c.pos, c.m)
	if tick_lerp == null or not tick_lerp.active():
		_cam_tick = -1
		_cam_cur = x
		return x
	var t := runtime.ticks
	if t != _cam_tick or not x.is_equal_approx(_cam_cur):
		var snap := _cam_tick < 0 or t - _cam_tick != 1 			or x.origin.distance_to(_cam_cur.origin) > AgeTickLerp.JUMP_UNITS * Model3D.unit_scale 			or x.basis.get_rotation_quaternion().angle_to(_cam_cur.basis.get_rotation_quaternion()) > deg_to_rad(AgeTickLerp.JUMP_DEG)
		_cam_prev = x if snap else _cam_cur
		_cam_cur = x
		_cam_tick = t
	return _cam_prev.interpolate_with(_cam_cur, tick_lerp.alpha())


## Off-axis frustum: focal f pixels over the band's `h` rows, the centre row moved by the pitch word.
func _band_frustum(h: float) -> void:
	var f := SpriteBillboard.focal
	var row := centre_row(int(band_world.data.header.get("w3A", 0)), int(h))
	band_camera.size = band_camera.near * h / f
	band_camera.frustum_offset = Vector2(0.0, band_camera.near * (row - h * 0.5) / f)  # axis on row `row`


# ------------------------------------------------------------------ prebuild during the intro

## The cut from the intro to the arrival flight (user request 2026-10-11, "cut the freeze further"): while the
## intro shows a still picture (its menu once the strips slid in, the long logo) the next level's host is built
## ahead, one step per frame, beside the intro (a hidden, disabled child of the root): the 2D room, the band's world,
## its remade environment, then the band is drawn for a few frames from the flight's first view (hidden,
## UPDATE_ALWAYS) so its shader pipelines compile there (also the ~2.5 s of a first run after a shader / driver
## change). AgeMain.enter_level takes it (take_prebuilt) and adopt() makes it the current scene and runs the rest
## of the build (runtime, shell, start), so the cut only does what is left. Whatever was not prebuilt (the player
## pressed on at once) is built at the cut as before.
static var prebuilt: AgeRoomHost
var prebuilding := false
var _pre_step := 0
var _pre_frames := 0
var _pre_keep := []


## Called by the intro every frame; `may_work`: the screen is still, a step may take a while.
static func prebuild_tick(from: Node, lv: String, may_work: bool) -> void:
	if prebuilt != null and not is_instance_valid(prebuilt):
		prebuilt = null
	if prebuilt == null:
		if not may_work or not _preloads_ready() or "--no-prebuild" in OS.get_cmdline_user_args():
			return
		var def := Game.get_def("age")
		var rooms := String(def.systems.get("rooms", "")) if def else ""
		if rooms == "" or not ResourceLoader.exists(rooms):
			return
		var h: AgeRoomHost = load(rooms).instantiate()
		h.name = "AgeRoomHostPrebuilt"
		h.prebuilding = true
		h.level = lv
		h.visible = false
		h.process_mode = Node.PROCESS_MODE_DISABLED   # no input, no _process until adopted
		prebuilt = h
		from.get_tree().root.add_child(h)
		return
	if may_work or prebuilt._pre_step >= 4:
		prebuilt._prebuild_step()


static func _preloads_ready() -> bool:
	for p in _preload_paths:
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
	return true


## How far the prebuild got (0 none, 1 room, 2 band world, 3 environment, 4 drawing, 5 done); tests / tools.
static func prebuild_progress() -> int:
	return prebuilt._pre_step if prebuilt != null and is_instance_valid(prebuilt) else 0


func _prebuild_step() -> void:
	var t0 := Time.get_ticks_usec()
	var step := _pre_step
	match _pre_step:
		0:
			_pre_keep = _take_preloaded()
			_make_room()
			room.process_mode = Node.PROCESS_MODE_DISABLED
			_pre_step = 1 if wants_band(level, room.needs_3d_band()) else 5
		1:
			_build_band_world()
			band.process_mode = Node.PROCESS_MODE_ALWAYS   # the env art / ground detail follow the band camera
			_pre_step = 2
		2:
			_build_band_env()
			set_classic_look(_settings_classic())
			_pre_step = 3
		3:
			# the flight's first view: the camera object (the first id-1 object) at its start pose
			for wo in band_world.objects:
				if wo.id == 1:
					band_camera.transform = AgeTickLerp.xform(wo.pos, wo.m)
					break
			var r: Rect2 = room.band_rect()
			band.size = r.size if r.size.x > 8.0 else Vector2(1600, 600)
			_band_frustum(float(room.data.view_height))
			(band.get_child(0) as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS
			_pre_frames = 0
			_pre_step = 4
		4:
			_pre_frames += 1
			if _pre_frames >= 4:   # drawn (and its pipelines compiled) a few times
				(band.get_child(0) as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
				_pre_step = 5
		_:
			return
	build_times["pre_%d" % step] = build_times.get("pre_%d" % step, 0.0) + (Time.get_ticks_usec() - t0) / 1000.0


static func _settings_classic() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hud="):
			return a.substr(6) == "classic"
	var cfg := ConfigFile.new()
	cfg.load(Game.settings_path())
	return str(cfg.get_value("display", "cockpit", "modern")) == "classic"


## AgeMain.enter_level: the prebuilt host for `lv` (null if none, another level, or nothing built yet).
static func take_prebuilt(lv: String) -> AgeRoomHost:
	var h := prebuilt
	prebuilt = null
	if h == null or not is_instance_valid(h):
		return null
	if h.level != lv or h._pre_step == 0 or not h.is_inside_tree():
		h.queue_free()
		return null
	return h


## Makes this prebuilt host the current scene (the old one, the intro, is freed) and finishes its build.
func adopt() -> void:
	var tree := get_tree()
	var old := tree.current_scene
	prebuilding = false
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	if room:
		room.process_mode = Node.PROCESS_MODE_INHERIT
	if band:
		band.process_mode = Node.PROCESS_MODE_INHERIT
		(band.get_child(0) as SubViewport).render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	tree.current_scene = self
	if old and old != self:
		old.queue_free()
	name = "AgeRoomHost"   # as the scene's root (the intro's node name is gone at the end of the frame)
	_pre_keep = []
	_start()


## The intro left without the flight (game switch, quit): the prebuilt host goes too.
static func drop_prebuilt() -> void:
	if prebuilt != null and is_instance_valid(prebuilt):
		prebuilt.queue_free()
	prebuilt = null


func _make_room() -> void:
	room = load("res://games/age/rooms/age_room.tscn").instantiate()
	add_child(room)
	room.load_room(level)


## The band's flat palette material gets the classic row grid (age_palette_flat.gdshader, as AgeShell does for a
## 3D level): gradient faces band per original screen row from the face's top row (350F:04DF), the band's
## `rows` (the room's view height) spanning the SubViewport, view row 0 at its top (the faces clip there).
## Remake look: 0 (the height-relative ramp of the lit material is not affected anyway).
func _update_band_rows(rows: float) -> void:
	if band_palette == null:
		return
	var m := band_palette.material(false)
	var r := rows if band_classic else 0.0
	var cur = m.get_shader_parameter("classic_rows")
	if cur == null or float(cur) != r:
		m.set_shader_parameter("classic_rows", r)
		m.set_shader_parameter("classic_row0", 0.0)


## Classic look: the 3D levels' culling and far fill in the band too (the same 2CAA:003E / 2B22:0531 code; see
## AgeMain.update_view_range / update_far_interlace): an object is drawn only while |dx| and |dz| from the camera
## are below its radius + the world's view range, and gets the interlaced fill (odd view rows, colour & 15) once
## its view depth minus radius passes view range x 12 >> 4 (high detail). `off` (remake look) shows everything and
## clears the flags. Returns the number of objects flagged far.
var _band_far := {}
var _band_cull := {}
var _band_base := {}


func _update_band_culling(off: bool) -> int:
	if band_world == null:
		return 0
	var c := runtime.camera_obj() if runtime and runtime.actors else null
	var vr := int(band_world.data.get("header", {}).get("view_range", 900))
	var thr := (vr * AgeMain.FAR_D32) >> 4
	var inv := band_camera.global_transform.affine_inverse() if band_camera.is_inside_tree() else Transform3D()
	var n := 0
	for wo in band_world.objects:
		if wo.visual == null or wo.model == null:
			continue
		var key := wo.visual.get_instance_id()
		var rad := int(wo.model.sprite.get("radius", 0)) if wo.model.is_sprite() else wo.model.radius()
		var cull := false
		if not off and c:
			cull = not (absf(wo.pos.x - c.pos.x) < vr + rad and absf(wo.pos.z - c.pos.z) < vr + rad)
		if not _band_base.has(key):
			_band_base[key] = wo.visual.visible   # as loaded (NULOS markers stay hidden)
		if bool(_band_cull.get(key, false)) != cull:
			_band_cull[key] = cull
			wo.visual.visible = bool(_band_base[key]) and not cull
		if wo.model.is_sprite():
			continue
		var far := false
		if not off and not cull and wo.root and wo.root.visible:
			far = int(-(inv * wo.visual.global_position).z / Model3D.unit_scale) - rad > thr
		if far:
			n += 1
		if bool(_band_far.get(key, false)) != far:
			_band_far[key] = far
			wo.visual.set_instance_shader_parameter("far_interlace", 1.0 if far else 0.0)
	return n
