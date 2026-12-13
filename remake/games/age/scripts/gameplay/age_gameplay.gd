class_name AgeGameplay
extends Node
## AGE's gameplay on the 3D host (AgeMain): survival stats (AgeStats), the item selector (AgeSelector), combat,
## Beings and creatures (AgeCombat), ticking in the original's 70 ms steps, the player's buttons, aiming, the
## remake / classic looks of shots and hits, and the death edge. README "AGE gameplay".
##
## Attached by AgeMain.build (`AgeGameplay.attach(host)`, after the player and HUD, before the scripts start;
## `AgeStats.install(state)` runs before the level runtime is built, so the event VM's STAT ops, the runtime's
## death test and this node share one stats object).
##
## Buttons (the shared Controls actions, GE's conventions applied to the AGE mechanics):
##   fire (left click / RT)    fire the selector's weapon at the aimed object (switches it on first, = F1)
##   use_item (F / X pad)      use the selector's tool on the aimed object within reach; aimed at nothing:
##                             switch the selector's item on / off (F1; per-tick tools act while on)
##   interact (E / A)          pick up the aimed item / talk to the aimed Being / touch the object (A 0x63)
##   drop_item (X / Back)      throw the selector's item (F10)
##   cycle_tool (Tab)          next carried item into the selector; cycle_weapon (Q) next weapon
##   cycle_armour (H), F7      stasis screen +1; toggle_armour (G), F8: screen -1 (GE's armour keys: the screen
##                             is AGE's armour)
##   tone_1 / tone_2 (1 / 2)   swap the selector with preselected object 1 / 2
## API for the HUD / cockpit / save agent: `stats`, `selector`, `combat`, `target` (the aimed WorldObj, signal
## target_changed), `target_label()`, signals hud_changed, player_hurt(damage, kind, source_pos) (damage arcs,
## the hit flash), windup(obj); `flash_on_hit` (false: no hit flash at all, for screenshots);
## static save_dict(state) / load_dict(state, d) (stats + selector); aim_point() / view_rect() are taken from the
## host when it has them (a cockpit's 3D view), else the window centre / the whole window.

signal hud_changed
signal player_hurt(damage: int, kind: int, source_pos: Vector3)
signal target_changed(obj: WorldObj)
signal windup(obj: WorldObj)

const TICK := 0.07
const DEATH_FRAMES := 15           # "YOU'RE DEAD!" frames before M9_00 (14D0:044C..04D3)
const DEATH_LEVEL := "M9_00"
const STR_DEAD := 15
const PICK_MAX := 2000.0           # units
const GUN_LEFT := Vector2(25.0 / 320.0, (120.0 - 31.0) / 90.0)
const GUN_RIGHT := Vector2(294.0 / 320.0, (120.0 - 31.0) / 90.0)
## Remake look of a damage type (README "AGE gameplay" Looks, shots review 2026-10-03), one per AGE weapon:
## [player look, ShotFX family of the player's impact / flying shot, family of a Being's / creature's shot,
## scale of that NPC shot]. Player looks: a beam kind for ShotFX.beam (9 white stunner, 12 red laser, 13 heavy
## laser, five lines) or "shot" = a flying projectile of the family from the guns to the target (gel ball,
## gas cloud, plasma ball), "lob" = the grenade's arc and burst.
##   1 spherogel: a frost-blue gel ball with frost sparkles and mist, a frost splat where it lands;
##   3 gas projector: a green gas cloud drifting and spreading, a gas burst; (creatures' bites / spit: gas)
##   5 fusion gun: an orange plasma ball with an ember trail, a scorch mark;
##   7 grenade: lobbed with a smoke trail, then the explosion;
##   9 stunner: a white beam with electric arcs at the hit;
##   12 lasers C / D / E: a red beam, sparks and a small scorch; NPCs: twin red bolts;
##   13 lasers A / B: the heavy beam (five lines), a bigger burn; NPCs: big twin bolts.
const LOOKS := {1: ["shot", "frost", "frost", 1.0], 3: ["shot", "gas", "gas", 1.0], 5: ["shot", "plasma", "plasma", 1.0],
	7: ["lob", "grenade", "grenade", 1.0], 8: ["lob", "grenade", "grenade", 1.0], 9: [9, "laser_white", "electric", 1.0],
	12: [12, "laser_red", "turret", 1.0], 13: [13, "laser_heavy", "turret", 1.6]}
## The original's hit picture (1A7E:28C4..2A3C): 2OM.RXY rect 0x39 blitted at the target for a few retraces.
const HIT_RECT := 0x39
const SHOT_TICKS := 2              # remake look: a flying player / NPC shot takes two ticks to its target
const ANIM_PERIOD := 0.1           # the sprite hook's pass ([0x85C]: at least 100 ms apart)

var host
var state: AgeState
var stats: AgeStats
var selector: AgeSelector
var combat: AgeCombat
var runtime                        # AgeLevelRuntime when the scripts run
var target: WorldObj
var flash_on_hit := true
## The palette steps of the original's hit flash (x k / 20, one per retrace; 20 = back to normal) and the remake
## looks' veil (alpha fades at FLASH_FADE per second: ~90 ms).
const PAL_FLASH_STEPS := [36, 52, 68]
const FLASH_COLOR := Color(1.0, 0.92, 0.72, 0.3)
const FLASH_FADE := 3.5
var _pal_flash_t := -1.0
var _pal_flash_step := -1
## Objects (creatures) shown by a script while in sight, kept out of view until they are not (remake look).
var held := {}
var ticks := 0
var dead_frames := -1
## The level the death edge asked for ("" = none yet; tests).
var death_request := ""
var _acc := 0.0
## Bumping a Being (0A2D:0791..0805): ms of the last CHOC1, the sound at most every 2000 ms.
const BUMP_SOUND := 102
var _bump_sound_ms := -100000
var _interp := {}                  # obj index -> [previous, current] original positions, [previous, current] matrices
var _shown := {}                   # creature obj index -> was visible last frame
var _baseline := false
var _layer: CanvasLayer
var _flash: ColorRect
var _lines: Node2D
var _speed := Vector2.ZERO
## The missile camera (AgeMissile; the remake's `missile_camera` key, the dashboard's missile button).
var missile := AgeMissile.new()
## Remake look of the flight (README "AGE leftovers" Missile drawn): the MISSIL art at the camera object's pose
## every frame, tracked by ShotFX (exhaust flame, glow, smoke trail, light), the view a little behind it
## (CHASE). The original never draws MISSIL.3D (the camera object [0x1B04] is a model-less view node,
## 10C3:0559 via 2C81:005B, and OBJ.3DW's -111 entry is never read), so the classic look shows nothing.
## Null while no missile flies.
var missile_node: Node3D
## Remake looks: the view sits CHASE (original units: x right, y up, z back in the missile's own frame) from
## the missile so it is in sight; the classic look keeps the view on the camera object, as the original.
const CHASE := Vector3(0, 3.5, 20)
## The exhaust's scale for ShotFX's "missile" family (its glow, flame and smoke are sized for GE's shots; the
## missile is seen from close behind).
const EXHAUST_SCALE := 0.45
var _missile_tracked := false
## Remake looks in flight: a subtle "camera feed" (desaturated, faint scanlines) over the 3D view, on a canvas
## layer under the HUD (games/age/shaders/age_missile_feed.gdshader); the classic look has the original's
## grey palette and flat sky / ground instead (AgeMain, AgeMissile.flat_colours).
var feed: ColorRect
const FEED_LAYER := 1
## Remake look of the scripted grenade blast (EXPLOS01 / NBC, level label 16) and the one place every
## explosion of this level goes through (one blast per event). AgeBlast.
var blast: AgeBlast
var _cam_local := Transform3D.IDENTITY
var _anim_t := 0.0
## Turret shots in flight (AgeCombat.turret, zones 300 + n): uid -> {node, prev, cur} (original positions, drawn
## between ticks in the remake look). The original draws a pool object with OBJ.3DW's -106 model, PROJECT.3D
## ([0x264A], 116C:05ED), which the classic look shows unrotated (the line along world x, as the original's pool
## object); the remake look a red bolt pair (ShotFX "turret").
var _turret_shots := {}
const TURRET_SHOT_MODEL := "PROJECT.3D"


