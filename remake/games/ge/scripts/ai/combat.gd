class_name CombatSystem
extends Node
## Projectiles, damage, mines and laser turrets (reveng ge/docs/game_rules.md §5, §10.4).
## Works in original units on a 70 ms tick, like the original (1585:113D, 1585:1D3F, 1585:1EC9, 1585:230E,
## 1585:249E, 1F65:0F42).
##
## There is no "laser fence shock" in the original (N14): fences are plain solid walls (bumping costs the
## usual 1 life per tick); params+06 is the turret laser damage.

const TICK := 0.07
const PROJ_TTL := 30           # 0x1E: range = speed * 30 (~150..180 units)
const MAX_PROJECTILES := 20
## Units per tick: NPC shots m*6>>14 (1585:0F70), animals *5 (03A5:1CEF), turrets *5 (1F65:0FFB).
const SPEED_NPC := 6
const SPEED_ANIMAL := 5.0
const SPEED_TURRET := 5
const HIT_PLAYER := 30.0       # box half-size on x and z (1585:1239..1305)
## NPCs: |dx| < 40, |dy| <= 40, |dz| < 40 (1585:14E7..1598); animal slots: <= 40 on all three axes
## (1585:1726..17B9)
const HIT_CREATURE := 40.0
const MINE_RANGE := 50.0
const MINE_DAMAGE := 5         # item +0xC of every shipped mine (fallback; the item's own param is used)
## Ray heights (m) for the flat wall test: the player's capsule span, laser-fence beams at 0.9375.
const BLOCK_HEIGHTS := [0.1, 0.4, Player.EYE_HEIGHT, 0.9375, 1.2]
const TURRET_PERIOD := 8
const TURRET_YAW := -34.0      # 1F65:0FCD `sub di, 0x22`
const PROJECTILE_SUB := 1      # projectiles carry needle sub-effect 1 (= none) (1585:1028, 03A5:1DB6)
const KILLED := 98
const EXPLODED := 96
## NPC and animal shot model by damage type (1585:1CCF, pointers loaded at 1E5D:03C6..04F4); types 8, 10,
## 12 and 13 fall back to AIGUIL. Turret shots use LAZER02R (1F65:1095).
const MODELS := {1: "FROID.3D", 2: "AIGUIL.3D", 3: "GAZ.3D", 4: "ARACH.3D", 5: "FUSIONP.3D", 6: "FLAMME.3D",
	7: "GRENADE.3D", 8: "AIGUIL.3D", 9: "ETOUR.3D", 10: "AIGUIL.3D", 11: "MISSIL.3D", 12: "AIGUIL.3D",
	13: "AIGUIL.3D", 14: "FUSIONP.3D"}
const TURRET_MODEL := "LAZER02R.3D"
## Thrown items (F2 eject, 07A4:0CB7): dtype 0xFF (harmless), 6 ticks at 10 units per tick, starting one
## step ahead at y = -1.
const THROWN := 0xFF
const THROW_TTL := 6
const THROW_SPEED := 10.0
const THROW_Y := -1.0
## The player's body height in original units (the FORMEC pod, object 99 at y = -10).
const PLAYER_Y := -10.0
## stun ticks per damage type (params +0x20..+0x28)
const STUN_PARAM := {1: "stun_time_spherogel", 2: "stun_time_needles", 4: "stun_time_arachnopistol",
	9: "stun_time_etourdisseur", 10: "stun_time_kind10"}

var host  # main.gd
var npc_ai: NpcAI
var animals: AnimalSystem
## {pos, prev, step (units per tick), ttl, dtype, amount, sub, shooter, turret_clear, node}
var projectiles: Array = []
var mines: Array[WorldObj] = []
var _mine_damage := {}         # mine WorldObj -> its item's +0xC (the blast damage [0x2D76])
## [0x2D76]: the damage of the last mine that went off (set by mine_test, 1585:25B9)
var mine_damage := MINE_DAMAGE
var _proj_obj: WorldObj        # stand-in "object" of projectiles for zone_contact events


