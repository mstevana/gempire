class_name EventVM
extends Node
## MONDE .DAT trigger table + bytecode interpreter (reveng ge/docs/format_monde_dat.md §8, 0E4F:050E).
##
## Host (main.gd) must provide:
##   show_message(text), ask_yes_no(text) -> bool (awaitable), play_sound(index, obj, rate),
##   teleport(planet), end_game(), player_obj() -> WorldObj, current_zone_ids() -> Array
##   and fields: stats (SurvivalStats), actors (ActorSystem), world (WorldLoader)

enum Ev { ZONE_CONTACT = 0x01, LABEL = 0x0D, HIT = 0x0F, ACTION = 0x10, ITEM = 0x15, ZONE_ENTER = 0x1A, ZONE_LEAVE = 0x1B }
const WORLD_KEY := -999
const PLAYER_KEY := 12345
const KILLED := 98
const NEUTRALISED := 96

## Real operand lengths (the EXE's own skip table is wrong for 0x11/0x12, harmless there).
const OPLEN := {0x00: 0, 0x02: 1, 0x03: 5, 0x04: 1, 0x05: 1, 0x06: 1, 0x07: 3, 0x08: 2, 0x09: 2, 0x0A: 2,
	0x0B: 2, 0x0C: 1, 0x0E: 3, 0x11: 2, 0x12: 4, 0x13: 0, 0x14: 6, 0x16: 1, 0x17: 1, 0x18: 12, 0x19: 14,
	0x1C: 2, 0x1D: 2, 0x1E: 3, 0x1F: 2, 0x20: 2, 0x21: 2, 0x22: 2, 0x23: 3, 0x24: 3, 0x25: 1, 0x26: 1}

var host
var code := PackedByteArray()
var triggers: Array = []
var messages: Array = []
var sounds: Array = []
var trace := false
## Objects with a running FX timer (WorldObj -> true); see _fx_decay.
var _fx_live := {}
## FX ticks so far (blink phase for bits 2/4).
var fx_tick := 0
## Global border-flash counter [0x3B8] (FX bit 5, 0E4F:0401..042B): 0 off, -1 (99) forever, else ticks.
var border_flash := 0
var _fx_acc := 0.0
## Operand lengths in use: the shared table OPLEN (ops 0x02..0x26 are numbered alike in GE and AGE) plus the
## game's extension ops (GameDefinition.event_ops_extra; empty for GE, AGE 0x27..0x4A).
var oplen := OPLEN
## Per-game opcode handlers (opcode -> Callable(op, a, next, self_obj, self_key) -> next pc, < 0 = stop),
## tried before the shared table below. Empty for GE (its ops run exactly as before); AGE's subclass
## (games/age/scripts/logic/age_event_vm.gd) fills it with ops 0x27..0x4A and its changed shared ops.
var game_ops := {}


func setup(p_host, world_data: Dictionary) -> void:
	host = p_host
	oplen = OPLEN if Game.def.event_ops_extra.is_empty() else OPLEN.merged(Game.def.event_ops_extra)
	code = PackedByteArray()
	var hex: String = world_data.get("script_code_hex", "")
	code = hex.hex_decode()
	triggers = world_data.get("triggers", [])
	messages = world_data.get("messages", [])
	sounds = world_data.get("sounds", [])
	_dispenser_items.clear()


## Message i in the current language (I18n overlay on the data's own text).
func message(i: int) -> String:
	return I18n.message(GameState.planet, i, messages[i]) if i >= 0 and i < messages.size() else ""


## A yes/no prompt text without the original's trailing key hint ("O/N", "J/N", "Y/N").
func prompt(i: int) -> String:
	var t := message(i).strip_edges()
	for suffix in ["O/N", "J/N", "Y/N"]:
		if t.ends_with(suffix):
			return t.substr(0, t.length() - suffix.length()).strip_edges()
	return t


# ---------------------------------------------------------------- events

