class_name SurvivalStats
extends Node
## Player statistics in the original units (reveng ge/docs/game_rules.md §4, §10.2).
## Index order matches script ops STAT_ADD/SUB/SET: 0 shield, 1 temperature, 2 oxygen, 3 life,
## 4 fatigue, 5 charge.

signal died
signal warning(text: String)
## A bump was paid for this tick (20C2:1539): main plays sound 1 and jolts the view.
signal bump(creature: bool)

const TICK := 0.07  # one original game tick = 70 ms
const MAX := [49, 19, 19, 137, 137, 63]
const NAMES := ["shield", "temperature", "oxygen", "life", "fatigue", "charge"]
const TEMP_OK_MIN := 5
const TEMP_OK_MAX := 15

var shield := 0
var temperature := 10
var oxygen := 19
var life := 137
var fatigue := 0
var charge := 0

var oxygen_interval := 175      # MONDE params +0x10
var fatigue_interval := 3       # MONDE params +0x12
var moving := false
## set by the player when pushing into a wall/creature this tick: costs 1 life (20C2:1539, §10.2)
var bumped := false
var bump_creature := false  # the bump was into a creature, not a wall ([0xD8E] = 2)
var _contact_ticks := 0  # consecutive ticks of wall/creature contact (the first and every other one pay)
var resting := false
## Set by damage; resting stays off until the rest key is released (player.gd).
var rest_interrupted := false
var armour_active := false
var stun_ticks := 0
var godmode := false

var _acc := 0.0
var _ticks := 0
var _oxy_timer := 0
var _dead := false
var _updates := 0  # stat_update calls ([0xD9D])
var suffocated := 0  # suffocation tones so far (tests)


func get_stat(i: int) -> int:
	return get(NAMES[i])


func set_stat(i: int, v: int) -> void:
	set(NAMES[i], v)
	stat_update()  # STAT_ADD/SUB/SET (0E4F:085B)


## Full restore at once (what the arrival effect nets out to); kept for tools and tests.
func arrival_restore() -> void:
	life = MAX[3]
	oxygen = MAX[2]
	temperature = 10
	_dead = false


## Arrival effect counter [0x3286]: 19 at a world load (1B7D:19C5), then one step per rendered frame
## (2243:174C..1832, main.gd drives it); 0 = over. Fatigue is frozen while it runs (07A4:028C).
var arrival := 0


func arrival_start() -> void:
	arrival = 19
	_dead = false


## One frame of the arrival heal. First 19 frames (counter 19..1): life +4, oxygen +1 once the counter is
## below 10, temperature +1 once below 15, temperature capped at 10. Then 29 frames (counter -1..-29):
## life +4 (cap 137), temperature +1 (cap 10), oxygen +1 (cap 19). 48 frames in all.
func arrival_step() -> void:
	if arrival > 0:
		life += 4
		if arrival < 10:
			oxygen += 1
		if arrival < 15:
			temperature += 1
		temperature = mini(temperature, 10)
		arrival -= 1
		if arrival == 0:
			arrival = -1
	elif arrival < 0:
		life = mini(life + 4, MAX[3])
		temperature = mini(temperature + 1, 10)
		oxygen = mini(oxygen + 1, MAX[2])
		arrival -= 1
		if arrival == -30:
			arrival = 0
	clamp_stats()


func _process(delta: float) -> void:
	_acc += delta
	while _acc >= TICK:
		_acc -= TICK
		tick()


