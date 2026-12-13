class_name AgeCombat
extends RefCounted
## AGE's combat and living things, ported from EMPIRE.EXE segment 2011 (Beings AI 2011:0000, thrown items
## 2011:0978 / 0F06, the damage formula 2011:105A, hits on the player 2011:1074, on creatures 2011:1261, on
## Beings 2011:1426, mines 2011:1859) and 055F:0007 (creatures), plus the player's fire (07B9:1D37 ->
## 1A7E:2305) and pick-up / throw (1A7E:2BBC, 07B9:1089). Pure logic in ORIGINAL units on the level's WorldObj
## records: no nodes; AgeGameplay ticks it every 70 ms and draws what it reports through the signals.
## reveng age/docs/gameplay_ge_age.md §4-5 has the overview; the details below are from the asm.
##
## Damage: max(0, amount x (power - protection)) (2011:105A); type -1 = a flat 2.
##   * player: amount, type and power from the attacker; protection = the screen level while combat dose is
##     left after the 1 dose every hit costs, else 0;
##   * Being (NPC, ids 31..60): power = 19 - screen for the player's shots, protection = its byte +0x1E;
##   * creature (ids 2..30): protection = its species byte +9.
## Weapon amounts: a weapon item's word +0x0C (`damage`); NPCs and creatures use the table [0x34DE + 2 type],
## filled at start-up with the damage of the last item of each type whose class is 1, 2, 11 or 12
## (116C:0562): 1 -> 2, 3 -> 2, 5 -> 6, 7 -> 500, 8 -> 1000, 9 -> 1, 12 -> 6, 13 -> 10.
##
## Records: `npcs` are the level's 38-byte NPC records as dictionaries (the level runtime's own list when the
## scripts run, so EXTERN 1 / 2 / 7 / 8 and the cache see the same data); `creatures` the 26-byte records built
## at load for every object with id 2..30 (1631:0232..04AB). Field names follow the export (hp, rt_bob +2,
## rt_sway +8, rt_dx32 / rt_dz32 = x / z * 256, rt_heading +0x14, sway_period +0x16, rt_freeze +0x17,
## rt_fire_count +0x18, rt_fire_delay +0x19, speed +0x1A, fire_period +0x1B, shot_param +0x1C, shot_type
## +0x1D, protection +0x1E, mode +0x22, held_item +0x23, rt_dormant +0x24).

signal player_hit(damage: int, kind: int, source: WorldObj)
signal npc_hit(rec: Dictionary, damage: int, kind: int)
signal creature_hit(rec: Dictionary, damage: int, kind: int)
signal killed(obj: WorldObj, kind: int)
signal windup(obj: WorldObj)
signal shot(source: WorldObj, kind: int)
signal mine_blast(obj: WorldObj)
signal message(text: String)
signal item_dropped(item: int, obj: WorldObj)
signal player_fired(item: int, kind: int, target: WorldObj)
## The item's own sound (record +4; 031F:0004(snd, 1, 0)): a tool's unit used (07B9:235B) and a shot fired
## (1A7E:263B, after the beams) and a tool used on an object (07B9:1F7E, use_on). Fidelity pass 2026-10-08:
## none was played.
signal tool_sound(item: int, snd: int)
## A turret shot (zone 300 + n, 0600:0E0A) left object `source`; `shot` is its projectile record (key "pos").
signal turret_fired(source: WorldObj, shot: Dictionary)
## A turret shot ended (hit, wall or out of time) at `at` (original units).
signal turret_shot_ended(shot: Dictionary, at: Vector3)

const NO_ITEM := 99
const PLAYER_ID := 1
## Event codes (format_level_dat.md §5): D(obj, kind), death 0x60 (grenade / mine) or 0x62; item events O(i, p).
const EV_DEATH_BLAST := 0x60
const EV_DEATH := 0x62
const O_PICKED := 1
const O_DROPPED := 2
const O_USED := 3
const ACT_TOUCH := 0x63
const ACT_TALK := 0x4D
## ALL strings.
const MSG_REFUSED := 2
const MSG_OUT_OF_RANGE := 3
const MSG_OUT_OF_REACH := 4
const MSG_NO_ENERGY := 5
const MSG_FULL := 21
const MSG_DAMAGED := 51
const MSG_ATTACKED := 52
const MSG_ACCEPTED := 54
## Params words (index = byte offset / 2).
const P_CREATURE_STOP := 1     # +0x02
const P_TALK_RANGE := 4        # +0x08
const P_REACH := 5             # +0x0A
const P_NPC_STOP := 6          # +0x0C
const P_FIRE_RANGE := 7        # +0x0E
const P_O2_PERIOD := 8         # +0x10
const P_SCREEN_DRAIN := 11     # +0x16
const P_WAKE := 12             # +0x18
const P_CAPACITY := 13         # +0x1A
const P_STUN := {1: 16, 2: 17, 4: 18, 9: 19, 10: 20}   # +0x20..+0x28 per damage type
const MINE_RANGE := 50
const THROW_STEP := 10         # units per tick (07B9:11A4)
const THROW_TTL := 6
const PROJECTILES_MAX := 10
## Turret zones (0600:0E0A..1049): the object's counter (instance +0xA = its SET_VAR byte) reloads to 8, the shot
## flies 5 units a tick along the object's heading for 30 ticks, as item 7 (the light laser: damage word +0xC,
## kind +5) with the power params byte +6; it hits the player within 30 on x / z (y <= 30), a Being within 40,
## and passes walls until its first free step (+0xE = 0x7F, 2011:0CAE..0CCA).
const TURRET_PERIOD := 8
const TURRET_STEP := 5
const TURRET_TTL := 30
const TURRET_ITEM := 7
const TURRET_PASS := 0x7F
var _shot_uid := 0
const WINDUP := 10             # ticks between the warning and the hit-scan shot
const NPC_SEARCH_MS := 500     # heading search period of Beings (2011:0029), creatures 400 (055F:004A)
const CREATURE_SEARCH_MS := 400
const TICK_MS := 70

