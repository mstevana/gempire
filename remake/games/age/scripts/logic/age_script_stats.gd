class_name AgeScriptStats
extends RefCounted
## The player's seven stat words [0x204 + 2i] as the event VM sees them (STAT_ADD / STAT_SUB / STAT_SET,
## ops 0x09..0x0B, then a HUD redraw 0A2D:0008). New-game values (116C:1429): stat1 10, stat2 39, stat3 215
## (survival: 0 = death, 14D0:0F5D), stat5 39, stat6 10. Kept on the AgeState object (meta "age_stats") so it
## lives across levels, until the AGE survival / HUD system owns the stats (it can replace this object: the
## runtime only calls get_stat / set_stat).

signal stat_changed(i: int, value: int)

const COUNT := 7
const SURVIVAL := 3
const ENERGY := 5
const NEW_GAME := [0, 10, 39, 215, 0, 39, 10]
## Stat 5 clamp of the level-entry energy bonus (params +0x2A, 116C:19D6).
const ENERGY_MAX := 79

var values := PackedInt32Array(NEW_GAME)


## The stats object of `state` (created on first use).
static func of(state: Object) -> Object:
	if state == null:
		return AgeScriptStats.new()
	if state.has_method("get_stat") and state.has_method("set_stat"):
		return state
	if not state.has_meta("age_stats"):
		state.set_meta("age_stats", AgeStats.new())  # AGE gameplay: the full stats system (gameplay/age_stats.gd)
	return state.get_meta("age_stats")


func get_stat(i: int) -> int:
	return values[i] if i >= 0 and i < COUNT else 0


## Words in the original (s16 wrap).
func set_stat(i: int, v: int) -> void:
	if i < 0 or i >= COUNT:
		return
	v = ((v + 0x8000) & 0xFFFF) - 0x8000
	values[i] = v
	stat_changed.emit(i, v)


func reset() -> void:
	values = PackedInt32Array(NEW_GAME)


func to_array() -> Array:
	return Array(values)


func from_array(a: Array) -> void:
	for i in mini(a.size(), COUNT):
		values[i] = int(a[i])
