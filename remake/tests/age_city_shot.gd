extends Node
## Tool (not a test suite): screenshots and frame cost of the rust-glow city (AgeCityArt) in M1_00.
## Run (windowed, real renderer):
##   ./godot_bg.sh --path . --resolution 1600x900 --quit-after 90000 res://tests/age_city_shot.tscn -- --game=age
##     --sandbox [--shots] [--perf] [--frames=200] [--out=dir]
## --shots: art/screenshots/age_city_<view>_<clock>_{before,after}.png (before = the toggle off, today's remake look)
##   views: start (the player's start view), road1 / road2 (along the two longest roads), bridge (near PONT00),
##   aerial (wide, tilted, over the centre); clocks: day 90, dusk 185, night 270.
## --prefix=age_city2 --tag=before|after: city-on shots only, <prefix>_<view>_<clock>_<tag>.png, with the extra views
##   close (pavement edge, looking up at the facades), sky, kit (in front of a fire escape), craft_<kind> (near a
##   distant craft: capsule, dart, carrier, galleon); --views=a,b and --clocks=90,270 narrow the set.
## Prints LOAD: the whole host.build("M1_00") and the city's share (cache hit or miss).
## --perf: uncapped, vsync off; the main viewport's render CPU (setup + viewport) and GPU time, city on vs off,
##   best of 3 alternations, at the start (4 yaws) and the aerial view.

const MainScene := preload("res://games/age/scenes/age_main.tscn")

var out := "res://art/screenshots/"
var frames := 200
## --prefix=age_city2 --tag=before: city-on shots only, named <prefix>_<view>_<clock>_<tag>.png (pass comparisons)
var prefix := ""
var tag := ""
var only: PackedStringArray = []   # --views=kit,close: these views only (and --clocks=90,270)
var clocks := [90, 185, 270]
var host: AgeMain
var cam: Camera3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
		elif a.begins_with("--prefix="):
			prefix = a.substr(9)
		elif a.begins_with("--tag="):
			tag = a.substr(6)
		elif a.begins_with("--views="):
			only = a.substr(8).split(",")
		elif a.begins_with("--clocks="):
			clocks = Array(a.substr(9).split(",")).map(func(x: String) -> int: return int(x))
	Display.fixed = true
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var st := Game.state() as AgeState
	st.set_clock(90)
	host = MainScene.instantiate()
	host.manual = true
	add_child(host)
	var t0 := Time.get_ticks_usec()
	host.build("M1_00")
	print("LOAD M1_00 build %.0f ms (city %.0f ms)" % [(Time.get_ticks_usec() - t0) / 1000.0, host.env_art.city.build_ms])
	host.set_classic_look(false)
	cam = Camera3D.new()
	cam.far = 4000.0
	cam.fov = 70.0
	add_child(cam)
	for i in 60:
		await get_tree().process_frame
	if "--perf" in args:
		await _perf()
	if "--shots" in args:
		await _shots()
	get_tree().quit()


func _views() -> Dictionary:
	var city: AgeCityArt = host.env_art.city
	var v := {}
	var pc: Camera3D = host.player.camera
	v["start"] = pc.global_transform
	# the two longest drivable rectangles: along their axis at eye height
	var rects := city.drive_rects.duplicate()
	rects.sort_custom(func(a: Rect2, b: Rect2) -> bool: return maxf(a.size.x, a.size.y) > maxf(b.size.x, b.size.y))
	for k in 2:
		var r: Rect2 = rects[k]
		var along_x := r.size.x >= r.size.y
		var c := r.get_center()
		var a := Vector3(r.position.x + 4.0, 1.0, c.y) if along_x else Vector3(c.x, 1.0, r.position.y + 4.0)
		var b := Vector3(r.end.x, 3.0, c.y) if along_x else Vector3(c.x, 3.0, r.end.y)
		v["road%d" % (k + 1)] = Transform3D(Basis.looking_at(b - a, Vector3.UP), a)
	for wo in host.loader.objects:
		if wo and wo.model_name.begins_with("PONT00") and wo.root:
			var p := wo.root.global_position
			# back off along the nearest road to 22 m
			var best := Vector3.ZERO
			for r in city.drive_rects:
				if r.grow(1.0).has_point(Vector2(p.x, p.z)):
					var along_x := r.size.x >= r.size.y
					best = p + (Vector3(22, 0, 0) if along_x else Vector3(0, 0, 22))
					break
			if best != Vector3.ZERO:
				best.y = 1.2
				v["bridge"] = Transform3D(Basis.looking_at(p + Vector3(0, 3, 0) - best, Vector3.UP), best)
				break
	# close: standing at the edge of road1, looking up at the roadside facades at a slant
	var r1: Transform3D = v["road1"]
	var fwd := -r1.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var rr: Rect2 = rects[0]
	var half := (rr.size.y if rr.size.x >= rr.size.y else rr.size.x) * 0.5
	var side := fwd.cross(Vector3.UP)
	var cp := r1.origin + fwd * 40.0 - side * (half - 1.5)
	cp.y = 1.7
	var look := cp + fwd * 9.0 - side * 9.0 + Vector3(0, 4.5, 0)
	v["close"] = Transform3D(Basis.looking_at(look - cp, Vector3.UP), cp)
	# kit: in front of a front-row facade near the start (its close-up kits), from the pavement's edge
	var best_d := INF
	for n in city.get_children():
		if n is MultiMeshInstance3D and String(n.name).begins_with("Close_") and String(n.name).ends_with("_escl"):
			var buf: PackedFloat32Array = n.get_meta("buf")
			for i in buf.size() / 16:
				var o := i * 16
				var xf := Transform3D(Vector3(buf[o], buf[o + 4], buf[o + 8]), Vector3(buf[o + 1], buf[o + 5], buf[o + 9]),
					Vector3(buf[o + 2], buf[o + 6], buf[o + 10]), Vector3(buf[o + 3], buf[o + 7], buf[o + 11]))
				var dd := xf.origin.distance_to(pc.global_position)
				if dd < best_d:
					best_d = dd
					var nz := xf.basis.z.normalized()
					var kp := Vector3(xf.origin.x, 1.7, xf.origin.z) + nz * 5.5 + xf.basis.x.normalized() * 3.0
					v["kit"] = Transform3D(Basis.looking_at(Vector3(xf.origin.x, 5.0, xf.origin.z) - kp, Vector3.UP), kp)
	# sky: from the start, looking up over the roofs (the distant craft)
	var sk: Transform3D = v["start"]
	sk.basis = sk.basis * Basis(Vector3.RIGHT, deg_to_rad(24.0))
	v["sky"] = sk
	for k in ["capsule", "dart", "carrier", "galleon"]:
		v["craft_" + k] = Transform3D()
	var c3: Vector3 = host.env_art.center
	var e := c3 + Vector3(-host.env_art.radius * 0.75, 140.0, host.env_art.radius * 0.7)
	v["aerial"] = Transform3D(Basis.looking_at(c3 + Vector3(60, 0, -60) - e, Vector3.UP), e)
	return v


