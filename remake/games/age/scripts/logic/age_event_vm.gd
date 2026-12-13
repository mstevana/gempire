class_name AgeEventVM
extends EventVM
## Advanced Galactic Empire's event VM (EMPIRE.EXE 1631:0BBA, 75 opcodes; reveng age/docs/opcodes_age.md and
## format_level_dat.md §5..6). It runs on the shared EventVM: the shared interpreter loop and the ops whose
## semantics did not change (MSG..CALL, FX, MOVE, actors, solid, SKIP, IF_YESNO), plus this game's handlers in
## `game_ops` (the per-game opcode table) for the new ops 0x27..0x4A and the shared ops AGE changed:
##   0x02 MSG 0 clears the line; 0x03 SOUND has 4 operand bytes and its source in op 0x38; 0x07 ACTION goes
##   through the AGE action dispatcher (first matching trigger only); 0x14 EXTERN is a new table of 12 subs
##   (level change, NPC modes, clock, freeze...); 0x16/0x17 ITEM_PUT/TAKE use the global item table; 0x23 SET_VAR
##   keeps bit 7; 0x24 IF_VAR reads a global variable for x > 0.
## Triggers are 10-byte records {key, w2, w4, event, param, offset}; the dispatchers below follow 1631:2BDA..390C
## (key matching 1631:2D57 with the id folding 31..99 -> 88, 800..809 -> 800, 2..30 -> 999; keys <= -1000 are
## 2D hotspots). Timers: AFTER (frames of the 1 s event clock), AFTER2 (tenths of a second), EV / AT proximity
## triggers (once / repeating, per second).
##
## Host (AgeLevelRuntime) provides: world (WorldLoader / AgeScriptWorld), actors (AgeActorSystem), stats
## (get_stat / set_stat), state (AgeState), monologue (AgeMonologue), npcs (Array of NPC dicts), and the methods
## show_message, ask_yes_no (awaitable), play_sound, sound_load, sound_free, apply_fx, is_drawn, player_obj,
## object_placed, request_level, end_game, set_frozen, anim, hotspot, picture, reload_sheet, view_mode_set,
## palette, hide_dead.

## Event codes of the 10-byte trigger records.
const E_ZONE_CONTACT := 0x01
const E_LABEL := 0x0D
const E_HIT := 0x0F
const E_ACTION := 0x10
const E_ITEM := 0x15
const E_ZONE_ENTER := 0x1A
const E_ZONE_LEAVE := 0x1B
const E_NEAR_ONCE := 0x28    # EV: runs once after w2 seconds near the object
const E_NEAR_REPEAT := 0x29  # AT: runs every w2 seconds near the object
const E_NEAR_SPENT := 0x2A   # an EV trigger that has run
const E_SEQ_ES := 0x2F       # a 3DW sequence ended (key = sequence id)
const E_SEQ_EP := 0x49       # behaviour op 0x17 with code >= 100

## World action codes (format_level_dat.md §5).
const ACT_FRESH := 99
const ACT_FRESH_LOW := 98
const ACT_RESTORED := 89
const ACT_RESTORED_LOW := 88
const ACT_NEAR := 97
const ACT_TALK := 0x4D       # second press of Communication on a selected Being (07B9:010D)
const ACT_SWITCHED_OFF := 0x55
const ACT_2D := 70           # right button in a 2D view (0357:11DC)
const HOTSPOT_BASE := 1000   # 2D hotspot i has key -(1000 + i)
const CLICK_DEFAULT := 99    # [0x254A] at load (0357:06BC)
const MAX_TIMERS := 10       # "Trop de AFTER" / "Trop de AFTER2"
const FX_SLOTS := 4          # AGE keeps FX flags for 4 objects (LRU, 1631:09DB..0B25)
const NO_ITEM := 99

