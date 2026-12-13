class_name AgeMain
extends Node3D
## Advanced Galactic Empire's 3D host (games/age/scenes/age_main.tscn, the definition's main_scene): builds one
## 3D level (M1_00 city, M1_01 prison, M2_00 fortress, M4_00 desert, M4_01 robot complex, and the stand-alone
## scene M2_09) from the shared loaders and lets the player drive the FORMEC (AgePlayer) with AGE's parameters.
## The level's scripts run through AgeMainScripts (games/age/scripts/logic/: AGE event VM, behaviour VM, timers,
## monologues, travel; README "AGE scripts and travel"); `--no-scripts` gives a free walk (builds made by tests
## with `manual` stay inert unless they set scripts_on).
##
## Command line (after `--`): --game=age --world=M1_00 (any 3D world of games/age/data/worlds/; also --level=),
##   --hud=classic|modern (F2's look for this run), --at=x,z (original units) --look=yaw,pitch (degrees),
##   --clock=t (time of day 0..359), --external (outside view), --noclip, --no-scripts, --screenshot=path,
##   --shot-frames=N.
## Levels: with no --world the game starts at the definition's start_level (M3_00, a 2D room); 2D levels go to
## the definition's `systems.rooms` scene when it exists (AgeMain.enter_level), otherwise to the first 3D level
## the arrival leads to (M1_00).
##
## Host interface the event VM and the other AGE systems use: world / loader (WorldLoader), actors
## (ActorSystem), vm (EventVM), state (AgeState), palette (AgePalette), player (AgePlayer), collision
## (AgeCollision), player_obj() (the id-1 object, kept on the player), show_message(text), play_sound(...),
## is_drawn(obj), apply_fx(obj), ask_yes_no(text), set_classic_look(on), goto_level(name, cache).

## The level the next AGE 3D scene builds (set by enter_level / travel; "" = the command line or the start).
static var pending_level := ""

var level := ""
var state: AgeState
var loader: WorldLoader
var actors: ActorSystem
var vm: EventVM
var palette: AgePalette
var player: AgePlayer
var collision: AgeCollision
var classic_look := false
var scripts_on := false
## The level's scripts (AgeMainScripts: event VM, behaviour VM, timers, travel) when scripts_on.
var scripts: AgeMainScripts
## AGE gameplay (games/age/scripts/gameplay/: stats, selector, combat, Beings and creatures; README "AGE gameplay").
var gameplay: AgeGameplay
## The presentation shell (cockpit / HUD, Esc menu, saves, sounds, docs computer; games/age/scripts/shell/).
var shell: AgeShell
## AGE art pass: the remade ground / roads, sky, horizon and day / night light of the remake look
## (games/age/scripts/art/age_env_art.gd; null for a level without one).
var env_art: AgeEnvArt
## Tests: _ready does nothing (no command line, no scene change); the caller runs build(level).
var manual := false
var environment: Environment
var _world_env: WorldEnvironment
var _sun: DirectionalLight3D
var _sky_remake: ProceduralSkyMaterial
var _sky_classic: ShaderMaterial
var _ground: Node3D
## The classic look's flat ground polygons (AgeGroundPolys; null when the world has none).
var ground_polys: MeshInstance3D
var _message: Label
var _msg_left := 0.0
var _menu: Control
var _weight := -1

var world: WorldLoader:
	get: return loader


## Opens a level: 3D levels in this host, 2D ones in the definition's rooms scene (if any).
static func enter_level(name: String) -> void:
	var def := Game.get_def("age")
	var tree := Engine.get_main_loop() as SceneTree
	pending_level = name
	var lv: Dictionary = def.levels.get(name, {})
	if String(lv.get("kind", "3d")) == "2d":
		var pre := AgeRoomHost.take_prebuilt(name)   # built during the intro (AgeRoomHost "prebuild")
		if pre:
			pre.adopt()
			return
		var rooms := String(def.systems.get("rooms", ""))
		if rooms != "" and ResourceLoader.exists(rooms):
			tree.change_scene_to_file(rooms)
			return
		pending_level = "M1_00"  # no 2D rooms yet: the arrival (M3_00) leads to the city
	tree.change_scene_to_file(def.main_scene)


## The 3D worlds a level name can open (17 .3DW exports; the 3D levels and the stand-alone M2_09).
static func world_path(name: String) -> String:
	return Game.get_def("age").data("worlds/%s.json" % name)


