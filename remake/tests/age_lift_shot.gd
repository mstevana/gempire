extends Node
## Tool (not a test suite): the PONT01 bridge lifts in M1_00 / M2_00 / M4_00 (art/README.md "PONT01").
## Run (windowed, from remake/):
##   ./godot_bg.sh --path . --resolution 1600x900 --quit-after 90000 res://tests/age_lift_shot.tscn -- --game=age
##     --sandbox [--prefix=age_lift_platform_after] [--out=dir] [--info] [--views=a,b]
## Views: user_<city>_<clock> = the player's start in M1_00 turned to heading 093 (the user's report 2026-10-11),
## remake look with the cockpit, city on / off, day 90 / dusk 185, plus classic (F2); near_* = 14 m in front of the
## first lift on that road; side / raised = a lift from the side at rest and raised 35 units; m2 / m4 = M2_00 / M4_00.
## --info prints the start, the PONT01 placements and the ground height around the first lift.

const MainScene := preload("res://games/age/scenes/age_main.tscn")

var out := "res://art/screenshots/"
var prefix := "age_lift_platform_after"
var only: PackedStringArray = []
var probes: Array = []   # --probe=x,z;x,z: extra heading-093 cockpit views (original units), city on, day
var user_at := Vector2(-2400, 3206)   # --at=x,z original units: the user view's position (heading 093)
var host: AgeMain
var cam: Camera3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--prefix="):
			prefix = a.substr(9)
		elif a.begins_with("--at="):
			var xz := a.substr(5).split(",")
			user_at = Vector2(float(xz[0]), float(xz[1]))
		elif a.begins_with("--probe="):
			for q in a.substr(8).split(";"):
				var xz := q.split(",")
				probes.append(Vector2(float(xz[0]), float(xz[1])))
		elif a.begins_with("--views="):
			only = a.substr(8).split(",")
	Display.fixed = true
	(Game.state() as AgeState).new_game()
	cam = Camera3D.new()
	cam.far = 4000.0
	cam.fov = 70.0
	add_child(cam)
	await _level("M1_00", 90)
	if "--info" in args:
		_info()
	await _m1()
	for lv in ["M2_00", "M4_00"]:
		if only.is_empty() or (lv.to_lower().substr(0, 2) in only):
			await _level(lv, 90)
			await _other(lv.to_lower().substr(0, 2))
	get_tree().quit()


func _level(level: String, clock: int) -> void:
	if host:
		host.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	(Game.state() as AgeState).set_clock(clock)
	host = MainScene.instantiate()
	host.manual = true
	host.scripts_on = "--scripts" in OS.get_cmdline_user_args()
	add_child(host)
	host.build(level)
	host.set_classic_look(false)
	for i in 40:
		await get_tree().process_frame


func _lifts() -> Array:
	var r := []
	for wo in host.loader.objects:
		if wo and wo.model_name.begins_with("PONT01") and wo.root:
			r.append(wo)
	return r


func _info() -> void:
	var p := host.player
	print("INFO start ", p.global_position, " heading ", -p.rotation_degrees.y)
	for wo in _lifts():
		var art: Node = null
		for ch in wo.root.get_children():
			if ch.has_method("lift_rise"):
				art = ch
		print("INFO PONT01 ", wo.root.global_position, " basis z ", wo.root.global_transform.basis.z, " pos.y ", wo.pos.y, " art rise ", art.lift_rise() if art else -1.0, " root ", wo.root.has_method("lift_rise"))
	for i in host.loader.objects.size():
		var o: WorldObj = host.loader.objects[i]
		if o and o.root and absf(o.root.global_position.z + 200.0) < 25.0 and o.root.global_position.x > -160.0 and o.root.global_position.x < 120.0:
			print("INFO near-road #%d %s id %d at %s" % [i, o.model_name, o.id, o.root.global_position])
	var gd = host.env_art.get("ground_detail")
	for wo in _lifts():
		var row := ""
		for dx in [-3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0]:
			var q: Vector3 = wo.root.global_transform * Vector3(dx, 0, 0)
			var sm: Vector3 = gd.sample(Vector2(q.x, q.z)) if gd else Vector3(-1, -1, -1)
			row += " (%.1f %.2f %.1f)" % [sm.x, sm.y, sm.z]
		print("INFO gd ", wo.root.global_position, row)
	var first: WorldObj = _nearest_lift()
	var c := first.root.global_position
	var space := get_viewport().world_3d.direct_space_state
	for dz in range(-6, 7, 2):
		var row := ""
		for dx in range(-8, 9, 2):
			var q := PhysicsRayQueryParameters3D.create(c + Vector3(dx, 20, dz), c + Vector3(dx, -20, dz))
			var h := space.intersect_ray(q)
			row += " %6.2f" % (h.position.y if h else -99.0)
		print("INFO ray ", dz, row)