## Operand bytes of all 75 opcodes (the exe's skip table cs:2AAE, which is exact in AGE). Error stubs that the
## data never contains are left out (unknown = 0, as the shared VM treats them), except 0x13/0x32/0x3D whose
## skip lengths the table does give (0/2/1).
const AGE_OPLEN := {0x00: 0, 0x02: 1, 0x03: 4, 0x04: 1, 0x05: 1, 0x06: 1, 0x07: 3, 0x08: 2, 0x09: 2, 0x0A: 2,
	0x0B: 2, 0x0C: 1, 0x0E: 3, 0x11: 2, 0x12: 4, 0x13: 0, 0x14: 6, 0x16: 1, 0x17: 1, 0x18: 12, 0x19: 14,
	0x1C: 2, 0x1D: 2, 0x1E: 3, 0x1F: 2, 0x20: 2, 0x21: 2, 0x22: 2, 0x23: 3, 0x24: 3, 0x25: 1, 0x26: 1,
	0x27: 8, 0x2B: 3, 0x2C: 2, 0x2D: 4, 0x2E: 5, 0x30: 2, 0x31: 0, 0x32: 2, 0x33: 3, 0x34: 3, 0x35: 1,
	0x36: 1, 0x37: 2, 0x38: 2, 0x39: 1, 0x3A: 1, 0x3B: 3, 0x3C: 1, 0x3D: 1, 0x3E: 1, 0x3F: 4, 0x40: 0,
	0x41: 2, 0x42: 3, 0x43: 2, 0x44: 2, 0x45: 1, 0x46: 2, 0x47: 0, 0x48: 4, 0x4A: 2}
## Opcodes with an AGE handler here (the rest run on the shared table).
const HANDLED := [0x02, 0x03, 0x06, 0x07, 0x0E, 0x14, 0x16, 0x17, 0x18, 0x19, 0x23, 0x24,
	0x27, 0x2B, 0x2C, 0x2D, 0x2E, 0x30, 0x31, 0x33, 0x34, 0x35, 0x36, 0x37, 0x38, 0x39, 0x3A, 0x3B, 0x3C,
	0x3E, 0x3F, 0x40, 0x41, 0x42, 0x43, 0x44, 0x45, 0x46, 0x47, 0x48, 0x4A]
## Shared-table opcodes the AGE data uses unchanged.
const SHARED := [0x00, 0x04, 0x05, 0x08, 0x09, 0x0A, 0x0B, 0x0C, 0x11, 0x12, 0x13, 0x1C, 0x1D, 0x1E, 0x1F,
	0x20, 0x21, 0x22, 0x25, 0x26]

## Source object of the next SOUND ([0x18D8], op 0x38): 0 = anywhere.
var sound_src := 0
## Action code of 2D clicks ([0x254A], op 0x44).
var click_action := CLICK_DEFAULT
## AFTER timers [{label, left}] (seconds of the event clock) and AFTER2 [{label, at_ms}].
var after: Array = []
var after2: Array = []
## Game time in ms (the original reads the RTC, [0x268E]); AFTER2 deadlines use it.
var time_ms := 0.0
var _second_acc := 0.0
## FX LRU slots: object indexes, oldest first (max FX_SLOTS).
var fx_slots: Array = []
## Indexes of EV/AT triggers ([0x28D6]) and of the "near" action triggers (param 97, [0x280E]).
var near_timers: Array = []
var near_actions: Array = []
## Set by EXTERN 4/5: {"level": "M1_00", "cache": bool}. The running script stops; the host changes level.
var pending_level := {}
## Opcode -> times run (coverage for the tests).
var op_counts := {}


func setup(p_host, world_data: Dictionary) -> void:
	super.setup(p_host, world_data)
	oplen = AGE_OPLEN
	# the trigger table is runtime state (EV/AT counters, spent EV events): a private copy
	triggers = world_data.get("triggers", []).duplicate(true)
	var msg = world_data.get("messages", [])
	messages = msg if msg is Array else AgeState._lang_list(msg)
	near_timers.clear()
	near_actions.clear()
	for i in triggers.size():
		var t: Dictionary = triggers[i]
		var ev := int(t.event_code)
		if ev == E_NEAR_ONCE or ev == E_NEAR_REPEAT:
			near_timers.append(i)
		elif ev == E_ACTION and int(t.param) == ACT_NEAR:
			near_actions.append(i)
	after.clear()
	after2.clear()
	fx_slots.clear()
	pending_level = {}
	sound_src = 0
	click_action = CLICK_DEFAULT
	game_ops.clear()
	for op in HANDLED:
		game_ops[op] = _age_op


