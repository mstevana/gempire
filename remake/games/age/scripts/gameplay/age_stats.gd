class_name AgeStats
extends AgeScriptStats
## The FORMEC's survival stats in AGE (reveng age/docs/gameplay_ge_age.md §3; EMPIRE.EXE 0A2D:0008 clamp,
## 14D0:0109 environment tick, 1DEE:0000 radar drain). The seven stat words [0x204 + 2i] the event VM's STAT ops
## address by index (AgeScriptStats: the same object, so STAT_ADD / SUB / SET, the runtime's death test and the
## level-entry energy bonus all see these values):
##   1 HEAT       [0x206] 0..20, comfortable 5..15 (new game 10)
##   2 OXYGEN     [0x208] 0..39 (39)
##   3 SURVIVAL   [0x20A] 0..215: the life; 0 = death -> M9_00 (215)
##   5 DOSE       [0x20E] combat dose 0..79: pays for shots, powers the screen (39 + the level's bonus)
##   6 SCREEN     [0x210] the stasis screen 0..19 (10): protection = screen, weapon power = 19 - screen
## (0 and 4 are unused words.)
## `install(state)` makes an AgeStats the state's stats object (meta "age_stats", AgeScriptStats.of) before the
## level runtime is built, keeping the values already there.
##
## API for the HUD / save agent: get_stat(i), set_stat(i, v) (then the clamp, as after a STAT op), heat(),
## oxygen(), survival(), dose(), screen(), protection(), weapon_power(), set_screen(v), screen_up() / down()
## (F7 / F8), blink flags (`blinking(i)`), `illimited_life`, `radar_on` (the radar drains survival while on),
## to_dict() / from_dict(). Signals: stat_changed(i, v) (inherited), warning(msg_index) (ALL string: 16 heat too
## high, 17 too low, 18 oxygen finished), alarm(kind) ("temperature", "oxygen", "survival").

signal warning(msg_index: int)
signal alarm(kind: String)

const HEAT := 1
const OXYGEN := 2
const DOSE := 5
const SCREEN := 6
const HEAT_MAX := 20
const OXYGEN_MAX := 39
const SURVIVAL_MAX := 215
const DOSE_MAX := 79
const SCREEN_MAX := 19
const COMFORT_LOW := 5
const COMFORT_HIGH := 15
## HUD counters blink below these (0A2D:00E8): oxygen < 5, survival < 30, dose < 20.
const BLINK := {2: 5, 3: 30, 5: 20}
## ALL strings shown by the environment tick.
const MSG_HOT := 16
const MSG_COLD := 17
const MSG_NO_OXYGEN := 18
## Calls of the clamp per 70 ms tick when the drain without oxygen is simulated: the original runs 0A2D:0008 from
## the environment tick and the player routine every tick and from the key handler and the radar every frame
## (one frame per tick at the original's speed), so about 4 calls per tick: survival -1 every 4th call.
## DOSBox (cycles 20000, 2026-10-04): 215 -> 0 in 3.0 s, but there the game runs ~130 ticks a second (6 per frame),
## i.e. 0.52 survival a tick = 2 per-tick calls + the per-frame ones every 6th tick: consistent with 4 at one frame
## a tick (README "AGE DOSBox check step 2").
const CLAMPS_PER_TICK := 4

## "Illimited life" (debug, [0x203]): every clamp puts survival back to 215.
var illimited_life := false
## Radar switched on ([0x2B54], on at a new game): survival -1 every `radar_period` calls (ALL.DAT id-range
## entry 0 word 2: 1110), counted once per tick here.
var radar_on := true
var radar_period := 1110
## Counters of the original: [0x212] clamp calls, [0x214] survival steps lost without oxygen, [0x81F] heat
## (every 2nd tick), [0x81B] oxygen, [0x81D] screen drain, [0x977] radar.
var clamp_calls := 0
var no_o2_steps := 0
var heat_count := 0
var o2_count := 0
var screen_count := 0
var radar_count := 0
var _last_emitted := PackedInt32Array()


## Makes an AgeStats the stats object of `state` (values of a plain AgeScriptStats already there are kept).
static func install(state: Object) -> AgeStats:
	if state == null:
		return AgeStats.new()
	if state.has_meta("age_stats") and state.get_meta("age_stats") is AgeStats:
		return state.get_meta("age_stats")
	var s := AgeStats.new()
	if state.has_meta("age_stats"):
		var old = state.get_meta("age_stats")
		if old is AgeScriptStats:
			s.values = (old as AgeScriptStats).values.duplicate()
	state.set_meta("age_stats", s)
	return s


## The AgeStats of `state` (installed on first use).
static func of_state(state: Object) -> AgeStats:
	return install(state)


func reset() -> void:
	super.reset()
	clamp_calls = 0
	no_o2_steps = 0
	heat_count = 0
	o2_count = 0
	screen_count = 0
	radar_count = 0
	radar_on = true


## STAT_ADD / SUB / SET and every other writer: the word, then the clamp (the VM calls 0A2D:0008 after the op).
func set_stat(i: int, v: int) -> void:
	super.set_stat(i, v)
	clamp_stats()


## Writes a word without the clamp (the routines below clamp where the original does).
func raw_set(i: int, v: int) -> void:
	super.set_stat(i, v)


func heat() -> int: return get_stat(HEAT)
func oxygen() -> int: return get_stat(OXYGEN)
func survival() -> int: return get_stat(SURVIVAL)
func dose() -> int: return get_stat(DOSE)
func screen() -> int: return get_stat(SCREEN)


