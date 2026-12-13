extends Node
## Save/load round trip on real planet data.
## Run: godot --headless --path . res://tests/test_save.tscn

const MainScene := preload("res://scenes/main.tscn")
const MainScript := preload("res://games/ge/scripts/main.gd")

var failures := 0
var checks := 0
## A script error that aborts part of the suite runs fewer checks: that fails too.
const MIN_CHECKS := 26


func _ready() -> void:
	await _autosave_file()
	await _round_trip()
	await _old_format()
	await _slots_and_animals()
	await _corpse_fx()
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	Music.quit(failures)


## (remake QoL) Autosaves are ordinary save files in their own slots (user://<game>/autosave_N.json), never a
## numbered or the quick slot, and read back like any save. The player's autosaves are restored afterwards.
func _autosave_file() -> void:
	var kept := {}
	for slot in range(SaveGame.AUTO_FIRST, SaveGame.AUTO_FIRST + SaveGame.AUTO_SLOTS):
		var sp := SaveGame.path(slot)
		kept[sp] = FileAccess.get_file_as_bytes(sp) if FileAccess.file_exists(sp) else PackedByteArray()
		if FileAccess.file_exists(sp):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(sp))
	var m = await _spawn(2)
	var slot := SaveGame.write_autosave(m)
	var d := SaveGame.read(slot)
	_check("autosave: slot %d at %s, planet %s, seq %s" % [slot, SaveGame.path(slot), d.get("planet"), d.get("auto_seq")],
		slot == SaveGame.AUTO_FIRST and SaveGame.path(slot) == UserPaths.game_file("autosave_1.json", "ge") and int(d.get("planet", 0)) == 2
		and int(d.get("auto_seq", 0)) == 1 and not SaveGame.is_auto(SaveGame.QUICK_SLOT)
		and range(1, PauseMenu.SLOTS + 1).all(func(s): return not SaveGame.is_auto(s)))
	m.queue_free()
	await get_tree().process_frame
	for sp in kept:
		if kept[sp].is_empty():
			if FileAccess.file_exists(sp):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(sp))
		else:
			FileAccess.open(sp, FileAccess.WRITE).store_buffer(kept[sp])


func _spawn(planet: int) -> Node:
	var m := MainScene.instantiate()
	m.planet = planet
	m.test_mode = true
	m.auto_answer = 1
	add_child(m)
	await get_tree().process_frame
	m.stats.godmode = true
	return m