func setup(p_host) -> void:
	host = p_host
	set_process(true)  # main ticks it (_env_tick); _process only draws (interpolate); set_process(false) pauses both (tests)
	# armed mines: class-1 items whose object has id 87 (1B7D mine list)
	for it in GameState.items:
		var w := int(it.world_obj)
		if int(it.holder) == 1 and w > 0 and w < host.world.objects.size() and host.world.objects[w].id == 87:
			mines.append(host.world.objects[w])
			_mine_damage[host.world.objects[w]] = int(it.get("param", MINE_DAMAGE))
	_proj_obj = WorldObj.new()
	_proj_obj.index = AnimalSystem.PROXY_INDEX
	_proj_obj.id = 0


func stun_ticks(dtype: int) -> int:
	return int(GameState.params.get(STUN_PARAM.get(dtype, ""), 0))


func mult(row: int, dtype: int) -> int:
	if dtype == -1:
		return 2
	var m: Array = GameState.damage_matrix
	if m.is_empty() or dtype < 1 or dtype > 14:
		return 1
	return int(m[clampi(row, 0, m.size() - 1)][dtype - 1])


## Per-tick displacement along a direction, as the original computes it: the 2.14 fixed-point direction
## (matrix +0x1F / +0x2B, or the sin/cos tables at [0x1576] / [0x12A6]) times the speed, shifted right by
## 14 (`0000:3738`, arithmetic, so floored): x = m02*speed >> 14, z = m22*speed >> 14 (NPC steps
## 1585:0764, NPC shots 1585:0F70, turret shots 1F65:1000). Flooring makes speed-6 shots fly 4.2..7.1 units
## per tick and up to ~12° off the heading (heading -10°: (-2, 5); +10°: (1, 5)).
static func fixed_step(dir: Vector3, speed: int) -> Vector3:
	var mx := int(roundf(dir.x * 16384.0))
	var mz := int(roundf(dir.z * 16384.0))
	return Vector3((mx * speed) >> 14, 0, (mz * speed) >> 14)


## fixed_step for a whole-degree heading through the sin/cos tables (engine convention: forward = (sin, cos)).
static func heading_step(heading_deg: float, speed: int) -> Vector3:
	var r := deg_to_rad(float(posmod(roundi(heading_deg), 360)))
	return fixed_step(Vector3(sin(r), 0, cos(r)), speed)


# ------------------------------------------------------------------ damage

## Damage to the player (1585:1D3F). `sub` = needle sub-effect (0 = stun). `from` (original units) = the
## source, for the HUD's damage-direction arcs (remake addition).
func hurt_player(amount: int, dtype: int, sub := 0, from = null) -> void:
	var stats: SurvivalStats = host.stats
	if stats._dead:
		return
	var row := 0
	if stats.armour_active and stats.shield > 0 and GameState.hand.armour >= 0:
		row = int(GameState.item(GameState.hand.armour).kind)
	# D(player, dtype) runs BEFORE the damage is applied, when the damage is not 0 (1585:1D92..1DA4)
	var body: WorldObj = host.player_obj()
	var d_pre := mult(row if stats.armour_active and stats.shield > 0 else 0, dtype) * amount
	if d_pre != 0 and body:
		host.vm.object_event(EventVM.Ev.HIT, body, dtype)  # scripted side effects: temp/oxygen, screen FX
	# the life this hit leaves, tested before the stat update (so before the unlimited-life cheat's reset)
	var d_now := mult(row if stats.armour_active and stats.shield > 0 else 0, dtype) * amount
	var life_after: int = stats.life - (maxi(d_now - stats.shield, 0) if stats.armour_active else d_now)
	var d := stats.hurt(amount, dtype, GameState.damage_matrix, row)
	# D(player, 98) only from here, when the hit leaves life <= 0 (1585:1DD0..1DE1); other deaths (crush,
	# suffocation, hazard plates, STAT ops) raise none (main._on_died)
	if life_after <= 0 and body:
		host.vm.object_event(EventVM.Ev.HIT, body, KILLED)
	# the stun is SET, and only when the hit did damage (armour that zeroes it blocks the stun too)
	if d > 0 and (dtype != 2 or sub == 0) and STUN_PARAM.has(dtype):
		stats.stun_ticks = stun_ticks(dtype)
	host.hud.flash_damage(from, amount)
	if host.has_method("hit_freeze"):
		host.hit_freeze()  # every hit, zero damage too: 6 retraces of picture shake with the game stopped (1585:1E4A)