func _ready() -> void:
	if manual:
		return
	var at = null
	var look = null
	var clock := -1
	var hud := ""
	var external := false
	var noclip := false
	scripts_on = true  # the level scripts run in the game; --no-scripts = free walk
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--world=") or a.begins_with("--level="):
			level = a.substr(a.find("=") + 1).to_upper()
		elif a.begins_with("--at="):
			var p := a.substr(5).split(",")
			at = Vector2(float(p[0]), float(p[1]))
		elif a.begins_with("--look="):
			var p := a.substr(7).split(",")
			look = Vector2(float(p[0]), float(p[1]) if p.size() > 1 else 0.0)
		elif a.begins_with("--clock="):
			clock = int(a.substr(8))
		elif a.begins_with("--hud="):
			hud = a.substr(6)
		elif a == "--external":
			external = true
		elif a == "--noclip":
			noclip = true
		elif a == "--scripts":
			scripts_on = true
		elif a == "--no-scripts":
			scripts_on = false
	if pending_level != "":
		level = pending_level
		pending_level = ""
	state = Game.state() as AgeState
	if level == "" and state.level == "" and state.previous_level == "" and not "--skip-intro" in OS.get_cmdline_user_args() 			and Game.def.system("intro") != null:
		AgeIntro.start_new_game.call_deferred()  # a new game: the intro first (AgeIntro, then the start level)
		return
	if level == "":
		level = AgeState.level_name_of(int(Game.def.start_level))  # 300 = M3_00 (the original keeps level codes)
	if String(Game.def.levels.get(level, {}).get("kind", "3d")) == "2d" or not FileAccess.file_exists(world_path(level)):
		if not FileAccess.file_exists(world_path(level)):
			push_warning("AgeMain: no 3D world %s" % level)
		enter_level.call_deferred(level if FileAccess.file_exists(world_path(level)) else "M1_00")
		return
	if state.level == "" and state.previous_level == "":
		state.new_game()
	if clock >= 0:
		state.set_clock(clock)
	build(level)
	if at != null:
		var g := WorldLoader.to_godot([at.x, 0, at.y])
		player.global_position = Vector3(g.x, player.global_position.y, g.z)
	if look != null:
		player.rotation.y = deg_to_rad(look.x)
		player.camera.rotation.x = deg_to_rad(look.y)
	player.noclip = noclip
	if external:
		player.set_external(true)
	set_classic_look(hud == "classic" if hud != "" else _saved_classic())
	Screenshot.maybe_capture(self, 60)


## Builds level `name` (the world, the logic data, palette, collision, the player). Separate from _ready so
## tests can build each level in turn.
func build(name: String) -> void:
	level = name
	if state == null:
		state = Game.state() as AgeState
	state.load_level(name)
	palette = AgePalette.for_level(name)
	sub_flat = sub_level_flat(name)
	_weight = state.night_weight()
	palette.set_weight(_weight)
	Model3D.vga_palette = palette.colors
	Model3D.vga_material = palette.material(true)
	_setup_environment()
	loader = WorldLoader.new()
	add_child(loader)
	loader.load_world(world_path(name))
	SpriteBillboard.focal = float(loader.data.header.get("w3C", 200))
	_ground = loader.get_node_or_null("Ground")
	ground_polys = AgeGroundPolys.build(loader.data, palette.material(false))  # classic look's roads
	if ground_polys:
		ground_polys.visible = classic_look
		loader.add_child(ground_polys)
	_items_in_level()
	_collect_range_objs()
	AgeStats.install(state)  # AGE gameplay: the stats object the runtime and the VM's STAT ops share
	if scripts_on and not state.level_data.is_empty():
		scripts = AgeMainScripts.attach(self, name)  # sets actors / vm (games/age/scripts/logic/)
	else:
		actors = ActorSystem.new()
		add_child(actors)
		actors.bind(loader)
		actors.set_process(false)
		vm = EventVM.new()
		add_child(vm)
		if not state.level_data.is_empty():
			vm.setup(self, state.level_data)
		vm.set_process(false)
	collision = AgeCollision.build(loader.data, state.level_data.get("params_named", {}))
	add_child(collision)
	build_repeaters()
	player = AgePlayer.create()
	player.collision = collision
	var st := loader.player_start
	var eye := player.eye
	player.position = Vector3(st.origin.x, st.origin.y - eye, st.origin.z)
	player.rotation.y = st.basis.get_euler().y
	add_child(player)
	# the player's camera is the view: the scripts' CutsceneCamera entered the tree first and Godot made it
	# current then (the first camera of a viewport), so every scripted 3D level showed a plain 75-degree
	# perspective at the start point instead of the cockpit's frustum (DOSBox check 2026-10-04: M1_00's start)
	if player.camera:
		player.camera.make_current()
	player.menu_requested.connect(_open_menu)
	_build_hud()
	state.clock_changed.connect(_on_clock)
	env_art = AgeEnvArt.attach(self)  # AGE art pass (after _on_clock: it reads the palette that sets)
	gameplay = AgeGameplay.attach(self)  # AGE gameplay: stats, selector, combat, Beings, creatures
	if scripts:
		scripts.start()
	shell = AgeShell.attach(self)


