class_name AgeSave
extends RefCounted
## Advanced Galactic Empire's save payload (GameDefinition `systems.save`; slots, files under user://age/, the
## autosave rotation and the game / version check are the shared framework, scripts/save_game.gd).
## The original's slot (EMPIRE_%d.SAV, format_level_dat.md §8) holds the global item table, the 100 global
## variables, the stash, the clock, the flash colours, the player's position, stats and hand slots, and the
## current level's state (solid flags, NPCs, dynamic actors, zones, objects, re-entry code, view mode,
## creatures). Loading jumps to the slot's level and restores that state like a cached level (116C:3543 ->
## EMPIRE.TRS -> 116C:0991): the level fires its re-entry code + 89 instead of 99.
## The remake's save is a JSON snapshot of the same:
##   "level"    the current level name;
##   "state"    AgeState.to_dict(): items, gvars, stash, clock, re-entry code, flashes, view mode, global timers
##              and the per-level cache (one snapshot per level left with EXTERN 4; the original keeps one);
##   "stats"    the seven stat words (AgeScriptStats), "stats_full" the gameplay AgeStats' to_dict (counters,
##              radar, illimited life), "selector" the AgeSelector slots (selector, preselected, armed);
##   "current"  the live level snapshot, in AgeLevelRuntime.snapshot()'s format (objects, zones, NPCs, actors),
##              taken from the host's runtime when it has one, else from the world objects;
##   "player"   position (original units), yaw, pitch; "extra": the host's save_extra() (gameplay systems);
##   "time"     the wall-clock time (slot picker).
## Loading (AgeShell.load_game): `prepare(d)` puts the state back and stores "current" as the level's cache
## entry, then the level is entered as usual (AgeMain.enter_level), so the runtime restores it exactly as a
## cached level; `apply(host, d)` then places the player (and restores the objects itself when the host has
## no runtime yet).

const VERSION := 1
const OLDEST_VERSION := 1

## Set by prepare(): the save being loaded, applied by the next host the shell attaches to.
static var pending: Dictionary = {}


## The level code of a save (100 = M1_00), as the slot picker's "level".
static func level_of(d: Dictionary) -> int:
	return AgeState.level_code_of(String(d.get("level", "")))


## The slot picker's text for a save's level: the definition's level name.
static func label_of(d: Dictionary) -> String:
	var lv := String(d.get("level", ""))
	var def := Game.get_def("age")
	var name := String(def.levels.get(lv, {}).get("name", "")) if def else ""
	return "%s %s" % [lv, name] if name != "" else lv


static func _state(main) -> AgeState:
	var s = main.get("state") if main else null
	if s == null and Game.id == "age":
		s = Game.state()
	return s as AgeState


## The live level snapshot (AgeLevelRuntime.snapshot() format).
static func level_snapshot(main) -> Dictionary:
	var rt = _runtime(main)
	if rt and rt.has_method("snapshot"):
		return rt.snapshot()
	var loader: WorldLoader = main.get("loader") if main else null
	if loader == null:
		return {}
	var objs := []
	for o: WorldObj in loader.objects:
		objs.append([o.hidden, o.pos.x, o.pos.y, o.pos.z, _b(o.m), o.var_byte, o.solid])
	var zs := []
	for z in loader.zones:
		zs.append(int(z.id))
	return {"level": String(main.get("level")), "objects": objs, "zones": zs}


## A gameplay object's own to_dict() (stats, selector), or its slot fields.
static func _to_dict(o: Object) -> Dictionary:
	if o == null:
		return {}
	if o.has_method("to_dict"):
		return o.to_dict()
	var d := {}
	for k in ["selector", "pre1", "pre2", "armed"]:
		if o.get(k) != null:
			d[k] = o.get(k)
	return d