## Level string i (the level's own table, current language). Index 0 is the dummy "Text Error".
func message(i: int) -> String:
	return String(messages[i]) if i >= 0 and i < messages.size() else ""


# ---------------------------------------------------------------- key matching and dispatch

## 1631:2D57: does trigger key `tk` match event key `k`? 0 matches anything; a negative key is an object
## index (turned into its id when the signs differ; <= -1000 never converts: 2D hotspots); the event side's
## id is folded (31..99 -> 88 any NPC, 800..809 -> 800, 2..30 -> 999 any creature).
func key_match(tk: int, k: int) -> bool:
	if tk == 0:
		return true
	if (tk < 0) != (k < 0):
		if tk < 0:
			tk = _key_id(tk)
		else:
			k = _key_id(k)
	if tk == k:
		return true
	if k >= 31 and k <= 99:
		k = 88
	if k >= 800 and k <= 809:
		k = 800
	if k >= 2 and k <= 30:
		k = 999
	return tk == k


## A negative key's object id; hotspot keys (<= -1000) become 0x2694, which matches nothing.
func _key_id(k: int) -> int:
	if -k >= HOTSPOT_BASE:
		return 0x2694
	var objs: Array = host.world.objects
	return objs[-k].id if -k < objs.size() else -0x8000


func _param_ok(t: Dictionary, code: int) -> bool:
	var p := int(t.param)
	if p > 127:
		p -= 256  # s8 (1631:2FA4 cbw)
	return p == 0 or p == code


## Action event A(key, code) (1631:2DFF). A positive key is every object with that id, each running its
## FIRST matching action trigger with self = -index; otherwise the first trigger matching the key runs with
## self = key. Code 97 ("near") searches only the near list. Unlike GE, only one trigger runs per object.
func action(key: int, code: int) -> void:
	if trace:
		print("[vm] A%d %d" % [key, code])
	var pool: Array = near_actions if code == ACT_NEAR else range(triggers.size())
	if key > 0:
		var objs: Array = host.world.objects
		for i in objs.size():
			if objs[i].id != key:
				continue
			for ti in pool:
				var t: Dictionary = triggers[ti]
				if int(t.event_code) == E_ACTION and key_match(int(t.key), -i) and (code == ACT_NEAR or _param_ok(t, code)):
					await _run_t(t, -i, code)
					break
		return
	for ti in pool:
		var t: Dictionary = triggers[ti]
		if int(t.event_code) == E_ACTION and key_match(int(t.key), key) and (code == ACT_NEAR or _param_ok(t, code)):
			await _run_t(t, key, code)
			return


## Hit event D(key, kind) (1631:3702): like an action, first match, param 0 = any kind.
func hit(key: int, kind: int) -> void:
	if trace:
		print("[vm] D%d %d" % [key, kind])
	if key > 0:
		var objs: Array = host.world.objects
		for i in objs.size():
			if objs[i].id == key:
				await hit(-i, kind)
		return
	for t in triggers:
		if int(t.event_code) == E_HIT and key_match(int(t.key), key) and _param_ok(t, kind):
			await _run_t(t, key, kind)
			return


## CALL label (1631:2CFC): the first label trigger with that key; self and arg are passed on.
func label(n: int, self_key := 0, arg := 0) -> void:
	for t in triggers:
		if int(t.event_code) == E_LABEL and int(t.key) == n:
			await _run_t(t, self_key, arg)
			return


## Zone contact Z(zone id, mover key) (1631:30AB): the first trigger keyed on the zone id whose w4 object
## filter matches the mover (-1 = the player's body, 0 = any); self = the zone id, arg = the mover.
func zone_contact(zone_id: int, mover_key: int) -> void:
	for t in triggers:
		if int(t.event_code) == E_ZONE_CONTACT and int(t.key) == zone_id and key_match(int(t.w4), mover_key):
			await _run_t(t, zone_id, mover_key)
			return


## Zone enter / leave (1631:2BDA / 2C6B) with the zone RECORD index: the first trigger keyed on that record's
## id runs with self = the record index.
func zone_enter(record: int) -> void:
	await _zone_edge(E_ZONE_ENTER, record)


func zone_leave(record: int) -> void:
	await _zone_edge(E_ZONE_LEAVE, record)


