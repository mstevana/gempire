class_name AgeSelector
extends RefCounted
## AGE's item selector and inventory (reveng age/docs/gameplay_ge_age.md §7.2; EMPIRE.EXE 07B9:0000 activate,
## 07B9:2302 arming, 07B9:173B / 1973 preselect swaps, 07B9:15A0 F9 empty, 07B9:1089 F10 throw, 1A7E:2BBC /
## 2F55 pick up and drop into a slot, 1A7E:0293 the inventory grid). GE's three hands are replaced by ONE
## principal selector [0x80D] and two preselected objects [0x80F] / [0x811]; the selector's item is switched
## on with F1 ([0x813]: 0 off, 1 tool on, 2 weapon armed: classes 1 / 2), which raises A(item object, 0x54)
## and A(.., 0x55) when it goes off. The inventory is every item of the GLOBAL table (AgeState.items, 96) with
## in_inventory set; its capacity is the level's params word 0x1A (15), counted over every carried item
## including the three slots ("INVENTORY FULL", ALL string 21). The slots hold item indexes (-1 = empty).
##
## One AgeSelector per run, on the AgeState (meta "age_selector", `of(state)`), so it lasts across levels
## like the global items. Pure state: the events and the world side (pick up, throw, fire) are AgeGameplay's.
##
## API for the HUD (inventory panel, selector screens) and the save: selector / pre1 / pre2 / armed,
## carried(), count(), item_at(slot), select(i), set_preselect(k, i), swap_preselect(k), clear_selector(),
## toggle() -> event code, arm_for_use() -> event code, cycle(dir, weapons_only), is_weapon(i), holds(i),
## to_dict() / from_dict(). Signal changed() after every change.

signal changed

const NO_ITEM := -1
const EV_ON := 0x54     # "switched on" (07B9:0000)
const EV_OFF := 0x55    # "switched off"
const CAPACITY := 15    # params word 0x1A in every level
const MSG_FULL := 21    # ALL string "INVENTORY FULL"

var state: Object
var selector := NO_ITEM
var pre1 := NO_ITEM
var pre2 := NO_ITEM
## [0x813]: 0 off, 1 tool on, 2 weapon armed.
var armed := 0
## The inventory screen's grid (F5, 1A7E:0293): GRID_CELLS item indexes (-1 = empty cell), the item record's +6
## slot byte of the original; the three slots are not in it. Kept by sync_grid() in the order items are taken.
var grid: Array = []
const GRID_CELLS := 20


static func of(p_state: Object) -> AgeSelector:
	if p_state == null:
		return AgeSelector.new()
	if p_state.has_meta("age_selector"):
		var s = p_state.get_meta("age_selector")
		if s is AgeSelector:
			return s
	var sel := AgeSelector.new()
	sel.state = p_state
	p_state.set_meta("age_selector", sel)
	if p_state.has_signal("item_changed"):
		p_state.item_changed.connect(sel._on_item_changed)
	return sel


## Whether item i sits in one of the three slots (the event VM's ITEM_TAKE switches it off first).
static func holds_item(p_state: Object, i: int) -> bool:
	return p_state != null and p_state.has_meta("age_selector") and AgeSelector.of(p_state).holds(i)


func item(i: int) -> Dictionary:
	return state.item(i) if state and i >= 0 else {}


## Carried by the player: in the inventory and not held by an NPC (class < 10).
func is_carried(i: int) -> bool:
	var it := item(i)
	return not it.is_empty() and int(it.get("in_inventory", 0)) != 0 and int(it.get("holder", 0)) < 10


## A player weapon: class 1 or 2 (arming gives state 2, 07B9:2302).
func is_weapon(i: int) -> bool:
	var c := int(item(i).get("holder", -1))
	return c == 1 or c == 2


func holds(i: int) -> bool:
	return i >= 0 and (selector == i or pre1 == i or pre2 == i)


