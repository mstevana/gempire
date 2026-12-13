class_name AnimalSystem
extends Node
## Wildlife, a port of module 03A5 (reveng ge/docs/game_rules.md §6.2, format_monde_dat.md §7). Original units,
## 70 ms ticks. An animal = head + body + legs part models (table E). Head -> race (table G: mood,
## aggression, attack type), body -> armour row and legs -> speed (table F), variant -> gait.
##
## Manager (03A5:319C), every tick: cull visible adults beyond 2 (the farthest is killed), age +1 every
## 64 ticks, despawn beyond 600, one spawn attempt per free slot 0..4, then the AI: every tick for
## animals on screen, once per 20 ticks (round robin) for the others. Remake look only: a spawn that would be
## seen waits out of the original's rules until its point is out of sight (`pending`, `in_sight`).
## AI call (03A5:054D): paralysis, turn toward the heading (12°/call), gait movement, wall/player
## collision, steaks, "View" (turn + attack) and the inter-animal "In" rules (mate, flee, fight).
## Stats come from the spawn code (03A5:2695): accuracy, damage and a third stat are 2..12 each,
## HP = 6 x their sum; children take the per-field maximum of their parents (03A5:2948..29C8).
## Animals move and shoot along -X of their orientation (03A5:09CD, 1CE5): the head of the part models.

const TICK := 0.07
const SLOTS := 8                # runtime slots; only 0..4 spawn (03A5:36C5)
const SPAWN_SLOTS := 5
const MAX_ANIMALS := SLOTS
const ADULT_AGE := 10
const SPAWN_AGE := 30           # 03A5:26A4
const BREED_AGE := 90           # parents' age after mating
const AGE_PERIOD := 64          # ticks per year of age
const MATE_IMOB := 50
const MAX_ADULTS := 2           # more than 2 visible adults: the farthest is killed
const SPAWN_MIN := 37.0
const SPAWN_MAX := 600.0
const SPAWN_SPREAD := 563         # random(600 - 600>>4) + 37 (03A5:355C..3712)
const DESPAWN := 600.0
const BUMP_RANGE := 35.0        # player box (03A5:0F87)
const HIT_RANGE := CombatSystem.HIT_CREATURE
const STEAK_SLOTS := 20
const ANIMAL_KEY := 999
const SHOT_SPEED := CombatSystem.SPEED_ANIMAL
const ZIGZAG_SCALE := 0.3       # zig-zag gait displacement (remake choice, see _ai)
const TURN_RATE := 12          # degrees per AI call (03A5:04CE)
const ROUND_ROBIN := 20         # off-screen animals: one AI call per 20 ticks (03A5:34EB, 39F9)
const PROXY_INDEX := 1 << 20    # never matches a "-index" trigger key
const STEAK_FALLBACK_TICKS := 200  # dead animal with no death FX running: steak anyway

var host
var combat: CombatSystem
var animals: Array = []         # dicts, see _spawn_at
var steaks: Array = []          # {pos, thrown, node}
## Per-slot egg state, at most one entry per slot: the egg counter [0x21CE + 2·slot] and the slot's egg object
## [0x2200 + 4·slot] (OEUF): {slot, ticks, pos, shown, node}. The egg itself is the slot's animal (age 0, in
## `animals`); the counter runs inside that animal's AI call (03A5:0D49) and outlives it (a despawn or death
## leaves it, 03A5:368D; only the world init clears it, 3F62), as does the egg object, hidden only at hatching.
var eggs: Array = []
## AI calls from laying to hatching (the egg counter of its slot, 03A5:2295)
var egg_ticks := 10
## Test hook: false stops the random spawner (everything else unchanged).
var spawning := true
## Remake look only (user request 2026-10-03): a spawn that passed every original test but would appear in sight
## (`in_sight`) waits here, slot -> {at, v}, holding its slot, until its point is out of sight; then it is created
## exactly as rolled. The original's despawn test still drops it (beyond 600 on x or z). Not saved (transient).
var pending := {}
## How far a new animal still counts as "in sight" (metres; the Detail mesh fades out at 220 m, animal_art.gd).
const SIGHT_MAX := 220.0
const SIGHT_RADIUS := 1.6       # bounding sphere of a creature (m), centred SIGHT_CENTRE above the ground
const SIGHT_CENTRE := 0.8
var _variants: Array = []

const AnimalArt := preload("res://scripts/art/animal_art.gd")
var _races := {}
var _parts := {}
var _weights: Array = []        # [{zone_id, weight}] in table order
var _acc := 0.0
var _ticks := 0
var _rr := 0                    # [0x9E]
var _age_tog := 0               # [0x9C]
var _age_cnt := 0               # [0xA4]


func setup(p_host, p_combat: CombatSystem) -> void:
	host = p_host
	combat = p_combat
	var d: Dictionary = GameState.world_data
	_variants = d.get("animal_variants_e", [])
	for r in d.get("animal_races_g", []):
		_races[int(r.race_obj)] = r
	for p in d.get("animal_parts_f", []):
		_parts[int(p.part_obj)] = int(p.value)
	_weights = d.get("zone_weights", [])
	AnimalArt.prewarm(_variants)  # build every combination's mesh up front


# ------------------------------------------------------------------ geometry helpers

## Movement / shot direction for a yaw: -X column of yaw_basis(yaw) = (-cos, 0, sin).
static func dir_of(yaw: float) -> Vector3:
	return Vector3(-cos(deg_to_rad(yaw)), 0, sin(deg_to_rad(yaw)))


