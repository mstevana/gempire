extends Node3D
## Entry point and host for the ported game logic (EventVM / ActorSystem).
## Command line (after `--`): --world=1|2|4 (sets `planet`), --overhead, --talk=<npc obj>, --trace (script trace),
## --god (no death), --all-items (debug: carry every item), --skip-intro, --screenshot=path.
## Keys come from the Controls autoload (scripts/controls.gd), rebindable in the options screen.
## Cockpit (scripts/cockpit/cockpit.gd, owned by the HUD): F2 cycles modern/classic/remade; --hud=modern|classic|remade,
## --at=x,z and --look=yaw,pitch (screenshots), --hud-check (prints camera axis vs crosshair).

@export var planet := 1

const REACH := 100.0       # pickup range, |dx|+|dz| in original units (game_rules.md §10.1)
const TICK := 0.07
const EnvArt := preload("res://scripts/art/environment_art.gd")
const ScatterClip := preload("res://scripts/art/scatter_clip.gd")

var loader: WorldLoader
const _OUTLINE := preload("res://shaders/fx_outline.gdshader")
## House interiors (list A) and the player's room (-1 outside), updated every game tick.
var rooms := Rooms.new()
## The original's C+A+I debug menu (cheats, AI lines).
var debug_tools: DebugTools
var player_room := -1
var actors: ActorSystem
var vm: EventVM
var combat: CombatSystem
var npc_ai: NpcAI
var animals: AnimalSystem
var player: Player
var stats: SurvivalStats
var hud: Hud
## Remake addition (README "Quality-of-life additions"): red view borders while life is below 30 %.
var low_health: LowHealthVignette
var environment: Environment
var dialogue_db: DialogueDB
var _dialogue: DialogueUI
var menu: PauseMenu
var _debug_talk := -1
var _arrival_acc := 0.0  # arrival heal frames (stats.arrival)
var _ending := false
var _dead := false
var _death_menu := false  # the death menu's 3 s delay has passed
var _quick_load_at := -1000.0  # (remake QoL) the first F9 in play only asks; a second one within 2 s loads
const QUICK_LOAD_CONFIRM := 2.0
var _env_art := {}
var _world_env: WorldEnvironment
## Remake-only world additions hidden in the classic look: horizon ranges (HorizonArt), danger cordons, hazard looks, ground
## detail (GroundDetail: relief patch, rocks, junk, grass).
var _remake_overlays: Array = []
## Objects removed from the remake looks by a user decision (README "Remake choices"); F2 still draws them and
## their behaviour / collision is unchanged. planet -> object indices.
## (Planet 2's green FILVERT fences 168 / 228 were removed and then restored by the user on 2026-10-04: empty.)
const REMAKE_REMOVED := {}
## The classic cockpit's original look is on (set_classic_look).
var classic_look := false
var _tick_acc := 0.0
## The player's position (original units) where the last game tick left it: the zone test's pre-move
## position (null before the first tick).
var _zone_p = null
## Only one hand is "armed" at a time (07A4:0816): "tool" or "weapon"; _current_hand is the last one selected.
var _armed_hand := ""
var _current_hand := "tool"
## Tractor-beam lock ([0x192]): the player rides with a script-driven body (planet 2 traps).
var _locked_body: WorldObj
var _locked_idle := 0.0
const CAPTURED_AFTER := 3.0  # remake: seconds after the carry stops before "captured" ends the life

## Test hooks: answer yes/no prompts automatically and record teleports instead of reloading.
var auto_answer := -1
var test_mode := false
var last_teleport := 0
## test_mode only: every table sound played, as [index, rate]
var sound_log: Array = []

## (planet, stats) carried across a teleport; reload_current_scene() resets everything else
static var _pending_planet := 0
static var _carried_stats := {}
## save snapshot to apply after the next scene (re)load (SaveGame.read)
static var _pending_save := {}
## the planet just left: its INTER briefing is shown on arrival (1E5D:0003 uses the previous world)
static var _from_planet := 0
## the pending save is from another planet: the world load runs the arrival effect (see load_game)
static var _load_switches_world := false


func _ready() -> void:
	ClassicModels.active = false  # static: set again from this scene's cockpit mode (set_classic_look)
	Display.set_classic_look(false)
	var overhead := false
	var trace := false
	var god := false
	var all_items := false  # like the original debug menu's "all objects"
	var debug_start := false  # --world=N skips the new-game intro
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--world="):
			planet = int(a.substr(8))
			debug_start = true
		elif a == "--skip-intro":
			debug_start = true
		elif a == "--overhead":
			overhead = true
		elif a.begins_with("--talk="):
			_debug_talk = int(a.substr(7))
		elif a == "--trace":
			trace = true
		elif a == "--god":
			god = true
		elif a == "--all-items":
			all_items = true
	var restoring := _pending_save
	_pending_save = {}
	if not restoring.is_empty():
		planet = int(restoring.planet)
		_pending_planet = 0
	if _pending_planet != 0:
		planet = _pending_planet

	# an outgoing planet scene still in the tree (freed at the end of this frame) must not tick against the
	# tables loaded below (it would index this planet's items/NPCs with its own object numbers)
	for n in get_tree().root.get_children():
		if n != self and n.has_method("tear_down") and n.scene_file_path == scene_file_path:
			n.tear_down()
	_setup_environment()
	GameState.load_planet(planet)
	dialogue_db = DialogueDB.open(planet, GameState.version)

	loader = WorldLoader.new()
	add_child(loader)
	loader.load_world(Game.def.level_world(planet))
	ViewRange.start(int(loader.data.header.get("view_range", 225)), test_mode)  # [0x1280] (1B7D:0762..07CA)
	ViewRange.set_look(classic_look)  # F2 has its own range pair (Optimal by default), README "GE DOSBox check step 5"
	rooms.build(loader.objects, GameState.world_data.get("collision_box_ids", []),
		GameState.world_data.get("background_ids", []))  # 1B7D:082A..0851, 20C2:02DB
	EnvArt.dress_world(planet, loader, _env_art)
	CardGates.dress_readers(loader)  # remake: each card reader shows its gate number (the cards are named by it)
	ScatterClip.apply(loader.objects)  # remake art: no sand drifts / rubble of one object inside another (art/README.md)
	_apply_remake_removed()
	_remake_overlays = [_env_art.get("backdrop_node"),
		DangerCordon.build(loader, GameState.world_data),  # remake: hazard bands around harmful zones
		HazardFX.build(loader, GameState.world_data),  # remake: looks on the harmful "player near" objects
		GroundDetail.build(planet, loader, _env_art, GameState.world_data)]  # remake: relief, grit, rocks, grass
	actors = ActorSystem.new()
	add_child(actors)
	actors.bind(loader)
	actors.script_event.connect(_on_actor_event)
	# at load the original hides the objects of items held by NPCs or already carried (1B7D:132E..137B)
	for it in GameState.items:
		var w := int(it.world_obj)
		if w > 0 and w < loader.objects.size() and (int(it.holder) >= 10 or int(it.in_inventory) != 0):
			loader.objects[w].hidden = true
			loader.objects[w].sync()

	player = Player.create()
	player.position = Vector3(loader.player_start.origin.x, 0.1, loader.player_start.origin.z)
	player.rotation.y = loader.player_start.basis.get_euler().y
	add_child(player)
	stats = player.stats
	stats.oxygen_interval = int(GameState.params.get("oxygen_drain_period", 175))
	stats.fatigue_interval = int(GameState.params.get("fatigue_period", 3))
	stats.godmode = god
	if _pending_planet != 0:
		for k in _carried_stats:
			stats.set(k, _carried_stats[k])
	# loading a world's .DAT adds params 0x2A (64) to the charge, capped (0E4F:02E1)
	stats.charge = mini(stats.charge + int(GameState.params.get("energy_bonus_on_load", 64)), SurvivalStats.MAX[5])
	# life / oxygen / temperature are restored by the arrival effect after the briefing (_arrive, 2243:174C)
	stats.died.connect(_on_died)
	stats.warning.connect(_on_stats_warning)
	stats.bump.connect(_on_bump)

	hud = Hud.new()
	hud.player = player
	hud.process_mode = Node.PROCESS_MODE_ALWAYS  # prompts work while the world is paused
	add_child(hud)
	hud.cockpit.classic_pitch = int(loader.data.header.get("w3A", 0))  # classic projection centre row
	hud.radar.host = self
	hud.new_message.connect(_on_new_message)
	hud.field.active = field_active
	# classic cockpit = the original look (ClassicModels): the cockpit reports its mode once it is laid out
	# (deferred, before the first frame) and on every F2 / Options change
	hud.cockpit.mode_changed.connect(func(m: int) -> void: set_classic_look(m == Cockpit.Mode.CLASSIC))
	# remake addition (QoL): the view's borders fade to red while life < 30 % (shared, on a layer under the HUD)
	low_health = LowHealthVignette.attach(self, low_health_state, hud.layer - 1)
	get_tree().node_added.connect(_on_node_added)

	vm = EventVM.new()
	vm.trace = trace
	add_child(vm)
	vm.setup(self, GameState.world_data)

	if all_items:
		for it in GameState.items:
			if int(it.holder) < 10 and not it.spare:
				it.in_inventory = 1
	for h in ["tool", "weapon", "armour", "radar"]:  # starting kit (e.g. the Etourdisseur) goes straight to hand
		_select_next(h)
	combat = CombatSystem.new()
	add_child(combat)
	combat.setup(self)
	npc_ai = NpcAI.new()
	add_child(npc_ai)
	npc_ai.setup(self, combat)
	animals = AnimalSystem.new()
	add_child(animals)
	animals.setup(self, combat)
	combat.npc_ai = npc_ai
	combat.animals = animals
	menu = PauseMenu.new()
	add_child(menu)
	menu.save_requested.connect(save_game)
	menu.load_requested.connect(load_game)
	menu.can_save = func() -> bool: return not _dead and not _dialogue and not _ending
	debug_tools = DebugTools.new()
	debug_tools.host = self
	add_child(debug_tools)
	menu.debug = debug_tools
	menu.new_game_requested.connect(new_game)
	player.menu_requested.connect(func(): if not _dialogue: menu.open(_ending or _dead))
	player.interact_pressed.connect(_on_interact)
	player.use_pressed.connect(_on_use)
	player.fire_pressed.connect(_on_fire)

	var arriving := _pending_planet != 0
	_pending_planet = 0
	# the world's normal init script (A(-999,99)) always runs first; a save is applied on top of it.
	# (A(-999,98) is the original's low-detail init for slow PCs, not a "restored" event: 1B7D:1A09.)
	vm.world_start(false)
	if not restoring.is_empty():
		SaveGame.apply(self, restoring)
		for wo in loader.objects:  # room bytes follow the restored positions and visibility
			rooms.update(wo)
		_auto_radar()  # also after a load (0C0D:0BF2)
		GameState.relocalize()  # saves store names in the language they were saved in
		hud.show_message(I18n.ui("game_loaded"), 2.0)
		if _load_switches_world:
			_arrive_loaded.call_deferred()
		_load_switches_world = false
	elif arriving:
		_arrive.call_deferred()
	elif planet == 1 and not debug_start and not test_mode:
		_new_game_intro()
	if overhead:
		_overhead_camera()
	if "--menu" in OS.get_cmdline_user_args():  # debug: open the Esc menu at start (screenshots)
		menu.open.call_deferred()
	if _debug_talk >= 0 and GameState.npcs.has(_debug_talk):
		_start_talk.call_deferred(_debug_talk)
	if not test_mode:
		ShaderWarmup.run(self)  # compile shaders/pipelines of later looks while the view is covered
	Screenshot.maybe_capture(self, 60)