## Classic look in a sub-level (M1_01, M4_01, M2_01, M2_09: level number != 0): the sky and the ground are flat,
## sky = base colour [world +0x36], ground = base colour [world +0x38] of the planet's 16 base colours as loaded
## (116C:1794..18E6 copies them over the JOUR / NUIT sky and ground ramps instead of loading JOUR_p / NUIT_p, so
## the day / night blend changes nothing); M1_01 / M4_01 / M2_01: 0 / 0, black (indoor); M2_09: 8 / 5. Empty in
## an outdoor level (sub 0: the JOUR / NUIT ramps). The remake look keeps its own skies.
var sub_flat: Array = []


func sub_level_flat(level_name: String) -> Array:
	if level_name.length() < 5 or int(level_name.substr(3, 2)) == 0:
		return []
	var path := world_path(level_name)
	var j = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var h: Dictionary = j.get("header", {}) if j is Dictionary else {}
	var b := AgePalette.base16(palette.planet if palette else 1)
	return [b[clampi(int(h.get("colour_36", 0)), 0, 15)], b[clampi(int(h.get("colour_38", 0)), 0, 15)]]


## Segment repeaters (level DAT section 3, format_level_dat.md §4.3; 1DEE:1E43..2090): along every .3DW segment
## the original places copies of the repeater object named by the segment's tag byte (M1_00: the GROPOTO plants;
## M2_00: GROPOTO2) every `spacing` units, at the multiples of the spacing strictly inside the segment, using a
## pool of 20 copies that follows the player. The remake look draws every copy at once (everything is drawn, as
## GE); the classic look (F2) uses the original's pool (`update_repeater_pool`): visuals only (the repeated objects
## have ids >= 600, never solid).
var repeaters: Node3D
var repeater_count := 0
## Classic look: the original's 20-copy pool (1DEE:1E43..222F) and what it needs per segment.
var repeater_pool: Node3D
const REPEATER_POOL := 20
var _pool_segs: Array = []      # [{x, lo, hi, sp, model, y}] in the .3DW segment order (vertical segments only)
var _pool_nodes: Array = []     # [{model, node}] created on demand
var _pool_at := Vector2i(1 << 30, 1 << 30)
var _pool_half := 0


## The classic look's repeater copies, as the original places them near the player (1DEE:1E43; DOSBox 2026-10-04,
## M1_00's start: the trees seen at headings 180 and 126 are exactly these): the box half-size is view range x
## params word 0x32 >> 4 (M1_00: 900 x 8 >> 4 = 450 units); only segments with x1 == x2 (along z) get copies
## (the original's other branch tests x the wrong way round and places none: no tree on the horizontal segments,
## e.g. M1_00's z = 2900 edge of the start plaza); a segment strictly inside the box on x and overlapping it on z
## is clipped to the box and gets a copy at (lo / spacing truncated) x spacing + spacing, then every spacing while
## below hi; at most 20 copies in all, in segment order; the rest of the pool is hidden. Copies lie at the
## segment's x and the repeated object's y. High detail (spacing word 6; the low-detail spacing 250 and the
## 10-call refresh are not modelled: DOSBox shows the 100-unit spacing).
func update_repeater_pool(force := false) -> int:
	if repeater_pool == null:
		return 0
	var me := player_obj()
	if me == null:
		return 0
	var at := Vector2i(int(me.pos.x), int(me.pos.z))
	if at == _pool_at and not force:
		return -1
	_pool_at = at
	var n := 0
	var used := {}
	for s in _pool_segs:
		if n >= REPEATER_POOL:
			break
		var h := _pool_half
		if not (at.x - h < int(s.x) and int(s.x) < at.x + h and int(s.lo) < at.y + h and int(s.hi) > at.y - h):
			continue
		var lo := maxi(int(s.lo), at.y - h)
		var hi := mini(int(s.hi), at.y + h)
		var sp := int(s.sp)
		var v := (lo / sp) * sp + sp  # idiv: truncates toward zero
		while v < hi and n < REPEATER_POOL:
			var node := _pool_node(String(s.model), int(used.get(s.model, 0)))
			used[s.model] = int(used.get(s.model, 0)) + 1
			node.position = WorldLoader.to_godot([int(s.x), int(s.y), v])
			node.visible = true
			n += 1
			v += sp
	for e in _pool_nodes:
		var k := int(used.get(e.model, 0))
		if k > 0:
			used[e.model] = k - 1
		else:
			(e.node as Node3D).visible = false
	return n


