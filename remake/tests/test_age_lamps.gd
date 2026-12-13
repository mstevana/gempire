extends Node
## AGE street lamps (age_street_lamps.gd, user request 2026-10-11; art/README.md "AGE street lamps"): M1_00's road
## trees (the GROPOTO segment repeaters) drawn as lamp posts while the rust-glow city is on, visuals only.
## Checks: one lamp per GROPOTO repeater (other repeaters untouched), arms over the road, a few dead / failing;
## the repeater nodes unchanged (count, positions, nothing that collides added); city on: lamps shown, the trees'
## art hidden; city off (live): the trees back, no lamp light, layers restored, and on again; F2: none of it, the
## original pool; light on at night (lens, halos, ground / city field, real lights), off by day; the field lit
## under the lamps and empty far from them; M2_00 (no city) keeps its seed pods; warm-up nodes.
## Run: godot --headless --path . res://tests/test_age_lamps.tscn -- --game=age

var failures := 0
var checks := 0
const MIN_CHECKS := 20


func _ready() -> void:
	await get_tree().process_frame
	_check("game picked: age (%s)" % Game.id, Game.id == "age")
	Display.fixed = true
	var keep := Display.rust_glow_city
	Display.rust_glow_city = true
	await _m1()
	await _m2()
	Display.rust_glow_city = keep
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


func _host(lv: String) -> AgeMain:
	var st := Game.state() as AgeState
	st.set_clock(90)
	var host := AgeMain.new()
	host.manual = true
	add_child(host)
	host.build(lv)
	host.set_classic_look(false)
	return host


static func _colliders(n: Node) -> int:
	var c := 0
	for ch in n.find_children("*", "CollisionObject3D", true, false):
		c += 1
	return c