# ------------------------------------------------------------------ host interface for EventVM

var world: WorldLoader:
	get: return loader


func show_message(text: String) -> void:
	hud.show_message(text)
	if not _dead and not _ending:
		Journal.add(planet, "", text)  # remake: script messages (MSG) are kept in the journal


func ask_yes_no(text: String) -> bool:
	if auto_answer >= 0:
		return auto_answer == 1
	player.controls_enabled = false
	get_tree().paused = true  # the original waits for the key with the world frozen
	var yes: bool = await hud.ask_yes_no(text)
	get_tree().paused = false
	player.controls_enabled = not _dead
	return yes


## 20C2:0008(index, count, rate, fade): every engine sound (tools, bumps, NPCs, animals) and the SOUND op go
## through here. Index 0 is silent (20C2:0012); an index above 0x80 plays PC-speaker effect 0x100 - n
## (20C2:0019, SpeakerFx). `rate` in Hz (0 = the file's own rate). `count` = how many times the sample
## plays back to back (driver repeat cs:[7F0], 395C:021D; the ISR restarts the sample until it reaches 0,
## 395C:0577..058A); 0 means 0x7FFF (3909:00B3), i.e. it loops until the next sound cuts it. Engine sounds
## pass 1, the egg tick 2, the SOUND op its |vs|/1000 digit (0E4F:05B2). The driver has no volume.
## One channel: a new sample stops the one playing ([0x1968] -> 3909:01E1(0) at 20C2:0062).
## `at` (original units) places a sound that has no object, e.g. an egg.
func play_sound(index: int, obj: WorldObj, rate: int, count := 1, at = null) -> void:
	if index > 0x80:
		_play_speaker_fx(index, 0x100 - index)
		return
	if index <= 0 or index >= vm.sounds.size() or vm.sounds[index] == "":
		return
	var path := Game.data("sounds/%s.wav" % sound_file(vm.sounds[index]))
	if not ResourceLoader.exists(path):
		return
	stop_sound()
	if test_mode:
		sound_log.append([index, rate])
	var p := AudioStreamPlayer3D.new()
	p.stream = load(path)
	if rate > 0 and p.stream is AudioStreamWAV:
		p.pitch_scale = clampf(float(rate) / p.stream.mix_rate, 0.25, 4.0)
	p.position = obj.root.global_position if obj and obj.root else player.global_position
	if at is Vector3:
		p.position = WorldLoader.to_godot(at)
	p.set_meta("plays_left", count if count > 0 else 0x7FFF)
	p.finished.connect(_on_sound_finished.bind(p))
	p.add_to_group("game_sound")
	add_child(p)
	p.play()


## The driver restarts the sample while its repeat count lasts (395C:0558), then frees the channel.
func _on_sound_finished(p: Node) -> void:
	var left: int = p.get_meta("plays_left", 1) - 1
	p.set_meta("plays_left", left)
	if left > 0 and p.is_in_group("game_sound"):
		p.play()
	else:
		p.remove_from_group("game_sound")
		p.queue_free()


## Stops the sample or speaker effect playing (3909:01E1(0): immediate, no fade), freeing the channel.
func stop_sound() -> void:
	for p in get_tree().get_nodes_in_group("game_sound"):
		p.remove_from_group("game_sound")
		p.stop()
		p.queue_free()


## Speaker effect `id` (2FCC:007B). The effect bank is only loaded and played without an AdLib card
## ([0x1958] == 0, 2FCC:0092; 07A4:0C07 loads EMPIRE.MUS): with AdLib music the items' sound 255 is
## silent. The remake always plays them, music or not (user decision, 2026-09-30), so tools give feedback.
## Like a sample, an effect first stops the sound playing (2FCC:009C) and holds the channel while it
## runs (395C:00AE sets [0x1968], 0184 clears it). Not positional: it is the PC speaker.
func _play_speaker_fx(index: int, id: int) -> void:
	if not SpeakerFx.has(id):
		return
	stop_sound()
	if test_mode:
		sound_log.append([index, 0])
	var p := AudioStreamPlayer.new()
	p.stream = SpeakerFx.stream(id)
	p.set_meta("plays_left", 1)
	p.finished.connect(_on_sound_finished.bind(p))
	p.add_to_group("game_sound")
	add_child(p)
	p.play()


## Sound table entry -> file stem. Planets 1 and 2 prefix each entry with the PC-speaker effect number
## ("*07CHOC1.SND": 20C2:0083 reads the two digits when the file isn't loaded); planet 4's table has no
## prefix ("CHOC1.SND"), so strip it only when present.
static func sound_file(entry: String) -> String:
	return (entry.substr(3) if entry.begins_with("*") else entry).get_basename()


## [0x1968]: the one channel is busy, set by the driver from a sample's start until its last repeat ends
## (395C:02D9 / 0628) or by a speaker effect while it runs (395C:00AE / 019F); cleared by 3909:01E1.
## Animals only make their mood noise when it is free (03A5:197D), the message beep too (12CE:23AD).
func sound_playing() -> bool:
	return get_tree().get_nodes_in_group("game_sound").any(func(p): return p.playing)


## Bumping a wall or a creature (20C2:1539): sound 1 only when the player actually moved ([0x190],
## 20C2:1552). A wall bump bounces the pod back (it moved), so it sounds at the file's rate; a creature
## blocks the step, so the 3500 Hz creature call (20C2:1572) is never reached: creature bumps are silent.
## The view jolts on every bump (32E0:0004 x3 at 20C2:1588..159A).
func _on_bump(creature: bool) -> void:
	if not creature:
		play_sound(1, null, 0)
	player.jolt()


## Every new message line beeps (12CE:23AD..23DE): with the sound card, sound 2 (DRING) through the sound
## table, but only while no sample plays ([0x1968]); the PC-speaker build beeps at 2000 Hz instead.
func _on_new_message(_text: String) -> void:
	if vm and not sound_playing() and not hud.beep_skipped:  # 'P' + ' W' at 6..7: no beep (12CE:2376)
		play_sound(2, null, 0)


## Environment-tick warnings (1B7D:0243..02C8): the temperature ones only show when the message line is
## free ([0x5EC] gate at 1B7D:0251); the oxygen one always does.
func _on_stats_warning(text: String) -> void:
	if text == GameState.engine_text("no_oxygen") or hud.line_free():
		hud.show_message(text)


func player_obj() -> WorldObj:
	return loader.objects[loader.player_start_index] if loader.player_start_index >= 0 else null


## Set once this planet scene is being replaced (see tear_down).
var torn_down := false


## Stops this scene for good: no process, physics or input on it or any child (the HUD, menus and dialogue
## run PROCESS_MODE_ALWAYS, so every node is switched off, not just this one). Called on the outgoing
## scene when a new planet scene starts while this one is still in the tree (it is freed at frame end).
func tear_down() -> void:
	if torn_down:
		return
	torn_down = true
	process_mode = Node.PROCESS_MODE_DISABLED
	for n in find_children("*", "", true, false):
		n.process_mode = Node.PROCESS_MODE_DISABLED
	Engine.time_scale = 1.0


func teleport(to_planet: int) -> void:
	last_teleport = to_planet
	if test_mode:
		return
	autosave()  # (remake QoL) the last moment on the planet left, before the carry is prepared
	GameState.prepare_carry()
	_carried_stats = {}
	for k in SurvivalStats.NAMES:
		_carried_stats[k] = stats.get(k)
	_pending_planet = to_planet
	_from_planet = planet
	hud.show_message(I18n.ui("teleportation"), 2.0)
	player.controls_enabled = false
	# the world stops for the wait (the original leaves the world loop to load the next planet)
	get_tree().paused = true
	await get_tree().create_timer(1.5, true).timeout
	get_tree().paused = false
	if torn_down or not is_inside_tree():
		return
	get_tree().reload_current_scene()


func end_game() -> void:
	if _ending:
		return
	_ending = true
	player.controls_enabled = false
	# the world stops for good: FINAL is shown outside the world loop (1B7D:260B), and the game ends there
	get_tree().paused = true
	await _show_story("FINAL", load(Game.data("images/DIA2.png")))  # FINAL over DIA2.CMP (1B7D:260B)
	hud.hold_message(I18n.ui("the_end"))
	if test_mode:
		return
	# the original exits after FINAL; the remake ends on the menu with only New game / Load / Quit (#25)
	await get_tree().create_timer(4.0).timeout
	menu.open(true)


## Classic cockpit = the original look (user request 2026-10-02): the original models instead of the art
## replacements (ClassicModels), the original flat sky and ground (EnvironmentArt.classic_environment), and no
## remake-only overlays (hill ring, danger cordons, hazard looks, damage arcs). Switching back restores all of it.
## Live, both ways: every art root only changes layers / material / child visibility (no mesh is rebuilt), and
## the FX looks are cleared under the old mode and applied again under the new one.
func set_classic_look(on: bool) -> void:
	if on == classic_look:
		return
	classic_look = on
	ViewRange.set_look(on)  # F2's own range pair: Optimal by default (README "GE DOSBox check step 5")
	var objs := _fx_objects()
	for o in objs:
		_clear_fx_looks(o)
	ClassicModels.active = on
	ClassicModels.planet = planet
	Display.set_classic_look(on)   # F2: no anti-aliasing, the original's pixels stay crisp (README "Anti-aliasing")
	for gi in find_children("*", "GeometryInstance3D", true, false):
		if gi.get_viewport() != get_viewport():  # not the shader warm-up's or the remade cockpit's own worlds
			continue
		if ClassicModels.is_art(gi):
			ClassicModels.apply(gi, on)
		else:
			ClassicModels.apply_blockout(gi, on)  # models without art: planet palette, unlit
	for o in objs:
		apply_fx(o)
	for n in _remake_overlays:
		if n is Node3D and is_instance_valid(n):
			(n as Node3D).visible = not on
	_apply_remake_removed()
	if _world_env:
		_world_env.environment = EnvArt.classic_environment(planet, _env_art, loader.data.header) if on else environment
	EnvArt.set_classic_ground(loader, on)
	if on:
		RenderingServer.frame_pre_draw.connect(_update_classic_sky)
	elif RenderingServer.frame_pre_draw.is_connected(_update_classic_sky):
		RenderingServer.frame_pre_draw.disconnect(_update_classic_sky)
	if not on:
		for wo in loader.objects:
			wo.set_lod_culled(false)
		update_far_interlace(true)
		ClassicModels.set_rows(0.0, 0.0)
	if hud:
		hud.damage_dir.visible = not on


