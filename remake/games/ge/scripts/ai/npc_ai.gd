class_name NpcAI
extends Node
## Human NPC ("formec") AI, a literal port of 1585:0042 (reveng ge/docs/game_rules.md §6.1). Original units,
## 70 ms ticks. All ranges are boxes (per-axis), as in the original.
##
## state (npc.ai_state): 0 patrol/idle, 1 hunt, 2..9 walk straight (1 per tick), 10 turning,
##                       20 flee, 21..29 flee walk straight, 30 flee turning.
## States never return to 0 on their own: hunting is permanent; a fleeing NPC whose A reaches 10 drops
## to state 0 and hunts on the next tick.
## "Engaged" = the NPC owns its body: the patrol script is disabled (actor +0x65) and the heading and
## orientation are saved; releasing restores both and resumes the path where it stopped.

const TICK := 0.07
const ENGAGE_RANGE := 100.0     # box: the patrol path stops, the NPC faces the player
const CROWD_RANGE := 45.0       # box: aggression +1 every 32 ticks
const CLOSE_RANGE := 50.0       # box: a hunter doesn't step closer; flee counts up A every 16 ticks
const TURN_RATE := 10           # degrees per tick; smaller differences snap (1585:0E1D..0E7F)
const SHOT_SPEED := CombatSystem.SPEED_NPC

var host
var combat: CombatSystem
var _ticks := 0                 # [0x9AA]
var _moving := {}               # WorldObj -> [prev_pos, prev_basis] for smoothing
var _zone_obj := {}


func setup(p_host, p_combat: CombatSystem) -> void:
	host = p_host
	combat = p_combat
	for npc in GameState.npc_table:
		_ensure(npc)


## Runtime AI fields (not in the data files; also missing if the NPC table was reloaded).
func _ensure(npc: Dictionary) -> void:
	if npc.has("yaw"):
		return
	var wo: WorldObj = host.world.objects[int(npc.obj_index)]
	npc["stun"] = int(npc.get("stun", 0))
	npc["cool"] = int(npc.get("cool", 0))
	npc["engaged"] = bool(npc.get("engaged", false))
	npc["yaw"] = _yaw_of(wo)
	npc["target"] = npc.yaw
	npc["saved_yaw"] = npc.yaw
	npc["saved_m"] = []


## Object yaw (+0x17) in whole degrees 0..359, engine convention (forward = (sin, cos)).
static func _yaw_of(wo: WorldObj) -> int:
	var f := wo.forward()
	return posmod(int(roundf(rad_to_deg(atan2(f.x, f.z)))), 360)


static func _wrap180(d: int) -> int:
	if d >= 180:
		d -= 360
	elif d <= -180:
		d += 360
	return d


## Stun (params+0x20..0x28 per type) ADDS to the counter (1585:1FA5..2029).
func add_stun(npc: Dictionary, ticks: int) -> void:
	npc["stun"] = int(npc.get("stun", 0)) + ticks


## Compatibility: older callers.
func stun(npc: Dictionary, ticks: int) -> void:
	add_stun(npc, ticks)


## Death, part 1 (before the death event): the path is disabled for good (1585:207D..20CD).
func on_death(npc: Dictionary) -> void:
	var wo: WorldObj = host.world.objects[int(npc.obj_index)]
	host.actors.disable(wo)
	wo.creature = false
	wo.sync()


## Death, part 2 (after the death event, 1585:20F6..2269): the object id (88) is cleared, so id-keyed
## scripts and detectors stop treating it as a person, and the carried item drops exactly on the body.
func after_death(npc: Dictionary) -> void:
	var wo: WorldObj = host.world.objects[int(npc.obj_index)]
	wo.id = 0
	if int(npc.item) != GameState.NO_ITEM:
		var it := GameState.item(int(npc.item))
		it.holder = int(it.holder) - 10
		it.in_inventory = 0  # item +0xB cleared (1585:2132)
		var drop := int(it.world_obj)
		if drop > 0 and drop < host.world.objects.size():
			var d: WorldObj = host.world.objects[drop]
			host.world.place(d, wo.pos)
			d.hidden = false
			host.rooms.update(d)  # 1585:2260
			d.sync()
		npc.item = GameState.NO_ITEM


