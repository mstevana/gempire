extends Node
## Language layer checks (scripts/i18n.gd, data/lang/):
##  - every dialogue record (DLG1B/DLG2B) and every world message (MONDE1/2/4 B) has an English entry,
##    with the same line count and the same number of %s placeholders as the French
##  - story texts exist with the French paging; UI keys exist in fr/de/en
##  - switching fr -> en changes item names, NPC titles, the startup message, script messages and
##    dialogue text; switching back restores French; German still loads its own data
## Run: godot --headless --path . --quit-after 90000 res://tests/test_i18n.tscn

var failures := 0
var checks := 0
## A script error that aborts part of the suite runs fewer checks: that fails too.
const MIN_CHECKS := 43


func _ready() -> void:
	await get_tree().process_frame
	var before: String = GameState.language
	_coverage()
	_story()
	_ui_keys()
	_switch()
	_card_gates()
	GameState.set_language(before)
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	Music.quit(failures)


func _check(what: String, ok: bool) -> void:
	checks += 1
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1


func _json(path: String) -> Dictionary:
	var v = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return v if v is Dictionary else {}


func _count_s(a) -> int:
	var t: String = "\n".join(a) if a is Array else str(a)
	return t.count("%s")


func _coverage() -> void:
	for p in [1, 2]:
		var fr := _json("res://data/dialogue/DLG%dB.json" % p)
		var en: Dictionary = _json("res://data/lang/en/dialogue_DLG%d.json" % p).get("records", {})
		var missing := 0
		var bad_lines := 0
		var bad_s := 0
		for r in fr.get("records", []):
			var k := str(int(r.id))
			if not en.has(k):
				missing += 1
				continue
			if en[k].size() != r.lines.size():
				bad_lines += 1
			if _count_s(en[k]) != _count_s(r.lines):
				bad_s += 1
		var n: int = fr.get("records", []).size()
		_check("DLG%d: %d/%d records translated, line split and %%s counts match (%d / %d mismatches)" % [p, n - missing, n, bad_lines, bad_s],
			n > 0 and missing == 0 and bad_lines == 0 and bad_s == 0)
	for p in [1, 2, 4]:
		var fr: Array = _json("res://data/worlds/MONDE%dB_entities.json" % p).get("messages", [])
		var en: Dictionary = _json("res://data/lang/en/messages_MONDE%d.json" % p).get("messages", {})
		var missing := 0
		var bad_s := 0
		for i in fr.size():
			if not en.has(str(i)):
				missing += 1
			elif _count_s(en[str(i)]) != _count_s(fr[i]):
				bad_s += 1
		_check("MONDE%d: %d/%d messages translated, %%s counts match" % [p, fr.size() - missing, fr.size()],
			fr.size() > 0 and missing == 0 and bad_s == 0)
	var s := _json("res://data/lang/en/strings.json")
	_check("dialogue strings: refuse / no_target / out_of_range", s.has("refuse") and s.has("no_target") and s.has("out_of_range"))


func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path).replace("\r", "").strip_edges() if FileAccess.file_exists(path) else ""


func _story() -> void:
	for stem in ["PRESENT", "INTER1", "INTER2", "INTER4", "FINAL"]:
		var fr := _text("res://data/text/%sB.txt" % stem)
		var en := _text("res://data/lang/en/%s.txt" % stem)
		var pages_ok: bool = fr.split("\n\n", false).size() == en.split("\n\n", false).size()
		var lines_ok: bool = stem != "PRESENT" or fr.split("\n").size() == en.split("\n").size()
		_check("story %s: English exists, %d pages%s" % [stem, en.split("\n\n", false).size(),
			", one phrase per line" if stem == "PRESENT" else ""], en != "" and pages_ok and lines_ok)
	_check("FINAL keeps the Malkout's plural self (I-WE, ME-US)",
		_text("res://data/lang/en/FINAL.txt").contains("I-WE") and _text("res://data/lang/en/FINAL.txt").contains("ME-US"))


func _ui_keys() -> void:
	var en: Dictionary = _json("res://data/lang/en/strings.json").get("ui", {})
	var tab := _json("res://data/lang/ui.json")
	var missing := []
	for k in en:
		for lang in ["fr", "de"]:
			if not tab.get(lang, {}).has(k):
				missing.append("%s.%s" % [lang, k])
	_check("UI table: %d keys in en/fr/de %s" % [en.size(), missing], en.size() > 0 and missing.is_empty())


func _dialogue_text(planet: int, record_id: int) -> String:
	var db := DialogueDB.open(planet, GameState.version)
	var c := Conversation.new()
	c.db = db
	c.npc = GameState.npc_table[0] if GameState.npc_table.size() > 0 else {"title": ""}
	for r in db.records:
		if int(r.id) == record_id:
			return c._format(r)
	return ""