func _round_trip() -> void:
	var m = await _spawn(1)
	# change state everywhere a save must cover
	var door: WorldObj = m.world.resolve(154)[0]
	# behaviour scripts run one instruction per tick: let the door's set-up (16; 1C; 1D; 09) run first
	await get_tree().create_timer(0.5).timeout
	m.vm.object_event(EventVM.Ev.ACTION, door, 99)
	await get_tree().create_timer(2.0).timeout
	var badge := 38                              # "Badge de sortie"
	GameState.item(badge).in_inventory = 1
	GameState.planet4_visits = 1
	var npc: Dictionary = GameState.npc_table[3]
	npc.A = 3
	npc.talk_count = 2
	m.stats.oxygen = 7
	m.stats.charge = 21
	m.stats.stun_ticks = 40
	m.hud.radar.zoom = 32
	m._current_hand = "weapon"                   # M10: the current hand [0x17D] is saved
	m.animals.drop_steak(Vector3(100, 0, 100), true)
	m.player.global_position = Vector3(3, 0.1, -4)
	m.world.zones[1].id += 100                    # a disabled zone
	# an item in flight (X throw, 6 ticks): saved mid-flight it must not be lost
	var thrown_it: Dictionary = GameState.items.filter(func(it): return int(it.holder) == 0 and int(it.world_obj) > 0 \
		and int(it.index) != badge and int(it.kind) != 1)[0]
	var thrown_wo: WorldObj = m.world.objects[int(thrown_it.world_obj)]
	thrown_it.in_inventory = 0
	thrown_wo.hidden = true
	thrown_wo.sync()
	var throw_from := WorldLoader.to_original(Vector3(3, 0.1, -4))
	throw_from.y = CombatSystem.THROW_Y
	m.combat.throw_item(int(thrown_it.index), thrown_wo, throw_from, Vector3(CombatSystem.THROW_SPEED, 0, 0), false)
	m.combat.projectiles[-1].ttl = 4
	var saved: Dictionary = SaveGame.capture(m)
	# through JSON, like a real save file
	saved = JSON.parse_string(JSON.stringify(saved))
	var door_index := door.index
	m.queue_free()
	await get_tree().process_frame

	# fresh game state, then restore
	GameState.load_planet(1)
	GameState.planet4_visits = 0
	MainScript._pending_save = saved
	var r = await _spawn(1)
	var d2: WorldObj = r.world.objects[door_index]
	_check("door restored open (var %d, solid %s, morph %.0f)" % [d2.var_byte, d2.solid, d2.morph_frame],
		d2.var_byte == 1 and not d2.solid and d2.morph_frame >= WorldObj.MORPH_MAX)
	_check("inventory restored (exit badge carried)", int(GameState.item(badge).in_inventory) == 1)
	_check("planet-4 visit counter restored", GameState.planet4_visits == 1)
	var n2: Dictionary = GameState.npc_table[3]
	_check("NPC mood/talk count restored (A=%d, talks=%d)" % [n2.A, n2.talk_count], int(n2.A) == 3 and int(n2.talk_count) == 2)
	_check("stats restored (oxygen %d, charge %d)" % [r.stats.oxygen, r.stats.charge], r.stats.oxygen == 7 and r.stats.charge == 21)
	_check("stun timer and radar zoom restored (%d, %d)" % [r.stats.stun_ticks, r.hud.radar.zoom],
		r.stats.stun_ticks > 30 and r.hud.radar.zoom == 32)
	_check("current hand restored (%s)" % r._current_hand, r._current_hand == "weapon")
	_check("steak restored", r.animals.steaks.size() == 1 and r.animals.steaks[0].thrown)
	_check("player position restored", r.player.global_position.distance_to(Vector3(3, 0.1, -4)) < 0.5)
	_check("disabled zone restored", r.world.zones[1].id >= 100)
	var lasers: Array = r.world.resolve(162)
	_check("restore script ran (laser fences solid again)", lasers.all(func(o): return o.solid))
	var flying: Array = r.combat.projectiles.filter(func(p): return int(p.dtype) == CombatSystem.THROWN)
	var landed_wo: WorldObj = r.world.objects[int(thrown_it.world_obj)]
	_check("thrown item still in flight after the load (%d, ttl %s, hidden %s)" % [flying.size(),
			flying[0].ttl if flying.size() > 0 else -1, landed_wo.hidden],
		flying.size() == 1 and int(flying[0].item) == int(thrown_it.index) and flying[0].wo == landed_wo
		and int(flying[0].ttl) <= 4 and landed_wo.hidden)
	await get_tree().create_timer(0.6).timeout
	_check("thrown item landed after the load (shown %s, flights left %d)" % [not landed_wo.hidden,
			r.combat.projectiles.size()],
		not landed_wo.hidden and r.combat.projectiles.filter(func(p): return int(p.dtype) == CombatSystem.THROWN).is_empty())
	r.queue_free()
	await get_tree().process_frame