## Remake looks: hides the objects in REMAKE_REMOVED for this planet; F2 shows them (the original look).
func _apply_remake_removed() -> void:
	if loader == null:
		return
	for i in REMAKE_REMOVED.get(planet, []):
		if i >= 0 and i < loader.objects.size():
			loader.objects[i].set_look_hidden(not classic_look)


## The classic backdrop's rows follow the classic cockpit's 3D view (the windscreen) and the camera's horizon.
func _update_classic_sky() -> void:
	if not is_inside_tree() or hud == null or player == null:
		return
	var cam := player.camera
	var vp := get_viewport().get_visible_rect().size
	var view := hud.cockpit.view_rect()
	if view.size.y <= 0.0:
		view = Rect2(Vector2.ZERO, vp)
	# the horizon as the original finds it (2243:12C8..1363): a ground point (y = 0) 10000 units ahead, through
	# the camera's (off-axis) projection; it lands a fraction of a row below the projection centre
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	var horizon := 0.5
	if fwd.length() > 0.001:
		var far := cam.global_position + fwd.normalized() * 10000.0 * Model3D.unit_scale
		far.y = 0.0
		var v := cam.global_transform.affine_inverse() * far
		var c: Vector4 = cam.get_camera_projection() * Vector4(v.x, v.y, v.z, 1.0)
		if absf(c.w) > 1e-6:
			horizon = 0.5 - 0.5 * c.y / c.w
	EnvArt.set_classic_sky(_env_art, view.position.y / vp.y, view.size.y / vp.y, horizon,
		view.position.x / vp.x, view.size.x / vp.x)
	# the ground-dot grid (2D3F:0091), only while the view range exceeds 525
	ClassicGroundDots.update(_env_art, cam, view, planet, loader.data.header)
	_classic_frame()   # also here: frame_pre_draw runs while the tree is paused (menus, screenshot tools)


## Per frame while the classic look is on (_process, and frame_pre_draw through _update_classic_sky, which also
## runs while paused but not in headless runs): the draw limit and the control screen's hand model.
func _classic_frame() -> void:
	if player == null or player.camera == null:
		return
	_classic_lod(player.camera)
	_classic_rows()
	update_far_interlace()
	# the control screen shows the current hand's item (classic_cockpit.gd set_hand)
	var cc = hud.cockpit.get("classic") if hud and hud.cockpit else null
	if cc is ClassicCockpit:
		var i: int = GameState.hand.get(_current_hand, -1)
		var wo := _item_world_obj(i) if i >= 0 else null
		cc.set_hand(wo.model if wo else null, is_armed(_current_hand))


## The original's per-model draw limit in the classic look (DOSBox check 2026-10-04: the planet 1 start shows no
## obelisks or laser-fence posts beyond ~200 / 300 units, which the remake drew). The object list pass
## (2877:02CD..034F) draws an object only if |dx| and |dz| from the camera are below both model radius + view
## range and, while the detail toggle [0x127D] is 0 ("Less View", the default; Ctrl+O "More View" sets it), the
## .3D header word 7 (model+0x14, unsigned: -1 = no limit); the renderer (2701:04FD..0516) also skips it when
## its depth in front of the camera exceeds word 7. Only the word-7 limit is applied: the range part is left out
## as in the remake looks (README "Remake choices"; the original's Optimal mode climbs to 2000 on any fast
## machine, and DOSBox drew the ground dots, so its range was above 525).
func _classic_lod(cam: Camera3D) -> void:
	var c := WorldLoader.to_original(cam.global_position)
	var fwd := WorldLoader.to_original(cam.global_position - cam.global_basis.z) - c
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.0001 else Vector3(0, 0, 1)
	var me := player_obj()
	for wo in loader.objects:
		if wo == me or wo.model == null or wo.root == null:
			continue
		var limit: int = wo.model.header[7] & 0xFFFF if wo.model.header.size() > 7 else 0xFFFF
		var cull := false
		if limit != 0xFFFF:
			var d := wo.pos - c
			cull = absf(d.x) >= limit or absf(d.z) >= limit or d.x * fwd.x + d.z * fwd.z > limit
		wo.set_lod_culled(cull)


## The original view rows of the windscreen (320x90 from screen row 31) in the viewport, for the far-object
## interlace's row grid (ClassicModels.set_rows).
func _classic_rows() -> void:
	var view := hud.cockpit.view_rect() if hud and hud.cockpit else Rect2()
	var vp := get_viewport().get_visible_rect().size
	if view.size.y <= 0.0 or vp.y <= 0.0:
		ClassicModels.set_rows(0.0, 0.0)
		return
	var rows := float(ClassicGroundDots.ROWS) * vp.y / view.size.y
	ClassicModels.set_rows(rows, -view.position.y / vp.y * rows)


## [0x128C], the options' "Turbo Fog" step (1..16, shown as 100 - n x 100 / 16 %): 12 at a new game (1E5D:0A8D,
## also "Default" 12CE:10CA), "Turbo Fog: 25%". Not offered in the remake (always the default).
const FAR_FOG := 12
var far_fog := FAR_FOG   # the shot tool's --turbo-fog sets it (DOSBox comparison)
var _far_state := {}   # GeometryInstance3D instance id -> the far_interlace flag last set


## [0x127E] = view range [0x1280] x [0x128C] >> 4 (2877:025C..0277, once per frame before the object list): the
## remake's range in force (ViewRange.current: the planet's own value by default, the constant the player set,
## or Optimal mode's adaptive value), so F2 stripes what the original would stripe with the same range setting.
func far_threshold() -> int:
	return (ViewRange.current * far_fog) >> 4


## The far-object interlace of the classic look (2701:058B..05A0): an object whose depth (view z of its origin,
## the yaw-only cockpit frame as _classic_lod; original units) minus its model radius (.3D +0x12) exceeds
## far_threshold() is filled on every other row (2DAF:07CC, classic_model.gdshader `far_interlace`). The flag is
## per object and set again each frame, as the original sets [0x3E37] per object (cleared after it, 2701:093B).
## Level objects and animals; the control screen's hand model ([0x186C] = 1 around those side views) never.
## `off` clears every flag. Returns the number flagged.
func update_far_interlace(off := false) -> int:
	var cam := player.camera if player else null
	if cam == null and not off:
		return 0
	var c := Vector3.ZERO
	var fwd := Vector3(0, 0, 1)
	if cam:
		c = WorldLoader.to_original(cam.global_position)
		fwd = WorldLoader.to_original(cam.global_position - cam.global_basis.z) - c
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.0001 else Vector3(0, 0, 1)
	var thr := far_threshold()
	var n := 0
	for wo in _fx_objects():
		var gi := wo.visual as GeometryInstance3D
		if gi == null or not is_instance_valid(gi):
			continue
		var far := false
		if not off and gi.is_visible_in_tree():
			var d := wo.pos - c
			far = int(d.x * fwd.x + d.z * fwd.z) - int(_radius(wo)) > thr
		n += int(far)
		var key := gi.get_instance_id()
		if bool(_far_state.get(key, false)) != far:
			_far_state[key] = far
			gi.set_instance_shader_parameter("far_interlace", 1.0 if far else 0.0)
	if off:
		_far_state.clear()
	return n


## Art roots created while the classic look is on (spawned animals, dropped / thrown items, eggs, steaks, shot
## models, the own pod) start as original models too. Their scripts may set layers in _ready, so wait for it.
## Plain blockouts (projectiles, models without art) take the classic material.
func _on_node_added(n: Node) -> void:
	if not ClassicModels.active or not n is GeometryInstance3D or n.get_viewport() != get_viewport():
		return
	if not ClassicModels.is_art(n):
		ClassicModels.apply_blockout(n, true)
		return
	if n.is_node_ready():
		ClassicModels.apply(n, true)
	else:
		n.ready.connect(func() -> void:
			if ClassicModels.active and is_instance_valid(n):
				ClassicModels.apply(n, true), CONNECT_ONE_SHOT)


## Every object whose FX looks apply_fx draws: the level's objects and the animals' proxies.
func _fx_objects() -> Array[WorldObj]:
	var out: Array[WorldObj] = []
	if loader:
		for wo in loader.objects:
			if wo.visual:
				out.append(wo)
	if animals:
		for a in animals.animals:
			if a.proxy.visual:
				out.append(a.proxy)
	return out


## Removes an object's FX looks as apply_fx placed them in the current mode (before the mode switches).
func _clear_fx_looks(o: WorldObj) -> void:
	var v := o.visual
	if v == null:
		return
	var art: bool = v.has_meta("art_replacement") and not ClassicModels.shown(v)
	var target: GeometryInstance3D = v.get_node_or_null("Detail") if art else v
	if target == null:
		target = v
	if art:
		FxTint.apply(v, Color.BLACK, false)
	FxTint.set_outline(v, target, Color.WHITE, false, _OUTLINE)
	if target.has_meta("fx_blink"):
		target.remove_meta("fx_blink")
		target.visible = true
	target.transparency = 0.0


## FX flag visuals (format_monde_dat.md §8.2, audit X1): 6/7/9 force EGA colour 7/8/6, 3/8 cycle colours
## with the param, 1/12 outline, 2/4 blink, 10 dissolve, 11 shrink, 0 hidden. The exact 1990 look is a
## likely reading; the player body's bits are drawn as screen overlays instead (StatusOverlay).
func apply_fx(o: WorldObj) -> void:
	if o.visual == null:
		return
	# art replacements keep the blockout mesh invisible on the root; tint the visible Detail child instead.
	# In the classic look (ClassicModels) the root shows the original model and takes the blockout's looks.
	var art: bool = o.visual.has_meta("art_replacement") and not ClassicModels.shown(o.visual)
	var target: GeometryInstance3D = o.visual.get_node_or_null("Detail") if art else o.visual
	if target == null:
		target = o.visual
	var colour := -1
	if o.fx & ((1 << 3) | (1 << 8)):
		colour = 1 + (o.fx_param >> 1) % 15  # colour cycling driven by the decaying param
	if o.fx & (1 << 6): colour = 7
	if o.fx & (1 << 7): colour = 8
	if o.fx & (1 << 9): colour = 6
	if art:
		# per-instance shader tint (FxTint): keeps the model, its animation and its glass
		FxTint.apply(o.visual, Palette.color(maxi(colour, 0)), colour >= 0)
		target.material_override = null
	elif colour >= 0 and ClassicModels.active:
		target.material_override = ClassicModels.flat_material(colour)  # the planet palette's colour, unlit
	elif colour >= 0:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Palette.color(colour)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		target.material_override = mat
	elif o.fx == 0:
		target.material_override = null if art else ClassicModels.blockout_material()
	# 1/12 outline, 2/4 blink (every other pair of ticks), 10 dissolve (param 0x80 -> 0)
	# outline shell: animals posed by their rig, foliage swaying, door / morph-rig moving parts included
	var oc := 15 if o.fx & (1 << 1) else 12
	FxTint.set_outline(o.visual, target, ClassicModels.colour(oc) if ClassicModels.active else Palette.color(oc),
			o.fx & ((1 << 1) | (1 << 12)) != 0, _OUTLINE)
	if o.fx & ((1 << 2) | (1 << 4)):
		target.set_meta("fx_blink", true)
		target.visible = (vm.fx_tick >> 1) % 2 == 0
	elif target.has_meta("fx_blink"):  # restore only what the blink hid (NULOS visuals stay hidden)
		target.remove_meta("fx_blink")
		target.visible = true
	target.transparency = clampf(1.0 - o.fx_param / 128.0, 0.0, 1.0) if o.fx & (1 << 10) else 0.0
	# bit 11 shrinks the model to param/32 of its size; the param decays by 2 per tick (X1, 07A4:2267)
	if o.fx & (1 << 11):
		o.visual.scale = Vector3.ONE * maxf(o.fx_param / 32.0, 0.05)
	elif o.fx == 0:
		o.visual.scale = Vector3.ONE