func _alias_record(planet: int) -> int:
	var db := DialogueDB.open(planet, "B")
	for r in db.records:
		var cmd = r.get("command")
		if cmd is Dictionary and cmd.get("substitution", []) == ["player_alias"]:
			return int(r.id)
	return -1


## English conversations with every NPC of a planet, random tones: every shown line is English
## (differs from the French record unless identical, e.g. "O.K.!") and has no unfilled %s.
func _fuzz_english(planet: int) -> void:
	GameState.load_planet(planet)
	var db := DialogueDB.open(planet, GameState.version)
	var shown := []
	var bad := []
	for k in GameState.npcs:
		var npc: Dictionary = GameState.npcs[k].duplicate()
		npc.A = 3
		npc.P = 3
		for run in 3:
			var c := Conversation.new()
			c.line_shown.connect(func(_who, text, _anim): shown.append(text))
			c.start(db, npc)
			var guard := 0
			while not c.ended and guard < 200:
				guard += 1
				if not c.waiting_yes_no.is_empty():
					c.answer_yes_no(randi() % 2 == 0)
				elif c.is_player_turn():
					c.choose(Conversation.BUTTONS.pick_random())
				else:
					c.npc_turn()
	var french_words := ["Bonjour", "Adieu", "Circulez", "Je ", "Vous ", "vous "]
	for t in shown:
		if t.contains("%s"):
			bad.append(t)
		for w in french_words:
			if t.contains(w):
				bad.append(t)
				break
	_check("planet %d English conversations: %d lines shown, no French / unfilled %%s %s" % [planet, shown.size(), bad.slice(0, 3)],
		shown.size() > 0 and bad.is_empty())


func _switch() -> void:
	var alias_rec := _alias_record(1)
	# French
	GameState.set_language("fr")
	GameState.load_planet(1)
	var fr_item := GameState.item_name(38)
	var fr_title: String = GameState.npc_table[0].title
	var fr_start := GameState.startup_message()
	var fr_line := _dialogue_text(1, 0)
	var fr_alias_line := _dialogue_text(1, alias_rec)
	_check("French: '%s', '%s', '%s'" % [fr_item, fr_title, fr_start],
		fr_item == "Badge de sortie" and fr_title == "Soldat" and fr_start == "BIENVENUE SUR ETHER")

	# English, switched live (same data version: names follow at once)
	GameState.set_language("en")
	_check("English uses data version B, alias Marcel Fastoche", GameState.version == "B" and GameState.player_alias == "Marcel Fastoche")
	_check("live switch: item name %s -> %s, NPC title %s -> %s" % [fr_item, GameState.item_name(38), fr_title, GameState.npc_table[0].title],
		GameState.item_name(38) == "Exit badge" and GameState.npc_table[0].title == "Soldier")
	GameState.load_planet(1)
	var en_start := GameState.startup_message()
	_check("English startup message: %s" % en_start, en_start == "WELCOME TO ETHER")
	_check("engine messages from the world table (47/59/71): %s / %s / %s" % [GameState.engine_text("out_of_reach"),
			GameState.engine_text("inventory_full"), GameState.engine_text("not_enough_charge")],
		GameState.engine_text("out_of_reach") == GameState.message(47).strip_edges()
		and GameState.engine_text("not_enough_charge") == "Not enough charge")
	_check("English item names after load: %s / %s" % [GameState.item_name(38), GameState.item_name(39)],
		GameState.item_name(38) == "Exit badge" and GameState.item_name(39) == "Access card")
	_check("dialogue string: %s" % GameState.strings.refuse, GameState.strings.refuse == "COMMUNICATION REFUSED")
	var en_line := _dialogue_text(1, 0)
	_check("dialogue text: '%s' -> '%s'" % [fr_line.replace("\n", " / "), en_line.replace("\n", " / ")],
		en_line == "Hello, Soldier...\nMay I have a word?")
	var en_alias_line := _dialogue_text(1, alias_rec)
	_check("%%s substitution in English: '%s'" % en_alias_line.replace("\n", " / "),
		alias_rec >= 0 and en_alias_line.contains("Marcel Fastoche") and not en_alias_line.contains("%s") and en_alias_line != fr_alias_line)
	var vm := EventVM.new()
	vm.setup(self, GameState.world_data)
	_check("script message and prompt: '%s' / '%s'" % [vm.message(49), vm.prompt(42)],
		vm.message(49) == "PLEASE PROCEED TO CUSTOMS" and vm.prompt(42) == "READY FOR TELEPORTATION?")
	vm.free()
	_check("story path: %s" % I18n.story_path("FINAL"), I18n.story_path("FINAL") == "res://data/lang/en/FINAL.txt")
	_check("UI string: %s" % I18n.ui("picked_up"), I18n.ui("picked_up") == "Picked up: %s")
	GameState.load_planet(2)
	var en_items := GameState.items.map(func(it): return it.name)
	_check("planet 2 English weapons present", "Needle gun" in en_items or "Fusion rifle" in en_items)
	GameState.load_planet(4)
	_check("planet 4 English startup: %s" % GameState.startup_message(), GameState.startup_message() != "" and GameState.startup_message() == GameState.startup_message().to_upper())

	for p in [1, 2]:
		_fuzz_english(p)

	# back to French
	GameState.set_language("fr")
	GameState.load_planet(1)
	_check("back to French: '%s', '%s', dialogue '%s'" % [GameState.item_name(38), GameState.startup_message(), _dialogue_text(1, 0).replace("\n", " / ")],
		GameState.item_name(38) == fr_item and GameState.startup_message() == fr_start and _dialogue_text(1, 0) == fr_line
		and I18n.story_path("FINAL") == "res://data/text/FINALB.txt" and GameState.strings.refuse == "REFUS DE COMMUNICATION")

	# German still runs on its own data
	GameState.set_language("de")
	GameState.load_planet(1)
	_check("German: data E, '%s', UI '%s'" % [GameState.startup_message(), I18n.ui("menu_quit")],
		GameState.version == "E" and GameState.startup_message() == "WILLKOMMEN AUF ETHER" and I18n.ui("menu_quit") == "Beenden"
		and I18n.story_path("FINAL") == "res://data/text/FINALE.txt")