## Classic look: the original's view culling (2CAA:003E..0386, the visible list): an object is drawn only when
## |dx| and |dz| from the view are both below its model radius (header word 5 / the sprite's radius) + the view
## range (.3DW header +0x28). DOSBox 2026-10-04, M1_00: the far districts and the birds on the horizon are not
## drawn (the remake drew everything). The per-model draw limit (header word 7, used only with the detail toggle
## [0xD21] off) is not modelled. The remake look draws everything.
var _range_objs: Array = []     # [[WorldObj, visible at load]]
var _range_on := false


func _collect_range_objs() -> void:
	_range_objs.clear()
	for wo in loader.objects:
		if wo.visual and wo.model:
			_range_objs.append([wo, wo.visual.visible])


func update_view_range(on: bool) -> void:
	if not on and not _range_on:
		return
	_range_on = on
	var vr := int(loader.data.get("header", {}).get("view_range", 900)) if loader and loader.data else 900
	var c := Vector3.ZERO
	var me := player_obj()
	if me:
		c = me.pos
	for e in _range_objs:
		var wo: WorldObj = e[0]
		if not is_instance_valid(wo.visual):
			continue
		var vis: bool = e[1]
		if on and vis:
			var r := vr + (int(wo.model.sprite.get("radius", 0)) if wo.model.is_sprite() else (int(wo.model.header[5]) if wo.model.header.size() > 5 else 0))
			vis = absf(wo.pos.x - c.x) < r and absf(wo.pos.z - c.z) < r
		if wo.visual.visible != vis:
			wo.visual.visible = vis


## Classic look: far objects are interlaced. The painter 2B22:0091 sets [0x435F] per object (2B22:0531..0546)
## when its view depth (the view-space z of its origin, original units) minus its radius (model +0x12 = header
## word 5) exceeds [0xD22] = view range x [0xD32] >> 4 (2CAA:01E4; [0xD32] = 12 in high detail [0x277E] = 1,
## which the remake always plays (8 in low detail), 16 while the missile flies, 07B9:035E); the polygon fill
## 32D0:0198 / 039C then uses 350F:0CB4 (odd view rows only, colour & 15 flat) instead of 350F:07FB. The
## dashboard views ([0x13B4] = 1), sprites (blitted by 2524:044D), lines and the ground polygons are never
## interlaced. DOSBox M4_01 (S W401): the COLONE 600 units ahead (600 - 100 > 450) is striped, the one 310
## ahead is not. The view range is the world's (+0x28): the original's [0xD26] also adapts to the frame rate
## (14D0:0BD3..0CF0, every 6th frame: -30 down to 300 when slow, +30 up to 900 when fast), not modelled.
const FAR_D32 := 12
const FAR_D32_MISSILE := 16
var _far_state := {}   # GeometryInstance3D instance id -> bool (the flag last set)


func far_threshold() -> int:
	var vr := int(loader.data.get("header", {}).get("view_range", 900)) if loader and loader.data else 900
	return (vr * (FAR_D32_MISSILE if missile_active() else FAR_D32)) >> 4


## True when an object at view depth `depth` (original units) with `radius` gets the interlaced fill.
func is_far(depth: float, radius: int) -> bool:
	return int(depth) - radius > far_threshold()