func _m1() -> void:
	var host := _host("M1_00")
	await get_tree().process_frame
	var env: AgeEnvArt = host.env_art
	var lamps: Node3D = env.lamps if env else null
	_check("M1_00: street lamps attached (%s)" % (lamps.get("stats") if lamps else {}), lamps != null)
	if lamps == null:
		host.queue_free()
		return
	var ls: Array = lamps.get("lamps")
	var gro := 0
	var other := 0
	for n in host.repeaters.get_children():
		if String(n.get_meta("model", n.name)) == "GROPOTO":
			gro += 1
		else:
			other += 1
	var st: Dictionary = lamps.get("stats")
	_check("M1_00: one lamp per GROPOTO repeater (%d lamps, %d GROPOTO, %d other repeaters untouched; %d repeaters)" % [ls.size(), gro, other, host.repeater_count],
		ls.size() == gro and gro > 500 and host.repeater_count == gro + other and host.repeaters.get_child_count() == host.repeater_count)
	_check("M1_00: a few dead / failing lamps (%d / %d of %d)" % [int(st.dead), int(st.flicker), ls.size()],
		int(st.dead) > 0 and int(st.dead) < ls.size() * 0.08 and int(st.flicker) > 0 and int(st.flicker) < ls.size() * 0.1)
	_check("M1_00: the arms reach over the road (%d of %d heads over the drawn road)" % [int(st.heads_over_road), ls.size()],
		int(st.heads_over_road) > ls.size() * 0.85)
	var same := true
	for l in ls:
		var n: Node3D = l.node
		if not is_instance_valid(n) or n.get_parent() != host.repeaters or absf(n.position.x - l.pos.x) > 0.001 or absf(n.position.z - l.pos.z) > 0.001:
			same = false
	_check("M1_00: every lamp stands on its repeater; the repeater nodes kept", same)
	_check("M1_00: nothing collides (lamps %d, repeaters %d collision objects)" % [_colliders(lamps), _colliders(host.repeaters)],
		_colliders(lamps) == 0 and _colliders(host.repeaters) == 0)
	# city on, remake look: lamps shown, the trees' art hidden
	var trees_hidden := true
	for l in ls:
		var d := (l.node as Node).get_node_or_null("Detail") as Node3D
		if d == null or d.visible or not (l.node as Node).get_meta("art_suppressed", false):
			trees_hidden = false
	_check("M1_00, city on: lamps shown, the trees' remake art hidden", lamps.visible and bool(lamps.get("active")) and trees_hidden and host.repeaters.visible)
	# night / day
	var gs := Game.state() as AgeState
	gs.set_clock(270)
	env.update()
	var gm: ShaderMaterial = env.ground_material
	var lens: ShaderMaterial = lamps.get("lens_mat")
	var halo: ShaderMaterial = lamps.get("halo_mat")
	var cm: ShaderMaterial = env.city.material
	var lnight: Vector3 = gm.get_shader_parameter("lamp_light")
	_check("M1_00 night: lamps on (on %.2f; lens %.2f, halo %.2f, ground light %s, city light %s, field %s)" % [
		float(lamps.get("on_k")), float(lens.get_shader_parameter("lamp_on")), float(halo.get_shader_parameter("lamp_on")), lnight,
		cm.get_shader_parameter("lamp_light"), gm.get_shader_parameter("lamp_field")],
		float(lamps.get("on_k")) > 0.8 and float(lens.get_shader_parameter("lamp_on")) > 0.8 and lnight.x > 0.5
		and (cm.get_shader_parameter("lamp_light") as Vector3).x > 0.5 and gm.get_shader_parameter("lamp_field") != null
		and env.ground_detail.ground_patch.get_shader_parameter("lamp_light") == lnight)
	var lights: Array = lamps.get("lights")
	lamps.call("_process", 0.016)
	var lit := 0
	for o in lights:
		lit += 1 if (o as OmniLight3D).visible else 0
	var gl := int(lamps.get("GROUND_LAYER"))
	_check("M1_00 night: real lights near the camera, not on the ground / city (%d of %d shown; patch layers %d)" % [lit, lights.size(), env.ground_detail.patch.layers],
		lights.size() == 4 and ((lights[0] as OmniLight3D).light_cull_mask & gl) == 0 and env.ground_detail.patch.layers == gl)
	# the field: lit under a lamp's head, empty far away
	var head := Vector3.ZERO
	for l in ls:
		if float(l.k) > 0.0 and not l.flicker:
			head = l.pos + (l.dir as Vector3) * float(lamps.get("ARM"))
			break
	var far := Vector3(env.center.x + env.radius * 3.0, 0, env.center.z)
	_check("M1_00: the light field is lit under a lamp (%.2f) and empty far away (%.2f)" % [lamps.call("field_at", head), lamps.call("field_at", far)],
		float(lamps.call("field_at", head)) > 0.3 and float(lamps.call("field_at", far)) == 0.0)
	gs.set_clock(90)
	env.update()
	_check("M1_00 day: lamps off (on %.2f; ground light %s; real lights hidden)" % [float(lamps.get("on_k")), gm.get_shader_parameter("lamp_light")],
		float(lamps.get("on_k")) < 0.05 and (gm.get_shader_parameter("lamp_light") as Vector3).x < 0.05
		and not (lights[0] as OmniLight3D).visible)
	gs.set_clock(270)
	env.update()
	# city off (live): the trees back, no lamp light, layers restored; on again
	Display.set_rust_glow_city(false)
	var trees_back := true
	for l in ls:
		var d := (l.node as Node).get_node_or_null("Detail") as Node3D
		if d == null or not d.visible or (l.node as Node).get_meta("art_suppressed", false):
			trees_back = false
	_check("M1_00, city off (live): lamps hidden, the remade trees back, no lamp light, ground layer restored",
		not lamps.visible and trees_back and (gm.get_shader_parameter("lamp_light") as Vector3).x == 0.0
		and env.ground_detail.patch.layers != gl and not (lights[0] as OmniLight3D).visible)
	Display.set_rust_glow_city(true)
	var again := true
	for l in ls:
		var d := (l.node as Node).get_node_or_null("Detail") as Node3D
		if d == null or d.visible:
			again = false
	_check("M1_00, city on again (live): lamps and their light back, trees hidden",
		lamps.visible and again and (gm.get_shader_parameter("lamp_light") as Vector3).x > 0.5 and env.ground_detail.patch.layers == gl)
	# F3 key swaps too
	var ev := InputEventKey.new()
	ev.keycode = AgeCityArt.TOGGLE_KEY
	ev.pressed = true
	env.city._unhandled_input(ev)
	_check("M1_00: F3 off swaps the lamps for the trees", not lamps.visible and not Display.rust_glow_city)
	env.city._unhandled_input(ev)
	_check("M1_00: F3 on swaps back", lamps.visible and Display.rust_glow_city)
	# F2: the original (the pool of sprites), none of the lamps
	host.set_classic_look(true)
	_check("M1_00, F2: no lamps, no lamp light; the original repeater pool shown, the remake copies hidden",
		not lamps.visible and (gm.get_shader_parameter("lamp_light") as Vector3).x == 0.0
		and host.repeater_pool.visible and not host.repeaters.visible and env.ground_detail.patch.layers != gl)
	host.set_classic_look(false)
	_check("M1_00, back to the remake look: lamps again", lamps.visible and bool(lamps.get("active")))
	var wn: Array = lamps.call("warmup_nodes")
	_check("M1_00: warm-up nodes (full lamp, far lamp, halo)", wn.size() == 3)
	for n in wn:
		(n as Node).free()
	host.queue_free()
	await get_tree().process_frame


func _m2() -> void:
	var host := _host("M2_00")
	await get_tree().process_frame
	var env: AgeEnvArt = host.env_art
	var pods := 0
	for n in host.repeaters.get_children() if host.repeaters else []:
		var d := (n as Node).get_node_or_null("Detail") as Node3D
		if d and d.visible and not n.get_meta("art_suppressed", false):
			pods += 1
	_check("M2_00 (no city): no lamps; its seed pods drawn (%d)" % pods, env != null and env.lamps == null and pods > 100)
	host.queue_free()
	await get_tree().process_frame
