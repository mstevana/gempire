class_name GeSave
extends RefCounted
## Galactic Empire's save payload (GameDefinition.systems "save"; the slots, files, autosave rotation and the
## game / version check are the shared framework, scripts/save_game.gd). Rules: reveng ge/docs/game_rules.md §9.
## A save is a JSON snapshot of everything the original wrote:
## planet, items, NPCs, world objects (pos/orientation/hidden/solid/var/fx/morph), behaviour-script
## state, zones (with their inside flags), hands, stats, the world-4 visit counter and the animal slots;
## plus steaks (by slot), items still in flight after a throw and the player's transform.
## Format versions: 1 = actor states in table order (positional; written while the table was still built
## script-major, before 2026-10-01); 2 = actors keyed by "object index:script index", objects by index,
## zones with inside flags, steak slots, animals and eggs. Version 1 saves are remapped on load.
## Saves written before the per-game user folders (user files layout 1) have no "game" field; they are GE saves.
## Loading rebuilds the planet, runs the world's init script A(-999, 99) and then applies the snapshot on top
## of it (1B7D:1A09..1A34); param 98 is the original's low-detail init, never run on a load.

const VERSION := 2
const OLDEST_VERSION := 1  # still readable (remapped by apply)


## Planet of a save (the slot picker's "level").
static func level_of(d: Dictionary) -> int:
	return int(d.get("planet", 0))


static func _basis(b: Basis) -> Array:
	return [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z]


static func _unbasis(a: Array) -> Basis:
	return Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8]))