## One environment tick, driven by main (1B7D:02E3) right before the projectiles (1B7D:02E8).
func step() -> void:
	for wo in _moving:
		wo.sync()
	_moving.clear()
	tick()


func _process(_delta: float) -> void:
	if host == null or host.player == null:
		return
	# smooth AI-driven motion between ticks (main's tick accumulator gives the phase)
	var a := clampf(float(host.get("_tick_acc")) / TICK, 0.0, 1.0)
	for wo in _moving:
		var p: Array = _moving[wo]
		var cur_pos: Vector3 = wo.pos
		var cur_m: Basis = wo.m
		wo.pos = p[0].lerp(cur_pos, a)
		wo.m = Basis(Quaternion(p[1]).slerp(Quaternion(cur_m.orthonormalized()), a))
		wo.sync()
		wo.pos = cur_pos
		wo.m = cur_m


func tick() -> void:
	_ticks += 1
	if _ticks == 1:
		_sync_actors()
	var pp: Vector3 = WorldLoader.to_original(host.player.global_position)
	pp.y = host.player_obj().pos.y if host.player_obj() else 0.0
	var view := float(ViewRange.current)  # [0x1280] (1585:0283..02C4)
	var sight := float(GameState.params.get("npc_sight_range", 180))
	for npc in GameState.npc_table:
		if int(npc.hp) <= 0:
			continue
		_ensure(npc)
		var wo: WorldObj = host.world.objects[int(npc.obj_index)]
		if wo.in_store:
			continue
		var d := (wo.pos - pp).abs()
		if d.x > view or d.y > view or d.z > view:
			continue
		if int(npc.stun) > 0:
			# stunned: the path is suspended like an engagement (1585:02C7..0377)
			npc.stun = int(npc.stun) - 1
			if not npc.engaged:
				_engage(npc, wo)
			continue
		# mines: tested here only, after the range and stun checks, at the NPC's position (1585:037A..03A9);
		# a mine that kills the NPC doesn't end its pass: the rest runs on the fresh corpse (hp 0, id 0), with
		# only the regen guarded by hp != 0 (1585:0406), as in the original
		if combat.mine_test(wo.pos):
			combat.hurt_npc(npc, combat.mine_damage, 8, 0, false)
		if host.has_method("in_field") and host.in_field(wo.pos):
			continue  # a subtype-6 tool's field: NPCs within 80 units skip their AI (1585:03AC..03E0)
		if randi() % 18 < int(npc.regen_rate) and int(npc.hp) != 0:  # 1585:03EE..0423
			npc.hp = mini(int(npc.hp) + 1, int(npc.hp_max))
		_think(npc, wo, d, pp, sight)
		if int(npc.cool) > 0:
			npc.cool = int(npc.cool) - 1
	# the room bytes of every living NPC follow their bodies each tick, processed or not (1585:10F3..1135)
	for npc in GameState.npc_table:
		if int(npc.hp) > 0:
			host.rooms.update(host.world.objects[int(npc.obj_index)])


## After a load: engaged and dead NPCs own their bodies (the save doesn't carry the actor's +0x65).
func _sync_actors() -> void:
	for npc in GameState.npc_table:
		_ensure(npc)
		var wo: WorldObj = host.world.objects[int(npc.obj_index)]
		if int(npc.hp) <= 0 or npc.engaged:
			host.actors.disable(wo)
		wo.creature = int(npc.hp) > 0
		wo.sync()


static func _inside(d: Vector3, r: float) -> bool:
	return d.x < r and d.y < r and d.z < r


