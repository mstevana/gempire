class_name AgeActorSystem
extends ActorSystem
## AGE's .3DW behaviour-script interpreter (EMPIRE.EXE 2ED1:093F; 38 ops, table cs:2090, 16-byte instructions,
## actor record 0x66 bytes) on top of the shared ActorSystem (GE's 2A8E port: binding by id / -index, one
## instruction per 70 ms tick, waits, loops, morphs, motion integration). What AGE changes, read from the asm:
##   * no acceleration (op 0x02) and no box tests (0x20..0x23); 0x08 and 0x12 are no-ops;
##   * an actor runs only while its object is within the view range (+ model radius) of the camera on x and z
##     (2ED1:0CE5..0D3A), unless op 0x2C made it always active (+0x64);
##   * an actor can CARRY another object (+0x5E; ops 0x25 / 0x26, event op ACTOR_ATTACH): every move, rotation
##     and velocity step of the actor is applied to the carried object too (lifts, the transit cars, the player
##     riding them);
##   * 0x17 d raises a world event (1DEE:1A21 cmd 0): d >= 100 is the level's EP trigger d; 1..7 are engine
##     events (1 / 4 / 5 ride on / off, 2 / 3 solid on (crushing the player inside) / off, 6 / 7 view flags);
##   * 0x18 d skips the next instruction unless sequence d is still playing (1A21 cmd 1);
##   * 0x2B a, b, -, d animates a SPRITE model's frame: frame a, then one step per tick toward b; d = 1 stops
##     there, any other d ping-pongs between a and b (2ED1:19B1, integration 1A98..1B15). The frame belongs to
##     the model (all its instances), as in the original;
##   * 0x2D a, b, c, d plays keyframe sequence a (the .3DW `sequences` / `keyframes`) on object b (0 = self,
##     < 0 = the camera; -2 = a cut-scene camera that starts at the player's view, 1DEE:1B26), positions
##     relative to object c (base, -1 = self) plus object d (offset; -1 = re-read self every step): the first key
##     snaps, each next key is reached in its w1E steps by linear interpolation of position and matrix
##     (2ED1:000B / 0406). When it ends the level's ES trigger with the sequence id runs (1A21 cmd 7);
##   * 0x2C a, -, -, d sets +0x64 = a on the actors of object INDEX d (always active).

signal sequence_started(seq_id: int, target: WorldObj, cutscene: bool)
## A sequence finished: the host runs the level's ES trigger `seq_id` (and ends a cut-scene camera).
signal sequence_ended(seq_id: int, cutscene: bool)
## Behaviour op 0x17 d on `obj` (d >= 100: EP trigger d; 1..7: engine events).
signal world_event(obj: WorldObj, d: int)
## Op 0x2B: a sprite model's frame changed (slot 0 frame of the model, shared by its instances).
signal sprite_frame_changed(model_name: String, frame: int)

## Maximum simultaneous sequences ([0x4334], set from the bind call; "Trop de séquences").
const MAX_SEQUENCES := 16
## The 38 opcodes of AGE's table (cs:2090); anything else is the fatal "unknown op" in the original.
const AGE_OPS := [0x01, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x0E, 0x0F, 0x10,
	0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17, 0x18, 0x19, 0x1A, 0x1B, 0x1C, 0x1D, 0x1E, 0x1F, 0x24, 0x25,
	0x26, 0x28, 0x2B, 0x2C, 0x2D, 0xFF]


class AgeActor extends ActorSystem.Actor:
	var carry := -1          # +0x5E: index of the carried object, -1 none
	var always := 0          # +0x64: != 0 runs whatever the distance (op 0x2C)
	var sprite_mode := 0     # +0x60 while no morph is set: 0 off, 1 one-shot, else ping-pong (op 0x2B)
	var sprite_a := 0        # +0x58
	var sprite_b := 0        # +0x5A
	var sprite_target := 0   # +0x5C

	func to_dict() -> Dictionary:
		var d := super.to_dict()
		d.merge({"carry": carry, "always": always, "sprite_mode": sprite_mode, "sprite_a": sprite_a,
			"sprite_b": sprite_b, "sprite_target": sprite_target})
		return d

	func from_dict(d: Dictionary) -> void:
		super.from_dict(d)
		carry = int(d.get("carry", carry))
		always = int(d.get("always", always))
		sprite_mode = int(d.get("sprite_mode", sprite_mode))
		sprite_a = int(d.get("sprite_a", sprite_a))
		sprite_b = int(d.get("sprite_b", sprite_b))
		sprite_target = int(d.get("sprite_target", sprite_target))


