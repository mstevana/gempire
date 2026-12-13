class_name AgeLevelRuntime
extends Node
## One AGE level's script layer: the event VM (AgeEventVM), the behaviour VM (AgeActorSystem), the message
## line / monologue queue (AgeMonologue), the NPC table, the timers and the day/night blend, ticking in the
## original's 70 ms steps. It owns no 3D or 2D drawing: it changes the world objects (WorldObj state in
## original units) and tells the presentation what to do through signals. The host scene (3D levels) and the
## 2D rooms create one per level, usually through AgeTravel, which also handles the level changes.
##
## Entry points for the host and the rooms (README "AGE scripts and travel"):
##   setup(level, state, world = null)   world: the host's WorldLoader, or null for a headless AgeScriptWorld
##   start(snapshot = {})                 binds the actors, restores a cached level, runs the entry action
##   step()                               one 70 ms tick (process_ticks drives it from _process when true); it
##                                        starts with the player's zone test (player_zone_tick, 0600:0C33)
##   run_trigger(level, index)            runs trigger `index` of the level's table (rooms, tools)
##   hotspot_click(i)                     a click on 2D hotspot i: A(-(1000 + i), click action)
##   object_action(obj_index, code)       A(-obj, code): use / item use (kind) / talk (0x4D) ...
##   world_action(code)                   A(WORLD, code), e.g. 70 for the right button in a 2D view
##   zone_enter(record) / zone_leave(record) / zone_contact(zone_id, mover_key) / hit(key, kind)
##   item_event(item, param)              O(item, param): 1 picked up, 2 dropped
##   anim_finished(seq)                   the 2D sequencer reached the end of seq (flags 2 / 8 follow-ups)
##   talk()                               the Communication key while a monologue plays (next line)
##   snapshot() / night_blend() / palette_overrides

signal message_line(text: String, speaker: String)
signal sound_requested(snd: int, count: int, rate: int, music_fx: bool)
signal sound_bank(snd: int, loaded: bool)
signal anim_requested(op: int, seq: int, flags: int, link: int)
signal hotspot_changed(i: int, enabled: bool)
signal picture_requested(name: String, y: int, h: int)
signal sheet_reload(name: String)
signal view_mode_changed(mode: int, switched: bool)
signal palette_changed(idx: int, r: int, g: int, b: int)
signal daylight_changed(blend: float)
signal level_requested(level: String, cache_current: bool)
signal frozen_changed(frozen: bool)
signal riding_changed(riding: bool)
## At the start of every tick, before the player's zone test and the actors (AgeMainScripts folds the player's own
## turning while riding into the id-1 object here: 07B9:0B88 turns it before the riding test at 07B9:0BA4).
signal tick_started
signal object_moved(obj: WorldObj)
## A cached snapshot was put back (before the re-entry actions): scene hosts place their player on the restored
## id-1 object (116C:0B69: the player's position and heading come back with SAVED.GAM).
signal restored
signal fx_changed(obj: WorldObj)
signal sprite_frame_changed(model_name: String, frame: int)
signal camera_changed(cutscene: bool)
## SET_CLICK_ACTION: the action code 2D clicks now send (the room shows it).
signal click_action_changed(code: int)
signal player_died
signal game_ended
## The player is inside turret zone 300 + n (0600:0E0A): object n may fire at it (AgeCombat.turret).
signal turret_zone(obj_index: int)

const TICK_MS := 70.0
## "YOU'RE DEAD!" (ALL string 15) stays 15 frames, then level M9_00 (14D0:044C..04D3).
const DEATH_FRAMES := 15
const DEATH_LEVEL := "M9_00"
const STR_DEAD := 15
## Headless 2D animations (no sequencer attached): a non-looping sequence "ends" after this many ms.
const HEADLESS_ANIM_MS := 1000.0