## Sets the `far_interlace` instance flag of every drawn polygon object (and its LOD child, and the repeater
## pool's copies) from the current camera; `off` clears them all. Returns the number flagged.
func update_far_interlace(off := false) -> int:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null and not off:
		return 0
	var inv := cam.global_transform.affine_inverse() if cam else Transform3D()
	var thr := far_threshold()
	var n := 0
	var list: Array = []
	for wo in loader.objects:
		if wo.visual and wo.model and not wo.model.is_sprite():
			list.append([wo.visual, wo.model.radius()])
	for e in _pool_nodes:
		var m := Model3D.load_model(String(e.model))
		if m and not m.is_sprite():
			list.append([e.node, m.radius()])
	for e in list:
		var gi := e[0] as GeometryInstance3D
		if gi == null or not is_instance_valid(gi):
			continue
		var far := false
		if not off and gi.is_visible_in_tree():
			var depth := -(inv * gi.global_position).z / Model3D.unit_scale
			far = int(depth) - int(e[1]) > thr
		if far:
			n += 1
		var key := gi.get_instance_id()
		if bool(_far_state.get(key, false)) != far:
			_far_state[key] = far
			gi.set_instance_shader_parameter("far_interlace", 1.0 if far else 0.0)
			var low := gi.get_node_or_null("LowDetail") as GeometryInstance3D
			if low:
				low.set_instance_shader_parameter("far_interlace", 1.0 if far else 0.0)
	return n


## The k-th pool copy of `model` (created on first use, in the classic palette material).
func _pool_node(model: String, k: int) -> Node3D:
	var seen := 0
	for e in _pool_nodes:
		if e.model == model:
			if seen == k:
				return e.node
			seen += 1
	var node := Model3D.instantiate(model)
	if node is MeshInstance3D:
		node.material_override = palette.material(false)
	repeater_pool.add_child(node)
	_pool_nodes.append({"model": model, "node": node})
	return node


func build_repeaters() -> void:
	var recs: Array = state.level_data.get("segment_repeaters_raw", [])
	var segs: Array = loader.data.get("segments", [])
	if recs.is_empty() or segs.is_empty():
		return
	repeaters = Node3D.new()
	repeaters.name = "Repeaters"
	add_child(repeaters)
	repeater_pool = Node3D.new()
	repeater_pool.name = "RepeaterPool"
	repeater_pool.visible = classic_look
	repeaters.visible = not classic_look
	add_child(repeater_pool)
	var params: Array = state.level_data.get("params", [])
	var p32 := int(params[25]) if params.size() > 25 else 16
	_pool_half = (int(loader.data.get("header", {}).get("view_range", 900)) * p32) >> 4
	for sg in segs:
		var tag := int(sg.get("tag", 0))
		if tag < 0 or tag >= recs.size() or int(recs[tag][0]) < 0:
			continue
		var obj := int(recs[tag][0])
		var sp := int(recs[tag][3])
		if sp <= 0 or obj >= loader.objects.size():
			continue
		var src: WorldObj = loader.objects[obj]
		if int(sg.x1) == int(sg.x2):
			_pool_segs.append({"x": int(sg.x1), "lo": mini(int(sg.z1), int(sg.z2)), "hi": maxi(int(sg.z1), int(sg.z2)),
				"sp": sp, "model": src.model_name, "y": int(src.pos.y)})
		var a := Vector2(sg.x1, sg.z1)
		var b := Vector2(sg.x2, sg.z2)
		var along_z := absf(b.y - a.y) >= absf(b.x - a.x)
		var lo := minf(a.y, b.y) if along_z else minf(a.x, b.x)
		var hi := maxf(a.y, b.y) if along_z else maxf(a.x, b.x)
		var v := (floori(lo / sp) + 1) * sp
		while v < hi:
			var t := (v - (a.y if along_z else a.x)) / ((b.y - a.y) if along_z else (b.x - a.x))
			var p := a.lerp(b, t)
			var node := Model3D.instantiate(src.model_name)
			node.position = WorldLoader.to_godot([p.x, src.pos.y, p.y])
			if node is MeshInstance3D and src.model and src.model.version >= 5:
				node.material_override = palette.material(not classic_look)
			repeaters.add_child(node)
			repeater_count += 1
			v += sp


## Item placeholders (ids >= 800) show only while their global item lies here, not carried
## (AgeState: home level / object; ITEM_PUT hides the object, ITEM_TAKE shows it at the player).
func _items_in_level() -> void:
	for o in loader.data.objects:
		if not o.has("item_model"):
			continue
		var wo: WorldObj = loader.objects[int(o.index)]
		wo.hidden = state.item_for_object(wo.index).is_empty()
		wo.sync()


# ------------------------------------------------------------------ host interface