## The camera object ([0x4336]): normally the player's FORMEC object; a cut-scene sequence (b = -2) swaps in
## `cut_camera`. Its x/z gate the actors.
var camera: WorldObj
var player: WorldObj
var cut_camera := WorldObj.new()
## View range of the level (world header +0x28): the actor activity range.
var view_range := 20000
## Sprite frame per model name (op 0x2B).
var sprite_frames := {}
## Running sequences (dicts, see play_sequence).
var sequences: Array = []
## Morphing objects a cache / save restore gave back their pair and frame: WorldObj -> frame (restore()).
var restored_morphs := {}
## The world's sequence table and keyframes (AgeScriptWorld.sequences / keyframes or the world data's).
var seq_table: Array = []
var keys: Array = []
## Per-tick counter of executed instructions per op (coverage for the tests).
var op_counts := {}
## Actors skipped this tick by the distance gate (diagnostics).
var gated := 0


func bind(p_world: WorldLoader) -> void:
	world = p_world
	actors.clear()
	sequences.clear()
	seq_table = world.data.get("sequences", [])
	keys = world.data.get("keyframes", [])
	view_range = int(world.data.get("header", {}).get("view_range", 20000))
	cut_camera.index = -2
	cut_camera.id = -2
	cut_camera.model_name = "CAMERA"
	for wo in world.objects:
		bind_object(wo)


func bind_object(wo: WorldObj) -> void:
	for si in world.data.scripts.size():
		var s: Dictionary = world.data.scripts[si]
		var sid := int(s.id)
		if wo.id == sid or wo.index == -sid:
			var a := AgeActor.new()
			a.obj = wo
			a.code = s.code
			a.script_index = si
			actors.append(a)


func _process(delta: float) -> void:
	_acc += delta
	while _acc >= TICK:
		_acc -= TICK
		tick()


## One tick (2ED1:093F): every actor in table order, then every running sequence (2ED1:2006..208A).
func tick() -> void:
	gated = 0
	var cam := camera if camera else player
	for a in actors:
		var aa: AgeActor = a
		if aa.disabled:
			continue
		if aa.always == 0 and cam and aa.obj:
			var r := view_range
			if absf(cam.pos.x - aa.obj.pos.x) > r or absf(cam.pos.z - aa.obj.pos.z) > r:
				gated += 1
				continue
		tick_actor(aa)
	_tick_sequences()


func tick_actor(a: Actor) -> void:
	if a.wait == 0:
		_exec(a)
	elif a.wait > 0:
		a.wait -= 1
	if a.wait == STOPPED:
		return
	_integrate(a)


func _carried(a: AgeActor) -> WorldObj:
	if a.carry < 0 or a.carry >= world.objects.size():
		return null
	return world.objects[a.carry]


## Motion (2ED1:1A81..1F60): sprite frame or morph auto-run, velocity oscillation, forward speed, spin and
## velocity, each also applied to the carried object. A moved object is synced to its node (fix 2026-10-04: the
## actor's own object was never synced, so behaviour-script motion, e.g. the PONT01 bridge lifts, was not drawn).
func _integrate(a: Actor) -> void:
	var aa: AgeActor = a
	var wo := a.obj
	var c := _carried(aa)
	var was_pos := wo.pos
	var was_m := wo.m
	if aa.sprite_mode != 0 and wo.morph_src == null:
		_sprite_step(aa)
	elif a.morph_auto:
		_morph_auto(a)
	if a.osc_period != 0:
		a.osc_count -= 1
		if a.osc_count == 0:
			a.osc_count = a.osc_period
			a.velocity = -a.velocity
	if a.fwd_speed != 0.0:
		var step := wo.forward() * a.fwd_speed
		wo.pos += step
		if c:
			c.pos += step
	for axis in 3:
		var deg: float = a.spin[axis]
		if deg != 0.0:
			var v := Vector3.ZERO
			v[axis] = deg
			wo.m = wo.m * _rot(v)
			if c:
				c.m = c.m * _rot(v)
	if a.velocity != Vector3.ZERO:
		wo.pos += a.velocity
		if c:
			c.pos += a.velocity
	if wo.pos != was_pos or wo.m != was_m:
		wo.sync()
	if c:
		c.sync()