var state: Object                 # AgeState
var stats: AgeStats
var selector: AgeSelector
var world: WorldLoader            # objects / zones of the level (the host's or a headless one)
var params: Array = []            # the level's 50 params words
var npcs: Array = []
var creatures: Array = []
var species := {}                 # object id -> species record
var projectiles: Array = []
## Item indexes of the level's mines (class 1, placeholder id 800..809, 116C:1D7D).
var mines: Array = []
var dmg_table := {}
## Event sink: the level's AGE event VM (hit / action / item_event), or null (events only recorded).
var vm: Object
## The level's behaviour actors (ActorSystem): a Being's path actors stop when it wakes or dies.
var actors: ActorSystem
## Every event raised, in order ([kind, key, code]) for the tests.
var events: Array = []
## Mover test: Callable(from: Vector3, to: Vector3, obj: WorldObj) -> bool (true = blocked); the default
## tests only the zones (AgeGameplay sets the real one: roads, solid objects).
var mover_blocked: Callable
## The "drawn" test of the original's sorted visible lists: Callable(obj) -> bool.
var drawn: Callable
## The view range (world header +0x28; the original's adaptive [0xD26]).
var view_range := 900
var player_index := -1
## Player stun [0x1B00]: ticks during which the FORMEC cannot move (07B9:0B15).
var player_stun := 0
## Death: [0x806] counts the "YOU'RE DEAD!" frames; while set nothing more hits the player.
var dead := false
## Debug "Alt" one-shot kills / free shots ([0x358C] + [0x1AA]).
var debug_alt := false
## Missile mode [0x1B2] (AgeMissile): the Beings and thrown items stand still (14D0:0257), shots are free
## (07B9:2016) and have no range limit (1A7E:23DF), a shot at the player's own FORMEC hits the player (1A7E:2A41).
var missile_mode := false
## Where the view is (the shot range test's origin, [0x2602]): the missile camera in missile mode; null = the
## player's object.
var view_pos = null
## The player's shots reach targets within SHOT_RANGE units of the view on every axis (1A7E:23E8..2415; none in
## missile mode).
const SHOT_RANGE := 180
## Sprite animation (the render hook 1631:3D2D): model name -> its slot-0 frame now (the hook rewrites the
## MODEL's frame, shared by every object of that model), object index -> the frame it was drawn with in the last
## pass. See anim_pass.
var model_frame0 := {}
var drawn_frame := {}
var anim_rng := RandomNumberGenerator.new()
var rng := RandomNumberGenerator.new()
var ticks := 0
var _npc_search_at := -100000
var _creature_search_at := -100000


# ------------------------------------------------------------------ setup

## Builds the level's combat state: `p_world` the level's WorldLoader, `level_data` its logic (params,
## entities, creature_species), `p_npcs` the runtime's NPC list (or null: own copies, dormant as at load).
func setup(p_state: Object, p_world: WorldLoader, level_data: Dictionary, p_npcs = null) -> void:
	state = p_state
	world = p_world
	stats = AgeStats.install(p_state)
	selector = AgeSelector.of(p_state)
	params = level_data.get("params", [])
	view_range = int(p_world.data.get("header", {}).get("view_range", 900)) if p_world and p_world.data else 900
	if p_npcs is Array:
		npcs = p_npcs
	else:
		npcs = []
		for e in level_data.get("entities", []):
			var n: Dictionary = e.duplicate(true)
			n["rt_dormant"] = 1                      # 1631:05C5
			if int(n.get("f1F", 0)) != 0:
				n["rt_fire_delay"] = 0
			npcs.append(n)
	for n in npcs:
		_init_npc(n)
	species.clear()
	for s in level_data.get("creature_species", []):
		species[int(s.id)] = s
	creatures.clear()
	if world:
		for wo in world.objects:
			if wo.id >= 2 and wo.id <= 30:
				creatures.append(_new_creature(wo))
	player_index = -1
	if world:
		for wo in world.objects:
			if wo.id == PLAYER_ID:
				player_index = wo.index
				break
	dmg_table = weapon_table(p_state)
	mines = []
	if state and world:
		for it in state.items:
			var wo := _obj(int(it.get("world_obj", -1)))
			if int(it.get("holder", 0)) == 1 and wo and wo.id >= 800 and wo.id <= 809:
				mines.append(int(it.index))
	projectiles.clear()
	if not mover_blocked.is_valid():
		mover_blocked = func(_a, b, o): return zone_blocks(b, o)
	if not drawn.is_valid():
		drawn = func(o): return default_drawn(o)


## [0x34DE + 2 type] (116C:0562): the damage of the last item of each type with class 1, 2, 11 or 12.
static func weapon_table(p_state: Object) -> Dictionary:
	var t := {}
	if p_state == null:
		return t
	var src: Array = p_state.all_data.get("items", []) if "all_data" in p_state else p_state.items
	for it in src:
		if int(it["class"]) in [1, 2, 11, 12]:
			t[int(it.kind)] = int(it.damage)
	return t


## 2011:105A: max(0, amount x (power - protection)).
static func damage(amount: int, power: int, protection: int) -> int:
	return maxi(0, amount * (power - protection))


func _p(i: int, def := 0) -> int:
	return int(params[i]) if i >= 0 and i < params.size() else def


func _obj(i: int) -> WorldObj:
	return world.objects[i] if world and i >= 0 and i < world.objects.size() else null


func player_obj() -> WorldObj:
	return _obj(player_index)


func player_pos() -> Vector3:
	var p := player_obj()
	return p.pos if p else Vector3.ZERO


static func _s8(v) -> int:
	var b := int(v) & 0xFF
	return b - 256 if b > 127 else b


func _rand(n: int) -> int:
	return rng.randi_range(0, n - 1) if n > 0 else 0


## Heading in degrees 0..359 of an orientation (original space): the direction of its forward axis (m.z).
static func heading_of(m: Basis) -> int:
	return posmod(roundi(rad_to_deg(atan2(m.z.x, m.z.z))), 360)


static func sin16(deg: int) -> int:
	return roundi(sin(deg_to_rad(deg)) * 16384.0)


static func cos16(deg: int) -> int:
	return roundi(cos(deg_to_rad(deg)) * 16384.0)


func _init_npc(n: Dictionary) -> void:
	var o := _obj(int(n.get("obj_index", -1)))
	if not n.has("rt_bob") or int(n.get("rt_bob", 0)) == 0:
		n["rt_bob"] = _rand(80) + 20                 # 1631:04B5
	for k in ["rt_sway", "rt_freeze", "rt_fire_count", "rt_heading"]:
		if not n.has(k):
			n[k] = 0
	if not n.has("rt_fire_delay"):
		n["rt_fire_delay"] = 0
	if o and (int(n.get("rt_dx32", 0)) == 0 and int(n.get("rt_dz32", 0)) == 0):
		n["rt_dx32"] = int(o.pos.x) * 256
		n["rt_dz32"] = int(o.pos.z) * 256


func _new_creature(wo: WorldObj) -> Dictionary:
	var sp: Dictionary = species.get(wo.id, {})
	return {"obj_index": wo.index, "id": wo.id, "hp": int(sp.get("hp", 0)), "rt_bob": _rand(80) + 20,
		"rt_wiggle": 0, "rt_hop": 0, "rt_sway": 0, "rt_dx32": int(wo.pos.x) * 256, "rt_dz32": int(wo.pos.z) * 256,
		"rt_heading": 0, "b16": _s8(sp.get("b03", 0)), "rt_freeze": 0, "rt_fire_count": 0, "rt_fire_delay": 0,
		"max_hp": int(sp.get("hp", 0))}


func npc_of(obj_index: int) -> Dictionary:
	for n in npcs:
		if int(n.get("obj_index", -1)) == obj_index:
			return n
	return {}


func creature_of(obj_index: int) -> Dictionary:
	for c in creatures:
		if int(c.obj_index) == obj_index:
			return c
	return {}


# ------------------------------------------------------------------ events

func _hit_event(key: int, kind: int) -> void:
	events.append(["D", key, kind])
	if vm and vm.has_method("hit"):
		vm.hit(key, kind)


func _action(key: int, code: int) -> void:
	events.append(["A", key, code])
	if vm and vm.has_method("action"):
		vm.action(key, code)


func _item_event(i: int, p: int) -> void:
	events.append(["O", i, p])
	if vm and vm.has_method("item_event"):
		vm.item_event(i, p)