## Damage to a human NPC (1585:1EC9). Returns true if it died.
## `sub` = needle sub-effect of the weapon item (+0xC): 0 stun, 1 none, 2 forget talks, 3 A-1, 4 aim x2.
## `alarm` = the player fired it (A and P double); projectile and mine hits pass false.
func hurt_npc(npc: Dictionary, amount: int, dtype: int, sub := 0, alarm := true) -> bool:
	if int(npc.hp) <= 0:
		return false
	var wo: WorldObj = host.world.objects[int(npc.obj_index)]
	var m := mult(int(npc.armour_class), dtype)
	if m != 0:
		# the hit event and cry only when the NPC was drawn (2851:0007) and mult != 0 (1585:1F53..1F80)
		if host.is_drawn(wo):
			host.vm.object_event(EventVM.Ev.HIT, wo, dtype)
			host.play_sound(3, wo, 4500)  # hit cry: sound 3 at 4500 Hz (1585:1F80)
		if dtype == 2:
			match sub:
				0: npc_ai.add_stun(npc, stun_ticks(2))
				2: npc.talk_count = 0
				3: npc.A = maxi(int(npc.A) - 1, 0)
				4: npc.aim_tolerance = (int(npc.aim_tolerance) * 2) & 0xFF  # `shl al, 1` on the byte (1585:1FD7)
		elif STUN_PARAM.has(dtype):
			npc_ai.add_stun(npc, stun_ticks(dtype))
	var d := m * amount
	var died := false
	if int(npc.hp) > d:
		npc.hp = int(npc.hp) - d
	else:
		# death (1585:2047..2269): path disabled, death event, THEN the id is cleared and the item drops
		if dtype not in [7, 8] and host.is_drawn(wo):
			host.play_sound(3, wo, 3500)  # death cry: sound 3 at 3500 Hz, not for explosions (1585:2047..206D)
		npc.hp = 0
		npc_ai.on_death(npc)
		host.vm.object_event(EventVM.Ev.HIT, wo, EXPLODED if dtype in [7, 8] else KILLED)
		npc_ai.after_death(npc)
		died = true
	if alarm:  # A <<= 1, P <<= 1, clamped (1585:22DB)
		npc.A = clampi(int(npc.A) * 2, 0, 10)
		npc.P = clampi(int(npc.P) * 2, 0, 10)
	return died


# ------------------------------------------------------------------ projectiles

## Spawns a projectile moving `step` units per tick. shooter: npc dict, animal dict or "turret".
## An NPC whose art pod has a weapon turret (formec_pod.gd muzzle_point) shoots from the turret's muzzle on
## screen: the shot's visual starts there and joins its logical path over MUZZLE_TICKS ticks (only the drawn
## node moves; position, hits and walls use the original path).
func fire(from: Vector3, step: Vector3, dtype: int, amount: int, shooter, sub := PROJECTILE_SUB) -> void:
	var turret: bool = shooter is String and shooter == "turret"
	var p := {"pos": from, "prev": from, "step": step, "ttl": PROJ_TTL, "dtype": dtype, "amount": amount,
		"sub": sub, "shooter": shooter, "turret_clear": not turret}
	var muzzle: Variant = _muzzle(shooter)
	if muzzle != null:
		p.muzzle = muzzle
	_spawn(p, Model3D.instantiate(TURRET_MODEL if turret else MODELS.get(dtype, "AIGUIL.3D")))
	# remake look: the shot's trail / glow / light and a muzzle flash (ShotFX; nothing in the classic look)
	if projectiles.has(p) and host and host.is_inside_tree() and not bool(host.get("classic_look")):
		var fam := ShotFX.family(dtype, shooter)
		var fx := ShotFX.of(host)
		fx.track(p.node, fam)
		fx.muzzle((muzzle as Vector3) if muzzle != null else (p.node as Node3D).position, fam)


