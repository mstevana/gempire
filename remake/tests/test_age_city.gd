extends Node
## The rust-glow city (AgeCityArt, user request 2026-10-08; art/README.md "AGE rust-glow city"): scenery only.
## Checks: M1_00 gets the city (near blocks, far layers), M3_00 is "far" only, other levels none; nothing in it
## collides; no vertex stands on a drivable cell of the original road grid below the clearance height, nor inside
## any object's footprint below its top; the Display toggle hides / shows it live and re-grades (colour
## correction, the ground's wet film), the setting persists, F3 toggles it; F2 (classic look) never shows it;
## warm-up pieces exist and the build happens at load. Close-up kits (MultiMesh instances, checked by their kit's
## bounds) follow the same placement rules; the distant craft stay high (>= 140 m, >= 160 m over the map); the
## city cache: a miss builds and saves, the next load of the same level is a hit with the same city.
## Run: godot --headless --path . res://tests/test_age_city.tscn -- --game=age

var failures := 0
var checks := 0
const MIN_CHECKS := 28


func _ready() -> void:
	await get_tree().process_frame
	_check("game picked: age (%s)" % Game.id, Game.id == "age")
	_persist()
	Display.fixed = true
	var keep := Display.rust_glow_city
	Display.rust_glow_city = true
	_check("AgeCityArt wants M1_00 (full) and M3_00 (far) only",
		AgeCityArt.wants("M1_00") and AgeCityArt.wants("M3_00") and not AgeCityArt.wants("M2_00")
		and AgeCityArt.LEVELS.M1_00 == "full" and AgeCityArt.LEVELS.M3_00 == "far")
	await _m1()
	await _m1_cached()
	await _other("M2_00")
	await _m3()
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


var _m1_stats := {}
var _m1_verts := 0