## A(-999, 99 / 98) (1B7D:1A1D -> 0E4F:180B with key -999): an action trigger with key 0 would match
## it too (0E4F:17B0 accepts key 0 for anything; none in the shipped data), and the script's self key is
## -999 (object index 999).
func world_start(restored := false) -> void:
	var param := 98 if restored else 99
	for t in triggers:
		if int(t.event_code) == Ev.ACTION and _match(int(t.key), WORLD_KEY) and int(t.param) in [0, param]:
			_start(t, null, param, WORLD_KEY)


## Object events (action 0E4F:180B / hit 0E4F:1AC2) for one object, key -index. The trigger key matches
## as in 0E4F:17B0 (0 = any, -index, or the object's id). Action runs every matching trigger; hit runs
## only the FIRST one (1AC2: a key <= 0 returns after the first match, 1C2C -> 1C58; a positive key, as
## `resolve` expands it here, goes on with the next object after the first match, 1B73 -> 1B9F), so
## the generic "any object" (key 0) hit handlers only run when no specific one matched.
func object_event(ev: int, obj: WorldObj, param: int) -> void:
	var key := -obj.index
	for t in triggers:
		if int(t.event_code) != ev or not _match(int(t.key), key, obj):
			continue
		if int(t.param) != 0 and int(t.param) != param:
			continue
		if ev == Ev.ACTION and param == 99:
			_dispenser_refill(t, obj)
		_start(t, obj, param, key)
		if ev == Ev.HIT:
			return


# ---------------------------------------------------------------- dispensers (remake)

## Trigger script offset -> the item index its dispenser delivers, or -1 (not a dispenser script).
var _dispenser_items := {}


## The item a dispenser trigger delivers (DISTRIBU.3D, planets 1 and 2: `IF_VAR self 1; SKIP 5; SOUND;
## MOVE <item object> to the dispenser; MSG "delivered"; SET_VAR 0 1`, then the "empty" MSG): a tool item
## (holder 0) of kind 2 (oxygen) or 4 (recharge) moved by the guarded branch; -1 for any other script.
func dispenser_item(t: Dictionary, obj: WorldObj) -> int:
	var off := int(t.script_offset)
	if _dispenser_items.has(off):
		return _dispenser_items[off]
	var found := -1
	if off + 5 < code.size() and code[off] == 0x24 and code[off + 4] == 0x25 \
			and _s16(off + 1) in [0, -obj.index] and code[off + 3] != 0:
		var pc := off + 6
		for n in code[off + 5]:
			if pc >= code.size():
				break
			if code[pc] == 0x19 and _s16(pc + 1) < 0:
				for it in GameState.items:
					if int(it.world_obj) == -_s16(pc + 1) and int(it.holder) % 10 == 0 \
							and int(it.kind) in [2, 4] and not it.get("dynamic", false):
						found = int(it.index)
			pc = _skip(pc, 1)
	_dispenser_items[off] = found
	return found


## Remake (user request, 2026-10-02): a used dispenser delivers again when the player is out of
## charges. In the original each one delivers once (its var stays set). When the dispenser's var is
## set, the player carries no oxygen / recharge item with units left, and its item isn't waiting in
## the world with units (or held by an NPC, or in flight), the item is refilled to its data units,
## taken out of the inventory if the player holds it empty, shown, and the var is reset so the
## original script delivers it again (sound, MOVE, message, SET_VAR).
func _dispenser_refill(t: Dictionary, obj: WorldObj) -> bool:
	var i := dispenser_item(t, obj)
	if i < 0 or obj.var_byte != code[int(t.script_offset) + 3]:
		return false
	for x in GameState.player_items():
		if int(x.holder) == 0 and int(x.kind) in [2, 4] and int(x.charge) > 0:
			return false
	var it := GameState.item(i)
	var wo := _item_obj(it)
	if it.is_empty() or wo == null or int(it.holder) >= 10:
		return false
	if int(it.in_inventory) == 0 and (int(it.charge) > 0 or wo.hidden):
		return false  # delivered and waiting (or dropped with units left, or still flying)
	var data: Array = GameState.world_data.get("items", [])
	it.charge = int(data[i].charge) if i < data.size() else int(it.charge)
	if int(it.in_inventory) != 0:
		it.in_inventory = 0
		if host.has_method("item_taken"):
			host.item_taken(i)  # leaves its hand, disarmed
		GameState.unequip(i)
	wo.hidden = false  # a picked-up item's object is hidden; the MOVE shows it at the dispenser
	obj.var_byte = 0
	return true