const MUZZLE_TICKS := 3


## World-space muzzle of an NPC shooter's drawn turret, or null (classic look, blockout, animals, turrets).
func _muzzle(shooter) -> Variant:
	if not (shooter is Dictionary) or host == null or host.get("world") == null:
		return null
	var idx := int(shooter.get("obj_index", -1))
	var objs: Array = host.world.objects
	if idx < 0 or idx >= objs.size():
		return null
	var v = objs[idx].visual
	if v == null or not is_instance_valid(v) or not v.is_inside_tree() or not v.has_method("muzzle_point"):
		return null
	return v.muzzle_point()


## A thrown player item (F2 eject, 07A4:0D72..0FA9): a harmless projectile (dtype 0xFF, shooter 0, so the
## player box is never tested) carrying the item's own model for 6 ticks. `wo` is the item's world object,
## hidden during the flight (null for meat that has none: it lands as a steak). `tracer` is instance flag
## 0x4000: the first NPC or animal it meets is tagged and the item is used up (1585:15AA..15FD, 17CB..17FD).
func throw_item(item_index: int, wo: WorldObj, from: Vector3, step: Vector3, tracer: bool) -> void:
	_spawn({"pos": from, "prev": from, "step": step, "ttl": THROW_TTL, "dtype": THROWN, "amount": 0,
		"sub": PROJECTILE_SUB, "shooter": "thrown", "turret_clear": true, "item": item_index, "wo": wo,
		"tracer": tracer}, Model3D.instantiate(wo.model_name if wo else "STEAK.3D"))


func _spawn(p: Dictionary, node: Node3D) -> void:
	host.add_child(node)
	p.node = node
	_place(p)
	projectiles.append(p)
	if projectiles.size() >= MAX_PROJECTILES:
		# the 20th shot fills the pool: the shot with the lowest TTL (the first of equals) is dropped at once
		# and the last one moves into its slot (1585:1B63..1BF3, after every spawner: NPCs 1585:10CA, turrets
		# 1F65:1169, animals 03A5:1E55, throws 07A4:0FC2), so at most 19 fly between spawns.
		# A thrown item dropped this way lands where it is (the original would lose it).
		var low := 0
		for i in projectiles.size():
			if int(projectiles[i].ttl) < int(projectiles[low].ttl):
				low = i
		var victim: Dictionary = projectiles[low]
		projectiles[low] = projectiles.back()
		projectiles.pop_back()
		_end(victim)


func _place(p: Dictionary) -> void:
	var n: Node3D = p.node
	if int(p.dtype) == THROWN:
		n.position = WorldLoader.to_godot(p.pos)  # the item itself, at y = -1: it slides along the ground
		_keep_drawn(p, n)
		return
	n.position = WorldLoader.to_godot(p.pos) + Vector3(0, SHOT_Y, 0)
	var g := WorldLoader.to_godot(p.pos + p.step) + Vector3(0, 1.2, 0)
	if g.distance_to(n.position) > 0.001:
		n.look_at(g, Vector3.UP)
	if p.has("muzzle"):  # drawn from the shooter's turret muzzle, joining the path over MUZZLE_TICKS
		if not p.has("vis_k"):
			p.vis_off = (p.muzzle as Vector3) - n.position
			p.vis_k = MUZZLE_TICKS
		if int(p.vis_k) > 0:
			n.position += (p.vis_off as Vector3) * (float(p.vis_k) / MUZZLE_TICKS)
			p.vis_k = int(p.vis_k) - 1
	_keep_drawn(p, n)


