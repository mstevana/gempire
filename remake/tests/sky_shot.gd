extends Node
## Visual check (not a test suite): the planet sky and the distant horizon (SkyArt / HorizonArt) from one spot in
## several directions, one PNG per direction.
## Run: godot --path . --resolution 1600x900 --quit-after 4000 res://tests/sky_shot.tscn -- --out=C:/path/prefix
##   --world=1|2|4 [--at=x,z (original units; default SPOTS)] [--yaws=0,120,240] [--pitch=6] [--frames=N]
##   [--classic] (classic look) [--time=s] (sky clock, for the cloud drift)
##   -> <prefix>_yaw<Y>.png per yaw

const MainScene := preload("res://scenes/main.tscn")

## Outdoor spots (original units) with a clear view of the horizon.
const SPOTS := {1: Vector2(150, 300), 2: Vector2(300, 320), 4: Vector2(200, 200)}


func _ready() -> void:
	var out := ""
	var planet := 1
	var frames := 60
	var pitch := 6.0
	var yaws := PackedFloat64Array([0.0, 120.0, 240.0])
	var at := Vector2.INF
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--world="):
			planet = int(a.substr(8))
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
		elif a.begins_with("--pitch="):
			pitch = float(a.substr(8))
		elif a.begins_with("--yaws="):
			yaws = a.substr(7).split_floats(",")
		elif a.begins_with("--at="):
			var v := a.substr(5).split_floats(",")
			at = Vector2(v[0], v[1])
	if at == Vector2.INF:
		at = SPOTS.get(planet, Vector2.ZERO)
	var m := MainScene.instantiate()
	m.planet = planet
	m.test_mode = true
	add_child(m)
	await get_tree().process_frame
	m.stats.godmode = true
	m.npc_ai.set_process(false)
	m.animals.spawning = false
	if "--classic" in args:
		m.hud.cockpit.set_mode(Cockpit.Mode.CLASSIC)
	var p: Player = m.player
	var g := WorldLoader.to_godot([at.x, 0, at.y])
	p.global_position = Vector3(g.x, p.global_position.y, g.z)
	for i in 120:  # arrival bands, sky radiance
		await get_tree().process_frame
	for yaw in yaws:
		p.rotation.y = deg_to_rad(-yaw)
		p.camera.rotation.x = deg_to_rad(pitch)
		for i in frames:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path := "%s_yaw%d.png" % [out, int(yaw)]
		get_viewport().get_texture().get_image().save_png(path)
		print("SHOT ", path)
	Music.quit()