func _m1() -> void:
	AgeCityArt.clear_cache("M1_00")
	var host := _host("M1_00")
	await get_tree().process_frame
	var env: AgeEnvArt = host.env_art
	var city: AgeCityArt = env.city if env else null
	if city:
		_check("M1_00: cache miss after clearing it: built and saved (%.0f ms build, %.0f ms save)" % [city.build_ms, city.cache_ms],
			not city.cache_hit and city.cache_file != "" and FileAccess.file_exists(city.cache_file)
			and AgeCityArt.cache_files("M1_00").size() == 1)
		_check("M1_00: close-up kits and distant craft (%s)" % city.stats,
			int(city.stats.get("kits", 0)) > 2000 and int(city.stats.get("craft", 0)) > 100)
		_m1_stats = city.stats.duplicate()
		_m1_verts = _vertex_total(city)
	_check("M1_00: city attached (build %.0f ms, %s)" % [city.build_ms if city else -1.0, city.stats if city else {}],
		city != null and city.mode == "full" and int(city.stats.get("buildings", 0)) > 150 and int(city.stats.get("far", 0)) > 30)
	if city == null:
		host.queue_free()
		return
	_check("M1_00: built at load within 4 s (%.0f ms)" % city.build_ms, city.build_ms < 4000.0)
	# no collision anywhere in the city
	var bodies := city.find_children("*", "CollisionObject3D", true, false).size() \
		+ city.find_children("*", "CollisionShape3D", true, false).size()
	_check("M1_00: no collision in the city (%d bodies / shapes)" % bodies, bodies == 0)
	_check("M1_00: the city is drawn with one material (+ steam)", _materials_ok(city))
	_check("M1_00: sky-bridges, overhead cables / pipes, rail pylons, steam (%s)" % city.stats,
		int(city.stats.get("sky_bridges", 0)) > 3 and int(city.stats.get("overhead", 0)) > 40
		and int(city.stats.get("rail_pylons", 0)) > 4 and int(city.stats.get("steam", 0)) > 10)
	_geometry(host, city)
	# toggle: live off / on, with the grade following
	var e: Environment = env.environment
	var gm: ShaderMaterial = env.ground_material
	_check("M1_00: on: visible, warm colour correction, wet streets",
		city.visible and city.active and e.adjustment_color_correction != null and float(gm.get_shader_parameter("city_wet")) > 0.0)
	Display.set_rust_glow_city(false)
	_check("M1_00: toggle off: hidden, no colour correction, no wet film (today's remake look)",
		not city.visible and e.adjustment_color_correction == null and float(gm.get_shader_parameter("city_wet")) == 0.0
		and float(env.ground_detail.ground_patch.get_shader_parameter("city_wet")) == 0.0)
	Display.set_rust_glow_city(true)
	_check("M1_00: toggle on again: visible and graded", city.visible and e.adjustment_color_correction != null)
	# F3
	var ev := InputEventKey.new()
	ev.keycode = AgeCityArt.TOGGLE_KEY
	ev.pressed = true
	city._unhandled_input(ev)
	_check("M1_00: F3 toggles the setting off (%s)" % Display.rust_glow_city, not Display.rust_glow_city and not city.visible)
	city._unhandled_input(ev)
	_check("M1_00: F3 toggles it back on", Display.rust_glow_city and city.visible)
	# F2: never, whatever the setting
	host.set_classic_look(true)
	_check("M1_00: F2: city hidden, no grade, classic environment",
		not city.visible and e.adjustment_color_correction == null and host.get("_world_env").environment == host.get("environment"))
	Display.set_rust_glow_city(true)
	_check("M1_00: F2 + setting on: still hidden", not city.visible)
	host.set_classic_look(false)
	_check("M1_00: back to the remake look: visible", city.visible)
	# day / dusk / night grade follows the clock
	var st := Game.state() as AgeState
	var lit := []
	for clk in [90, 185, 270]:
		st.set_clock(clk)
		env.update()
		lit.append(float(city.material.get_shader_parameter("window_lit")))
	_check("M1_00: more lit windows at dusk / night than by day (%s)" % [lit], lit[2] > lit[0] and lit[1] >= lit[0])
	st.set_clock(90)
	# warm-up
	var wn := city.warmup_nodes()
	_check("M1_00: warm-up pieces carry the city and steam materials",
		wn.size() == 2 and (wn[0] as MeshInstance3D).material_override == city.material
		and (wn[1] as MeshInstance3D).material_override == city.steam_material)
	for n in wn:
		n.free()
	host.queue_free()
	await get_tree().process_frame


## The second load of M1_00 reads the cache: the same city (stats, vertices, kit instances), much faster.
func _m1_cached() -> void:
	var host := _host("M1_00")
	await get_tree().process_frame
	var city: AgeCityArt = host.env_art.city if host.env_art else null
	if city == null:
		_check("M1_00 (cached): city attached", false)
		host.queue_free()
		return
	_check("M1_00 (cached): cache hit, %.0f ms (load %.0f ms)" % [city.build_ms, city.cache_ms], city.cache_hit and city.build_ms < 1000.0)
	var same := true
	for k in _m1_stats:
		if str(_m1_stats[k]) != str(city.stats.get(k)):
			same = false
	_check("M1_00 (cached): the same city (%d vertices vs %d; %s)" % [_vertex_total(city), _m1_verts, city.stats],
		same and _vertex_total(city) == _m1_verts and _materials_ok(city))
	var steam := city.get_node_or_null("Steam") as MultiMeshInstance3D
	var buf: PackedFloat32Array = steam.get_meta("buf", PackedFloat32Array()) if steam else PackedFloat32Array()
	_check("M1_00 (cached): steam / kit instances restored (%d steam floats)" % buf.size(),
		steam != null and buf.size() == steam.multimesh.instance_count * 12 and buf.size() > 0 and absf(buf[3]) + absf(buf[11]) > 0.0)
	_check("M1_00 (cached): the train runs on the cached rail loop", city._train.size() == 5 and city._rail.size() > 10)
	host.queue_free()
	await get_tree().process_frame


func _vertex_total(city: AgeCityArt) -> int:
	var n := 0
	for mi in city.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m and m.get_surface_count() > 0 and not String(mi.name).begins_with("TrainCar"):
			n += m.surface_get_array_len(0)
	return n