## The drawn model's last two tick placements (the remake look draws it between them, interpolate()).
func _keep_drawn(p: Dictionary, n: Node3D) -> void:
	p.vis_from = p.get("vis_to", n.position)
	p.vis_to = n.position
	p.vis_basis = n.basis


## One tick of every projectile (1585:113D): move and count down; while it still has time left, the player
## box (30; never for thrown items, shooter 0), then the NPC boxes and the animal boxes (40), all on x, y and
## z; then the wall test at the new point (1F65:12E0, which also raises zone_contact). A thrown item hitting
## a creature does no damage: it just stops there (or tags it, if it is a Traceur).
func _step_projectiles() -> void:
	var player_pos: Vector3 = WorldLoader.to_original(host.player.global_position)
	player_pos.y = PLAYER_Y
	tick_count += 1
	var acc = host.get("_tick_acc") if host else null
	_tick_rest = float(acc) if acc != null else 0.0
	for p in projectiles.duplicate():
		if not projectiles.has(p):
			continue
		var thrown := int(p.dtype) == THROWN
		p.prev = p.pos
		p.pos += p.step
		p.ttl -= 1
		if host.has_method("in_field") and host.in_field(p.pos):
			p.ttl = 0  # a subtype-6 tool's field ends projectiles within 80 units (1585:122F..1308)
		var struck := false  # it hit a creature (remake: a grenade bursts there, ExplosionFX)
		var how := "air"  # what ended it (only the remake look's impact uses it)
		if p.ttl > 0 and not thrown and _box(p.pos, player_pos, HIT_PLAYER):
			p.ttl = 0
			struck = true
			how = "player"
			hurt_player(int(p.amount), int(p.dtype), int(p.sub), p.pos - p.step * 4.0)  # back along its path
		if p.ttl > 0:
			# no break: one shot hits (or tags) every living NPC in its box (1585:143B..165F)
			for npc in GameState.npc_table:
				if int(npc.hp) <= 0 or (p.shooter is Dictionary and p.shooter == npc):
					continue
				var wo: WorldObj = host.world.objects[int(npc.obj_index)]
				if _box(p.pos, wo.pos, HIT_CREATURE):
					p.ttl = 0
					if not thrown:
						struck = true
						how = "creature"
						hurt_npc(npc, int(p.amount), int(p.dtype), int(p.sub), false)
					elif p.tracer:
						npc["traced"] = true
						p.used = true
		# the animal slots only if no NPC stopped it (1585:1664); every occupied slot, corpses and eggs
		# included, <= 40 on all axes, and again no break (1585:1676..1879)
		if p.ttl > 0 and animals:
			if not thrown:
				if animals.projectile_hits(p):
					p.ttl = 0
					struck = true
					how = "creature"
			else:
				for a in animals.animals:  # eggs included: an egg is its slot's animal
					if _box_le(p.pos, a.proxy.pos, HIT_CREATURE):
						p.ttl = 0
						if p.tracer:
							a["traced"] = true
							p.used = true
		var wall := _wall(p)
		if wall and p.turret_clear:
			p.ttl = 0
			if how == "air":
				how = "wall"
		elif not wall:
			p.turret_clear = true  # turret shots ignore walls until their first free step (1585:18A0)
		if p.ttl <= 0:
			if struck and int(p.dtype) == 7:
				ExplosionFX.blast(host, WorldLoader.to_godot(p.pos), ExplosionFX.GRENADE_SIZE)
			_end(p, how)
		else:
			_place(p)


## Removes a projectile; a thrown item that wasn't used up lands where it stopped (1585:18CA..19B4): its
## object is shown there, pickable again, with flag 0x200 "thrown by the player" (fed animals react to it).
## `how` (what ended it: "air", "wall", "creature", "player"; "" = dropped from the full pool) only shapes the
## remake look's last drawn tick and impact (_retire).
func _end(p: Dictionary, how := "") -> void:
	_retire(p, how)
	projectiles.erase(p)
	if int(p.dtype) != THROWN or p.get("used", false):
		return
	var wo: WorldObj = p.wo
	if wo == null:
		if animals:
			animals.drop_steak(p.pos, true)
		return
	host.world.place(wo, p.pos)
	wo.hidden = false
	wo.sync()