var level := ""
var level_data := {}
var is_2d := false
var planet := 0
var state: Object          # AgeState (Game.state()) or any object with its API
var world: WorldLoader
var actors: AgeActorSystem
var vm: AgeEventVM
var monologue: AgeMonologue
var stats: Object
## NPC table (38-byte records as dicts: hp, obj_index, mode, held_item, fire_period, sway_period, ...).
var npcs: Array = []
var frozen := false
var riding := false
var dead := false
var _death_frames := 0
## The level change asked by EXTERN 4 / 5 (or death / Esc): {"level", "cache"}; AgeTravel performs it.
var pending_level := {}
## 2D presentation state the rooms read: hotspot enable flags, animation sequences {flags, link, running},
## the picture swaps (PICTURE op) and the palette overrides (PALETTE op, idx -> [r, g, b]).
var hotspots := {}
var anims := {}
var pictures: Array = []
var palette_overrides := {}
var sounds_loaded := {}
var sounds_played: Array = []
## IF_YESNO's answer: a test's Callable(prompt) -> bool (may await) when set, else the presentation shell's
## question (`yes_no_host.ask_yes_no`, AgeShell: the original's key loop, world frozen), else yes (no shell:
## headless tools, the script tests).
var yes_no: Callable
var yes_no_host: Object
## True when a 2D sequencer reports animation ends; false = headless (ends after HEADLESS_ANIM_MS).
var sequencer_attached := false
## When true, _process runs step() every 70 ms of real time.
var process_ticks := false
## The runtime advances AgeState's clock in step(); a host that ticks the clock itself sets it false.
var drive_clock := true
var ticks := 0
## The player's zone test (0600:0C33, run from the player routine 07B9:04CB every tick): on by default (the
## original always runs it); `player_zone_gate` (host: Callable() -> bool) answers false while the host's own
## gates hold (the missile camera flies, --noclip = the debug "No Collision"). Frozen and riding are tested here.
var player_zones := true
var player_zone_gate: Callable
## The per-record "player inside" flag (zone record byte +0x12), kept in the level cache as SAVED.GAM does.
var zone_inside := PackedByteArray()
var _acc := 0.0
var _busy := false
var _anim_left := {}
var _last_blend := -1.0
var _restored := false
var _owns_world := false


func _exit_tree() -> void:
	if _owns_world and is_instance_valid(world) and not world.is_inside_tree():
		world.free()


## Builds the level: logic data (AgeState.load_level, else the staging export), the world (`p_world`, or a
## headless AgeScriptWorld from the level's .3DW JSON), the VMs, the NPC table and the monologue.
func setup(p_level: String, p_state: Object, p_world: WorldLoader = null) -> void:
	level = p_level
	state = p_state if p_state else AgeState.new()
	stats = AgeScriptStats.of(state)
	_ensure_items()
	level_data = state.load_level(level) if state.has_method("load_level") else {}
	if level_data.is_empty():
		level_data = AgeData.level(level).duplicate(true)
		level_data["messages_all"] = level_data.get("messages", {})
		level_data["messages"] = AgeState._lang_list(level_data.messages_all)
		if "level_data" in state:
			state.level_data = level_data
			state.level = level
			state._bind_items_to_level()
	is_2d = String(level_data.get("kind", "3d")) == "2d"
	planet = int(level_data.get("planet", int(level.substr(1, 1))))
	if p_world:
		world = p_world
		_owns_world = false
	else:
		_owns_world = true
		var sw := AgeScriptWorld.new()
		sw.load_age(AgeData.world(String(level_data.get("world_json", level + ".json")).get_basename()).duplicate(true))
		world = sw
	npcs = []
	for e in level_data.get("entities", []):
		var n: Dictionary = e.duplicate(true)
		n["rt_dormant"] = 1                       # 1631:05C5
		if int(n.get("f1F", 0)) != 0:
			n["rt_fire_delay"] = 0
		npcs.append(n)
	monologue = AgeMonologue.new()
	monologue.is_2d = is_2d
	monologue.planet = planet
	monologue.player_pos = player_pos
	monologue.load_dialogue(AgeState._letter())
	monologue.line_changed.connect(func(t, s): message_line.emit(t, s))
	actors = AgeActorSystem.new()
	actors.name = "Actors"
	add_child(actors)
	actors.set_process(false)  # after entering the tree (a script's _process is switched on at ready): step() ticks it
	actors.bind(world)
	actors.player = player_obj()
	actors.camera = actors.player
	actors.sequence_ended.connect(_on_sequence_ended)
	actors.world_event.connect(_on_actor_event)
	actors.sprite_frame_changed.connect(func(m, f): sprite_frame_changed.emit(m, f))
	actors.sequence_started.connect(_on_sequence_started)
	vm = AgeEventVM.new()
	vm.name = "EventVM"
	add_child(vm)
	vm.set_process(false)
	vm.setup(self, level_data)


## The AGE item table comes from ALL.json; fill it from the staging export when the data copy is missing.
func _ensure_items() -> void:
	if "items" in state and state.items.is_empty() and state.has_method("_reset_items"):
		state.all_data = AgeData.all_dat()
		state._reset_items()


