class_name ActorSystem
extends Node
## .3DW behaviour-script interpreter, a literal port of the actor tick 2A8E:030B..128B
## (reveng ge/docs/format_3dw.md "Behaviour scripts"). Logic runs in 70 ms ticks like the original; object
## transforms are interpolated between ticks.
##
## Per tick and per actor (2A8E:030B):
##   * a disabled actor (+0x65, owned by the NPC AI and by crushes) is skipped entirely;
##   * wait == 0 (+0x5A): exactly ONE instruction runs (the continue flag [bp-0x4B] is never set);
##     wait > 0 counts down (so `04 d` costs d+1 ticks); -1 = stopped, -2 = blocked by a morph (op 0x24);
##   * unless stopped, the motion integrates: auto-morph, velocity oscillation (op 0x10), forward
##     speed (op 0x0F), acceleration (op 0x02), angular velocity (op 0x11), velocity (op 0x01).
## A stopped actor keeps its velocity/forward speed/spin (2A8E:0F15); ACTOR_START resumes them.

signal script_event(obj: WorldObj, d: int)  # op 0x17: event into the .DAT logic

const TICK := 0.07
const STOPPED := -1
const MORPH_BLOCKED := -2


class Actor:
	var obj: WorldObj
	var code: Array
	var pc := 0
	var wait := 0                # +0x5A: 0 run, >0 waiting, -1 stopped, -2 blocked by a morph
	var disabled := false        # +0x65: NPC engage/death, crush; never cleared by scripts
	var velocity := Vector3.ZERO # +0x0C..0x16 (op 0x01 / 0x10)
	var accel := Vector3.ZERO    # +0x18..0x22 (op 0x02), added to the velocity every tick
	var spin := Vector3.ZERO     # +0x2C..0x30 (op 0x11), degrees per tick about X, Y, Z
	var fwd_speed := 0.0         # +0x24 (op 0x0F)
	var osc_period := 0          # +0x28 (op 0x10): velocity negated every osc_period ticks
	var osc_count := 0           # +0x2A
	var loop_count := 0          # +0x32 (op 0x13, one level only)
	var loop_pc := 0             # +0x34
	var direction := 0           # +0x64: ACTOR_FWD 1 / ACTOR_REV -1, consumed by op 0x09
	var morph_step := 0          # +0x5E
	var morph_last := 0          # +0x60 (op 0x1A)
	var morph_auto := false      # +0x62
	var script_index := -1       # index in world.data.scripts (remake: the save key with obj.index)

	## Compatibility with scripts/save_game.gd (version 1 saves).
	var running: bool:
		get: return wait != STOPPED and not disabled
		set(v):
			if v and wait == STOPPED:
				wait = 0
			elif not v:
				wait = STOPPED
	var vel_ticks: int:
		get: return osc_period
		set(v): osc_period = maxi(v, 0); osc_count = osc_period
	var loops: Array:
		get: return [{"pc": loop_pc, "count": loop_count}] if loop_count != 0 else []
		set(v):
			if v.is_empty():
				loop_count = 0
			else:
				loop_pc = int(v.back().pc)
				loop_count = int(v.back().count)
	var skip_next: bool:
		get: return false
		set(_v): pass

	## Full runtime state (for saves).
	func to_dict() -> Dictionary:
		return {"pc": pc, "wait": wait, "disabled": disabled, "velocity": [velocity.x, velocity.y, velocity.z],
			"accel": [accel.x, accel.y, accel.z], "spin": [spin.x, spin.y, spin.z], "fwd": fwd_speed,
			"osc_period": osc_period, "osc_count": osc_count, "loop_count": loop_count, "loop_pc": loop_pc,
			"dir": direction, "morph_step": morph_step, "morph_last": morph_last, "morph_auto": morph_auto}

	func from_dict(d: Dictionary) -> void:
		var v3 := func(a) -> Vector3: return Vector3(a[0], a[1], a[2])
		pc = int(d.get("pc", pc))
		wait = int(d.get("wait", wait))
		disabled = bool(d.get("disabled", disabled))
		if d.has("velocity"): velocity = v3.call(d.velocity)
		if d.has("accel"): accel = v3.call(d.accel)
		if d.has("spin"): spin = v3.call(d.spin)
		fwd_speed = float(d.get("fwd", fwd_speed))
		osc_period = int(d.get("osc_period", osc_period))
		osc_count = int(d.get("osc_count", osc_count))
		loop_count = int(d.get("loop_count", loop_count))
		loop_pc = int(d.get("loop_pc", loop_pc))
		direction = int(d.get("dir", direction))
		morph_step = int(d.get("morph_step", morph_step))
		morph_last = int(d.get("morph_last", morph_last))
		morph_auto = bool(d.get("morph_auto", morph_auto))