func _zone_edge(ev: int, record: int) -> void:
	var zones: Array = host.world.zones
	if record < 0 or record >= zones.size():
		return
	var id := int(zones[record].id)
	for t in triggers:
		if int(t.event_code) == ev and int(t.key) == id:
			await _run_t(t, record, 0)
			return


## Item event O(item, param) (1631:3678): exact key and param (1 picked up, 2 dropped, ...).
func item_event(item_index: int, param: int) -> void:
	for t in triggers:
		if int(t.event_code) == E_ITEM and int(t.key) == item_index and int(t.param) == param:
			await _run_t(t, item_index, param)
			return


## Sequence events: ES (a 3DW sequence ended, 1631:389C) and EP (behaviour op 0x17 code >= 100, 390C).
func seq_event(ev: int, code: int) -> void:
	if trace:
		print("[vm] %s %d" % ["ES" if ev == E_SEQ_ES else "EP", code])
	for t in triggers:
		if int(t.event_code) == ev and int(t.key) == code:
			await _run_t(t, 0, 0)
			return


## Level entry (116C:2551..2597): a fresh level gets A(WORLD, 99); a level restored from the cache gets
## A(WORLD, re-entry code) and then A(WORLD, 89). The remake always plays the high-detail variants.
func world_start(restored := false) -> void:
	if restored:
		var code: int = host.state.reentry_code if host.state else 0
		await action(WORLD_KEY, code)
		await action(WORLD_KEY, ACT_RESTORED)
	else:
		await action(WORLD_KEY, ACT_FRESH)


## A click on 2D hotspot i (0357:06C8): A(-(1000 + i), click action).
func hotspot_click(i: int) -> void:
	await action(-(HOTSPOT_BASE + i), click_action)


## Runs trigger `t`'s script with the original's (offset, key, arg) call.
func _run_t(t: Dictionary, key: int, _arg := 0) -> void:
	if trace:
		print("[vm] T%d %s key=%d" % [int(t.index), t.event, key])
	var obj: WorldObj = null
	var objs: Array = host.world.objects
	if key < 0 and -key < objs.size():
		obj = objs[-key]
	await run(int(t.script_offset), obj, key)


## Runs any trigger by index (rooms, tools and tests): its script with the key it would get from its event.
func run_trigger_index(i: int) -> void:
	if i < 0 or i >= triggers.size():
		return
	var t: Dictionary = triggers[i]
	var key := int(t.key)
	if int(t.event_code) in [E_LABEL, E_SEQ_ES, E_SEQ_EP]:
		key = 0
	await _run_t(t, key, int(t.param))


# ---------------------------------------------------------------- timers

## Advances the event clock by `ms` (the host calls it every tick): AFTER2 deadlines every call, AFTER and the
## EV/AT proximity triggers once per second (14D0:093A..096F, the 1000 ms gate).
func advance(ms: float) -> void:
	time_ms += ms
	if not after2.is_empty():
		await _tick_after2()
	_second_acc += ms
	while _second_acc >= 1000.0:
		_second_acc -= 1000.0
		await tick_second()


## AFTER2 (1631:31DD): every label whose deadline has passed runs (first label trigger), then leaves the list.
func _tick_after2() -> void:
	var i := 0
	while i < after2.size():
		if float(after2[i].at_ms) <= time_ms:
			var e: Dictionary = after2[i]
			after2.remove_at(i)
			if trace:
				print("[vm] AF2 %d" % int(e.label))
			await label(int(e.label))
		else:
			i += 1


## One second of the event clock (1631:32B2): AFTER countdowns, then the EV / AT triggers.
func tick_second() -> void:
	var i := 0
	while i < after.size():
		after[i].left = int(after[i].left) - 1
		if int(after[i].left) <= 0:
			var e: Dictionary = after[i]
			after.remove_at(i)
			if trace:
				print("[vm] AF %d" % int(e.label))
			await label(int(e.label))
		else:
			i += 1
	for ti in near_timers:
		var t: Dictionary = triggers[ti]
		var ev := int(t.event_code)
		if ev != E_NEAR_ONCE and ev != E_NEAR_REPEAT:
			continue
		var k := int(t.key)
		if k != 0:
			if not _near_player(k):
				continue
		elif ev == E_NEAR_REPEAT and (host.state == null or int(host.state.global_timers) == 0):
			continue
		if ev == E_NEAR_ONCE:
			t.w4 = int(t.w4) + 1
			if int(t.w4) == int(t.w2):
				await run(int(t.script_offset), _obj(k), -k)
				t.event_code = E_NEAR_SPENT
		else:
			t.w4 = int(t.w4) - 1
			if int(t.w4) <= 0:
				await run(int(t.script_offset), _obj(k), -k)
				t.w4 = int(t.w2)


