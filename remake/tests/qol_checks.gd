class_name QolChecks
extends RefCounted
## Checks of the remake's objective / journal / hints (Journal), inventory panel (InventoryPanel) and
## interaction prompt (main.target_prompt), run from test_rules (`t` = the suite: _spawn, _free, _target,
## _put_player, _check).


static func run(t: Node) -> void:
	var visits0 := GameState.planet4_visits
	var journal0 := Journal.to_dict()
	var hints0 := Journal.hints_enabled()
	Journal.reset()
	var m: Node = await t._spawn(1)
	_prompt(t, m)
	await _inventory(t, m)
	await _journal(t, m)
	_low_health(t, m)
	Journal.set_hints_enabled(hints0)
	Journal.from_dict(journal0)
	GameState.planet4_visits = visits0
	await t._free(m)


static func _prompt(t: Node, m: Node) -> void:
	# an NPC: "[E] Parler : <title>", greyed "hors d'atteinte" outside the talk range (75 per axis)
	var npc: Dictionary = {}
	for n in GameState.npc_table:
		if int(n.hp) > 0 and not m.loader.objects[int(n.obj_index)].hidden:
			npc = n
			break
	var wo: WorldObj = m.loader.objects[int(npc.obj_index)]
	var tgt: Node = t._target(wo.index)
	t._put_player(m, wo.pos + Vector3(40, 0, 0))
	var near: Dictionary = m.target_prompt(tgt)
	t._put_player(m, wo.pos + Vector3(110, 0, 0))
	var far: Dictionary = m.target_prompt(tgt)
	var talk := I18n.ui("prompt_talk") % String(npc.title)
	t._check("prompt: NPC in range \"%s\", at 110 units greyed \"%s\"" % [near.get("text", ""), far.get("text", "")],
		near.get("text", "") == talk and not near.dim and far.get("text", "") == I18n.ui("prompt_out_of_reach") % talk
		and far.dim and talk.begins_with("[" + Controls.key_label("interact") + "]"))
	# an item on the ground: "[E] Prendre Oxygène (40)", pickup reach |dx|+|dz| <= 100
	var item: Dictionary = {}
	for it in GameState.items:
		if int(it.holder) == 0 and int(it.kind) == 2 and int(it.world_obj) > 0 and int(it.in_inventory) == 0 \
				and not m.loader.objects[int(it.world_obj)].hidden:
			item = it
			break
	var iwo: WorldObj = m.loader.objects[int(item.world_obj)]
	var itgt: Node = t._target(iwo.index)
	t._put_player(m, iwo.pos + Vector3(30, 0, 0))
	var take: Dictionary = m.target_prompt(itgt)
	t._put_player(m, iwo.pos + Vector3(60, 0, 60))
	var take_far: Dictionary = m.target_prompt(itgt)
	t._check("prompt: item \"%s\", out of pickup reach greyed" % take.get("text", ""),
		take.get("text", "") == I18n.ui("prompt_take") % ("%s (%d)" % [item.name, int(item.charge)]) and not take.dim
		and take_far.get("dim", false))
	# an object with a touch trigger A(obj, 99) (doors, teleporters, terminals): "[E] Utiliser"
	var touch: WorldObj = null
	for o: WorldObj in m.loader.objects:
		if not o.hidden and not GameState.npcs.has(o.index) and m.target_label(t._target(o.index)) == "" \
				and m._object_actions(o)[0]:
			touch = o
			break
	var ttgt: Node = t._target(touch.index)
	t._put_player(m, touch.pos + Vector3(10, 0, 0))
	var use: Dictionary = m.target_prompt(ttgt)
	t._check("prompt: object %d (%s) with a touch trigger: \"%s\"" % [touch.index, touch.model_name, use.get("text", "")],
		String(use.get("text", "")).begins_with(I18n.ui("prompt_use")))
	t._check("prompt: nothing under the crosshair gives no prompt", m.target_prompt(null).is_empty())