## 0E4F:17B0: does trigger key `tk` match object key `ok` (negative = object index, positive = id)?
## 0 matches anything; same signs compare directly; otherwise the negative one is turned into its
## object's id. `obj` supplies the id of an object outside the world table (the animal proxies).
func _match(tk: int, ok: int, obj: WorldObj = null) -> bool:
	if tk == 0:
		return true
	if (tk < 0) == (ok < 0):
		return tk == ok
	if tk < 0:
		return _id_of(-tk, obj) == ok
	return _id_of(-ok, obj) == tk


func _id_of(i: int, obj: WorldObj = null) -> int:
	if obj and obj.index == i:
		return obj.id
	var objs: Array = host.world.objects
	return objs[i].id if i >= 0 and i < objs.size() else -0x8000  # [L] outside the table: garbage, no match


## Item events (0E4F:1A38): exact key and param; the script's self key is the item index (a positive
## key, so "key 0" in an item script means the objects whose id is the item index; none in the data).
func item_event(item_index: int, param: int) -> void:
	_dispatch(Ev.ITEM, item_index, param, null, item_index)


## Zone events. Enter / leave (0E4F:164F / 16D2) are raised with the zone RECORD index: they match
## triggers keyed on that record's id and the script's self key is the record index; contact (0E4F:19A3,
## 1F65:1180) matches the zone id and the mover's key against the trigger param (17B0) and the self key
## is the zone id. So in zone scripts "key 0" is the record index / zone id used as a positive id, SOUND
## source 0 is silent, and ZONE_OFF/ON 0 acts on record [self] (none of it in the shipped data).
## `zone_index` < 0: the first record with that id.
func zone_event(ev: int, zone_id: int, obj: WorldObj = null, zone_index := -1) -> void:
	if ev == Ev.ZONE_CONTACT:
		_dispatch(ev, zone_id, -obj.index if obj else 0, obj, zone_id)
		return
	if zone_index < 0:
		var zones: Array = host.world.zones
		for i in zones.size():
			if int(zones[i].id) == zone_id:
				zone_index = i
				break
	_dispatch(ev, zone_id, 0, null, zone_index)


func has_trigger(ev: int, obj: WorldObj, param: int) -> bool:
	for t in triggers:
		var k := int(t.key)
		if int(t.event_code) == ev and int(t.param) == param and (k == -obj.index or (k > 0 and k == obj.id)):
			return true
	return false


## Keyed dispatch for label / item / zone events. `param`: the item event's param, or for zone contact
## the mover's object key (matched against the trigger param by 0E4F:17B0, 19ED). `self_obj` /
## `self_key`: the script's self (see run).
func _dispatch(ev: int, key: int, param: int, self_obj: WorldObj, self_key := 0) -> void:
	for t in triggers:
		if int(t.event_code) != ev or int(t.key) != key:
			continue
		var tp := int(t.param)
		if ev == Ev.ITEM and tp != param:
			continue  # item events have no param wildcard (0E4F:1A7F..1A81)
		if ev == Ev.ZONE_CONTACT:
			if not _match(tp, param, self_obj):
				continue
			_start(t, null, param, self_key)  # self = the zone id, not the mover (0E4F:1A0E..1A24)
			continue
		_start(t, self_obj, param, self_key)
		if ev == Ev.LABEL:
			return  # CALL runs only the first matching label (0E4F:17A4)