# ------------------------------------------------------------------ drawing between ticks (remake look)
# The projectiles move on the 70 ms tick (positions, hits and walls stay there). In the remake look their models
# are drawn between their last two tick placements every frame (tick_alpha: how far the game clock is into the
# next tick), so they glide instead of jumping 4..7 units per tick; the drawing is one tick behind the game, as
# any interpolation is. A shot that ends keeps being drawn for that one tick, up to the point where it ended
# (the wall face when it hit a wall), then its impact shows (ShotFX). Grenades tumble. The muzzle-start blend
# (vis_off over MUZZLE_TICKS) is part of the placements, so it is smoothed the same way; thrown items too. The
# classic look draws them at the tick positions, as the original did (one picture per tick).

## Height of the drawn shot above its original-space point.
const SHOT_Y := 1.2
## Projectile ticks run so far (tests; ends a finished shot's last drawn tick).
var tick_count := 0
## Finished shots still drawn for their last tick: {node, from, to, tick, how, normal, fam}.
var _dying: Array = []


## How far (0..1) the game clock is into the current tick period. The ticks run inside physics steps (main
## _physics_process), so a tick period really lasts a whole number of physics steps (66.7 or 83.3 ms at 60 Hz
## for the 70 ms tick): the time since the tick's physics step (main's tick accumulator minus what was left at
## the tick, plus the time since the last physics step) over that period. Using the nominal 70 ms instead made
## the drawn shots stall at every 83 ms period.
func tick_alpha() -> float:
	if host == null or host.get("_tick_acc") == null:
		return 1.0
	var pdt := Engine.time_scale / float(Engine.physics_ticks_per_second)
	var el := float(host.get("_tick_acc")) - _tick_rest
	var freeze = host.get("_hit_freeze")
	if freeze == null or float(freeze) <= 0.0:
		el += Engine.get_physics_interpolation_fraction() * pdt
	var period := ceilf((TICK - _tick_rest) / maxf(pdt, 1e-4) - 1e-3) * pdt
	return clampf(el / maxf(period, 1e-4), 0.0, 1.0)


func _process(_delta: float) -> void:
	if host == null:
		return
	if bool(host.get("classic_look")):
		for d in _dying:
			if is_instance_valid(d.node):
				(d.node as Node).queue_free()
		_dying.clear()
		return
	interpolate(_draw_alpha())


## What was left in main's tick accumulator when the last tick ran.
var _tick_rest := 0.0
var _seen_tick := 0
var _last_alpha := 0.0


## tick_alpha() for drawing: never going back within a tick (the physics-step fraction can wobble a little),
## held during a hit freeze.
func _draw_alpha() -> float:
	if tick_count != _seen_tick:
		_seen_tick = tick_count
		_last_alpha = 0.0
	var freeze = host.get("_hit_freeze")
	if freeze != null and float(freeze) > 0.0:
		return _last_alpha
	_last_alpha = maxf(_last_alpha, tick_alpha())
	return _last_alpha


## Places every drawn projectile `alpha` (0..1) of the way from its previous tick placement to its current one
## (remake look); finished shots whose last tick has passed are freed and show their impact.
func interpolate(alpha: float) -> void:
	for p in projectiles:
		var n = p.node
		if not p.has("vis_to") or not is_instance_valid(n):
			continue
		(n as Node3D).position = (p.vis_from as Vector3).lerp(p.vis_to, alpha)
		if int(p.dtype) == 7:  # a grenade tumbles end over end
			(n as Node3D).basis = (p.vis_basis as Basis) * Basis(Vector3.RIGHT, Time.get_ticks_msec() * 0.012)
	var i := 0
	while i < _dying.size():
		var d: Dictionary = _dying[i]
		var n = d.node
		if not is_instance_valid(n):
			_dying.remove_at(i)
			continue
		if tick_count != int(d.tick):
			_dying.remove_at(i)
			(n as Node).queue_free()
			if host and host.is_inside_tree() and d.how != "player":
				ShotFX.of(host).impact(d.fam, d.to, d.normal, d.how)
			continue
		(n as Node3D).position = (d.from as Vector3).lerp(d.to, alpha)
		i += 1


