class_name AgeTickLerp
extends Node
## Drawing between ticks (README "AGE drawing between ticks"). The level scripts (AgeLevelRuntime: behaviour
## scripts, keyframe sequences, carried objects, MOVE) change the world objects once per 70 ms tick; in the
## remake looks this node draws every object the last tick moved between its two last tick poses, so lifts,
## doors, moving actors, transit cars and the cut-scene camera move every frame. Drawing only: WorldObj.pos / m
## (the game state) stay on the ticks, only the nodes' transforms (WorldObj.root) and the art's morph pose are
## set in between. The classic look (F2) draws the tick poses, as the original draws one picture per tick.
##   * one tick of lag: the drawn pose is lerp(previous tick, last tick, alpha), alpha = the runtime's time into
##     the next tick / 70 ms (positions linear, rotations slerped);
##   * no smear across jumps: an object that appears (hidden / stored -> drawn), moves more than JUMP_UNITS or
##     turns more than JUMP_DEG in one tick, or changes its morph pair, is drawn at once at its new pose; so is
##     everything after a tick that was stepped more than once in a frame (tests, a slow frame);
##   * anything moved outside the ticks (the host's player object, the gameplay's Beings / creatures, which
##     AgeGameplay draws between its own ticks) is left to them: an object whose state changed since the last
##     tick is dropped until the next one;
##   * morphs: an art replacement with a morph rig (set_morph) is posed at the interpolated morph t; the plain
##     original mesh keeps the tick frames (rebuilding the mesh every frame is not worth it);
##   * the player riding a carrier (the bridge lifts) follows its object's drawn pose; the cut-scene camera is
##     drawn between its tick poses too.
## Sprite frames (op 0x2B) are pictures, not poses: they stay on the ticks.

## A tick move larger than this (original units; the FORMEC drives 12 a tick, the fastest script motion
## measured is far below this) is a jump (MOVE, place, store): no interpolation.
const JUMP_UNITS := 160.0
## A rotation larger than this in one tick is a jump (op 0x06 set matrix, a sequence's first key).
const JUMP_DEG := 100.0
## A morph step larger than this (t, 0..1) is a jump (op 0x1D frame set).
const JUMP_MORPH := 0.3
const TICK_MS := 70.0

var host                        # AgeMain (or AgeRoomHost: the 2D levels' 3D band, see `world` / `classic_prop`)
## The world whose objects are drawn; null = the host's `loader` (AgeMain). AgeRoomHost sets its band's world.
var world: WorldLoader
## The host's property that is true in the classic look (F2): AgeMain "classic_look", AgeRoomHost "band_classic".
var classic_prop := "classic_look"
var scripts                     # AgeMainScripts
var runtime: AgeLevelRuntime
## On (the default): interpolate in the remake looks. Off: tick poses everywhere (tests, comparisons).
var enabled := true
## Tests: _process does nothing, the test calls frame(a) itself.
var manual := false
## Diagnostics: the largest tick move (original units) drawn between ticks so far.
var max_step := 0.0
## obj index -> [prev Transform3D, cur Transform3D, prev morph t, cur morph t]
var moving := {}
var _pos := PackedVector3Array()
var _m: Array = []
var _vis := PackedByteArray()
var _mt := PackedFloat32Array()
var _mpair: Array = []
var _seen_ticks := -1
var _active := false
## The cut-scene camera's last two tick transforms (Godot space), and whether it was current at the last tick.
var _cam_prev := Transform3D.IDENTITY
var _cam_cur := Transform3D.IDENTITY
var _cam_on := false
var _riding := false
## Cost diagnostics (microseconds): the last record (per tick) and the last apply (per frame).
var record_us := 0
var apply_us := 0


static func attach(p_scripts) -> AgeTickLerp:
	var n := AgeTickLerp.new()
	n.name = "TickLerp"
	n.scripts = p_scripts
	n.host = p_scripts.host
	n.runtime = p_scripts.runtime
	p_scripts.add_child(n)
	return n