## A(item object, code) for the selector's item switching on (0x54) / off (0x55); -1 = nothing.
func item_switch_event(i: int, code: int) -> void:
	if code < 0 or state == null:
		return
	var o := _obj(int(state.item(i).get("world_obj", -1)))
	if o:
		_action(-o.index, code)
	else:
		events.append(["A", 0, code])


func _msg(i: int, suffix := "") -> void:
	var t: String = state.global_message(i) if state and state.has_method("global_message") else ""
	message.emit(t + suffix)


# ------------------------------------------------------------------ damage routines

## 2011:1074: a hit on the player of `amount` (the weapon's damage), damage type `kind` (-1 = generic, a flat
## 2) and attacker `power`. Returns the damage done.
func hit_player(amount: int, kind: int, power: int, source: WorldObj = null) -> int:
	if dead:
		return 0
	var dmg := 2
	stats.raw_set(AgeStats.DOSE, stats.dose() - 1)   # every hit costs 1 combat dose first
	var prot := stats.screen() if stats.dose() != 0 else 0
	if kind != -1:
		dmg = damage(amount, power, prot)
	if dmg > 0:
		_hit_event(-player_index, kind)
	_msg(MSG_ATTACKED, str(dmg))
	stats.raw_set(AgeScriptStats.SURVIVAL, stats.survival() - dmg)
	if stats.survival() <= 0:
		_hit_event(-player_index, EV_DEATH_BLAST if kind in [7, 8] else EV_DEATH)
	stats.clamp_stats()
	if dmg != 0:
		if kind == 2 and power != 0:
			pass  # type 2 stuns only with power 0 (2011:1153), which never does damage
		elif P_STUN.has(kind):
			player_stun = _p(int(P_STUN[kind]))
	player_hit.emit(dmg, kind, source)
	return dmg


## 2011:1426: a hit on Being object `obj_index`. `from_player` = the player's shot (1A7E:2B1A): it slows the
## Being's retreat and wakes it. Returns the damage done (-1: no live Being there).
func hit_npc(obj_index: int, amount: int, kind: int, power: int, from_player := false) -> int:
	var n := npc_of(obj_index)
	if n.is_empty() or int(n.get("hp", 0)) == 0:
		return -1
	n["mode"] = 0                                   # hit = hostile
	var dmg := 2 if kind == -1 else damage(amount, power, int(n.get("protection", n.get("f1E", 0))) & 0xFF)
	_msg(MSG_DAMAGED, str(dmg))
	var o := _obj(obj_index)
	if o and drawn.call(o) and dmg != 0:
		_hit_event(-obj_index, kind)
	if dmg != 0:
		_stun(n, kind, power)
	if debug_alt:
		dmg = 999
	if int(n.hp) <= dmg:
		n["hp"] = 0
		_stop_actors(obj_index)
		_hit_event(-obj_index, EV_DEATH_BLAST if kind in [7, 8] else EV_DEATH)
		var held := int(n.get("held_item", NO_ITEM))
		if held != NO_ITEM and state:
			var it: Dictionary = state.item(held)
			if not it.is_empty():
				it["in_inventory"] = 0
				it["holder"] = int(it.holder) - 10 if int(it.holder) >= 10 else int(it.holder)
				it["level"] = state.level_code()
				var io := _obj(int(it.get("world_obj", -1)))
				if io == null and int(it.get("home_level", -1)) == state.level_code():
					it["world_obj"] = int(it.home_obj)
					io = _obj(int(it.home_obj))
				if io and o:
					io.hidden = false
					world.place(io, o.pos)
				state.item_changed.emit(held)
				item_dropped.emit(held, io)
			n["held_item"] = NO_ITEM
		if o:
			killed.emit(o, kind)
	else:
		n["hp"] = int(n.hp) - dmg
	if from_player:
		if int(n.get("sway_period", 0)) & 0xFF != 0:
			n["sway_period"] = (int(n.sway_period) - 1) & 0xFF
		if int(n.get("rt_dormant", 0)) == 0:
			n["rt_dormant"] = 2
	npc_hit.emit(n, dmg, kind)
	return dmg


## 2011:1261: a hit on creature object `obj_index`. Returns the damage done (-1: none alive there).
func hit_creature(obj_index: int, amount: int, kind: int, power: int) -> int:
	var c := creature_of(obj_index)
	if c.is_empty() or int(c.hp) == 0:
		return -1
	var sp: Dictionary = species.get(int(c.id), {})
	var dmg := 2 if kind == -1 else damage(amount, power, int(sp.get("b09_protection", 0)))
	_msg(MSG_DAMAGED, str(dmg))
	if dmg != 0:
		_hit_event(-obj_index, kind)
		_stun(c, kind, power)
	if int(c.hp) <= dmg:
		c["hp"] = 0
		_hit_event(-obj_index, EV_DEATH_BLAST if kind in [7, 8] else EV_DEATH)
		var o := _obj(obj_index)
		if o:
			killed.emit(o, kind)
	else:
		c["hp"] = int(c.hp) - dmg
	creature_hit.emit(c, dmg, kind)
	return dmg


## Paralysis of a Being / creature: the type's params time is ADDED to its freeze byte (type 2 only with power 0).
func _stun(rec: Dictionary, kind: int, power: int) -> void:
	if kind == 2 and power != 0:
		return
	if P_STUN.has(kind):
		rec["rt_freeze"] = (int(rec.get("rt_freeze", 0)) + _p(int(P_STUN[kind]))) & 0xFF


## The actors moving a Being stop (1DEE:1A21 command 2) and are switched off (+0x63 = 1) when it wakes or dies.
func _stop_actors(obj_index: int) -> void:
	var o := _obj(obj_index)
	if actors == null or o == null:
		return
	actors.stop(o)
	actors.disable(o)


# ------------------------------------------------------------------ mines

## 2011:1859: the first armed mine (object var 1..3, shown) within 50 units of (x, z) on both axes raises
## D(mine, 0x62) and returns [amount, power] (its item's damage and byte +9), else [].
func mine_at(p: Vector3) -> Array:
	for i in mines:
		var it: Dictionary = state.item(i)
		var o := _obj(int(it.get("world_obj", -1)))
		if o == null or o.hidden or o.in_store:
			continue
		var s := o.var_byte & 0x7F
		if s == 0 or s >= 4:
			continue
		if absf(o.pos.x - p.x) < MINE_RANGE and absf(o.pos.z - p.z) < MINE_RANGE:
			_hit_event(-o.index, EV_DEATH)
			mine_blast.emit(o)
			return [int(it.damage), int(it.get("f09", 19))]
	return []


## Mines against the player (main loop 14D0:07D5): 2011:1074(amount, 8, power).
func mines_vs_player() -> void:
	var m := mine_at(player_pos())
	if not m.is_empty():
		hit_player(int(m[0]), 8, int(m[1]))


# ------------------------------------------------------------------ the tick

## One 70 ms tick of the living things (14D0:0109 after the stats: Beings, thrown items, creatures).
func tick() -> void:
	ticks += 1
	if player_stun > 0:
		player_stun -= 1
	if not missile_mode:  # 14D0:0257: in missile mode the Beings and the thrown items are not run
		beings_tick()
		if not projectiles.is_empty():
			projectiles_tick()
	creatures_tick()