var world: WorldLoader
var actors: Array[Actor] = []
var _prev := {}                  # WorldObj -> [pos, basis] at previous tick
var _acc := 0.0


## Binding only (2A8E:132C): every object gets an actor for each script whose id == object.id, or
## id == -index; all start running at pc 0. The table is object-major (2A8E:1463..14C4 / 14EF..1535:
## outer loop over the objects, inner over the scripts), and actors tick in table order, which decides
## the order of op 0A/0B cross-starts within a tick. No instruction runs here: the world-start event
## fires before the first tick, as in the original.
func bind(p_world: WorldLoader) -> void:
	world = p_world
	for wo in world.objects:
		bind_object(wo)


## Appends the actors of one object (its matching scripts in script order). Also used by SaveGame for
## the dynamic objects it re-creates after bind(): they come last, as at arrival (object-major).
func bind_object(wo: WorldObj) -> void:
	for si in world.data.scripts.size():
		var s: Dictionary = world.data.scripts[si]
		var sid := int(s.id)
		if wo.id == sid or wo.index == -sid:
			var a := Actor.new()
			a.obj = wo
			a.code = s.code
			a.script_index = si
			actors.append(a)


## Stable save key of an actor: "object index:script index" (one actor per object/script pair).
static func key_of(obj_index: int, script_index: int) -> String:
	return "%d:%d" % [obj_index, script_index]


func actor_by_key() -> Dictionary:
	var out := {}
	for a in actors:
		if a.obj and a.script_index >= 0:
			out[key_of(a.obj.index, a.script_index)] = a
	return out


func actors_of(wo: WorldObj) -> Array[Actor]:
	var out: Array[Actor] = []
	for a in actors:
		if a.obj == wo:
			out.append(a)
	return out


## ACTOR_START (0E4F:0E91): wait := 0. Motion kept while stopped resumes.
func start(wo: WorldObj) -> void:
	for a in actors_of(wo):
		a.wait = 0


## ACTOR_STOP (0E4F:0E9B): wait := -1. Velocity, forward speed and spin are kept (not integrated).
func stop(wo: WorldObj) -> void:
	for a in actors_of(wo):
		a.wait = STOPPED


## NPC engage / death and crushes (2A8E:1CDB, 1585:02D4, 20C8): the script is suspended without
## touching its wait counter or motion; only enable() (the NPC releasing it) resumes it.
func disable(wo: WorldObj) -> void:
	for a in actors_of(wo):
		a.disabled = true


func enable(wo: WorldObj) -> void:
	for a in actors_of(wo):
		a.disabled = false


func is_disabled(wo: WorldObj) -> bool:
	for a in actors_of(wo):
		if a.disabled:
			return true
	return false


## ACTOR_GOTO (0E4F:0FB5): pc := the instruction after `label d`, wait := 0 (doors: 1 = open, 2 = close).
func goto_label(wo: WorldObj, label: int) -> void:
	for a in actors_of(wo):
		var i := _find_label(a, label)
		if i < 0:
			push_warning("actor %d: label %d not found" % [wo.index, label])
			continue
		a.pc = i + 1
		a.wait = 0


func set_direction(wo: WorldObj, d: int) -> void:
	for a in actors_of(wo):
		a.direction = d


## Label search from the start, stopping at the first 0xFF (2A8E:05E3).
func _find_label(a: Actor, label: int) -> int:
	for i in a.code.size():
		var op := int(a.code[i].op)
		if op == 0x08 and int(a.code[i].d) == label:
			return i
		if op == 0xFF:
			break
	return -1


