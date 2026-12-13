extends Node
## AGE gameplay rules (games/age/scripts/gameplay/): the survival stats and their clamp / environment tick,
## the item selector and inventory, the stasis-screen damage formula and the hit routines, Beings' and
## creatures' behaviour (wake, heading search, wind-up and hit-scan shot, death drop, mines, thrown items), the
## player's buttons on the 3D host, and the death edge to M9_00 (through the level runtime and without it).
## Run: godot --headless --path . res://tests/test_age_rules.tscn -- --game=age   (run_tests.sh adds --game=age)

var failures := 0
var checks := 0
const MIN_CHECKS := 64


func _ready() -> void:
	await get_tree().process_frame
	if Game.id != "age":
		_check("run with -- --game=age (current game: %s)" % Game.id, false)
		_finish()
		return
	_stats()
	_selector()
	_formula()
	_hits()
	_beings()
	_creatures()
	_mines_and_throw()
	await _host()
	await _death_runtime()
	_finish()


func _finish() -> void:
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


func _state() -> AgeState:
	var st := AgeState.new()
	st.new_game()
	AgeStats.install(st).reset()
	return st


## A headless level: state, world (AgeScriptWorld) and combat, the player object at `at` (original x, z).
func _level(level: String, at := Vector2.INF) -> AgeCombat:
	var st := _state()
	st.load_level(level)
	var w := AgeScriptWorld.new()
	w.load_age(AgeData.world(level).duplicate(true))
	var c := AgeCombat.new()
	c.rng.seed = 7
	c.setup(st, w, st.level_data)
	if at != Vector2.INF:
		c.player_obj().pos = Vector3(at.x, -15, at.y)
	return c


# ------------------------------------------------------------------ stats

func _stats() -> void:
	var st := _state()
	var s := AgeStats.install(st)
	_check("stats: AgeStats is the state's stats object (AgeScriptStats.of), new game 10 / 39 / 215 / 39 / 10",
		AgeScriptStats.of(st) == s and s.heat() == 10 and s.oxygen() == 39 and s.survival() == 215 and s.dose() == 39 and s.screen() == 10)
	s.set_stat(AgeStats.SCREEN, 25)
	var a := s.screen()
	s.set_stat(AgeStats.DOSE, -3)
	_check("clamp 0A2D:0008: screen <= 19 (%d); dose < 0 -> 0 and the screen drops to 0 (%d, %d)" % [a, s.dose(), s.screen()],
		a == 19 and s.dose() == 0 and s.screen() == 0)
	s.reset()
	s.set_stat(AgeStats.HEAT, 30)
	s.set_stat(AgeScriptStats.SURVIVAL, 400)
	s.set_stat(AgeStats.OXYGEN, 60)
	_check("clamp: heat <= 20, survival <= 215, oxygen <= 39", s.heat() == 20 and s.survival() == 215 and s.oxygen() == 39)
	s.reset()
	s.raw_set(AgeStats.OXYGEN, 0)
	var sv := s.survival()
	for k in 40:
		s.clamp_stats()
	_check("no oxygen: every 4th clamp costs 1 survival (40 clamps: -%d)" % (sv - s.survival()), sv - s.survival() == 10)
	s.reset()
	s.radar_on = false
	s.raw_set(AgeStats.HEAT, 3)
	var warns := []
	s.warning.connect(func(i): warns.append(i))
	sv = s.survival()
	for k in 10:
		s.env_tick(350, 80)
	_check("heat 3 (< 5): ALL string 17 every 3rd tick (14D0:0115 tests the count before ++), -1 survival each (10 ticks: -%d, %d warnings)" % [sv - s.survival(), warns.size()],
		sv - s.survival() == 3 and warns.size() == 3 and warns[0] == AgeStats.MSG_COLD)
	s.reset()
	s.radar_on = false
	for k in 350:
		s.env_tick(350, 80)
	var o2a := s.oxygen()
	s.env_tick(350, 80)
	_check("oxygen: -1 every params 0x10 + 1 ticks (350: %d, 351: %d)" % [o2a, s.oxygen()], o2a == 39 and s.oxygen() == 38)
	s.reset()
	s.radar_on = false
	for k in 800:
		s.env_tick(100000, 80)
	var da := s.dose()
	s.env_tick(100000, 80)
	_check("screen 10 drains 1 combat dose every 80 x (20 - 10) + 1 = 801 ticks (%d -> %d)" % [da, s.dose()], da == 39 and s.dose() == 38)
	s.reset()
	s.set_screen(19)
	var t19 := 0
	while s.dose() == 39 and t19 < 2000:
		s.env_tick(100000, 80)
		t19 += 1
	_check("a stronger screen drains faster: screen 19 -> 81 ticks (%d)" % t19, t19 == 81)
	s.reset()
	s.radar_period = 1110
	sv = s.survival()
	for k in 1110:
		s.env_tick(100000, 80)
	_check("the radar drains 1 survival every 1110 ticks while on", sv - s.survival() == 1)
	s.reset()
	s.screen_up()
	s.screen_up()
	var up := s.screen()
	for k in 30:
		s.screen_down()
	_check("F7 / F8: screen +1 / -1 within 0..19 (%d, then %d); weapon power = 19 - screen" % [up, s.screen()],
		up == 12 and s.screen() == 0 and s.weapon_power() == 19 and s.protection() == 0)
	s.illimited_life = true
	s.set_stat(AgeScriptStats.SURVIVAL, 5)
	_check("illimited life keeps survival at 215", s.survival() == 215)