func tick() -> void:
	if _dead:
		return  # no regeneration, drain or healing after death (the body stays dead)
	_ticks += 1
	# Suffocation happens in stat_update (every 4th call); these calls follow the original's 0FE0 calls:
	# two a tick (movement 07A4:02DA or rest 07A4:10B9, and the environment tick 1B7D:02ED), plus one
	# on a temperature loss (1B7D:0294) and one on an oxygen step (1B7D:02CF).
	if _ticks % 3 == 0 and (temperature < TEMP_OK_MIN or temperature > TEMP_OK_MAX):
		life -= 1
		warning.emit(GameState.engine_text("temp_low") if temperature < TEMP_OK_MIN else GameState.engine_text("temp_high"))
		stat_update()
	_oxy_timer += 1
	if _oxy_timer > oxygen_interval:
		oxygen -= 1
		_oxy_timer = 0
		if oxygen <= 0:
			warning.emit(GameState.engine_text("no_oxygen"))
		stat_update()
	# movement fatigue (07A4:028C..02D4): frozen during the arrival effect; not run while resting (the
	# rest loop 07A4:0FD4 only runs the environment tick)
	if _ticks % (fatigue_interval + 1) == 0 and arrival == 0 and not resting:
		fatigue += 1 if moving else -1
	# bump (20C2:1539): the original reverses the step on a hit (07A4:03B9..03ED), so pushing into a wall
	# or creature pays 1 life every other tick of contact; the remake slides along instead but keeps that
	# rate (user decision, 2026-09-30). Each paid bump runs the stat update (20C2:1582).
	if bumped:
		bumped = false
		_contact_ticks += 1
		if _contact_ticks % 2 == 1:
			life -= 1
			stat_update()
			bump.emit(bump_creature)
	else:
		_contact_ticks = 0
	if resting:
		life += 1
		fatigue -= 1
	stat_update()  # 07A4:02DA (moving) / 07A4:10B9 (resting)
	if stun_ticks > 0:
		stun_ticks -= 1
	stat_update()  # 1B7D:02ED


## The original's stat update 20C2:0FE0, run after every stat change: every 4th call (counter [0xD9D],
## 20C2:1025..1029) with no oxygen left costs 1 life and sounds a 7000 Hz PC-speaker tone for 50 ms
## (20C2:1031..1040 -> 300E:0036); then the clamps. About every 2nd tick while nothing else changes.
func stat_update() -> void:
	_updates += 1
	_clamp(true)


## The clamps of 20C2:0FE0 without its call counter (no suffocation step).
func clamp_stats() -> void:
	_clamp(false)


## 20C2:0FE0 in the original order: the unlimited-life cheat forces life 100 first (0FE7); charge 0..63;
## a shield below 0 becomes 0 and costs 1 life (1007..1014, only STAT_SUB 0 gets there); oxygen >= 0;
## every 4th call with no oxygen: life -1 and the tone (1025..1040); temperature >= 0; life >= 0; fatigue
## above life takes the difference from life (1070..109A); the upper clamps; last, fatigue below 0 heals
## 1 life, but only when life is not already 0 (10D5..10F5: life was clamped first, so it can't save a
## dead player).
func _clamp(counted: bool) -> void:
	if godmode:
		life = 100
	charge = clampi(charge, 0, MAX[5])
	if shield < 0:
		shield = 0
		life -= 1
	oxygen = maxi(oxygen, 0)
	if counted and _updates & 3 == 0 and oxygen == 0 and not _dead:
		life -= 1
		DebugTools.speaker_tone(self, 7000.0, 0.05)
		suffocated += 1
	temperature = maxi(temperature, 0)
	life = maxi(life, 0)
	if fatigue > life:
		if life != 0:
			life -= fatigue - life
			fatigue = life
		else:
			fatigue = 0
		life = maxi(life, 0)
	life = mini(life, MAX[3])
	shield = mini(shield, MAX[0])
	temperature = mini(temperature, MAX[1])
	oxygen = mini(oxygen, MAX[2])
	if fatigue < 0:  # resting below zero fatigue heals (20C2:10D5)
		fatigue = 0
		if life != 0:
			life = mini(life + 1, MAX[3])
	if life <= 0 and not _dead:
		_dead = true
		died.emit()


## Damage with the original formula (§10.4). `row` = armour row of the equipped armour (0 = none).
func hurt(amount: int, dtype: int, damage_matrix: Array, row: int) -> int:
	var mult := 2 if dtype == -1 else int(damage_matrix[row if armour_active and shield > 0 else 0][dtype - 1])
	var d := mult * amount
	if armour_active:
		shield -= d
		if shield < 0:  # what the shield can't take goes to life (1585:1DF4..1E47)
			life += shield
			shield = 0
	else:
		life -= d
	rest_interrupted = true  # any hit stops resting, zero damage too ([0x2346], 1585:1D4F; 07A4:0FD4)
	stat_update()  # 1585:1DE8
	return d
