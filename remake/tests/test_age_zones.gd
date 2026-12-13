extends Node
## AGE player zones in real play (README "AGE player zones"): the player's zone test (0600:0C33, the runtime's
## player_zone_tick, wired by AgeMainScripts) fires the level's zone triggers while the FORMEC is DRIVEN by the
## move action through the 3D host with the scripts on (AgeMain + AgeMainScripts + AgeGameplay running on their
## own _process ticks); no runtime entry point is called here. Covered:
##   * M1_00 bridge lifts (zones 119 / 120): driving onto the south lift raises both and carries the player to the
##     deck (zone 109 on, the acid 108 off), driving across to the north lift brings them down; no acid on the deck;
##   * the fall-off penalty (zone 109 leave): strafing off the raised deck = survival -200;
##   * acid (zone 108 contact, "CAREFUL ACID!"): -10 survival per 70 ms tick while inside, the message, none outside;
##   * M2_00 zone 117 (the ending): driving into the bunker's zone sets gvar18 = 1, "Connect the Gravitik bomb!";
##   * the leave of zone 100 (M1_00 T30: obj#25 var back to 0) after its enter (T29: 1);
##   * a disabled zone (ZONE_OFF while inside) fires no leave; no zone test with --noclip;
##   * a turret zone (418 -> LAZFIX obj#118): the shot hits the player;
##   * the acid look: the tag-3 polygons are out of the road mask and in the acid field (AgeEnvArt / age_ground);
##     the M2_00 quicksand (tag 6) likewise in its own field;
##   * the turret shot in F2: PROJECT.3D unrotated, as the original's pool object;
##   * the centrifuges (M1_00 zone 106 / obj#71, M2_00 zones 104 / obj#62 and 108 / obj#50): driving in starts the
##     ride; the drum's spin turns the rider's heading 3 (M1_00) / 6 (M2_00) degrees per tick (2ED1:1A81 applies
##     the carrier's rotation to the carried matrix), the player's own turn is kept (07B9:0B88 turns before the
##     riding test at 0BA4), the four ramps hit end the ride with the new heading (exactly +90 / absolute 90 plus
##     two ticks of spin, as the original: one behaviour op a tick, the carried spin until +0x5E is cleared), kept after
##     the release (no further spin), controls free.
## Run: godot --headless --path . res://tests/test_age_zones.tscn -- --game=age   (run_tests.sh adds --game=age)

var failures := 0
var checks := 0
const MIN_CHECKS := 26
## Real-time limit of one drive (headless frames are not throttled: the 70 ms ticks follow real time).
const DRIVE_S := 8.0


func _ready() -> void:
	await get_tree().process_frame
	if Game.id != "age":
		_check("run with -- --game=age (current game: %s)" % Game.id, false)
		_finish()
		return
	await _lifts_and_fall()
	await _acid()
	await _leave_and_disabled()
	await _turret()
	await _ending_zone()
	await _centrifuge("M1_00", 71, 106, [-1206.0, -3700.0, 0.0], [72, 73, 74, 75], 3.0, 1)
	await _centrifuge("M2_00", 62, 104, [1960.0, 1492.0, 90.0], [63, 64, 65, 66], 6.0, 2)
	await _centrifuge("M2_00", 50, 108, [-2992.0, -2040.0, 0.0], [33, 29, 27, 80], 6.0, 2)
	_finish()


func _finish() -> void:
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	get_tree().quit(0 if failures == 0 else 1)


func _check(what: String, ok: bool) -> void:
	checks += 1
	if ok:
		print("  ok   " + what)
	else:
		failures += 1
		print("  FAIL " + what)


# ------------------------------------------------------------------ helpers

## A level in the real host with the scripts on (the runtime ticks itself, AgeMain keeps the id-1 object on the
## player, AgeGameplay ticks the combat).
func _build(level: String) -> AgeMain:
	var st: AgeState = Game.state()
	st.new_game()
	AgeScriptStats.of(st).reset()
	var m: AgeMain = load("res://games/age/scenes/age_main.tscn").instantiate()
	m.manual = true
	m.scripts_on = true
	add_child(m)
	m.build(level)
	for i in 5:
		await get_tree().process_frame
	return m


func _free(m: AgeMain) -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right"]:
		Input.action_release(a)
	m.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