# ------------------------------------------------------------------ selector

func _selector() -> void:
	var st := _state()
	var sel := AgeSelector.of(st)
	_check("selector: one per state, empty at a new game", AgeSelector.of(st) == sel and sel.selector == -1 and sel.armed == 0)
	var ok := sel.take(7)    # Laser E (class 1)
	_check("pick up: into the inventory and the empty selector", ok and sel.selector == 7 and sel.is_carried(7))
	sel.take(35)             # combat dose (tool)
	_check("a second item goes to the inventory, the selector keeps the first", sel.selector == 7 and sel.carried() == [7, 35])
	var ev := sel.toggle()
	_check("F1 on a weapon: armed 2, A(obj, 0x54); again: off, 0x55", ev == 0x54 and sel.armed == 2 and sel.toggle() == 0x55 and sel.armed == 0)
	sel.toggle()
	var r := sel.select(35)
	_check("a new selector item switches the old one off first (0x55) and starts off", r[0] == 0x55 and r[1] == 7 and sel.selector == 35 and sel.armed == 0)
	sel.toggle()
	_check("F1 on a tool: armed 1", sel.armed == 1)
	sel.set_preselect(1, 7)
	r = sel.swap_preselect(1)
	_check("preselect swap: the selector goes off and swaps with slot 1", r[0] == 0x55 and sel.selector == 7 and sel.pre1 == 35)
	st.take_item(7)
	_check("an item leaving the inventory (ITEM_TAKE) leaves its slot; AgeSelector.holds_item", sel.selector == -1 and AgeSelector.holds_item(st, 35) and not AgeSelector.holds_item(st, 7))
	var n := 0
	for it in st.items:
		if n >= 20:
			break
		if int(it.in_inventory) == 0 and int(it.holder) < 10:
			sel.take(int(it.index))
			n += 1
	_check("capacity: params 0x1A = 15 carried items (%d)" % sel.count(), sel.count() == 15)
	_check("cycle: Tab takes the next carried item", not sel.cycle(1).is_empty() and sel.selector >= 0)
	var d := sel.to_dict()
	var s2 := AgeSelector.new()
	s2.from_dict(d)
	_check("selector save round trip", s2.selector == sel.selector and s2.pre1 == sel.pre1 and s2.armed == sel.armed)


# ------------------------------------------------------------------ formula

func _formula() -> void:
	_check("2011:105A: max(0, amount x (power - protection)): 6 x (17 - 10) = 42, 6 x (5 - 10) = 0",
		AgeCombat.damage(6, 17, 10) == 42 and AgeCombat.damage(6, 5, 10) == 0)
	var st := _state()
	var t := AgeCombat.weapon_table(st)
	_check("NPC weapon table [0x34DE] (last item per type, classes 1/2/11/12): %s" % str(t),
		t[1] == 2 and t[3] == 2 and t[5] == 6 and t[7] == 500 and t[8] == 1000 and t[9] == 1 and t[12] == 6 and t[13] == 10)