func _materials_ok(city: AgeCityArt) -> bool:
	for mi in city.find_children("*", "GeometryInstance3D", true, false):
		var m: Material = (mi as GeometryInstance3D).material_override
		if m != city.material and m != city.steam_material:
			return false
	return true


## Every vertex: not on a drivable cell below CLEARANCE; not inside an object's footprint below its top + 1 m.
func _geometry(host: AgeMain, city: AgeCityArt) -> void:
	var col: AgeCollision = host.collision
	# the road grid (AgeCollision's own rule) as a cell bitmap
	var c0 := Vector2i(1 << 20, 1 << 20)
	var c1 := -c0
	for r in col.cells:
		c0 = Vector2i(mini(c0.x, r.position.x), mini(c0.y, r.position.y))
		c1 = Vector2i(maxi(c1.x, r.end.x), maxi(c1.y, r.end.y))
	var gw := c1.x - c0.x + 1
	var gh := c1.y - c0.y + 1
	var grid := PackedByteArray()
	grid.resize(gw * gh)
	grid.fill(0)
	for r in col.cells:
		for z in range(r.position.y, r.end.y + 1):
			for x in range(r.position.x, r.end.x + 1):
				grid[(z - c0.y) * gw + x - c0.x] = 1
	# object footprints (their drawn parts) with their tops, on a 0.5 m grid
	var loader: WorldLoader = host.loader
	var feet: Array = []
	for wo in loader.objects:
		if wo == null or wo.in_store or wo.root == null:
			continue
		var p := wo.root.global_position
		var bb := AABB(p, Vector3.ZERO)
		for vi in wo.root.find_children("*", "VisualInstance3D", true, false):
			bb = bb.merge((vi as VisualInstance3D).global_transform * (vi as VisualInstance3D).get_aabb())
		if bb.size.x < 250.0 and bb.size.z < 250.0:
			feet.append([Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z).grow(1.0), bb.end.y + 1.0])
	var on_road := 0
	var in_foot := 0
	var total := 0
	var s := 1.0 / Model3D.unit_scale
	for mi in city.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or m.mesh.get_surface_count() == 0:
			continue
		if m.name.begins_with("TrainCar"):
			continue   # rides the rail loop (checked through the loop's own vertices)
		var xf := m.global_transform
		var verts: PackedVector3Array = m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		total += verts.size()
		for v0 in verts:
			var v := xf * v0
			if v.y < AgeCityArt.CLEARANCE:
				var cx := AgeCollision.cell(v.x * s) - c0.x
				var cz := AgeCollision.cell(-v.z * s) - c0.y
				if cx >= 0 and cz >= 0 and cx < gw and cz < gh and grid[cz * gw + cx] == 1:
					on_road += 1
			for f in feet:
				if v.y < float(f[1]) and (f[0] as Rect2).has_point(Vector2(v.x, v.z)):
					in_foot += 1
					break
	_check("M1_00: no vertex on a drivable cell below %.0f m (%d of %d vertices)" % [AgeCityArt.CLEARANCE, on_road, total],
		total > 10000 and on_road == 0)
	_check("M1_00: no vertex inside an object's footprint below its top (%d, %d footprints)" % [in_foot, feet.size()],
		in_foot == 0 and feet.size() > 50)
	# close-up kits (MultiMesh instances): every corner of each instance's kit bounds, by the same rules
	var k_road := 0
	var k_foot := 0
	var k_total := 0
	for n in city.get_children():
		if not (n is MultiMeshInstance3D) or not String(n.name).begins_with("Close_"):
			continue
		var mm := (n as MultiMeshInstance3D).multimesh
		var bb := mm.mesh.get_aabb()
		var buf: PackedFloat32Array = n.get_meta("buf")
		for i in mm.instance_count:
			var o := i * 16
			var xf := Transform3D(Vector3(buf[o], buf[o + 4], buf[o + 8]), Vector3(buf[o + 1], buf[o + 5], buf[o + 9]),
				Vector3(buf[o + 2], buf[o + 6], buf[o + 10]), Vector3(buf[o + 3], buf[o + 7], buf[o + 11]))
			k_total += 1
			for cidx in 8:
				var v := xf * bb.get_endpoint(cidx)
				if v.y < AgeCityArt.CLEARANCE:
					var cx := AgeCollision.cell(v.x * s) - c0.x
					var cz := AgeCollision.cell(-v.z * s) - c0.y
					if cx >= 0 and cz >= 0 and cx < gw and cz < gh and grid[cz * gw + cx] == 1:
						k_road += 1
				for f in feet:
					if v.y < float(f[1]) and (f[0] as Rect2).has_point(Vector2(v.x, v.z)):
						k_foot += 1
						break
	_check("M1_00: close-up kits clear of drivable cells below %.0f m and of footprints (%d / %d of %d instances' corners)" % [
		AgeCityArt.CLEARANCE, k_road, k_foot, k_total], k_total > 2000 and k_road == 0 and k_foot == 0)
	# distant craft: high everywhere, higher over the map
	var low := 0
	var n_craft := 0
	var c3: Vector3 = host.env_art.center
	var rad: float = host.env_art.radius
	for n in city.get_children():
		if not (n is MultiMeshInstance3D) or not String(n.name).begins_with("Craft_"):
			continue
		var mm := (n as MultiMeshInstance3D).multimesh
		var xfs: Array = n.get_meta("xfs")
		var cds: Array = n.get_meta("custom")
		for i in xfs.size():
			n_craft += 1
			var xf: Transform3D = xfs[i]
			var cd: Color = cds[i]
			var bottom := xf.origin.y + mm.mesh.get_aabb().position.y * xf.basis.x.length() - cd.a * 0.12
			# the path's closest approach to the centre (the line through the origin along the craft's +z)
			var dz := xf.basis.z.normalized()
			var off := Vector3(xf.origin.x - c3.x, 0.0, xf.origin.z - c3.z)
			var b := (off - dz * off.dot(dz)).length() - absf(cd.a)
			if bottom < 140.0 or (b < rad * 1.2 and bottom < 155.0):
				low += 1
	_check("M1_00: distant craft stay high (%d of %d low)" % [low, n_craft], low == 0 and n_craft > 100)