static func attach(p_host) -> AgeGameplay:
	var g := AgeGameplay.new()
	g.name = "Gameplay"
	g.host = p_host
	g._setup()
	p_host.add_child(g)
	return g


func _setup() -> void:
	state = host.state
	stats = AgeStats.install(state)
	selector = AgeSelector.of(state)
	combat = AgeCombat.new()
	var scripts = host.get("scripts")
	runtime = scripts.runtime if scripts else null
	combat.mover_blocked = _blocked
	combat.drawn = _drawn
	combat.setup(state, host.loader, state.level_data, runtime.npcs if runtime else null)
	combat.vm = runtime.vm if runtime else (host.vm if host.vm and host.vm.has_method("item_event") else null)
	combat.actors = host.actors
	missile.params = state.level_data.get("params", [])
	if runtime == null:
		# the energy bonus (params +0x2A, 116C:19D1: new-game mode only = the run's first level); the
		# runtime's when the scripts run
		var p: Array = state.level_data.get("params", [])
		if p.size() > 21 and String(state.previous_level) == "" and not state.has_cache(host.level):
			stats.set_stat(AgeStats.DOSE, mini(stats.dose() + int(p[21]), AgeStats.DOSE_MAX))
	var snap: Dictionary = state.get_meta("age_gameplay_cache", {}).get(host.level, {})
	if not snap.is_empty() and state.has_cache(host.level):
		combat.restore(snap)
	combat.message.connect(_message)
	combat.player_hit.connect(_on_player_hit)
	combat.windup.connect(_on_windup)
	combat.shot.connect(_on_shot)
	combat.mine_blast.connect(func(o): _blast(o.pos, 2.5))
	combat.killed.connect(_on_killed)
	combat.player_fired.connect(_on_fired)
	if host.player and "being_blocked" in host.player:
		host.player.being_blocked = combat.being_blocks
	combat.tool_sound.connect(func(_i: int, snd: int) -> void:
		if host and host.has_method("play_sound"):
			host.play_sound(snd, null, 0, 1))  # the player's own tool: flat
	combat.turret_fired.connect(_on_turret_fired)
	combat.turret_shot_ended.connect(_on_turret_shot_ended)
	if runtime:
		# the player's zone test (AgeLevelRuntime.player_zone_tick) finds the player inside zone 300 + n
		runtime.turret_zone.connect(func(i: int) -> void: combat.turret(i))
	stats.stat_changed.connect(func(_i, _v): hud_changed.emit())
	stats.warning.connect(func(i): _message(state.global_message(i)))
	selector.changed.connect(func(): hud_changed.emit())


func _ready() -> void:
	process_priority = 50  # after the level runtime: its syncs, then the interpolation / hold below
	_speed = Vector2(host.player.speed, host.player.strafe)
	_layer = CanvasLayer.new()
	_layer.layer = 5
	add_child(_layer)
	_flash = ColorRect.new()
	_flash.color = Color(FLASH_COLOR, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_flash)
	_lines = Node2D.new()
	_layer.add_child(_lines)
	blast = AgeBlast.attach(host, self)
	var fl := CanvasLayer.new()
	fl.name = "MissileFeed"
	fl.layer = FEED_LAYER
	add_child(fl)
	feed = ColorRect.new()
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feed.set_anchors_preset(Control.PRESET_FULL_RECT)
	var fm := ShaderMaterial.new()
	fm.shader = load("res://games/age/shaders/age_missile_feed.gdshader")
	feed.material = fm
	feed.visible = false
	fl.add_child(feed)
	if DisplayServer.get_name() != "headless" and not "--no-warmup" in OS.get_cmdline_user_args():
		_warm_up()
	tree_exiting.connect(_on_exit)


## Shader warm-up (README "Remake choices": pre-compiled shaders): the shot and explosion pools are built now,
## and one instance of each look, the missile art and every look of the level's art (AgeArtWarmup: the art
## scenes with their animation / morph parts, the classic palette, the env art) render for a few frames in a
## parked viewport sharing the level's world and the main view's MSAA (the earlier own viewport here had no
## MSAA, so it compiled pipelines the 4x MSAA main view never uses).
func _warm_up() -> void:
	ShotFX.of(host)
	ExplosionPool.of(host)
	var extra: Array = [ShotFX.warm_instance(), ExplosionFX.warm_instance()]
	var mis := _missile_art()   # the missile's remake art (its materials compile now, not at the first launch)
	if mis:
		extra.append(mis)
	AgeArtWarmup.run(host, extra)
	_warm_feed()


## The camera feed's canvas shader compiles now: drawn (unchanged picture) for a few frames, then hidden.
func _warm_feed() -> void:
	if feed == null:
		return
	var fm := feed.material as ShaderMaterial
	fm.set_shader_parameter("desaturate", 0.0)
	fm.set_shader_parameter("lines", 0.0)
	feed.visible = true
	for k in 3:
		await get_tree().process_frame
		if not is_instance_valid(feed):
			return
	fm.set_shader_parameter("desaturate", 0.5)
	fm.set_shader_parameter("lines", 0.06)
	_show_feed()