## Puts the FORMEC at original (x, z) facing original heading h (0 = +z, 90 = +x), at its hover height.
func _place(m: AgeMain, x: float, z: float, h: float) -> void:
	var y := m.player.global_position.y
	var g := WorldLoader.to_godot([x, 0.0, z])
	m.player.global_position = Vector3(g.x, y, g.z)
	m.player.rotation = Vector3(0, -deg_to_rad(h), 0)
	await get_tree().physics_frame
	await get_tree().process_frame


## Holds `action` (the player's own move input) until pred() is true or `limit` seconds pass. Returns pred().
func _drive(action: String, pred: Callable, limit := DRIVE_S) -> bool:
	Input.action_press(action)
	var t0 := Time.get_ticks_msec()
	var ok := false
	while Time.get_ticks_msec() - t0 < int(limit * 1000.0):
		await get_tree().physics_frame
		if pred.call():
			ok = true
			break
	Input.action_release(action)
	return ok


## Waits (no input) until pred() or `limit` seconds.
func _wait(pred: Callable, limit := DRIVE_S) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(limit * 1000.0):
		await get_tree().process_frame
		if pred.call():
			return true
	return false


func _rt(m: AgeMain) -> AgeLevelRuntime:
	return m.scripts.runtime if m.scripts else null


func _survival() -> int:
	return AgeScriptStats.of(Game.state()).get_stat(AgeScriptStats.SURVIVAL)


func _zone_ids(m: AgeMain) -> Dictionary:
	var out := {}
	for i in m.loader.zones.size():
		out[i] = int(m.loader.zones[i].id)
	return out


func _record(m: AgeMain, id: int) -> int:
	for i in m.loader.zones.size():
		var zid := int(m.loader.zones[i].id)
		if zid == id or zid == id + 100:
			return i
	return -1


func _orig(m: AgeMain) -> Vector3:
	return WorldLoader.to_original(m.player.global_position)


# ------------------------------------------------------------------ M1_00 lifts, fall-off

func _lifts_and_fall() -> void:
	var m := await _build("M1_00")
	var rt := _rt(m)
	if rt == null:
		_check("M1_00: scripts runtime", false)
		await _free(m)
		return
	var a: WorldObj = m.loader.objects[91]
	var b: WorldObj = m.loader.objects[92]
	var me := m.player_obj()
	var r108 := _record(m, 108)
	var r109 := _record(m, 109)
	var s0 := _survival()
	# south of the south lift (zone 119: x 3276..3342, z 3105..3127), heading +z along the bridge
	await _place(m, 3310, 3050, 0)
	var hit := await _drive("move_forward", func() -> bool: return a.var_byte == 1 or rt.riding)
	var up := await _wait(func() -> bool: return a.pos.y == -35.0 and b.pos.y == -35.0 and not rt.riding)
	_check("M1_00 lift: driving onto the south lift (zone 119 enter) starts both lifts (%s) and rides the player up (lifts at %.0f / %.0f, eye %.0f units; ride over: %s)" % [hit, -a.pos.y, -b.pos.y, -me.pos.y, not rt.riding],
		hit and up and me.pos.y == -50.0)
	_check("M1_00 lift: on the deck the deck zone 109 is on and the acid 108 under it off (ids %d / %d)" % [int(m.loader.zones[r109].id), int(m.loader.zones[r108].id)],
		int(m.loader.zones[r109].id) == 109 and int(m.loader.zones[r108].id) == 208)
	var down_hit := await _drive("move_forward", func() -> bool: return a.var_byte == 0 or rt.riding)
	var down := await _wait(func() -> bool: return a.pos.y == 0.0 and b.pos.y == 0.0 and not rt.riding)
	var o := _orig(m)
	_check("M1_00 lift: driving over the deck to the north lift (zone 120 enter at z %.0f) brings both down with the player (lifts %.0f / %.0f, eye %.0f); no acid damage on the way (survival %d -> %d)" % [o.z, -a.pos.y, -b.pos.y, -me.pos.y, s0, _survival()],
		down_hit and down and me.pos.y == -15.0 and _survival() == s0)
	_check("M1_00 lift: back down, 109 is off again (no leave fired: the record's flag stays set) and the acid 108 on (ids %d / %d)" % [int(m.loader.zones[r109].id), int(m.loader.zones[r108].id)],
		int(m.loader.zones[r109].id) == 209 and int(m.loader.zones[r108].id) == 108 and rt.zone_inside[r109] == 1 and _survival() == s0)
	await _free(m)
	# the fall-off: up again from the south, then strafe off the deck sideways (leave zone 109: T127, -200)
	m = await _build("M1_00")
	rt = _rt(m)
	a = m.loader.objects[91]
	await _place(m, 3310, 3050, 0)
	await _drive("move_forward", func() -> bool: return a.var_byte == 1 or rt.riding)
	await _wait(func() -> bool: return a.pos.y == -35.0 and not rt.riding)
	await _drive("move_forward", func() -> bool: return _orig(m).z > 3180.0, 3.0)
	s0 = _survival()
	var fell := await _drive("move_right", func() -> bool: return _survival() <= s0 - 200)
	o = _orig(m)
	_check("M1_00 fall-off: strafing off the raised deck at x %.0f (zone 109: x 3258..3362) fires its leave: survival %d -> %d (-200), 108 on, 109 off" % [o.x, s0, _survival()],
		fell and int(m.loader.zones[_record(m, 108)].id) == 108 and int(m.loader.zones[_record(m, 109)].id) == 209)
	await _free(m)