## ZONE_FIRE (op 06, 0E4F:0788..07D0): for each zone record with that id, the original raises zone_contact
## with the record's INDEX where the dispatcher expects an id (an original bug, kept), and object 0, so
## only triggers with no object filter (param 0) match (0E4F:17B0). Unused by the shipped data.
func _zone_fire(id: int) -> void:
	var zones: Array = host.world.zones
	for i in zones.size():
		if int(zones[i].id) != id:
			continue
		for t in triggers:
			if int(t.event_code) == Ev.ZONE_CONTACT and int(t.key) == i and int(t.param) == 0:
				_start(t, null, 0, i)  # self = the record index (07B9 passes it as the key)


func _start(t: Dictionary, obj: WorldObj, param: int, self_key := 0) -> void:
	if trace:
		print("[vm] T%d %s key=%d param=%d" % [int(t.index), t.event, int(t.key), param])
	run(int(t.script_offset), obj, self_key)


## Objects an op's key names (the key 0 = self rule of ops 07/0E/19/1C..24, e.g. 0E4F:08A2, 0EC8, 13B9):
## key 0 is the script's self; a negative key is an object index, a positive one every object with that
## id (a positive self, from zone and item scripts, likewise).
func _keyed(key: int, self_obj: WorldObj, self_key: int) -> Array[WorldObj]:
	if key == 0:
		if self_obj:
			return [self_obj]
		key = self_key
		if key == 0:
			return _with_id(0)  # [L] a self of 0 (ZONE_FIRE on record 0): the id-0 objects
	return host.world.resolve(key)


func _with_id(id: int) -> Array[WorldObj]:
	var out: Array[WorldObj] = []
	for wo in host.world.objects:
		if wo.id == id:
			out.append(wo)
	return out


# ---------------------------------------------------------------- interpreter

func _u8(pc: int) -> int: return code[pc]
func _s16(pc: int) -> int: return code.decode_s16(pc)
func _s32be(pc: int) -> int:
	var v := (code[pc] << 24) | (code[pc + 1] << 16) | (code[pc + 2] << 8) | code[pc + 3]
	return v - 0x100000000 if v >= 0x80000000 else v


func _skip(pc: int, n: int) -> int:
	for i in n:
		var op := code[pc]
		pc += 1 + int(oplen.get(op, 0))
	return pc