static func _v(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func _b(m: Basis) -> Array:
	return [_v(m.x), _v(m.y), _v(m.z)]


static func _ub(a: Array) -> Basis:
	return Basis(Vector3(a[0][0], a[0][1], a[0][2]), Vector3(a[1][0], a[1][1], a[1][2]), Vector3(a[2][0], a[2][1], a[2][2]))


## Snapshot of a running AGE game (`main` = the host: AgeMain, a 2D room host or a test stand-in).
static func capture(main) -> Dictionary:
	var st := _state(main)
	var d := {"level": st.level if st else String(main.get("level")),
		"state": st.to_dict() if st else {},
		"stats": AgeScriptStats.of(st).to_array() if st else [],
		"stats_full": _to_dict(AgeScriptStats.of(st)) if st else {},
		"selector": _to_dict(AgeSelector.of(st)) if st and st.has_meta("age_selector") else {},
		"current": level_snapshot(main),
		"journal": AgeJournal.to_dict(),
		"time": Time.get_datetime_string_from_system()}
	var player: Node3D = main.get("player") if main else null
	if player and is_instance_valid(player) and player.is_inside_tree():
		var p := WorldLoader.to_original(player.global_position)
		var cam: Node3D = player.get("camera")
		d["player"] = {"pos": [p.x, p.y, p.z], "yaw": player.rotation.y, "pitch": cam.rotation.x if cam else 0.0}
	if main and main.has_method("save_extra"):
		d["extra"] = main.save_extra()
	return d


## First half of a load: the global state, the stats and the level's live snapshot (as that level's cache
## entry, so the level's entry restores it). Returns the level to enter.
static func prepare(d: Dictionary) -> String:
	var st: AgeState = Game.state() as AgeState if Game.id == "age" else null
	var lv := String(d.get("level", AgeState.START_LEVEL))
	if d.has("journal"):
		AgeJournal.from_dict(d.journal)  # (GE QoL) the journal; older saves keep the current one
	if st:
		st.from_dict(d.get("state", {}))
		var stats: Object = AgeScriptStats.of(st)
		if stats.has_method("from_dict") and not d.get("stats_full", {}).is_empty():
			stats.from_dict(d.stats_full)
		else:
			stats.from_array(d.get("stats", []))
		var sd: Dictionary = d.get("selector", {})
		var sel := AgeSelector.of(st)
		if sel.has_method("from_dict") and not sd.is_empty():
			sel.from_dict(sd)
		elif not sd.is_empty():
			for k in ["selector", "pre1", "pre2", "armed"]:
				sel.set(k, int(sd.get(k, sel.get(k))))
		var cur: Dictionary = d.get("current", {})
		if not cur.is_empty():
			st.cache_level(lv, cur)
		st.level = lv   # (not "": a host would take an empty level for a new game) previous_level stays the save's
	pending = d
	return lv


## Second half, on the freshly built level: the player's place and, when the host has no runtime that
## consumed the cache entry, the objects themselves (then the entry is dropped).
static func apply(main, d: Dictionary) -> void:
	pending = {}
	var st := _state(main)
	var lv := String(d.get("level", ""))
	var rt = _runtime(main)
	if st and st.has_cache(lv) and (rt == null or not rt.has_method("snapshot")):
		var loader: WorldLoader = main.get("loader")
		if loader:
			restore_objects(loader, st.cached(lv))
		st.cache.erase(lv)
	var pl: Dictionary = d.get("player", {})
	var player: Node3D = main.get("player") if main else null
	if player and not pl.is_empty():
		var p: Array = pl.get("pos", [0, 0, 0])
		var g := WorldLoader.to_godot([p[0], p[1], p[2]])
		player.global_position = Vector3(g.x, player.global_position.y, g.z)
		player.rotation.y = float(pl.get("yaw", player.rotation.y))
		var cam: Node3D = player.get("camera")
		if cam:
			cam.rotation.x = float(pl.get("pitch", 0.0))
	if main and main.has_method("load_extra"):
		main.load_extra(d.get("extra", {}))


## The host's level runtime: AgeRoomHost's `runtime`, AgeMain's `scripts.runtime` (fix 2026-10-13: AgeMain has
## no `runtime` of its own, so a save in a 3D level kept only the objects and zones, and its load restarted every
## actor: a pass gate left open was passable but drawn closed, its morph reset by its script's start).
static func _runtime(main):
	if main == null:
		return null
	var rt = main.get("runtime")
	if rt == null and main.get("scripts") != null:
		rt = main.scripts.get("runtime")
	return rt


## Restores world objects and zones from a snapshot (the runtime's format) on a loader.
static func restore_objects(loader: WorldLoader, snap: Dictionary) -> void:
	var objs: Array = snap.get("objects", [])
	for i in mini(objs.size(), loader.objects.size()):
		var o: WorldObj = loader.objects[i]
		var s: Array = objs[i]
		o.hidden = bool(s[0])
		o.pos = Vector3(s[1], s[2], s[3])
		o.m = _ub(s[4])
		o.var_byte = int(s[5])
		o.solid = bool(s[6])
		o.sync()
	var zs: Array = snap.get("zones", [])
	for i in mini(zs.size(), loader.zones.size()):
		loader.zones[i].id = int(zs[i])