## A version-1 save (written before 2026-10-01) holds the actor states by position in the table as it was
## then built, script-major; it must restore them onto the same (object, script) actors in today's
## object-major table. Every actor gets a distinct marker (loop_pc 1000 + its position in the new table).
func _old_format() -> void:
	var m = await _spawn(1)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(m)))
	_check("save format version %d, actors keyed (%d of %d)" % [int(saved.version), saved.actors.size(),
			m.actors.actors.size()],
		int(saved.version) == GeSave.VERSION and GeSave.VERSION >= 2 and saved.actors is Dictionary
		and saved.actors.size() == m.actors.actors.size())
	var keys := []
	for a: ActorSystem.Actor in m.actors.actors:
		keys.append(ActorSystem.key_of(a.obj.index, a.script_index))
	for i in keys.size():
		saved.actors[keys[i]]["loop_pc"] = 1000 + i
	var ids := []
	for o in m.world.data.objects:
		ids.append(int(o.id))
	var order: Array = GeSave.v1_order(m.world.data.scripts, ids)
	var sorted_old := order.duplicate()
	sorted_old.sort()
	var sorted_new := keys.duplicate()
	sorted_new.sort()
	_check("old script-major order differs from the object-major table, same actors (%d)" % order.size(),
		order != keys and sorted_old == sorted_new)
	var old := saved.duplicate(true)
	old.version = 1
	old.actors = order.map(func(k): return saved.actors[k])
	for o in old.objects:
		o.erase("index")
	old.zones = saved.zones.map(func(z): return int(z.id))
	for s in old.steaks:
		s.erase("slot")
	old.erase("animals")
	var f := FileAccess.open(SaveGame.path(5), FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	_check("a version-1 save file is still readable", int(SaveGame.read(5).get("version", 0)) == 1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path(5)))
	m.queue_free()
	await get_tree().process_frame

	GameState.load_planet(1)
	MainScript._pending_save = old
	var r = await _spawn(1)
	var exact := 0
	var wrong := 0
	for a: ActorSystem.Actor in r.actors.actors:
		var want := 1000 + keys.find(ActorSystem.key_of(a.obj.index, a.script_index))
		if a.loop_pc == want:
			exact += 1
		elif a.loop_pc >= 1000:  # (a loop op run since the load may have overwritten a marker)
			wrong += 1
	_check("version-1 actor states land on their own actors (%d exact, %d on a wrong actor, of %d)" % [exact,
			wrong, r.actors.actors.size()],
		wrong == 0 and exact >= r.actors.actors.size() * 9 / 10)
	r.queue_free()
	await get_tree().process_frame


## Steak slots (20, first free, slot 0 reused when full), animal slots, eggs and the zone inside flags
## come back as they were.
func _slots_and_animals() -> void:
	var m = await _spawn(1)
	m.animals.spawning = false
	for a in m.animals.animals.duplicate():
		m.animals._remove(a)
	var me := WorldLoader.to_original(m.player.global_position)
	me.y = 0
	for i in 4:
		m.animals.drop_steak(me + Vector3(50 + i * 10, 0, 0), false)
	m.animals.take_steak(m.animals.steaks[1])
	m.animals.take_steak(m.animals.steaks[1])  # slots 1 and 2 free: {0, 3}
	var an: Dictionary = m.animals._spawn_at(me + Vector3(0, 0, 80), m.animals._variants[2], 50, 6,
		{"acc": 3, "dmg": 4, "third": 5}, 2)
	an.hp = 17
	an.mood = 13
	an["traced"] = true
	m.animals._lay_egg(me + Vector3(0, 0, -80), m.animals._variants[1], {"acc": 2, "dmg": 2, "third": 2}, -1, 7)
	m.animals.eggs.filter(func(e): return int(e.slot) == 7)[0].ticks = 7  # the slot's egg counter
	var zi := -1
	for i in m.world.zones.size():
		if int(m.world.zones[i].id) == 99:  # MONDE1: zone 99 covers the whole map (never raises events)
			zi = i
			break
	m.world.zones[zi].inside = true
	var saved: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(m)))
	m.queue_free()
	await get_tree().process_frame

	GameState.load_planet(1)
	MainScript._pending_save = saved
	var r = await _spawn(1)
	var slots: Array = r.animals.steaks.map(func(s): return int(s.slot))
	_check("steak slots restored (%s)" % [slots], slots == [0, 3])
	r.animals.drop_steak(me + Vector3(0, 0, 40), false)
	_check("next steak takes the first free slot (1)", r.animals.steaks.map(func(s): return int(s.slot)) == [0, 1, 3])
	var a2: Array = r.animals.animals.filter(func(a): return int(a.slot) == 6)
	_check("animal slot restored (%s)" % [a2.map(func(a): return [a.hp, a.mood, a.age, a.acc, a.get("traced"), a.vidx])],
		a2.size() == 1 and int(a2[0].hp) == 17 and int(a2[0].mood) == 13 and int(a2[0].age) == 50 and int(a2[0].acc) == 3
		and a2[0].get("traced", false) and int(a2[0].vidx) == 2 and a2[0].proxy.pos.distance_to(me + Vector3(0, 0, 80)) < 20)
	# an egg is its slot's animal (age 0) plus the slot's egg counter and egg object
	var e2: Array = r.animals.eggs.filter(func(e): return int(e.slot) == 7)
	var c2: Array = r.animals.animals.filter(func(a): return int(a.slot) == 7)
	_check("egg restored (%s, %s)" % [e2.map(func(e): return [e.ticks, e.shown]), c2.map(func(a): return [a.age, a.vidx])],
		e2.size() == 1 and int(e2[0].ticks) <= 7 and int(e2[0].ticks) >= 5 and e2[0].shown
		and c2.size() == 1 and int(c2[0].age) == 0 and int(c2[0].vidx) == 1)
	_check("zone inside flag restored", zi >= 0 and r.world.zones[zi].get("inside", false))
	r.queue_free()
	await get_tree().process_frame


