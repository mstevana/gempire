class_name ViewRange
extends RefCounted
## The original's view range [0x1280] (original units, 1/16 m), shared by every "is it near enough" test:
## NPC processing box (1585:0283..02C4), the "drawn" gate of proximity 97 / SOUND sources / NPC hit sounds
## (main.is_drawn) and the animal view gating and culling (03A5:0558). In the original it is also the far
## clip of the renderer (2877:02DF: model radius + range), and range x [0x128C] >> 4 (2877:025C; [0x128C] = 12 by
## default, the options' "Turbo Fog") is not a fog but the far-object interlace threshold: an object whose depth
## minus radius exceeds it is filled on every other row (2701:058B..05A0 -> 2DAF:07CC). The remake keeps
## rendering everything at full detail and distance (README choice); the range drives the gameplay tests above
## and, in the classic look (F2) only, that interlace (main.far_threshold, README "GE DOSBox check step 4").
##
## Original behaviour (Ctrl+O options, 12CE:018F):
##  - world load: [0x5F7] = [0x5FE] = the .3DW header +0x28 (225/190/300), [0x1280] = [0x5FE] (1B7D:0762..07CA);
##  - "Constant Range" [0x5FE]: arrows -2/+2 clamped to 30..999 (12CE:0F10..0F60), "Default" = header
##    (12CE:10C4), applied on OK (12CE:12C2);
##  - "Optimal mode" [0x600] (on at start, 1E5D:0A93; also set by "Default"): every rendered frame
##    (1B7D:21BE..22D3) s = 50000 / frame ms (999 max); s < 40: range -30, not below 150 while moving
##    ([0x190]) or 225 standing; else +30 while below 500, and another +30 when s > 80, up to 2000.
##    At the remake's frame rates it simply climbs to 2000 (and in DOSBox at 20000 cycles too; at 4000 cycles
##    the frames were slow enough for it to drop: far houses interlaced, no ground dots). The remake runs this
##    adaptation only when the player picks Optimal (frame()); the default is the constant planet value.
##  - not in the savegame (a load reloads the world, which resets it to the header value).
## Remake: the mode and the constant are user settings (user://settings.cfg [display] view_optimal /
## view_range, 0 = the planet's header value); the constant also stays across planets.
## Per look (user decision 2026-10-04, GE DOSBox check step 5): the classic look (F2) has its own pair
## (view_optimal_classic / view_range_classic) and starts in Optimal mode as the original does, so F2 looks like
## the original at full speed (2000: mostly solid, ground dots); the remake looks keep the planet's own value.
## The Options box, PgUp / PgDn and "Default" edit the pair of the look in force (a constant picked while in
## F2 stays F2's); switching the look (set_look) swaps the pair at once. The range in force drives everything
## the original's [0x1280] drives (NPC box, animals, "drawn" gates), so in F2 those follow Optimal too, as in
## the original.

static var SETTINGS := UserPaths.file("settings.cfg")
const MIN := 30          # 12CE:0F15
const MAX := 999         # 12CE:0F58
const STEP := 2          # 12CE:0F10 / 0F53
const OPT_MIN_MOVING := 150   # 1B7D:2233
const OPT_MIN_STILL := 225    # 1B7D:2252
const OPT_SLOW_CAP := 500     # 1B7D:2273
const OPT_MAX := 2000         # 1B7D:228E
const OPT_STEP := 30          # 1B7D:2219 / 227B / 22AC

## [0x600] "Optimal mode" (adaptive). The original starts with it on (1E5D:0A93), which on any modern machine
## means 2000; the remake starts in constant mode at the planet's own value (user decision, 2026-09-30).
static var optimal := false
## [0x5FE] the user's constant range; 0 = the planet default (header value).
static var constant := 0
## The look whose pair (optimal, constant) is in force: true = the classic look (F2).
static var classic := false
## The pair of the other look, swapped in by set_look.
static var _other := {"optimal": true, "constant": 0}
## Defaults per look: remake constant (planet value), classic Optimal (the original's start, 1E5D:0A93).
const OPTIMAL_DEFAULT := {false: false, true: true}
## [0x5F7] the planet's header value.
static var header := 225
## [0x1280] the range in force.
static var current := 225
## Tests: fixed at the header value, settings neither read nor written.
static var fixed := false
static var _loaded := false