## Binds and enters the level: the item placeholders follow the global item table, the energy bonus (params
## +0x2A) is added to stat 5 (clamped to 79), a cached snapshot is restored, then the entry action runs:
## A(WORLD, 99) fresh, A(WORLD, re-entry code) + A(WORLD, 89) restored.
func start(snapshot := {}) -> void:
	# the loader restores only 3D levels (116C:1A26..1A37: mode != -2 and [0x25D8])
	_restored = not snapshot.is_empty() and not is_2d
	# gvar100 ([0x254F]) asks the level loader for the M2_09 "BIT01" interlude before the next level (0357:1591..
	# 15A3; the SQ switch's flag): only M5_00 sets it, on the drop at the fortress. Every level load consumes it,
	# a save's load too (0357:1552); DOSBox 2026-10-04: the interlude played, then M2_00 with gvar100 = 0.
	# The interlude itself is AgeInterlude (scene hosts, through AgeTravel.leave) / AgeInterludePlay (AgeTravel.enter),
	# which clear it before this; here it covers the other entries (a save's load, a direct start).
	if state.has_method("get_var") and int(state.get_var(100)) != 0:
		state.set_var(100, 0)
	_place_items()
	var params: Array = level_data.get("params", [])
	# the energy bonus is a new game's only (116C:19D1: mode -2): the run's first level
	var first_level: bool = "previous_level" in state and String(state.previous_level) == ""
	if params.size() > 21 and first_level and not _restored:
		var e: int = stats.get_stat(AgeScriptStats.ENERGY) + int(params[21])
		stats.set_stat(AgeScriptStats.ENERGY, mini(e, AgeScriptStats.ENERGY_MAX))
	if _restored:
		restore(snapshot)
	_emit_daylight()
	await vm.world_start(_restored)
	if _restored:
		show_restored_gates()


## Items whose home is this level: the placeholder object shows only while the item lies here, not carried
## (1631:1183 / 1260).
func _place_items() -> void:
	if not "items" in state:
		return
	var code := int(level_data.get("level_code", -1))
	for it in state.items:
		if int(it.get("home_level", -1)) != code:
			continue
		var o := _obj(int(it.get("home_obj", -1)))
		if o:
			o.hidden = not (int(it.get("level", -1)) == code and int(it.get("in_inventory", 0)) == 0)
			o.sync()
	_bind_carried_items(code)


## The level loader's item pass (116C:0632..07C3) for every item the player carries (record +8 != 0): in its
## home level its object word (+0) is the home object (+0x10); in any other level an object is APPENDED to the
## world (count +0x1C incremented) pointing at the item's OBJ.3DW catalogue entry (+0x12: its model and its id,
## from OBJ.3DW's id table) and the word holds the new index. So the selector's events A(-word, 0x54 / 0x55)
## (07B9:0000) and a throw find an object with the item's catalogue id in every level: M2_00's T135 (key id 839,
## the Gravitik bomb switched on: gvar18 = 2, the ending) has no object of its own. Fix 2026-10-09 (the AGE
## walkthrough): carried items had no object outside their home level, so the bomb's switch-on matched nothing
## and the game could not be finished.
func _bind_carried_items(code: int) -> void:
	if world == null:
		return
	var cat: Array = AgeData.world("OBJ").get("objects", [])
	for it in state.items:
		if int(it.get("in_inventory", 0)) == 0 or int(it.get("holder", 0)) >= 10:
			continue
		if int(it.get("home_level", -1)) == code:
			it["world_obj"] = int(it.get("home_obj", -1))
			continue
		var ci := int(it.get("obj_catalogue_index", -1))
		if ci < 0 or ci >= cat.size():
			continue
		var c: Dictionary = cat[ci]
		var d := {"index": world.objects.size(), "id": int(c.id), "model": String(c.get("model", "NULOS.3D")),
			"pos": c.pos, "matrix": c.get("matrix", [[16384, 0, 0], [0, 16384, 0], [0, 0, 16384]])}
		var wo: WorldObj
		if world is AgeScriptWorld:
			wo = WorldObj.new()
			wo.index = int(d.index)
			wo.id = int(d.id)
			wo.model_name = String(d.model)
			wo.pos = Vector3(d.pos[0], d.pos[1], d.pos[2])
			wo.m = world._orig_basis(d)
			wo.init_pos = wo.pos
			wo.init_m = wo.m
			wo.solid = false
		else:
			wo = world._spawn(d)
			wo.solid = false
		wo.hidden = true   # carried: not drawn until thrown
		wo.sync()
		world.objects.append(wo)
		it["world_obj"] = wo.index