# ------------------------------------------------------------------ acid

func _acid() -> void:
	var m := await _build("M1_00")
	var rt := _rt(m)
	var lines: Array = []
	rt.message_line.connect(func(t: String, _s: String) -> void: lines.append(t))
	# in the acid channel's ground polygon (tag 3, x 2976..3881, z 3124..3279: walkable, the grid clears its box)
	# east of the acid zone 108 (x 3012..3628, z 3132..3272), heading west into it
	await _place(m, 3700, 3200, 270)
	var s_out := _survival()
	await _wait(func() -> bool: return false, 0.5)
	var dry := _survival() == s_out
	var s0 := _survival()
	var burnt := await _drive("move_forward", func() -> bool: return _survival() < s0)
	await _wait(func() -> bool: return false, 0.1)
	var t0 := rt.ticks
	var v0 := _survival()
	await _wait(func() -> bool: return rt.ticks >= t0 + 6, 3.0)
	var t1 := rt.ticks
	var v1 := _survival()
	var o := _orig(m)
	var said := false
	for l in lines:
		said = said or String(l).contains("CAREFUL ACID")
	_check("M1_00 acid: outside the zone nothing burns (%s); driven into zone 108 at x %.1f the contact trigger burns (%s) and says CAREFUL ACID (%s)" % [dry, o.x, burnt, said],
		dry and burnt and said and floorf(o.x) <= 3628.0)   # the zone test reads the integer x (24.8 >> 8, floor)
	_check("M1_00 acid: the rate is 10 survival a 70 ms tick while inside (%d -> %d over %d ticks)" % [v0, v1, t1 - t0],
		t1 > t0 and v0 - v1 == 10 * (t1 - t0))
	# the remake look draws this channel as acid, not as road (bake_ground_roads.py, AgeEnvArt, age_ground.gdshader)
	var env: AgeEnvArt = m.env_art
	var q := WorldLoader.to_godot([3300.0, 0.0, 3200.0])
	var q2 := Vector2(q.x, q.z)
	var road_at := _field("ground_roads_M1_00", q2)
	var acid_in := env.acid_distance(q2) if env else -9.0
	var road_q := WorldLoader.to_godot([3310.0, 0.0, 3000.0])
	var acid_road := env.acid_distance(Vector2(road_q.x, road_q.z)) if env else 9.0
	_check("M1_00 acid look: under PONT00 (3300, 3200) the road mask is %.2f (not road), the acid field %.1f m inside; the road south of the lift %.1f m outside; ground material acid on (%s)" % [road_at, acid_in, -acid_road, env != null and float(env.ground_material.get_shader_parameter("acid_amount")) == 1.0],
		road_at < 0.3 and acid_in > 2.0 and acid_road < -2.0 and env != null and float(env.ground_material.get_shader_parameter("acid_amount")) == 1.0)
	var lane := env.ground_detail.sample(q2).y if env and env.ground_detail else -1.0
	_check("M1_00 acid look: the channel is flat and free of scatter (GroundDetail lane %.2f there)" % lane, lane > 0.9)
	await _free(m)