# ------------------------------------------------------------------ per-frame logic

func _physics_process(delta: float) -> void:
	if player == null:
		return
	var body := player_obj()
	if _locked_body:
		_ride_locked(delta)
	elif body:
		var pp := WorldLoader.to_original(player.global_position)
		body.pos = Vector3(pp.x, body.pos.y, pp.z)
	var p := WorldLoader.to_original(player.global_position)
	if _hit_freeze > 0.0:
		_hit_freeze_step(delta)  # a player hit stops the game for 6 retraces (1585:1E4A)
	else:
		_tick_acc += delta
	while _tick_acc >= TICK:
		_tick_acc -= TICK
		_env_tick()
		_game_tick(p, body)
		# where this tick left the player (scripts may have moved it): the next tick's pre-move position
		_zone_p = WorldLoader.to_original(player.global_position)
	# arrival effect: one heal step per frame of the teleport bands (2243:174C..1832; frames ~50 ms)
	if stats.arrival != 0:
		_arrival_acc += delta
		while _arrival_acc >= ArrivalFx.FRAME and stats.arrival != 0:
			_arrival_acc -= ArrivalFx.FRAME
			stats.arrival_step()
		if stats.arrival == 0 and not test_mode:
			autosave()  # (remake QoL) once the arrival heal has ended
	# rest (07A4:0FD4): each step waits 2 vsyncs and runs a full environment tick, so the world runs
	# faster while resting
	_set_rest_speed(stats.resting and not _dead)


## The rest loop waits for two vertical retraces per step (07A4:109D..10AB: 35DC:0218 polls 0x3DA bit 3
## for the start, then the end, of a retrace). EMPIRE.EXE runs VGA mode 13h ([0x4128] = 0x13), 320x200 at
## 70.086 Hz (double-scanned 400 lines, 449 total at 31.47 kHz), so one step = 2 / 70.086 = 28.54 ms of the
## 70 ms tick: x2.45 (the step's own work fits in the rest of the frame). EMP2/EMP3 on real EGA/CGA cards
## would retrace at 60 Hz (x2.1); only the VGA build is reproduced.
const VGA_HZ := 70.086
const REST_SPEED := TICK / (2.0 / VGA_HZ)


func _set_rest_speed(on: bool) -> void:
	var s := REST_SPEED if on else 1.0
	if Engine.time_scale != s:
		Engine.time_scale = s


func _notification(what: int) -> void:
	# a pause (menu, dialogue, prompt) or leaving the scene ends the fast rest pacing
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		Engine.time_scale = 1.0
	if what == NOTIFICATION_EXIT_TREE and _intro_pause:
		_intro_pause = false
		get_tree().paused = false  # the scene went away under the new-game intro: don't leave the world paused
	# (a --screenshot or tool/agent run must not open the Esc menu: its window never has focus)
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not test_mode and not UserPaths.is_background() \
			and not "--screenshot=" in " ".join(OS.get_cmdline_user_args()):
		pause_on_focus_loss()


## (remake QoL) Alt-tab / focus loss opens the Esc menu (Options toggle, default on), unless the game is
## already paused (menu, dialogue, prompt, briefing) or a story screen / the ending has the controls.
func pause_on_focus_loss() -> bool:
	if hud and hud.inventory_open() and PauseMenu.pause_on_focus_loss() and not get_tree().paused:
		hud.close_inventory()  # the world runs behind the inventory panel: close it and stop the world
	if torn_down or menu == null or not PauseMenu.pause_on_focus_loss() or get_tree().paused or menu.visible or _ending:
		return false
	if not (player.controls_enabled or _dead or _locked_body):
		return false  # the intro / a story screen
	menu.open(_dead)
	return true


## (remake QoL) Rotating autosave (SaveGame.write_autosave): after each arrival heal and just before a
## teleport. Not while dead, in dialogue or after the ending (Save is refused there too).
func autosave() -> int:
	if not SaveGame.autosave_enabled() or _dead or _dialogue or _ending or torn_down:
		return -1
	return SaveGame.write_autosave(self)


## The environment tick's AI part, in the original's order (1B7D:02E3, 02E8): the NPC AI, then the
## projectiles, so an NPC shot already flies in the tick it is fired. Like the whole environment tick it
## also runs while resting (07A4:0FD4) and dead (1B7D:03B5). (Animals, actors and stats keep their own
## 70 ms clocks.) A test that stops the npc_ai or combat node's processing stops its part here too.
func _env_tick() -> void:
	if npc_ai and npc_ai.is_processing():
		npc_ai.step()
	if combat and combat.is_processing():
		combat.tick()


## A hit on the player (1585:1E4A..1EBC) shifts the picture by a random 0..7 rows for 6 vertical retraces
## (32E0:0004 with 1, waiting for the retrace each time; 0 puts it back) inside the damage routine, so the
## whole game stands still for 6 / 70.086 s. The world tick stops that long and the camera shakes.
const HIT_FREEZE := 6.0 / VGA_HZ
var _hit_freeze := 0.0


func hit_freeze() -> void:
	_hit_freeze = HIT_FREEZE


func _hit_freeze_step(delta: float) -> void:
	_hit_freeze = maxf(_hit_freeze - delta, 0.0)
	if player and player.camera:
		player.camera.v_offset = 0.0 if _hit_freeze == 0.0 else randi() % 8 * 0.008


## The last move pushed into a wall, not a creature: the movement routine 1F65:0B0A returned 1 and runs
## again with the reversed step (07A4:03B2..042D), zone loop and turrets included.
func _wall_bump() -> bool:
	if not stats.moving:
		return false
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (player.transform.basis * Vector3(input.x, 0, input.y)).normalized()
	for i in player.get_slide_collision_count():
		var c := player.get_slide_collision(i)
		if c.get_normal().y < 0.5 and c.get_normal().dot(dir) < -0.3:
			var body := c.get_collider() as CollisionObject3D
			return body == null or (body.collision_layer & WorldLoader.CREATURE_LAYER) == 0
	return false


## Zone records (1F65:0E2D..123C, per movement tick): only ids 100..199 raise events; each record has its
## own inside flag (+0x12), so records sharing an id fire separately; disabled zones (200..299) are skipped
## and keep their flag, so ZONE_OFF while inside fires no leave (and ZONE_ON no new enter); contact fires
## every tick inside (1177), then enter once (119B); leave when outside with the flag set (11C8). Enter
## and leave are raised with the record index (the scripts' self), contact with the zone id.
## Zones with id 1 (wall) or 2 (pass) end the loop, and with it the routine, when they contain the current
## position (1F65:0F26..0F35) or the step's new point `new_p` (122A..1239): later records raise no events and
## fire no turrets that call. No zone record of the shipped worlds has id 1 or 2.
func _zone_tick(p: Vector3, body: WorldObj, new_p = null) -> void:
	for zi in loader.zones.size():
		var z: Dictionary = loader.zones[zi]
		var id := int(z.id)
		if id >= 200 and id < 300:
			continue
		var inside: bool = p.x >= z.x1 and p.x <= z.x2 and p.z >= z.z1 and p.z <= z.z2
		if id == 1 or id == 2:
			var q: Vector3 = new_p if new_p != null else p
			if inside or (q.x >= z.x1 and q.x <= z.x2 and q.z >= z.z1 and q.z <= z.z2):
				return
		if inside and id >= 100 and id < 200:
			vm.zone_event(EventVM.Ev.ZONE_CONTACT, id, body)
			if not z.get("inside", false):
				z.inside = true
				vm.zone_event(EventVM.Ev.ZONE_ENTER, id, body, zi)
		elif not inside and z.get("inside", false):
			z.inside = false
			vm.zone_event(EventVM.Ev.ZONE_LEAVE, id, body, zi)
		if inside and id >= 300 and combat and combat.is_processing():
			combat.turret(z)  # laser turrets live in this same loop (1F65:0F38..1175)


## Would the original have drawn this object last frame (room filter + distance cull, 2877)? Used for
## sound sources (2851:0007).
func is_drawn(wo: WorldObj) -> bool:
	if wo != null and wo == player_obj():
		# the player's body is hidden while alive; the outside view (07A4:1561) and death (1B7D:033C, the
		# orbit uses the outside view) set its "present" flag (the remake draws the pod on the player instead)
		return player != null and player.external
	if wo == null or wo.hidden or wo.in_store:
		return false
	var p := WorldLoader.to_original(player.global_position)
	# |d| < model radius (+0x12) + the range [0x1280] on x and z (2877:02DB..034F), see ViewRange; the per-model
	# draw limit (header word 7, 2877:02D4) is not ported (detail always at maximum)
	var r := float(ViewRange.current) + _radius(wo)
	return absf(wo.pos.x - p.x) < r and absf(wo.pos.z - p.z) < r and rooms.drawn(wo, player_room)


## View range keys: the original's Ctrl+O "Constant Range" arrows (12CE:0F10), -2 / +2 in 30..999 per press
## (10 while the key repeats); switches to the constant mode and saves the setting.
func step_view_range(up: bool, repeat := false) -> void:
	var d := ViewRange.STEP * (5 if repeat else 1)
	var n := ViewRange.step(d if up else -d)
	if hud:
		hud.show_message(I18n.ui("view_range_msg") % [n, n / 16.0], 1.5)


## Control screen click (the original's F3, 07A4:0816): arms / disarms the current hand.
func arm_current_hand() -> void:
	if player.controls_enabled:
		_toggle_arm(_current_hand)