## The EV/AT condition for object index k: present, and within the view range of the player on x and z.
func _near_player(k: int) -> bool:
	var o := _obj(k)
	if o == null or o.hidden:
		return false
	var p: Vector3 = host.player_pos()
	var r: float = host.view_range()
	return absf(o.pos.x - p.x) <= r and absf(o.pos.z - p.z) <= r


func _obj(i: int) -> WorldObj:
	var objs: Array = host.world.objects
	return objs[i] if i > 0 and i < objs.size() else null


## 1631:313F: an object shown by FX bit 0 restarts its EV (0) and AT (w2) counters.
func _reset_near(index: int) -> void:
	for ti in near_timers:
		var t: Dictionary = triggers[ti]
		if int(t.key) != index:
			continue
		if int(t.event_code) == E_NEAR_ONCE:
			t.w4 = 0
		elif int(t.event_code) == E_NEAR_REPEAT:
			t.w4 = int(t.w2)


## One FX decay step for every live FX object (the shared rule), driven by the host's tick.
func fx_step() -> void:
	fx_tick += 1
	if border_flash > 0:
		border_flash -= 1
	for o in _fx_live.keys():
		_fx_decay(o)


# ---------------------------------------------------------------- FX (4 LRU slots)

## FX (1631:0936): bit 5 = border flash; bit 0 = presence (hide / show, no slot); other bits need one of the
## 4 FX slots: a new object takes a free slot or evicts the oldest (its flags drop; with bit 10/11 it is hidden).
func _fx(o: WorldObj, bit: int, val: int) -> void:
	if o == null:
		return
	if bit == 5:
		border_flash = -1 if val == 99 else val
		return
	if bit == 0:
		o.hidden = val == 0
		if val != 0:
			_reset_near(o.index)
		host.apply_fx(o)
		o.sync()
		return
	if not o.index in fx_slots:
		if fx_slots.size() >= FX_SLOTS:
			var old_i: int = fx_slots.pop_front()
			var old := _obj(old_i)
			if old:
				if old.fx & ((1 << 10) | (1 << 11)):
					old.hidden = true
				old.fx = 0
				old.fx_timer = 0
				_fx_live.erase(old)
				host.apply_fx(old)
				old.sync()
		fx_slots.append(o.index)
		o.fx = 0
	super._fx(o, bit, val)


# ---------------------------------------------------------------- opcode handlers