## The player's own object (id 1, VEHIC01): its position follows the player (the original's camera IS it).
func player_obj() -> WorldObj:
	var i := loader.player_start_index if loader else -1
	return loader.objects[i] if i >= 0 and i < loader.objects.size() else null


func show_message(text: String) -> void:
	if shell:
		shell.show_message(text)
		return
	if _message == null:
		return
	_message.text = text
	_msg_left = 2.1  # 30 ticks, as GE (12CE:2251)
	_message.visible = text != ""


func ask_yes_no(_text: String) -> bool:
	if shell:
		return await shell.ask_yes_no(_text)   # (the scripts ask through their runtime, which the shell hooks)
	return true


func play_sound(_index: int, _obj: WorldObj, _rate: int, _count := 1, _at = null) -> void:
	if shell:
		shell.play_sound(_index, _count, _rate, _obj if _obj else _at)
	pass


## AGE gameplay: the dashboard buttons the shell calls on the host, forwarded to AgeGameplay.
func communicate() -> void:
	if gameplay:
		gameplay.communicate()
func adjust_screen(d: int) -> void:
	if gameplay:
		gameplay.adjust_screen(d)
func toggle_selector() -> void:
	if gameplay:
		gameplay.toggle_selector()
## Pointer mode: a left click in the 3D view at window point `p` (AgeGameplay.click_view).
func click_view(p: Vector2) -> Dictionary:
	return gameplay.click_view(p) if gameplay else {}
func empty_selector() -> void:
	if gameplay:
		gameplay.empty_selector()
func throw_selector() -> void:
	if gameplay:
		gameplay.throw_selector()
func swap_preselected(k: int) -> void:
	if gameplay:
		gameplay.swap_preselected(k)
## The dashboard's missile button (the original's F2): launches the missile camera (AgeGameplay / AgeMissile).
func missile_mode() -> void:
	if gameplay and not gameplay.missile.active:
		gameplay.start_missile()
func end_missile() -> void:
	if gameplay:
		gameplay.end_missile()
func missile_active() -> bool:
	return gameplay != null and gameplay.missile.active


## HUD overrides for the shell (AgeHudState.read): in missile mode the radar shows the oxygen spheres and the
## FORMEC around the camera and is drawn even when switched off (1DEE:0116..016E).
func hud_state() -> Dictionary:
	if gameplay and gameplay.missile.active:
		return {"radar": gameplay.missile_radar(), "radar_on": true, "heading": float(gameplay.missile.heading())}
	return {}


func is_drawn(wo: WorldObj) -> bool:
	return wo != null and not wo.hidden and not wo.in_store


func apply_fx(_o: WorldObj) -> void:
	pass


func goto_level(name: String, cache_current: bool) -> void:
	state.goto_level(name, cache_current)
	enter_level(name)


# ------------------------------------------------------------------ looks

func _saved_classic() -> bool:
	var cfg := ConfigFile.new()
	cfg.load(Game.settings_path())
	return int(cfg.get_value("display", "cockpit", 0)) == 1


## F2: the classic look = the original graphics (models flat in the level's VGA palette with the LOD switch,
## the original sky / ground ramps, sprites at their distance frames) or the remake look (lit models, a
## sky and sun following the clock). AGE's own cockpit (2OM) is not drawn yet.
func set_classic_look(on: bool) -> void:
	classic_look = on
	Display.set_classic_look(on)   # F2: no anti-aliasing, the original's pixels stay crisp (README "Anti-aliasing")
	SpriteBillboard.classic = on
	var mat := palette.material(not on)
	Model3D.vga_material = mat
	for wo in loader.objects:
		if wo.visual and wo.model and wo.model.version >= 5:
			wo.visual.material_override = mat
			_apply_lod(wo, on)
	if repeaters:
		for n in repeaters.get_children():
			if n is MeshInstance3D:
				n.material_override = mat
		repeaters.visible = not on
	if repeater_pool:
		repeater_pool.visible = on
		if on:
			update_repeater_pool(true)
	if loader:
		update_view_range(on)
		if not on:
			update_far_interlace(true)
	if _ground:
		_ground.visible = not on
	if ground_polys:
		ground_polys.visible = on
	if is_inside_tree():
		get_tree().call_group("age_art", "set_classic_look", on)  # AGE art roots (art/README.md "AGE art")
	environment.background_mode = Environment.BG_SKY
	environment.sky.sky_material = _sky_classic if on else _sky_remake
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR if on else Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = not on
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED if on else Environment.AMBIENT_SOURCE_SKY
	_sun.visible = not on
	_update_sky()
	if env_art:
		env_art.set_classic(on)