func _process(delta: float) -> void:
	_acc += delta
	while _acc >= TICK:
		_acc -= TICK
		_snapshot()
		tick()
	var alpha := _acc / TICK
	for key in _prev:
		var wo: WorldObj = key
		var p: Array = _prev[wo]
		var cur_pos: Vector3 = wo.pos
		var cur_m: Basis = wo.m
		wo.pos = p[0].lerp(cur_pos, alpha)
		wo.m = Basis(Quaternion(p[1]).slerp(Quaternion(cur_m.orthonormalized()), alpha))
		wo.sync()
		wo.pos = cur_pos
		wo.m = cur_m


func _snapshot() -> void:
	# objects that were interpolating last tick: land them on their true state first
	for wo in _prev:
		wo.sync()
	_prev.clear()
	for a in actors:
		if not a.disabled and a.wait != STOPPED:
			_prev[a.obj] = [a.obj.pos, a.obj.m.orthonormalized()]


## One 70 ms tick of every actor (2A8E:030B).
func tick() -> void:
	for a in actors:
		tick_actor(a)


func tick_actor(a: Actor) -> void:
	if a.disabled:
		return
	if a.wait == 0:
		_exec(a)
	elif a.wait > 0:
		a.wait -= 1
	if a.wait == STOPPED:
		return
	_integrate(a)


func _integrate(a: Actor) -> void:
	var wo := a.obj
	if a.morph_auto:
		_morph_auto(a)
	if a.osc_period != 0:
		a.osc_count -= 1
		if a.osc_count == 0:
			a.osc_count = a.osc_period
			a.velocity = -a.velocity
	if a.fwd_speed != 0.0:
		wo.pos += wo.forward() * a.fwd_speed
	a.velocity += a.accel
	if a.spin.x != 0.0:
		wo.m = wo.m * _rot(Vector3(a.spin.x, 0, 0))
	if a.spin.y != 0.0:
		wo.m = wo.m * _rot(Vector3(0, a.spin.y, 0))
	if a.spin.z != 0.0:
		wo.m = wo.m * _rot(Vector3(0, 0, a.spin.z))
	if a.velocity != Vector3.ZERO:
		wo.pos += a.velocity


## Auto-running morph (2A8E:0F1A..1024): apply the frame, step, reverse at 0 / 31. A morph started by
## op 0x24 unblocks the script at the end frame and stops; one started by op 0x1B ping-pongs forever.
func _morph_auto(a: Actor) -> void:
	var wo := a.obj
	wo.set_morph_frame(wo.morph_frame)
	var f := int(wo.morph_frame) + a.morph_step
	if f < 0:
		a.morph_step = absi(a.morph_step)
		f = 0
		if a.wait == MORPH_BLOCKED:
			wo.set_morph_frame(0)
			a.wait = 0
			a.morph_auto = false
	if f >= WorldObj.MORPH_FRAMES:
		a.morph_step = -absi(a.morph_step)
		f = WorldObj.MORPH_FRAMES - 1
		if a.wait == MORPH_BLOCKED:
			wo.set_morph_frame(f)
			a.wait = 0
			a.morph_auto = false
	wo.morph_frame = f