## Runs a script (0E4F:050E). Its self is `self_obj` for object events (self key -index); zone, item
## and world-start scripts have no object and a numeric self key instead (`self_key`: zone record index
## or zone id, item index, -999), which "key 0" and SOUND source 0 use as the original does.
func run(pc: int, self_obj: WorldObj, self_key := 0) -> void:
	var world: WorldLoader = host.world
	if self_obj:
		self_key = -self_obj.index
	var guard := 0
	while pc < code.size() and guard < 1000:
		guard += 1
		var op := code[pc]
		var a := pc + 1
		var next := a + int(oplen.get(op, 0))
		if not game_ops.is_empty() and game_ops.has(op):
			# the game's own handler (AGE: AgeEventVM): returns the next pc, or < 0 to stop the script
			next = await game_ops[op].call(op, a, next, self_obj, self_key)
			if next < 0:
				return
			pc = next
			continue
		match op:
			0x00:
				return
			0x02: host.show_message(message(_u8(a)))
			0x03: _sound(_u8(a), _s16(a + 1), _s16(a + 3), self_obj, self_key)
			0x04: _zone_set(_u8(a), true, self_key)
			0x05: _zone_set(_u8(a), false, self_key)
			0x06: _zone_fire(_u8(a))
			0x07:
				for o in _keyed(_s16(a), self_obj, self_key):
					object_event(Ev.ACTION, o, _u8(a + 2))
			0x08:
				# WAIT ms: the original busy-waits (33B7:1249), so the whole game stops: the world is paused
				# for that time. 0 flushes pending input (0A2F:1A64), nothing to do here. Unused by the data.
				var ms := _s16(a)
				if ms > 0:
					var was_paused := get_tree().paused
					get_tree().paused = true
					await get_tree().create_timer(ms / 1000.0, true).timeout
					get_tree().paused = was_paused
			0x09, 0x0A, 0x0B:
				var i := _u8(a)
				var v := _u8(a + 1)
				var cur: int = host.stats.get_stat(i)
				host.stats.set_stat(i, cur + v if op == 0x09 else (cur - v if op == 0x0A else v))
			0x0C: _dispatch(Ev.LABEL, _u8(a), 0, self_obj, self_key)  # CALL keeps self (0E4F:0868)
			0x0E:
				for o in _keyed(_s16(a), self_obj, self_key):
					object_event(Ev.HIT, o, _u8(a + 2))
			0x11:
				# FX on self (0E4F:0944): a positive self (zone / item script) = the objects with that id
				for o in _keyed(0, self_obj, self_key):
					_fx(o, _u8(a), _u8(a + 1))
			0x12:
				# FX_OBJ (0E4F:0950..09D4): no key-0 = self rule; key < 0 = index -key via 0E4F:03CE, where
				# index 12345 means the player's body ([0x30E0], 03D5), so -12345 = the player; key >= 0 =
				# every object with that id, so +12345 matches nothing and key 0 the id-0 objects (corpses)
				var key := _s16(a)
				var targets: Array[WorldObj] = []
				if key == -PLAYER_KEY:
					targets = [host.player_obj()]
				elif key == 0:
					targets = _with_id(0)
				else:
					targets = world.resolve(key)
				for o in targets:
					_fx(o, _u8(a + 2), _u8(a + 3))
			0x13: pass
			0x14: await _special(_s16(a), _s16(a + 2), _s16(a + 4))
			0x16: _item_put(_u8(a))
			0x17: _item_take(_u8(a))
			0x18:
				if self_obj:
					world.place(self_obj, Vector3(_s32be(a), _s32be(a + 4), _s32be(a + 8)))
			0x19:
				for o in _keyed(_s16(a), self_obj, self_key):
					world.place(o, Vector3(_s32be(a + 2), _s32be(a + 6), _s32be(a + 10)))
			0x1C:
				for o in _keyed(_s16(a), self_obj, self_key):
					host.actors.start(o)
			0x1D:
				for o in _keyed(_s16(a), self_obj, self_key):
					host.actors.stop(o)
			0x1E:
				for o in _keyed(_s16(a), self_obj, self_key):
					host.actors.goto_label(o, _u8(a + 2))
			0x1F, 0x20:
				# SOLID_ON/OFF (0E4F:1232..12AE -> 1F65:067C mode 1/0): ON always rasterises the full shape
				for o in _keyed(_s16(a), self_obj, self_key):
					if op == 0x1F:
						o.turn_solid()
					else:
						o.solid = false
						o.sync()
			0x21, 0x22:
				for o in _keyed(_s16(a), self_obj, self_key):
					host.actors.set_direction(o, 1 if op == 0x21 else -1)
			0x23:
				# SET_VAR (0E4F:139A): key 0 = self; a negative key sets that object's byte +0xA; a positive
				# id stores each matching object's INDEX (low byte) instead of v, as the loop counter
				# [bp-6] overwrites v (13ED..141E, an original bug; no positive key in the shipped data)
				var key := _s16(a)
				var targets := _keyed(key, self_obj, self_key)
				var by_id := (key if key != 0 else self_key) > 0 and not (key == 0 and self_obj)
				for o in targets:
					o.var_byte = (o.index & 0xFF) if by_id else _u8(a + 2)
			0x24:
				# IF_VAR (0E4F:14DA..1528): key 0 = self; always reads object -key, so a positive key would
				# read outside the object table (no such key in the data: treated as "not equal")
				var key := _s16(a)
				var o: WorldObj = self_obj if key == 0 and self_obj else null
				if o == null:
					var k := key if key != 0 else self_key
					if k < 0 and -k < world.objects.size():
						o = world.objects[-k]
				if o == null or o.var_byte != _u8(a + 2):
					next = _skip(next, 1)
			0x25: next = _skip(next, _u8(a))
			0x26:
				var yes: bool = await host.ask_yes_no("")
				if int(yes) != _u8(a):
					next = _skip(next, 1)
			_:
				push_warning("EventVM: bad opcode %02X at %d" % [op, pc])
				return
		pc = next