func default_drawn(o: WorldObj) -> bool:
	if o == null or o.hidden or o.in_store:
		return false
	var p := player_pos()
	return absf(o.pos.x - p.x) <= view_range and absf(o.pos.z - p.z) <= view_range


## Zones of the mover test (0600:10C5): inside a zone with id 1 = blocked, id 2 = free (no grid test); the event
## zones (100..199) raise Z(zone, -mover) (1631:30AB). Returns true when blocked by a zone.
func zone_blocks(p: Vector3, o: WorldObj) -> bool:
	return _zone_test(p, o) == 1


## 0: nothing, 1: blocked (zone id 1), 2: free (zone id 2, the grid is not tested).
func _zone_test(p: Vector3, o: WorldObj) -> int:
	if world == null:
		return 0
	for z in world.zones:
		var id := int(z.id)
		if id != 1 and id != 2 and not (id >= 100 and id < 200):
			continue
		if p.x < z.x1 or p.x > z.x2 or p.z < z.z1 or p.z > z.z2:
			continue
		if id == 1:
			return 1
		if id == 2:
			return 2
		events.append(["Z", id, -(o.index if o else 0)])
		if vm and vm.has_method("zone_contact"):
			vm.zone_contact(id, -(o.index if o else 0))
	return 0


## The original's heading search (2011:0304, 055F:026D): from (x, z) the heading 0, 5 .. 355 whose probe point
## at the current |dx| + |dz| distance lies closest (|dx| + |dz|) to the player; `keep` if none beats 10000.
func search_heading(x: int, z: int, keep: int) -> int:
	var p := player_pos()
	var px := int(p.x)
	var pz := int(p.z)
	var d := absi(px - x) + absi(pz - z)
	var best := 10000
	var h := keep
	for a in range(0, 360, 5):
		var tx := x + ((sin16(a) * d) >> 14)
		var tz := z + ((cos16(a) * d) >> 14)
		var e := absi(px - tx) + absi(pz - tz)
		if e < best:
			best = e
			h = a
	return h


## Turns object o toward heading `target` by at most 12 degrees (2011:044F; 324A:000C axis 1).
static func turn_toward(o: WorldObj, target: int) -> void:
	var cur := heading_of(o.m)
	if cur == target:
		return
	var diff := target - cur
	if diff >= 180:
		diff -= 360
	elif diff <= -180:
		diff += 360
	var step := diff if absi(diff) < 12 else (-12 if diff < 0 else 12)
	o.m = (WorldLoader.yaw_basis(step) * o.m).orthonormalized()


## The hover height (2011:014A / 055F:01F1): within 100 units (|dx| + |dz|) of the player y = d / 10 - 14
## (Y down: it rises toward the eye), else y = -5.
func hover_y(o: WorldObj) -> int:
	var p := player_pos()
	var d := absi(int(p.x) - int(o.pos.x)) + absi(int(p.z) - int(o.pos.z))
	return d / 10 - 14 if d < 100 else -5


## A mover's step (both passes of 2011:059D..081B / 055F:0607..0896): `fwd` along the object's forward axis,
## `lat` along its side axis (1/256 units); a pass that would end within `stop` of the player on both axes,
## or that the mover test blocks, cancels the whole step so far. Updates the record's 24.8 position and the
## object's x / z. Returns true when it moved.
func _move(o: WorldObj, rec: Dictionary, fwd: int, lat: int, stop: int) -> bool:
	var m02 := roundi(o.m.z.x * 16384.0)
	var m22 := roundi(o.m.z.z * 16384.0)
	var m00 := roundi(o.m.x.x * 16384.0)
	var m20 := roundi(o.m.x.z * 16384.0)
	var p := player_pos()
	var rx := int(rec.rt_dx32)
	var rz := int(rec.rt_dz32)
	var dx := (fwd * m02) >> 14
	var dz := (fwd * m22) >> 14
	var res := _pass(o, rx, rz, dx, dz, p, stop)
	dx = int(res[0]) + ((lat * m00) >> 14)
	dz = int(res[1]) + ((lat * m20) >> 14)
	res = _pass(o, rx, rz, dx, dz, p, stop)
	rec["rt_dx32"] = rx + int(res[0])
	rec["rt_dz32"] = rz + int(res[1])
	var nx: int = int(rec.rt_dx32) >> 8
	var nz: int = int(rec.rt_dz32) >> 8
	var moved := nx != int(o.pos.x) or nz != int(o.pos.z)
	o.pos = Vector3(nx, o.pos.y, nz)
	return moved


func _pass(o: WorldObj, rx: int, rz: int, dx: int, dz: int, p: Vector3, stop: int) -> Array:
	var nx := (rx + dx) >> 8
	var nz := (rz + dz) >> 8
	if absi(nx - int(p.x)) < stop and absi(nz - int(p.z)) < stop:
		return [0, 0]
	if mover_blocked.call(o.pos, Vector3(nx, o.pos.y, nz), o):
		return [0, 0]
	return [dx, dz]


## 2011:0000: every Being drawn this tick: mines under it, the freeze count-down, the hover height, waking
## (within params 0x18 of the player: its path actors stop and it takes over), the heading search every 500 ms
## and a turn of up to 12 degrees, then unless static (mode 2) the side sway (+-0.5 unit, 20..39 ticks each
## way) and the forward drive (speed x 64 / 256 a tick; with a positive retreat period +0x16 it backs off for
## 2 x period ticks, then drives 4..14 ticks), and if hostile (mode 0) within params 0x0E on both axes the
## fire count: at fire_period a 10-tick wind-up, then the hit-scan shot 2011:1074(table[type], type, power).
func beings_tick() -> void:
	var search := ticks * TICK_MS - _npc_search_at > NPC_SEARCH_MS
	if search:
		_npc_search_at = ticks * TICK_MS
	var p := player_pos()
	for n in npcs:
		var o := _obj(int(n.get("obj_index", -1)))
		if o == null or int(n.get("hp", 0)) == 0 or not drawn.call(o):
			continue
		var m := mine_at(o.pos)
		if not m.is_empty():
			hit_npc(o.index, int(m[0]), 8, int(m[1]))
			if int(n.get("hp", 0)) == 0:
				continue
		if o.hidden:
			continue
		if int(n.get("rt_freeze", 0)) != 0:
			n["rt_freeze"] = int(n.rt_freeze) - 1
			continue
		var adx := absi(int(p.x) - int(o.pos.x))
		var adz := absi(int(p.z) - int(o.pos.z))
		o.pos.y = hover_y(o)
		if int(n.get("rt_dormant", 0)) == 1:
			var wake := _p(P_WAKE, 1850)
			if adx < wake and adz < wake:
				_stop_actors(o.index)
				n["rt_dx32"] = int(o.pos.x) * 256
				n["rt_dz32"] = int(o.pos.z) * 256
				n["rt_dormant"] = 0
			o.sync()
			continue
		if search:
			n["rt_heading"] = search_heading(int(o.pos.x), int(o.pos.z), int(n.get("rt_heading", 0)))
		turn_toward(o, int(n.rt_heading))
		if int(n.get("mode", 0)) != 2:
			var lat := 0
			if int(n.rt_bob) > 0:
				lat = -0x80
				n["rt_bob"] = int(n.rt_bob) - 1
				if int(n.rt_bob) <= 0:
					n["rt_bob"] = -_rand(20) - 20
			else:
				lat = 0x80
				n["rt_bob"] = int(n.rt_bob) + 1
				if int(n.rt_bob) >= 0:
					n["rt_bob"] = _rand(20) + 20
			var fwd := 0
			var spd := _s8(n.get("speed", 0)) << 6
			if int(n.get("rt_sway", 0)) >= 0:
				fwd = spd
				n["rt_sway"] = int(n.get("rt_sway", 0)) - 1
				if int(n.rt_sway) < 0:
					n["rt_sway"] = -(_s8(n.get("sway_period", 0)) << 1)
			else:
				fwd = -spd
				n["rt_sway"] = int(n.rt_sway) + 1
				if int(n.rt_sway) >= 0:
					n["rt_sway"] = _rand(11) + 3
			_move(o, n, fwd, lat, _p(P_NPC_STOP, 12))
		o.sync()
		if int(n.get("mode", 0)) != 0:
			continue
		var rng_f := _p(P_FIRE_RANGE, 100)
		if adx >= rng_f or adz >= rng_f:
			continue
		n["rt_fire_count"] = (int(n.get("rt_fire_count", 0)) + 1) & 0xFF
		if int(n.rt_fire_count) == int(n.get("fire_period", 0)) & 0xFF:
			n["rt_fire_count"] = 0
			n["rt_fire_delay"] = WINDUP
			windup.emit(o)
		if int(n.get("rt_fire_delay", 0)) != 0:
			n["rt_fire_delay"] = int(n.rt_fire_delay) - 1
			if int(n.rt_fire_delay) == 0:
				var kind := int(n.get("shot_type", 0)) & 0xFF
				shot.emit(o, kind)
				hit_player(int(dmg_table.get(kind, 0)), kind, int(n.get("shot_param", 0)) & 0xFF, o)