## The drawn model of a shot that ended: freed at once (classic look, thrown items, dropped from the full pool),
## or (remake look) drawn on to where it ended for one more tick (interpolate), then its impact.
func _retire(p: Dictionary, how: String) -> void:
	var n: Node3D = p.node
	if how == "" or int(p.dtype) == THROWN or host == null or not host.is_inside_tree() \
			or bool(host.get("classic_look")) or not p.has("vis_to"):
		n.queue_free()
		return
	var from: Vector3 = p.vis_to
	var to := WorldLoader.to_godot(p.pos) + Vector3(0, SHOT_Y, 0)
	var normal := Vector3.ZERO
	if how == "wall":
		# the wall face it ran into along its last step (a little beyond the tick point)
		var dir := (to - from).normalized() if to.distance_to(from) > 1e-4 else Vector3.ZERO
		var q := PhysicsRayQueryParameters3D.create(from, to + dir * 0.6, WorldLoader.WALL_LAYER)
		var hit: Dictionary = (host as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			to = hit.position + (hit.normal as Vector3) * 0.15  # just short of the (art) wall face
			normal = hit.normal
	_dying.append({"node": n, "from": from, "to": to, "tick": tick_count, "how": how, "normal": normal,
		"fam": ShotFX.family(int(p.dtype), p.shooter)})


## Finished shots still drawn (tests).
func dying_count() -> int:
	return _dying.size()


## The projectile wall test at the new point (1F65:12E0): the zones in table order (id 1 blocks, id 2 lets
## it through and ends the test, ids 100..199 raise zone_contact), then the collision grid.
func _wall(p: Dictionary) -> bool:
	_proj_obj.pos = p.pos
	if host.has_method("field_wall") and host.field_wall(p.pos):
		return true  # a subtype-6 field is a wall, tested before the zones (1F65:1301)
	for z in host.world.zones:
		if p.pos.x < z.x1 or p.pos.x > z.x2 or p.pos.z < z.z1 or p.pos.z > z.z2:
			continue
		var id := int(z.id)
		if id == 1:
			return true
		if id == 2:
			return false
		if id >= 100 and id < 200 and host.vm:
			host.vm.zone_event(EventVM.Ev.ZONE_CONTACT, id, _proj_obj)
	return blocked(p.prev, p.pos)


## The original's box tests (1585:1239..1305, 14E7..1598, 1726..17B9): |dx| and |dz| below r, |dy| up to r.
static func _box(a: Vector3, b: Vector3, r: float) -> bool:
	return absf(a.x - b.x) < r and absf(a.y - b.y) <= r and absf(a.z - b.z) < r


## The animal-slot box (1585:1726..17B9): <= r on x, y and z.
static func _box_le(a: Vector3, b: Vector3, r: float) -> bool:
	return absf(a.x - b.x) <= r and absf(a.y - b.y) <= r and absf(a.z - b.z) <= r


static func _xz(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## True if a wall (the collision grid: solid objects only, never creatures) lies between two
## original-space points, at eye height (pod centre).
func blocked(a: Vector3, b: Vector3, _exclude: Array[RID] = []) -> bool:
	# an armed subtype-6 tool's field is a wall for every mover (1F65:1301)
	if host.has_method("field_wall") and host.field_wall(b):
		return true
	# the original grid is flat (x/z only), so a wall at any height the player can bump blocks: the
	# laser-fence beams hang at 15 units (0.94 m), above a single eye-height ray
	var space: PhysicsDirectSpaceState3D = host.get_world_3d().direct_space_state
	var ga := WorldLoader.to_godot(Vector3(a.x, 0, a.z))
	var gb := WorldLoader.to_godot(Vector3(b.x, 0, b.z))
	for h in BLOCK_HEIGHTS:
		var q := PhysicsRayQueryParameters3D.create(ga + Vector3(0, h, 0), gb + Vector3(0, h, 0), WorldLoader.WALL_LAYER)
		q.hit_back_faces = true
		if not space.intersect_ray(q).is_empty():
			return true
	return false


# ------------------------------------------------------------------ tick

## One environment tick of the projectiles (1585:113D). main drives it right after the NPC AI, in the same
## tick (1B7D:02E3, 02E8), so an NPC shot moves (and can hit) in the tick it is fired. Turrets and the
## player's mine test belong to the player's own tick (main._game_tick); NPCs and animals test mines in
## their AI (npc_ai.tick, animals._ai).
func tick() -> void:
	_step_projectiles()


## The mine test (1585:249E) at `at`: armed = var & 1 and present; a 50-unit box on x and z. The first mine
## that goes off raises its HIT 98 event (explosion script: hide, disarm with SET_VAR 0 0), sets the blast
## damage [0x2D76] = its item's +0xC (mine_damage) and ends the test. The caller does the damage (type 8):
## the player in the main loop (1B7D:1D31, not while resting), each NPC in its AI pass after the range and
## stun checks (1585:0386), each animal after a successful step (03A5:11C3).
func mine_test(at: Vector3) -> bool:
	for mine in mines:
		if mine.hidden or mine.in_store or (mine.var_byte & 1) == 0:
			continue
		if absf(mine.pos.x - at.x) < MINE_RANGE and absf(mine.pos.z - at.z) < MINE_RANGE:
			mine_damage = int(_mine_damage.get(mine, MINE_DAMAGE))
			_last_mine = mine.pos
			host.vm.object_event(EventVM.Ev.HIT, mine, KILLED)
			# remake look: the blast itself (fire, shockwave, smoke, scorch; nothing in the classic look)
			ExplosionFX.blast(host, WorldLoader.to_godot(mine.pos), ExplosionFX.MINE_SIZE, 0.0, mine)
			return true
	return false


var _last_mine := Vector3.ZERO


## The player's mine test (1B7D:1D31..1D4D): damage [0x2D76], type 8.
func player_mines(at: Vector3) -> void:
	if mine_test(at):
		hurt_player(mine_damage, 8, 0, _last_mine)


## One laser turret zone (1F65:0F42..1175): a zone with id >= 300 links object (id - 300). It is part of
## the player's movement routine 1F65:0B0A, in the same zone loop as the zone events (main._zone_tick), so
## it doesn't run while resting or tractor-locked, and runs twice on a wall bump. While the player is
## inside and the turret is present, its counter (instance +0xA, shared with SET_VAR) counts down; at 0 it
## fires along yaw - 34° at speed 5 and reloads 8. The counter is not reset on leaving the zone, so the
## first shot is immediate.
func turret(z: Dictionary) -> void:
	if z.id < 300 or z.id >= 1000:
		return
	var idx: int = z.id - 300
	if idx >= host.world.objects.size():
		return
	var t: WorldObj = host.world.objects[idx]
	if t.hidden or t.in_store:
		return
	if t.var_byte != 0:
		t.var_byte -= 1
		return
	t.var_byte = TURRET_PERIOD
	var power := int(GameState.params.get("laser_barrier_power", 1))
	fire(t.pos, heading_step(turret_yaw(t) + TURRET_YAW, SPEED_TURRET), 12, power, "turret")


## Every turret zone containing `p` (tests; the game runs them from main._zone_tick).
func turrets_at(p: Vector3) -> void:
	for z in host.world.zones:
		if p.x >= z.x1 and p.x <= z.x2 and p.z >= z.z1 and p.z <= z.z2:
			turret(z)


## The turret's yaw angle (object +0x17), from its orientation.
static func turret_yaw(t: WorldObj) -> float:
	var f := t.forward()
	return rad_to_deg(atan2(f.x, f.z))