## The original's per-level cache keeps the creature records (SAVED.GAM): kept when the level is left with
## EXTERN 4 (the runtime's pending level asks for the cache), read back on re-entry.
func _on_exit() -> void:
	if missile.active:
		SpriteBillboard.hidden_all = false
	if runtime and is_instance_valid(runtime) and bool(runtime.pending_level.get("cache", false)):
		var c: Dictionary = state.get_meta("age_gameplay_cache", {})
		c[host.level] = combat.snapshot()
		state.set_meta("age_gameplay_cache", c)


# ------------------------------------------------------------------ tick

func _process(delta: float) -> void:
	if host.player == null:
		return
	_acc += delta
	while _acc >= TICK:
		_acc -= TICK
		tick()
	_hold_spawns()
	_interpolate()
	_place_turret_shots()
	_drive_missile_camera()
	_anim_t += delta
	if _anim_t >= ANIM_PERIOD:
		_anim_t = fmod(_anim_t, ANIM_PERIOD)
		anim_step()
	_update_target()
	if _flash.color.a > 0.0:
		_flash.color.a = maxf(0.0, _flash.color.a - delta * FLASH_FADE)
	if _pal_flash_t >= 0.0:
		# one VGA retrace (1/70 s) per step, and every step shown for at least one frame
		var step := mini(int(_pal_flash_t * 70.0), _pal_flash_step + 1)
		_pal_flash_step = step
		_pal_flash_t = maxf(_pal_flash_t, step / 70.0) + delta
		var pal: AgePalette = host.get("palette")
		if pal:
			pal.set_flash(PAL_FLASH_STEPS[step] if step < PAL_FLASH_STEPS.size() else 20)
		if step >= PAL_FLASH_STEPS.size():
			_pal_flash_t = -1.0


## One 70 ms tick, in the original's order (14D0:0295): the active tool, mines under the player, the
## environment (stats), then Beings, thrown items and creatures; the death sequence.
func tick() -> void:
	ticks += 1
	_interp.clear()
	for list in [combat.npcs, combat.creatures]:
		for r in list:
			var o := combat._obj(int(r.get("obj_index", -1)))
			if o:
				_interp[o.index] = [o.pos, o.pos, o.m, o.m]
	for pr in combat.projectiles:   # thrown items fly 10 units a tick: drawn between ticks too
		if pr.get("shot", false):
			continue   # turret shots have no world object (_place_turret_shots)
		var po := combat._obj(int(pr.obj))
		if po:
			_interp[po.index] = [po.pos, po.pos, po.m, po.m]
	if not combat.dead:
		_being_bump()
		combat.tool_tick()
		combat.mines_vs_player()
		if not combat.missile_mode:  # 14D0:0109: no heat / oxygen / screen step while the missile flies
			var p: Array = state.level_data.get("params", [])
			stats.env_tick(int(p[8]) if p.size() > 8 else 350, int(p[11]) if p.size() > 11 else 80, combat.missile_mode)
	if missile.active:
		missile.tick(_arrow())
		combat.view_pos = missile.pos
	combat.tick()
	for pr in combat.projectiles:
		if pr.get("shot", false) and _turret_shots.has(int(pr.uid)):
			var e: Dictionary = _turret_shots[int(pr.uid)]
			e.prev = e.cur
			e.cur = pr.pos
	for k in _interp.keys():
		var o := combat._obj(k)
		if o and o.pos.distance_to(_interp[k][0]) < 40.0:
			_interp[k][1] = o.pos
			_interp[k][3] = o.m
		else:
			_interp.erase(k)
	var stunned := combat.player_stun > 0
	host.player.speed = 0.0 if stunned else _speed.x
	host.player.strafe = 0.0 if stunned else _speed.y
	_death_step()


## 0A2D:0791..0805 (the per-tick HUD routine): a step refused by a Being while the player still moved on the
## other axis ([0x202] = 2, [0x1AF]) jolts the view (29D7:000F x 3, AgePlayer.jolt), costs 1 survival (then
## the clamp) and plays CHOC1 at most every 2 s. Fidelity pass 2026-10-08: the player walked through Beings.
func _being_bump() -> void:
	var pl = host.player
	if pl == null or not ("being_bump" in pl) or not pl.being_bump:
		return
	pl.being_bump = false
	if pl.has_method("jolt"):
		pl.jolt()
	stats.raw_set(AgeScriptStats.SURVIVAL, stats.survival() - 1)
	stats.clamp_stats()
	var now := ticks * int(TICK * 1000.0)
	if now - _bump_sound_ms > 2000:
		_bump_sound_ms = now
		if host.has_method("play_sound"):
			host.play_sound(BUMP_SOUND, null, 0, 1)


## Survival 0 (14D0:044C): nothing hits the player any more; "YOU'RE DEAD!" for 15 frames with the controls
## frozen, then M9_00 (not cached). When the scripts run, the level runtime does the same through AgeTravel
## (AgeLevelRuntime._death_step); this one only acts without it (free walk, tests).
func _death_step() -> void:
	if not combat.dead and stats.survival() <= 0:
		combat.dead = true
		dead_frames = DEATH_FRAMES
		end_missile()
		host.player.controls_enabled = false
		if runtime == null:
			_message(state.global_message(STR_DEAD))
	if dead_frames > 0 and runtime == null:
		dead_frames -= 1
		if dead_frames == 0:
			death_request = DEATH_LEVEL
			if host.has_method("goto_level") and not host.get("manual"):
				host.goto_level(DEATH_LEVEL, false)


## Drawing between ticks (remake look): Beings and creatures are drawn between their last two tick positions,
## as GE's projectiles; the classic look shows the tick positions (one picture per tick).
func _interpolate() -> void:
	if host.classic_look:
		return
	var a := clampf(_acc / TICK, 0.0, 1.0)
	for k in _interp:
		var o := combat._obj(k)
		if o and o.root:
			var pr: Vector3 = _interp[k][0]
			var cu: Vector3 = _interp[k][1]
			o.root.position = WorldLoader.to_godot([pr.x, pr.y, pr.z]).lerp(WorldLoader.to_godot([cu.x, cu.y, cu.z]), a)
			if _interp[k][2] != _interp[k][3]:   # the 12-degree turns too (AgeTickLerp.xform's basis)
				var qa: Quaternion = AgeTickLerp.xform(pr, _interp[k][2]).basis.get_rotation_quaternion()
				var qb: Quaternion = AgeTickLerp.xform(cu, _interp[k][3]).basis.get_rotation_quaternion()
				o.root.basis = Basis(qa.slerp(qb, a))