func _age_op(op: int, a: int, next: int, self_obj: WorldObj, self_key: int) -> int:
	op_counts[op] = int(op_counts.get(op, 0)) + 1
	match op:
		0x02:
			var i := _u8(a)
			host.show_message("" if i == 0 else message(i))  # MSG 0 clears the line (0FA4:081B(NULL))
		0x03:
			_sound_age(_u8(a), _u8(a + 1), code.decode_u16(a + 2))
		0x06:
			# ZONE_FIRE (unused in the data): zone contact on every zone with that id, no mover
			for z in host.world.zones:
				if int(z.id) == _u8(a):
					await zone_contact(_u8(a), 0)
		0x07:
			var k := _s16(a)
			await action(k if k != 0 else self_key, _u8(a + 2))
		0x0E:
			var k := _s16(a)
			await hit(k if k != 0 else self_key, _u8(a + 2))
		0x14:
			if _extern(_s16(a), _s16(a + 2), _s16(a + 4)):
				return -1
		0x16: _item_put_age(_u8(a))
		0x17: await _item_take_age(_u8(a))
		0x18:
			if self_obj:
				host.world.place(self_obj, Vector3(_s32be(a), _s32be(a + 4), _s32be(a + 8)))
				host.object_placed(self_obj)
		0x19:
			for o in _keyed(_s16(a), self_obj, self_key):
				host.world.place(o, Vector3(_s32be(a + 2), _s32be(a + 6), _s32be(a + 10)))
				host.object_placed(o)
		0x23: _set_var(_s16(a), _u8(a + 2), self_key)
		0x24:
			if _var_of(_s16(a), self_key) != _u8(a + 2):
				return _skip(next, 1)
		0x27:
			# MOVE_NEAR_PLAYER obj, dx, dy, dz (1631:1CC8; unused in the data): object index >= 0
			var o := _obj_index(_s16(a))
			if o:
				var p: Vector3 = host.player_obj().pos
				host.world.place(o, p + Vector3(_s16(a + 2), _s16(a + 4), _s16(a + 6)))
				host.object_placed(o)
		0x2B:
			# SET_FLAG80 obj, on (1631:1BF8): bit 7 of the object byte +0xA (kept by SET_VAR)
			for o in _keyed(_s16(a), self_obj, self_key):
				o.var_byte = (o.var_byte | 0x80) if _u8(a + 2) != 0 else (o.var_byte & 0x7F)
		0x2C:
			# NPC_GIVE npc, item (1631:1E0B): the NPC holds the item, which leaves the inventory without a drop
			var npc := _npc(_u8(a))
			var it: Dictionary = host.state.item(_u8(a + 1)) if host.state else {}
			if not npc.is_empty():
				npc.held_item = _u8(a + 1)
			if not it.is_empty():
				it.in_inventory = 0
				if int(it.holder) < 10:
					it.holder = int(it.holder) + 10
				host.state.item_changed.emit(int(it.index))
		0x2D:
			# MOVE_TO_OBJ obj, src (1631:1AD6): object index >= 0 gets src's position (src 0 = self)
			var o := _obj_index(_s16(a))
			var s_key := _s16(a + 2)
			var src: WorldObj = self_obj if s_key == 0 else _obj_index(absi(s_key))
			if o and src:
				host.world.place(o, src.pos)
				host.object_placed(o)
		0x2E:
			# PALETTE idx, r, g, b, (byte never read: 1631:1EF4 skips it) (1631:1ED1)
			_palette(_s8(a), _s8(a + 1), _s8(a + 2), _s8(a + 3))
		0x30:
			var first := _s8(a)
			var last := _s8(a + 1)
			if host.state and first >= 0:
				host.state.stash_items(first, last)
		0x31:
			if host.state:
				host.state.unstash()
		0x33, 0x34:
			host.anim(op, _u8(a), _u8(a + 1), _u8(a + 2))
		0x35, 0x36:
			host.anim(op, _u8(a), 0, 0)
		0x37: host.hotspot(_u8(a), _u8(a + 1) != 0)
		0x38: sound_src = _s16(a)
		0x39: host.sound_load(_u8(a))
		0x3A: host.sound_free(_u8(a))
		0x3B: host.picture(message(_u8(a)) if _u8(a) != 0 else "", _u8(a + 1), _u8(a + 2))
		0x3C: _view_mode(_u8(a))
		0x3E:
			if host.state:
				host.state.reentry_code = _u8(a)
		0x3F:
			if host.monologue:
				host.monologue.say(code.decode_u16(a), code.decode_u16(a + 2), host.player_obj().pos)
		0x40:
			if host.monologue:
				host.monologue.clear()
		0x41:
			if host.state:
				host.state.set_var(_u8(a), _u8(a + 1))
		0x42:
			# CALL_VAR x, base (1631:25D2): CALL label var(x) + base
			await label(_var_any(_s16(a)) + _u8(a + 2), self_key)
		0x43:
			var x := _s16(a)
			if x < 0:
				var o := _obj_index(-x)
				if o:
					o.var_byte = (o.var_byte & 0x80) | (((o.var_byte & 0x7F) + 1) & 0xFF)
			elif host.state:
				host.state.set_var(x, host.state.get_var(x) + 1)
		0x44:
			click_action = (_var_any(_s16(a)) + 50) & 0xFF
			host.click_action_set(click_action)
		0x45:
			if host.state:
				host.state.global_timers = _u8(a)
		0x46:
			_add_after(after, {"label": _u8(a + 1), "left": _u8(a)})
		0x47: pass
		0x48: _attach(_s16(a), _s16(a + 2))
		0x4A:
			_add_after(after2, {"label": _u8(a + 1), "at_ms": time_ms + _u8(a) * 100.0})
	return next