## The player's protection against a hit: the screen level while there is combat dose, else 0 (2011:1074).
func protection() -> int:
	return screen() if dose() != 0 else 0


## The power of the player's shots: 19 - screen (1A7E:2B1A).
func weapon_power() -> int:
	return SCREEN_MAX - screen()


func set_screen(v: int) -> void:
	raw_set(SCREEN, v)
	clamp_stats()


## F7 / F8 (07B9:15DE / 15FD): screen level +1 / -1, clamped 0..19.
func screen_up() -> void:
	set_screen(screen() + 1)


func screen_down() -> void:
	set_screen(screen() - 1)


func is_dead() -> bool:
	return survival() <= 0


## The HUD counter of stat i blinks (0A2D:00E8): oxygen < 5, survival < 30, dose < 20, heat outside 5..15.
func blinking(i: int) -> bool:
	if i == HEAT:
		return heat() < COMFORT_LOW or heat() > COMFORT_HIGH
	return BLINK.has(i) and get_stat(i) < int(BLINK[i])


## 0A2D:0008, the clamp the original runs after every stat change: illimited life; screen 0..19; combat dose
## 0..79 (below 0 also drops the screen to 0); oxygen >= 0, and while it is 0 every 4th call costs 1 survival
## (with an alarm every 8th step); heat 0..20; survival 0..215; oxygen <= 39.
func clamp_stats() -> void:
	var v := values
	if illimited_life:
		v[SURVIVAL] = SURVIVAL_MAX
	if v[SCREEN] < 0:
		v[SCREEN] = 0
	elif v[SCREEN] > SCREEN_MAX:
		v[SCREEN] = SCREEN_MAX
	if v[DOSE] < 0:
		v[DOSE] = 0
		v[SCREEN] = 0
	elif v[DOSE] > DOSE_MAX:
		v[DOSE] = DOSE_MAX
	if v[OXYGEN] < 0:
		v[OXYGEN] = 0
	clamp_calls += 1
	if (clamp_calls & 3) == 0 and v[OXYGEN] == 0:
		no_o2_steps += 1
		v[SURVIVAL] -= 1
		if (no_o2_steps & 7) == 0:
			alarm.emit("oxygen")
	v[HEAT] = clampi(v[HEAT], 0, HEAT_MAX)
	v[SURVIVAL] = clampi(v[SURVIVAL], 0, SURVIVAL_MAX)
	if v[OXYGEN] > OXYGEN_MAX:
		v[OXYGEN] = OXYGEN_MAX
	var old := _last_emitted
	values = v
	_last_emitted = values.duplicate()
	for i in COUNT:
		if old.size() != COUNT or old[i] != values[i]:
			stat_changed.emit(i, values[i])


## One 70 ms tick of 14D0:0109 (the stats part). The original's counters compare their value BEFORE the
## increment (`ax = [c]; [c]++; if ax >= n: [c] = 0`), so each step comes every n + 1 ticks (fidelity pass
## 2026-10-08; they were every n): every 3rd tick a heat outside 5..15 shows ALL string 16 / 17 with an alarm and
## costs 1 survival; every params[0x10] + 1 ticks 1 oxygen, and at 0 the "oxygen finished" warning; while the
## screen is up, 1 combat dose every params[0x16] * (20 - screen) + 1 ticks; the radar's drain (1DEE:008E counts
## after the increment: every n); then the clamp (and the extra calls of the frame-rate callers, CLAMPS_PER_TICK
## in all). In missile mode ([0x1B2]) the original skips all of it (14D0:0110); the callers do not call this.
## `o2_period` = params word 0x10, `screen_factor` = params word 0x16.
func env_tick(o2_period: int, screen_factor: int, missile_mode := false) -> void:
	var hc := heat_count
	heat_count += 1
	if hc >= 2:
		heat_count = 0
		var h := heat()
		if h < COMFORT_LOW or h > COMFORT_HIGH:
			warning.emit(MSG_COLD if h < COMFORT_LOW else MSG_HOT)
			alarm.emit("temperature")
			values[SURVIVAL] -= 1
			clamp_stats()
	var oc := o2_count
	o2_count += 1
	if oc >= o2_period:
		if not missile_mode:
			values[OXYGEN] -= 1
		if oxygen() <= 0:
			warning.emit(MSG_NO_OXYGEN)
			alarm.emit("oxygen")
		clamp_stats()
		o2_count = 0
	if screen() != 0:
		var sc := screen_count
		screen_count += 1
		if sc >= screen_factor * (20 - screen()):
			values[DOSE] -= 1
			clamp_stats()
			screen_count = 0
	if radar_on:
		radar_count += 1
		if radar_count >= radar_period:
			radar_count = 0
			values[SURVIVAL] -= 1
			clamp_stats()
	for k in CLAMPS_PER_TICK:
		clamp_stats()


func to_dict() -> Dictionary:
	return {"values": Array(values), "illimited_life": illimited_life, "radar_on": radar_on,
		"counters": [clamp_calls, no_o2_steps, heat_count, o2_count, screen_count, radar_count]}


func from_dict(d: Dictionary) -> void:
	from_array(d.get("values", []))
	illimited_life = bool(d.get("illimited_life", false))
	radar_on = bool(d.get("radar_on", true))
	var c: Array = d.get("counters", [])
	if c.size() == 6:
		clamp_calls = int(c[0])
		no_o2_steps = int(c[1])
		heat_count = int(c[2])
		o2_count = int(c[3])
		screen_count = int(c[4])
		radar_count = int(c[5])
	for i in COUNT:
		stat_changed.emit(i, values[i])