## Classic look: beyond view depth w6 only group w8 is drawn (2B22:0AC5..0AF0; w8 = -1: nothing). Approximated
## with the camera distance (Godot visibility ranges). Remake look: full detail always (as GE). The per-group
## distance cut-offs (2B22:0D97) are not ported.
func _apply_lod(wo: WorldObj, on: bool) -> void:
	var l: Array = wo.model.lod()
	var d := float(l[0]) * Model3D.unit_scale
	var use := on and d > 0.0
	wo.visual.visibility_range_end = d if use else 0.0
	var low: MeshInstance3D = wo.visual.get_node_or_null("LowDetail")
	if use and int(l[1]) >= 0 and low == null:
		low = MeshInstance3D.new()
		low.name = "LowDetail"
		low.mesh = wo.model.build_mesh_v5("low")
		wo.visual.add_child(low)
	if low:
		low.visible = use
		low.visibility_range_begin = d
		low.material_override = palette.material(false)


func _setup_environment() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	_sky_remake = ProceduralSkyMaterial.new()
	_sky_classic = ShaderMaterial.new()
	_sky_classic.shader = load("res://shaders/age_classic_sky.gdshader")
	environment.sky.sky_material = _sky_remake
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.8
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_density = 0.0015
	environment.fog_sky_affect = 0.3
	_world_env = WorldEnvironment.new()
	_world_env.environment = environment
	add_child(_world_env)
	_sun = DirectionalLight3D.new()
	_sun.name = "Sun"
	_sun.shadow_enabled = true
	add_child(_sun)
	_update_sky()


## Sky, sun and fog from the palette and the clock (remake look); the classic sky's ramps (classic look).
func _update_sky() -> void:
	if palette == null:
		return
	var sky := palette.sky_ramp()
	var ground := palette.ground_ramp()
	var night := float(palette.weight) / 32.0
	_sky_remake.sky_top_color = sky[0]
	_sky_remake.sky_horizon_color = sky[15]
	_sky_remake.ground_horizon_color = ground[0]
	_sky_remake.ground_bottom_color = ground[0].darkened(0.5)
	_sky_remake.sky_energy_multiplier = lerpf(1.0, 0.25, night)
	environment.fog_light_color = sky[15]
	# the sun: noon at clock 90 (the middle of the day 17..163), set at ~180
	var a := deg_to_rad((state.clock - 90) * 1.0)
	var elev := maxf(cos(a), 0.0) * 65.0 + 4.0
	_sun.rotation_degrees = Vector3(-elev, 35.0 + (state.clock - 90) * 0.8, 0)
	_sun.light_energy = lerpf(1.1, 0.08, night)
	_sun.light_color = Color(1.0, 0.95, 0.85).lerp(Color(0.6, 0.65, 1.0), night)
	environment.ambient_light_energy = lerpf(0.8, 0.3, night)
	if _ground and _ground is Node:
		var mi := _ground.get_child(0) as MeshInstance3D
		if mi and mi.mesh is PlaneMesh:
			var m := (mi.mesh as PlaneMesh).material as StandardMaterial3D
			if m:
				m.albedo_color = palette.color(0xF0).lerp(Color(0.35, 0.33, 0.3), 0.6)
	var sr := PackedVector3Array()
	var gr := PackedVector3Array()
	for c in sky:
		var l := c.srgb_to_linear()
		sr.append(Vector3(l.r, l.g, l.b))
	for c in ground:
		var l := c.srgb_to_linear()
		gr.append(Vector3(l.r, l.g, l.b))
	_sky_classic.set_shader_parameter("sky_ramp", sr)
	_sky_classic.set_shader_parameter("ground_ramp", gr)
	if env_art:
		env_art.update()


func _on_clock(_t: int) -> void:
	var w := state.night_weight()
	if w != _weight:
		_weight = w
		palette.set_weight(w)
		_update_sky()