## The carried items in table order.
func carried() -> Array:
	var out := []
	if state == null:
		return out
	for it in state.items:
		if int(it.get("in_inventory", 0)) != 0 and int(it.get("holder", 0)) < 10:
			out.append(int(it.index))
	return out


## Items counted against the capacity (1A7E:2FE6: every item with +8 set).
func count() -> int:
	var n := 0
	if state:
		for it in state.items:
			if int(it.get("in_inventory", 0)) != 0:
				n += 1
	return n


## Slot 0 = selector, 1 / 2 = the preselected objects.
func item_at(slot: int) -> int:
	return [selector, pre1, pre2][slot] if slot >= 0 and slot < 3 else NO_ITEM


## The event code of the selector's item going off (A(obj, 0x55)) if it was on, else -1; disarms.
func _switch_off() -> int:
	var ev := EV_OFF if armed != 0 and selector != NO_ITEM else -1
	armed = 0
	return ev


## 07B9:2302: the arming state follows the selector (none -> 0; on -> 2 for a weapon, else 1).
func _rearm() -> void:
	if selector == NO_ITEM:
		armed = 0
	elif armed != 0:
		armed = 2 if is_weapon(selector) else 1


## Puts carried item i in the selector (the inventory panel / a cycle): the previous selector item goes off.
## Returns [event code of the old item or -1, old item]. An item in a preselect slot swaps places with it.
func select(i: int) -> Array:
	var old := selector
	var ev := _switch_off()
	if i == pre1:
		pre1 = old
	elif i == pre2:
		pre2 = old
	selector = i if is_carried(i) else NO_ITEM
	_rearm()
	changed.emit()
	return [ev, old]


## Puts carried item i in preselect slot k (1 / 2), or empties it (-1).
func set_preselect(k: int, i: int) -> void:
	if i != NO_ITEM and not is_carried(i):
		return
	if i == selector and i != NO_ITEM:
		_switch_off()
		selector = NO_ITEM
	if k == 1:
		if i == pre2 and i != NO_ITEM:
			pre2 = NO_ITEM
		pre1 = i
	else:
		if i == pre1 and i != NO_ITEM:
			pre1 = NO_ITEM
		pre2 = i
	changed.emit()


## A click on preselected object k (07B9:173B / 1973): it swaps with the selector, which goes off first.
## Returns [event code or -1, the item that went off].
func swap_preselect(k: int) -> Array:
	var old := selector
	var ev := _switch_off()
	if k == 1:
		selector = pre1
		pre1 = old
	else:
		selector = pre2
		pre2 = old
	changed.emit()
	return [ev, old]


## F9 (07B9:1593): the selector is emptied (its item stays in the inventory). Returns [event or -1, item].
func clear_selector() -> Array:
	var old := selector
	var ev := _switch_off()
	selector = NO_ITEM
	changed.emit()
	return [ev, old]


## F1 / the selector screen (07B9:0000): on <-> off. Returns the event code (0x54 on, 0x55 off), -1 if empty.
func toggle() -> int:
	if selector == NO_ITEM:
		return -1
	if armed != 0:
		armed = 0
	else:
		armed = 2 if is_weapon(selector) else 1
	changed.emit()
	return EV_ON if armed != 0 else EV_OFF


## The remake's fixed buttons (GE decision): firing or using the selector item switches it on first when it
## is off, as the player pressing F1 would. Returns 0x54 when it switched on, else -1.
func arm_for_use() -> int:
	if selector == NO_ITEM or armed != 0:
		return -1
	armed = 2 if is_weapon(selector) else 1
	changed.emit()
	return EV_ON


## Next carried item after the selector (dir +1 / -1), weapons only or any; [] when nothing else to take.
func cycle(dir: int, weapons_only := false) -> Array:
	var list := carried().filter(func(i): return (not weapons_only or is_weapon(i)) and i != pre1 and i != pre2)
	if list.is_empty():
		return []
	var at := list.find(selector)
	var nxt: int = list[posmod(at + dir, list.size())] if at >= 0 else list[0 if dir > 0 else list.size() - 1]
	if nxt == selector:
		return []
	return select(nxt)