## 055F:0007: every creature drawn this tick and within half the view range on both axes, alive and not frozen:
## the hover height, the heading search every 400 ms and the 12-degree turn, a hop for species with byte +0x0C
## (it lifts one unit; the hover height is set again every tick), the side sway (+-0.5 unit, 40..139 ticks) and
## a second wiggle of +-1 unit for species with byte +3, the forward drive (species speed +2), stopping within
## params 0x02 of the player, mines, and within params 0x0E the attack: every species +6 ticks, if the species
## is aggressive (+0x0A), a 10-tick wind-up then 2011:1074(table[+8], +8, +7).
func creatures_tick() -> void:
	var search := ticks * TICK_MS - _creature_search_at > CREATURE_SEARCH_MS
	if search:
		_creature_search_at = ticks * TICK_MS
	var half := view_range / 2
	var p := player_pos()
	for c in creatures:
		var o := _obj(int(c.obj_index))
		if o == null or not drawn.call(o):
			continue
		if absi(int(o.pos.x) - int(p.x)) > half or absi(int(o.pos.z) - int(p.z)) > half:
			continue
		if int(c.hp) == 0:
			continue
		if int(c.rt_freeze) != 0:
			c["rt_freeze"] = int(c.rt_freeze) - 1
			continue
		var sp: Dictionary = species.get(int(c.id), {})
		o.pos.y = hover_y(o)
		if search:
			c["rt_heading"] = search_heading(int(o.pos.x), int(o.pos.z), int(c.rt_heading))
		turn_toward(o, int(c.rt_heading))
		var y := int(o.pos.y)
		var hop := int(sp.get("b0C_anim", 0)) & 0xFF
		if hop != 0:
			if int(c.rt_hop) != 0:
				y -= 1
				if int(c.rt_hop) > y:
					c["rt_hop"] = 0
			else:
				y += 1
				if y > -5:
					c["rt_hop"] = -_rand(hop)
		var lat := 0
		if int(c.rt_bob) > 0:
			lat -= 0x80
			c["rt_bob"] = int(c.rt_bob) - 1
			if int(c.rt_bob) <= 0:
				c["rt_bob"] = -_rand(100) - 40
		else:
			lat += 0x80
			c["rt_bob"] = int(c.rt_bob) + 1
			if int(c.rt_bob) >= 0:
				c["rt_bob"] = _rand(100) + 40
		if int(c.b16) != 0:
			if int(c.rt_wiggle) > 0:
				lat -= 0x100
				c["rt_wiggle"] = int(c.rt_wiggle) - 1
				if int(c.rt_wiggle) < 0:
					c["rt_wiggle"] = -_rand(4) - 1
			else:
				lat += 0x100
				c["rt_wiggle"] = int(c.rt_wiggle) + 1
				if int(c.rt_wiggle) > 0:
					c["rt_wiggle"] = _rand(4)
		var fwd := 0
		var spd := _s8(sp.get("b02_speed", 0)) << 6
		if int(c.rt_sway) >= 0:
			fwd = spd
			c["rt_sway"] = int(c.rt_sway) - 1
			if int(c.rt_sway) < 0:
				c["rt_sway"] = -(int(c.b16) << 1)
		else:
			fwd = -spd
			c["rt_sway"] = int(c.rt_sway) + 1
			if int(c.rt_sway) >= 0:
				c["rt_sway"] = _rand(11) + 3
		o.pos.y = y
		_move(o, c, fwd, lat, _p(P_CREATURE_STOP, 7))
		o.sync()
		var mm := mine_at(o.pos)
		if not mm.is_empty():
			hit_creature(o.index, int(mm[0]), 8, int(mm[1]))
		var r := _p(P_FIRE_RANGE, 100)
		if absi(int(o.pos.x) - int(p.x)) >= r or absi(int(o.pos.z) - int(p.z)) >= r:
			continue
		c["rt_fire_count"] = (int(c.rt_fire_count) + 1) & 0xFF
		if int(c.rt_fire_count) == int(sp.get("b06_attack_period", 0)):
			c["rt_fire_count"] = 0
			if int(sp.get("b0A_aggressive", 0)) != 0:
				c["rt_fire_delay"] = WINDUP
				windup.emit(o)
		if int(c.rt_fire_delay) != 0:
			c["rt_fire_delay"] = int(c.rt_fire_delay) - 1
			if int(c.rt_fire_delay) == 0:
				var kind := int(sp.get("b08_attack_type", 0))
				shot.emit(o, kind)
				hit_player(int(dmg_table.get(kind, 0)), kind, int(sp.get("b07_attack_power", 0)), o)


## The animation state the render hook (1631:3D2D) writes into a Being's / creature's object var: the idle state
## (NPC +0x1F, species +0x0A) or the attack state during the wind-up (NPC +0x20, species +0x0B); 0 = none.
func anim_state(o: WorldObj) -> int:
	var n := npc_of(o.index)
	if not n.is_empty():
		if int(n.get("f1F", 0)) == 0:
			return 0
		return int(n.get("f20", 0)) if int(n.get("rt_fire_delay", 0)) != 0 else int(n.f1F)
	var c := creature_of(o.index)
	if not c.is_empty():
		var sp: Dictionary = species.get(int(c.id), {})
		if int(sp.get("b0A_aggressive", 0)) == 0:
			return 0
		return int(sp.get("b0B_anim", 0)) if int(c.rt_fire_delay) != 0 else int(sp.b0A_aggressive)
	return 0