## A baked L8 field (games/age/data/worlds/<name>.json) at Godot xz q (0..1; 0 outside it).
func _field(name: String, q: Vector2) -> float:
	var t = JSON.parse_string(FileAccess.get_file_as_string(Game.get_def("age").data("worlds/%s.json" % name)))
	if not t is Dictionary:
		return -1.0
	var b := Marshalls.base64_to_raw(String(t.data))
	var x := int((q.x - float(t.origin[0])) / float(t.texel))
	var y := int((q.y - float(t.origin[1])) / float(t.texel))
	if x < 0 or y < 0 or x >= int(t.w) or y >= int(t.h):
		return 0.0
	return b[y * int(t.w) + x] / 255.0


# ------------------------------------------------------------------ zone 100 leave, ZONE_OFF while inside, noclip

func _leave_and_disabled() -> void:
	var m := await _build("M1_00")
	var rt := _rt(m)
	var o25: WorldObj = m.loader.objects[25]
	var r100 := _record(m, 100)
	# zone 100 (x -34..36, z -34..28; T29 enter: obj#25 var 1, T30 leave: 0); come in from the south
	await _place(m, 0, -80, 0)
	var entered := await _drive("move_forward", func() -> bool: return o25.var_byte == 1, 3.0)
	var left := await _drive("move_forward", func() -> bool: return o25.var_byte == 0)
	var o := _orig(m)
	_check("M1_00 zone 100: driven in, its enter runs (obj#25 var 1: %s); driven out at z %.0f, its leave runs (var 0: %s)" % [entered, o.z, left],
		entered and left and o.z > 28.0 and rt.zone_inside[r100] == 0)
	# back in, then the zone is switched off while inside (as ZONE_OFF does: id + 100): leaving fires nothing
	await _place(m, 0, 0, 180)
	var back := await _wait(func() -> bool: return o25.var_byte == 1, 2.0)
	m.loader.zones[r100].id = 200
	await _drive("move_forward", func() -> bool: return _orig(m).z < -60.0, 3.0)
	await _wait(func() -> bool: return false, 0.3)
	_check("M1_00 zone 100 switched off while inside (id 200): driving out fires no leave (obj#25 var %d, flag kept %d)" % [o25.var_byte, rt.zone_inside[r100]],
		back and o25.var_byte == 1 and rt.zone_inside[r100] == 1)
	# switched on again with the player gone: the leave fires then
	m.loader.zones[r100].id = 100
	var late := await _wait(func() -> bool: return o25.var_byte == 0, 2.0)
	_check("M1_00 zone 100 switched on again with the player outside: the pending leave fires now (var %d)" % o25.var_byte,
		late and rt.zone_inside[r100] == 0)
	# --noclip (the debug "No Collision") skips the zone test
	m.player.noclip = true
	await _place(m, 0, 0, 0)
	await _wait(func() -> bool: return false, 0.5)
	var quiet := o25.var_byte == 0 and rt.zone_inside[r100] == 0
	m.player.noclip = false
	var again := await _wait(func() -> bool: return o25.var_byte == 1, 2.0)
	_check("M1_00 --noclip: no zone events inside zone 100 (%s); collision back on, the enter fires (%s)" % [quiet, again],
		quiet and again)
	await _free(m)


# ------------------------------------------------------------------ turret zone

func _turret() -> void:
	var m := await _build("M1_00")
	var rt := _rt(m)
	var t: WorldObj = m.loader.objects[118]
	var hits: Array = []
	m.gameplay.combat.player_hit.connect(func(d: int, k: int, src: WorldObj) -> void: hits.append([d, k, src]))
	# zone 418 (x 160..444, z -2536..-2380) is LAZFIX obj#118's (at 416, -2464, heading 270: it fires along -x)
	m.set_classic_look(true)
	await _place(m, 300, -2464, 90)
	var s0 := _survival()
	# F2: the shot is PROJECT.3D (a 6-unit line on x at height 5, colour 1), never turned (the original's pool
	# object keeps its unrotated matrix, 116C:1B01): along world x even though this turret fires along -x
	var drawn := await _wait(func() -> bool: return m.find_children("TurretShot*", "Node3D", false, false).size() > 0, 4.0)
	var basis_ok := false
	var dir_ok := false
	if drawn:
		var sn: Node3D = m.find_children("TurretShot*", "Node3D", false, false)[0]
		var cm := sn.get_node_or_null("Classic") as Node3D
		basis_ok = cm != null and cm.visible and cm.global_basis.orthonormalized().is_equal_approx(Basis.IDENTITY)
		dir_ok = (-sn.global_basis.z).dot(Vector3(-1, 0, 0)) > 0.99   # the remake bolt's root looks along the flight
	_check("M1_00 turret shot in F2: PROJECT.3D drawn unrotated, as the original (drawn %s, identity %s; root along -x %s)" % [drawn, basis_ok, dir_ok],
		drawn and basis_ok and dir_ok)
	var shot := await _wait(func() -> bool: return not hits.is_empty(), 4.0)
	var h: Array = hits[0] if shot else [0, 0, null]
	_check("M1_00 turret zone 418: inside it, LAZFIX obj#118 fires (heading %d) and the shot hits the player: damage %d kind %d from obj#%d (survival %d -> %d)" % [AgeCombat.heading_of(t.m), int(h[0]), int(h[1]), (h[2] as WorldObj).index if h[2] else -1, s0, _survival()],
		shot and int(h[1]) == 12 and h[2] == t and int(h[0]) > 0)
	await _free(m)


