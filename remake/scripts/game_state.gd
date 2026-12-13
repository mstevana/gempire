extends Node
## Global game state: planet, items, NPCs, inventory hands. (Autoload "GameState".)
## Source: MONDE{planet}{version}_entities.json (reveng ge/docs/format_monde_dat.md).

## Data version: "B" = French, "E" = German. (A/C/D are an older build the engine can't load.)
var version := "B"
## Display language: "fr" | "de" | "en". English runs on the French data ("B") with the
## overlays in res://data/lang/en/ (see I18n).
var language := "en"  # default: English (user decision, 2026-10-01)
var planet := 1
var player_alias := "Marcel Fastoche"
var planet4_visits := 0

## item: {index, holder (class: 0 object, 1 weapon, 3 armour, 4 detector; +10 = held by an NPC),
##        world_obj, name, sound, kind, charge, in_inventory, param, spare}
var items: Array = []
## NPCs keyed by .3DW object index (the dialogue engine uses these keys):
##   {table_index, obj_index, npc_type, title, A, P, talk_count, item, hp, hp_max, armour_class,
##    weapon_type, weapon_damage, aim_tolerance, regen_rate, move_speed, ai_state}
var npcs := {}
var npc_table: Array = []   # same dicts, by NPC table index (script SPECIAL 1/2)
var strings := {"refuse": "REFUS DE COMMUNICATION"}
var world_data := {}
var params := {}
var damage_matrix: Array = []

## equipped item index per hand (-1 = empty)
var hand := {"tool": -1, "weapon": -1, "armour": -1, "radar": -1}
## items carried to the next planet
var _carry: Array = []

const NO_ITEM := 99
const SPARE_FOR_CARRY := 40
## The settings shared by every game (display, audio, autosave, pause on focus loss, view range, last game).
## The language / data version are kept per game: Game.settings_path() (user://<game>/settings.cfg).
static var SETTINGS := UserPaths.file("settings.cfg")


func _ready() -> void:
	load_settings()


## Reads the current game's language (at start, and again when the game selector changes the game).
func load_settings() -> void:
	var cfg := ConfigFile.new()
	_apply_language(Game.def.default_language)
	if cfg.load(Game.settings_path()) == OK:
		var v: String = cfg.get_value("game", "data_version", "B")
		var lang: String = cfg.get_value("game", "language", "de" if v == "E" else "en")
		_apply_language(lang if lang in I18n.langs() else ("de" if v == "E" else "en"))


## Test runs keep their user files in a private folder (UserPaths); it goes when the run ends.
func _exit_tree() -> void:
	UserPaths.cleanup()


## Data version: "B" French or "E" German (sets the language to fr / de). The alias follows the
## original (17E4:020D): version index 0 (French) -> "Marcel Fastoche", otherwise "Ted Fost".
func set_version(v: String) -> void:
	set_language("de" if v == "E" else "fr")


## Language "fr" | "de" | "en" (English uses data version "B"), saved in the game's settings
## (user://<game>/settings.cfg).
## Within the same data version, loaded names and titles switch at once (relocalize).
func set_language(lang: String) -> void:
	_apply_language(lang)
	relocalize()
	var cfg := ConfigFile.new()
	cfg.load(Game.settings_path())
	cfg.set_value("game", "data_version", version)
	cfg.set_value("game", "language", language)
	cfg.save(Game.settings_path())


func _apply_language(lang: String) -> void:
	language = lang if lang in I18n.langs() else Game.def.default_language
	version = I18n.data_version_for(language)
	player_alias = "Marcel Fastoche" if version == "B" else "Ted Fost"


## World message i of the loaded planet, in the current language.
func message(i: int) -> String:
	var msgs: Array = world_data.get("messages", [])
	return I18n.message(planet, i, msgs[i]) if i >= 0 and i < msgs.size() else ""