func _process(delta: float) -> void:
	if not process_ticks:
		return
	_acc += delta * 1000.0
	if _acc >= TICK_MS and not _busy:
		_acc -= TICK_MS
		step()


## One 70 ms tick: behaviour scripts and sequences, FX decay, event timers (AFTER2 / AFTER / EV / AT), the
## message line, 2D animations without a sequencer, the clock and the death sequence.
func step() -> void:
	if _busy:
		return
	_busy = true
	ticks += 1
	tick_started.emit()
	await player_zone_tick()
	await bump_tick()
	actors.tick()
	vm.fx_step()
	await vm.advance(TICK_MS)
	monologue.advance(TICK_MS)
	if not sequencer_attached:
		for seq in _anim_left.keys():
			_anim_left[seq] = float(_anim_left[seq]) - TICK_MS
			if float(_anim_left[seq]) <= 0.0:
				_anim_left.erase(seq)
				await anim_finished(int(seq))
	if drive_clock and state.has_method("tick_clock"):
		state.tick_clock(TICK_MS / 1000.0)
	_emit_daylight()
	_death_step()
	_busy = false


## The player's zone test (0600:0C33, called at 07B9:0D36 after the player's step). Skipped while the player
## routine does not run or stops early: frozen (EXTERN 10 / death, [0x863], 14D0:0778), riding a carrier
## ([0x1B1], 07B9:0BA4), the missile camera ([0x1B2], 07B9:04F3) and the debug "No Collision" ([0x1B0],
## 07B9:0D15) (the last two through `player_zone_gate`). It runs every tick whether the player moved or not.
## The position is read once, before the loop (the object's integer x / z), as is the record count; each record:
##   * id 100..199 (enabled event zones; ZONE_OFF makes them 200..299, skipped, the flag kept) and id >= 300;
##   * inside = x1 <= x <= x2 and z1 <= z <= z2 (inclusive);
##   * inside, id >= 300: turret zone (object id - 300 fires, `turret_zone`), nothing else;
##   * inside, 100..199: Z(id, -player index) every tick (1631:30AB: the first contact trigger on the id whose
##     w4 filter matches), then, if the record's flag is 0, flag = 1 and ZI(record) (1631:2BDA);
##   * outside and the flag set: flag = 0 and ZO(record) (1631:2C6B).
## So a zone switched off while the player is inside fires no leave (its flag stays 1): switched on again
## with the player still inside, it fires no new enter; with the player gone, the leave fires then.
func player_zone_tick() -> void:
	if not player_zones or is_2d or frozen or riding or dead or world == null:
		return
	if player_zone_gate.is_valid() and not bool(player_zone_gate.call()):
		return
	var zones: Array = world.zones
	var n := zones.size()
	if zone_inside.size() != n:
		zone_inside.resize(n)
	var me := player_obj()
	var px := floori(me.pos.x)   # the object's integer x / z = the 24.8 position >> 8 (floor, also below 0)
	var pz := floori(me.pos.z)
	var key := -me.index
	for i in n:
		var z = zones[i]
		var id := int(z.id)
		if id < 300 and (id < 100 or id >= 200):
			continue
		if px >= int(z.x1) and px <= int(z.x2) and pz >= int(z.z1) and pz <= int(z.z2):
			if id >= 300:
				turret_zone.emit(id - 300)
				continue
			await vm.zone_contact(id, key)
			if zone_inside[i] == 0:
				zone_inside[i] = 1
				await vm.zone_enter(i)
		elif zone_inside[i] != 0:
			zone_inside[i] = 0
			await vm.zone_leave(i)


