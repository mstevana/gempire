extends Node
## Measurement tool (not a test suite): frame-time cost of the building / architecture art at the start area.
## Run (windowed, real renderer, 1600x900, vsync off):
##   godot --path . --resolution 1600x900 --quit-after 20000 res://tests/buildings_perf.tscn -- --world=1|2|4 [--frames=60] [--rounds=6]
## For each of four view directions from the player start it measures the steady frame time (CPU frame) and the
## main viewport's GPU time with everything drawn ("full"), then with the Detail mesh of every architecture model
## hidden ("no_arch"), in `--rounds` interleaved rounds of `--frames` frames, keeping each condition's best round
## (other programs sharing the GPU only add time). full - no_arch = what the building art costs there,
## independent of the other art (ground, props) changing between two runs.

const MainScene := preload("res://scenes/main.tscn")

## architecture models whose art is measured (models_arch.gd, models_city.gd and the doors / gates)
const ARCH := ["MURH", "MURH2", "MURINVIS", "MURM2", "LIEN", "MAISON", "MAISNEW", "MAIMAIRE", "MAIRH", "HOME2",
	"OBELISQU", "BETON", "DECOBASE", "PLATER", "PLATEF", "GRPORTE", "GRPORTE1", "PORTE", "PORTE01", "PORTE3",
	"PORTE4", "PORTAI01", "PORTAI02", "BLIND01", "BLIND02", "MUR", "MURA", "PONT00", "PONT01", "MEDIBL01", "MEDIBL02",
	"GENER01", "GENER02", "BALANCE", "BALANC01"]


func _ready() -> void:
	var planet := 1
	var frames := 60
	var rounds := 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--world="):
			planet = int(a.substr(8))
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
		elif a.begins_with("--rounds="):
			rounds = int(a.substr(9))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var m := MainScene.instantiate()
	m.planet = planet
	m.test_mode = true
	add_child(m)
	await get_tree().process_frame
	m.stats.godmode = true
	for i in 300:  # warm-up, arrival bands
		await get_tree().process_frame
	var details: Array[Node3D] = []
	for wo in m.loader.objects:
		if wo.visual == null or wo.model_name.get_basename().to_upper() not in ARCH:
			continue
		var d := wo.visual.get_node_or_null("Detail") as Node3D
		if d:
			details.append(d)
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var p: Player = m.player
	var tot := [0.0, 0.0, 0.0, 0.0]
	for yaw in [0.0, 90.0, 180.0, 270.0]:
		p.rotation.y = deg_to_rad(-yaw)
		p.camera.rotation.x = 0.0
		for i in 20:
			await get_tree().process_frame
		# interleaved A/B rounds; the best (lowest) round of each condition is kept, since other processes
		# sharing the machine only ever add time
		var full := [INF, INF]
		var bare := [INF, INF]
		for r in rounds:
			var a := await _measure(frames)
			full = [minf(full[0], a[0]), minf(full[1], a[1])]
			for d in details:
				d.visible = false
			for i in 8:
				await get_tree().process_frame
			var b := await _measure(frames)
			bare = [minf(bare[0], b[0]), minf(bare[1], b[1])]
			for d in details:
				d.visible = true
			for i in 8:
				await get_tree().process_frame
		print("PERF w%d yaw=%3d full frame_ms=%.3f gpu_ms=%.3f | no_arch frame_ms=%.3f gpu_ms=%.3f | arch cost frame %.3f gpu %.3f" % [
			planet, int(yaw), full[0], full[1], bare[0], bare[1], full[0] - bare[0], full[1] - bare[1]])
		tot[0] += full[0]
		tot[1] += full[1]
		tot[2] += bare[0]
		tot[3] += bare[1]
	print("PERF w%d MEAN full frame_ms=%.3f gpu_ms=%.3f | no_arch frame_ms=%.3f gpu_ms=%.3f | arch cost frame %.3f gpu %.3f (%d arch objects)" % [
		planet, tot[0] / 4, tot[1] / 4, tot[2] / 4, tot[3] / 4, (tot[0] - tot[2]) / 4, (tot[1] - tot[3]) / 4, details.size()])
	get_tree().quit()


func _measure(n: int) -> Array:
	var vp := get_viewport().get_viewport_rid()
	var t := 0.0
	var g := 0.0
	for i in n:
		await get_tree().process_frame
		t += get_process_delta_time()
		g += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	return [t / n * 1000.0, g / n]