## No creature appears in sight (GE's decision for animals, applied to AGE's creatures; remake look only): a
## creature a script shows (FX bit 0, e.g. M4_00's districts) while its place is in view stays hidden, without
## AI and out of reach of shots, until its place is out of sight. The game state (object shown) is unchanged.
func _hold_spawns() -> void:
	for c in combat.creatures:
		var o := combat._obj(int(c.obj_index))
		if o == null:
			continue
		var vis := not o.hidden and not o.in_store
		var was: bool = _shown.get(o.index, vis)
		_shown[o.index] = vis
		if _baseline and vis and not was and not host.classic_look and in_sight(o):
			held[o.index] = true
		if held.has(o.index):
			if not vis or host.classic_look or not in_sight(o):
				held.erase(o.index)
				if o.root:
					o.root.visible = vis
			elif o.root:
				o.root.visible = false
	_baseline = true


## The object's place is in the camera's view and not hidden behind a wall (the GE animals' test).
func in_sight(o: WorldObj) -> bool:
	var cam: Camera3D = host.get_viewport().get_camera_3d() if host.is_inside_tree() else null
	if cam == null:
		return false
	var g := WorldLoader.to_godot([o.pos.x, 0.0, o.pos.z])
	var c := g + Vector3(0, 0.8, 0)
	if cam.global_position.distance_to(c) > 220.0:
		return false
	for pl in cam.get_frustum():
		if (pl as Plane).distance_to(c) > 1.6:
			return false
	var space: PhysicsDirectSpaceState3D = host.get_world_3d().direct_space_state
	for t in [c, g + Vector3(0, 0.15, 0), g + Vector3(0, 1.6, 0)]:
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, t, WorldLoader.WALL_LAYER)
		q.hit_back_faces = true
		if space.intersect_ray(q).is_empty():
			return true
	return false


func _drawn(o: WorldObj) -> bool:
	return not held.has(o.index) and combat.default_drawn(o)


## The mover test (0600:10C5): zones 1 / 2, the event zones' contacts, the road grid (AgeCollision) and the solid
## objects (a ray on the wall layer, 8 units = one grid cell beyond the step).
func _blocked(from: Vector3, to: Vector3, o: WorldObj) -> bool:
	match combat._zone_test(to, o):
		1: return true
		2: return false
	if host.collision and not host.collision.walkable(to.x, to.z):
		return true
	if not host.is_inside_tree():
		return false
	var d := Vector3(to.x - from.x, 0, to.z - from.z)
	if d.length() < 0.001:
		return false
	var a := WorldLoader.to_godot([from.x, -8.0, from.z])
	var b := WorldLoader.to_godot([to.x + d.normalized().x * 8.0, -8.0, to.z + d.normalized().z * 8.0])
	var q := PhysicsRayQueryParameters3D.create(a, b, WorldLoader.WALL_LAYER)
	q.hit_back_faces = true
	return not host.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ------------------------------------------------------------------ turret shots

func _on_turret_fired(src: WorldObj, pr: Dictionary) -> void:
	if not host.is_inside_tree():
		return
	var root := Node3D.new()
	root.name = "TurretShot"
	root.top_level = true
	var m := Model3D.instantiate(TURRET_SHOT_MODEL)
	if m:
		m.name = "Classic"
		if m is MeshInstance3D and host.get("palette"):
			m.material_override = host.palette.material(false)
		root.add_child(m)
	var bolt := Node3D.new()
	bolt.name = "Bolt"
	root.add_child(bolt)
	host.add_child(root)
	var d := Vector3(int(pr.dx), 0, int(pr.dz))
	var e := {"node": root, "prev": pr.pos, "cur": pr.pos, "dir": d, "tracked": false}
	_turret_shots[int(pr.uid)] = e
	_place_turret_shot(e, 0.0)
	if not host.classic_look:
		ShotFX.of(host).muzzle(_obj_point(src), "turret")


func _on_turret_shot_ended(pr: Dictionary, at: Vector3) -> void:
	var e: Dictionary = _turret_shots.get(int(pr.uid), {})
	_turret_shots.erase(int(pr.uid))
	if e.is_empty():
		return
	var node: Node3D = e.node
	if is_instance_valid(node):
		if not host.classic_look and host.is_inside_tree():
			ShotFX.of(host).impact("turret", WorldLoader.to_godot([at.x, at.y, at.z]), Vector3.ZERO, "wall", 0.6)
		node.queue_free()


func _place_turret_shots() -> void:
	var a := 1.0 if host.classic_look else clampf(_acc / TICK, 0.0, 1.0)
	for e in _turret_shots.values():
		_place_turret_shot(e, a)


## The shot's node between its last two tick positions; the classic look shows PROJECT.3D at the tick position,
## the remake looks track the bolt with ShotFX.
func _place_turret_shot(e: Dictionary, a: float) -> void:
	var node: Node3D = e.node
	if not is_instance_valid(node):
		return
	var pr: Vector3 = e.prev
	var cu: Vector3 = e.cur
	var g := WorldLoader.to_godot([pr.x, pr.y, pr.z]).lerp(WorldLoader.to_godot([cu.x, cu.y, cu.z]), a)
	var d: Vector3 = e.dir
	var gd := WorldLoader.to_godot([d.x, 0.0, d.z]) - WorldLoader.to_godot([0.0, 0.0, 0.0])
	node.global_position = g
	if gd.length() > 0.0001:
		node.global_basis = Basis.looking_at(gd.normalized(), Vector3.UP)
	var classic: bool = host.classic_look
	var m := node.get_node_or_null("Classic") as Node3D
	if m:
		m.visible = classic
		# the original never turns its pool object (116C:1B01 sets it up unrotated, 2011:0978 / 0600:0FFB only
		# move it): PROJECT.3D's one line (-3..3 on x, colour 1) stays along the world's x axis whatever the
		# turret's heading (checked against the asm 2026-10-08; it used to be turned across the flight)
		m.global_basis = Basis.IDENTITY.scaled(m.global_basis.get_scale())
	(node.get_node("Bolt") as Node3D).visible = not classic   # ShotFX drops a hidden node
	if classic:
		e.tracked = false
	elif not bool(e.tracked):
		ShotFX.of(host).track(node.get_node("Bolt"), "turret")
		e.tracked = true


# ------------------------------------------------------------------ aiming

func aim_point() -> Vector2:
	if aim_override is Vector2:
		return aim_override
	if host.has_method("aim_point"):
		return host.aim_point()
	return host.get_viewport().get_visible_rect().size * 0.5


## The pointer while a pointer-mode click is handled (click_view); null = the view's aim point.
var aim_override = null