## A dead animal keeps its death FX (bit 10) through a save, so it stays a corpse until the FX runs out and
## only then turns into its steak (the original saves the animal's object record); a save without
## "proxy_fx" (older) gives the steak on the next tick, as before.
func _corpse_fx() -> void:
	var m = await _spawn(1)
	m.animals.spawning = false
	for a in m.animals.animals.duplicate():
		m.animals._remove(a)
	var me := WorldLoader.to_original(m.player.global_position)
	me.y = 0
	var an: Dictionary = m.animals._spawn_at(me + Vector3(0, 0, 80), m.animals._variants[2], 50, 5)
	m.animals._kill(an)
	an.proxy.fx = 1 << 10
	an.proxy.fx_param = 0x7E0  # long enough to outlast the load (decays 0x20 per 70 ms step)
	an.proxy.fx_timer = 0x7E0
	m.vm.track_fx(an.proxy)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(m)))
	m.queue_free()
	await get_tree().process_frame

	var old: Dictionary = saved.duplicate(true)
	for s in old.animals.list:
		s.erase("proxy_fx")
	GameState.load_planet(1)
	MainScript._pending_save = saved
	var r = await _spawn(1)
	r.animals.spawning = false
	await get_tree().create_timer(0.3).timeout
	var c: Array = r.animals.animals.filter(func(a): return int(a.slot) == 5)
	_check("corpse keeps its death FX after a load (%s, %d steaks)" % [c.map(func(a): return [a.dead, a.proxy.fx,
			a.proxy.fx_param]), r.animals.steaks.size()],
		c.size() == 1 and c[0].dead and (int(c[0].proxy.fx) & (1 << 10)) != 0 and int(c[0].proxy.fx_param) > 0
		and r.animals.steaks.is_empty())
	if c.size() == 1:
		c[0].proxy.fx_param = 0x20  # let it run out
		c[0].proxy.fx_timer = 0x20
	await get_tree().create_timer(0.4).timeout
	_check("the restored corpse turns into its steak when its FX runs out (%d steaks)" % r.animals.steaks.size(),
		r.animals.animals.filter(func(a): return int(a.slot) == 5).is_empty() and r.animals.steaks.size() == 1)
	r.queue_free()
	await get_tree().process_frame

	GameState.load_planet(1)
	MainScript._pending_save = old
	r = await _spawn(1)
	r.animals.spawning = false
	await get_tree().create_timer(0.3).timeout
	_check("older save (no proxy_fx): the corpse gives its steak at once (%d steaks)" % r.animals.steaks.size(),
		r.animals.animals.filter(func(a): return int(a.slot) == 5).is_empty() and r.animals.steaks.size() == 1)
	r.queue_free()
	await get_tree().process_frame


func _check(what: String, ok: bool) -> void:
	checks += 1
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1