## Once per 70 ms game tick: zone contact, proximity hazards, armed tools.
func _game_tick(p: Vector3, body: WorldObj) -> void:
	if _dead:
		# the death loop (1B7D:0399..03AE): msg 53 again, with its beep, each time the line has freed ([0x5EC])
		if hud.line_free():
			hud.show_message(hud.dead_message)
		return
	player_room = rooms.player_room(p)
	if stats.resting:
		return  # the rest loop runs only the environment tick: no zones, proximity 97 or tools (07A4:1098)
	if hud.inventory_open():
		return  # so does the inventory screen's loop (102F:0A6F; InventoryPanel)
	# zones and turrets (the movement routine 1F65:0B0A): none while the tractor lock [0x192] is set
	# (07A4:0350 skips the movement block); a wall bump runs the routine a second time (07A4:042D)
	# The routine tests the zones at the player's position BEFORE this tick's step (07A4:03A7 / 042D pass
	# the step, 1F65:0E2D tests the object's current position), so zone events lag one step behind.
	if _locked_body == null:
		var zp: Vector3 = _zone_p if _zone_p != null else p
		_zone_tick(zp, body, p)
		if _wall_bump():
			_zone_tick(zp, body, zp - (p - zp))  # the second call passes the reversed step
	# the player's mine test (1B7D:1D31), in the main loop: also while locked, never while resting
	if combat and combat.is_processing():
		combat.player_mines(p)
	if player_room >= 0 and player.external:
		player.set_external(false)  # entering a house forces the inside view (07A4:1575)
	# "player near" (action 97) every tick for objects drawn last frame (room filter) within model radius
	# + 50 (1B7D:1D50..1E1A)
	for wo in _near_candidates():
		if wo.hidden or wo.in_store or not rooms.drawn(wo, player_room):
			continue
		var r := HazardFX.near_half(wo)  # model radius (+0x12) + params 0x14 (1B7D:1DB7..1E04)
		if absf(wo.pos.x - p.x) < r and absf(wo.pos.z - p.z) < r:
			vm.object_event(EventVM.Ev.ACTION, wo, 97)
	_tool_tick()


var _near_list: Array[WorldObj] = []
var _near_built := false


func _near_candidates() -> Array[WorldObj]:
	if not _near_built:
		_near_built = true
		for wo in loader.objects:
			if vm.has_trigger(EventVM.Ev.ACTION, wo, 97):
				_near_list.append(wo)
	return _near_list


func _unhandled_input(event: InputEvent) -> void:
	if event.is_pressed() and (event.is_action("view_range_down") or event.is_action("view_range_up")):
		step_view_range(event.is_action("view_range_up"), event.is_echo())
		return
	if event.is_echo() or not event.is_pressed():
		return
	if event.is_action("quick_load"):
		quick_load()
		return
	if not player.controls_enabled and (event.is_action("external_view") or event.is_action("recentre_view") or event.is_action("show_position")):
		return  # dead, in dialogue, a story screen or the ending
	if event.is_action("external_view") and not _dialogue:
		if player.external or player_room < 0:
			player.set_external(not player.external)
		else:
			hud.show_message(I18n.ui("no_outside_view"), 1.5)  # refused inside a house (07A4:1542)
		return
	if event.is_action("recentre_view"):
		player.camera.rotation.x = 0.0
		return
	if event.is_action("show_position"):
		var p := _player_orig()
		hud.show_message("X %d  Y %d  Z %d" % [int(p.x), int(p.y), int(p.z)], 3.0)
		return
	if event.is_action("help"):
		hud.toggle_help()
		return
	if not player.controls_enabled:
		return
	if event.is_action("quick_save"): save_game(SaveGame.QUICK_SLOT)
	elif event.is_action("cycle_tool"): _cycle_hand("tool")
	elif event.is_action("cycle_weapon"): _cycle_hand("weapon")
	elif event.is_action("cycle_radar"): _cycle_radar()
	elif event.is_action("radar_zoom_out"): hud.radar.zoom_by(-1)  # the view is 2 x 0x3000/zoom wide: lower = wider
	elif event.is_action("radar_zoom_in"): hud.radar.zoom_by(1)
	elif event.is_action("toggle_armour"): _toggle_armour()
	elif event.is_action("cycle_armour"): _swap_armour()
	elif event.is_action("drop_item"): _drop_item()
	elif event.is_action("inventory"): hud.toggle_inventory()
	elif event.is_action("journal"): open_journal()


# ------------------------------------------------------------------ behaviour-script callbacks

## .3DW op 0x17 "event d" (2243:1C52 mode 0): 1 lock player / 4 unlock; 2 solid + crush test; 3 non-solid.
func _on_actor_event(obj: WorldObj, d: int) -> void:
	match d:
		1:
			_locked_body = obj
			_locked_idle = 0.0
			player.controls_enabled = false
		4:
			_locked_body = null
			player.controls_enabled = true
		2:  # hidden objects neither turn solid nor crush (M13)
			if obj.hidden:
				return
			obj.turn_solid()  # 1F65:067C mode 1: the full shape
			if _in_footprint(obj, WorldLoader.to_original(player.global_position)):
				hud.show_message(I18n.ui("crushed"), 3.0)
				stats.life = -300
				stats.clamp_stats()
				actors.disable(obj)
		3:
			if obj.hidden:
				return
			obj.solid = false
			obj.sync()


## Crush test (2243:1CC4..1E1D): |dx| - 20 < R/2 and |dz| - 20 < R/2 (strict, R/2 truncated), R = the model
## radius (+0x12, .3D header word 5; BETON 55: |d| < 47).
func _in_footprint(obj: WorldObj, p: Vector3) -> bool:
	if obj.model == null:
		return false
	var h := float(int(obj.model.radius() / 2.0))  # idiv: truncated
	return absf(p.x - obj.pos.x) - 20.0 < h and absf(p.z - obj.pos.z) - 20.0 < h


func _ride_locked(delta: float) -> void:
	player.controls_enabled = false
	var g := WorldLoader.to_godot(_locked_body.pos)
	player.global_position = Vector3(g.x, player.global_position.y, g.z)
	player.velocity = Vector3.ZERO
	var carrying := actors.actors_of(_locked_body).any(func(a): return a.running)
	_locked_idle = 0.0 if carrying else _locked_idle + delta
	if _locked_idle > CAPTURED_AFTER and not stats._dead:
		hud.show_message(I18n.ui("captured"), 3.0)
		stats.life = 0
		stats.clamp_stats()


# ------------------------------------------------------------------ save / load

func save_game(slot: int) -> bool:
	if _dialogue or _ending or _dead:  # the original greys Save out while dead
		hud.show_message(I18n.ui("cant_save"), 1.5)
		return false
	var ok := SaveGame.write(self, slot)
	hud.show_message(I18n.ui("game_saved" if ok else "save_failed"), 2.0)
	return ok


func new_game() -> void:
	GameState.reset_new_game()
	Journal.reset()
	_pending_planet = 0
	_pending_save = {}
	_carried_stats = {}
	get_tree().reload_current_scene()


## F9 (remake QoL): in play the first press only asks ("press F9 again"), a second one within 2 s loads;
## while dead or after the ending it loads at once. Returns true when the load started.
func quick_load() -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	var in_play := not _dead and not _ending and SaveGame.exists(SaveGame.QUICK_SLOT)
	if in_play and now - _quick_load_at > QUICK_LOAD_CONFIRM:
		_quick_load_at = now
		hud.show_message(I18n.ui("confirm_quick_load"), QUICK_LOAD_CONFIRM)
		return false
	_quick_load_at = -1000.0
	load_game(SaveGame.QUICK_SLOT)
	return SaveGame.exists(SaveGame.QUICK_SLOT)


func load_game(slot: int) -> void:
	var d := SaveGame.read(slot)
	if d.is_empty():
		hud.show_message(I18n.ui("no_save"), 1.5)
		return
	_pending_save = d
	# the original only reloads the world when the slot's world differs (0C0D:23B4, [0x9AF]); that world
	# load sets the arrival counter (1B7D:19C5) before the slot is restored (1B7D:1A34), so the heal then
	# runs on the loaded stats. A same-world load restores in place: no arrival.
	_load_switches_world = int(d.get("planet", planet)) != planet
	get_tree().reload_current_scene()


# ------------------------------------------------------------------ interaction

## Touch / use reach (07A4:1DD8 1E97..2055): per axis |d| - R/2 < params 0xA (75), strict, R = the model
## radius (+0x12, 07A4:1F00/1F94/2028), R/2 truncated. `scale` widens the 75 (remake: hover labels).
func _in_reach(wo: WorldObj, scale := 1.0) -> bool:
	var r := float(GameState.params.get("reach_range", 75)) * scale
	var h := float(int(wo.model.radius() / 2.0)) if wo.model else 0.0  # idiv: truncated
	var d := wo.pos - _player_orig()
	return absf(d.x) - h < r and absf(d.y) - h < r and absf(d.z) - h < r


## Pickup reach (102F:1F17 1FB5..2093): |dx| + |dz| <= 100, no size margin.
func _in_pickup_reach(wo: WorldObj) -> bool:
	return _near_player(wo.pos)


## Talk reach (07A4:08EC 0915..0B39): per axis, no size margin, strict: 75 > |d| (params +8, 07A4:09BD..09D5).
func in_talk_range(wo: WorldObj) -> bool:
	var talk_range := float(GameState.params.get("talk_range", 75))
	var dp := wo.pos - _player_orig()
	return absf(dp.x) < talk_range and absf(dp.y) < talk_range and absf(dp.z) < talk_range


## The player's position in original units, at the pod's height (y = -10, 1B7D:1202).
func _player_orig() -> Vector3:
	var p := WorldLoader.to_original(player.global_position)
	return Vector3(p.x, -10.0, p.z)


## The original's model radius (.3D header word 5, model+0x12), original units.
func _radius(wo: WorldObj) -> float:
	return HazardFX.radius(wo)


## Resolves a crosshair collider to what it is: {"obj": WorldObj} / {"animal": dict} / {"steak": dict} / {}
func _what(target: Node) -> Dictionary:
	if target == null:
		return {}
	if target.has_meta("obj_index"):
		return {"obj": loader.objects[target.get_meta("obj_index")]}
	if target.has_meta("animal"):
		return {"animal": target.get_meta("animal")}
	if target.has_meta("steak"):
		return {"steak": target.get_meta("steak")}
	return {}


func _near_player(p: Vector3, extra := 0.0) -> bool:
	var me := WorldLoader.to_original(player.global_position)
	return absf(p.x - me.x) + absf(p.z - me.z) <= REACH + extra