func _other(lv: String) -> void:
	var host := _host(lv)
	await get_tree().process_frame
	_check("%s: no city" % lv, host.env_art != null and host.env_art.city == null
		and host.env_art.environment.adjustment_color_correction == null)
	host.queue_free()
	await get_tree().process_frame


## M3_00 (the arrival flight over Shade, M1_00's look): far layers and the grade only, no near blocks.
func _m3() -> void:
	var host := _host("M3_00")
	await get_tree().process_frame
	var city: AgeCityArt = host.env_art.city if host.env_art else null
	_check("M3_00: far-only city (%s)" % (city.stats if city else {}), city != null and city.mode == "far"
		and int(city.stats.get("far", 0)) > 30 and not city.stats.has("buildings") and city.visible)
	if city:
		var bodies := city.find_children("*", "CollisionObject3D", true, false).size()
		_check("M3_00: no collision (%d)" % bodies, bodies == 0)
	host.queue_free()
	await get_tree().process_frame


## The setting is saved in [display] rust_glow_city and read back (the user's value restored afterwards).
func _persist() -> void:
	var before := Display.rust_glow_city
	Display.fixed = false
	Display.set_rust_glow_city(false)
	var cfg := ConfigFile.new()
	cfg.load(Display.SETTINGS)
	var saved_off: bool = cfg.get_value("display", "rust_glow_city", true) == false
	Display.rust_glow_city = true
	Display.load_settings()
	var loaded_off := not Display.rust_glow_city
	Display.set_rust_glow_city(before)
	Display.fixed = true
	_check("setting persists: saved off and loaded back off (restored to %s)" % before, saved_off and loaded_off)