## The sprite frames of the render hook 1631:3D2D, run for every sprite object drawn on a main-loop pass at least
## 100 ms after the last such pass ([0x85C], 14D0:0974..0991) and never in missile mode ([0x85D] = 0). The hook
## rewrites the MODEL's slot-0 frame (model +0x0A: the nearest distance slot), so every object of a model shares it
## and an object shows the frame the previous hook call left (the blit uses the frame read before the call):
##   * a Being (ids 31..60) whose record has an idle frame (+0x1F != 0): frozen (+0x17) -> idle; else idle, but
##     when the model shows the idle frame, 1 time in 10 (random(100) < 10) the frame before the attack frame
##     (+0x20 - 1); during the wind-up (+0x19 != 0) the attack frame +0x20, unless it is not hostile (mode +0x22
##     != 0): then idle and the wind-up is dropped (+0x19 = 0);
##   * a creature (ids 2..30) whose species has an idle frame (+0x0A != 0): frozen -> idle; else it alternates
##     every pass between idle and +0x0B - 1 (two-frame walk), and during the wind-up shows +0x0B.
## `objects` = the sprite objects drawn this pass, in draw order. Returns {object index: frame drawn}.
func anim_pass(objects: Array) -> Dictionary:
	drawn_frame = {}
	if missile_mode:
		return drawn_frame
	for wo in objects:
		var o: WorldObj = wo
		if o == null or o.model == null or not o.model.is_sprite():
			continue
		var key := o.model_name
		var cur := int(model_frame0.get(key, file_frame0(o)))
		drawn_frame[o.index] = cur
		var nxt := cur
		if o.id >= 31 and o.id <= 60:
			var n := npc_of(o.index)
			if n.is_empty() or int(n.get("f1F", 0)) == 0:
				continue
			var idle := _s8(n.f1F)
			var attack := _s8(n.get("f20", 0))
			if int(n.get("rt_freeze", 0)) != 0:
				nxt = idle
			else:
				nxt = attack - 1 if cur == idle and anim_rng.randi_range(0, 99) < 10 else idle
				if int(n.get("rt_fire_delay", 0)) != 0:
					nxt = attack
					if int(n.get("mode", 0)) != 0:
						nxt = idle
						n["rt_fire_delay"] = 0
		elif o.id >= 2 and o.id <= 30:
			var c := creature_of(o.index)
			var sp: Dictionary = species.get(int(c.get("id", o.id)), {})
			var idle := int(sp.get("b0A_aggressive", 0))
			if c.is_empty() or idle == 0:
				continue
			var attack := int(sp.get("b0B_anim", 0))
			if int(c.get("rt_freeze", 0)) != 0:
				nxt = idle
			else:
				nxt = attack - 1 if cur == idle else idle
				if int(c.get("rt_fire_delay", 0)) != 0:
					nxt = attack
		else:
			continue
		model_frame0[key] = nxt
	return drawn_frame


## The slot-0 frame a sprite model has in its file (model +0x0A), -1 if none.
static func file_frame0(o: WorldObj) -> int:
	if o == null or o.model == null:
		return -1
	var fr = o.model.sprite.get("frame", PackedInt32Array())
	return int(fr[0]) if fr.size() > 0 else -1


## Which picture the hook blits for a frame (1631:3FBF..40F5): frames params[0] <= f < params[0] + params[2]
## (params +0x00 / +0x04) are taken from the dashboard sheet 2OM, rect 0x3D - params[2] + (f - params[0]) with
## 0x3B / 0x3C drawn as 0x3A (the 2OM explosion frames); every other frame is the world sheet's rect f.
## Returns ["world" | "2OM", rect index]. (No Being / creature frame of the data falls in that range.)
static func sheet_frame(frame: int, p: Array) -> Array:
	var p0 := int(p[0]) if p.size() > 0 else 900
	var p4 := int(p[2]) if p.size() > 2 else 0
	if p0 <= frame and frame < p0 + p4:
		var r := frame - p0 + 0x3D - p4
		if r == 0x3B or r == 0x3C:
			r = 0x3A
		return ["2OM", r]
	return ["world", frame]


# ------------------------------------------------------------------ thrown items

## F10 / the throw button (07B9:1089): the selector's item leaves it (switched off first), O(item, 2), and flies
## from the player along the heading, 10 units a tick for 6 ticks (a projectile carrying no damage, item 0xFF);
## where it stops (a Being within 40, a wall, the end) its object is shown. Returns the flying object.
func throw_item(i: int, heading_deg: int) -> WorldObj:
	if state == null or i < 0:
		return null
	var it: Dictionary = state.item(i)
	if it.is_empty() or int(it.get("in_inventory", 0)) == 0:
		return null
	var res := selector.clear_selector() if selector.selector == i else [-1, -1]
	if int(res[0]) >= 0:
		item_switch_event(i, int(res[0]))
	_item_event(i, O_DROPPED)
	it["in_inventory"] = 0
	it["level"] = state.level_code()
	var o := _obj(int(it.get("world_obj", -1)))
	if o == null and int(it.get("home_level", -1)) == state.level_code():
		it["world_obj"] = int(it.home_obj)
		o = _obj(int(it.home_obj))
	state.item_changed.emit(i)
	if o == null:
		return null
	if projectiles.size() >= PROJECTILES_MAX:
		_drop_oldest()
	var p := player_pos()
	o.hidden = false
	o.var_byte = o.var_byte & 0x80
	world.place(o, Vector3(int(p.x), -1, int(p.z)))
	projectiles.append({"dx": (sin16(heading_deg) * THROW_STEP) >> 14, "dz": (cos16(heading_deg) * THROW_STEP) >> 14,
		"ttl": THROW_TTL, "item": i, "obj": o.index})
	return o


## 2011:0F06: with 10 in flight, the one with the least time left is dropped.
func _drop_oldest() -> void:
	var k := 0
	for j in projectiles.size():
		if int(projectiles[j].ttl) < int(projectiles[k].ttl):
			k = j
	_land(projectiles[k])
	projectiles.remove_at(k)


## The player is inside turret zone 300 + obj_index (the player's zone test, 0600:0E0A; AgeLevelRuntime raises
## it every tick while inside): a shown object counts its byte +0xA (= the SET_VAR byte, e.g. M1_00's
## "SET_VAR obj#117 100" holds the first shot ~7 s) down to 0, then reloads 8 and fires a shot from its position
## along its heading (object +0x18), 5 units a tick. The counter is not reset when the player leaves. Returns the
## shot or {}.
func turret(obj_index: int) -> Dictionary:
	var t := _obj(obj_index)
	if t == null or t.hidden or t.in_store:
		return {}
	if t.var_byte != 0:
		t.var_byte -= 1
		return {}
	t.var_byte = TURRET_PERIOD
	var h := heading_of(t.m)
	var it: Dictionary = state.item(TURRET_ITEM) if state and state.has_method("item") else {}
	_shot_uid += 1
	var pr := {"shot": true, "uid": _shot_uid, "dx": (sin16(h) * TURRET_STEP) >> 14, "dz": (cos16(h) * TURRET_STEP) >> 14,
		"ttl": TURRET_TTL, "pos": t.pos, "amount": int(it.get("damage", 2)), "kind": int(it.get("kind", 12)),
		"power": _p(3) & 0xFF, "pass": TURRET_PASS, "source": obj_index}
	projectiles.append(pr)
	turret_fired.emit(t, pr)
	if projectiles.size() >= PROJECTILES_MAX:   # 0600:103D: the 10th in flight drops the oldest (2011:0F06)
		_drop_oldest()
	return pr


