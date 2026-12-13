extends Node
## Tool (not a test suite): anti-aliasing modes (Display.aa_mode, README "Anti-aliasing") in M1_00 with the
## rust-glow city on: GPU cost per mode and screenshots of a jaggy edge.
## Run (windowed, real renderer):
##   ./godot_bg.sh --path . --resolution 1600x900 --quit-after 90000 res://tests/aa_shot.tscn -- --game=age
##     --sandbox [--perf] [--shots] [--frames=200] [--clock=90] [--view=road1|close|start|aerial]
##     [--crop=x,y,w,h] [--zoom=4] [--out=dir]
## --perf: uncapped, vsync off; the main viewport's GPU time per mode (mean of --frames frames, best of 3 round-robin
##   rounds) at the start (4 yaws) and the aerial view; also "moving" (the camera turning 0.4 deg a frame).
## --shots: art/screenshots/aa_<mode>.png = the crop scaled --zoom times with nearest filtering (the full frame
##   as aa_<mode>_full.png with --full), plus aa_classic.png (F2 look, always no AA) and aa_<mode>_moving.png for
##   msaa4 / taa / fsr2 (taken while turning: TAA ghosting).

const MainScene := preload("res://games/age/scenes/age_main.tscn")

var out := "res://art/screenshots/"
var frames := 200
var clock := 90
var view := "road1"
var crop := Rect2i(890, 95, 200, 120)          # road1 at noon: a lamp arm and its wires against the sky
const MOVING_CROP := Rect2i(1040, 60, 200, 120)  # the same lamp after the 12 deg turn
const CLASSIC_CROP := Rect2i(820, 455, 200, 120) # F2: the road's edge at the horizon
var zoom := 4
var full := false
var host: AgeMain
var cam: Camera3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
		elif a.begins_with("--clock="):
			clock = int(a.substr(8))
		elif a.begins_with("--view="):
			view = a.substr(7)
		elif a.begins_with("--zoom="):
			zoom = int(a.substr(7))
		elif a.begins_with("--crop="):
			var c := a.substr(7).split(",")
			crop = Rect2i(int(c[0]), int(c[1]), int(c[2]), int(c[3]))
	full = "--full" in args
	Display.fixed = true
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var st := Game.state() as AgeState
	st.set_clock(clock)
	host = MainScene.instantiate()
	host.manual = true
	add_child(host)
	host.build("M1_00")
	host.set_classic_look(false)
	Display.set_rust_glow_city(true)
	cam = Camera3D.new()
	cam.far = 4000.0
	cam.fov = 70.0
	add_child(cam)
	for i in 60:
		await get_tree().process_frame
	var shot := load("res://tests/age_city_shot.gd").new() as Node   # reuse its views
	shot.host = host
	shot.cam = cam
	var views: Dictionary = shot._views()
	shot.free()
	cam.global_transform = views.get(view, views["start"])
	cam.current = true
	if "--perf" in args:
		await _perf(views)
	if "--shots" in args:
		cam.global_transform = views.get(view, views["start"])   # (--perf moved it)
		await _shots()
	Display.set_aa_mode(Display.AA_DEFAULT)
	get_tree().quit()


func _shots() -> void:
	var base := cam.global_transform
	for m in Display.AA_KEYS.size():
		cam.global_transform = base
		Display.set_aa_mode(m)
		for i in 40:   # TAA / FSR 2 history settles
			await get_tree().process_frame
		_save("aa_" + Display.AA_KEYS[m])
		if Display.AA_KEYS[m] in ["msaa4", "taa", "fsr2"]:
			for i in 30:
				cam.rotate_y(deg_to_rad(0.4))
				await get_tree().process_frame
			_save("aa_%s_moving" % Display.AA_KEYS[m])
	cam.global_transform = base
	Display.set_aa_mode(Display.AA_MSAA8)
	host.set_classic_look(true)
	for i in 20:
		await get_tree().process_frame
	_save("aa_classic")   # F2: no AA whatever the setting (here MSAA 8x)
	host.set_classic_look(false)


func _save(name: String) -> void:
	var r := MOVING_CROP if name.ends_with("_moving") else (CLASSIC_CROP if name == "aa_classic" else crop)
	var img := get_viewport().get_texture().get_image()
	var p := ProjectSettings.globalize_path(out.path_join(name + ".png"))
	if full:
		img.save_png(p.replace(".png", "_full.png"))
	var c := img.get_region(r)
	c.resize(r.size.x * zoom, r.size.y * zoom, Image.INTERPOLATE_NEAREST)
	c.save_png(p)
	print("SHOT ", p)


func _perf(views: Dictionary) -> void:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var tests := []
	for yaw in [0.0, 90.0, 180.0, 270.0]:
		var t: Transform3D = views["start"]
		t.basis = Basis(Vector3.UP, deg_to_rad(yaw)) * t.basis
		tests.append(["start%d" % int(yaw), t])
	tests.append(["aerial", views["aerial"]])
	tests.append(["moving", views["start"]])
	# round-robin over the modes (3 rounds, the best per mode and view): the GPU's clock states change over a run
	var best := {}
	for rnd in 3:
		for tt in tests:
			for m in Display.AA_KEYS.size():
				Display.set_aa_mode(m)
				cam.global_transform = tt[1]
				for i in 20:
					await get_tree().process_frame
				var g := await _measure(frames, tt[0] == "moving")
				var k := "%d|%s" % [m, tt[0]]
				best[k] = minf(best.get(k, INF), g)
	var mean := {}
	for m in Display.AA_KEYS.size():
		var line := ""
		var tot := 0.0
		for tt in tests:
			var g: float = best["%d|%s" % [m, tt[0]]]
			line += " %s=%.2f" % [tt[0], g]
			if tt[0] != "moving":
				tot += g
		mean[m] = tot / (tests.size() - 1)
		print("PERF %-6s gpu_ms mean=%.2f%s" % [Display.AA_KEYS[m], mean[m], line])
	for m in mean:
		print("PERF %-6s vs off %+.2f ms" % [Display.AA_KEYS[m], mean[m] - mean[Display.AA_OFF]])


func _measure(n: int, moving: bool) -> float:
	var vp := get_viewport().get_viewport_rid()
	var g := 0.0
	for i in n:
		if moving:
			cam.rotate_y(deg_to_rad(0.4))
		await get_tree().process_frame
		g += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	return g / n