func _on_interact(target: Node) -> void:
	var t := _what(target)
	_click_fatigue()  # every click in the 3D view, on nothing too (07A4:1DFA)
	if t.has("steak"):
		if not _near_player(t.steak.pos):
			hud.show_message(GameState.engine_text("out_of_reach"), 1.5)
			return
		# a steak takes a free one of the 20 blank records the engine appends (07A4:2201..2231); those never
		# count toward the carry caps (102F:24F8), so only running out of records refuses it
		var it := GameState.free_steak_item()
		if it.is_empty():
			hud.show_message(GameState.engine_text("inventory_full"), 2.0)
			return
		it.in_inventory = 1
		animals.take_steak(t.steak)
		hud.show_message(I18n.ui("picked_up") % it.name, 2.0)
		vm.item_event(int(it.index), 1)
		_take_into_hand(it)
		return
	if not t.has("obj"):
		return
	var wo: WorldObj = t.obj
	var idx := wo.index
	if GameState.npcs.has(idx):
		# touching an NPC: a click with no active hand on a non-item object in touch reach raises A(obj, 99),
		# NPCs included (07A4:21A1..2251 -> 20DE); with the remake's fixed buttons E does it before the talk
		# (only planet 1 T14 uses it: touching the customs officer runs ZONE_OFF 105)
		if _in_reach(wo):
			vm.object_event(EventVM.Ev.ACTION, wo, 99)
		_start_talk(idx)
		return
	# item pickup (102F:1F17)
	for it in GameState.items:
		if int(it.world_obj) == idx and idx > 0 and int(it.in_inventory) == 0 and int(it.holder) < 10 and not it.spare:
			if not _in_pickup_reach(wo):
				hud.show_message(GameState.engine_text("out_of_reach"), 1.5)
				return
			if wo.id == 87 and wo.var_byte & 1:
				return  # an armed mine can't be taken (20D7..20F3)
			vm.item_event(int(it.index), 1)  # O(item,1) fires even if storing then fails (20FB)
			# caps: class 0 (objects) and class 1 (weapons) only (23E9 2483..2518); the count stops before the
			# 20 steak records ([0x2BD2] - 20, 102F:24F8), so carried steaks don't count
			var cap_key: String = {0: "max_objects_carried", 1: "max_weapons_carried"}.get(int(it.holder), "")
			if cap_key != "":
				var n := GameState.player_items().filter(func(x): return int(x.holder) == int(it.holder) \
						and not x.get("dynamic", false)).size()
				if n >= int(GameState.params.get(cap_key, 10)):
					hud.show_message(GameState.engine_text("inventory_full"), 2.0)
					return
			it.in_inventory = 1
			wo.room = 0  # a taken item loses its room (07A4:0DC8)
			wo.hidden = true
			wo.sync()
			hud.show_message(I18n.ui("picked_up") % CardGates.display(it), 2.0)
			_auto_radar()
			_take_into_hand(it)
			return
	if not _in_reach(wo):
		hud.show_message(GameState.engine_text("out_of_reach"), 1.5)
		return
	vm.object_event(EventVM.Ev.ACTION, wo, 99)


func _on_use(target: Node) -> void:
	var i: int = GameState.hand.tool
	var t := _what(target)
	# F aimed at something near stands for a click in the 3D view, which costs fatigue whatever follows
	# (07A4:1DFA); F on nothing near is the remake's F3 (arm / disarm, 07A4:0816), not a click
	if t.has("obj") and _in_reach(t.obj, 2.0):
		_click_fatigue()
	if i < 0:
		hud.show_message(I18n.ui("no_tool"), 1.5)
		return
	var it := GameState.item(i)
	if t.has("obj") and _in_reach(t.obj):
		# using an item on an object raises action(kind) on it (07A4:20D7)
		play_sound(int(it.sound), null, 0)  # the item's own sound, at the file's rate (07A4:20B2)
		vm.object_event(EventVM.Ev.ACTION, t.obj, int(it.kind))
		vm.item_event(i, 3)
		return
	if t.has("obj") and _in_reach(t.obj, 2.0):
		# aimed at something just too far: msg 47, as the original's out-of-reach click (the remake's F
		# also arms the tool when aimed at nothing nearby)
		hud.show_message(GameState.engine_text("out_of_reach"), 1.5)
		return
	# no target: arm / disarm the tool hand (F3, 07A4:0816); armed tools act every tick (_tool_tick). The original's
	# F3 arms the current hand, which may be the weapon hand; the remake's F always means the tool (user decision,
	# 2026-10-02) and the fire key arms a mine (_on_fire)
	_current_hand = "tool"
	_toggle_arm("tool")


## Player shots are hit-scan, as in the original (07A4:1DD8 -> 102F:1220, §5.2): the object under the
## crosshair takes the damage at once, with no range limit; the shot itself is only an animation
## (PlayerShot). Mines return silently; after a paid shot O(weapon, 3) fires (07A4:2106..2197).
func _on_fire(target: Node) -> void:
	_click_fatigue()  # a click in the 3D view, refused shots too (07A4:1DFA)
	var i: int = GameState.hand.weapon
	if i < 0:
		hud.show_message(I18n.ui("no_weapon"), 1.5)
		return
	var w := GameState.item(i)
	var kind := int(w.kind)
	if kind == 8:
		# mines can't be fired (07A4:2114); arming the weapon hand only matters for them, so the remake's fire key
		# arms / disarms a mine (the original's F3 on the weapon hand; user decision, 2026-10-02)
		_current_hand = "weapon"
		_toggle_arm("weapon")
		return
	var cost := int(w.charge)
	if stats.charge < cost:
		hud.show_message(GameState.engine_text("not_enough_charge"), 1.5)
		return
	stats.charge -= cost
	play_sound(int(w.sound), null, 0)
	var dmg := int(GameState.params.get("damage_base", 5))
	var t := _what(target)
	var sub := int(w.get("param", 0))  # item +0xC: needle sub-effect (M4)
	# the animation's length: |dx|+|dy|+|dz| from the player to the target (102F:1229..138D)
	var tpos = null
	if t.has("animal"):
		tpos = t.animal.proxy.pos
	elif t.has("obj"):
		tpos = t.obj.pos
	elif t.has("steak"):
		tpos = t.steak.pos
	var dist := -1.0
	if tpos is Vector3:
		var me := _player_orig()
		dist = absf(tpos.x - me.x) + absf(tpos.y - me.y) + absf(tpos.z - me.z)
	var own := _item_world_obj(i)
	PlayerShot.play(self, kind, own.model_name if own else "GRENADE.3D", dist,
		player.interact_ray.get_collision_point() if player.interact_ray.is_colliding() else null)
	if t.has("animal"):
		animals.hurt(t.animal, dmg, kind, true, sub)
	elif t.has("obj"):
		var wo: WorldObj = t.obj
		# id 88 = a living NPC body (102F:1E89 -> 1585:1EC9); anything else, a corpse (id cleared to 0 at
		# death) included, gets the generic D(obj, kind) (102F:1ED3..1EEB)
		if GameState.npcs.has(wo.index) and wo.id == 88:
			combat.hurt_npc(GameState.npcs[wo.index], dmg, kind, sub)
		else:
			vm.object_event(EventVM.Ev.HIT, wo, kind)
	# remake look (ExplosionFX): a grenade bursts where it lands, after its flight (PlayerShot); a shot world
	# grenade (id 950: its HIT script is the mine's blast) goes off like a mine
	var world_grenade: bool = t.has("obj") and (t.obj as WorldObj).id == 950
	if world_grenade or (kind == 7 and player.interact_ray.is_colliding()):
		var flight := 0.0 if PlayerShot.BEAMS.has(kind) else \
			PlayerShot.frames_for(dist if dist >= 0.0 else PlayerShot.MISS_DISTANCE) * PlayerShot.FRAME
		ExplosionFX.blast(self, WorldLoader.to_godot(t.obj.pos) if world_grenade else player.interact_ray.get_collision_point(),
			ExplosionFX.MINE_SIZE if world_grenade else ExplosionFX.GRENADE_SIZE, flight, t.obj if world_grenade else null)
	if kind == 7:  # grenades are consumed (102F:16FD)
		w.in_inventory = 0
		GameState.unequip(i)
	vm.item_event(i, 3)


## Every click in the 3D view: fatigue +1 and the stat update (07A4:1DFA..1DFE).
func _click_fatigue() -> void:
	stats.fatigue += 1
	stats.stat_update()


## Selects the next item of a pocket (F4 tools / F5 weapons, 07A4:12DD..132B). When one is found it
## becomes the current hand and that hand is disarmed; then 07A4:24BA disarms the hand that isn't
## current. All without an event: no A(item, 85) (07A4:12ED..12F6, 131D..1326).
func _cycle_hand(h: String) -> void:
	_select_next(h)
	if h in ["tool", "weapon"]:
		if GameState.hand[h] >= 0:
			_current_hand = h
			if _armed_hand == h:
				_armed_hand = ""
		if _armed_hand != "" and _armed_hand != _current_hand:
			_armed_hand = ""  # 07A4:24BA


func _select_next(h: String) -> void:
	var list := GameState.player_items().filter(func(it): return GameState.pocket_of(it) == h)
	if list.is_empty():
		GameState.hand[h] = -1
		return
	var cur := list.map(func(it): return int(it.index)).find(GameState.hand[h])
	GameState.hand[h] = int(list[(cur + 1) % list.size()].index)


## Remake addition (inventory panel, IDEAS.md F1): puts carried item `i` in its hand, as cycling to it would.
## Tool / weapon: an armed item in that hand is switched off first (its 85 event) and the hand becomes the
## current one (_cycle_hand); armour: the shield swap of H (_swap_armour); detector: selected, as V does.
func equip_item(i: int) -> void:
	var it := GameState.item(i)
	if it.is_empty() or int(it.in_inventory) == 0 or int(it.holder) >= 10:
		return
	var h := GameState.pocket_of(it)
	match h:
		"armour":
			var old: int = GameState.hand.armour
			if old == i:
				return
			if old >= 0:
				GameState.item(old).charge = stats.shield
			GameState.hand.armour = i
			stats.shield = int(it.charge) if stats.armour_active else 0
		"radar":
			GameState.hand.radar = i
		_:
			if GameState.hand[h] != i and _armed_hand == h:
				_toggle_arm(h)
			GameState.hand[h] = i
			_current_hand = h


## Remake addition (IDEAS.md D1/D2): the journal (J, or Esc → Journal): objective, clues, story, hints.
func open_journal() -> void:
	var j := Journal.new()
	j.host = self
	add_child(j)


## Arms / disarms a hand item: A(item object, 84 on / 85 off) (07A4:0816). One hand armed at a time.
func _toggle_arm(h: String) -> void:
	var i: int = GameState.hand.get(h, -1)
	if i < 0:
		hud.show_message(I18n.ui("nothing_in_hand"), 1.5)
		return
	if _armed_hand != "" and _armed_hand != h:
		_armed_hand = ""  # the other hand is disarmed silently (07A4:24BA, no 85)
	var on := _armed_hand != h
	_armed_hand = h if on else ""
	var wo := _item_world_obj(i)
	if wo:
		vm.object_event(EventVM.Ev.ACTION, wo, 84 if on else 85)
	hud.show_message(I18n.ui("item_on" if on else "item_off") % CardGates.item_name(i), 1.5)


func is_armed(h: String) -> bool:
	return _armed_hand == h


## Tool subtype 6 armed (07A4:27ED sets [0xE28]; unused by the shipped data): a protective field. Within
## 80 units of the player on every axis NPCs skip their AI (1585:03AC), animals skip theirs (03A5:06F7),
## enemy projectiles end (1585:122F, lifetime 0) and movers treat the spot as a wall (1F65:1301, field_wall).
## The frame effects draw 12 growing boxes (FieldFx) and clear the flag every frame (2243:1A7E..1BCC), so in
## the original it only reached ticks after the first of a frame; here it holds while the tool is armed.
const FIELD_RANGE := 80.0