## A left click in the 3D view in pointer mode (the original's 07B9:1D37 with [0x809] set, called from
## 1DEE:17D8..180B once per press while the pointer is on view rows 31..120): the object under the POINTER
## (not the view's centre) is picked and, as the selector stands ([0x813]): a weapon armed (2) fires at the
## pointer (the beams run from the guns to the pointer), a tool switched on (1) is used on it, nothing active
## picks it up / talks / touches it. Returns {"picked": an object was under the pointer (the shell plays CLIK1,
## 07B9:1D8B), "result": "fire" / "use" / interact()'s result / ""}.
func click_view(p: Vector2) -> Dictionary:
	var out := {"picked": false, "result": ""}
	if combat.dead or missile.active or not host.player.controls_enabled:
		return out
	aim_override = p
	var a := aim()
	out.picked = a.obj != null
	match selector.armed:
		2:
			if fire():
				out.result = "fire"
		1:
			if a.obj and combat.use_on(a.obj.index):
				out.result = "use"
		_:
			if a.obj:
				out.result = combat.interact(a.obj.index)
	aim_override = null
	return out


func view_rect() -> Rect2:
	if host.has_method("view_rect"):
		return host.view_rect()
	return host.get_viewport().get_visible_rect()


## The world direction through viewport point `s` of camera `cam`, through the camera's full projection matrix.
## Not Camera3D.project_ray_normal: Godot builds that ray from the near plane's top-right corner as if the frustum
## were symmetric, so with the classic / remade cockpits' off-axis frustum (frustum_offset, the view above the
## dashboard) it pointed far above the aim point (bug found 2026-10-08: "the laser shoots far above the pointer").
static func view_ray_dir(cam: Camera3D, s: Vector2) -> Vector3:
	var vs := cam.get_viewport().get_visible_rect().size
	if vs.x <= 0.0 or vs.y <= 0.0:
		return -cam.global_basis.z
	var ndc := Vector4(s.x / vs.x * 2.0 - 1.0, 1.0 - s.y / vs.y * 2.0, 0.5, 1.0)
	var v: Vector4 = cam.get_camera_projection().inverse() * ndc
	if absf(v.w) < 1e-9:
		return -cam.global_basis.z
	var local := Vector3(v.x, v.y, v.z) / v.w
	if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		local = Vector3(0, 0, -1)
	return (cam.global_basis * local).normalized()


## The object under the aim (07B9:1D37's picked object, [0x13B0]): {obj, point, normal, surface}. Meshes are
## picked by a ray on the pick / wall layers; sprites (Beings, creatures) and item models by their sphere.
func aim() -> Dictionary:
	var cam: Camera3D = host.player.camera
	var out := {"obj": null, "point": Vector3.ZERO, "normal": Vector3.ZERO, "surface": "air"}
	if cam == null or not cam.is_inside_tree():
		return out
	var s := aim_point()
	var from := cam.global_position
	var dir := view_ray_dir(cam, s)
	var far := PICK_MAX * Model3D.unit_scale
	out.point = from + dir * 100.0 * Model3D.unit_scale
	var best := far
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * far, WorldLoader.PICK_LAYER | WorldLoader.WALL_LAYER | 1)
	q.exclude = [host.player.get_rid()]
	var r: Dictionary = host.get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty():
		best = from.distance_to(r.position)
		out.point = r.position
		out.normal = r.normal
		out.surface = "ground" if r.normal.y > 0.7 else "wall"
		var col = r.collider
		if col is Node and (col as Node).has_meta("obj_index"):
			var o := combat._obj(int(col.get_meta("obj_index")))
			if o and (o.index != combat.player_index or missile.active):
				out.obj = o
	for o in host.loader.objects:
		# in missile mode the player's own FORMEC is drawn (and can be hit, 1A7E:2A41), and the oxygen spheres in
		# orbit (id 650) are the targets
		var flying: bool = missile.active and (o.index == combat.player_index or o.id == AgeMissile.ORBIT_ID)
		if (o.hidden and not (flying and o.index == combat.player_index)) or o.in_store or held.has(o.index):
			continue
		if o.index == combat.player_index and not flying:
			continue
		if not ((o.id >= 2 and o.id <= 60) or o.id >= 800 or flying):
			continue
		var rad := maxf(float(o.model.radius() if o.model else 0), 8.0) * Model3D.unit_scale
		var c := WorldLoader.to_godot([o.pos.x, o.pos.y, o.pos.z]) + Vector3(0, rad * 0.8, 0)
		var t := (c - from).dot(dir)
		if t <= 0.0 or t >= best:
			continue
		if (from + dir * t).distance_to(c) <= rad:
			best = t
			out.obj = o
			out.point = from + dir * t
			out.surface = "creature"
	return out


func _update_target() -> void:
	var a := aim()
	if a.obj != target:
		target = a.obj
		target_changed.emit(target)


## The info line of the aimed object (0FA4:0CC0): a Being's / creature's name and life, an item's name.
func target_label() -> String:
	if target == null:
		return ""
	var n := combat.npc_of(target.index)
	if not n.is_empty():
		return "%s (%d)" % [combat.npc_name(n), int(n.hp)]
	var c := combat.creature_of(target.index)
	if not c.is_empty():
		var sp: Dictionary = combat.species.get(int(c.id), {})
		var names: Dictionary = sp.get("names", {})
		return "%s %d/%d" % [String(names.get(AgeState._letter(), names.get("A", ""))), int(c.hp), int(c.max_hp)]
	var i := combat.item_of_object(target.index)
	return state.item_name(i) if i >= 0 else ""


# ------------------------------------------------------------------ buttons

## Tests: headless runs cannot capture the mouse, so the steering-mode `fire` click is taken as if it were.
var steering_in_tests := false


func _unhandled_input(e: InputEvent) -> void:
	if combat.dead or not host.player.controls_enabled or get_tree().paused:
		return
	if e.is_action_pressed("missile_camera") and not e.is_echo():
		toggle_missile()
		get_viewport().set_input_as_handled()
		return
	if missile.active:
		# 07B9:13EE: while the missile flies only the fire button works; the mouse steers it (its x off the
		# middle of the view), the right button ends it (AgeShell, the cockpit's pointer button)
		if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			missile.move_pointer(e.screen_relative.x, view_rect().size.x)
		elif e.is_action_pressed("fire") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			fire()
			get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_F7:
				stats.screen_up()
			KEY_F8:
				stats.screen_down()
	if e.is_action_pressed("fire") and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or steering_in_tests):
		fire()
	elif e.is_action_pressed("use_item"):
		use()
	elif e.is_action_pressed("interact"):
		interact()
	elif e.is_action_pressed("drop_item"):
		throw()
	elif e.is_action_pressed("cycle_tool"):
		_switched(selector.cycle(1))
	elif e.is_action_pressed("cycle_weapon"):
		_switched(selector.cycle(1, true))
	elif e.is_action_pressed("cycle_armour"):
		stats.screen_up()
	elif e.is_action_pressed("toggle_armour"):
		stats.screen_down()
	elif e.is_action_pressed("tone_1"):
		_switched(selector.swap_preselect(1))
	elif e.is_action_pressed("tone_2"):
		_switched(selector.swap_preselect(2))
	else:
		return
	get_viewport().set_input_as_handled()