## Executes the instruction at pc (2A8E:03A0..0EE6).
func _exec(a: Actor) -> void:
	if a.code.is_empty():
		return
	if a.pc >= a.code.size():
		a.pc = 0
	var ins: Dictionary = a.code[a.pc]
	a.pc += 1
	var op := int(ins.op)
	var v := Vector3(ins.a, ins.b, ins.c)
	var d := int(ins.d)
	var wo := a.obj
	match op:
		0x01: a.velocity = v
		0x02: a.accel = v
		0x03: wo.pos += v
		0x04: a.wait = d
		0x05: wo.m = wo.m * _rot(v)
		0x06: wo.m = _rot(v)
		0x07:
			var i := _find_label(a, d)
			a.pc = i + 1 if i >= 0 else a.pc
		0x09: _stop_self(a)
		0x0A:
			for o in _by_id(d):
				for b in actors_of(o):
					b.wait = 0
		0x0B:
			for o in _by_id(d):
				for b in actors_of(o):
					b.wait = STOPPED
		0x0C: world.place(wo, v)
		0x0D: wo.hidden = true; wo.sync()    # &= 0x7FFF (2A8E:07D1)
		0x0E: wo.hidden = false; wo.sync()   # |= 0x8000 (2A8E:07DD)
		0x0F: a.fwd_speed = float(ins.a)
		0x10:
			a.velocity = v
			a.osc_period = d
			a.osc_count = d
		0x11: a.spin = Vector3(int(ins.a), int(ins.b), int(ins.c))
		0x13:
			a.loop_count = d
			a.loop_pc = a.pc
		0x14:
			a.loop_count -= 1
			if a.loop_count != 0:
				a.pc = a.loop_pc
		0x15: wo.pos += wo.forward() * float(ins.a)
		0x16:
			wo.pos = wo.init_pos
			wo.m = wo.init_m
			wo.sync()
		0x17: script_event.emit(wo, d)
		0x18: pass  # 2243:1C52 mode 1 always returns 1: never skips
		0x19:
			# single morph step (2A8E:0A4A): apply the current frame, then step with clamp/reverse
			wo.set_morph_frame(wo.morph_frame)
			var f := int(wo.morph_frame) + d
			if f < 0:
				f = 0
				a.morph_step = 1
			if f >= WorldObj.MORPH_FRAMES:
				f = WorldObj.MORPH_FRAMES - 1
				a.morph_step = -1
			wo.morph_frame = f
		0x1A:
			# skip the next instruction unless the morph direction changed since the last test
			if a.morph_last == a.morph_step:
				a.pc += 1
			else:
				a.morph_last = a.morph_step
		0x1B:
			if d != 0:
				a.morph_auto = true
				a.morph_step = d
				a.morph_last = d
			else:
				a.morph_auto = false
				a.morph_step = 0
				a.morph_last = 0
		0x1C:
			# the LAST object with each id provides the model (2A8E:0AE6); frame 0, step 1
			var src := _last_by_id(int(ins.a))
			var dst := _last_by_id(int(ins.b))
			if src:
				wo.morph_src = src.model
			if dst:
				wo.morph_dst = dst.model
			wo.morph_frame = 0
			a.morph_auto = false
			a.morph_step = 1
			a.morph_last = 1
		0x1D: wo.set_morph_frame(d)
		0x1E, 0x1F:
			for o in _by_id(d):
				o.hidden = op == 0x1F       # 1E shows, 1F hides (2A8E:0BC9 / 0C09)
				o.sync()
		0x20, 0x21, 0x22, 0x23:
			# box tests: no .3DW boxes in the shipped worlds, so "not inside" (+0x63 stays 0) skips
			a.pc += 1
		0x24:
			# morph with step d; the script is blocked until the morph reaches an end frame
			a.wait = MORPH_BLOCKED
			a.morph_auto = true
			a.morph_step = d
			a.morph_last = d
		0xFF: a.pc = 0
		_: pass  # 0x08 labels and unknown ops are no-ops


## Op 0x09 (2A8E:0668): stop; if ACTOR_FWD/REV set a direction, turn the object solid (FWD) or not
## (REV) with its current (morphed/moved) shape (2243:1C52 mode 6 -> 1F65:067C), then clear it.
func _stop_self(a: Actor) -> void:
	a.wait = STOPPED
	if a.direction != 0:
		a.obj.solid = a.direction == 1
		a.obj.rebuild_collision()
		a.obj.sync()
		a.direction = 0


func _by_id(id: int) -> Array[WorldObj]:
	var out: Array[WorldObj] = []
	for o in world.objects:
		if o.id == id:
			out.append(o)
	return out


func _last_by_id(id: int) -> WorldObj:
	var found: WorldObj = null
	for o in world.objects:
		if o.id == id:
			found = o
	return found


## Rotation from (a, b, c) degrees about local X, Y (engine yaw convention), Z.
func _rot(v: Vector3) -> Basis:
	var b := WorldLoader.yaw_basis(v.y)
	if v.x != 0.0:
		b = b * Basis(Vector3.RIGHT, deg_to_rad(v.x))
	if v.z != 0.0:
		b = b * Basis(Vector3.BACK, deg_to_rad(v.z))
	return b