func _hits() -> void:
	var c := _level("M1_00", Vector2(0, 0))
	var s := c.stats
	var sv := s.survival()
	var dmg := c.hit_player(6, 12, 17)
	_check("hit on the player: 1 combat dose first, protection = screen 10: 6 x (17 - 10) = %d" % dmg,
		dmg == 42 and s.survival() == sv - 42 and s.dose() == 38)
	_check("D(player, 12) raised", c.events.has(["D", -c.player_index, 12]))
	s.raw_set(AgeStats.DOSE, 1)
	sv = s.survival()
	dmg = c.hit_player(6, 12, 17)
	_check("with the last dose spent the screen protects no more: 6 x 17 = %d" % dmg, dmg == 102 and s.dose() == 0)
	s.reset()
	dmg = c.hit_player(50, -1, 99)
	_check("type -1 = a flat 2", dmg == 2)
	dmg = c.hit_player(1, 9, 30)
	_check("stunner: the player cannot move for params +0x26 ticks (%d)" % c.player_stun, c.player_stun == 90)
	c.events.clear()
	c.hit_player(1000, 8, 19)
	_check("a mine (1000 x 9) kills: survival 0, D(player, 8) then D(player, 0x60)", s.survival() == 0
		and c.events.has(["D", -c.player_index, 8]) and c.events.has(["D", -c.player_index, 0x60]))
	c.dead = true
	_check("dead: nothing more hits", c.hit_player(1000, 8, 19) == 0)


# ------------------------------------------------------------------ Beings

func _beings() -> void:
	var c := _level("M1_00")
	# MOTO2 obj 197 (hostile, holds item 3, speed 12, plasma 5 power 18)
	var n := c.npc_of(197)
	var o := c._obj(197)
	c.player_obj().pos = Vector3(o.pos.x + 3000, -15, o.pos.z)
	c.tick()
	_check("Being 197: dormant at load, stays so beyond the wake range (params 0x18 = 1850)", int(n.rt_dormant) == 1)
	c.player_obj().pos = Vector3(o.pos.x + 400, -15, o.pos.z)
	c.tick()
	_check("within the wake range it wakes (rt_dormant 0)", int(n.rt_dormant) == 0)
	for k in 9:
		c.tick()
	var h := int(n.rt_heading)
	_check("heading search: toward the player (+x = 90 degrees, 5-degree steps, it sways): %d" % h, absi(h - 90) <= 10 and h % 5 == 0)
	var x0 := o.pos.x
	for k in 20:
		c.tick()
	_check("it turns (12 / tick) and drives toward the player (x %.0f -> %.0f, heading %d)" % [x0, o.pos.x, AgeCombat.heading_of(o.m)],
		o.pos.x > x0 + 50 and absi(AgeCombat.heading_of(o.m) - 90) <= 12)
	var p := c.player_pos()
	_check("hover: within 100 units y = d / 10 - 14, else -5 (%d)" % int(o.pos.y), int(o.pos.y) == c.hover_y(o))
	# fire: within params 0x0E (100) the count reaches fire_period (15), 10-tick wind-up, then the hit
	c.player_obj().pos = Vector3(o.pos.x + 60, -15, o.pos.z)
	n.rt_fire_count = 0
	var hits := []
	var winds := []
	c.player_hit.connect(func(d, k, _s): hits.append([d, k, c.ticks]))
	c.windup.connect(func(w): winds.append(c.ticks))
	var t0 := c.ticks
	for k in 30:
		c.tick()
	_check("fire count 15 -> wind-up of 10 (counted down from the same tick: the shot 9 ticks later) (%s, %s)" % [winds, hits],
		winds.size() >= 1 and hits.size() >= 1 and int(hits[0][2]) - int(winds[0]) == 9 and int(winds[0]) - t0 == 15)
	_check("its shot: table[5] = 6 x (18 - 10) = 48, type 5", not hits.is_empty() and int(hits[0][0]) == 48 and int(hits[0][1]) == 5)
	# a static (mode 2) Being does not move or fire
	var cust := c.npc_of(152)
	var co := c._obj(152)
	cust.rt_dormant = 0
	c.player_obj().pos = Vector3(co.pos.x + 50, -15, co.pos.z)
	var cx := co.pos
	for k in 40:
		c.tick()
	_check("mode 2 (friendly static): neither moves nor shoots", co.pos.x == cx.x and co.pos.z == cx.z and int(cust.rt_fire_delay) == 0)
	# the player's shot: power 19 - screen; a hit makes it hostile
	c.stats.reset()
	var d := c.hit_npc(152, 10, 13, c.stats.weapon_power(), true)
	_check("player shot on a Being: 10 x (19 - 10) = %d; it turns hostile (mode 0)" % d, d == 90 and int(cust.mode) == 0 and int(cust.hp) == 910)
	# death drop
	c.player_obj().pos = Vector3(o.pos.x + 60, -15, o.pos.z)
	c.events.clear()
	var it3: Dictionary = c.state.item(3)
	d = c.hit_npc(197, 500, 7, 9, true)
	_check("a grenade kills Being 197: hp 0, D(obj, 7), D(obj, 0x60)", int(n.hp) == 0 and c.events.has(["D", -197, 7]) and c.events.has(["D", -197, 0x60]))
	var io := c._obj(int(it3.world_obj))
	_check("its item (3, grenade) drops at the body: class 11 -> 1, shown there", int(n.held_item) == 99 and int(it3.holder) == 1
		and io != null and not io.hidden and io.pos.x == o.pos.x and io.pos.z == o.pos.z)
	_check("a dead Being takes no more hits", c.hit_npc(197, 10, 12, 9) == -1)
	var sp := c.search_heading(0, 0, 0)
	c.player_obj().pos = Vector3(0, -15, 1000)
	_check("heading search: due +z = 0, due -x = 270", c.search_heading(0, 0, 33) == 0 and (func():
		c.player_obj().pos = Vector3(-1000, -15, 0)
		return c.search_heading(0, 0, 33) == 270).call())


