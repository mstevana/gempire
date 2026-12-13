extends Node
## Tool (not a test suite): screenshots and frame cost of the AGE street lamps (AgeStreetLamps, the segment
## repeaters drawn as lamp posts in the remake look) in M1_00 (or --level=M2_00).
## Run (windowed, real renderer):
##   ./godot_bg.sh --path . --resolution 1600x900 --quit-after 90000 res://tests/age_lamps_shot.tscn -- --game=age
##     --sandbox [--level=M1_00] [--shots --tag=before|after] [--perf] [--probe] [--frames=200] [--views=a,b]
##     [--clocks=185,270] [--build]
## --build: first (re)writes the lamp meshes (games/age/art/meshes/street_lamp_*.res).
## --shots: art/screenshots/age_lamps_<level>_<view>_<clock>_<tag>.png (M1_00: no level part); views road1 / road2
##   (eye height along the two longest roads), start (the player's start view), lamp (a lamp from the road, 11 m),
##   aerial (60 m up over a lamp line); clocks dusk 185, night 270 (and day 90 with --clocks).
##   --tag=before with the lamps built: the lamps switched off (the trees), else whatever the build draws.
## --perf: uncapped, vsync off; render CPU (mean) + GPU (5th percentile), lamps on vs off (trees), best of --reps=3
##   alternations, night and day: start 4 yaws, road1, lamp, aerial.
## --probe: prints the repeaters (count, spacing, extents) and the lamps' road sides.

const MainScene := preload("res://games/age/scenes/age_main.tscn")

var out := "res://art/screenshots/"
var frames := 200
var reps := 3
var tag := "after"
var level := "M1_00"
var only: PackedStringArray = []
var clocks := [185, 270]
var host: AgeMain
var cam: Camera3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
		elif a.begins_with("--reps="):
			reps = int(a.substr(7))
		elif a.begins_with("--tag="):
			tag = a.substr(6)
		elif a.begins_with("--level="):
			level = a.substr(8)
		elif a.begins_with("--views="):
			only = a.substr(8).split(",")
		elif a.begins_with("--clocks="):
			clocks = Array(a.substr(9).split(",")).map(func(x: String) -> int: return int(x))
	if "--build" in args:
		load("res://games/age/scripts/art/age_street_lamps.gd").save_meshes()
		print("BUILD street lamp meshes saved")
	Display.fixed = true
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var st := Game.state() as AgeState
	st.set_clock(90)
	host = MainScene.instantiate()
	host.manual = true
	add_child(host)
	host.build(level)
	host.set_classic_look(false)
	cam = Camera3D.new()
	cam.far = 4000.0
	cam.fov = 70.0
	add_child(cam)
	for i in 60:
		await get_tree().process_frame
	if "--probe" in args:
		_probe()
	if "--perf" in args:
		await _perf()
	if "--shots" in args:
		await _shots()
	get_tree().quit()


func _lamps() -> Node:
	return host.env_art.get("lamps") if host.env_art else null


func _set_lamps(on: bool) -> void:
	var l := _lamps()
	if l:
		l.call("set_enabled", on)


func _probe() -> void:
	var r: Node3D = host.repeaters
	print("PROBE repeaters %d" % host.repeater_count)
	if r == null:
		return
	var box := AABB()
	var first := true
	for n in r.get_children():
		var p := (n as Node3D).position
		if first:
			box = AABB(p, Vector3.ZERO)
			first = false
		box = box.expand(p)
	print("PROBE extents ", box)
	var names := {}
	for n in r.get_children():
		var k := String(n.get_meta("model", n.name))
		if k.begins_with("@"):
			k = "%s/%s/%s" % [n.get_class(), n.get("model_name"), (n as Node3D).position]
		names[k] = int(names.get(k, 0)) + 1
	print("PROBE repeater models ", names)
	var l := _lamps()
	if l:
		print("PROBE lamps ", l.get("stats"))
		var pc: Vector3 = host.player.camera.global_position
		var ls: Array = l.get("lamps")
		ls = ls.duplicate()
		ls.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.pos as Vector3).distance_to(pc) < (b.pos as Vector3).distance_to(pc))
		for e in ls.slice(0, 6):
			var row := []
			for d in [-12, -9, -6, -3, 0, 3, 6, 9, 12]:
				row.append(snappedf(l.call("road_at", e.pos + (e.dir as Vector3) * d), 0.1))
			print("PROBE lamp ", e.pos, " dir ", e.dir, " road -12..12 along dir ", row)