## Engine messages the original takes from the world message table (12CE:2251): out of reach 47,
## dead 53, no room 59, oxygen/heat/cold 62/63/64, not enough charge 71.
const ENGINE_MSG := {"out_of_reach": 47, "you_are_dead": 53, "inventory_full": 59, "no_oxygen": 62,
	"temp_high": 63, "temp_low": 64, "not_enough_charge": 71}


## An engine message in the current language: the world table's text, else the remake's UI string.
func engine_text(key: String) -> String:
	var t := message(int(ENGINE_MSG.get(key, -1))).strip_edges()
	return t if t != "" else I18n.ui(key)


## Re-derive item names, NPC titles, detector names and dialogue strings from the loaded data in
## the current language (after a language switch, or after a savegame restored old names).
## Only possible while the loaded data matches the current data version.
func relocalize() -> void:
	if world_data.is_empty() or world_data.get("_version", version) != version:
		return
	var name_strs := {}
	for it in world_data.get("items", []):
		name_strs[int(it.index)] = int(it.get("name_str", -1))
	for it in items:
		# remake: the model-less meat slots are named from a wrong message in the data (planet 1: "KENAVO",
		# planet 2: blank / "Gegengewicht"); they are always shown as steaks (user decision, 2026-09-30)
		if it.get("dynamic", false) or (int(it.kind) == 21 and int(it.world_obj) == 0 and int(it.holder) % 10 == 0):
			it.name = I18n.ui("steak")
		elif name_strs.get(int(it.index), -1) >= 0:
			it.name = message(name_strs[int(it.index)])
	var titles := {}
	for e in world_data.get("entities", []):
		titles[int(e.index)] = int(e.name_str)
	for n in npc_table:
		if titles.has(int(n.table_index)):
			n.title = message(titles[int(n.table_index)])
	for m in world_data.get("detector_modes_h", []):
		if int(m.get("name_str", 0)) > 0:
			m.name = message(int(m.name_str))
	strings = {
		"refuse": I18n.dialogue_string("refuse", message(21)),
		"no_target": I18n.dialogue_string("no_target", message(43)),
		"out_of_range": I18n.dialogue_string("out_of_range", message(44)),
	}


func load_planet(p: int) -> void:
	planet = p
	items.clear()
	npcs.clear()
	npc_table.clear()
	hand = {"tool": -1, "weapon": -1, "armour": -1, "radar": -1}
	var path := Game.def.level_logic(p, version)
	world_data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
	if not world_data.is_empty():
		world_data["_version"] = version  # messages stay in the data's language; I18n overlays them
	params = world_data.get("params", {})
	damage_matrix = world_data.get("header_0x70", {}).get("damage_multiplier", [])
	var msgs: Array = world_data.get("messages", [])

	for it in world_data.get("items", []):
		var d := {
			"index": int(it.index), "holder": int(it["class"]), "world_obj": int(it.world_obj),
			"name": it.name, "sound": int(it.sound), "kind": int(it.kind), "charge": int(it.charge),
			"in_inventory": int(it.in_player_inventory), "param": int(it.param), "spare": it.spare_slot,
		}
		items.append(d)
	# the carried inventory (_carry) is bound by WorldLoader once the planet's objects exist

	for e in world_data.get("entities", []):
		var n := {
			"table_index": int(e.index), "obj_index": int(e.obj_index), "npc_type": int(e.dialogue_char),
			"title": msgs[int(e.name_str)] if int(e.name_str) < msgs.size() else "",
			"A": int(e.aggression), "P": int(e.fear), "talk_count": 0, "item": int(e.held_item),
			"hp": int(e.hp), "hp_max": int(e.hp_max), "armour_class": int(e.armour_class),
			"weapon_type": int(e.weapon_type), "weapon_damage": int(e.weapon_damage),
			"aim_tolerance": int(e.aim_tolerance), "regen_rate": int(e.regen_rate),
			"move_speed": int(e.move_speed), "ai_state": int(e.ai_state),
		}
		npc_table.append(n)
		npcs[n.obj_index] = n
	relocalize()  # item names, NPC titles, detector names, dialogue strings in the current language