func _switched(res: Array) -> void:
	if res.size() == 2 and int(res[0]) >= 0:
		combat.item_switch_event(int(res[1]), int(res[0]))


## The `fire` action (left click in steering mode / the modern look, RT, the missile's fire button): the original's
## 07B9:0733..081D (steering mode, [0x809] = 0, the left button down): only with a weapon armed ([0x813] = 2), at
## the view centre (the cursor is put at (160, 66) for the shot). Not armed: nothing (no beams, sound or dose);
## the original's click then only names the object at the centre (07B9:1F0F..1F28), which the remake's info line
## shows all the time.
func fire() -> bool:
	if selector.armed != 2:
		return false
	var a := aim()
	_last_aim = a
	return combat.fire(a.obj.index if a.obj else -1)


func use() -> void:
	var a := aim()
	if a.obj and combat.in_reach(a.obj) and selector.selector >= 0 and not selector.is_weapon(selector.selector):
		combat.use_on(a.obj.index)
	else:
		var ev := selector.toggle()
		if ev >= 0:
			combat.item_switch_event(selector.selector, ev)


func interact() -> String:
	var a := aim()
	return combat.interact(a.obj.index) if a.obj else ""


func throw() -> void:
	if selector.selector >= 0:
		combat.throw_item(selector.selector, AgeCombat.heading_of(combat.player_obj().m) if combat.player_obj() else 0)


## The HUD contract (AgeHudState keys): the stats, the slots, arming, death, missile mode, the radar switch.
func hud_state() -> Dictionary:
	return {"heat": stats.heat(), "oxygen": stats.oxygen(), "survival": stats.survival(), "combat": stats.dose(),
		"screen": stats.screen(), "selector": selector.selector, "pre1": selector.pre1, "pre2": selector.pre2,
		"active": selector.armed, "radar_on": stats.radar_on, "dead": combat.dead, "missile": combat.missile_mode}


## The dashboard buttons (the shell calls them through the host): F6 communication, F7 / F8 screen, F1 selector
## on / off, F9 empty, F10 throw, the preselected objects.
func communicate() -> void:
	interact()


func adjust_screen(d: int) -> void:
	stats.set_screen(stats.screen() + d)


func toggle_selector() -> void:
	var ev := selector.toggle()
	if ev >= 0:
		combat.item_switch_event(selector.selector, ev)


func empty_selector() -> void:
	_switched(selector.clear_selector())


func throw_selector() -> void:
	throw()


func swap_preselected(k: int) -> void:
	_switched(selector.swap_preselect(k))


# ------------------------------------------------------------------ missile camera

## The `missile_camera` key / the dashboard's missile button: launch (07B9:02F8); the key again (remake) or the
## right button (the original's way, AgeShell) ends the flight.
func toggle_missile() -> void:
	if missile.active:
		end_missile()
	else:
		start_missile()


func start_missile() -> bool:
	var me := combat.player_obj()
	if missile.active or combat.dead or me == null or host.player == null:
		return false
	var i := selector.selector
	var kind := int(state.item(i).get("kind", -1)) if i >= 0 else -1
	if missile.start(me.pos, me.m, kind, selector.armed):
		toggle_selector()   # 07B9:035B: an item switched on that is not a laser is switched off first
	combat.missile_mode = true
	combat.view_pos = missile.pos
	host.player.locked = true
	var cam: Camera3D = host.player.camera
	if cam:
		_cam_local = cam.transform
		cam.top_level = true
	SpriteBillboard.hidden_all = true
	_spawn_missile_node()
	combat._action(AgeMissile.WORLD_KEY, AgeMissile.ACT_LAUNCH)
	_drive_missile_camera()
	hud_changed.emit()
	return true


func end_missile() -> void:
	if not missile.active:
		return
	_free_missile_node(true)
	missile.stop()
	combat.missile_mode = false
	combat.view_pos = null
	SpriteBillboard.hidden_all = false
	if host.player:
		host.player.locked = false
		var cam: Camera3D = host.player.camera
		if cam:
			cam.top_level = false
			cam.transform = _cam_local
	_show_feed()
	combat._action(AgeMissile.WORLD_KEY, AgeMissile.ACT_END)
	hud_changed.emit()


func missile_active() -> bool:
	return missile.active


## The arrows (and the pad's right stick) during the flight: +1 right, -1 left.
func _arrow() -> int:
	var x := Input.get_axis("look_left", "look_right")
	return 1 if x > 0.5 else (-1 if x < -0.5 else 0)


## The view follows the camera object: between its last two tick poses in the remake looks (as the Beings),
## at the tick pose in the classic look (one picture per tick, as the original). The remake looks also draw
## the missile there (`missile_node`) and put the view CHASE behind it.
func _drive_missile_camera() -> void:
	if not missile.active or host.player == null or host.player.camera == null:
		return
	var a := 1.0 if host.classic_look else clampf(_acc / TICK, 0.0, 1.0)
	var t := missile.godot_transform(a)
	_place_missile_node(t)
	_show_feed()
	if host.classic_look:
		host.player.camera.global_transform = t
	else:
		host.player.camera.global_transform = t * Transform3D(Basis.IDENTITY, CHASE * Model3D.unit_scale)


## The camera feed is shown while the missile flies in a remake look (F2 classic: the original's own look).
func _show_feed() -> void:
	if feed:
		feed.visible = missile.active and not host.classic_look


## The MISSIL remake art (GameDefinition.art_scene), or null when the game has none.
static func _missile_art() -> Node3D:
	var def := Game.get_def("age")
	var path: String = def.art_scene("MISSIL.3D") if def else ""
	if path == "" or not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	return ps.instantiate() as Node3D if ps else null


func _spawn_missile_node() -> void:
	_free_missile_node(false)
	var n := _missile_art()
	if n == null:   # no art: a plain marker so the flight still has its exhaust trail
		n = Node3D.new()
	var root := Node3D.new()   # the art is a child, so its own (blockout) root keeps its pose
	root.name = "Missile"
	root.top_level = true
	# MISSIL.3D (and so its art) has its nose on the original's -z (Godot +z); the flight goes along the camera
	# object's +z (Godot -z), so the art is turned round to fly nose first
	n.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	root.add_child(n)
	host.add_child(root)
	# the exhaust marker ShotFX tracks, at the art's tail (forward = -z)
	var box := n.transform * PlayerShot._bounds(n)
	var ex := Node3D.new()
	ex.name = "Exhaust"
	ex.position = Vector3(box.get_center().x, box.get_center().y, box.end.z)
	ex.scale = Vector3.ONE * EXHAUST_SCALE
	root.add_child(ex)
	missile_node = root
	_missile_tracked = false
	_place_missile_node(missile.godot_transform(1.0))