## The bump event A(-index, 97) (14D0:0802..08FF, in every main-loop tick after the zone / collision test, the
## active tool and the mines): for every object in the drawn list [0x4186] whose position node is not kind 3
## (the 3DW "static_yaw" objects), |x - view x| < R + params 0x14 and |z - view z| < R + params 0x14 (R = the
## model's radius, +0x12 = .3D header word 5 / the sprite's radius; params 0x14 = 15 in M1_00 / M2_00 / M4_01,
## 50 in M1_01, 10 in M4_00; integer units, strict) raises A(-index, 0x61), which 1631:2DFF looks up in the "near" list [0x280E] only (the action
## triggers with param 97). It is a proximity test, not a contact one: no solidity test, every tick while near
## (the scripts guard themselves with their var byte), for any object, and only around the view ([0x2602] =
## the id-1 object, or the missile camera while it flies: `bump_origin`). The drawn list (2CAA:003E..0386) is
## every shown object (instance flag 0x8000), in index order, with |dx| and |dz| from the camera below its R +
## the view range [0xD26], cut at 64 entries (2CAA:036A). Not modelled: the per-model draw limit (header word
## 7, only with the detail toggle [0xD21] off; every bump object's is >= 200 or none), the list's cache (rebuilt
## when the camera moves or every [0xD35] frames) and [0xD26]'s frame-rate adaptation (the .3DW's range here).
## Not gated by frozen / riding / death: the loop has no gate (14D0:07F5..0906). Before 2026-10-13 it was not
## ported at all: no bump trigger ever ran (the M1_00 inflatable barriers, the magnets' stash, ...).
var bump_origin: Callable
const DRAWN_MAX := 64
## Every A(-index, 97) raised, [tick, index] (tests); capped.
var bumps: Array = []


func bump_tick() -> void:
	if is_2d or world == null or vm == null or vm.near_actions.is_empty():
		return
	var params: Array = level_data.get("params", [])
	var margin := int(params[10]) if params.size() > 10 else 15
	var me := player_obj()
	var org: Vector3 = bump_origin.call() if bump_origin.is_valid() else me.pos
	var ox := floori(org.x)
	var oz := floori(org.z)
	for i in drawn_list():
		var o: WorldObj = world.objects[i]
		if o == me or _node_kind(i) == 3:
			continue
		var r := _model_radius(o) + margin
		if absi(floori(o.pos.x) - ox) < r and absi(floori(o.pos.z) - oz) < r:
			if bumps.size() < 4096:
				bumps.append([ticks, i])
			await vm.action(-i, AgeEventVM.ACT_NEAR)


## The drawn list [0x4186] (2CAA:003E..0386): object indexes, in order, of the shown objects within their radius
## + the view range of the camera on x and z (strict), at most DRAWN_MAX.
func drawn_list() -> Array:
	var out: Array = []
	var c := camera_obj()
	var cx := floori(c.pos.x)
	var cz := floori(c.pos.z)
	var vr := view_range()
	for o in world.objects:
		if o.hidden or o.in_store:
			continue
		var r := _model_radius(o) + vr
		if absi(floori(o.pos.x) - cx) < r and absi(floori(o.pos.z) - cz) < r:
			out.append(o.index)
			if out.size() >= DRAWN_MAX:
				break
	return out


## The model's radius (model +0x12): .3D header word 5, or the sprite model's radius word. A headless world
## (AgeScriptWorld) has no models on its objects: the file's header is read by name (cached).
static var _radius_by_name := {}
static func _model_radius(o: WorldObj) -> int:
	var md: Model3D = o.model
	if md == null:
		var n := o.model_name.to_upper()
		if n == "":
			return 0
		if not _radius_by_name.has(n):
			var lm := Model3D.load_model(n) if FileAccess.file_exists(Model3D.model_dir() + n) else null
			_radius_by_name[n] = 0 if lm == null else (int(lm.sprite.get("radius", 0)) if lm.is_sprite() else lm.radius())
		return int(_radius_by_name[n])
	if md.is_sprite():
		return int(md.sprite.get("radius", 0))
	return md.radius()


## The object's position-node kind (instance byte 0; the .3DW object type: 0 matrix, 1 fixed, 2 yaw, 3 static yaw).
func _node_kind(i: int) -> int:
	var objs = world.data.get("objects", []) if world.data is Dictionary else []
	return int(objs[i].get("type", 0)) if i < objs.size() and objs[i] is Dictionary else 0


## Runs n ticks (tests, tools).
func run_ticks(n: int) -> void:
	for i in n:
		if not pending_level.is_empty():
			return
		await step()


# ---------------------------------------------------------------- entry points

func run_trigger(p_level: String, index: int) -> void:
	if p_level != level:
		push_warning("AgeLevelRuntime: trigger of %s asked while %s runs" % [p_level, level])
		return
	await vm.run_trigger_index(index)


func hotspot_click(i: int) -> void:
	await vm.hotspot_click(i)


func object_action(obj_index: int, code: int) -> void:
	await vm.action(-obj_index, code)


func world_action(code: int) -> void:
	await vm.action(AgeEventVM.WORLD_KEY, code)


func zone_enter(record: int) -> void:
	await vm.zone_enter(record)


func zone_leave(record: int) -> void:
	await vm.zone_leave(record)


func zone_contact(zone_id: int, mover_key: int) -> void:
	await vm.zone_contact(zone_id, mover_key)


