class_name AgeTravel
extends Node
## AGE level travel (reveng age/docs/player_travel_story.md §2): levels change only by script jumps, EXTERN 4
## (cache the level being left, then go) and EXTERN 5 (go, the level left is not cached), plus three engine
## edges: a new game starts in M3_00 (default level W3, 10C3:0030), Esc in the arrival scene M3_00 goes to
## M1_00 (0357:0E4B), and death (survival 0) goes to M9_00 after the "YOU'RE DEAD!" frames (14D0:044C..04D3).
## A level change with gvar100 set (M5_00's drop at the fortress) plays the M2_09 interlude first.
## There is no GE teleport, badge or briefing.
##
## The per-level cache: leaving with EXTERN 4 stores the level's snapshot (AgeLevelRuntime.snapshot) in
## AgeState.cache; entering a level that has one restores it and fires A(WORLD, re-entry code) + A(WORLD, 89)
## instead of A(WORLD, 99). As in the original (116C:11F3), a snapshot is consumed when it is read back, so a
## later visit after leaving with EXTERN 5 starts fresh. Global state (items, gvars, stash, clock, the player's
## stats) is never cached: it lives in AgeState.
##
## Hosts: AgeTravel builds one AgeLevelRuntime per level, headless unless `world_factory` returns the host's
## WorldLoader for the level (Callable(level) -> WorldLoader or null). It emits level_entered / level_left so
## the host swaps its scene and presentation; the change happens after the script that asked for it has
## stopped (the original changes level in the main loop, 14D0:0FC5).

signal level_left(level: String, cached: bool)
signal level_entered(level: String, restored: bool, runtime: AgeLevelRuntime)
## The M2_09 fortress interlude played before entering `level` (gvar100 was set; AgeInterludePlay).
signal interlude_played(level: String, passes: int)

const START_LEVEL := "M3_00"
const ARRIVAL_LEVEL := "M3_00"
const ESC_TARGET := "M1_00"

var state: Object
var runtime: AgeLevelRuntime
var world_factory: Callable
## Levels entered, in order (tests and the journal).
var history: Array = []
## When true the new runtime ticks from _process (in-game); tests drive step() themselves.
var process_ticks := false
var _changing := false


func _init(p_state: Object = null) -> void:
	state = p_state


## Scene-changing hosts (AgeMain, AgeRoomHost): leave `rt`'s level for `target`, caching it first for EXTERN 4
## (not while dead), and open the target through AgeMain.enter_level (3D -> AgeMain, 2D -> the rooms host);
## with gvar100 set, the M2_09 interlude scene plays first and then opens it (AgeInterlude, 0357:1591).
static func leave(rt: AgeLevelRuntime, target: String, cache_current: bool) -> void:
	if cache_current and not rt.dead and rt.state.has_method("cache_level"):
		rt.state.cache_level(rt.level, rt.snapshot())
	if AgeInterlude.wanted(rt.state):
		AgeInterlude.play_then(target)
	else:
		AgeMain.enter_level(target)


## The snapshot to restore when entering `level` (consumed), {} for a fresh entry.
static func take_snapshot(p_state: Object, level: String) -> Dictionary:
	if p_state == null or not p_state.has_method("has_cache") or not p_state.has_cache(level):
		return {}
	var snap: Dictionary = p_state.cached(level)
	p_state.cache.erase(level)
	return snap


## A new game: fresh global state, stats and clock, then the start level.
func new_game() -> void:
	if state == null:
		state = Game.state() if Game.id == "age" else AgeState.new()
	if state.has_method("new_game"):
		state.new_game()
	AgeScriptStats.of(state).reset()
	history.clear()
	await enter(START_LEVEL)


## Builds and starts `level` (restoring its cached snapshot if any). With gvar100 set, the M2_09 interlude
## runs first (headless, AgeInterludePlay to its end) and consumes it, as the level loader (0357:1591..15A3).
func enter(level: String) -> AgeLevelRuntime:
	if runtime:
		remove_child(runtime)
		runtime.queue_free()
		runtime = null
	if state and state.has_method("get_var") and int(state.get_var(100)) != 0:
		state.set_var(100, 0)
		var ip := AgeInterludePlay.new()
		add_child(ip)
		ip.setup()
		var n := ip.run_to_end()
		ip.queue_free()
		history.append(AgeInterludePlay.WORLD)
		interlude_played.emit(level, n)
	var snap := take_snapshot(state, level)
	var rt := AgeLevelRuntime.new()
	rt.name = "Level_" + level
	rt.process_ticks = process_ticks
	add_child(rt)
	var w: WorldLoader = world_factory.call(level) if world_factory.is_valid() else null
	rt.setup(level, state, w)
	runtime = rt
	history.append(level)
	await rt.start(snap)
	level_entered.emit(level, not snap.is_empty(), rt)
	return rt


## Performs the runtime's pending level change, if any. Returns true when the level changed.
func apply_pending() -> bool:
	if runtime == null or runtime.pending_level.is_empty() or _changing:
		return false
	var p: Dictionary = runtime.pending_level
	runtime.pending_level = {}
	await change(String(p.level), bool(p.cache))
	return true


## EXTERN 4 (cache_current) / 5, death and Esc all end here.
func change(level: String, cache_current: bool) -> void:
	_changing = true
	var from := runtime.level if runtime else ""
	if runtime and cache_current and not runtime.dead and state.has_method("cache_level"):
		state.cache_level(from, runtime.snapshot())
	level_left.emit(from, cache_current)
	await enter(level)
	_changing = false


## Esc: only the arrival scene reacts (it skips to the capital, uncached). Returns true when it did.
func escape() -> bool:
	if runtime and runtime.level == ARRIVAL_LEVEL and runtime.pending_level.is_empty():
		await change(ESC_TARGET, false)
		return true
	return false


## Runs n ticks of the current level, following level changes as they come (tests and tools).
func run(n: int) -> void:
	for i in n:
		if runtime == null:
			return
		await runtime.step()
		await apply_pending()


func _process(_delta: float) -> void:
	if runtime and not runtime.pending_level.is_empty() and not _changing:
		apply_pending()