## Access cards named by their gate (CardGates, README "Quality-of-life additions"): the reader -> gate table
## matches the world triggers, every card / pass gets a gate name in en / fr / de, the classic look keeps the
## original name.
const GATE_READERS := {
	1: {89: 1, 366: 2, 346: 3, 353: 4},
	2: {417: 1, 247: 2, 418: 3, 245: 4, 246: 5, 426: 6, 424: 7, 423: 8, 430: 9},
	4: {},
}
## planet -> item index -> English name shown in the remake looks
const GATE_NAMES_EN := {
	1: {4: "Access card — Gate 1", 39: "Access card — Gate 2", 40: "Access card — Gate 3", 41: "Access card — Gate 4"},
	2: {0: "Access card — Gate 1", 2: "Access card — Gate 2", 1: "Access card — Gate 3", 30: "Access card — Gate 4",
		31: "Access card — Gate 5", 32: "Access card — Gate 6", 33: "Access card — Gate 7", 35: "Master key — Gates 8, 9"},
	4: {4: "Access card — no gate", 14: "Master key — no gate"},
}


func _card_gates() -> void:
	var was_classic := ClassicModels.active
	ClassicModels.active = false
	for lang in ["en", "fr", "de"]:
		GameState.set_language(lang)
		for p in [1, 2, 4]:
			GameState.load_planet(p)
			var got := {}
			var bad := []
			for r in CardGates.readers():
				got[int(r.obj)] = int(r.gate)
				# the reader's trigger drops a laser fence and (cards) takes an item of the kind it accepts
				for t in GameState.world_data.triggers:
					if int(t.key) == -int(r.obj) and String(t.event) == "action" and int(t.param) == int(r.kind):
						var sc := "
".join(PackedStringArray(t.script))
						if not sc.contains("SOLID_OFF") or not sc.contains("FILROUGE") or not String(t.key_meaning).contains("TABLE.3D"):
							bad.append(r.obj)
						for line in t.script:
							if String(line).begins_with("ITEM_TAKE"):
								var ii := int(String(line).split(" ", false)[1])
								if int(GameState.item(ii).kind) != int(r.kind):
									bad.append(r.obj)
			if lang == "en":
				_check("planet %d card readers -> gates %s match the triggers (expected %s)" % [p, got, GATE_READERS[p]],
					got == GATE_READERS[p] and bad.is_empty())
			var names := {}
			var missing := []
			var classic_ok := true
			for it in GameState.items:
				if not CardGates.is_card(it):
					continue
				var n := CardGates.display(it)
				names[int(it.index)] = n
				if n == String(it.name) or not n.begins_with(String(it.name)):
					missing.append(it.index)
				ClassicModels.active = true
				classic_ok = classic_ok and CardGates.display(it) == String(it.name) 					and InventoryPanel.display_name(it) == String(it.name)
				ClassicModels.active = false
			var want: String = {"en": " — Gate", "fr": " — porte", "de": " — Tor"}[lang]
			var none: String = {"en": " — no gate", "fr": " — aucune porte", "de": " — kein Tor"}[lang]
			var worded := names.values().all(func(n): return String(n).contains(want) or String(n).ends_with(none))
			if lang == "en":
				var exp: Dictionary = GATE_NAMES_EN[p]
				var match_ := names.size() == exp.size()
				for k in exp:
					match_ = match_ and names.get(k, "") == exp[k]
				_check("planet %d English card names %s" % [p, names.values()], match_ and missing.is_empty() and classic_ok)
			else:
				_check("planet %d %s card names %s (classic look: original)" % [p, lang, names.values()],
					not names.is_empty() and missing.is_empty() and worded and classic_ok)
	ClassicModels.active = was_classic