func _nearest_lift() -> WorldObj:
	var p := host.player.global_position
	var best: WorldObj = null
	for wo in _lifts():
		if best == null or wo.root.global_position.distance_to(p) < best.root.global_position.distance_to(p):
			best = wo
	return best


func _want(name: String) -> bool:
	if only.is_empty():
		return true
	for o in only:
		if name.begins_with(o):
			return true
	return false


func _snap(name: String) -> void:
	for i in 12:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var p := ProjectSettings.globalize_path(out.path_join("%s_%s.png" % [prefix, name]))
	img.save_png(p)
	print("SHOT ", p)


func _set_raise(units: float) -> void:
	for wo in _lifts():
		wo.pos = wo.init_pos - Vector3(0, units, 0)
		wo.sync()


func _m1() -> void:
	var st := Game.state() as AgeState
	var p := host.player
	var start := p.global_transform
	for k in probes.size():
		Display.set_rust_glow_city("--probe-nocity" not in OS.get_cmdline_user_args())
		var g := WorldLoader.to_godot([probes[k].x, 0, probes[k].y])
		p.global_position = Vector3(g.x, start.origin.y, g.z)
		p.rotation_degrees.y = -93.0
		p.camera.current = true
		await _snap("probe%d_%d_%d" % [k, int(probes[k].x), int(probes[k].y)])
	start.origin = WorldLoader.to_godot([user_at.x, 0, user_at.y]) + Vector3(0, 0, 0)
	for clk in [90, 185]:
		var ctag: String = {90: "day", 185: "dusk"}[clk]
		st.set_clock(clk)
		host.env_art.update()
		for on in [true, false]:
			var name := "user_%s_%s" % ["city" if on else "nocity", ctag]
			if not _want(name):
				continue
			Display.set_rust_glow_city(on)
			p.global_transform = start
			p.rotation_degrees.y = -93.0
			p.camera.current = true
			await _snap(name)
	Display.set_rust_glow_city(true)
	st.set_clock(90)
	host.env_art.update()
	await _viaduc()
	if _want("user_classic"):
		_look(true)
		p.global_transform = start
		p.rotation_degrees.y = -93.0
		p.camera.current = true
		await _snap("user_classic")
		_look(false)
	var lift := _nearest_lift()
	var c := lift.root.global_position
	var to_p := start.origin - c
	to_p.y = 0.0
	# along the road (x of the lift = across the road; the road runs along the lift's z)
	var along: Vector3 = lift.root.global_transform.basis.z.normalized()
	along.y = 0
	along = along.normalized()
	if along.dot(to_p) < 0:
		along = -along
	for clk in [90, 185]:
		var ctag: String = {90: "day", 185: "dusk"}[clk]
		st.set_clock(clk)
		host.env_art.update()
		var views := {
			"near_" + ctag: [c + along * 14.0 + Vector3(0, 0.94, 0), c + Vector3(0, 0.6, 0), 0.0],
			"low_" + ctag: [c + along * 7.0 + Vector3(0.6, 0.35, 0), c + Vector3(0, 0.1, 0), 0.0],
			"side_" + ctag: [c + along.cross(Vector3.UP) * 11.0 + along * 2.0 + Vector3(0, 2.2, 0), c + Vector3(0, 0.8, 0), 0.0],
			"raised_" + ctag: [c + along * 15.0 + along.cross(Vector3.UP) * 8.0 + Vector3(0, 3.5, 0), c + Vector3(0, 2.0, 0), 35.0],
			"top_" + ctag: [c + along * 6.0 + Vector3(0, 5.5, 0), c, 0.0],
		}
		for v in views:
			if not _want(v):
				continue
			var e: Array = views[v]
			_set_raise(e[2])
			cam.global_transform = Transform3D(Basis.looking_at(e[1] - e[0], Vector3.UP), e[0])
			cam.current = true
			await _snap(v)
			_set_raise(0.0)
	if _want("classic_near"):
		_look(true)
		cam.global_transform = Transform3D(Basis.looking_at(-along * 14.0 + Vector3(0, -0.34, 0), Vector3.UP), c + along * 14.0 + Vector3(0, 0.94, 0))
		cam.current = true
		await _snap("classic_near")
		_look(false)
	# app<i>_<d>: every M1_00 lift approached along its road from outside the bridge, cockpit eye, d m out
	var ls := _lifts()
	for i in ls.size():
		var wo: WorldObj = ls[i]
		var partner: WorldObj = ls[i ^ 1]
		var cc: Vector3 = wo.root.global_position
		var outv: Vector3 = cc - partner.root.global_position
		outv.y = 0.0
		outv = outv.normalized()
		for d in [8, 22, 45]:
			var name := "app%d_%d" % [i, d]
			if not _want(name):
				continue
			p.global_position = cc + outv * float(d)
			p.rotation_degrees.y = rad_to_deg(atan2(outv.x, outv.z))
			p.camera.current = true
			await _snap(name)
	# the other two M1_00 bridges' lifts
	var k := 0
	for wo in _lifts():
		if wo == lift or k >= 6:
			continue
		var name := "m1_lift%d" % k
		k += 1
		if not _want(name):
			continue
		var cc: Vector3 = wo.root.global_position
		var al: Vector3 = wo.root.global_transform.basis.z.normalized()
		var e: Vector3 = cc - al * 12.0 + al.cross(Vector3.UP) * 5.0 + Vector3(0, 2.0, 0)
		cam.global_transform = Transform3D(Basis.looking_at(cc + Vector3(0, 0.5, 0) - e, Vector3.UP), e)
		cam.current = true
		await _snap(name)