func _think(npc: Dictionary, wo: WorldObj, d: Vector3, pp: Vector3, sight: float) -> void:
	var s := int(npc.ai_state)
	var turn_mode := 0      # [bp-0x36]: 1 face the player, 2 face away
	var shoot := false      # [bp-0x34]
	if s == 0:
		var in_sight := _inside(d, sight)
		if in_sight:
			if int(npc.P) == 10:
				s = 20
			elif int(npc.A) == 10:
				s = 1
			if _inside(d, ENGAGE_RANGE):
				if not npc.engaged:
					_engage(npc, wo)
				turn_mode = 1
				if _inside(d, CROWD_RANGE) and (_ticks & 31) == 0:
					npc.A = clampi(int(npc.A) + 1, 0, 10)
		if s != 0 and not npc.engaged:
			_engage(npc, wo)
		if not in_sight and npc.engaged:
			_release(npc, wo)
	elif s < 10:
		if s != 1:
			s -= 1
		else:
			turn_mode = 1
			shoot = true
		var step := _forward_step(npc, wo)
		var nxt := wo.pos + step
		if absf(nxt.x - pp.x) < CLOSE_RANGE and absf(nxt.z - pp.z) < CLOSE_RANGE:
			pass  # close enough: stand
		elif _wall(npc, wo, nxt):
			s = 10
			npc.target = int(npc.yaw) + 90 + randi() % 20
		else:
			_move(wo, nxt)
	elif s == 10 or s == 30:
		if int(npc.target) == int(npc.yaw):
			s = 9 if s == 10 else 29
	else:  # 20..29
		if _inside(d, CLOSE_RANGE):
			if (_ticks & 15) == 0:
				npc.A = int(npc.A) + 1
			npc.A = clampi(int(npc.A), 0, 10)
		if int(npc.A) == 10:
			s = 1
		if s != 20:
			s -= 1   # (a flee turned hunt lands in state 0 here, and hunts from the next tick)
		else:
			turn_mode = 2
			shoot = true
		var step := _forward_step(npc, wo)
		var nxt := wo.pos + step
		if absf(nxt.x - pp.x) < CLOSE_RANGE and absf(nxt.z - pp.z) < CLOSE_RANGE:
			npc.target = posmod(int(npc.target) + 180, 360)
			var diff := absi(_wrap180(int(npc.target) - int(npc.yaw)))
			if diff > 90:
				npc.target = int(npc.yaw) + 80 + randi() % 60
			else:
				_move(wo, nxt)
			s = 30
		elif _wall(npc, wo, nxt):
			s = 30
			npc.target = int(npc.yaw) + 60 + randi() % 60
		else:
			_move(wo, nxt)
	npc.ai_state = s
	_tail(npc, wo, pp, turn_mode, shoot)


## Turning and shooting (1585:0BAF..10D6).
func _tail(npc: Dictionary, wo: WorldObj, pp: Vector3, turn_mode: int, shoot: bool) -> void:
	if not npc.engaged:
		turn_mode = 0
	if turn_mode == 1 or turn_mode == 2:
		# direction to the player from the 5° search (biased toward the axes), then random(10) - 5; away
		# from it when fleeing (1585:0BD1..0DDE). The fire gate below tests this jittered target.
		var t := aim_heading(wo.pos.x - pp.x, wo.pos.z - pp.z) + randi() % 10 - 5
		if turn_mode == 2:
			t += 180
		npc.target = t
	npc.target = posmod(int(npc.target), 360)
	if npc.engaged and int(npc.target) != int(npc.yaw):
		var diff := _wrap180(int(npc.target) - int(npc.yaw))
		var turn := diff if absi(diff) < TURN_RATE else (TURN_RATE if diff > 0 else -TURN_RATE)
		_remember(wo)
		npc.yaw = posmod(int(npc.yaw) + turn, 360)
		wo.m = WorldLoader.yaw_basis(npc.yaw)
	# the aim tolerance +0x25 is a signed byte (`cbw` at 1585:0EE8): a needle-doubled 64+ goes negative and
	# the NPC never fires again; no angle wrap in the test (1585:0EB0..0EEC)
	var tol := int(npc.aim_tolerance) & 0xFF
	if tol >= 128:
		tol -= 256
	if int(npc.cool) == 0 and shoot and absi(int(npc.yaw) - int(npc.target)) < tol \
			and int(npc.weapon_type) != 0 and Rooms.can_fire(wo, host.player_room):  # room gate (1585:0F13)
		if host.is_drawn(wo):  # the shot sound: sound 11 at 3000 Hz when the shooter is drawn (1585:0F4F..0F68)
			host.play_sound(11, wo, 3000)
		# the body's forward (matrix +0x1F / +0x2B) x 6 >> 14, floored (1585:0F70..0FBE)
		var step := CombatSystem.fixed_step(wo.forward(), SHOT_SPEED)
		var from := wo.pos + step
		from.y = -10.0  # shots start at y = -10 (1585:1062)
		combat.fire(from, step, int(npc.weapon_type), int(npc.weapon_damage), npc)
		npc.cool = int(GameState.params.get("npc_fire_cooldown", 30))


