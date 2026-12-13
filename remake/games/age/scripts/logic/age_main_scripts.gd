class_name AgeMainScripts
extends Node
## Wires a level's scripts (AgeLevelRuntime) into the 3D host AgeMain: the runtime runs on the host's
## WorldLoader, ticking in 70 ms steps; AgeMain's `actors` / `vm` become the runtime's AgeActorSystem /
## AgeEventVM. What it connects:
##   * the message line / monologues -> an AgeMonologueStrip on the host's HUD layer;
##   * SOUND -> AgeScriptSound (one sample channel);
##   * PALETTE -> AgePalette.set_entry (colours 0..15, the base-colour deltas, 20 restore, 21 / 22 flashes);
##   * MOVE / sequences on object 1 -> the player (the original's camera IS the id-1 object); while the player
##     rides a carrier (ACTOR_ATTACH 1, op 0x17 1) the player follows the object instead of the reverse: its
##     position and its heading (the carrier's spin turns the rider's matrix, 2ED1:1A81: the centrifuge's view spins
##     with the drum); the player may still turn while carried (07B9:0B88 turns before the riding test at 0BA4,
##     which skips only the movement), folded into the object each tick; the heading is kept at the release;
##   * cut-scene sequences (b = -2) -> a camera of their own, back to the player's at the end;
##   * the player's zone test (the runtime's player_zone_tick each tick; gated here by the missile and --noclip);
##   * EXTERN 10 / death -> the player's controls; EXTERN 4 / 5 and death -> AgeTravel.leave (AgeMain.enter_level,
##     after caching the level for EXTERN 4); a cached level is restored on entry (AgeTravel.take_snapshot).
## AgeMain keeps ticking the clock (drive_clock = false here).

var host                   # AgeMain
var runtime: AgeLevelRuntime
var strip: AgeMonologueStrip
var sound: AgeScriptSound
var cut_camera: Camera3D
## Drawing between ticks (AgeTickLerp), made at start().
var tick_lerp: AgeTickLerp
var _leaving := false
## Riding (heading): following the carried object's yaw; the player's own turning since the last tick (degrees,
## original heading: 0 = +z, 90 = +x); the object's heading at the start of the tick (the drawn turn's start);
## the heading last written to the player.
var _ride_on := false
var _ride_turn := 0.0
var _ride_prev := 0.0
var _ride_set := 0.0


## Creates the runtime for `level` on `host`'s world and starts it (restoring a cached snapshot).
static func attach(p_host, level: String) -> AgeMainScripts:
	var s := AgeMainScripts.new()
	s.name = "Scripts"
	s.host = p_host
	p_host.add_child(s)
	s._setup(level)
	return s


func _setup(level: String) -> void:
	runtime = AgeLevelRuntime.new()
	runtime.name = "Runtime"
	runtime.drive_clock = false
	add_child(runtime)
	runtime.setup(level, host.state, host.loader)
	# the player's zone test (runtime.player_zone_tick, 0600:0C33) runs every tick on the id-1 object, which the
	# host keeps on the player; not while the missile camera flies (07B9:04F3) nor with --noclip (the debug
	# "No Collision", 07B9:0D15)
	runtime.player_zone_gate = func() -> bool:
		return not (host.player and host.player.noclip) and not host.missile_active()
	# the bump test (runtime.bump_tick, 14D0:0802) measures from [0x2602], the view: the missile camera while it flies
	runtime.bump_origin = func() -> Vector3:
		if host.missile_active():
			return host.gameplay.missile.pos
		return runtime.player_obj().pos
	host.actors = runtime.actors
	host.vm = runtime.vm
	runtime.object_moved.connect(_on_moved)
	runtime.restored.connect(_on_restored)
	runtime.palette_changed.connect(_on_palette)
	runtime.camera_changed.connect(_on_camera)
	runtime.frozen_changed.connect(_on_frozen)
	runtime.level_requested.connect(_on_level_requested)
	runtime.tick_started.connect(_on_tick_started)
	runtime.riding_changed.connect(_on_riding_changed)
	cut_camera = Camera3D.new()
	cut_camera.name = "CutsceneCamera"
	cut_camera.far = 4000.0
	host.add_child(cut_camera)
	sound = AgeScriptSound.attach(runtime, self)


## After the host built its player and HUD: the strip, then the entry action (fresh 99 or restored).
func start() -> void:
	var hud: Node = host.get_node_or_null("Hud")
	strip = AgeMonologueStrip.attach(runtime, hud if hud else host)
	runtime.process_ticks = true
	tick_lerp = AgeTickLerp.attach(self)   # remake looks: the scripts' motion drawn between ticks
	await runtime.start(AgeTravel.take_snapshot(host.state, runtime.level))


## True while the scripts move the player's object (riding, cut-scenes): the host then follows it.
func drives_player() -> bool:
	return runtime != null and (runtime.riding or cut_camera.current)


func _process(_delta: float) -> void:
	if runtime == null or host.player == null:
		return
	if runtime.riding:
		_player_to(host.player_obj())
		_ride_follow(host.player_obj())
	if cut_camera.current:
		var c := runtime.camera_obj()
		cut_camera.transform = Transform3D((WorldObj.C * c.m * WorldObj.C).orthonormalized(),
			Vector3(c.pos.x, -c.pos.y, -c.pos.z) * Model3D.unit_scale)


## MOVE on the player's object moves the player (07B9:0DD6).
func _on_moved(o: WorldObj) -> void:
	if o == host.player_obj():
		_player_to(o)