func _other(tag: String) -> void:
	var st := Game.state() as AgeState
	for clk in [90, 270]:
		var ctag: String = {90: "day", 270: "night"}[clk]
		st.set_clock(clk)
		host.env_art.update()
		var ls := _lifts()
		for i in mini(ls.size(), 2):
			var wo: WorldObj = ls[i]
			var cc: Vector3 = wo.root.global_position
			var al: Vector3 = wo.root.global_transform.basis.z.normalized()
			for r in [0.0, 35.0]:
				var name := "%s_lift%d_%s%s" % [tag, i, ctag, "_raised" if r > 0 else ""]
				_set_raise(r)
				var e: Vector3 = cc - al * 13.0 + al.cross(Vector3.UP) * 6.0 + Vector3(0, 2.5 + r / 16.0, 0)
				cam.global_transform = Transform3D(Basis.looking_at(cc + Vector3(0, 0.5 + r / 16.0, 0) - e, Vector3.UP), e)
				cam.current = true
				await _snap(name)
			_set_raise(0.0)


func _look(classic: bool) -> void:
	var sh = host.get("shell")
	if sh and sh.has_method("set_mode"):
		sh.set_mode("classic" if classic else "modern", false)
	else:
		host.set_classic_look(classic)


## The VIADUC pair near the M1_00 start (#100 / #101, the hump the user reported 2026-10-11 as a "mound"; GUIDE #139
## over it): via_<view>_<city>_<clock> with the cockpit camera, + F2.
func _viaduc() -> void:
	var objs: Array = host.loader.objects
	var a: WorldObj = objs[100]
	var b: WorldObj = objs[101]
	if not (a and b and a.model_name.begins_with("VIADUC") and b.model_name.begins_with("VIADUC")):
		return
	var c: Vector3 = (a.root.global_position + b.root.global_position) * 0.5
	var p := host.player
	var y0 := p.global_position.y
	var st := Game.state() as AgeState
	# side (from the start road, heading 093 like the user), side close, end-on along the hump, oblique
	var views := {
		"side": [Vector3(c.x - 22.0, 0, -200.4), 93.0],
		"sidenear": [Vector3(c.x - 9.0, 0, c.z - 1.0), 90.0],
		"end": [c + Vector3(0, 0, -14.0), 180.0],
		"oblique": [c + Vector3(-8.0, 0, 9.0), 40.0],
	}
	for clk in [90, 185]:
		var ctag: String = {90: "day", 185: "dusk"}[clk]
		st.set_clock(clk)
		host.env_art.update()
		for on in [true, false]:
			Display.set_rust_glow_city(on)
			for v in views:
				var name := "via_%s_%s_%s" % [v, "city" if on else "nocity", ctag]
				if not _want(name):
					continue
				var e: Array = views[v]
				p.global_position = Vector3(e[0].x, y0, e[0].z)
				p.rotation_degrees.y = -float(e[1])
				p.camera.current = true
				await _snap(name)
	st.set_clock(90)
	host.env_art.update()
	Display.set_rust_glow_city(true)
	for v in ["side", "sidenear", "end", "oblique"]:
		var name := "via_%s_classic" % v
		if not _want(name):
			continue
		_look(true)
		var e: Array = views[v]
		p.global_position = Vector3(e[0].x, y0, e[0].z)
		p.rotation_degrees.y = -float(e[1])
		p.camera.current = true
		await _snap(name)
		_look(false)