## A camera at eye height in the road next to a lamp line, looking along it.
func _views() -> Dictionary:
	var v := {}
	var pc: Camera3D = host.player.camera
	v["start"] = pc.global_transform
	var city = host.env_art.city if host.env_art else null
	if city:
		var rects: Array = city.drive_rects.duplicate()
		rects.sort_custom(func(a: Rect2, b: Rect2) -> bool: return maxf(a.size.x, a.size.y) > maxf(b.size.x, b.size.y))
		for k in 2:
			var rr: Rect2 = rects[k]
			var along_x := rr.size.x >= rr.size.y
			var c := rr.get_center()
			var a := Vector3(rr.position.x + 4.0, 1.6, c.y) if along_x else Vector3(c.x, 1.6, rr.position.y + 4.0)
			var b := Vector3(rr.end.x, 2.5, c.y) if along_x else Vector3(c.x, 2.5, rr.end.y)
			v["road%d" % (k + 1)] = Transform3D(Basis.looking_at(b - a, Vector3.UP), a)
	# a lamp line: the repeater nearest the start and its neighbours' direction
	var reps: Array = host.repeaters.get_children() if host.repeaters else []
	if _lamps():
		reps = (_lamps().get("lamps") as Array).map(func(l: Dictionary) -> Node3D: return l.node)
	var best: Node3D = null
	var bd := INF
	for n in reps:
		var d := (n as Node3D).global_position.distance_to(pc.global_position)
		if d < bd and d > 15.0:
			bd = d
			best = n
	if best:
		var p := best.global_position
		var nb: Node3D = null
		var nd := INF
		for n in reps:
			var d := (n as Node3D).global_position.distance_to(p)
			if d > 1.0 and d < nd:
				nd = d
				nb = n
		var dir := (nb.global_position - p).normalized() if nb else Vector3.FORWARD
		var side := dir.cross(Vector3.UP).normalized()
		var lamps := _lamps()
		if lamps and lamps.has_method("road_side_at"):
			side = lamps.call("road_side_at", p)
		var cp := p + side * 9.0 - dir * 4.0 + Vector3(0, 1.6, 0)
		v["lamp"] = Transform3D(Basis.looking_at(p + Vector3(0, 4.5, 0) - cp, Vector3.UP), cp)
		if not v.has("road1"):
			var a := p + side * 5.0 - dir * 10.0 + Vector3(0, 1.6, 0)
			v["road1"] = Transform3D(Basis.looking_at(a + dir * 30.0 + Vector3(0, 0.6, 0) - a, Vector3.UP), a)
		# the lamp seen across its line: from the road, 14 m out, the arm reaching toward the camera
		var sp := p + side * 7.5 - dir * 6.0 + Vector3(0, 1.7, 0)
		v["side"] = Transform3D(Basis.looking_at(p + dir * 3.0 + Vector3(0, 4.5, 0) - sp, Vector3.UP), sp)
	if v.has("road1"):
		# aerial: 26 m over road1, looking down along it
		var r1: Transform3D = v["road1"]
		var f := -r1.basis.z
		f.y = 0.0
		f = f.normalized()
		var e := r1.origin + Vector3(0, 26.0, 0) + f * 10.0
		v["aerial"] = Transform3D(Basis.looking_at(e + f * 50.0 - Vector3(0, 26.0, 0) - e, Vector3.UP), e)
	return v


func _shots() -> void:
	var views := _views()
	var st := Game.state() as AgeState
	if tag == "before" and _lamps():
		_set_lamps(false)
	for clk in clocks:
		st.set_clock(clk)
		host.env_art.update()
		for name in views:
			if not only.is_empty() and not (name in only):
				continue
			cam.global_transform = views[name]
			cam.current = true
			for i in 16:
				await get_tree().process_frame
			var img := get_viewport().get_texture().get_image()
			var ctag: String = {90: "day", 185: "dusk", 270: "night"}.get(clk, str(clk))
			var lv := "" if level == "M1_00" else level.to_lower() + "_"
			var p := ProjectSettings.globalize_path(out.path_join("age_lamps_%s%s_%s_%s.png" % [lv, name, ctag, tag]))
			img.save_png(p)
			print("SHOT ", p)
	_set_lamps(true)


func _perf() -> void:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var views := _views()
	var st := Game.state() as AgeState
	for clk in [270, 90]:
		st.set_clock(clk)
		host.env_art.update()
		var tests := []
		for yaw in [0.0, 90.0, 180.0, 270.0]:
			var t: Transform3D = views["start"]
			t.basis = Basis(Vector3.UP, deg_to_rad(yaw)) * t.basis
			tests.append(["start yaw %d" % int(yaw), t])
		for k in ["road1", "lamp", "aerial"]:
			if views.has(k):
				tests.append([k, views[k]])
		for tt in tests:
			cam.global_transform = tt[1]
			cam.current = true
			var best := [INF, INF, INF, INF]
			for rep in reps:
				_set_lamps(true)
				for i in 20:
					await get_tree().process_frame
				var a := await _measure(frames)
				_set_lamps(false)
				for i in 20:
					await get_tree().process_frame
				var b := await _measure(frames)
				best = [minf(best[0], a[0]), minf(best[1], a[1]), minf(best[2], b[0]), minf(best[3], b[1])]
			print("PERF clock %d %-12s lamps cpu_ms=%.3f gpu_ms=%.3f | trees cpu_ms=%.3f gpu_ms=%.3f | cost cpu %+.3f gpu %+.3f" % [
				clk, tt[0], best[0], best[1], best[2], best[3], best[0] - best[2], best[1] - best[3]])
	_set_lamps(true)


## Mean render CPU and the 5th-percentile GPU time over n frames (the low quantile resists other GPU work on the
## machine: other agents' renders made the means jump by +-1 ms).
func _measure(n: int) -> Array:
	var vp := get_viewport().get_viewport_rid()
	var t := 0.0
	var gs: PackedFloat32Array = []
	for i in n:
		await get_tree().process_frame
		t += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		gs.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	gs.sort()
	return [t / n, gs[int(n * 0.05)]]