func field_active() -> bool:
	if _armed_hand != "tool" or _dead or stats.resting or GameState.hand.tool < 0:
		return false
	var it := GameState.item(GameState.hand.tool)
	return int(it.holder) == 0 and int(it.kind) == 6


func in_field(pos: Vector3) -> bool:
	if not field_active():
		return false
	var d := pos - _player_orig()
	return absf(d.x) < FIELD_RANGE and absf(d.y) < FIELD_RANGE and absf(d.z) < FIELD_RANGE


## The field as a wall (1F65:1301..13B5): the first test of the mover wall test 1F65:12E0 (NPC steps
## 1585:0869/0B2F, animal steps 03A5:0E4F/38B6, projectiles 1585:1891) returns "blocked" when the new point
## is within 80 units of the player on x and z (no y test), before any zone is looked at.
func field_wall(pos: Vector3) -> bool:
	if not field_active():
		return false
	var d := pos - _player_orig()
	return absf(d.x) < FIELD_RANGE and absf(d.z) < FIELD_RANGE


## Armed tools act every tick (07A4:2551): oxygen/recharge +1 per tick from their units, the thermal
## regulator steps temperature toward 10 for `cost` charge. Each tick fires O(item, 3).
func _tool_tick() -> void:
	if _armed_hand != "tool":
		return
	var i: int = GameState.hand.tool
	if i < 0:
		return
	var it := GameState.item(i)
	var acted := false
	match int(it.kind):
		2:
			if int(it.charge) > 0 and stats.oxygen < SurvivalStats.MAX[2]:
				stats.oxygen += 1
				it.charge = int(it.charge) - 1
				acted = true
		4:
			if int(it.charge) > 0 and stats.charge < SurvivalStats.MAX[5]:
				stats.charge += 1
				it.charge = int(it.charge) - 1
				acted = true
		5:
			if stats.temperature != 10 and int(it.charge) < stats.charge:
				stats.temperature += 1 if stats.temperature < 10 else -1
				stats.charge -= int(it.charge)
				acted = true
		6:
			# subtype 6 (07A4:27BC..27ED): no cost, no label; the item sound, O(item, 3) and the "field" flag
			# [0xE28] every tick (see field_active)
			play_sound(int(it.sound), null, 0)
			vm.item_event(i, 3)
			return
	if acted:
		hud.show_message("%s (%d)" % [GameState.item_name(i), int(it.charge)], 0.5)
		vm.item_event(i, 3)
		# the item's sound on every tick it acts (07A4:25D5 recharge, 2680 oxygen, 26FC/2776 thermal)
		play_sound(int(it.sound), null, 0)
		if int(it.kind) != 4:  # the recharge tool runs no stat update (07A4:258A..2617)
			stats.stat_update()  # 07A4:2661 oxygen / 2720, 279A thermal


## Drop / throw the current hand's item (F2 eject, 07A4:0CB7): the hand is emptied and switched off
## WITHOUT A(item, 85) (an armed mine stays armed), O(item, 2) fires, the item stops being owned, and it
## flies for 6 ticks as a harmless projectile (CombatSystem.throw_item) along the player's heading, from
## one 10-unit step ahead, then lands where it stopped and can be picked up again. Meat lands as a steak
## that feeds animals. A Traceur (class-0 tool, subtype 1) carries instance flag 0x4000: the first NPC
## or animal it meets is tagged (the detectors draw it in colour 6) and the Traceur is used up.
## The original sets 0x4000 on F2 only if the Traceur is still the armed tool (07A4:0F4C..0F81), a test
## that can't pass since the hand was cleared first (07A4:0CD0..0CD9); its inventory throw (102F:2708,
## 2948..296D) tags with any Traceur, armed or not. The remake's single throw key does the latter.
func _drop_item() -> void:
	var h := _current_hand
	var i: int = GameState.hand.get(h, -1)
	if i < 0:
		hud.show_message(I18n.ui("nothing_in_hand"), 1.5)
		return
	var it := GameState.item(i)
	if _armed_hand == h:
		_armed_hand = ""  # [0x189]/[0x18A] = 0, no 85 event
	GameState.unequip(i)
	vm.item_event(i, 2)
	it.in_inventory = 0
	var wo: WorldObj = null
	if not (int(it.kind) == 21 and int(it.get("obj_id", 0)) == 0):  # else virtual meat: lands as a steak
		wo = _item_world_obj(i)
		if wo:
			wo.hidden = true  # the object itself stays hidden during the flight (07A4:0DA8)
			wo.room = 0  # and loses its room (07A4:0DC8)
			wo.sync()
	# heading step: 10 units per tick (07A4:0DCD..0E59), start one step ahead at y = -1 (0E97..0F2A)
	var fwd := -player.global_transform.basis.z
	var d := WorldLoader.to_original(player.global_position + Vector3(fwd.x, 0, fwd.z).normalized()) 			- WorldLoader.to_original(player.global_position)
	var step := Vector3(d.x, 0, d.z).normalized() * CombatSystem.THROW_SPEED
	var from := WorldLoader.to_original(player.global_position) + step
	from.y = CombatSystem.THROW_Y
	combat.throw_item(i, wo, from, step, int(it.holder) == 0 and int(it.kind) == 1)
	hud.show_message(I18n.ui("item_dropped") % CardGates.item_name(i), 1.5)
	_select_next(h)


## V cycles the owned detectors and shows the detector's name; there is no "off" (F8, 07A4:113B 189D..19B9).
func _cycle_radar() -> void:
	var list := GameState.player_items().filter(func(it): return GameState.pocket_of(it) == "radar")
	if list.is_empty():
		hud.show_message(I18n.ui("no_detector"), 1.5)
		return
	var ids := list.map(func(it): return int(it.index))
	var cur := ids.find(GameState.hand.radar)
	GameState.hand.radar = ids[(cur + 1) % ids.size()]
	hud.show_message(GameState.item_name(GameState.hand.radar), 1.5)


## After storing an item: if no detector is selected, the first owned one is (07A4:27FD). The original
## calls it on a world pickup (102F:2565, 269C), after a load (0C0D:0BF2) and at world start (1B7D:1A9D,
## covered by the starting-kit selection); ITEM_PUT and trades don't.
func _auto_radar() -> void:
	if GameState.hand.radar < 0:
		_select_next("radar")


## A world pickup puts a tool (class 0) or weapon (class 1) straight into its hand and makes that hand the
## current one (102F:2585..2597); then 07A4:24BA disarms the other hand, without an event. With the remake's
## fixed buttons this is the item F / left click use next. That store path then fires O(item, 1) a second
## time (102F:25CA), so scripts counting pickups (theft) count a tool or weapon twice, as in the original.
func _take_into_hand(it: Dictionary) -> void:
	var h: String = {0: "tool", 1: "weapon"}.get(int(it.holder), "")
	if h == "":
		return
	GameState.hand[h] = int(it.index)
	_current_hand = h
	if _armed_hand != "" and _armed_hand != h:
		_armed_hand = ""
	vm.item_event(int(it.index), 1)  # 102F:25CA


## ITEM_TAKE on an item in a hand (0E4F:0AD5..0B30): a tool or weapon leaves its hand, which is disarmed and
## becomes the current one; armour stores the shield into the item (102F:0001), then shield 0 and armour
## off. No 85 event. Called by EventVM before the hands are emptied.
func item_taken(i: int) -> void:
	if GameState.hand.tool == i:
		if _armed_hand == "tool":
			_armed_hand = ""
		_current_hand = "tool"
	if GameState.hand.weapon == i:
		if _armed_hand == "weapon":
			_armed_hand = ""
		_current_hand = "weapon"
	if GameState.hand.armour == i:
		GameState.item(i).charge = stats.shield
		stats.shield = 0
		stats.armour_active = false
	if _armed_hand != "" and _armed_hand != _current_hand:
		_armed_hand = ""  # 07A4:24BA


## F10 (07A4:1374..13D4): only toggles the armour flag [0xD9C], shows the armour's name when it goes on and
## fires A(armour, 84 on / 85 off); the shield is left alone (it belongs to the selected armour, loaded
## and stored on selection, see _swap_armour). With no armour selected the original does nothing; the
## remake first selects the next owned one (as H would).
func _toggle_armour() -> void:
	if GameState.hand.armour < 0:
		_swap_armour()
	if GameState.hand.armour < 0:
		return
	stats.armour_active = not stats.armour_active
	if stats.armour_active:
		hud.show_message(GameState.item_name(GameState.hand.armour), 1.5)  # 07A4:1385..13A8
	var wo := _item_world_obj(GameState.hand.armour)
	if wo:
		vm.object_event(EventVM.Ev.ACTION, wo, 84 if stats.armour_active else 85)


## F9: select the next armour: the shield goes back into the old item (102F:0001) and the new one's is
## loaded (102F:0021), whether the armour is on or off (07A4:1335..1361).
func _swap_armour() -> void:
	var old: int = GameState.hand.armour
	if old >= 0:
		GameState.item(old).charge = stats.shield
	_select_next("armour")
	var i: int = GameState.hand.armour
	if i < 0:
		hud.show_message(I18n.ui("no_armour"), 1.5)
		return
	stats.shield = int(GameState.item(i).charge)
	hud.show_message(GameState.item_name(i), 1.5)


func _item_world_obj(i: int) -> WorldObj:
	var w := int(GameState.item(i).get("world_obj", 0))
	return loader.objects[w] if w > 0 and w < loader.objects.size() else null


# ------------------------------------------------------------------ dialogue

func _start_talk(npc_object: int) -> void:
	if _dialogue:
		return
	var npc: Dictionary = GameState.npcs[npc_object]
	if int(npc.hp) <= 0:
		return
	var wo := loader.objects[npc_object]
	if _debug_talk < 0 and not in_talk_range(wo):
		hud.show_message(GameState.strings.get("out_of_range", I18n.ui("out_of_range")), 1.5)
		return
	if dialogue_db == null or not Conversation.can_talk(npc):
		hud.show_message(GameState.strings.refuse)
		return
	# the talk's starting A and P are recorded before the Psycho acts (17E4:2997..29A4, then 2A80)
	var a0 := int(npc.A)
	var p0 := int(npc.P)
	# Psycho (17E4:2A80): an armed Psycho in the tool hand calms the NPC for its charge cost
	if _armed_hand == "tool" and GameState.hand.tool >= 0:
		var ps := GameState.item(GameState.hand.tool)
		if int(ps.holder) == 0 and int(ps.kind) == 3 and int(ps.charge) < stats.charge:
			npc.A = 0
			npc.P = 0
			stats.charge -= int(ps.charge)
			vm.item_event(int(ps.index), 3)
	hud.close_inventory()
	_dialogue = DialogueUI.new()
	add_child(_dialogue)
	_dialogue.open(dialogue_db, npc)
	_dialogue.conv.a0 = a0
	_dialogue.conv.p0 = p0
	var conv: Conversation = _dialogue.conv  # remake: clue and lore lines go into the journal (Journal)
	conv.line_shown.connect(func(speaker: String, text: String, _fa: Array):
		if speaker == "npc" and Journal.is_clue(conv.scene, conv.step):
			Journal.add(planet, String(npc.get("title", "")), text))
	player.controls_enabled = false
	_dialogue.closed.connect(func():
		_dialogue = null
		player.controls_enabled = true)