## Remember what the player carries for the next planet (class >= 10 items are the NPCs').
## Carried items for WorldLoader to bind (1B7D:0E2A..): each keeps the object id ("obj_id") of its world object.
func take_carry() -> Array:
	var c := _carry
	_carry = []
	return c


func reset_new_game() -> void:
	planet4_visits = 0
	_carry.clear()


func prepare_carry() -> void:
	_carry = player_items().map(func(it): return it.duplicate())


func item(i: int) -> Dictionary:
	return items[i] if i >= 0 and i < items.size() else {}


func item_name(i: int) -> String:
	return item(i).get("name", "")


func npc_by_table_index(i: int) -> Dictionary:
	return npc_table[i] if i >= 0 and i < npc_table.size() else {}


func player_items() -> Array:
	return items.filter(func(it): return int(it.in_inventory) != 0 and int(it.holder) < 10)


## A free item record for a picked-up steak. The engine appends 20 blank records after the data's items
## at load (1B7D:101F..10B8) and a steak pickup takes the first of them that isn't owned (07A4:2201..2231);
## the data's own kind-21 items are never used (so the planet 1 trap's ITEM_TAKE 15 can't take a steak).
## The export lists only the data's records, so the 20 are created on demand ("dynamic") and reused once
## free again; they never count toward the carry caps (102F:24F8).
func free_steak_item() -> Dictionary:
	for it in items:
		if it.get("dynamic", false) and int(it.in_inventory) == 0 and int(it.holder) == 0:
			return it
	if items.filter(func(it): return it.get("dynamic", false)).size() >= 20:
		return {}
	var d := {"index": items.size(), "holder": 0, "world_obj": 0, "name": I18n.ui("steak"), "sound": 0, "kind": 21,
		"charge": 0, "in_inventory": 0, "param": 0, "spare": false, "dynamic": true}
	items.append(d)
	return d


func pocket_of(it: Dictionary) -> String:
	match int(it.holder):
		1: return "weapon"
		3: return "armour"
		4: return "radar"
		_: return "tool"


func unequip(i: int) -> void:
	for k in hand:
		if hand[k] == i:
			hand[k] = -1


## Startup message (trigger key -999 / param 99, first MSG) — used for the arrival banner.
func startup_message() -> String:
	for t in world_data.get("triggers", []):
		if int(t.key) == -999 and int(t.param) == 99:
			for line in t.script:
				var parts: PackedStringArray = line.split(";")[0].split(" ", false)
				if parts.size() >= 2 and parts[0] == "MSG":
					return message(int(parts[1]))
	return ""


## NPC hands its item to the player (*08, *11).
func npc_gives_item(npc: Dictionary) -> bool:
	if npc.item == NO_ITEM:
		return false
	var it: Dictionary = items[npc.item]
	it.holder = int(it.holder) - 10
	it.in_inventory = 1
	npc.item = NO_ITEM
	return true


## Swap: player's `player_item` goes to the NPC, NPC's item to the player (*01).
func trade(npc: Dictionary, player_item: int) -> void:
	var mine: Dictionary = items[player_item]
	mine.in_inventory = 0
	mine.holder = int(mine.holder) + 10
	unequip(player_item)
	var theirs: int = npc.item
	npc.item = player_item
	if theirs != NO_ITEM:
		items[theirs].holder = int(items[theirs].holder) - 10
		items[theirs].in_inventory = 1


## Customs search (*11): every weapon the player carries is taken.
func confiscate_weapons() -> Array:
	var taken := []
	for it in items:
		if int(it.holder) == 1 and int(it.in_inventory) != 0:
			it.in_inventory = 0
			unequip(int(it.index))
			taken.append(it.name)
	return taken