static func _v(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func _unv(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## Snapshot of a running game (`main` = games/ge/scripts/main.gd), without the framework fields
## (SaveGame.capture adds "game" and "version").
static func capture(main) -> Dictionary:
	var objs := []
	for wo: WorldObj in main.world.objects:
		objs.append({
			"index": wo.index, "model": wo.model_name, "id": wo.id,
			"pos": _v(wo.pos), "m": _basis(wo.m), "hidden": wo.hidden, "solid": wo.solid, "var": wo.var_byte,
			"fx": wo.fx, "fx_timer": wo.fx_timer, "fx_param": wo.fx_param, "in_store": wo.in_store, "morph": wo.morph_frame,
			"morph_src": wo.morph_src.name if wo.morph_src else "", "morph_dst": wo.morph_dst.name if wo.morph_dst else "",
		})
	var actors := {}  # keyed: the table order is not a stable identity (it changed once already)
	for a: ActorSystem.Actor in main.actors.actors:
		if a.obj and a.script_index >= 0:
			actors[ActorSystem.key_of(a.obj.index, a.script_index)] = a.to_dict()
	var stats := {}
	for k in SurvivalStats.NAMES:
		stats[k] = main.stats.get(k)
	stats["armour_active"] = main.stats.armour_active
	stats["stun_ticks"] = main.stats.stun_ticks
	var npcs := []
	for n in GameState.npc_table:
		npcs.append(n.duplicate())
	return {
		"planet": GameState.planet, "data_version": GameState.version,
		"planet4_visits": GameState.planet4_visits, "items": GameState.items.duplicate(true), "npcs": npcs,
		"hand": GameState.hand.duplicate(), "armed": main._armed_hand, "current": main._current_hand,
		"stats": stats, "objects": objs, "actors": actors,
		# zone records by record index, with their inside flag (+0x12; the whole records are saved, 0C0D:13EB)
		"zones": main.world.zones.map(func(z): return {"id": int(z.id), "inside": bool(z.get("inside", false))}),
		"steaks": main.animals.steaks.map(func(s): return {"pos": _v(s.pos), "thrown": s.thrown, "slot": int(s.slot)}),
		"animals": _capture_animals(main.animals),  # the animal table [0x2234] (0C0D:17BD)
		# items still in flight (thrown with X, ~0.4 s): not owned and hidden meanwhile, so they would be lost
		"throws": main.combat.projectiles.filter(func(p): return int(p.dtype) == CombatSystem.THROWN \
				and not p.get("used", false)).map(func(p): return {"item": int(p.item),
				"wo": p.wo.index if p.wo else -1, "pos": _v(p.pos), "step": _v(p.step), "ttl": int(p.ttl),
				"tracer": bool(p.tracer)}),
		"player": {"pos": _v(main.player.global_position), "yaw": main.player.rotation.y,
			"pitch": main.player.camera.rotation.x},
		"time": Time.get_datetime_string_from_system(),
		"radar_zoom": main.hud.radar.zoom,
		"locked_body": main._locked_body.index if main._locked_body else -1,
		"journal": Journal.to_dict(),  # remake: clues, story screens read, hints revealed
	}


## Applies a snapshot to a freshly built planet (GameState.load_planet + world + actors already done).
static func apply(main, d: Dictionary) -> void:
	GameState.planet4_visits = int(d.planet4_visits)
	if d.has("journal"):  # older saves keep the current journal
		Journal.from_dict(d.journal)
	GameState.items = d.items
	for it in GameState.items:  # JSON numbers come back as floats
		for k in ["index", "holder", "world_obj", "sound", "kind", "charge", "in_inventory", "param"]:
			it[k] = int(it[k])
	GameState.npc_table.clear()
	GameState.npcs.clear()
	for n in d.npcs:
		for k in n:
			if n[k] is float:
				n[k] = int(n[k])
		GameState.npc_table.append(n)
		GameState.npcs[int(n.obj_index)] = n
	for k in d.hand:
		GameState.hand[k] = int(d.hand[k])
	main._armed_hand = String(d.get("armed", ""))  # restored as state: no switch-on event
	main._current_hand = String(d.get("current", "tool"))  # the current hand [0x17D] (older saves: tool)

	var level_objects: int = main.world.data.objects.size()
	var objs := {}  # object index -> saved state (version 1: the array position is the index)
	for i in d.objects.size():
		var o: Dictionary = d.objects[i]
		objs[int(o.get("index", i))] = o
	# dynamic objects (carried items bound at arrival) are not in the level file: re-create them, with
	# their actors, which bind() gave them at arrival (object-major: they come last)
	var dyn: int = main.world.objects.size()
	while objs.has(dyn):
		var o: Dictionary = objs[dyn]
		var wo: WorldObj = main.world._spawn({"index": dyn, "id": int(o.id), "model": o.model, "pos": o.pos})
		main.world.objects.append(wo)
		main.actors.bind_object(wo)
		dyn += 1
	for i: int in objs:
		if i < 0 or i >= main.world.objects.size():
			continue
		var o: Dictionary = objs[i]
		var wo: WorldObj = main.world.objects[i]
		wo.id = int(o.get("id", wo.id))
		wo.pos = _unv(o.pos)
		wo.m = _unbasis(o.m)
		wo.hidden = o.hidden
		wo.solid = o.solid
		wo.var_byte = int(o["var"])
		wo.fx = int(o.fx)
		wo.fx_timer = int(o.get("fx_timer", 0))  # older saves: effects stay without a timer
		wo.fx_param = int(o.get("fx_param", 0))
		main.vm.track_fx(wo)
		wo.in_store = o.in_store
		if o.morph_src != "":
			wo.morph_src = Model3D.load_model(o.morph_src)
			wo.morph_dst = Model3D.load_model(o.morph_dst)
			wo.set_morph_frame(float(o.morph))
		wo.sync()
		main.apply_fx(wo)  # also clears looks the init script set before the save was applied

	var by_key: Dictionary = main.actors.actor_by_key()
	var acts = d.actors
	if acts is Array:  # version 1: positional, in the table order of the time
		acts = remap_v1_actors(main, acts, objs, level_objects)
	for k in acts:
		if by_key.has(k):
			by_key[k].from_dict(acts[k])  # older saves: pc/wait/velocity/spin/fwd/dir are read, the rest keeps defaults

	var zones: Array = d.zones
	for i in mini(zones.size(), main.world.zones.size()):
		var z = zones[i]
		if z is Dictionary:
			main.world.zones[i].id = int(z.id)
			main.world.zones[i].inside = bool(z.get("inside", false))
		else:  # version 1: the id only (the inside flag stays clear: a zone the player is in enters again)
			main.world.zones[i].id = int(z)

	for s in d.steaks:  # by slot (version 1: in slot order, refilled from slot 0)
		main.animals.drop_steak(_unv(s.pos), s.thrown, int(s.get("slot", -1)))
	if d.has("animals"):
		_apply_animals(main.animals, d.animals)
	for t in d.get("throws", []):  # the flight goes on from where it was (its object stays hidden until it lands)
		var w := int(t.wo)
		var two: WorldObj = main.world.objects[w] if w >= 0 and w < main.world.objects.size() else null
		main.combat.throw_item(int(t.item), two, _unv(t.pos), _unv(t.step), bool(t.tracer))
		main.combat.projectiles[-1].ttl = int(t.ttl)

	for k in SurvivalStats.NAMES:
		main.stats.set(k, int(d.stats[k]))
	main.stats.armour_active = d.stats.armour_active
	main.stats.stun_ticks = int(d.stats.get("stun_ticks", 0))
	main.hud.radar.zoom = int(d.get("radar_zoom", main.hud.radar.zoom))
	var lock := int(d.get("locked_body", -1))  # a tractor beam holding the player (op 0x17)
	main._locked_body = main.world.objects[lock] if lock >= 0 and lock < main.world.objects.size() else null
	main.stats.clamp_stats()

	main.player.global_position = _unv(d.player.pos)
	main.player.rotation.y = float(d.player.yaw)
	main.player.camera.rotation.x = float(d.player.pitch)


## Version 1 saves stored actor states by position in the actor table, which was then built script-major
## (for each script, each matching object: id == script id or index == -script id). Returns them keyed
## like version 2. Objects are bound with their arrival ids: level objects with the level file's id
## (runtime id changes such as a corpse's id 0 came later), dynamic ones with their saved id. A save made
## after a load had no actors for the dynamic objects (they were re-created after binding), so the
## order without them is used when its length matches.
static func remap_v1_actors(main, acts: Array, objs: Dictionary, level_objects: int) -> Dictionary:
	var ids := []
	for i in level_objects:
		ids.append(int(main.world.data.objects[i].id))
	var with_dyn := ids.duplicate()
	var i := level_objects
	while objs.has(i):
		with_dyn.append(int(objs[i].id))
		i += 1
	var order := v1_order(main.world.data.scripts, with_dyn)
	if order.size() != acts.size():
		var level_only := v1_order(main.world.data.scripts, ids)
		if level_only.size() == acts.size():
			order = level_only
	var out := {}
	for k in mini(order.size(), acts.size()):
		out[order[k]] = acts[k]
	return out


## Keys of the old script-major actor table for objects with these ids (index = position).
static func v1_order(scripts: Array, ids: Array) -> Array:
	var keys := []
	for si in scripts.size():
		var sid := int(scripts[si].id)
		for oi in ids.size():
			if int(ids[oi]) == sid or oi == -sid:
				keys.append(ActorSystem.key_of(oi, si))
	return keys


## Animal slots and eggs (the 8-slot table [0x2234] and the slot bytes [0x21E2], 0C0D:17BD), plus the
## round-robin and ageing counters. Scalars are copied as they are; the variant is its table-E index.
static func _capture_animals(an) -> Dictionary:
	var list := []
	for a: Dictionary in an.animals:
		var s := {"pos": _v(a.proxy.pos), "vidx": an.variant_index(a.variant),
			# the animal's object record FX (the original saves its instance records): a corpse keeps its death
			# FX (bit 10 decay), so it turns into its steak when that runs out, as without the save
			"proxy_fx": {"fx": int(a.proxy.fx), "timer": int(a.proxy.fx_timer), "param": int(a.proxy.fx_param)}}
		if int(s.vidx) < 0:
			s["variant"] = a.variant
		for k in a:
			if a[k] is int or a[k] is float or a[k] is bool:
				s[k] = a[k]
		list.append(s)
	# per-slot egg counters [0x21CE] and egg objects [0x2200]; the egg itself is its slot's animal (in "list")
	var eggs := []
	for e: Dictionary in an.eggs:
		eggs.append({"slot": int(e.slot), "ticks": int(e.ticks), "pos": _v(e.pos), "shown": bool(e.shown)})
	return {"list": list, "eggs": eggs, "rr": an._rr, "age_tog": an._age_tog, "age_cnt": an._age_cnt}


static func _apply_animals(an, d: Dictionary) -> void:
	for a in an.animals.duplicate():
		an._remove(a)
	for e in an.eggs.duplicate():
		an._remove_egg(e)
	for s: Dictionary in d.get("list", []):
		var v := _saved_variant(an, s, "variant")
		if v.is_empty():
			continue
		var pos := _unv(s.pos)
		var a: Dictionary = an._spawn_at(pos, v, int(s.age), int(s.slot),
			{"acc": int(s.acc), "dmg": int(s.dmg), "third": int(s.third)}, int(s.speed))
		for k in s:
			if k in ["pos", "vidx", "variant", "proxy_fx"]:
				continue
			var val = s[k]
			if a.has(k) and a[k] is float:
				val = float(val)
			elif (a.has(k) and a[k] is int) or (not a.has(k) and val is float and val == floorf(val)):
				val = int(val)
			a[k] = val
		a.proxy.pos = pos
		a.proxy.m = WorldLoader.yaw_basis(float(a.yaw))
		a.proxy.sync()
		a.prev = [pos, a.proxy.m]
		an._hatchling_scale(a)
		var pfx = s.get("proxy_fx", {})  # older saves: none, so a corpse turns into its steak on the next tick
		if pfx is Dictionary and not pfx.is_empty():
			a.proxy.fx = int(pfx.get("fx", 0))
			a.proxy.fx_timer = int(pfx.get("timer", 0))
			a.proxy.fx_param = int(pfx.get("param", 0))
			if an.host:
				an.host.vm.track_fx(a.proxy)
				an.host.apply_fx(a.proxy)
		if a.dead:  # a corpse: no longer blocks
			a.proxy.root.collision_layer = 0
			if a.proxy.visual.has_method("set_frozen"):
				a.proxy.visual.set_frozen(true)
	for s: Dictionary in d.get("eggs", []):
		if s.has("vidx") or s.has("child"):  # an earlier format: the egg wasn't its slot's animal yet
			var stats := {}
			for k in s.get("stats", {}):
				stats[k] = int(s.stats[k])
			var c: Dictionary = an._lay_egg(_unv(s.pos), _saved_variant(an, s, "child"), stats, int(s.get("speed", -1)), int(s.slot))
			for k in ["mood", "aggression"]:
				if s.has(k) and not c.is_empty():
					c[k] = int(s[k])
		an.restore_egg(int(s.slot), int(s.ticks), _unv(s.pos), bool(s.get("shown", true)))
	an._rr = int(d.get("rr", an._rr))
	an._age_tog = int(d.get("age_tog", an._age_tog))
	an._age_cnt = int(d.get("age_cnt", an._age_cnt))


static func _saved_variant(an, s: Dictionary, key: String) -> Dictionary:
	var vi := int(s.get("vidx", -1))
	return an._variants[vi] if vi >= 0 and vi < an._variants.size() else s.get(key, {})