## One tick of a turret shot (2011:0978 for a record whose item is not 0xFF). Returns false when it ends.
func _shot_tick(pr: Dictionary) -> bool:
	var at: Vector3 = pr.pos
	var to := Vector3(at.x + int(pr.dx), at.y, at.z + int(pr.dz))
	pr["ttl"] = int(pr.ttl) - 1
	if int(pr.ttl) > 0 and int(pr.pass) != 0:
		var p := player_pos()
		if absf(to.x - p.x) < 30 and absf(to.y - p.y) <= 30 and absf(to.z - p.z) < 30:
			pr["ttl"] = 0
			hit_player(int(pr.amount), int(pr.kind), int(pr.power), _obj(int(pr.source)))
	if int(pr.ttl) > 0:
		for n in npcs:
			var no := _obj(int(n.get("obj_index", -1)))
			if no and int(n.get("hp", 0)) != 0 and absf(no.pos.x - to.x) < 40 and absf(no.pos.y - to.y) <= 40 					and absf(no.pos.z - to.z) < 40:
				pr["ttl"] = 0
				hit_npc(no.index, int(pr.amount), int(pr.kind), int(pr.power))
				break
	if mover_blocked.call(at, to, null):
		if int(pr.pass) != TURRET_PASS:
			pr["ttl"] = 0
	elif int(pr.pass) == TURRET_PASS:
		pr["pass"] = TURRET_PASS - 1
	pr["pos"] = to
	return int(pr.ttl) > 0


## 2011:0978 for thrown items: move, stop on a Being within 40 (x, y, z) or a blocked step, show the item.
func projectiles_tick() -> void:
	var k := 0
	while k < projectiles.size():
		var pr: Dictionary = projectiles[k]
		if pr.get("shot", false):
			if _shot_tick(pr):
				k += 1
			else:
				projectiles.remove_at(k)
				turret_shot_ended.emit(pr, pr.pos)
			continue
		var o := _obj(int(pr.obj))
		if o == null:
			projectiles.remove_at(k)
			continue
		var to := Vector3(o.pos.x + int(pr.dx), o.pos.y, o.pos.z + int(pr.dz))
		pr["ttl"] = int(pr.ttl) - 1
		if int(pr.ttl) > 0:
			for n in npcs:
				var no := _obj(int(n.get("obj_index", -1)))
				if no and int(n.get("hp", 0)) != 0 and absf(no.pos.x - to.x) < 40 and absf(no.pos.y - to.y) <= 40 \
						and absf(no.pos.z - to.z) < 40:
					pr["ttl"] = 0
					break
		if mover_blocked.call(o.pos, to, o):
			pr["ttl"] = 0
		else:
			o.pos = to
		o.sync()
		if int(pr.ttl) <= 0:
			_land(pr)
			projectiles.remove_at(k)
			continue
		k += 1


func _land(pr: Dictionary) -> void:
	if pr.get("shot", false):
		turret_shot_ended.emit(pr, pr.pos)
		return
	var o := _obj(int(pr.obj))
	if o:
		o.hidden = false
		world.place(o, o.pos)
		item_dropped.emit(int(pr.item), o)


# ------------------------------------------------------------------ the player's actions

## The pick-up (1A7E:2BBC / 2F55): a placeholder of ids 800..809 whose var bit 0 is set can't be taken; else
## O(item, 1) and the item enters the inventory (to the selector when empty) unless the inventory is full
## (params 0x1A, "INVENTORY FULL"); its object is hidden. Returns true when taken.
func pick_up(i: int) -> bool:
	var it: Dictionary = state.item(i)
	var o := _obj(int(it.get("world_obj", -1)))
	if o and o.id >= 800 and o.id <= 809 and (o.var_byte & 1) != 0:
		return false
	_item_event(i, O_PICKED)
	if not selector.take(i, _p(P_CAPACITY, AgeSelector.CAPACITY)):
		_msg(MSG_FULL)
		return false
	if o:
		o.hidden = true
		o.sync()
	return true


## The item whose placeholder is object `obj_index` and lies here (not carried), -1 if none.
func item_of_object(obj_index: int) -> int:
	if state == null:
		return -1
	for it in state.items:
		if int(it.get("world_obj", -1)) == obj_index and int(it.get("in_inventory", 0)) == 0:
			return int(it.index)
	return -1


## Within reach (07B9:1E01..1F0B): on each axis |d| - size / 2 <= params 0x0A (`range`), size = the model's
## radius word.
func in_reach(o: WorldObj, range_word := P_REACH) -> bool:
	if o == null:
		return false
	var p := player_pos()
	var r := _p(range_word, 100)
	var half := (o.model.radius() if o.model else 0) / 2
	for k in 3:
		if absi(int(p[k]) - int(o.pos[k])) - half > r:
			return false
	return true


func is_being(o: WorldObj) -> bool:
	return o != null and o.id >= 31 and o.id <= 60


func is_creature(o: WorldObj) -> bool:
	return o != null and o.id >= 2 and o.id <= 30


## The player fires the selector's weapon at object `target` (-1 = nothing under the aim): only with the weapon
## armed ([0x813] = 2, F1 / the selector button; the original's two fire sites, 07B9:0749 steering / missile and
## 07B9:1FBF pointer mode, both test it: nothing is armed by a click, no cost, no beams, no sound; before
## 2026-10-13 the remake auto-armed here, "no weapon armed but I still shoot on click"); the cost (item +7) from
## the combat dose unless free (missile mode, debug Alt), "NO MORE COMBAT ENERGY!" when short, a mine is never
## fired (07B9:1FE6); then 1A7E:2305: a Being takes 2011:1426(damage, kind, 19 - screen), a creature 2011:1261,
## any other object D(obj, kind); a grenade is used up. O(item, 3). Returns true when a shot went off.
func fire(target: int) -> bool:
	var i := selector.selector
	if i < 0 or not selector.is_weapon(i) or selector.armed != 2:
		return false
	var it: Dictionary = state.item(i)
	var kind := int(it.kind)
	if kind == 8:
		return false
	var cost := int(it.charge)
	if cost > stats.dose():
		_msg(MSG_NO_ENERGY)
		return false
	if not debug_alt and not missile_mode:
		stats.raw_set(AgeStats.DOSE, stats.dose() - cost)
		stats.clamp_stats()
	var t := _obj(target)
	last_shot_in_range = t == null or in_shot_range(t)
	player_fired.emit(i, kind, t)
	if int(it.get("sound", 0)) != 0:
		tool_sound.emit(i, int(it.sound))
	if kind == 7:
		# the grenade is thrown and used up: out of the inventory, the selector emptied (1A7E:2554..259F)
		var r := selector.clear_selector()
		if int(r[0]) >= 0:
			item_switch_event(i, int(r[0]))
		it["in_inventory"] = 0
		it["level"] = -1
		state.item_changed.emit(i)
	if t and target == player_index and missile_mode:
		# 1A7E:2A41: the FORMEC is drawn (and can be aimed at) only in missile mode; with the weapon armed
		# ([0x813] = 2) the shot hits the player, 2011:1074(damage, type, item +9)
		if selector.armed == 2:
			hit_player(int(it.damage), kind, int(it.get("f09", 19)))
	elif t and target != player_index and last_shot_in_range:
		var amount := int(it.damage)
		if is_being(t):
			hit_npc(target, amount, kind, stats.weapon_power(), true)
		elif is_creature(t):
			hit_creature(target, amount, kind, stats.weapon_power())
		else:
			_hit_event(-target, kind)
	_item_event(i, O_USED)
	return true