# ------------------------------------------------------------------ creatures

func _creatures() -> void:
	var c := _level("M1_00")
	_check("creatures: one record per object with id 2..30 (%d), hp from the species" % c.creatures.size(),
		c.creatures.size() == 21 and int(c.creatures[0].hp) == int(c.species[int(c.creatures[0].id)].hp))
	var rec: Dictionary = {}
	for r in c.creatures:
		if int(r.id) == 6:  # Krab: speed 4, power 40 type 3 (gas, table 2), protection 8, period 30, aggressive
			rec = r
			break
	var o := c._obj(int(rec.obj_index))
	c.player_obj().pos = Vector3(o.pos.x + 60, -15, o.pos.z)
	var hits := []
	c.player_hit.connect(func(d, k, _s): hits.append([d, k]))
	for k in 45:
		c.tick()
	_check("Krab: attack period 30 + wind-up 10: gas 2 x (40 - 10) = 60 (%s)" % [hits], hits.size() == 1 and hits[0] == [60, 3])
	var d := c.hit_creature(o.index, 10, 12, 19)
	_check("player shot on the Krab: protection 8: 10 x (19 - 8) = %d" % d, d == 110 and int(rec.hp) == 0)
	_check("dead creature: no AI, no hit", c.hit_creature(o.index, 10, 12, 19) == -1)
	c.player_obj().pos = Vector3(o.pos.x + 5000, -15, o.pos.z + 5000)
	var far: Dictionary = {}
	for r in c.creatures:
		if int(r.hp) > 0:
			far = r
			break
	var fo := c._obj(int(far.obj_index))
	var fp := fo.pos
	for k in 5:
		c.tick()
	_check("beyond half the view range a creature does not act", fo.pos == fp)


# ------------------------------------------------------------------ mines, thrown items