func hit(key: int, kind: int) -> void:
	await vm.hit(key, kind)


func item_event(item: int, param: int) -> void:
	await vm.item_event(item, param)


func talk() -> void:
	monologue.hurry()


## The 2D sequencer finished sequence `seq` (0357:06D4): flags 2 start the linked sequence, flags 8 CALL the
## linked label; a looping sequence (flags 1) never ends.
func anim_finished(seq: int) -> void:
	var a: Dictionary = anims.get(seq, {})
	if a.is_empty():
		return
	a.running = false
	var flags := int(a.flags)
	if flags & 2:
		anim(0x33, int(a.link), 0, 0)
	if flags & 8:
		await vm.label(int(a.link))


# ---------------------------------------------------------------- host interface used by the VMs

func show_message(t: String) -> void:
	if t == "":
		monologue.clear_line()
	else:
		monologue.show(t)


func ask_yes_no(p: String) -> bool:
	if yes_no.is_valid():
		return await yes_no.call(p)
	if yes_no_host != null and is_instance_valid(yes_no_host) and yes_no_host.has_method("ask_yes_no"):
		return await yes_no_host.ask_yes_no(p)
	return true


func play_sound(snd: int, count: int, rate: int, music_fx := false) -> void:
	sounds_played.append(snd)
	sound_requested.emit(snd, count, rate, music_fx)


func sound_load(n: int) -> void:
	sounds_loaded[n] = true
	sound_bank.emit(n, true)


func sound_free(n: int) -> void:
	sounds_loaded.erase(n)
	sound_bank.emit(n, false)


func apply_fx(o: WorldObj) -> void:
	fx_changed.emit(o)


## Drawn = present and within the view range of the camera (3D); every present object in a 2D view.
func is_drawn(o: WorldObj) -> bool:
	if o == null or o.hidden:
		return false
	if is_2d:
		return true
	var c := camera_obj()
	if c == null:
		return true
	var r := float(view_range())
	return absf(o.pos.x - c.pos.x) <= r and absf(o.pos.z - c.pos.z) <= r


func player_obj() -> WorldObj:
	if world is AgeScriptWorld:
		var p: WorldObj = (world as AgeScriptWorld).player_obj()
		if p:
			return p
	for o in world.objects:
		if o.id == 1:
			return o
	return world.objects[0] if not world.objects.is_empty() else WorldObj.new()


func camera_obj() -> WorldObj:
	return actors.camera if actors and actors.camera else player_obj()


func player_pos() -> Vector3:
	return player_obj().pos


func view_range() -> int:
	return int(world.data.get("header", {}).get("view_range", 20000))


func object_placed(o: WorldObj) -> void:
	object_moved.emit(o)


func request_level(p_level: String, cache_current: bool) -> void:
	pending_level = {"level": p_level, "cache": cache_current}
	level_requested.emit(p_level, cache_current)


func is_dead() -> bool:
	return dead


func end_game() -> void:
	game_ended.emit()


func set_frozen(on: bool) -> void:
	frozen = on
	frozen_changed.emit(on)


func set_riding(on: bool) -> void:
	riding = on
	riding_changed.emit(on)


## ANIM_START / ANIM_SET / ANIM_STOP / ANIM_RESUME (1631:21B5 / 2250 / 226F): the 2D overlay sequence table.
func anim(op: int, seq: int, flags: int, link: int) -> void:
	var a: Dictionary = anims.get(seq, {"flags": 0, "link": 0, "running": false})
	match op:
		0x33:
			a.flags = flags
			a.link = link
			a.running = true
			if not sequencer_attached and not (flags & 1):
				_anim_left[seq] = HEADLESS_ANIM_MS
		0x34:
			a.flags = flags
			a.link = link
		0x35:
			a.running = false
			_anim_left.erase(seq)
		0x36:
			a.running = true
	anims[seq] = a
	anim_requested.emit(op, seq, flags, link)


func click_action_set(code: int) -> void:
	click_action_changed.emit(code)


## Sound file of SOUND n: < 100 the level's list, >= 100 ALL.DAT's ("<priority digit><NAME>.SND") ->
## [name, priority], or [] (0 / none).
func sound_entry(n: int) -> Array:
	var list: Array = level_data.get("sounds", [])
	var s := ""
	if n >= 100:
		var g: Array = state.all_data.get("sounds", []) if "all_data" in state else AgeData.all_dat().get("sounds", [])
		s = String(g[n - 100]) if n - 100 < g.size() else ""
	elif n > 0 and n < list.size():
		s = String(list[n])
	if s.length() < 2:
		return []
	return [s.substr(1).get_basename(), int(s.substr(0, 1))]