## Step along the body's forward (matrix +0x1F / +0x2B) at the NPC's speed (+0x27), floored:
## m * speed >> 14 (1585:074C..079D).
func _forward_step(npc: Dictionary, wo: WorldObj) -> Vector3:
	return CombatSystem.fixed_step(wo.forward(), int(npc.move_speed))


## The aim search (1585:0BD1..0DB4): R = |dx| + |dz| (the L1 distance, dx/dz = NPC - player); for every
## 5° step di in 0..355 the point (-R cos di, R sin di) (2.14 tables, `>> 14`) is compared with (dx, dz) by
## L1 distance, and the first strictly closest step wins; the heading is di + 90. The candidates lie on a
## circle of radius R >= the true distance, so the pick leans up to ~15° toward the nearest axis.
static func aim_heading(dx: float, dz: float) -> int:
	var ex := int(dx)
	var ez := int(dz)
	var r := absi(ex) + absi(ez)
	var best := 10000
	var best_di := 0
	for di in range(0, 360, 5):
		var c := int(roundf(cos(deg_to_rad(di)) * 16384.0))  # [0x12A6] table
		var s := int(roundf(sin(deg_to_rad(di)) * 16384.0))  # [0x1576] table
		var cx := (-(r * c)) >> 14
		var cz := (r * s) >> 14
		var score := absi(ex - cx) + absi(ez - cz)
		if score < best:
			best = score
			best_di = di
	return best_di + 90


## Wall test at the new point (1F65:12E0), which also raises zone_contact for the NPC's body.
func _wall(npc: Dictionary, wo: WorldObj, nxt: Vector3) -> bool:
	host.world.raise_zone_contact(host.vm, nxt, wo)
	if nxt.is_equal_approx(wo.pos):
		return false
	var dir := (nxt - wo.pos).normalized()
	return combat.blocked(wo.pos, nxt + dir * 25.0)


func _move(wo: WorldObj, nxt: Vector3) -> void:
	_remember(wo)
	wo.pos = Vector3(nxt.x, wo.pos.y, nxt.z)


## Suspends the path: disable the actor, save heading and orientation (1585:04EB..0578).
func _engage(npc: Dictionary, wo: WorldObj) -> void:
	host.actors.disable(wo)
	npc.yaw = _yaw_of(wo)
	npc.target = npc.yaw
	npc.saved_yaw = npc.yaw
	var b := wo.m
	npc.saved_m = [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z]
	npc.engaged = true


## Resumes the path at once, restoring the saved heading and orientation; the actor's wait counter and
## motion are untouched (1585:068A..0722).
func _release(npc: Dictionary, wo: WorldObj) -> void:
	host.actors.enable(wo)
	npc.engaged = false
	npc.yaw = int(npc.saved_yaw)
	npc.target = npc.yaw
	var s: Array = npc.saved_m
	if s.size() == 9:
		_remember(wo)
		wo.m = Basis(Vector3(s[0], s[1], s[2]), Vector3(s[3], s[4], s[5]), Vector3(s[6], s[7], s[8]))


func _remember(wo: WorldObj) -> void:
	if not _moving.has(wo):
		_moving[wo] = [wo.pos, wo.m.orthonormalized()]