# ------------------------------------------------------------------ M2_00 zone 117

func _ending_zone() -> void:
	var m := await _build("M2_00")
	var rt := _rt(m)
	var st: AgeState = Game.state()
	var lines: Array = []
	rt.message_line.connect(func(tx: String, _s: String) -> void: lines.append(tx))
	# the entry freezes the player for its opening sequence; wait for it to end
	var free := await _wait(func() -> bool: return not rt.frozen and not m.scripts.drives_player(), 30.0)
	for n in rt.npcs:   # the bunker's defences would shoot (as in the DOSBox replay, step 7)
		n["hp"] = 0
	# inside the bunker 13 units short of zone 117, heading 0 (player_travel_story.md §8)
	await _place(m, -4000, 4180, 0)
	var ok := await _drive("move_forward", func() -> bool: return st.get_var(18) == 1)
	var said := false
	for l in lines:
		said = said or String(l).contains("Gravitik")
	var o := _orig(m)
	_check("M2_00 zone 117 (the ending): opening sequence over (%s); driven in at (%.0f, %.0f), gvar18 = %d, \"Connect the Gravitik bomb!\" (%s)" % [free, o.x, o.z, st.get_var(18), said],
		free and ok and said)
	# the quicksand (tag-6 polygon, zone 118; 2026-10-08): out of the road mask, in its own field, flat and
	# scatter-free, drawn by the ground shader (sand_amount); the slab road north of it stays road
	var env: AgeEnvArt = m.env_art
	var q := WorldLoader.to_godot([4350.0, 0.0, 280.0])
	var q2 := Vector2(q.x, q.z)
	var road_at := _field("ground_roads_M2_00", q2)
	var sand_in := env.sand_distance(q2) if env else -9.0
	var acid_there := env.acid_distance(q2) if env else 9.0
	var lane := env.ground_detail.sample(q2).y if env and env.ground_detail else -1.0
	var on := env != null and float(env.ground_material.get_shader_parameter("sand_amount")) == 1.0
	_check("M2_00 quicksand look: at (4350, 280) the road mask is %.2f (not road), the quicksand field %.1f m inside (acid %.1f), GroundDetail lane %.2f (flat, no scatter), shader on (%s)" % [road_at, sand_in, acid_there, lane, on],
		road_at < 0.3 and sand_in > 2.0 and acid_there < 0.0 and lane > 0.9 and on)
	await _free(m)


# ------------------------------------------------------------------ centrifuges

## Waits for the next 70 ms tick, then one frame (the host / scripts draw it).
func _tick(rt: AgeLevelRuntime) -> void:
	var t := rt.ticks
	while rt.ticks == t:
		await get_tree().process_frame
	await get_tree().process_frame


func _hd(m: AgeMain) -> float:
	return fposmod(-m.player.rotation_degrees.y, 360.0)


static func _adiff(a: float, b: float) -> float:
	return wrapf(a - b, -180.0, 180.0)