func hotspot(i: int, on: bool) -> void:
	hotspots[i] = on
	hotspot_changed.emit(i, on)


func picture(pic: String, y: int, h: int) -> void:
	pictures.append({"name": pic, "y": y, "h": h})
	picture_requested.emit(pic, y, h)


func reload_sheet(sheet: String) -> void:
	sheet_reload.emit(sheet)


func view_mode_set(m: int, switched: bool) -> void:
	view_mode_changed.emit(m, switched)


func palette(idx: int, r: int, g: int, b: int) -> void:
	if idx == 20:
		palette_overrides.clear()
	elif idx >= 0 and idx < 16:
		palette_overrides[idx] = [r, g, b]
	palette_changed.emit(idx, r, g, b)


## EXTERN 12 (1631:3A96): every dead NPC and dead creature is hidden.
func hide_dead() -> void:
	for n in npcs:
		if int(n.get("hp", 1)) == 0:
			var o := _obj(int(n.get("obj_index", -1)))
			if o:
				o.hidden = true
				o.sync()


## Whether item i is in one of the hand slots (the AGE HUD owns them; none headless).
func item_in_hand(i: int) -> bool:
	return AgeSelector.holds_item(state, i)  # AGE gameplay hook: the selector's three slots (AgeSelector)


func _obj(i: int) -> WorldObj:
	return world.objects[i] if i >= 0 and i < world.objects.size() else null


# ---------------------------------------------------------------- actor events, death, daylight

func _on_sequence_started(_seq_id: int, _target: WorldObj, cut: bool) -> void:
	if cut:
		camera_changed.emit(true)


func _on_sequence_ended(seq_id: int, cut: bool) -> void:
	if cut:
		camera_changed.emit(false)
	await vm.seq_event(AgeEventVM.E_SEQ_ES, seq_id)


## Behaviour op 0x17 d (1DEE:1A21 cmd 0).
func _on_actor_event(o: WorldObj, d: int) -> void:
	if d >= 100:
		await vm.seq_event(AgeEventVM.E_SEQ_EP, d)
		return
	match d:
		1:
			set_riding(true)
		2:
			# solid again; a player standing inside it is crushed (survival -300, 1DEE:1C82..1DC3)
			if not o.hidden:
				o.turn_solid()
				var p := player_pos()
				var half := 20.0
				if absf(p.x - o.pos.x) < half and absf(p.z - o.pos.z) < half and not riding:
					stats.set_stat(AgeScriptStats.SURVIVAL, -300)
		3:
			if not o.hidden:
				o.solid = false
				o.sync()
		4, 5:
			set_riding(false)
		_:
			pass  # 6 / 7: view pitch and camera flags of the ride ([0x965], [0x1AE]); the host's camera


## Survival 0 (14D0:0F5D): "YOU'RE DEAD!" for 15 frames with the controls frozen, then M9_00 (not cached).
func _death_step() -> void:
	if not dead:
		if stats.get_stat(AgeScriptStats.SURVIVAL) <= 0 and level != DEATH_LEVEL:
			dead = true
			_death_frames = DEATH_FRAMES
			set_frozen(true)
			if state.has_method("global_message"):
				monologue.show(state.global_message(STR_DEAD))
			player_died.emit()
		return
	if _death_frames > 0:
		_death_frames -= 1
		if _death_frames == 0 and pending_level.is_empty():
			request_level(DEATH_LEVEL, false)


## The day/night blend (0 day .. 1 night) the palette / lighting follows: the clock's night weight / 32.
func night_blend() -> float:
	var w: int = state.night_weight() if state.has_method("night_weight") else 0
	return w / 32.0


func _emit_daylight() -> void:
	var b := night_blend()
	if b != _last_blend:
		_last_blend = b
		daylight_changed.emit(b)


# ---------------------------------------------------------------- per-level cache

## Gates / doors whose morph a cache or save restore gave back (AgeActorSystem.restored_morphs): the original
## draws the level's own (closed) model until the next morph op, so a gate left open (not solid after the
## re-entry actions, e.g. M2_00's army-pass gates, whose re-entry code does not close them) looked closed while
## passable. The art rig (remake looks) is posed at the restored frame instead; the classic look's mesh (F2) stays
## the original's. A gate the re-entry actions made solid again (M1_00: SOLID_ON id415) stays drawn closed, and
## one a script morphed meanwhile is left to it. Fix 2026-10-13 (user report "the 'access forbidden without pass'
## gates look closed even when open").
const GATE_MORPHS := ["GRILLE01", "PORTAIL1", "PORCEL01", "TUNNEL"]