## Every frame while it flies: the pose; shown (and its exhaust tracked) only in the remake looks.
func _place_missile_node(t: Transform3D) -> void:
	if missile_node == null or not is_instance_valid(missile_node):
		return
	missile_node.global_transform = t
	var show: bool = not host.classic_look
	missile_node.visible = show
	if not show:
		_missile_tracked = false   # ShotFX drops a hidden node; tracked again when the remake look comes back
	elif not _missile_tracked:
		ShotFX.of(host).track(missile_node.get_node("Exhaust"), "missile")
		_missile_tracked = true


## The flight ends: the remake look leaves a last puff and flash where the missile was (the motor cuts out;
## the original has no missile to remove), then the node goes.
func _free_missile_node(fizzle: bool) -> void:
	if missile_node == null:
		return
	if is_instance_valid(missile_node):
		if fizzle and missile_node.visible:
			var fx := ShotFX.of(host)
			fx.muzzle((missile_node.get_node("Exhaust") as Node3D).global_position, "missile")
		missile_node.queue_free()
		if missile_node.get_parent():
			missile_node.get_parent().remove_child(missile_node)
	missile_node = null
	_missile_tracked = false


## The radar while the missile flies (AgeMissile.radar_dots), for the shell (AgeMain.hud_state).
func missile_radar() -> Array:
	return missile.radar_dots(host.loader.objects, combat.player_index, AgeShell.RADAR_RANGE)


# ------------------------------------------------------------------ sprite animation

## One pass of the render hook (AgeCombat.anim_pass, at most every 100 ms): the sprite objects drawn, far to
## near (the painter's order), get the frame of their model's nearest slot; the classic look's billboards show it.
func anim_step() -> Dictionary:
	if host.loader == null:
		return {}
	var cam: Camera3D = host.player.camera if host.player else null
	var eye: Vector3 = cam.global_position if cam and cam.is_inside_tree() else Vector3.ZERO
	var list := []
	for o: WorldObj in host.loader.objects:
		if o.model == null or not o.model.is_sprite() or o.hidden or o.in_store or not _drawn(o):
			continue
		list.append([-(o.root.global_position.distance_squared_to(eye) if o.root and o.root.is_inside_tree() else 0.0), o])
	list.sort_custom(func(a, b): return a[0] < b[0])
	var objs := []
	for e in list:
		objs.append(e[1])
	var frames := combat.anim_pass(objs)
	for o: WorldObj in objs:
		var b := _billboard(o)
		if b:
			b.frame0 = int(frames.get(o.index, -1))
	return frames


static func _billboard(o: WorldObj) -> SpriteBillboard:
	if o.root == null:
		return null
	for c in o.root.get_children():
		if c is SpriteBillboard:
			return c
	return null


# ------------------------------------------------------------------ looks

var _last_aim := {}


func _message(t: String) -> void:
	if t == "":
		return
	if runtime:
		runtime.show_message(t)
	else:
		var clean := ""
		for ch in t:
			if not ch in "╦╠╚Ã═╬~":
				clean += ch
		host.show_message(clean.strip_edges())


## The player's shot (1A7E:2305): beams from both guns at the bottom corners of the 3D view to the aim (the
## original draws two lines in palette colour 1 for one frame; the remake look: ShotFX beams with the damage
## type's impact), a grenade flies to the target and bursts (remake: ExplosionFX).
func _on_fired(_item: int, kind: int, t: WorldObj) -> void:
	var a: Dictionary = _last_aim if not _last_aim.is_empty() else aim()
	_last_aim = {}
	var cam: Camera3D = host.player.camera
	var point: Vector3 = a.point
	var reached := combat.last_shot_in_range
	var hit: bool = (t != null or a.surface != "air") and reached
	if host.classic_look:
		if kind != 7:
			_classic_beams()
		if t != null and reached:
			_classic_hit()
		return
	if cam == null or not host.is_inside_tree():
		return
	var look: Array = look_of(kind)
	var fx := ShotFX.of(host)
	match look[0]:
		"shot":
			_fly(String(look[1]), _gun_point(cam), point, a.normal, a.surface if hit else "air", false)
		"lob":
			_lob(_gun_point(cam), point if reached else _gun_point(cam).lerp(point, 0.5))
		_:
			fx.beam(int(look[0]), cam, view_rect(), aim_point(), point, hit, a.normal, a.surface)
			if int(look[0]) == 9 and hit:
				fx.impact("electric", point, a.normal, a.surface)  # the stunner's arcs over the white beam's hit


## The remake look of a damage type (LOOKS; unknown types use the light laser's).
static func look_of(kind: int) -> Array:
	return LOOKS.get(kind, LOOKS[12])


## Where a flying shot leaves: between the two guns at the bottom of the view, half a metre in front.
func _gun_point(cam: Camera3D) -> Vector3:
	var v := view_rect()
	return ShotFX.screen_point(cam, v.position + v.size * Vector2(0.5, GUN_LEFT.y), 0.6)