static func _inventory(t: Node, m: Node) -> void:
	# three grenades, two oxygen items (40 and 12 units), an access card (kind 12)
	var grenades: Array = GameState.items.filter(func(x): return int(x.holder) == 1 and int(x.kind) == 7).slice(0, 3)
	var oxy: Array = GameState.items.filter(func(x): return int(x.holder) == 0 and int(x.kind) == 2).slice(0, 2)
	var card: Dictionary = GameState.items.filter(func(x): return int(x.holder) == 0 and int(x.kind) == 12)[0]
	for it in grenades + oxy + [card]:
		it.in_inventory = 1
	oxy[1].charge = 12
	m.hud.toggle_inventory()
	await t.get_tree().process_frame
	var p: InventoryPanel = m.hud.inventory_panel
	# the world runs behind it, as behind the original's inventory screen (102F:0A6F calls the environment
	# tick); the player stands still
	var ticks0: int = m.stats._ticks
	for i in 12:
		await t.get_tree().physics_frame
	t._check("inventory panel opens; the world runs (stats ticks %d -> %d), the player is held" % [ticks0, m.stats._ticks],
		p != null and is_instance_valid(p) and not t.get_tree().paused and m.stats._ticks > ticks0
		and not m.player.controls_enabled and m.hud.inventory_open())
	var gs: Array = p.stacks.weapon.filter(func(s): return int(s.items[0].kind) == 7)
	var os_: Array = p.stacks.tool.filter(func(s): return int(s.items[0].kind) == 2)
	t._check("inventory: stacks (grenades ×%d, oxygen ×%d, units \"%s\")" % [gs[0].items.size(), os_[0].items.size(), p.details(os_[0])],
		gs.size() == 1 and gs[0].items.size() == 3 and os_.size() == 1 and os_[0].items.size() == 2
		and p.details(os_[0]) == I18n.ui("inv_units") % "40 · 12")
	var weapons := InventoryPanel.carried(1)
	var head: Label = p.find_child("Head_weapon", true, false)
	t._check("inventory: weapons %d / 10 shown (\"%s\")" % [weapons, head.text if head else ""],
		head != null and head.text == I18n.ui("inv_weapons") % [weapons, 10])
	var stun: Array = p.stacks.weapon.filter(func(s): return int(s.items[0].kind) == 9)
	var cost := int(stun[0].items[0].charge)
	t._check("inventory: stunner cost per shot and shots (\"%s\")" % p.details(stun[0]),
		p.details(stun[0]) == I18n.ui("inv_cost") % [cost, int(m.stats.charge) / cost])
	t._check("inventory: access card named by its gate (\"%s\"), described" % InventoryPanel.display_name(card),
		InventoryPanel.display_name(card) == I18n.ui("inv_gate") % [card.name, "2"] and InventoryPanel.description(card) != ""
		and not InventoryPanel.description(card).begins_with("desc_"))
	var plates := {}
	for r in CardGates.readers():
		var wo: WorldObj = m.loader.objects[int(r.obj)]
		for g in (wo.visual.find_children("GateNumber", "MeshInstance3D", true, false) if wo.visual else []):
			plates[int(r.obj)] = int(g.get_meta("gate"))
	t._check("card readers stencilled with their gate number %s" % [plates], plates == {89: 1, 366: 2, 346: 3, 353: 4})
	var undescribed := []
	for it in GameState.items:
		var d := InventoryPanel.description(it)
		if int(it.holder) % 10 != 0 and (d == "" or d.begins_with("desc_")):
			undescribed.append(it.name)
	t._check("inventory: every weapon, armour and detector of planet 1 has a description (%s)" % [undescribed], undescribed.is_empty())
	# click-to-equip: the grenade stack's button puts a grenade in the weapon hand
	var btn: Button = null
	for b in p.find_children("*", "Button", true, false):
		if b.has_meta("item") and int(b.get_meta("item")) == int(grenades[0].index):
			btn = b
	btn.pressed.emit()
	var ids: Array = grenades.map(func(x): return int(x.index))
	t._check("inventory: clicking the grenades puts one in the weapon hand (hand %d)" % GameState.hand.weapon,
		GameState.hand.weapon in ids and m._current_hand == "weapon")
	m.equip_item(int(oxy[0].index))
	t._check("inventory: equip_item puts the oxygen in the tool hand", GameState.hand.tool == int(oxy[0].index))
	m.hud.toggle_inventory()
	await t.get_tree().process_frame
	t._check("inventory panel closes with I and the player moves again", not is_instance_valid(p) and not t.get_tree().paused
		and m.player.controls_enabled)
	for it in grenades + oxy + [card]:
		it.in_inventory = 0
		GameState.unequip(int(it.index))