func _s8(pc: int) -> int:
	var v := code[pc]
	return v - 256 if v > 127 else v


func _obj_index(i: int) -> WorldObj:
	var objs: Array = host.world.objects
	return objs[i] if i >= 0 and i < objs.size() else null


func _npc(i: int) -> Dictionary:
	var npcs: Array = host.npcs
	return npcs[i] if i >= 0 and i < npcs.size() else {}


## AFTER / AFTER2: a label already waiting is not queued again; more than 10 is the original's fatal error.
func _add_after(list: Array, e: Dictionary) -> void:
	for x in list:
		if int(x.label) == int(e.label):
			return
	if list.size() >= MAX_TIMERS:
		push_warning("AgeEventVM: too many AFTER timers (label %d dropped)" % int(e.label))
		return
	list.append(e)


## SOUND snd, count, rate (1631:0C24): snd > 0x7F is a music-driver effect (0x100 - snd); the source set by
## op 0x38 must be drawn (a negative index, or any object with that positive id), else the sound is skipped
## (and a negative source is forgotten).
func _sound_age(snd: int, count: int, rate: int) -> void:
	var fx := snd > 0x7F
	if fx:
		snd = 0x100 - snd
	if sound_src < 0:
		var o := _obj_index(-sound_src)
		if o == null or not host.is_drawn(o):
			sound_src = 0
			return
	elif sound_src > 0:
		var seen := false
		for o in host.world.objects:
			if o.id == sound_src and host.is_drawn(o):
				seen = true
				break
		if not seen:
			return
	host.play_sound(snd, count, rate, fx)


## SET_VAR x, v (1631:19F4): key 0 = self; an index keeps bit 7 of the byte; a positive key sets every object
## with that id.
func _set_var(k: int, v: int, self_key: int) -> void:
	if k == 0:
		k = self_key
	if k < 0:
		var o := _obj_index(-k)
		if o:
			o.var_byte = (o.var_byte & 0x80) | v
		return
	for o in host.world.objects:
		if o.id == k:
			o.var_byte = (o.var_byte & 0x80) | v


## IF_VAR's operand (1631:2990): 0 = self key; > 0 a global variable; < 0 an object's byte, low 7 bits.
func _var_of(k: int, self_key: int) -> int:
	if k == 0:
		k = self_key
	return _var_any(k)


## CALL_VAR / SET_CLICK_ACTION / IF_VAR value: x < 0 object byte & 0x7F, x >= 0 global variable x.
func _var_any(k: int) -> int:
	if k < 0:
		var o := _obj_index(-k)
		return (o.var_byte & 0x7F) if o else 0
	if host.state == null or k >= host.state.gvars.size():
		return 0
	return int(host.state.gvars[k])  # x = 0 reads the byte before gvar 1 ([0x24EB])


## ITEM_PUT i (1631:10D0): into the inventory; an NPC holding it loses it (held 99, class -10); its object is
## hidden when it lies in this level.
func _item_put_age(i: int) -> void:
	if host.state == null:
		return
	var it: Dictionary = host.state.item(i)
	if it.is_empty():
		return
	for npc in host.npcs:
		if int(npc.get("held_item", NO_ITEM)) == i:
			npc.held_item = NO_ITEM
	var here: bool = int(it.get("level", -1)) == int(host.state.level_code())
	host.state.put_item(i)
	var o := _obj_index(int(it.get("world_obj", -1)))
	if here and o:
		o.hidden = true
		o.sync()