## A flying shot of family `fam` from `from` to `to` in SHOT_TICKS ticks (ShotFX tracks its node: trail, head
## glow, light; drawn every frame, so its position is interpolated), then its impact.
func _fly(fam: String, from: Vector3, to: Vector3, n: Vector3, surface: String, npc: bool, s := 1.0) -> void:
	var fx := ShotFX.of(host)
	var node := Node3D.new()
	node.name = "Shot"
	node.top_level = true
	host.add_child(node)
	node.global_position = from
	if from.distance_to(to) > 0.001:
		node.look_at_from_position(from, to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	node.scale = Vector3.ONE * s
	fx.track(node, fam)  # a real flying shot (trail, head glow, light), not GE's near-camera overlay
	if fam == "grenade" and blast:
		blast.expect_lob(to, TICK * SHOT_TICKS)  # the hit's label-16 blast waits for this burst (remake visual)
	var tw := node.create_tween()
	tw.tween_property(node, "global_position", to, TICK * SHOT_TICKS)
	tw.tween_callback(func() -> void:
		if is_instance_valid(fx):
			if fam == "grenade":
				_blast_at(to, 1.5 * s, true)
			else:
				fx.impact(fam, to, n, surface, s * (0.5 if npc else 1.0))
		node.queue_free())


## The grenade: lobbed on an arc (0.35 s, smoke trail), then the explosion where it lands.
func _lob(from: Vector3, to: Vector3) -> void:
	var fx := ShotFX.of(host)
	var node := Node3D.new()
	node.name = "Grenade"
	node.top_level = true
	host.add_child(node)
	node.global_position = from
	fx.track(node, "grenade")
	var mid := from.lerp(to, 0.5) + Vector3(0, maxf(0.6, from.distance_to(to) * 0.15), 0)
	if blast:
		blast.expect_lob(to, 0.35)  # label 16's blast (at the hit) waits for the landing (remake visual only)
	var tw := node.create_tween()
	tw.tween_method(func(u: float) -> void:
		node.global_position = from.lerp(mid, u).lerp(mid.lerp(to, u), u), 0.0, 1.0, 0.35)
	tw.tween_callback(func() -> void:
		_blast_at(to, 1.5, true)
		node.queue_free())


func _classic_beams() -> void:
	var v := view_rect()
	var c: Color = host.palette.color(1) if host.get("palette") else Color.WHITE
	for gun in [GUN_LEFT, GUN_RIGHT]:
		var l := Line2D.new()
		l.points = PackedVector2Array([v.position + v.size * (gun as Vector2), aim_point()])
		l.width = maxf(v.size.x / 320.0, 1.0)
		l.default_color = c
		_lines.add_child(l)
		get_tree().create_timer(TICK).timeout.connect(l.queue_free)


## Classic look: the original's hit picture at the target (1A7E:28C4..2A3C: 2OM rect 0x39 with its top-left 16
## pixels up-left of the aim, only when it lies inside the 3D view rows, for 4 retraces: one tick here), in the
## level's live palette.
func _classic_hit() -> void:
	var v := view_rect()
	var px := v.size.x / 320.0
	var ap := aim_point()
	var row := (ap.y - v.position.y) / maxf(v.size.y, 1.0) * 89.0 + 31.0
	if row - 16.0 + 3.0 <= 31.0 or row - 16.0 + 35.0 >= 120.0:
		return  # 1A7E:28A8..28C1: drawn only when it fits the view rows
	var tex := hit_texture(host.get("palette"))
	if tex == null:
		return
	var r := TextureRect.new()
	r.name = "ClassicHit"
	r.texture = tex
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.size = Vector2(tex.get_width(), tex.get_height()) * px
	r.position = ap - Vector2(16, 16) * px
	_layer.add_child(r)
	get_tree().create_timer(TICK).timeout.connect(r.queue_free)


## The 2OM rect 0x39 picture (colour 0 transparent) in `palette` (the level's live AgePalette; null: 2OMODO's).
static func hit_texture(palette) -> Texture2D:
	var idx := AgeShellData.sheet("2OM")
	var rects := AgeShellData.rects("2OM")
	if idx.size() < 320 * 200 or rects.size() <= HIT_RECT:
		return null
	var rr: Array = rects[HIT_RECT]
	var w := int(rr[1]) - int(rr[0]) + 1
	var h := int(rr[3]) - int(rr[2]) + 1
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var p6 := AgeShellData.palette6("2OMODO")
	for y in h:
		for x in w:
			var ci := idx[(int(rr[2]) + y) * 320 + int(rr[0]) + x]
			if ci == 0:
				continue
			var col: Color = palette.color(ci) if palette != null and palette.has_method("color") else AgeShellData.colour6(p6, ci)
			img.set_pixel(x, y, Color(col, 1.0))
	return ImageTexture.create_from_image(img)


func _obj_point(o: WorldObj) -> Vector3:
	return WorldLoader.to_godot([o.pos.x, o.pos.y, o.pos.z]) + Vector3(0, 0.6, 0)


## The 10-tick wind-up before a Being's / creature's shot. The original shows nothing then (DOSBox 2026-10-04: no
## change on screen before the robot guard's hits; the 0000:18CD call at the wind-up's start is Borland's
## _fmemset in an anti-debugger trap: if the INT 1 and INT 3 vectors disagree it zeroes 0000:0000..FFFE and
## exits, 2011:08D3..091D). Remake look only: a charging glow.
func _on_windup(o: WorldObj) -> void:
	windup.emit(o)
	if not host.classic_look and host.is_inside_tree():
		ShotFX.of(host).flash(_obj_point(o), Color(1, 0.3, 0.1), 2.0, 3.0, TICK * 10)


## A Being's / creature's hit-scan shot (2011:095B / 055F:0A02): no projectile in the original; the remake look
## draws its muzzle and a fast tracer to the player (two ticks, interpolated by ShotFX's tracking).
func _on_shot(o: WorldObj, kind: int) -> void:
	if host.classic_look or not host.is_inside_tree() or host.player.camera == null:
		return
	var look := look_of(kind)
	var fam := String(look[2])
	var sc := float(look[3])
	var from := _obj_point(o)
	ShotFX.of(host).muzzle(from, fam)
	var cam: Camera3D = host.player.camera
	# the shot ends just in front of the view (it hits the FORMEC); a grenade bursts a few metres short of it
	var ahead := 3.0 if fam == "grenade" else 0.6
	var to: Vector3 = cam.global_position - cam.global_basis.z * ahead - cam.global_basis.y * 0.15
	_fly(fam, from, to, Vector3.ZERO, "creature", true, sc * (1.0 if fam != "grenade" else 0.6))


## A hit on the player. The original (2011:1074) shows "ATTACKED! n" and, when the damage is not 0, brightens
## the palette for three retraces (AgePalette.set_flash; DOSBox 2026-10-04: a gold-white dashboard flash, not
## red). Classic look: that palette flash; the remake looks: a short warm-white veil in its place.
func _on_player_hit(dmg: int, kind: int, source: WorldObj) -> void:
	var at: Vector3 = _obj_point(source) if source else Vector3.ZERO
	player_hurt.emit(dmg, kind, at)
	if dmg > 0 and flash_on_hit:
		if host.classic_look and host.get("palette"):
			_pal_flash_t = 0.0
			_pal_flash_step = -1
		else:
			_flash.color = FLASH_COLOR
	hud_changed.emit()


func _on_killed(o: WorldObj, kind: int) -> void:
	if kind == 7 or kind == 8:
		_blast(o.pos, 2.0)


func _blast(p: Vector3, size: float) -> void:
	_blast_at(WorldLoader.to_godot([p.x, p.y, p.z]), size)


func _blast_at(at: Vector3, size: float, landing := false) -> void:
	if not host.is_inside_tree():
		return
	if blast:
		blast.play(at, size, null, landing)  # merges with a blast of the same event (label 16's EXPLOS01, the kill, the grenade)
	else:
		ExplosionFX.blast(host, at, size)


# ------------------------------------------------------------------ save

## The run-wide gameplay state of `p_state` for a save payload (stats + selector).
static func save_dict(p_state: Object) -> Dictionary:
	return {"stats": AgeStats.install(p_state).to_dict(), "selector": AgeSelector.of(p_state).to_dict()}


static func load_dict(p_state: Object, d: Dictionary) -> void:
	AgeStats.install(p_state).from_dict(d.get("stats", {}))
	AgeSelector.of(p_state).from_dict(d.get("selector", {}))