## Low-health vignette (scripts/fx/low_health_vignette.gd): life < 30 % of 137 tints the view's borders red.
static func _low_health(t: Node, m: Node) -> void:
	var v: LowHealthVignette = m.low_health
	t._check("low health: a vignette on a layer under the HUD (%d < %d)" % [v.layer if v else -99, m.hud.layer],
		v != null and v.layer < m.hud.layer and v.rect.material is ShaderMaterial)
	var life0: int = m.stats.life
	var run := func(life: int, seconds := 2.0) -> void:
		m.stats.life = life
		for i in roundi(seconds * 60.0):
			v.step(1.0 / 60.0, m.low_health_state())
	# off at or above 30 %: 42 / 137 = 30.7 %; 41 / 137 = 29.9 % is on
	v.reset()
	run.call(42)
	var at30: float = v.strength
	var vis30: bool = v.rect.visible
	run.call(41)
	t._check("low health: off at 42/137 (%.3f, shown %s), on at 41/137 (%.3f, faint)" % [at30, vis30, v.strength],
		at30 == 0.0 and not vis30 and v.strength > 0.1 and v.strength < 0.25 and v.rect.visible)
	# strength rises as life falls; it fades (no pop): one frame after a drop it has moved only a little
	run.call(25)
	var s25: float = v.strength
	m.stats.life = 3
	v.step(1.0 / 60.0, m.low_health_state())
	var one_frame: float = v.strength - s25
	run.call(3)
	var s3: float = v.strength
	var mono := true
	for k in range(0, 41):
		mono = mono and LowHealthVignette.strength_for(k / 137.0) >= LowHealthVignette.strength_for((k + 1) / 137.0)
	t._check("low health: strength grows as life falls (25: %.2f, 3: %.2f, monotonic %s), fades in (+%.3f in a frame)" % [
			s25, s3, mono, one_frame], s3 > s25 and s25 > 0.3 and s3 > 0.9 and mono and one_frame > 0.0 and one_frame < 0.05)
	# the pulse: dims it at most 35 %, faster near 0
	var lo := 1.0
	var hi := 0.0
	for i in 120:
		v.step(1.0 / 60.0, m.low_health_state())
		lo = minf(lo, v.beat)
		hi = maxf(hi, v.beat)
	t._check("low health: pulse %.2f..%.2f at 3/137" % [lo, hi], lo < 0.8 and lo >= 0.64 and hi > 0.97)
	# F2 (the original look): hidden at once
	m.set_classic_look(true)
	v.step(1.0 / 60.0, m.low_health_state())
	var f2_vis: bool = v.rect.visible
	var f2_s: float = v.strength
	m.set_classic_look(false)
	run.call(3, 0.1)
	t._check("low health: hidden in F2 (shown %s, strength %.2f); back in the remake look, fading in (%.2f)" % [
			f2_vis, f2_s, v.strength], not f2_vis and f2_s == 0.0 and v.rect.visible and v.strength > 0.0 and v.strength < 0.5)
	# the option off hides it; covered (a conversation) hides it and keeps the strength
	run.call(3)
	Display.low_health_vignette = false
	v.step(1.0 / 60.0, m.low_health_state())
	var opt_vis: bool = v.rect.visible
	Display.low_health_vignette = true
	run.call(3)
	var s_before: float = v.strength
	m._dialogue = DialogueUI.new()
	v.step(1.0 / 60.0, m.low_health_state())
	var dlg_vis: bool = v.rect.visible
	m._dialogue.free()
	m._dialogue = null
	t._check("low health: option off -> hidden (%s); in a conversation hidden (%s), strength kept (%.2f)" % [
			opt_vis, dlg_vis, v.strength], not opt_vis and not dlg_vis and is_equal_approx(v.strength, s_before))
	# death: off at once; the arrival heal: fades out
	m._dead = true
	v.step(1.0 / 60.0, m.low_health_state())
	var dead_s: float = v.strength
	var dead_vis: bool = v.rect.visible
	m._dead = false
	run.call(3)
	m.stats.arrival = 5
	run.call(3, 1.0)
	m.stats.arrival = 0
	t._check("low health: off on death (%.2f, shown %s); fades out during the arrival heal (%.2f)" % [
			dead_s, dead_vis, v.strength], dead_s == 0.0 and not dead_vis and v.strength == 0.0)
	# the modern HUD's view is the whole screen, the remade cockpit's the windscreen: the rect follows it
	run.call(10, 0.1)
	var view: Rect2 = m.hud.cockpit.view_rect()
	t._check("low health: covers the 3D view %s" % view, v.rect.position == view.position and v.rect.size == view.size)
	m.stats.life = life0
	v.reset()