func _process(delta: float) -> void:
	_fx_acc += delta
	while _fx_acc >= 0.07:
		_fx_acc -= 0.07
		fx_tick += 1
		if border_flash > 0:
			border_flash -= 1  # [L] the countdown's owner isn't pinned down; one step per tick
		for o in _fx_live.keys():
			_fx_decay(o)


## One FX decay step (07A4:2267, once per frame in the original; once per 70 ms tick here). The timer
## counts down unless it is 99. Bit 10 (dissolve): param -0x20 and timer = param; bits 8/4: param -8
## and timer = param; otherwise param -2, and param reaching 0 ends the timer. At timer 0 every flag
## clears, and with bit 10 or 11 the object is hidden (a dead animal then becomes a steak, animals.gd).
func _fx_decay(o: WorldObj) -> void:
	if o.fx == 0 or o.fx_timer == 0:
		_fx_live.erase(o)
		return
	if o.fx_timer != 99:
		o.fx_timer -= 1
	if o.fx & (1 << 10):
		o.fx_param = 0 if o.fx_param < 0x20 else o.fx_param - 0x20
		o.fx_timer = o.fx_param
	elif o.fx & ((1 << 8) | (1 << 4)):
		o.fx_param = (o.fx_param - 8) & 0xFF
		o.fx_timer = o.fx_param
	elif o.fx_param != 0:
		o.fx_param -= 2
		if o.fx_param <= 0:
			o.fx_param = 0
			o.fx_timer = 0
	if o.fx_timer == 0:
		if o.fx & ((1 << 10) | (1 << 11)):
			o.hidden = true
		o.fx = 0
		_fx_live.erase(o)
	host.apply_fx(o)
	o.sync()


## FX parameter byte per bit (0E4F:047C): bits 4/10 start at 0x80, bits 3/8/11 at 0x20, others 0.
const FX_PARAM := {3: 0x20, 4: 0x80, 8: 0x20, 10: 0x80, 11: 0x20}


## Re-arms the decay for objects restored from a save.
func track_fx(o: WorldObj) -> void:
	if o.fx != 0 and o.fx_timer != 0:
		_fx_live[o] = true


## SOUND s vs rate (20C2:0008): |vs| = count x 1000 + source; 999 = anywhere, else an object index (vs < 0)
## or id (vs > 0) that must have been drawn last frame (2851:0007). Source 0 = self: it becomes -self
## (0E4F:05CC / 0610), i.e. the self object's index, which must be drawn too (0E4F:05E1 / 0619); a hidden
## object never is (the player's body only at death and in the outside view), and a zone / item script's
## positive self gives a negative index, so there it is silent; the world-start self -999 gives 999 =
## anywhere. Sound 2 plays with probability 1/20. The thousands digit (0E4F:05B2 idiv 1000 -> [bp-0x12])
## is not a volume but the driver's repeat count (see main.play_sound): the alarm whistles (sound 4) use
## 2..4, all others 1; 0 would loop until the next sound (no shipped script uses it).
func _sound(s: int, vs: int, rate: int, self_obj: WorldObj, self_key := 0) -> void:
	if s == 2 and randi() % 20 != 0:
		return
	var src := absi(vs) % 1000
	var count := absi(vs) / 1000
	var at: WorldObj = null
	if src == 0:
		if self_obj == null and self_key == WORLD_KEY:
			at = null  # -(-999) = 999: anywhere
		else:
			at = self_obj if self_obj else (host.world.objects[-self_key] if self_key <= 0 and -self_key < host.world.objects.size() else null)
			if at == null or not host.is_drawn(at):
				return  # self not drawn (hidden, out of view, or no object): silent
	elif src != 999:
		var found: Array[WorldObj] = host.world.resolve(-src if vs < 0 else src)
		for o in found:
			if host.is_drawn(o):
				at = o
				break
		if at == null:
			return  # the source isn't in view: silent
	host.play_sound(s, at, rate, count)