## 0600:07F9..08EA: a mover's step is refused (result 2) when it ends within params 0x0C of a living, shown
## Being on both axes (strictly). Used for the player's own steps (AgePlayer.being_blocked).
func being_blocks(x: float, z: float) -> bool:
	var r := _p(P_NPC_STOP, 12)
	for n in npcs:
		if int(n.get("hp", 0)) == 0:
			continue
		var o := _obj(int(n.get("obj_index", -1)))
		if o == null or o.hidden or o.in_store:
			continue
		if absi(int(o.pos.x) - int(x)) < r and absi(int(o.pos.z) - int(z)) < r:
			return true
	return false


## Whether the last shot's target was within reach of the shot (a target out of range is neither hit nor sparked).
var last_shot_in_range := true


## 1A7E:23C7..2419: outside missile mode a shot reaches its target only within SHOT_RANGE units of the view on
## each axis (|dx|, |dy|, |dz| <= 180); beyond, nothing is hit and nothing is drawn at the target (the cost and
## O(item, 3) still happen).
func in_shot_range(t: WorldObj) -> bool:
	if missile_mode or t == null:
		return true
	var v: Vector3 = view_pos if view_pos is Vector3 else player_pos()
	return absf(t.pos.x - v.x) <= SHOT_RANGE and absf(t.pos.y - v.y) <= SHOT_RANGE and absf(t.pos.z - v.z) <= SHOT_RANGE


## F / a click with the tool on (07B9:1F2B): on a target within reach, O(item, 3) and A(target, item kind);
## out of reach "Object out of reach". Returns true when used.
func use_on(target: int) -> bool:
	var i := selector.selector
	var t := _obj(target)
	if i < 0 or t == null or selector.is_weapon(i):
		return false   # a weapon is never a tool: armed it is 2, and only [0x813] = 1 uses (07B9:1F2B)
	if not in_reach(t):
		_msg(MSG_OUT_OF_REACH)
		return false
	var ev := selector.arm_for_use()
	if ev >= 0:
		item_switch_event(i, ev)
	var snd := int(state.item(i).get("sound", 0))
	if snd != 0:
		tool_sound.emit(i, snd)   # 07B9:1F7E: the item's own sound first (fidelity pass 2026-10-08)
	_item_event(i, O_USED)
	_action(-target, int(state.item(i).kind))
	return true


## E / a click with nothing on (07B9:2092): an item's placeholder is picked up; out of reach "Object out of
## reach"; a Being -> communication (07B9:0096: refused by a hostile one, else A(being, 0x4D)); any other object
## A(obj, 0x63). Returns what happened: "pick", "full", "talk", "refused", "touch", "far" or "".
func interact(target: int) -> String:
	var t := _obj(target)
	if t == null:
		return ""
	var i := item_of_object(target)
	if i >= 0:
		return "pick" if pick_up(i) else "full"
	if not in_reach(t):
		_msg(MSG_OUT_OF_REACH)
		return "far"
	if is_being(t):
		var n := npc_of(target)
		if not n.is_empty() and not in_reach(t, P_TALK_RANGE):
			_msg(MSG_OUT_OF_RANGE)
			return "far"
		if not n.is_empty() and int(n.get("mode", 0)) == 0:
			message.emit(state.global_message(MSG_REFUSED).replace("%s", npc_name(n)))
			return "refused"
		_action(-target, ACT_TALK)
		return "talk"
	_action(-target, ACT_TOUCH)
	return "touch"


## The Being's name in the current language (its level string, +0x25).
func npc_name(n: Dictionary) -> String:
	var names: Dictionary = n.get("names", {})
	var l: String = AgeState._letter()
	return String(names.get(l, names.get("A", "")))


## The per-tick active tool (07B9:235B), for the selector's item switched on (state 1), by its kind: 2 oxygen
## +1, 4 combat dose +1, 12 survival +1 (each while it has units, item +7, and the stat is below its maximum,
## raising O(item, 3)); 5 Regul'Air moves the heat one step toward 10 for its cost in combat dose.
func tool_tick() -> void:
	var i := selector.selector
	if i < 0 or selector.armed != 1:
		return
	var it: Dictionary = state.item(i)
	var e0 := events.size()
	_tool_step(i, it)
	if events.size() != e0 and int(it.get("sound", 0)) != 0:
		tool_sound.emit(i, int(it.sound))


func _tool_step(i: int, it: Dictionary) -> void:
	match int(it.kind):
		2:
			if int(it.charge) != 0 and stats.oxygen() < AgeStats.OXYGEN_MAX:
				_item_event(i, O_USED)
				it["charge"] = int(it.charge) - 1
				stats.raw_set(AgeStats.OXYGEN, stats.oxygen() + 1)
				stats.clamp_stats()
		4:
			if int(it.charge) != 0 and stats.dose() < AgeStats.DOSE_MAX:
				_item_event(i, O_USED)
				it["charge"] = int(it.charge) - 1
				stats.raw_set(AgeStats.DOSE, stats.dose() + 1)
		12:
			if int(it.charge) != 0 and stats.survival() < AgeStats.SURVIVAL_MAX:
				_item_event(i, O_USED)
				it["charge"] = int(it.charge) - 1
				stats.raw_set(AgeScriptStats.SURVIVAL, stats.survival() + 1)
				stats.clamp_stats()
		5:
			var cost := int(it.charge)
			if cost < stats.dose() and stats.heat() != 10:
				_item_event(i, O_USED)
				stats.raw_set(AgeStats.HEAT, stats.heat() + (1 if stats.heat() < 10 else -1))
				stats.raw_set(AgeStats.DOSE, stats.dose() - cost)
				stats.clamp_stats()


# ------------------------------------------------------------------ cache

## The creature records and thrown items of this level (the original's SAVED.GAM keeps the creatures, n x 26).
func snapshot() -> Dictionary:
	return {"creatures": creatures.duplicate(true), "stun": player_stun}


func restore(d: Dictionary) -> void:
	var c: Array = d.get("creatures", [])
	if c.size() == creatures.size():
		creatures = c.duplicate(true)
	player_stun = int(d.get("stun", 0))