func _ready() -> void:
	# after the runtime's tick (priority 0), the scripts' player / camera follow (0) and the gameplay's own
	# interpolation (50); the PONT01 lift art reads the drawn pose after this (age_g4_art.gd, 70)
	process_priority = 60


## True while the drawing is interpolated: remake look, enabled, the runtime ticking in real time (or `manual`).
func active() -> bool:
	return enabled and runtime != null and (runtime.process_ticks or manual) and not bool(host.get(classic_prop))


func _objects() -> Array:
	var l = world if world else (host.get("loader") if host else null)
	return l.objects if l else []


func _process(_delta: float) -> void:
	if not manual:
		frame(alpha())


## One frame: a new tick is recorded, then the moving objects are drawn at `a` (0..1) into the next tick.
## Tests set `manual` and call it after stepping the runtime themselves.
func frame(a: float) -> void:
	if runtime == null or not is_instance_valid(runtime) or runtime._busy:
		return
	var on := active()
	if on != _active:
		_active = on
		if not on:
			_settle_all()
	var t := runtime.ticks
	if t != _seen_ticks:
		if on:
			var t0 := Time.get_ticks_usec()
			record(t - _seen_ticks != 1)   # several ticks in one frame (or the first): drawn at once
			record_us = Time.get_ticks_usec() - t0
			if _riding and not runtime.riding and scripts and host.player:
				# the ride ended this tick: the player stands at its object's tick pose (the host reads the
				# player's position back into the object from the next frame on: no drawn pose may leak into it)
				scripts._player_to(host.player_obj())
		_seen_ticks = t if on else -2   # back in the remake look: the first tick is a snap (a new baseline)
		_riding = runtime.riding
	if on:
		var t1 := Time.get_ticks_usec()
		apply(a)
		apply_us = Time.get_ticks_usec() - t1


## Time into the next tick (0..1).
func alpha() -> float:
	return clampf(runtime._acc / TICK_MS, 0.0, 1.0)


## The drawn transform of a tick state (WorldObj.sync's).
static func xform(pos: Vector3, m: Basis) -> Transform3D:
	return Transform3D((WorldObj.C * m * WorldObj.C).orthonormalized(), Vector3(pos.x, -pos.y, -pos.z) * Model3D.unit_scale)


func _excluded(wo: WorldObj) -> bool:
	if wo.root == null:
		return true
	if wo.id == 1 and not (scripts and scripts.drives_player()):
		return true   # the host keeps the player's object on the player every frame
	var gp = host.get("gameplay")
	return gp != null and gp._interp.has(wo.index)


static func _morph_t(wo: WorldObj) -> float:
	if wo.morph_src == null or wo.morph_dst == null:
		return -1.0
	return 1.0 if wo.morph_frame_shown >= WorldObj.MORPH_MAX else wo.morph_frame_shown / float(WorldObj.MORPH_FRAMES)


## After a tick: every object whose tick state changed is drawn from its previous tick pose to the new one
## (or at once, for a jump / `snap`).
func record(snap: bool) -> void:
	var objs := _objects()
	var n := objs.size()
	if _pos.size() != n:
		_pos.resize(n)
		_m.resize(n)
		_vis.resize(n)
		_mt.resize(n)
		_mpair.resize(n)
		snap = true
		for i in n:
			var wo: WorldObj = objs[i]
			_store(i, wo)
		moving.clear()
	var any := not moving.is_empty()
	for i in n:
		var wo: WorldObj = objs[i]
		if wo.root == null:
			continue
		var mt := -1.0 if wo.morph_src == null else _morph_t(wo)
		var vis := not wo.hidden and not wo.in_store
		if wo.pos == _pos[i] and mt == _mt[i] and wo.m == _m[i]:
			if any and moving.has(i):
				_settle(i, wo)
			_vis[i] = int(vis)
			continue
		if _excluded(wo):
			moving.erase(i)
			_store(i, wo)
			continue
		# a hidden object is not drawn: placed at once. Except the player's own object while the scripts carry it
		# (riding a lift, a cut-scene): it is hidden in the cockpit view but the player (camera) follows its drawn
		# pose; placed at once it stepped the camera once per tick (user report 2026-10-11 "the lift is stuttering")
		var carried: bool = wo.id == 1 and scripts != null and scripts.drives_player() and not vis and _vis[i] == 0
		var jump: bool = snap or (vis and _vis[i] == 0) or (not vis and not carried) or wo.morph_src != _mpair[i] \
			or wo.pos.distance_to(_pos[i]) > JUMP_UNITS \
			or (mt >= 0.0 and _mt[i] >= 0.0 and absf(mt - _mt[i]) > JUMP_MORPH)
		var prev := xform(_pos[i], _m[i])
		var cur := xform(wo.pos, wo.m)
		if not jump and prev.basis.get_rotation_quaternion().angle_to(cur.basis.get_rotation_quaternion()) > deg_to_rad(JUMP_DEG):
			jump = true
		if jump:
			moving.erase(i)
			wo.root.transform = cur
		else:
			max_step = maxf(max_step, wo.pos.distance_to(_pos[i]))
			moving[i] = [prev, cur, _mt[i] if mt >= 0.0 and _mt[i] >= 0.0 else mt, mt]
		_store(i, wo)
	_record_camera(snap)