## Pick up (1A7E:2F55): the item enters the inventory unless the carried count would pass the capacity; it goes
## to the selector when that is empty (the original lets the player drag it to a slot or the grid; the remake
## fills the selector first, as GE fills an empty hand). Returns true when taken.
func take(i: int, capacity := CAPACITY) -> bool:
	var it := item(i)
	if it.is_empty():
		return false
	var was := int(it.get("in_inventory", 0))
	if count() + (0 if was != 0 else 1) > capacity:
		return false
	state.put_item(i)
	if selector == NO_ITEM:
		selector = i
		armed = 0
	changed.emit()
	return true


## An item that left the inventory (ITEM_TAKE, STASH, NPC_GIVE, thrown, used up) leaves its slot.
func _on_item_changed(i: int) -> void:
	if holds(i) and not is_carried(i):
		if selector == i:
			selector = NO_ITEM
			armed = 0
		if pre1 == i:
			pre1 = NO_ITEM
		if pre2 == i:
			pre2 = NO_ITEM
		changed.emit()


func reset() -> void:
	selector = NO_ITEM
	pre1 = NO_ITEM
	pre2 = NO_ITEM
	armed = 0
	grid = []
	changed.emit()


## The inventory screen's prologue (1A7E:039E..056B): every carried item that is not in one of the three slots
## keeps its grid cell (+6) when it is free, else takes the first free cell (so new items fill left to right in
## the order they were taken); items no longer carried, or now in a slot, leave the grid (+6 = 0xFF). Returns grid.
func sync_grid() -> Array:
	var old := grid.duplicate()
	old.resize(GRID_CELLS)
	grid = []
	grid.resize(GRID_CELLS)
	grid.fill(NO_ITEM)
	var homeless := []
	for k in GRID_CELLS:
		var i = old[k]
		if i != null and int(i) >= 0 and is_carried(int(i)) and not holds(int(i)) and not grid.has(int(i)):
			grid[k] = int(i)
	for i in carried():
		if not holds(i) and not grid.has(i):
			homeless.append(i)
	for i in homeless:
		var free := grid.find(NO_ITEM)
		if free < 0:
			break   # the original's 20 cells; the capacity (15) never lets it get here
		grid[free] = i
	return grid


## Closing the inventory screen (1A7E:20B2..21CD): `cells` = the GRID_CELLS grid cells, then the selector and the
## two preselected objects as the player left them. As the original, the selector item is switched off whenever
## it was on (A(old item, 0x55)), changed or not, and the arming is cleared. Returns [event or -1, old selector].
func apply_inventory(cells: Array) -> Array:
	var old := selector
	var ev := _switch_off()
	grid = cells.slice(0, GRID_CELLS)
	var s := int(cells[GRID_CELLS]) if cells.size() > GRID_CELLS else NO_ITEM
	selector = s if s >= 0 and is_carried(s) else NO_ITEM
	pre1 = int(cells[GRID_CELLS + 1]) if cells.size() > GRID_CELLS + 1 else NO_ITEM
	pre2 = int(cells[GRID_CELLS + 2]) if cells.size() > GRID_CELLS + 2 else NO_ITEM
	if pre1 >= 0 and not is_carried(pre1):
		pre1 = NO_ITEM
	if pre2 >= 0 and not is_carried(pre2):
		pre2 = NO_ITEM
	changed.emit()
	return [ev, old]


func to_dict() -> Dictionary:
	return {"selector": selector, "pre1": pre1, "pre2": pre2, "armed": armed, "grid": grid.duplicate()}


func from_dict(d: Dictionary) -> void:
	selector = int(d.get("selector", NO_ITEM))
	pre1 = int(d.get("pre1", NO_ITEM))
	pre2 = int(d.get("pre2", NO_ITEM))
	armed = int(d.get("armed", 0))
	grid = []
	var g = d.get("grid", [])
	if g is Array:
		for i in g:
			grid.append(int(i))
	changed.emit()