## The yaw whose direction points along d (xz).
static func yaw_to(d: Vector3) -> float:
	return rad_to_deg(atan2(d.z, -d.x))


static func _box(a: Vector3, b: Vector3, r: float) -> bool:
	return absf(a.x - b.x) < r and absf(a.y - b.y) < r and absf(a.z - b.z) < r


## The original's trig tables at DS:0x12A6 (cos) / DS:0x1576 (sin), x16384: int(16384 cos) except at
## the multiples of 30° where the stored value differs from the truncated one by 1 (dumped from EMPIRE.EXE).
const _TRIG_FIX := {30: Vector2i(14188, 8192), 60: Vector2i(8191, 14188), 120: Vector2i(-8192, 14188),
	150: Vector2i(-14188, 8191), 210: Vector2i(-14188, -8192), 240: Vector2i(-8191, -14188),
	300: Vector2i(8192, -14188), 330: Vector2i(14188, -8191)}


static func trig16(deg: int) -> Vector2i:
	deg = posmod(deg, 360)
	if _TRIG_FIX.has(deg):
		return _TRIG_FIX[deg]
	return Vector2i(int(16384.0 * cos(deg_to_rad(deg))), int(16384.0 * sin(deg_to_rad(deg))))


## The original's heading search: the angle (0..359 in `step`° steps, first minimum wins) whose point at
## `radius` from `from` along (-cos, sin) is nearest `to` in L1 (|dx| + |dz|). "SteakT" (03A5:158A..16E2,
## 5°) and "Turn" (1A84..1BD6, 3°) use the L1 distance as the radius and x - (c·r >> 14); the partner
## steering (03A5:0041, 10°) uses radius 5 and (-(c·5)) >> 14. -1 when no angle is nearer than 10000.
static func aim(from: Vector3, to: Vector3, step: int, radius: int, neg_first := false) -> int:
	var dx := floori(to.x) - floori(from.x)
	var dz := floori(to.z) - floori(from.z)
	var best := 10000
	var out := -1
	for si in range(0, 360, step):
		var t := trig16(si)
		var ox: int = ((-t.x * radius) >> 14) if neg_first else -((t.x * radius) >> 14)
		var oz: int = (t.y * radius) >> 14
		var l := absi(dx - ox) + absi(dz - oz)
		if l < best:
			best = l
			out = si
	return out


## The player's position in original units: x/z of the camera, y of the player body (pod, y = -10).
func _player_pos() -> Vector3:
	var p: Vector3 = WorldLoader.to_original(host.player.global_position)
	var body = host.player_obj() if host.has_method("player_obj") else null
	p.y = body.pos.y if body else -10.0
	return p


## "Drawn this frame" (the animal draw list [0x2330]/[0x234C]): present, within view range and in the
## camera's frustum.
func is_drawn(p: Vector3) -> bool:
	var view := float(ViewRange.current)  # [0x1280]
	var pp := _player_pos()
	if absf(p.x - pp.x) > view or absf(p.z - pp.z) > view:
		return false
	var cam: Camera3D = host.player.get_node_or_null("Camera3D")
	if cam == null or not cam.is_inside_tree():
		return true
	return cam.is_position_in_frustum(WorldLoader.to_godot(p) + Vector3(0, 1.0, 0))


# ------------------------------------------------------------------ spawning

func _free_slot(max_slot := SLOTS) -> int:
	var used := {}
	for a in animals:
		used[int(a.slot)] = true
	for s in pending:  # a deferred spawn holds its slot (the original's animal would be there)
		used[int(s)] = true
	for s in max_slot:
		if not used.has(s):
			return s
	return -1


## Occupied entries of the 8-byte slot array [0x21E2] (animals alive or dying; an egg is its slot's animal).
func _occupied_slots() -> int:
	var n := 0
	for s in SLOTS:
		if _slot_used(s):
			n += 1
	return n


func _slot_used(s: int) -> bool:
	return pending.has(s) or animals.any(func(a): return int(a.slot) == s)


## One spawn attempt for a free slot (03A5:36C5..392D): a random point 37..600 from the player on each
## axis; chance = sum of the weights of matching zones / number of weight entries (50 if none match).
func _try_spawn(slot: int) -> void:
	if _variants.is_empty() or _weights.is_empty():
		return
	var p := _player_pos()
	var off := Vector3(
		(SPAWN_MIN + randi() % SPAWN_SPREAD) * (1.0 if randi() % 10 < 5 else -1.0), 0,
		(SPAWN_MIN + randi() % SPAWN_SPREAD) * (1.0 if randi() % 10 < 5 else -1.0))
	var at := p + off
	at.y = 0.0  # 03A5:38EE: y = 0
	if randi() % 100 >= spawn_chance(at):
		return
	# spawn probe = the mover wall test (1F65:12E0), zone_contact included
	var probe := WorldObj.new()
	probe.index = PROXY_INDEX
	probe.id = ANIMAL_KEY
	probe.pos = at
	host.world.raise_zone_contact(host.vm, at, probe)
	if not _free(at):
		return
	spawn_or_defer(slot, at, _variants[randi() % _variants.size()])


## A spawn that passed the original's tests: created now, or (remake look, in sight) deferred in `pending`.
## Returns the animal, or {} when deferred.
func spawn_or_defer(slot: int, at: Vector3, v: Dictionary) -> Dictionary:
	if in_sight(at):
		pending[slot] = {"at": at, "v": v}
		return {}
	return _spawn_at(at, v, -1, slot)