## Sprite frame animation (2ED1:1A98..1B15): at the target, a one-shot stops and a ping-pong turns around;
## otherwise the frame moves one step toward the target.
func _sprite_step(a: AgeActor) -> void:
	var model := a.obj.model_name
	var f := int(sprite_frames.get(model, a.sprite_a))
	if f == a.sprite_target:
		if a.sprite_mode == 1:
			a.sprite_mode = 0
		else:
			a.sprite_target = a.sprite_b if a.sprite_target == a.sprite_a else a.sprite_a
	if a.sprite_mode == 0:
		return
	f += -1 if f > a.sprite_target else 1
	_set_sprite_frame(model, f)


func _set_sprite_frame(model: String, f: int) -> void:
	if int(sprite_frames.get(model, -999)) == f:
		return
	sprite_frames[model] = f
	sprite_frame_changed.emit(model, f)


## Executes the instruction at pc (2ED1:0D54..1A4A).
func _exec(a: Actor) -> void:
	if a.code.is_empty():
		return
	if a.pc >= a.code.size():
		a.pc = 0
	var aa: AgeActor = a
	var ins: Dictionary = a.code[a.pc]
	a.pc += 1
	var op := int(ins.op)
	op_counts[op] = int(op_counts.get(op, 0)) + 1
	var v := Vector3(ins.a, ins.b, ins.c)
	var d := int(ins.d)
	var wo := a.obj
	var c := _carried(aa)
	match op:
		0x02, 0x20, 0x21, 0x22, 0x23:
			push_warning("AGE actor %d: op %02X is not in AGE's table (fatal in the original)" % [wo.index, op])
		0x03:
			wo.pos += v
			if c:
				c.pos += v
				c.sync()
		0x05:
			wo.m = wo.m * _rot(v)
			if c:
				c.m = c.m * _rot(v)
				c.sync()
		0x06:
			wo.m = _rot(v)
			if c:
				c.m = _rot(v)
				c.sync()
		0x0C:
			world.place(wo, v)
			if c:
				world.place(c, v)
		0x12: pass
		0x15:
			var step := wo.forward() * float(ins.a)
			wo.pos += step
			if c:
				c.pos += step
				c.sync()
		0x17:
			world_event.emit(wo, d)
		0x18:
			# skip the next instruction unless sequence d is playing (1A21 cmd 1)
			if not is_playing(d):
				a.pc += 1
		0x25: aa.carry = d
		0x26: aa.carry = -1
		0x28:
			push_warning("AGE actor %d: Bad Seq (op 0x28)" % wo.index)
		0x2B:
			aa.sprite_a = int(ins.a)
			aa.sprite_b = int(ins.b)
			aa.sprite_target = int(ins.b)
			aa.sprite_mode = d
			a.morph_auto = false
			wo.morph_src = null
			wo.morph_dst = null
			_set_sprite_frame(wo.model_name, int(ins.a))
		0x2C:
			for b in actors:
				if b.obj and b.obj.index == d:
					(b as AgeActor).always = int(ins.a)
		0x2D:
			play_sequence(int(ins.a), int(ins.b), int(ins.c), d, wo)
		_:
			# everything else is GE's op, unchanged (01, 04, 07, 09..0B, 0D..11, 13, 14, 16, 19..1F, 24, FF)
			a.pc -= 1
			super._exec(a)


## ACTOR_START from the event VM (cmd 3): wait 0.
func start(wo: WorldObj) -> void:
	for a in actors_of(wo):
		a.wait = 0


# ---------------------------------------------------------------- keyframe sequences

func is_playing(seq_id: int) -> bool:
	for s in sequences:
		if int(s.id) == seq_id:
			return true
	return false


func _seq_record(seq_id: int) -> Dictionary:
	for s in seq_table:
		if int(s.id) == seq_id:
			return s
	return {}


func _obj_at(i: int) -> WorldObj:
	return world.objects[i] if i >= 0 and i < world.objects.size() else null