static func _journal(t: Node, m: Node) -> void:
	var badge: Dictionary = GameState.items.filter(func(x): return int(x.holder) % 10 == 0 and int(x.kind) == 10)[0]
	var s0 := Journal.stage(m)
	var h0 := int(badge.holder)
	badge.holder = 0
	badge.in_inventory = 1
	var s1 := Journal.stage(m)
	badge.in_inventory = 0
	badge.holder = h0
	var p0 := GameState.planet
	GameState.planet = 4
	GameState.planet4_visits = 1
	var s4a := Journal.stage(null)
	GameState.planet4_visits = 2
	var s4b := Journal.stage(null)
	GameState.planet = p0
	t._check("objective: planet 1 %s -> with the exit badge %s; planet 4 visit 1 %s, visit 2 %s" % [s0, s1, s4a, s4b],
		s0 == "p1_customs" and s1 == "p1_teleport" and s4a == "p4a_badge" and s4b == "p4b_find"
		and not Journal.objective(m).begins_with("obj_"))
	# clues: script messages and clue-scene lines, once each; saved with the game
	m.show_message("TEST MESSAGE")
	m.show_message("TEST MESSAGE")
	Journal.add(1, "Marchand", "A test clue")
	var saved: Dictionary = SaveGame.capture(m).get("journal", {})
	t._check("journal: script message kept once, clue scene 2.5 / lore 3 yes, greeting 0.1 no, saved (%d entries)" % Journal.entries.size(),
		Journal.entries.filter(func(e): return e.text == "TEST MESSAGE").size() == 1 and Journal.is_clue(2, 5)
		and Journal.is_clue(3, 1) and not Journal.is_clue(0, 1) and saved.get("entries", []).size() == Journal.entries.size())
	# hints: off by default; each reveal shows one more level
	Journal.set_hints_enabled(false)
	var off := Journal.hints_enabled()
	var n0 := Journal.hints(m).size()
	Journal.reveal_hint(m)
	var shown := Journal.hints(m)
	t._check("hints: toggle off, %d of %d shown after one reveal (\"%s\")" % [shown.size(), Journal.hint_count(m), shown[0] if shown else ""],
		not off and n0 == 0 and shown.size() == 1 and Journal.hint_count(m) == 3 and not String(shown[0]).begins_with("hint_"))
	# J opens the journal (the game waits); Esc menu shows the objective and a Journal button
	m.open_journal()
	await t.get_tree().process_frame
	var j: Journal = null
	for c in m.get_children():
		if c is Journal:
			j = c
	var obj_label: Label = j.find_child("Objective", true, false) if j else null
	t._check("journal: opens paused with the objective (\"%s\")" % (obj_label.text if obj_label else ""),
		j != null and t.get_tree().paused and obj_label != null and obj_label.text == Journal.objective(m))
	j.close()
	await t.get_tree().process_frame
	m.menu.open()
	var line: String = m.menu._objective.text
	m.menu._buttons["menu_journal"].pressed.emit()
	await t.get_tree().process_frame
	var mj: Journal = null
	for c in m.menu.get_children():
		if c is Journal:
			mj = c
	var opened := mj != null
	if mj:
		mj.close()
	await t.get_tree().process_frame
	t._check("Esc menu: objective line \"%s\", Journal button opens it over the menu (%s), Back returns (paused %s, menu %s)" % [line, opened, t.get_tree().paused, m.menu.visible],
		line == I18n.ui("menu_objective") % Journal.objective(m) and opened and t.get_tree().paused and m.menu.visible)
	m.menu.close()
