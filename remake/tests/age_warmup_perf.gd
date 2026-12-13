extends Node
## Measurement tool (not a test suite): load-time cost of the AGE art shader warm-up (AgeArtWarmup).
## One level per process (compiled pipelines stay in the process, so on / off must not share one):
##   ./godot_bg.sh --path . --resolution 1600x900 --quit-after 30000 res://tests/age_warmup_perf.tscn -- --game=age
##     --sandbox --level=M1_00 [--off] [--frames=40]
## Prints the build time, the warm-up's setup time, and the wall time of the first frames after the build
## (sum and worst; background windows are capped at 20 fps, so a frame under 50 ms counts as 50), plus the
## same for a walk of the camera through 8 view directions afterwards (first sights: what the warm-up saves).

const MainScene := preload("res://games/age/scenes/age_main.tscn")


func _ready() -> void:
	var lv := "M1_00"
	var frames := 40
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level="):
			lv = a.substr(8)
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
	AgeArtWarmup.art_enabled = not "--off" in OS.get_cmdline_user_args()
	(Game.state() as AgeState).set_clock(90)
	await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	var host: AgeMain = MainScene.instantiate()
	host.manual = true
	add_child(host)
	host.build(lv)
	host.set_classic_look(false)
	var build_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var r := await _frames(frames)
	var st := AgeArtWarmup.last_stats
	# then turn round: everything in sight once (first sights of what the warm-up did not draw)
	var walk := [0.0, 0.0]
	for yaw in 8:
		host.player.rotation.y = deg_to_rad(yaw * 45.0)
		var w := await _frames(6)
		walk[0] += w[0]
		walk[1] = maxf(walk[1], w[1])
	print("WARMUP_PERF %s %s build %.0f ms, warm-up setup %.1f ms (%d copies, %d keys), first %d frames %.0f ms (worst %.0f), turn-round 48 frames %.0f ms (worst %.0f)"
		% [lv, "off" if not AgeArtWarmup.art_enabled else "on", build_ms, float(st.get("setup_ms", 0.0)),
		int(st.get("copies", 0)), int(st.get("keys", 0)), frames, r[0], r[1], walk[0], walk[1]])
	get_tree().quit()


func _frames(n: int) -> Array:
	var sum := 0.0
	var worst := 0.0
	var t := Time.get_ticks_usec()
	for i in n:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var d := (now - t) / 1000.0
		t = now
		sum += d
		worst = maxf(worst, d)
	return [sum, worst]