func _mines_and_throw() -> void:
	var c := _level("M2_00")
	_check("M2_00 mines: class-1 items with placeholder ids 800..809 (%d)" % c.mines.size(), c.mines.size() >= 10)
	var mi: int = c.mines[0]
	var mo := c._obj(int(c.state.item(mi).world_obj))
	c.player_obj().pos = Vector3(mo.pos.x + 20, -15, mo.pos.z)
	c.mines_vs_player()
	_check("an unarmed mine (var 0) does nothing", c.stats.survival() == 215)
	mo.var_byte = 1
	c.player_obj().pos = Vector3(mo.pos.x + 60, -15, mo.pos.z)
	c.mines_vs_player()
	var at60 := c.stats.survival()
	c.player_obj().pos = Vector3(mo.pos.x + 49, -15, mo.pos.z)
	c.events.clear()
	c.mines_vs_player()
	_check("an armed mine within 50 (not 60): D(mine, 0x62) and 1000 x (19 - 10) kills", at60 == 215 and c.stats.survival() == 0
		and c.events.has(["D", -mo.index, 0x62]))
	# throw
	var c2 := _level("M1_00", Vector2(0, 0))
	c2.selector.take(7)
	var to := c2.throw_item(7, 90)
	var start := to.pos if to else Vector3.ZERO
	for k in 8:
		c2.tick()
	_check("F10: O(7, 2), the item flies 10 units a tick along the heading for 6 ticks, then lies there (x %.0f -> %.0f)" % [start.x, to.pos.x if to else 0.0],
		to != null and c2.events.has(["O", 7, 2]) and not c2.selector.is_carried(7) and absf(to.pos.x - start.x - 60) < 1.5 and c2.projectiles.is_empty())
	_check("thrown item: in this level, its placeholder shown", int(c2.state.item(7).level) == 100 and not to.hidden)


# ------------------------------------------------------------------ host