## ZONE_ON / ZONE_OFF id (0E4F:069E / 0711): every record with that id gets +-100; id 0 acts on record
## [self] alone, whatever its id (the event's own record for enter / leave scripts; for others the self
## key used as a record index, as the original does; none in the shipped data).
func _zone_set(id: int, off: bool, self_key := 0) -> void:
	var zones: Array = host.world.zones
	if id == 0:
		if self_key >= 0 and self_key < zones.size():
			zones[self_key].id = int(zones[self_key].id) + (100 if off else -100)
		return
	for z in zones:
		if off and z.id == id:
			z.id = id + 100
		elif not off and z.id == id + 100:
			z.id = id


func _fx(o: WorldObj, bit: int, val: int) -> void:
	if o == null:
		return
	if bit == 99 and val == 99:
		o.fx = 0
		o.fx_timer = 0
	elif bit == 5:
		border_flash = -1 if val == 99 else val
	else:
		# Bit 0 sets no flag and keeps the param byte (0E4F:0432 jumps past both); every bit sets the
		# shared timer, so FX n 0 stops the decay and leaves the other bits' looks on, as in the original.
		if bit != 0 and val != 0:
			o.fx |= 1 << bit
		elif bit != 0:
			o.fx &= ~(1 << bit)
		o.fx_timer = val
		if bit == 0:
			# instance flag 0x8000 means "present"; FX bit 0 with val 0 clears it = hide (0E4F:0481..04B3)
			o.hidden = val == 0
		else:
			o.fx_param = FX_PARAM.get(bit, 0)
		track_fx(o)
	host.apply_fx(o)
	o.sync()


## ITEM_PUT: the item goes into the player's inventory; its world object disappears (0E4F:0AC6).
func _item_put(i: int) -> void:
	var it := GameState.item(i)
	if it.is_empty():
		return
	it.in_inventory = 1
	var wo := _item_obj(it)
	if wo:
		wo.hidden = true
		wo.sync()


## ITEM_TAKE: the item leaves the inventory and its object reappears at the player's x/z at y = -1
## (0E4F:0B35..0BA8: 2851:01E7 with the player's +7 / +0xF and 0xFFFFFFFF).
func _item_take(i: int) -> void:
	var it := GameState.item(i)
	if it.is_empty():
		return
	it.in_inventory = 0
	if host.has_method("item_taken"):
		host.item_taken(i)  # hands, armour shield and active flag (0E4F:0AD5..0B30)
	GameState.unequip(i)
	var wo := _item_obj(it)
	if wo:
		wo.hidden = false
		var p: Vector3 = host.player_obj().pos
		host.world.place(wo, Vector3(p.x, -1.0, p.z))


func _item_obj(it: Dictionary) -> WorldObj:
	var i := int(it.get("world_obj", 0))
	return host.world.objects[i] if i > 0 and i < host.world.objects.size() else null


func _special(sub: int, i: int, v: int) -> void:
	match sub:
		0:  # teleport: needs item i (exit badge) in the inventory
			var it := GameState.item(i)
			if not it.is_empty() and int(it.in_inventory) != 0:
				if await host.ask_yes_no(prompt(42)):  # "PRET POUR LA TELEPORTATION? O/N"
					it.in_inventory = 0
					if v == 4:
						GameState.planet4_visits += 1
					host.teleport(v)
			else:
				host.show_message(message(41))
		1, 2:
			var npc := GameState.npc_by_table_index(i)
			if not npc.is_empty():
				var k := "A" if sub == 1 else "P"
				npc[k] = clampi(int(npc[k]) + v, 0, 10)
		3:
			host.end_game()
		4:
			# second visit to planet 4: remove objects i and v (e.g. the teleporter terminal and the
			# cave that blocks the way to the Malkout) by clearing their "present" flag (0E4F:1DBB)
			if GameState.planet4_visits >= 2:
				for idx in [i, v]:
					if idx >= 0 and idx < host.world.objects.size():
						host.world.objects[idx].hidden = true
						host.world.objects[idx].sync()