## A restored entry (SAVED.GAM / a loaded slot): the player stands where the id-1 object was cached, with its
## heading (116C:0B69 puts the header position back in [0x1AF2..], the objects section the camera object's
## transform), before A(WORLD, re-entry) + 89 run, so a script MOVE there (M1_00 labels 40 / 41) still wins.
## The bar, the Tekno factory and the palace audience leave M1_00 with EXTERN 4: coming back is not the start.
func _on_restored() -> void:
	var o: WorldObj = host.player_obj()
	if o == null or host.player == null:
		return
	_player_to(o)
	host.player.rotation.y = atan2(o.m.x.z, o.m.x.x)   # inverse of WorldLoader.yaw_basis(-rotation_degrees.y)


func _player_to(o: WorldObj) -> void:
	if o == null:
		return
	var g := WorldLoader.to_godot([o.pos.x, o.pos.y, o.pos.z])
	host.player.global_position = Vector3(g.x, g.y - host.player.eye, g.z)


## Original heading of an object matrix (AgeCombat.heading_of, unrounded).
static func heading_deg(m: Basis) -> float:
	return rad_to_deg(atan2(m.z.x, m.z.z))


## While riding: the player's heading follows the carried object's (drawn between its tick headings in the remake
## looks, AgeTickLerp's alpha; per tick in F2) plus the player's own turning not yet folded into the object.
func _ride_follow(o: WorldObj) -> void:
	if o == null or host.player == null:
		return
	var h_now: float = -host.player.rotation_degrees.y
	if not _ride_on:
		_ride_on = true
		_ride_turn = 0.0
		_ride_prev = heading_deg(o.m)
	else:
		_ride_turn += wrapf(h_now - _ride_set, -180.0, 180.0)
	var a := tick_lerp.alpha() if tick_lerp and tick_lerp.active() else 1.0
	var cur := heading_deg(o.m)
	_ride_set = _ride_prev + wrapf(cur - _ride_prev, -180.0, 180.0) * a + _ride_turn
	host.player.rotation_degrees.y = -_ride_set


## A tick starts: the player's own turning while riding goes into its object (the original turns the id-1 matrix
## itself, 324A:000C at 07B9:0B88, so the carrier's later rotations, relative or absolute, apply on top of it).
func _on_tick_started() -> void:
	if not (_ride_on and runtime.riding):
		return
	var o: WorldObj = host.player_obj()
	if o == null:
		return
	if _ride_turn != 0.0:
		o.m = (WorldLoader.yaw_basis(_ride_turn) * o.m).orthonormalized()
		_ride_turn = 0.0
	_ride_prev = heading_deg(o.m)


func _on_riding_changed(on: bool) -> void:
	if not on and _ride_on:
		# after the tick (and this frame's drawing): the host reads the player's heading back into the object
		# from the next frame on, so the release heading (CENTRIF: +90 / absolute 90) must be on the player first
		_ride_release.call_deferred()


func _ride_release() -> void:
	if runtime == null or runtime.riding or not _ride_on:
		return
	_ride_on = false
	var o: WorldObj = host.player_obj()
	if o and host.player:
		_player_to(o)
		_ride_set = heading_deg(o.m) + _ride_turn
		host.player.rotation_degrees.y = -_ride_set
	_ride_turn = 0.0


func _on_frozen(on: bool) -> void:
	if host.player:
		host.player.controls_enabled = not on


func _on_camera(cutscene: bool) -> void:
	if cutscene:
		cut_camera.make_current()
	elif host.player and host.player.camera:
		host.player.camera.make_current()


## PALETTE idx, r, g, b (6-bit values; 1631:1ED1).
func _on_palette(idx: int, r: int, g: int, b: int) -> void:
	var pal: AgePalette = host.palette
	if pal == null:
		return
	var c6 := func(rr: int, gg: int, bb: int) -> Color:
		return Color8(clampi(rr, 0, 63) * 255 / 63, clampi(gg, 0, 63) * 255 / 63, clampi(bb, 0, 63) * 255 / 63)
	match idx:
		20:
			for i in 16:
				pal.overrides.erase(i)
			for i in range(0xE0, 0x100):
				pal.overrides.erase(i)
			pal.set_weight(pal.weight)
		21, 22:
			var base := 0xE0 if idx == 21 else 0xF0
			for i in 16:
				pal.overrides.erase(base + i)
				if (r & 0xFF) != 0xFF:
					pal.overrides[base + i] = c6.call(r, g, b)
			pal.set_weight(pal.weight)
		_:
			if idx < 0:
				var i := -idx - 1
				var bc := pal.color(i)
				pal.set_entry(i, c6.call(roundi(bc.r * 63.0) + r, roundi(bc.g * 63.0) + g, roundi(bc.b * 63.0) + b))
			elif idx < 256:
				pal.set_entry(idx, c6.call(r, g, b))
	# the original writes the DAC at once (1631:1ED1; 20 / 21 / 22 through 1DEE:0BDD): the sky / ground ramps
	# follow now, not at the next night-weight change (F2's sky stayed blue through the servicing's orange
	# flash, 2026-10-08); the remake look's AgeEnvArt sky too
	if idx >= 20 and idx <= 22 and host.has_method("_update_sky"):
		host._update_sky()


func _on_level_requested(target: String, cache_current: bool) -> void:
	if _leaving:
		return
	_leaving = true
	AgeTravel.leave.call_deferred(runtime, target, cache_current)