func show_restored_gates() -> void:
	for wo: WorldObj in actors.restored_morphs:
		var f: float = actors.restored_morphs[wo]
		if wo.morph_src == null or wo.morph_dst == null or wo.visual == null or not wo.visual.has_method("set_morph"):
			continue
		if wo.morph_src.name.get_basename().to_upper() not in GATE_MORPHS or wo.solid or f <= 0.0:
			continue
		if wo.morph_frame_shown != 0.0 or wo.morph_frame != f:
			continue   # a morph op ran since the restore: it draws it
		wo.morph_frame_shown = f
		var t := 1.0 if f >= WorldObj.MORPH_MAX else f / float(WorldObj.MORPH_FRAMES)
		wo.visual.set_morph(t, wo.morph_src.name, wo.morph_dst.name)
	actors.restored_morphs.clear()


## The level's state for the cache: what SAVED.GAM keeps (format_level_dat.md §8, 116C:2951): every object's
## presence, position, matrix, var byte and solid flag (the player's position with them), the zones, the NPC
## table, the actors and their sequences, and the run-wide fields SAVED.GAM also holds and the restore 116C:0991
## puts back (user decision 2026-10-03: faithful): the stash count and list, the clock [0x96F], the sky / ground
## flash colours, the re-entry code, the view mode, the global-timer switch and the player's seven stat words.
## Not kept, as in the original: items and global variables (slot saves only), the trigger counters (EV / AT
## restart), the AFTER timers, FX slots, picture swaps and palette changes (the re-entry action redoes the bands).
## The creature table (26-byte records) belongs to the gameplay system's own cache.
func snapshot() -> Dictionary:
	var objs := []
	for o in world.objects:
		objs.append([o.hidden, o.pos.x, o.pos.y, o.pos.z, AgeActorSystem._b(o.m), o.var_byte, o.solid])
	var zs := []
	for z in world.zones:
		zs.append(int(z.id))
	var st := []
	for i in AgeScriptStats.COUNT:
		st.append(int(stats.get_stat(i)))
	var g := {}
	for k in ["stash", "clock", "sky_flash", "ground_flash", "reentry_code", "view_mode", "global_timers"]:
		if k in state:
			g[k] = state.get(k).duplicate() if state.get(k) is Array else state.get(k)
	var zin := []
	for i in zs.size():
		zin.append(int(zone_inside[i]) if i < zone_inside.size() else 0)
	return {"level": level, "objects": objs, "zones": zs, "zone_inside": zin, "npcs": npcs.duplicate(true),
		"actors": actors.snapshot(), "stats": st, "global": g}


func restore(d: Dictionary) -> void:
	var objs: Array = d.get("objects", [])
	for i in mini(objs.size(), world.objects.size()):
		var o: WorldObj = world.objects[i]
		var s: Array = objs[i]
		o.hidden = bool(s[0])
		o.pos = Vector3(s[1], s[2], s[3])
		o.m = AgeActorSystem._ub(s[4])
		o.var_byte = int(s[5])
		o.solid = bool(s[6])
		o.sync()
	var zs: Array = d.get("zones", [])
	for i in mini(zs.size(), world.zones.size()):
		world.zones[i].id = int(zs[i])
	# the records' "player inside" byte +0x12 comes back with them (SAVED.GAM keeps it)
	var zin: Array = d.get("zone_inside", [])
	zone_inside.resize(world.zones.size())
	for i in zone_inside.size():
		zone_inside[i] = int(zin[i]) if i < zin.size() else 0
	var n: Array = d.get("npcs", [])
	if n.size() == npcs.size():
		npcs = n.duplicate(true)
	actors.restore(d.get("actors", {}))
	var g: Dictionary = d.get("global", {})
	for k in g:
		if k == "clock" and state.has_method("set_clock"):
			state.set_clock(int(g[k]))
		elif k in state:
			state.set(k, g[k].duplicate() if g[k] is Array else g[k])
	var st: Array = d.get("stats", [])
	for i in mini(st.size(), AgeScriptStats.COUNT):
		# the seven words as saved, no clamp (116C:1098)
		if stats.has_method("raw_set"):
			stats.raw_set(i, int(st[i]))
		else:
			stats.set_stat(i, int(st[i]))
	restored.emit()
