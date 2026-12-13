extends Node
## Data tool (not a test suite): bakes where the scripted movers of a planet travel (patrolling FORMEC pods,
## sliding walls, lifts, anything a .3DW behaviour script moves), for the ground detail (GroundDetail): the
## displaced ground stays flat along these lanes (so a pod never sinks into a bump or floats over a dip), no
## rock / grass / junk is scattered on them, and the ground shader draws hover-scorch, skid and scuff marks
## along them. Output: res://data/worlds/ground_traffic_<planet>.json
##   {origin: [x, z] (Godot metres, texel 0's corner), texel: metres, w, h, data: base64 L8}
## L8 value = 255 * (1 - smoothstep(r, r + RAMP, distance to the mover's path)), r = the mover's half extent.
## Run (headless): godot --headless --path . res://tests/ground_traffic_bake.tscn -- --world=1|2|4 [--ticks=4000]
## The movers run their own scripts only (NPC AI, animals and the player stay put), from the world start.
## Re-run after changing a world's data or the actor system.

const MainScene := preload("res://scenes/main.tscn")
const TEXEL := 1.0
const RAMP := 2.0
const MARGIN := 12.0


func _ready() -> void:
	var planet := 1
	var ticks := 4000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--world="):
			planet = int(a.substr(8))
		elif a.begins_with("--ticks="):
			ticks = int(a.substr(8))
	var m := MainScene.instantiate()
	m.planet = planet
	m.test_mode = true
	add_child(m)
	await get_tree().process_frame
	m.stats.godmode = true
	m.npc_ai.set_process(false)
	m.animals.set_process(false)
	m.actors.set_process(false)
	m.set_physics_process(false)
	var loader: WorldLoader = m.loader
	var b: Rect2 = loader.bounds
	var c0 := WorldLoader.to_godot([b.position.x, 0, b.end.y])
	var c1 := WorldLoader.to_godot([b.end.x, 0, b.position.y])
	var origin := Vector2(minf(c0.x, c1.x), minf(c0.z, c1.z)) - Vector2.ONE * MARGIN
	var w := int(ceil((absf(c1.x - c0.x) + 2 * MARGIN) / TEXEL))
	var h := int(ceil((absf(c1.z - c0.z) + 2 * MARGIN) / TEXEL))
	var field := PackedFloat32Array()
	field.resize(w * h)
	var player_pod: WorldObj = m.player_obj()
	var prev := {}
	var samples := 0
	var movers := {}
	for t in ticks:
		m.actors.tick()
		for a in m.actors.actors:
			var wo: WorldObj = a.obj
			if wo == player_pod or wo.hidden or wo.in_store or wo.visual == null:
				continue
			var p := WorldLoader.to_godot(wo.pos)
			var q: Vector3 = prev.get(wo, wo.init_pos)
			prev[wo] = wo.pos
			var step: float = (wo.pos - q).length()
			if step < 0.5 or step > 60.0 or (wo.pos - wo.init_pos).length() < 1.0:
				continue  # not moving, or teleported (MOVE to another object)
			if p.y > 1.2 or p.y < -1.0:
				continue  # flying (VOLANT) or underground: no ground lane
			movers[wo.model_name] = maxf(float(movers.get(wo.model_name, -99.0)), p.y)
			var r := _half_extent(wo)
			_disc(field, w, h, origin, Vector2(p.x, p.z), r)
			samples += 1
	var bytes := PackedByteArray()
	bytes.resize(w * h)
	var used := 0
	for i in w * h:
		bytes[i] = int(clampf(field[i], 0.0, 1.0) * 255.0)
		if bytes[i] > 0:
			used += 1
	var out := {"planet": planet, "origin": [origin.x, origin.y], "texel": TEXEL, "w": w, "h": h, "ticks": ticks,
		"data": Marshalls.raw_to_base64(bytes)}
	var path := "res://data/worlds/ground_traffic_%d.json" % planet
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("TRAFFIC w%d: %dx%d texels, %d samples, %d texels marked -> %s" % [planet, w, h, samples, used, path])
	print("TRAFFIC movers (highest y): %s" % movers)
	Music.quit()


static func _half_extent(wo: WorldObj) -> float:
	var a: AABB = wo.visual.get_aabb()
	return clampf(maxf(a.size.x, a.size.z) * 0.5, 0.8, 6.0)


static func _disc(field: PackedFloat32Array, w: int, h: int, origin: Vector2, c: Vector2, r: float) -> void:
	var rr := r + RAMP
	var x0 := maxi(int(floor((c.x - rr - origin.x) / TEXEL)), 0)
	var x1 := mini(int(ceil((c.x + rr - origin.x) / TEXEL)), w - 1)
	var y0 := maxi(int(floor((c.y - rr - origin.y) / TEXEL)), 0)
	var y1 := mini(int(ceil((c.y + rr - origin.y) / TEXEL)), h - 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := origin + Vector2(x + 0.5, y + 0.5) * TEXEL
			var d := p.distance_to(c)
			var v := 1.0 - smoothstep(r, rr, d)
			var i := y * w + x
			if v > field[i]:
				field[i] = v