## ITEM_TAKE i (1631:11A7): out of the hand slots (action 0x55 "switched off" on it first), out of the
## inventory, and its object shown at the player.
func _item_take_age(i: int) -> void:
	if host.state == null:
		return
	var it: Dictionary = host.state.item(i)
	if it.is_empty():
		return
	if host.has_method("item_in_hand") and host.item_in_hand(i):
		var ho := _obj_index(int(it.get("world_obj", -1)))
		if ho:
			await action(-ho.index, ACT_SWITCHED_OFF)
	host.state.take_item(i)
	if int(it.get("world_obj", -1)) < 0 and int(it.get("home_level", -1)) == host.state.level_code():
		it.world_obj = int(it.get("home_obj", -1))
	var o := _obj_index(int(it.get("world_obj", -1)))
	if o:
		o.hidden = false
		var p: Vector3 = host.player_obj().pos
		host.world.place(o, Vector3(p.x, p.y, p.z))
		host.object_placed(o)


## PALETTE (1631:1ED1): 20 restores the level palette (flashes off); 21 / 22 set the sky / ground flash colour
## (0xFF = off); idx < 0 adds (r,g,b) to base colour -idx-1; else colour idx = (r,g,b). Colours 0..15 are
## remembered (the night dims 4..14 from them). The host applies it (AgeLevelRuntime.palette_entries).
func _palette(idx: int, r: int, g: int, b: int) -> void:
	if host.state:
		if idx == 20:
			host.state.sky_flash = []
			host.state.ground_flash = []
		elif idx == 21:
			host.state.sky_flash = [] if (r & 0xFF) == 0xFF else [r, g, b]
		elif idx == 22:
			host.state.ground_flash = [] if (r & 0xFF) == 0xFF else [r, g, b]
	host.palette(idx, r, g, b)


## VIEW_MODE m (1631:237F): [0x2832] = m. 0 switches the 3D view off (0BE3:057C), a change to 1 from 0 switches
## it on (0BE3:05CD); 2, and 2 -> 1, only record the mode.
func _view_mode(m: int) -> void:
	var old: int = host.state.view_mode if host.state else 0
	if host.state:
		host.state.view_mode = m
	var switched := not (m == 2 or (old == 2 and m == 1) or old == m)
	host.view_mode_set(m, switched)


## ACTOR_ATTACH obj, v (1631:24FD): every actor of object INDEX obj carries object v (+0x5E; 0 -> -1 = none).
## v = 1 is the player's FORMEC (index 1): the player rides the actor (lifts, vehicles, [0x1B1] = 1); dropping
## a carried player (v = 0 on an actor carrying 1) ends the ride (07B9:269B).
func _attach(obj_index: int, v: int) -> void:
	if v == 0:
		v = -1
	if v == 1:
		host.set_riding(true)
	for act in host.actors.actors:
		if act.obj and act.obj.index == obj_index:
			if v == -1 and int(act.carry) == 1:
				host.set_riding(false)
			act.carry = v


## EXTERN sub, a, b (1631:397C, table cs:3D15). Returns true when the script must stop (4 / 5).
func _extern(sub: int, a: int, b: int) -> bool:
	match sub:
		1:
			var npc := _npc(a)
			if not npc.is_empty():
				npc.fire_period = b
		2:
			var npc := _npc(a)
			if not npc.is_empty():
				npc.sway_period = b
		3:
			host.end_game()
		4, 5:
			# 4 caches the current level first, 5 leaves it fresh; both are ignored while dead ([0x806],
			# 3A31 / 3A54) and stop the calling script (10BD..10CD)
			if host.is_dead():
				return true
			pending_level = {"level": AgeData.level_name(a, b), "cache": sub == 4}
			host.request_level(pending_level.level, sub == 4)
			return true
		6:
			if host.state:
				host.state.set_var(a + 1, b)
		7:
			var npc := _npc(a)
			if not npc.is_empty():
				npc.mode = b
		8:
			# the mode changes now if the NPC is hostile (mode 0), else when the dialogue queue runs empty
			# (one pending change; an older one is applied first) (39CE, applied at 0FA4:11CE)
			var npc := _npc(a)
			if not npc.is_empty():
				if int(npc.get("mode", 0)) == 0 or host.monologue == null:
					npc.mode = b
				else:
					host.monologue.defer_mode(npc, b)
		9:
			if host.state:
				host.state.set_clock(a)
		10:
			host.set_frozen(a != 0)
		11:
			host.reload_sheet(message(a) if a != 0 else "")
		12:
			host.hide_dead()
		_:
			push_warning("AgeEventVM: inconnu :EXTERN %d" % sub)
	return false