func _shots() -> void:
	var views := _views()
	var st := Game.state() as AgeState
	for clk in clocks:
		st.set_clock(clk)
		host.env_art.update()
		for name in views:
			if clk != 90 and not (name in ["start", "aerial", "road1", "close", "sky", "kit"]):
				continue
			if prefix == "" and name in ["close", "sky", "kit"]:
				continue
			if not only.is_empty() and not (name in only):
				continue
			cam.global_transform = views[name]
			if String(name).begins_with("craft_"):
				cam.global_transform = _craft_view(String(name).substr(6))
			cam.current = true
			for on in ([true] if prefix != "" else [false, true]):
				Display.set_rust_glow_city(on)
				for i in 12:
					await get_tree().process_frame
				var img := get_viewport().get_texture().get_image()
				var ctag: String = {90: "day", 185: "dusk", 270: "night"}[clk]
				var p := ProjectSettings.globalize_path(out.path_join("age_city_%s_%s_%s.png" % [name, ctag, "after" if on else "before"]))
				if prefix != "":
					p = ProjectSettings.globalize_path(out.path_join("%s_%s_%s_%s.png" % [prefix, name, ctag, tag]))
				img.save_png(p)
				print("SHOT ", p)


## A camera near the first craft of `kind` where the vertex shader will draw it (TIME ~ ticks), below and behind.
func _craft_view(kind: String) -> Transform3D:
	var mmi := host.env_art.city.get_node_or_null("Craft_" + kind) as MultiMeshInstance3D
	if mmi == null:
		return cam.global_transform
	var mm := mmi.multimesh
	var xf := mm.get_instance_transform(0)
	var cd := mm.get_instance_custom_data(0)
	var t := Time.get_ticks_msec() / 1000.0 + 0.25
	var sv := fposmod(cd.r + t * cd.g, cd.b) - 0.5 * cd.b
	var dir := xf.basis.z.normalized()
	var p := xf.origin + dir * sv
	var dist: float = {"dart": 260.0, "capsule": 160.0, "carrier": 900.0, "galleon": 380.0}.get(kind, 200.0)
	var e := p - dir * dist * 0.6 + xf.basis.x.normalized() * dist * 0.7 - Vector3(0, dist * 0.35, 0)
	return Transform3D(Basis.looking_at(p - e, Vector3.UP), e)


func _perf() -> void:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var views := _views()
	var tests := []
	for yaw in [0.0, 90.0, 180.0, 270.0]:
		var t: Transform3D = views["start"]
		t.basis = Basis(Vector3.UP, deg_to_rad(yaw)) * t.basis
		tests.append(["start yaw %d" % int(yaw), t])
	tests.append(["road1", views["road1"]])
	tests.append(["close", views["close"]])
	tests.append(["aerial", views["aerial"]])
	for tt in tests:
		cam.global_transform = tt[1]
		cam.current = true
		var best := [INF, INF, INF, INF]
		for rep in 3:
			Display.set_rust_glow_city(true)
			for i in 20:
				await get_tree().process_frame
			var a := await _measure(frames)
			Display.set_rust_glow_city(false)
			for i in 20:
				await get_tree().process_frame
			var b := await _measure(frames)
			best = [minf(best[0], a[0]), minf(best[1], a[1]), minf(best[2], b[0]), minf(best[3], b[1])]
		print("PERF %-14s city cpu_ms=%.3f gpu_ms=%.3f | off cpu_ms=%.3f gpu_ms=%.3f | cost cpu %+.3f gpu %+.3f" % [
			tt[0], best[0], best[1], best[2], best[3], best[0] - best[2], best[1] - best[3]])
	Display.set_rust_glow_city(true)
	print("PERF build %.0f ms %s" % [host.env_art.city.build_ms, host.env_art.city.stats])


func _measure(n: int) -> Array:
	var vp := get_viewport().get_viewport_rid()
	var t := 0.0
	var g := 0.0
	for i in n:
		await get_tree().process_frame
		t += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		g += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	return [t / n, g / n]