func _host() -> void:
	var host := AgeMain.new()
	host.manual = true
	add_child(host)
	(Game.state() as AgeState).new_game()
	host.build("M1_00")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var g := host.gameplay
	_check("host: AgeMain attaches AgeGameplay; stats shared with AgeScriptStats.of(state)", g != null
		and AgeScriptStats.of(host.state) == g.stats and g.combat.npcs.size() == 35)
	g.stats.reset()
	g.selector.reset()
	g.selector.take(7)  # laser E: charge 1, damage 2, kind 12
	var n := g.combat.npc_of(197)
	var hp := int(n.hp)
	var dose := g.stats.dose()
	var fire_snds := []
	g.combat.tool_sound.connect(func(i, snd): fire_snds.append([i, snd]))
	var fired_sig := []
	var spy := func(i, _k, _t): fired_sig.append(i)
	g.combat.player_fired.connect(spy)
	g.selector.select(7)
	var unarmed := g.combat.fire(197) or g.fire()
	_check("fire with the weapon selected but not armed (07B9:0749 / 1FBF need [0x813] = 2): no shot, not armed by it, no dose, no sound, no beams",
		not unarmed and g.selector.armed == 0 and g.stats.dose() == dose and int(n.hp) == hp and fire_snds.is_empty() and fired_sig.is_empty())
	g.combat.player_fired.disconnect(spy)
	g.toggle_selector()   # F1: armed (2)
	var far := g.combat.fire(197)
	_check("a shot plays the weapon's own sound (1A7E:263B, record +4 = %d)" % int(g.state.item(7).get("sound", 0)),
		int(g.state.item(7).get("sound", 0)) == 0 or fire_snds == [[7, int(g.state.item(7).sound)]])
	# the player's step against a Being (0600:07F9..08EA) and the bump (0A2D:0791)
	var bo := g.combat._obj(197)
	var stop := g.combat._p(AgeCombat.P_NPC_STOP, 12)
	_check("a living, shown Being blocks a player step ending within params 0x0C (%d) on both axes" % stop,
		g.combat.being_blocks(bo.pos.x + stop - 1, bo.pos.z) and not g.combat.being_blocks(bo.pos.x + stop, bo.pos.z))
	var sv0 := g.stats.survival()
	host.player.being_bump = true
	var j0: int = host.player.jolts
	g.tick()
	_check("bumping a Being while still moving costs 1 survival (%d -> %d) and jolts the view (29D7:000F), flag consumed" % [sv0, g.stats.survival()],
		g.stats.survival() == sv0 - 1 and not host.player.being_bump and host.player.jolts == j0 + 1)
	_check("fire at a Being more than 180 units away on an axis (1A7E:23E8): the dose is spent, nothing is hit (%d)" % int(n.hp),
		far and int(n.hp) == hp and g.stats.dose() == dose - 1 and not g.combat.last_shot_in_range)
	g.combat.view_pos = g.combat._obj(197).pos + Vector3(100, 0, -150)   # within 180 on every axis
	dose = g.stats.dose()
	var shot := g.combat.fire(197)
	g.combat.view_pos = null
	_check("fire with the weapon armed (F1, A 0x54): cost 1 dose, 2 x (19 - 10) = 18 on Being 197 (%d -> %d)" % [hp, int(n.hp)],
		shot and g.selector.armed == 2 and g.stats.dose() == dose - 1 and int(n.hp) == hp - 18)
	g.stats.raw_set(AgeStats.DOSE, 0)
	_check("no combat dose: no shot", not g.combat.fire(197))
	g.selector.take(22)  # Gravitik bomb: class 1, kind 8: never fired
	g.selector.select(22)
	g.toggle_selector()
	g.stats.reset()
	_check("a mine / the bomb (kind 8) is never fired, even armed (07B9:1FE6)", g.selector.armed == 2 and not g.combat.fire(197))
	# tool tick: a combat dose item switched on gives 1 dose a tick
	g.selector.take(35)
	g.selector.select(35)
	g.selector.toggle()
	g.stats.raw_set(AgeStats.DOSE, 10)
	var tool_snds := []
	g.combat.tool_sound.connect(func(i, snd): tool_snds.append([i, snd]))
	for k in 5:
		g.combat.tool_tick()
	_check("each unit used plays the item's own sound (07B9:23EA, record +4 = %d): %d sounds" % [int(host.state.item(35).get("sound", 0)), tool_snds.size()],
		int(host.state.item(35).get("sound", 0)) == 0 or (tool_snds.size() == 5 and tool_snds[0] == [35, int(host.state.item(35).sound)]))
	_check("active combat-dose tool: +1 dose a tick from its 80 units (%d, %d left)" % [g.stats.dose(), int(host.state.item(35).charge)],
		g.stats.dose() == 15 and int(host.state.item(35).charge) == 75)
	tool_snds.clear()
	var used := g.combat.use_on(g.combat.player_index)
	_check("a tool used on an object in reach plays its sound first (07B9:1F7E), then O(item, 3)",
		used and tool_snds.size() == 1 and tool_snds[0][0] == 35)
	# interact: pick up the aimed item
	var it := host.state.item(54)  # oxygen, M1_00 obj 145
	var r := g.combat.interact(int(it.world_obj))
	_check("E on an item's placeholder: picked up (O 1), object hidden", r == "pick" and g.selector.is_carried(54)
		and g.combat._obj(145).hidden and g.combat.events.has(["O", 54, 1]))
	# the fallback death edge (no runtime): 15 frames, then M9_00
	g.stats.raw_set(AgeScriptStats.SURVIVAL, 0)
	for k in 16:
		g.tick()
	_check("death without the runtime: controls frozen, 15 frames, then M9_00 asked", g.death_request == "M9_00" and not host.player.controls_enabled)
	host.queue_free()
	await get_tree().process_frame


func _death_runtime() -> void:
	var st := AgeState.new()
	st.new_game()
	var s := AgeStats.install(st)
	var tr := AgeTravel.new(st)
	add_child(tr)
	await tr.enter("M1_00")
	var c := AgeCombat.new()
	c.setup(st, tr.runtime.world, tr.runtime.level_data, tr.runtime.npcs)
	c.vm = tr.runtime.vm
	_check("runtime: its stats object is the AgeStats and its NPC list is the combat's", tr.runtime.stats == s and c.npcs == tr.runtime.npcs)
	c.hit_player(1000, 8, 19)
	await tr.run(17)
	_check("death through the level runtime: a mine kills, 15 frames, then M9_00 (M1_00 not cached)",
		tr.runtime.level == "M9_00" and not st.has_cache("M1_00"))
	tr.queue_free()