static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	var ok := cfg.load(SETTINGS) == OK
	var mine := _pair_from(cfg if ok else null, classic)
	var theirs := _pair_from(cfg if ok else null, not classic)
	optimal = mine.optimal
	constant = mine.constant
	_other = theirs


static func _keys(for_classic: bool) -> Array:
	return ["view_optimal_classic", "view_range_classic"] if for_classic else ["view_optimal", "view_range"]


static func _pair_from(cfg: ConfigFile, for_classic: bool) -> Dictionary:
	var k := _keys(for_classic)
	var d := {"optimal": OPTIMAL_DEFAULT[for_classic], "constant": 0}
	if cfg:
		d.optimal = bool(cfg.get_value("display", k[0], d.optimal))
		d.constant = int(cfg.get_value("display", k[1], d.constant))
	return d


static func save() -> void:
	if fixed:
		return
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)  # keep the other settings
	var k := _keys(classic)
	cfg.set_value("display", k[0], optimal)
	cfg.set_value("display", k[1], constant)
	var o := _keys(not classic)
	cfg.set_value("display", o[0], bool(_other.optimal))
	cfg.set_value("display", o[1], int(_other.constant))
	cfg.save(SETTINGS)


## The look switched (F2): the other look's pair comes into force at once. Optimal mode then adapts from the
## range in force (at modern frame rates +60 a frame below 500, +30 above: 2000 within about 55 frames); constant mode jumps
## to its value. Test mode (fixed) only records the look.
static func set_look(on_classic: bool) -> void:
	if on_classic == classic:
		return
	if not fixed:
		load_settings()
	var mine := {"optimal": optimal, "constant": constant}
	optimal = bool(_other.optimal)
	constant = int(_other.constant)
	_other = mine
	classic = on_classic
	if fixed:
		return
	if not optimal:
		current = constant_value()


## World load (1B7D:0762..07CA): header value from the .3DW; `test` fixes the range there.
static func start(header_value: int, test := false) -> void:
	header = header_value
	fixed = test
	if test:
		current = header
		return
	load_settings()
	current = header if optimal else constant_value()


## The constant range in force: the user's value, or the planet's header value.
static func constant_value() -> int:
	return clampi(constant if constant > 0 else header, MIN, MAX)


## Arrows of the options box (12CE:0F10): -2 / +2 within 30..999. Switches to constant mode (the remake's
## keys act at once; in the original the arrows only edit the constant, applied on OK).
static func step(delta: int) -> int:
	load_settings()
	constant = clampi(constant_value() + delta, MIN, MAX)
	optimal = false
	current = constant
	save()
	return current


static func set_constant(v: int) -> void:
	load_settings()
	constant = clampi(v, MIN, MAX) if v > 0 else 0
	optimal = false
	current = constant_value()
	save()


static func set_optimal(on: bool) -> void:
	load_settings()
	optimal = on
	if not on:
		current = constant_value()
	save()


## "Default": the planet's header value (12CE:10C4). The original also switches optimal mode on; the remake's
## default is constant mode in the remake looks (user decision, 2026-09-30) and Optimal in the classic look
## (2026-10-04).
static func reset_default() -> void:
	load_settings()
	constant = 0
	optimal = OPTIMAL_DEFAULT[classic]
	if not optimal:
		current = constant_value()
	save()


## Optimal mode, once per rendered frame (1B7D:21BE..22D3). `frame_ms` = time since the last frame,
## `moving` = the player moved this tick ([0x190], 07A4:04D3).
static func frame(frame_ms: float, moving: bool) -> void:
	if fixed or not optimal:
		return
	var s := 999 if frame_ms < 1.0 else mini(int(50000.0 / frame_ms), 999)
	if s < 40:
		current = maxi(current - OPT_STEP, OPT_MIN_MOVING if moving else OPT_MIN_STILL)
		return
	if current < OPT_SLOW_CAP:
		current = mini(current + OPT_STEP, OPT_MAX)
	if s > 80:
		current = mini(current + OPT_STEP, OPT_MAX)