# ------------------------------------------------------------------ story screens, death

func _show_story(stem: String, bg: Texture2D = null, panel := Hud.DIA2_PANEL, color := Color(0, 0, 0, 0)) -> void:
	var path := I18n.story_path(stem)
	if not FileAccess.file_exists(path):
		return
	Journal.add_story(stem)  # remake: re-readable from the journal
	var text := FileAccess.get_file_as_string(path).replace("\r", "").strip_edges()
	player.controls_enabled = false
	await hud.show_text_screen(text.split("\n\n", false), bg, panel, color)
	player.controls_enabled = not _ending and not _dead


## INTER briefing backdrop (1E5D:0B75..0C3F): after planet 4 PERFD256.BIN/.PAL (the VGA picture; EGA used
## PERFD16.CMP), otherwise J16.CMP. The text goes into the picture's top-right screen: lines centred between
## x 134 and 315, from y 8, 6 pixels apart, in colour 14 after planet 1, else colour 9 (1E5D:001F..0055).
const INTER_PANEL := Rect2(134 / 320.0, 7 / 200.0, 182 / 320.0, 32 / 200.0)


static func inter_backdrop(from_planet: int) -> Array:
	if from_planet == 4:
		return [load(Game.data("images/PERFD256.png")), Color8(170, 242, 255)]  # PERFD256.PAL colour 9
	# J16 palette (DS:0B1C) colour 14 after planet 1, colour 9 after planet 2
	return [load(Game.data("images/J16.png")), Color8(239, 97, 178) if from_planet == 1 else Color8(223, 77, 40)]


## Arrival on a planet: the briefing of the planet left (the world waits, as the original shows it before
## the world loop), then sound 1, the teleport bands and the gradual heal (#28, 2243:174C).
func _arrive() -> void:
	var bd := inter_backdrop(_from_planet)
	get_tree().paused = true
	await _show_story("INTER%d" % _from_planet, bd[0], INTER_PANEL, bd[1])
	get_tree().paused = false
	stats.arrival_start()
	play_sound(1, null, 0)
	hud.arrival.play()


## A load from another planet's slot: the world load's arrival (counter 19 at 1B7D:19C5, sound 1 with the
## view jolt at 1B7D:1997) runs over the restored stats. No INTER briefing: the load resets [0xAFE] to -1,
## so the world loop shows EMPFD.CMP instead (1E5D, game_rules §1.1).
func _arrive_loaded() -> void:
	stats.arrival_start()
	play_sound(1, null, 0)
	hud.arrival.play()


var _intro_pause := false  # the new-game intro holds the world paused


## New game: the original intro crawl (PRESENT?.PGM). The original shows no INTER briefing on a new game.
func _new_game_intro() -> void:
	var path := I18n.story_path("PRESENT")
	player.controls_enabled = false
	# the world waits: the intro and the crawl run before the world loop starts (GO.EXE, then PRESENT)
	_intro_pause = true
	get_tree().paused = true
	await IntroAnim.play(self)  # GO.EXE's animated intro (games/ge/scripts/story/intro_anim.gd) comes before the crawl
	if FileAccess.file_exists(path):
		Journal.add_story("PRESENT")  # remake: re-readable from the journal
		await hud.show_crawl(FileAccess.get_file_as_string(path).replace("\r", "").strip_edges())
	_intro_pause = false
	get_tree().paused = false
	player.controls_enabled = true
	# the first world load has the arrival effect too: a new game starts at temperature 6, oxygen 6 and
	# life 0 (1 after the world load) and the effect fills them up (game_rules §4.5)
	stats.temperature = 6
	stats.oxygen = 6
	stats.life = 1
	stats.fatigue = 0
	stats.arrival_start()
	play_sound(1, null, 0)
	hud.arrival.play()


## Death (1B7D:030A): no respawn. The body stays, the death message shows, and the menu offers Load or
## New game (Resume just reopens it).
func _on_died() -> void:
	hud.close_inventory()  # the world runs behind the inventory panel, so death can come while it is open
	_dead = true
	player.controls_enabled = false
	# D(player, 98) is not raised here: only the damage routine does (CombatSystem.hurt_player, 1585:1DD7),
	# so a death by crush, suffocation, a hazard plate or a STAT op shows no dead-body FX
	# 1B7D:033C..0395: the body becomes visible, both hands are disarmed ([0x189]/[0x18A] = 0, no event),
	# the outside camera [0x18C] orbits it (+4° per loop, [0xA36], player.gd) and the view range is tripled
	_armed_hand = ""
	player.start_death_orbit()
	ViewRange.current *= 3
	# msg 53: 12CE:2259 turns every message into it while life is 0; the death loop shows it again (with the
	# beep) whenever the line is free (1B7D:0399..03AE, see _game_tick)
	hud.dead_message = GameState.engine_text("you_are_dead")
	hud.show_message(hud.dead_message)
	if test_mode:
		return
	await get_tree().create_timer(3.0).timeout
	_death_menu = true
	if not menu.visible:
		menu.open(true)  # while dead only New game and Load (1B7D:030A)


func _process(_delta: float) -> void:
	if classic_look:
		_classic_frame()
	if _dead and _death_menu and not test_mode and menu and not menu.visible and not get_tree().paused:
		menu.open(true)  # closed while dead (Esc): it comes back
	if stats and not _dead:  # "Optimal mode" adapts the view range every rendered frame (1B7D:21BE; not in the death loop)
		ViewRange.frame(_delta * 1000.0, stats.moving)
	if hud and player:
		var pr := {} if _dialogue or _dead or _ending else target_prompt(player.target())
		hud.set_target_label(String(pr.get("text", "")), bool(pr.get("dim", false)))


## The low-health vignette's view of the game (LowHealthVignette.probe): health = life / 137; not during the
## arrival heal or the ending; hidden under the menus, a conversation and the story screens; off in F2 and on death.
func low_health_state() -> Dictionary:
	if stats == null or hud == null:
		return {"health": -1.0}
	return {
		"health": float(stats.life) / SurvivalStats.MAX[3] if stats.arrival == 0 and not _ending else -1.0,
		"rect": hud.cockpit.view_rect() if hud.cockpit else Rect2(),
		"classic": classic_look,
		"covered": _dialogue != null or hud.text_screen_open() or _intro_pause,
		"dead": _dead or stats.life <= 0,
	}


## Remake addition (IDEAS.md C3): the hover label as an interaction prompt, verb + key + target:
## "[E] Talk: <title>", "[E] Take <item>", "[E] Use" (objects with a touch trigger A(obj, 99), e.g. doors,
## teleporters, terminals), "[F] Use <tool>" (objects with a trigger for any tool kind 1..21, when a tool is
## selected), greyed with "out of reach" when E / F would not reach from here. Same reach rules as the
## actions (_on_interact, _on_use, _start_talk). Returns {"text", "dim"} or {}.
func target_prompt(target: Node) -> Dictionary:
	var t := _what(target)
	var label := target_label(target)
	if t.has("steak"):
		return _prompt(I18n.ui("prompt_take") % label, _near_player(t.steak.pos)) if label != "" else {}
	if not t.has("obj"):
		return {"text": label, "dim": false} if label != "" else {}  # an animal: its label only
	var wo: WorldObj = t.obj
	if wo.hidden or not _in_reach(wo, 2.0):
		return {}
	if GameState.npcs.has(wo.index):
		if int(GameState.npcs[wo.index].hp) <= 0:
			return {"text": label, "dim": false}
		return _prompt(I18n.ui("prompt_talk") % label, in_talk_range(wo))
	if label != "":
		return _prompt(I18n.ui("prompt_take") % label, _in_pickup_reach(wo))
	var acts := _object_actions(wo)
	var parts := []
	if acts[0]:
		parts.append(I18n.ui("prompt_use"))
	if acts[1] and GameState.hand.tool >= 0:
		parts.append(I18n.ui("prompt_use_tool") % InventoryPanel.display_name(GameState.item(GameState.hand.tool)))
	return _prompt("     ".join(parts), _in_reach(wo)) if not parts.is_empty() else {}


func _prompt(text: String, reachable: bool) -> Dictionary:
	return {"text": text if reachable else I18n.ui("prompt_out_of_reach") % text, "dim": not reachable}


var _actions_cache := {}


## [has a touch trigger A(obj, 99 or any), has a trigger for some tool kind 1..21] (cached per object and id).
func _object_actions(wo: WorldObj) -> Array:
	var key := "%d/%d" % [wo.index, wo.id]
	if not _actions_cache.has(key):
		var tools := false
		for k in range(1, 22):
			if vm.has_trigger(EventVM.Ev.ACTION, wo, k):
				tools = true
				break
		_actions_cache[key] = [vm.has_trigger(EventVM.Ev.ACTION, wo, 99) or vm.has_trigger(EventVM.Ev.ACTION, wo, 0), tools]
	return _actions_cache[key]


## Label of what is under the crosshair (12CE:2425, shown on click in the original; on hover here):
## an NPC's title, an item's name with its units for oxygen/recharge ("%s (%d)"), an animal, a steak.
## Only near things (twice the reach) are labelled.
func target_label(target: Node) -> String:
	var t := _what(target)
	if t.has("steak"):
		return I18n.ui("steak") if _near_player(t.steak.pos, REACH) else ""
	if t.has("animal"):
		return I18n.ui("animal") if _near_player(t.animal.proxy.pos, REACH) else ""
	if not t.has("obj"):
		return ""
	var wo: WorldObj = t.obj
	if wo.hidden or not _in_reach(wo, 2.0):
		return ""
	if GameState.npcs.has(wo.index):
		return String(GameState.npcs[wo.index].get("title", ""))
	for it in GameState.items:
		if int(it.world_obj) == wo.index and wo.index > 0 and int(it.in_inventory) == 0 and int(it.holder) < 10 and not it.spare:
			if int(it.holder) == 0 and int(it.kind) in [2, 4]:
				return "%s (%d)" % [it.name, int(it.charge)]
			return CardGates.display(it)  # remake: cards named by their gate (classic look: original)
	return ""


func _overhead_camera() -> void:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var r := loader.bounds
	cam.size = maxf(r.size.x, r.size.y) * Model3D.unit_scale * 1.05
	var c := WorldLoader.to_godot([r.get_center().x, 0, r.get_center().y])
	cam.position = Vector3(c.x, 300, c.z)
	cam.rotation = Vector3(-PI / 2, 0, 0)
	cam.far = 1000
	add_child(cam)
	cam.make_current()
	environment.fog_enabled = false
	hud.visible = false


func _setup_environment() -> void:
	_env_art = EnvArt.build(planet)
	environment = _env_art.environment
	var we := WorldEnvironment.new()
	we.environment = environment
	add_child(we)
	_world_env = we
	add_child(_env_art.sun)