## Starts sequence `seq_id` (2ED1:000B). `b` = driven object (0 self, > 0 index, < 0 the camera; -2 a
## cut-scene camera), `c` = base object (0 none, -1 self, else index), `d` = offset object (0 none, -1 self
## re-read every step, else index re-read every step).
func play_sequence(seq_id: int, b: int, c: int, d: int, self_obj: WorldObj) -> bool:
	var rec := _seq_record(seq_id)
	if rec.is_empty():
		return false  # 21A9:0404: not found, nothing starts
	if sequences.size() >= MAX_SEQUENCES:
		push_warning("AGE: Trop de séquences (%d)" % seq_id)
		return false
	var cut := b == -2
	if cut:
		# 1DEE:1B26 (cmd 8): the cut-scene camera starts as a copy of the player's view; the player's FORMEC
		# becomes visible while the camera flies
		var p := player if player else self_obj
		cut_camera.pos = p.pos
		cut_camera.m = p.m
		camera = cut_camera
		if player:
			player.hidden = false
			player.sync()
	var target: WorldObj = self_obj
	if b > 0:
		target = _obj_at(b)
	elif b < 0:
		target = camera if camera else player
	if target == null:
		return false
	var base := Vector3.ZERO
	if c == -1:
		base = self_obj.pos
	elif c != 0 and _obj_at(c):
		base = _obj_at(c).pos
	var offset := Vector3.ZERO
	if d != 0 and d != -1 and _obj_at(d):
		offset = _obj_at(d).pos
	var s := {"id": seq_id, "b": b, "c": c, "d": d, "self": self_obj, "target": target, "cut": cut,
		"base": base, "offset": offset, "key": int(rec.first_key), "left": int(rec.count),
		"t": 0, "dur": 0, "interp": false, "from_pos": Vector3.ZERO, "from_m": Basis.IDENTITY,
		"to_pos": Vector3.ZERO, "to_m": Basis.IDENTITY}
	_load_key(s)  # the first key snaps (2ED1:0331..03F8)
	target.pos = s.to_pos
	target.m = s.to_m
	target.sync()
	sequences.append(s)
	sequence_started.emit(seq_id, target, cut)
	return true


## Reads key s.key as the next destination (position relative to base / offset) and consumes it.
func _load_key(s: Dictionary) -> void:
	var k: Dictionary = keys[int(s.key)] if int(s.key) < keys.size() else {}
	var p: Array = k.get("pos", [0, 0, 0])
	s.to_pos = Vector3(p[0], p[1], p[2]) - s.base + s.offset
	s.to_m = AgeScriptWorld.basis_of(k.get("matrix", [[16384, 0, 0], [0, 16384, 0], [0, 0, 16384]]))
	s.dur = int(k.get("w1E", 1))
	s.key = int(s.key) + 1
	s.left = int(s.left) - 1


## One step of every sequence (2ED1:0406); finished ones raise ES and leave the list.
func _tick_sequences() -> void:
	var i := 0
	while i < sequences.size():
		var s: Dictionary = sequences[i]
		if _step_sequence(s):
			i += 1
			continue
		sequences.remove_at(i)
		if s.cut:
			camera = player
			if player:
				player.hidden = not outside_view
				player.sync()
		sequence_ended.emit(int(s.id), bool(s.cut))


## The F3 outside view shows the player's FORMEC; at the end of a cut-scene its visibility follows it (1AC4).
var outside_view := false


func _step_sequence(s: Dictionary) -> bool:
	var tgt: WorldObj = s.target
	var self_obj: WorldObj = s.self
	if int(s.d) == -1 and self_obj:
		s.base = self_obj.pos  # 2ED1:0451..049D: d = -1 re-reads the base from self each step
	elif int(s.d) > 0 and _obj_at(int(s.d)):
		s.offset = _obj_at(int(s.d)).pos
	if s.interp:
		var t := int(s.t)
		var dur := int(s.dur)
		if t >= dur:
			tgt.pos = s.to_pos
			tgt.m = s.to_m
			s.interp = false
		else:
			var f := float(t) / float(dur)
			tgt.pos = (s.from_pos as Vector3).lerp(s.to_pos, f)
			var fm: Basis = s.from_m
			var tm: Basis = s.to_m
			tgt.m = Basis(fm.x.lerp(tm.x, f), fm.y.lerp(tm.y, f), fm.z.lerp(tm.z, f))
		s.t = t + 1
		tgt.sync()
	if s.interp:
		return true
	if int(s.left) <= 0:
		return false
	s.from_pos = tgt.pos
	s.from_m = tgt.m
	_load_key(s)
	s.t = 1
	s.interp = true
	return true