func _process(delta: float) -> void:
	if state == null or player == null:
		return
	state.tick_clock(delta)
	# the id-1 object is the player: keep it on the eye point and heading (MOVE on obj 1 moves the camera)
	var me := player_obj()
	if me and not (scripts and scripts.drives_player()):
		me.pos = player.orig_eye()
		me.m = WorldLoader.yaw_basis(-player.rotation_degrees.y)
		# shown in the outside view and while the missile camera flies (07B9:0491: [0x2778] +8 |= 0x8000)
		me.hidden = not (player.external or (gameplay != null and gameplay.missile.active))
		me.sync()
	if classic_look:
		update_repeater_pool()
		update_view_range(true)
		update_far_interlace()
		var cam := player.camera
		var fwd := -cam.global_transform.basis.z
		fwd.y = 0.0
		var hz := 0.5
		if fwd.length() > 0.001:
			var far := cam.global_position + fwd.normalized() * 1000.0
			if not cam.is_position_behind(far):
				hz = cam.unproject_position(far).y / get_viewport().get_visible_rect().size.y
			else:
				hz = 0.0 if cam.rotation.x < 0.0 else 1.0
		_sky_classic.set_shader_parameter("horizon", clampf(hz, -1.0, 2.0))
		# the ramps count the original's rows from the view's top (89 rows 31..119)
		var vp_h := get_viewport().get_visible_rect().size.y
		var vr := view_rect()
		if vp_h > 0.0 and vr.size.y > 0.0:
			_sky_classic.set_shader_parameter("top", vr.position.y / vp_h)
			_sky_classic.set_shader_parameter("rows", vp_h / (vr.size.y / 89.0))
		# missile mode: 327B:0000's flat sky / ground along the camera's true horizon (AgeMissile.flat_colours)
		var flying: bool = gameplay != null and gameplay.missile.active
		_sky_classic.set_shader_parameter("flat_mode", flying or not sub_flat.is_empty())
		if flying or not sub_flat.is_empty():
			var fc := AgeMissile.flat_colours(loader.data.get("header", {}) if loader and loader.data else {})
			var s: Color = palette.color(int(fc[0])) if flying else sub_flat[0]
			var g: Color = palette.color(int(fc[1])) if flying else sub_flat[1]
			s = s.srgb_to_linear()
			g = g.srgb_to_linear()
			_sky_classic.set_shader_parameter("flat_sky", Vector3(s.r, s.g, s.b))
			_sky_classic.set_shader_parameter("flat_ground", Vector3(g.r, g.g, g.b))
	if _msg_left > 0.0:
		_msg_left -= delta
		if _msg_left <= 0.0:
			_message.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == Cockpit.TOGGLE_KEY:
		set_classic_look(not classic_look)
		var cfg := ConfigFile.new()
		cfg.load(Game.settings_path())
		cfg.set_value("display", "cockpit", 1 if classic_look else 0)
		cfg.save(Game.settings_path())
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ HUD and menu (minimal for now)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Hud"
	add_child(layer)
	var title := Label.new()
	var lv: Dictionary = Game.def.levels.get(level, {})
	title.text = "%s  %s" % [level, String(lv.get("name", "stand-alone 3D scene" if lv.is_empty() else ""))]
	title.position = Vector2(12, 8)
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0, 0.85))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("outline_size", 4)
	layer.add_child(title)
	_message = Label.new()
	_message.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_message.position.y -= 60
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_font_size_override("font_size", 22)
	_message.add_theme_color_override("font_outline_color", Color.BLACK)
	_message.add_theme_constant_override("outline_size", 5)
	_message.visible = false
	layer.add_child(_message)


func _open_menu() -> void:
	if _menu:
		return
	get_tree().paused = true
	Display.mouse(Input.MOUSE_MODE_VISIBLE)
	var layer := CanvasLayer.new()
	layer.layer = 20
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	layer.add_child(box)
	_menu = box
	var title := Label.new()
	title.text = Game.def.title.to_upper()
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)
	var close := func() -> void:
		get_tree().paused = false
		layer.queue_free()
		_menu = null
		Display.mouse(Input.MOUSE_MODE_CAPTURED)
	for b in [[I18n.ui("menu_resume"), close], [I18n.ui("menu_switch_game"), func(): Game.to_selector()],
			[I18n.ui("menu_quit"), func(): get_tree().quit()]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.pressed.connect(b[1])
		box.add_child(btn)
	(box.get_child(1) as Button).grab_focus()


## The part of the window showing the 3D world and where the view axis lands (the shell's cockpit; AgeGameplay
## aims there).
func view_rect() -> Rect2:
	return shell.view_rect() if shell else get_viewport().get_visible_rect()


func aim_point() -> Vector2:
	return shell.aim_point() if shell else view_rect().get_center()