func _store(i: int, wo: WorldObj) -> void:
	_pos[i] = wo.pos
	_m[i] = wo.m
	_vis[i] = int(not wo.hidden and not wo.in_store)
	_mt[i] = _morph_t(wo)
	_mpair[i] = wo.morph_src


## Drawn at its last tick pose and dropped.
func _settle(i: int, wo: WorldObj) -> void:
	var e: Array = moving[i]
	if wo.root:
		wo.root.transform = e[1]
		_pose_morph(wo, float(e[3]))
	moving.erase(i)


func _settle_all() -> void:
	var objs := _objects()
	for i in moving.keys():
		if i < objs.size():
			_settle(i, objs[i])
	moving.clear()
	if scripts and scripts.cut_camera and scripts.cut_camera.current:
		scripts.cut_camera.transform = _cam_cur


func _record_camera(snap: bool) -> void:
	var cut: bool = scripts != null and scripts.cut_camera != null and scripts.cut_camera.current
	var c: WorldObj = runtime.camera_obj()
	var x := xform(c.pos, c.m) if c else Transform3D.IDENTITY
	_cam_prev = x if snap or not cut or not _cam_on or _cam_cur.origin.distance_to(x.origin) > JUMP_UNITS * Model3D.unit_scale else _cam_cur
	_cam_cur = x
	_cam_on = cut


## Every frame: the moving objects at alpha between their two tick poses.
func apply(a: float) -> void:
	var objs := _objects()
	var gp = host.get("gameplay")
	for i in moving.keys():
		var wo: WorldObj = objs[i] if i < objs.size() else null
		if wo == null or wo.root == null or wo.pos != _pos[i] or wo.m != _m[i] \
				or (gp != null and gp._interp.has(i)):
			moving.erase(i)   # moved outside the ticks: its own code draws it
			continue
		var e: Array = moving[i]
		var p: Transform3D = e[0]
		wo.root.transform = p.interpolate_with(e[1], a)
		if float(e[3]) >= 0.0:
			_pose_morph(wo, lerpf(float(e[2]), float(e[3]), a))
	# the player riding a carrier follows its object's drawn pose (AgeMainScripts._player_to, between ticks)
	if scripts and runtime.riding and host.player:
		var me: WorldObj = host.player_obj()
		if me and moving.has(me.index):
			var g: Vector3 = me.root.position
			host.player.global_position = Vector3(g.x, g.y - host.player.eye, g.z)
	if _cam_on and scripts.cut_camera.current:
		scripts.cut_camera.transform = _cam_prev.interpolate_with(_cam_cur, a)


func _pose_morph(wo: WorldObj, t: float) -> void:
	if t < 0.0 or wo.visual == null or not wo.visual.has_method("set_morph"):
		return
	wo.visual.set_morph(t, wo.morph_src.name if wo.morph_src else "", wo.morph_dst.name if wo.morph_dst else "")