# ---------------------------------------------------------------- state (per-level cache, saves)

## Actor and sequence state keyed by "object index:script index" (sequences by their target index).
func snapshot() -> Dictionary:
	var acts := {}
	for a in actors:
		if a.obj and a.script_index >= 0:
			var ad := a.to_dict()
			# the morph pair as the objects that gave the models (SAVED.GAM: s16 obj / obj2 after each actor's
			# 0x56 bytes; 116C:0D07..0DD8 puts their models back on +0x08 / +0x0C) and the frame (+0x58, in those bytes)
			if a.obj.morph_src != null and a.obj.morph_dst != null:
				ad["morph"] = [_model_obj(a.obj.morph_src), _model_obj(a.obj.morph_dst), a.obj.morph_frame]
			acts[key_of(a.obj.index, a.script_index)] = ad
	var seqs := []
	for s in sequences:
		seqs.append({"id": s.id, "b": s.b, "c": s.c, "d": s.d, "self": (s.self as WorldObj).index if s.self else -1,
			"target": (s.target as WorldObj).index, "cut": s.cut, "key": s.key, "left": s.left, "t": s.t,
			"dur": s.dur, "interp": s.interp, "base": _v(s.base), "offset": _v(s.offset), "from_pos": _v(s.from_pos),
			"to_pos": _v(s.to_pos), "from_m": _b(s.from_m), "to_m": _b(s.to_m)})
	return {"actors": acts, "sequences": seqs, "sprite_frames": sprite_frames.duplicate()}


func restore(d: Dictionary) -> void:
	var by_key := actor_by_key()
	var acts: Dictionary = d.get("actors", {})
	restored_morphs.clear()
	for k in acts:
		if by_key.has(k):
			by_key[k].from_dict(acts[k])
			var mp: Array = acts[k].get("morph", [])
			var wo: WorldObj = by_key[k].obj
			var src := _obj_at(int(mp[0])) if mp.size() == 3 else null
			var dst := _obj_at(int(mp[1])) if mp.size() == 3 else null
			if src and dst and wo:
				# the pair and frame come back; the drawn model stays the level's own (the original rebuilds the
				# object from the 3DW and only the next morph op redraws it: the classic look's mesh is untouched)
				wo.morph_src = src.model
				wo.morph_dst = dst.model
				wo.morph_frame = clampf(float(mp[2]), 0.0, WorldObj.MORPH_MAX)
				wo.morph_frame_shown = 0.0
				restored_morphs[wo] = wo.morph_frame
	sprite_frames = d.get("sprite_frames", {}).duplicate()
	sequences.clear()
	for s in d.get("sequences", []):
		var tgt: WorldObj = cut_camera if int(s.target) == -2 else _obj_at(int(s.target))
		if tgt == null:
			continue
		sequences.append({"id": int(s.id), "b": int(s.b), "c": int(s.c), "d": int(s.d), "self": _obj_at(int(s.self)),
			"target": tgt, "cut": bool(s.cut), "key": int(s.key), "left": int(s.left), "t": int(s.t), "dur": int(s.dur),
			"interp": bool(s.interp), "base": _uv(s.base), "offset": _uv(s.offset), "from_pos": _uv(s.from_pos),
			"to_pos": _uv(s.to_pos), "from_m": _ub(s.from_m), "to_m": _ub(s.to_m)})


## Index of the last object whose model is `m` (op 0x1C takes the last object with each id), -1 if none.
func _model_obj(m: Model3D) -> int:
	var found := -1
	for o in world.objects:
		if o.model == m:
			found = o.index
	return found


static func _v(p: Vector3) -> Array: return [p.x, p.y, p.z]
static func _uv(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])
static func _b(m: Basis) -> Array: return [_v(m.x), _v(m.y), _v(m.z)]
static func _ub(a: Array) -> Basis: return Basis(_uv(a[0]), _uv(a[1]), _uv(a[2]))