## Remake look only: would a creature appearing at `at` (original units) be seen? Inside the camera's frustum
## (its bounding sphere), within SIGHT_MAX and with a free line of sight from the camera to its middle, top,
## feet or sides (walls, buildings and solid plants, the wall layer, hide it). The classic look keeps the
## original's spawn in view (false).
func in_sight(at: Vector3) -> bool:
	if ClassicModels.active or host == null or not host.is_inside_tree():
		return false
	var cam: Camera3D = host.get_viewport().get_camera_3d()
	if cam == null or not cam.is_inside_tree():
		return false
	var g := WorldLoader.to_godot(Vector3(at.x, 0.0, at.z))
	var c := g + Vector3(0, SIGHT_CENTRE, 0)
	var eye := cam.global_position
	if eye.distance_to(c) > SIGHT_MAX + SIGHT_RADIUS:
		return false
	for pl in cam.get_frustum():  # outward normals
		if (pl as Plane).distance_to(c) > SIGHT_RADIUS:
			return false
	var side := (c - eye).cross(Vector3.UP)
	side = side.normalized() * SIGHT_RADIUS * 0.7 if side.length() > 0.001 else Vector3.RIGHT
	var space: PhysicsDirectSpaceState3D = host.get_world_3d().direct_space_state
	for t in [c, g + Vector3(0, 0.15, 0), g + Vector3(0, SIGHT_CENTRE * 2.0, 0), c + side, c - side]:
		var q := PhysicsRayQueryParameters3D.create(eye, t, WorldLoader.WALL_LAYER)
		q.hit_back_faces = true
		if space.intersect_ray(q).is_empty():
			return true
	return false


func spawn_chance(at: Vector3) -> int:
	var sum := 0
	var matched := false
	for w in _weights:
		for z in host.world.zones:
			if int(z.id) == int(w.zone_id) and at.x >= z.x1 and at.x <= z.x2 and at.z >= z.z1 and at.z <= z.z2:
				sum += int(w.weight)
				matched = true
	return int(float(sum) / _weights.size()) if matched else 50