## A centrifuge ride in F2 (per-tick steps): `start` = [x, z, heading] just inside zone `zone` at its edge (the
## player's zone test fires the enter on the next tick); `ramps` the CLIPONT
## objects whose hits end the ride; `spin` degrees per tick; `release` 1 = +90 relative (rotate_rel), 2 = absolute 90.
func _centrifuge(level: String, obj: int, zone: int, start: Array, ramps: Array, spin: float, release: int) -> void:
	var m := await _build(level)
	var rt := _rt(m)
	await _wait(func() -> bool: return not rt.frozen and not m.scripts.drives_player(), 30.0)
	for n in rt.npcs:
		n["hp"] = 0
	m.set_classic_look(true)
	var me := m.player_obj()
	var c: WorldObj = m.loader.objects[obj]
	await _place(m, start[0], start[1], start[2])
	var rode := await _drive("move_forward", func() -> bool: return rt.riding)
	# a few ticks in: the spin has started (the obj#1 set_pos / ride events settle)
	for i in 3:
		await _tick(rt)
	var steps := []
	var follow := true
	for i in 8:
		var h0 := AgeMainScripts.heading_deg(me.m)
		await _tick(rt)
		steps.append(snappedf(_adiff(AgeMainScripts.heading_deg(me.m), h0), 0.1))
		follow = follow and absf(_adiff(_hd(m), AgeMainScripts.heading_deg(me.m))) < 0.01
	var spin_ok := rode and rt.riding
	for d in steps:
		spin_ok = spin_ok and absf(absf(float(d)) - spin) < 0.05
	var o := _orig(m)
	_check("%s centrifuge obj#%d (zone %d): driven in, riding at (%.0f, %.0f) (centre %.0f, %.0f); the rider's heading turns with the drum per tick %s (want %.0f), the player's view follows it (%s)" % [level, obj, zone, o.x, o.z, c.pos.x, c.pos.z, steps, spin, follow],
		spin_ok and follow and absf(o.x - c.pos.x) < 2.0 and absf(o.z - c.pos.z) < 2.0)
	# the player's own turn while carried is kept (folded into the object at the next tick)
	var hb := AgeMainScripts.heading_deg(me.m)
	m.player.rotation_degrees.y -= 20.0
	await _tick(rt)
	var turned := _adiff(AgeMainScripts.heading_deg(me.m), hb)
	_check("%s centrifuge: turning 20 degrees while carried adds to the drum's turn (%.1f = 20 + %.0f)" % [level, turned, spin],
		absf(absf(turned - 20.0) - spin) < 0.1 and rt.riding)
	# the ramps hit (as by the player's shots): the ride ends with the new heading; the actor runs one instruction
	# per tick (rotate, event 5, clear the carry: 2ED1:0D54 clears the continue flag [bp-0x4D] and nothing sets it),
	# and its motion runs AFTER the instruction in the same tick, turning the carried object only while +0x5E is set
	# (2ED1:1E81, not gated by the ride byte [0x1B1]): tick 1 rotate + spin, tick 2 event 5 (ride off) + spin,
	# tick 3 clear +0x5E (no carried spin), tick 4 stop. Exactly +90 + 2 x spin (M1_00) / 90 + 2 x spin (M2_00).
	var sgn := signf(float(steps[0]))
	var last := AgeMainScripts.heading_deg(me.m)
	var t0 := rt.ticks
	for r in ramps:
		await rt.hit(-int(r), 0)
	var same_tick := rt.ticks == t0
	var off := await _wait(func() -> bool: return not rt.riding, 4.0)
	await _tick(rt)
	await _tick(rt)
	var hr := AgeMainScripts.heading_deg(me.m)
	var hp := _hd(m)
	var want := (last + 90.0 if release == 1 else 90.0) + 2.0 * spin * sgn
	var rel_ok := same_tick and absf(_adiff(hr, want)) < 0.1
	await _tick(rt)
	await _tick(rt)
	var kept := absf(_adiff(_hd(m), hp)) < 0.01 and absf(_adiff(AgeMainScripts.heading_deg(me.m), hr)) < 0.01
	_check("%s centrifuge: the four ramps hit end the ride (%s), heading %.1f -> %.1f (%s + 2 ticks of spin = %.1f exactly), the player keeps it (%.1f) with no more spin (%s); controls on (%s)" % [level, off, last, hr, "+90" if release == 1 else "absolute 90", wrapf(want, -180.0, 180.0), hp, kept, m.player.controls_enabled],
		off and rel_ok and absf(_adiff(hp, hr)) < 0.01 and kept and m.player.controls_enabled and not m.scripts.drives_player())
	await _free(m)