func _free(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 1.0
	q.shape = s
	q.collision_mask = WorldLoader.WALL_LAYER
	q.transform = Transform3D(Basis.IDENTITY, WorldLoader.to_godot(at) + Vector3(0, 1.3, 0))
	return host.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Random stats of a new animal (03A5:2695..26E4).
static func random_stats() -> Dictionary:
	return {"acc": randi() % 11 + 2, "third": randi() % 11 + 2, "dmg": randi() % 11 + 2}


## Creates an animal. `age` < 0 = a fresh spawn (age 30); `stats` = {acc, dmg, third} (random if empty).
func _spawn_at(at: Vector3, v: Dictionary, age := -1, slot := -1, stats := {}, speed := -1) -> Dictionary:
	if slot < 0:
		slot = _free_slot()
	var race: Dictionary = _races.get(int(v.part1_obj), {})
	var body := StaticBody3D.new()
	body.collision_layer = 1 | WorldLoader.CREATURE_LAYER | WorldLoader.PICK_LAYER
	# detailed creature (scripts/art/animal_art.gd): invisible merged blockout root + animated Detail child
	var mi: MeshInstance3D = AnimalArt.build(v)
	var merged: Model3D = mi.get_meta("model3d")
	body.add_child(mi)
	body.add_child(WorldLoader.creature_box_shape())  # 35-unit creature box (1F65:0B0A)
	host.add_child(body)

	var yaw := float(randi() % 360)
	var proxy := WorldObj.new()
	proxy.index = PROXY_INDEX
	proxy.id = ANIMAL_KEY
	proxy.model_name = "ANIMAL"
	proxy.model = merged
	proxy.root = body
	proxy.visual = mi
	proxy.pos = at
	proxy.m = WorldLoader.yaw_basis(yaw)
	proxy.init_pos = at
	proxy.solid = false
	proxy.sync()

	var st: Dictionary = stats if not stats.is_empty() else random_stats()
	var hp := (int(st.acc) + int(st.dmg) + int(st.third)) * 6
	var a := {
		"proxy": proxy, "slot": slot, "race": int(v.part1_obj), "hp": hp, "hp_max": hp,
		"acc": int(st.acc), "dmg": int(st.dmg), "third": int(st.third),
		"armour_row": _parts.get(int(v.part2_obj), 0), "gait": int(v.behaviour_mode),
		"speed": speed if speed >= 0 else _parts.get(int(v.part3_obj), 3),
		"mood": clampi(int(race.get("satiety", 10)), 0, 20),
		"aggression": clampi(int(race.get("aggressiveness", 0)), 0, 10),
		"attack": int(race.get("attack_kind", 0)),
		# the heading starts as the object's yaw (03A5:2AFD: +0x12 = object +0x17)
		"heading": yaw, "yaw": yaw, "cool": 0, "imob": 0, "paral": 0, "hop_up": false,
		"dead": false, "dead_ticks": 0, "prev": [at, proxy.m],
		"variant": v, "vidx": variant_index(v), "age": age if age >= 0 else SPAWN_AGE,
	}
	body.set_meta("animal", a)
	animals.append(a)
	_hatchling_scale(a)
	return a


## Index of a table-E entry (the slot byte +2, 03A5:2851), by identity; -1 if not from the table.
func variant_index(v: Dictionary) -> int:
	for i in _variants.size():
		if is_same(_variants[i], v):
			return i
	return -1


## Cosmetic: an animal younger than 10 is drawn scaled by (age + 1) / 10 around its origin (0A2F:1838..189D).
func _hatchling_scale(a: Dictionary) -> void:
	var vis = a.proxy.visual
	if vis is Node3D:
		vis.scale = Vector3.ONE * (float(int(a.age) + 1) / 10.0 if int(a.age) < ADULT_AGE else 1.0)


func _remove(a: Dictionary) -> void:
	a.proxy.root.queue_free()
	animals.erase(a)


# ------------------------------------------------------------------ damage

## Every occupied slot (corpses and eggs included) within 40 on x, y and z (<=) stops the shot, with no
## break: each animal in the box is hurt (1585:1676..1879); hurt() ignores corpses (hp 0, 1585:2345). An egg
## is its slot's animal (age 0, full hp), so it takes the damage and the paralysis like any other.
func projectile_hits(p: Dictionary) -> bool:
	var hit := false
	for a in animals:
		if p.shooter is Dictionary and p.shooter == a:
			continue
		if CombatSystem._box_le(p.pos, a.proxy.pos, HIT_RANGE):
			hit = true
			hurt(a, int(p.amount), int(p.dtype), false, int(p.get("sub", CombatSystem.PROJECTILE_SUB)))
	return hit


## Damage to an animal (1585:230E). by_player: first the race alarm (102F:1CB9..1E2C, see race_alarm),
## then, if the animal was alive, the damage and its own alarm (2a+1 capped 10 unless 11, mood -3 unless
## 20, wrapping +20 below 0, 1585:2446..2494).
func hurt(a: Dictionary, amount: int, dtype: int, by_player: bool, sub := 0) -> void:
	if by_player:
		race_alarm(a)
	if a.dead or int(a.hp) <= 0:
		return
	var d: int = combat.mult(int(a.armour_row), dtype) * amount
	if d != 0:
		host.vm.object_event(EventVM.Ev.HIT, a.proxy, dtype)
		if dtype != 2 or sub == 0:
			a.paral = int(a.paral) + combat.stun_ticks(dtype)
	if int(a.hp) > d:
		a.hp = int(a.hp) - d
	else:
		_kill(a, dtype)
	if by_player:
		if int(a.aggression) != 11:
			a.aggression = mini(2 * int(a.aggression) + 1, 10)
		if int(a.mood) != 20:
			a.mood = int(a.mood) - 3
		if int(a.mood) < 0:
			a.mood = int(a.mood) + 20


## The player's shot hitting an animal slot alarms every other occupied slot of the same table-E variant
## (slot byte +2; 102F:1CB9..1E2C), before the damage and with no life test, so corpses and eggs too:
## aggression ((a + 1) x 6) / 5 capped 10 unless it is 11; mood -1 unless 20, +20 when below 0.
func race_alarm(a: Dictionary) -> void:
	var vi := int(a.get("vidx", variant_index(a.variant)))
	for o in animals:  # eggs are their slots' animals, so they are alarmed too
		if not is_same(o, a) and int(o.get("vidx", variant_index(o.variant))) == vi:
			_alarm(o)


static func _alarm(r: Dictionary) -> void:
	if int(r.aggression) != 11:
		r.aggression = mini((int(r.aggression) + 1) * 6 / 5, 10)
	if int(r.mood) != 20:
		r.mood = int(r.mood) - 1
	if int(r.mood) < 0:
		r.mood = int(r.mood) + 20


## hp 0 and the death event D(animal, 0x62/0x60); its FX (bit 10) running out turns it into a steak.
func _kill(a: Dictionary, dtype := 0) -> void:
	a.hp = 0
	a.dead = true
	a.dead_ticks = 0
	a.proxy.root.collision_layer = 0  # a dead animal no longer blocks
	if a.proxy.visual.has_method("set_frozen"):
		a.proxy.visual.set_frozen(true)
	host.vm.object_event(EventVM.Ev.HIT, a.proxy, CombatSystem.EXPLODED if dtype in [7, 8] else CombatSystem.KILLED)


# ------------------------------------------------------------------ steaks

## A steak in the first free of the 20 steak slots; with all 20 taken, slot 0 is reused (07A4:23CD..23FA).
## `steaks` stays in slot order (the order the animals scan them, 03A5:11F0).
## `at_slot` >= 0 (SaveGame restoring a save) puts it in that slot, replacing any steak there.
func drop_steak(at: Vector3, thrown: bool, at_slot := -1) -> void:
	var slot := 0
	while slot < STEAK_SLOTS and steaks.any(func(s): return int(s.slot) == slot):
		slot += 1
	if at_slot >= 0 and at_slot < STEAK_SLOTS:
		slot = at_slot
		for old in steaks.filter(func(s): return int(s.slot) == slot):
			take_steak(old)
	elif slot == STEAK_SLOTS:
		slot = 0
		var old: Dictionary = steaks.pop_front()
		old.node.queue_free()
	var body := StaticBody3D.new()
	body.add_child(Model3D.instantiate("STEAK.3D"))
	var col := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.35
	col.shape = s
	col.position.y = 0.3
	body.add_child(col)
	body.collision_layer = WorldLoader.PICK_LAYER  # pickable, doesn't block
	body.position = WorldLoader.to_godot(at)
	var steak := {"pos": at, "thrown": thrown, "node": body, "slot": slot}
	body.set_meta("steak", steak)
	host.add_child(body)
	var i := 0
	while i < steaks.size() and int(steaks[i].slot) < slot:
		i += 1
	steaks.insert(i, steak)


func take_steak(steak: Dictionary) -> void:
	steak.node.queue_free()
	steaks.erase(steak)


# ------------------------------------------------------------------ tick

func _process(delta: float) -> void:
	if host == null or host.player == null:
		return
	_acc += delta
	while _acc >= TICK:
		_acc -= TICK
		for a in animals:
			a.proxy.sync()
			a.prev = [a.proxy.pos, a.proxy.m]
		tick()
	var t := _acc / TICK
	for a in animals:
		var cur_pos: Vector3 = a.proxy.pos
		var cur_m: Basis = a.proxy.m
		a.proxy.pos = a.prev[0].lerp(cur_pos, t)
		a.proxy.m = Basis(Quaternion(a.prev[1].orthonormalized()).slerp(Quaternion(cur_m.orthonormalized()), t))
		a.proxy.sync()
		a.proxy.pos = cur_pos
		a.proxy.m = cur_m


func tick() -> void:
	_ticks += 1
	var pp := _player_pos()
	_steak_from_dead()
	_cull(pp)
	_age_tog ^= 1
	_rr = (_rr + 1) % ROUND_ROBIN
	if _age_tog == 0:
		_age_cnt = (_age_cnt + 1) & 31
		if _age_cnt == 0:
			for a in animals:
				a.age = int(a.age) + 1
				if int(a.age) > 100:
					a.age = 20
				_hatchling_scale(a)
	for slot in SLOTS:
		# an egg is its slot's (age 0) animal and despawns the same way; the despawn only frees the slot and
		# hides the animal: the slot's egg counter and egg object stay (03A5:3579..36B4)
		for a in animals.filter(func(x): return int(x.slot) == slot):
			if absf(a.proxy.pos.x - pp.x) > DESPAWN or absf(a.proxy.pos.z - pp.z) > DESPAWN:
				_remove(a)
		if pending.has(slot):  # remake look: a deferred spawn (the despawn test above, then out of sight)
			var at: Vector3 = pending[slot].at
			if absf(at.x - pp.x) > DESPAWN or absf(at.z - pp.z) > DESPAWN:
				pending.erase(slot)
			elif not in_sight(at):
				var v: Dictionary = pending[slot].v
				pending.erase(slot)
				_spawn_at(at, v, -1, slot)
		if spawning and slot < SPAWN_SLOTS and not _slot_used(slot):
			_try_spawn(slot)
	for a in animals.duplicate():
		if not animals.has(a):
			continue
		if is_drawn(a.proxy.pos) or _rr == int(a.slot):
			_ai(a, pp)


## More than 2 visible adults: the farthest (|dx| + |dz|) is killed, which leaves a steak (03A5:3234).
func _cull(pp: Vector3) -> void:
	var live := animals.filter(func(a): return not a.dead and int(a.age) > ADULT_AGE and is_drawn(a.proxy.pos))
	while live.size() > MAX_ADULTS:
		var far: Dictionary = live[0]
		for a in live:
			if _l1(a.proxy.pos, pp) > _l1(far.proxy.pos, pp):
				far = a
		live.erase(far)
		_kill(far)


static func _l1(a: Vector3, b: Vector3) -> float:
	return absf(a.x - b.x) + absf(a.z - b.z)


## A dead animal becomes a steak when its death FX (bit 10) has run out (07A4:2375..2474).
func _steak_from_dead() -> void:
	for a in animals.duplicate():
		if not a.dead:
			continue
		a.dead_ticks = int(a.dead_ticks) + 1
		var fx_done: bool = (int(a.proxy.fx) & (1 << 10)) == 0 and (int(a.proxy.fx) & (1 << 11)) == 0
		if fx_done or a.proxy.hidden or int(a.dead_ticks) > STEAK_FALLBACK_TICKS:
			drop_steak(Vector3(a.proxy.pos.x, -1.0, a.proxy.pos.z), false)  # at y -1 (07A4:242F)
			_remove(a)


# ------------------------------------------------------------------ AI call (03A5:054D)

func _ai(a: Dictionary, pp: Vector3) -> void:
	a.ai_calls = int(a.get("ai_calls", 0)) + 1
	var o: WorldObj = a.proxy
	var view := float(ViewRange.current) + 100.0  # [0x1280] + 100 (03A5:0558)
	if absf(o.pos.x - pp.x) > view or absf(o.pos.z - pp.z) > view:
		return
	if host.has_method("in_field") and host.in_field(o.pos):
		return  # a subtype-6 tool's field: animals within 80 units skip their AI (03A5:06F7..08A5)
	if a.dead or int(a.hp) <= 0:
		return
	a.heading = fposmod(float(a.heading), 360.0)
	if int(a.paral) > 0:
		a.paral = int(a.paral) - 1
		return
	_turn(a)
	if int(a.cool) > 0:
		a.cool = int(a.cool) - 1
	if int(a.imob) > 0:
		a.imob = int(a.imob) - 1

	# gait (03A5:098A)
	var step := Vector3.ZERO
	match int(a.gait):
		0:  # wander: +-10° with p = 1/5 each
			var r := randi() % 5
			if r == 2:
				a.heading += 10.0
			elif r == 1:
				a.heading -= 10.0
			step = dir_of(a.yaw) * float(a.speed)
		1:  # zig-zag: the speed runs up to 25 and back, turning +-80° at each end
			if int(a.speed) & 1:
				a.speed = int(a.speed) + 2
				if int(a.speed) == 25:
					a.speed = int(a.speed) - 1
					a.heading += 80.0
			else:
				a.speed = int(a.speed) - 2
				if int(a.speed) <= 0:
					a.speed = int(a.speed) + 3
					a.heading -= 80.0
			# remake choice: the original surges to 25 units per call (~22 m/s at 70 ms, several times the
			# player's speed); same rhythm, scaled by ZIGZAG_SCALE
			step = dir_of(a.yaw) * float(a.speed) * ZIGZAG_SCALE
		2:  # hop: y 0 .. -20 and back
			if not a.hop_up:
				if o.pos.y > -20.0:
					step.y = floorf((-20.0 - o.pos.y) / 2.0) - 2.0
				else:
					a.hop_up = true
			if a.hop_up:
				if o.pos.y < 0.0:
					step.y = -(floorf((-20.0 - o.pos.y) / 2.0) - 2.0)
				else:
					o.pos.y = 0.0
					a.hop_up = false
			step += dir_of(a.yaw) * float(a.speed)
		3:  # straight line
			step = dir_of(a.yaw) * float(a.speed)
		4:  # still
			step = Vector3.ZERO
	if int(a.imob) != 0:
		step = Vector3.ZERO
	if int(a.age) < ADULT_AGE:
		step = Vector3(step.x * a.age / 10.0, 0.0, step.z * a.age / 10.0)
	_egg_step(a)  # the slot's egg counter (03A5:0D49..0E04); the rest of the call runs for an egg too
	var nxt: Vector3 = o.pos + step

	# "Coll": wall at the new point (the test also raises zone_contact)
	host.world.raise_zone_contact(host.vm, nxt, o)
	if step != Vector3.ZERO and combat.blocked(o.pos, nxt + Vector3(step.x, 0, step.z).normalized() * 25.0):
		a.imob = 10
		a.heading = float(a.yaw) + 90.0
		if int(a.mood) < 10:
			a.mood = mini(int(a.mood) + 5, 20)
		return
	# "CollJ": the player's 35 box on x, y and z (03A5:0EF0..10C5; no mood change)
	if _box(nxt, pp, BUMP_RANGE):
		a.heading = float(a.yaw) + 90.0
		a.imob = 10
		return
	o.pos = nxt
	if combat.mine_test(o.pos):  # mines only after a successful step (03A5:11B7..11E3)
		hurt(a, combat.mine_damage, 8, false)
	var cool := int(a.cool)

	# steaks: eat within reach, else walk to one within smell range, both boxes on x, y and z (03A5:11E6..171B)
	var eat := float(GameState.params.get("animal_contact_range", 25))
	var smell := float(GameState.params.get("animal_detect_range", 300))
	for s in steaks.duplicate():
		if _box(s.pos, o.pos, eat):
			take_steak(s)
			a.hp = mini(int(a.hp) + 5, int(a.hp_max))
			if is_drawn(o.pos):
				host.play_sound(9, null, 5500, 1, o.pos)  # eating: sound 9 at 5500 Hz (03A5:13AC..13C5)
			if s.thrown:  # "Steaking !": fed by the player
				if int(a.aggression) != 11:
					a.aggression = int(a.aggression) / 2
				a.mood = mini(int(a.mood) + 10, 20)
			return
		if _box(s.pos, o.pos, smell) and cool == 0:
			# "SteakT": 5° search on the L1 circle through the steak (03A5:14DE..16E2)
			var h := aim(o.pos, s.pos, 5, int(_l1(Vector3(floorf(s.pos.x), 0, floorf(s.pos.z)), Vector3(floorf(o.pos.x), 0, floorf(o.pos.z)))))
			if h >= 0:
				a.heading = float(h)
			return

	# "View": the player within the react range (x2 at mood 20) on x, y and z (03A5:1724..1818), cooldown over
	var react := float(GameState.params.get("animal_react_range", 180)) * (2.0 if int(a.mood) == 20 else 1.0)
	if cool == 0 and _box(o.pos, pp, react):
		if randi() % 10 < absi(int(a.mood) - 10):  # "Turn"
			# its cry, 1 in 20 when drawn and no sound is playing: sound 9 at 2680 Hz if aggression > 7,
			# sound 16 at 5425 Hz if < 3 (03A5:1967..19C8)
			if is_drawn(o.pos) and not host.sound_playing() and randi() % 20 == 1:
				if int(a.aggression) > 7:
					host.play_sound(9, null, 2680, 1, o.pos)
				elif int(a.aggression) < 3:
					host.play_sound(16, null, 5425, 1, o.pos)
			# 3° search on the L1 circle through the player (03A5:19D0..1BD6)
			var h := aim(o.pos, pp, 3, int(_l1(Vector3(floorf(pp.x), 0, floorf(pp.z)), Vector3(floorf(o.pos.x), 0, floorf(o.pos.z)))))
			if h >= 0:
				a.heading = float(h)
			if int(a.mood) < 10:
				a.heading += 180.0
			elif randi() % 10 > int(a.mood) - 10:
				a.imob = 10  # curious: stops and watches
			else:
				a.imob = 0
		# "Attak": only aggression (+0xE) != 0 is tested, not the attack type (03A5:1C4A..1C77; the fight in
		# "In" does test the type +0x10, 23E4); every race in the data has an attack type anyway
		if int(a.aggression) != 0 \
				and randi() % 81 < (int(a.aggression) - 1) * (int(a.aggression) - 1):
			a.cool = int(GameState.params.get("animal_state_timer", 30))
			_shoot(a)
		return
	_in_rules(a)


## Turns the body toward the heading, at most 12° per call (03A5:04CE).
func _turn(a: Dictionary) -> void:
	var diff := fposmod(float(a.heading) - float(a.yaw) + 180.0, 360.0) - 180.0
	if diff == 0.0:
		return
	a.yaw = fposmod(float(a.yaw) + (diff if absf(diff) < TURN_RATE else signf(diff) * TURN_RATE), 360.0)
	a.proxy.m = WorldLoader.yaw_basis(a.yaw)


## Shot along the animal's own orientation, jittered by its accuracy (03A5:000A, 1CB5..1E5C).
func _shoot(a: Dictionary) -> void:
	# attack cry when drawn, 6 in 10: sound 15 at the file's rate (03A5:1C88..1CAD "Attak", 2400..2431 fight)
	if is_drawn(a.proxy.pos) and randi() % 10 > 3:
		host.play_sound(15, null, 0, 1, a.proxy.pos)
	var k := (12 - int(a.acc)) * 1000
	var t := trig16(roundi(float(a.yaw)))
	var c := t.x
	var s := t.y
	if k > 0:
		c += randi() % (2 * k) - k
		s += randi() % (2 * k) - k
	# per-tick vector: -(c·5 >> 14), (s·5 >> 14), floored (03A5:1CEA..1D4F, 2455..24C1)
	var sp := int(SHOT_SPEED)
	var step := Vector3(-((c * sp) >> 14), 0, (s * sp) >> 14)
	if a.proxy.visual.has_method("attack"):
		a.proxy.visual.attack()  # head lunge
	# both the "Attak" and the fight shot start 2 steps ahead of the post-move position, 10 up (03A5:1DD2..1E0D,
	# 2544..257F; the position locals were advanced by the step at 03A5:1193..11B4)
	combat.fire(a.proxy.pos + step * 2.0 + Vector3(0, -10, 0), step, int(a.attack), int(a.dmg), a)


# ------------------------------------------------------------------ "In" (03A5:1E96..25FE)

func _race_of(a: Dictionary) -> int:
	return int(a.race)


## The occupied slots in slot order: animals alive or dead, eggs included (an egg is its slot's animal of
## age 0, 03A5:2943, so what the scan writes into it, flee heading and cooldown, sticks).
func _in_partners() -> Array:
	var out: Array = animals.duplicate()
	out.sort_custom(func(x, y): return int(x.slot) < int(y.slot))
	return out


func _in_rules(a: Dictionary) -> void:
	if int(a.cool) != 0:
		return
	var smell := float(GameState.params.get("animal_detect_range", 300))
	var reach := float(GameState.params.get("animal_contact_range", 25))
	var timer := int(GameState.params.get("animal_state_timer", 30))
	var o: WorldObj = a.proxy
	# partners are scanned in slot order 0..7 (03A5:1EA4..25F6): every other occupied slot of [0x21E2]
	# (03A5:1EAC), with no life test, so a dead animal still waiting for its steak (the slot frees at its FX
	# expiry, 07A4:23C8) and an egg (a slot animal of age 0, 03A5:2943) are partners too
	for b in _in_partners():
		if b == a:
			continue
		var bpos: Vector3 = b.proxy.pos
		if not _box(o.pos, bpos, smell):
			continue
		var mate := false
		var fight := false
		var aa := int(a.age)
		var ba := int(b.age)
		if _race_of(a) == _race_of(b):
			mate = aa > 20 and aa < 90 and ba > 20 and ba < 90
		elif (aa < 20 or aa > 80) and ba > 20:
			a.cool = timer   # a young or old animal flees from an adult of another race
			a.heading += 180.0
			return
		elif (ba < 20 or ba > 80) and aa > 20:
			b.cool = timer
			b.heading += 180.0
			return
		elif aa >= 20 and ba >= 20 and aa <= 80 and ba <= 80:
			if not randi() % 81 < (int(a.aggression) - 1) * (int(a.aggression) - 1):
				a.cool = timer
				a.heading += 180.0
				return
			if not randi() % 81 < (int(b.aggression) - 1) * (int(b.aggression) - 1):
				b.cool = timer
				b.heading += 180.0
				return
			a.imob = MATE_IMOB
			# a failed roll above means flee (03A5:2169 -> 20C5 / 2191); both passed: a cross-matched pair mates
			# only while fewer than 2 of the 8 slots [0x21E2] are occupied (eggs and dying animals included,
			# 03A5:21EC..2209), which both animals already are, so in practice they fight
			if int(a.attack) == int(b.armour_row) and int(b.attack) == int(a.armour_row) and _occupied_slots() < 2:
				mate = true
			else:
				fight = true
		else:
			continue
		if mate:
			if _box(o.pos, bpos, reach):
				var slot := _free_slot()
				if slot >= 0:
					b.cool = timer
					a.cool = timer
					_mate(a, b, slot)
			_steer(a, b)
			a.imob = randi() % 10
			return
		if fight and int(a.cool) == 0:
			# |heading - yaw| < 10 with no wrap (03A5:2385..23DC): a heading of 355 vs a yaw of 2 does not aim
			var diff := absf(float(a.heading) - float(a.yaw))
			if diff < 10.0 and int(a.attack) != 0:
				a.cool = timer
				_shoot(a)
				return
		_steer(a, b)
		return


## Steering toward a partner (03A5:0041): the 10° heading whose point 5 units ahead is nearest the partner
## in L1; `a` takes it unless its cooldown runs (03A5:022F), the partner takes it + 180° (faces `a`) unless
## its own cooldown runs (0258).
func _steer(a: Dictionary, b: Dictionary) -> void:
	var h := aim(a.proxy.pos, b.proxy.pos, 10, 5, true)
	if h < 0:
		return
	if int(a.cool) == 0:
		a.heading = float(h)
	if int(b.get("cool", 0)) == 0:
		b.heading = float(h + 180)


## Mating (03A5:2266..2348): an egg in a free slot, parents aged 90 and resting 50. The slot's egg counter is
## set before the child is made (2295), so it stays set when the parts don't combine (260E fails, 22AE) and
## the next animal spawned into that slot counts it down (silently: its egg object isn't shown).
func _mate(a: Dictionary, b: Dictionary, slot: int) -> void:
	var child := _mix(a.variant, b.variant)
	if child.is_empty():
		_egg_slot(slot).ticks = egg_ticks
		return
	# per-field maximum of the parents (03A5:2948..29C8: copy a, then take b's where larger)
	var stats := {"acc": maxi(int(a.acc), int(b.acc)), "dmg": maxi(int(a.dmg), int(b.dmg)),
		"third": maxi(int(a.third), int(b.third))}
	# speed: the parents' average (03A5:26EB..270A) is overwritten by the table-F value of the child's legs
	# (29F5..2A10), which _spawn_at uses for speed -1
	var mid: Vector3 = (a.proxy.pos + b.proxy.pos) / 2.0
	_lay_egg(Vector3(mid.x, 0.0, mid.z), child, stats, -1, slot)  # y 0 (03A5:28B7)
	for p in [a, b]:
		p.age = BREED_AGE
		p.imob = MATE_IMOB


## Child parts: each of head/body/legs from one parent or the other at random; the combination must
## exist in table E (03A5:27AA..2848).
func _mix(va: Dictionary, vb: Dictionary) -> Dictionary:
	var p1 := int(va.part1_obj) if randi() % 2 else int(vb.part1_obj)
	var p2 := int(va.part2_obj) if randi() % 2 else int(vb.part2_obj)
	var p3 := int(va.part3_obj) if randi() % 2 else int(vb.part3_obj)
	for v in _variants:
		if int(v.part1_obj) == p1 and int(v.part2_obj) == p2 and int(v.part3_obj) == p3:
			return v
	return {}


## Lays an egg: the child becomes the slot's animal at once, age 0 (drawn at 1/10 size, 03A5:2943, 0A2F:1838),
## the slot's egg counter is set (2295) and its egg object (OEUF) shown at the child's x/z, y 0 (22B9..2307).
## Returns the child (empty if the slot is taken). `speed` -1 = the table-F value of the child's legs.
func _lay_egg(at: Vector3, child: Dictionary, stats := {}, speed := -1, slot := -1) -> Dictionary:
	if slot < 0:
		slot = _free_slot()
	if slot < 0 or _slot_used(slot) or child.is_empty():
		return {}
	var c := _spawn_at(at, child, 0, slot, stats, speed)
	restore_egg(slot, egg_ticks, Vector3(at.x, 0.0, at.z), true)
	return c


## The slot's egg entry (counter and egg object), created empty (counter 0, no egg object) if missing.
func _egg_slot(slot: int) -> Dictionary:
	for e in eggs:
		if int(e.slot) == slot:
			return e
	var e := {"slot": slot, "ticks": 0, "pos": Vector3.ZERO, "shown": false, "node": null}
	eggs.append(e)
	return e


## Sets a slot's egg counter and egg object (laying, and SaveGame restoring a save).
func restore_egg(slot: int, ticks: int, pos: Vector3, shown: bool) -> void:
	var e := _egg_slot(slot)
	e.ticks = ticks
	e.pos = pos
	e.shown = shown
	if shown and not is_instance_valid(e.node):
		e.node = Model3D.instantiate("OEUF.3D")
		host.add_child(e.node)
	if is_instance_valid(e.node):
		e.node.position = WorldLoader.to_godot(pos)
		e.node.visible = shown
		if e.node.has_method("set_hatch"):
			e.node.set_hatch(ticks, egg_ticks)
	_drop_spent_egg(e)


## True while the animal's slot counter runs, i.e. the animal is still an egg.
func is_egg(a: Dictionary) -> bool:
	return eggs.any(func(e): return int(e.slot) == int(a.slot) and int(e.ticks) > 0)


func _remove_egg(e: Dictionary) -> void:
	if is_instance_valid(e.node):
		e.node.queue_free()
	eggs.erase(e)


## An entry with the counter at 0 and no egg object shown holds nothing the original keeps.
func _drop_spent_egg(e: Dictionary) -> void:
	if int(e.ticks) <= 0 and not e.shown:
		_remove_egg(e)


## The egg counter inside the slot animal's AI call (03A5:0D49..0E04), after the gait (an age-0 step is 0) and
## before the wall test, so the call's gates apply (view range + 100, the subtype-6 field, hp 0, paralysis) and
## the rest of the call (CollJ, mines, steaks, View, In) runs for the egg too. While the counter runs, the egg
## object ticks with sound 15 when drawn, pitch rising: (10 - n) x 300 + 3000 Hz, played twice (0D71..0D91);
## at 0 it hatches: sound 16 at 6700 Hz when drawn (0DBD..0DD6) and the egg object is hidden (0DE9).
func _egg_step(a: Dictionary) -> void:
	var e: Dictionary = {}
	for x in eggs:
		if int(x.slot) == int(a.slot) and int(x.ticks) > 0:
			e = x
	if e.is_empty():
		return
	var drawn: bool = e.shown and is_drawn(e.pos)
	if drawn:
		host.play_sound(15, null, (10 - int(e.ticks)) * 300 + 3000, 2, e.pos)
	e.ticks = int(e.ticks) - 1
	if is_instance_valid(e.node) and e.node.has_method("set_hatch"):
		e.node.set_hatch(int(e.ticks), egg_ticks)  # art: rocks, cracks
	if int(e.ticks) > 0:
		return
	if drawn:
		host.play_sound(16, null, 6700, 1, e.pos)
	e.shown = false
	_remove_egg(e)
