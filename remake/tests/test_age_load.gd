extends Node
## AGE foundation: the exported data in games/age/data/ loads through the shared loaders with their AGE
## switches (.3D v5 incl. sprites and LOD, .3DW v15, 10-byte triggers, VGA palettes and day / night), the AGE
## state object (AgeState, Game.state()), and the 3D host (AgeMain) builds every 3D level with the player's
## FORMEC at its start and collision in place.
## Run: godot --headless --path . res://tests/test_age_load.tscn -- --game=age   (run_tests.sh adds --game=age)

var failures := 0
var checks := 0
## A script error that aborts part of the suite runs fewer checks: that fails too.
const MIN_CHECKS := 78

const WORLDS := ["M0_00", "M1_00", "M1_01", "M2_00", "M2_01", "M2_09", "M3_00", "M4_00", "M4_01", "M5_00",
	"M6_00", "M6_01", "M6_02", "M6_03", "M6_04", "M9_00", "OBJ"]
## The 3D levels with a DAT and the stand-alone 3D scene M2_09 (no DAT).
const LEVELS_3D := ["M1_00", "M1_01", "M2_00", "M4_00", "M4_01", "M2_09"]

var _models := {}


func _ready() -> void:
	await get_tree().process_frame
	if Game.id != "age":
		_check("run with -- --game=age (current game: %s)" % Game.id, false)
		_finish()
		return
	_definition()
	_models_check()
	_sprites_check()
	_worlds_check()
	_levels_check()
	_state_check()
	_palette_check()
	for l in LEVELS_3D:
		await _host_check(l)
	await _pont01_lift_check()
	_finish()


func _finish() -> void:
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


func _json(rel: String):
	var p := Game.data(rel)
	return JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null


# ------------------------------------------------------------------ definition

func _definition() -> void:
	var d := Game.def
	_check("test run uses a private user folder (%s)" % UserPaths.root(), UserPaths.is_test_run())
	_check("AGE definition: data %s, main scene %s exists, 14 levels (6 3D-capable worlds incl. M2_09)" % [d.data_dir, d.main_scene],
		d.data_dir == "res://games/age/data/" and ResourceLoader.exists(d.main_scene) and d.levels.size() == 14)
	var kinds := {"3d": 0, "2d": 0}
	for k in d.levels:
		kinds[String(d.levels[k].kind)] += 1
	_check("levels: 5 in 3D, 9 in 2D (%s); start level %d = %s (2D)" % [kinds, int(d.start_level), AgeState.level_name_of(int(d.start_level))],
		kinds["3d"] == 5 and kinds["2d"] == 9 and AgeState.level_name_of(int(d.start_level)) == "M3_00"
		and String(d.levels["M3_00"].kind) == "2d")
	_check("formats: .3D v5, .3DW v15, 10-byte triggers, 75 event ops", int(d.formats.model_version) == 5
		and int(d.formats.world_version) == 15 and int(d.formats.trigger_size) == 10 and int(d.formats.event_ops) == 75)
	_check("rules: eye 15, 12 units / tick, strafe 4, solid ids < 600", int(d.rules.eye_units) == 15
		and int(d.rules.max_speed_units) == 12 and int(d.rules.strafe_units) == 4 and int(d.rules.solid_id_max) == 600)
	_check("Game.state() is the AGE state object (systems.state) and stays the same object",
		Game.state() is AgeState and Game.state() == Game.state())
	_check("data version of the default language: %s (A = English)" % GameState.version, GameState.version == "A")
	_check("level_logic without %%s: %s" % d.level_logic("M1_00", "A"), d.level_logic("M1_00", "A") == "res://games/age/data/levels/M1_00.json")
	_check("WorldLoader.solid_at_load follows the AGE rule (99 < id < 600)",
		WorldLoader.solid_at_load(100) and WorldLoader.solid_at_load(599) and not WorldLoader.solid_at_load(600)
		and not WorldLoader.solid_at_load(99))


# ------------------------------------------------------------------ models

func _models_check() -> void:
	var mj = _json("models/models.json")
	_check("models.json read (%d models)" % (mj.models.size() if mj else 0), mj != null and mj.models.size() == 220)
	if mj == null:
		return
	_models = mj.models
	Model3D.clear_cache()
	var bad := []
	var n_poly := 0
	var n_sprite := 0
	var n_grad := 0
	for name in _models:
		var e: Dictionary = _models[name]
		var m := Model3D.load_model(name)
		if m == null:
			bad.append("%s missing" % name)
			continue
		if m.version != 5:
			bad.append("%s version %d" % [name, m.version])
		if String(e.get("kind", "")) == "sprite":
			n_sprite += 1
			var slots: Array = e.sprite.slots
			var ok: bool = m.is_sprite() and m.faces.is_empty() and m.sprite.sheet == String(e.sprite.sheet) \
				and int(m.sprite.radius) == int(e.sprite.radius)
			for k in 8:
				ok = ok and m.sprite.dist[k] == int(slots[k].dist) and m.sprite.frame[k] == int(slots[k].frame)
			if not ok:
				bad.append("%s sprite" % name)
			continue
		n_poly += 1
		var faces: Array = e.get("faces", [])
		var ok2: bool = not m.is_sprite() and m.vertices.size() == e.vertices.size() and m.faces.size() == faces.size() \
			and m.groups.size() == (e.groups.size() if e.get("groups") else 0)
		for fi in mini(faces.size(), m.faces.size()):
			ok2 = ok2 and m.face_colors[fi] == int(faces[fi].colour) and m.face_flags[fi] == int(faces[fi].flag)
			if int(faces[fi].colour) >= 16:
				n_grad += 1
		if not ok2:
			bad.append("%s polygons" % name)
	_check("every model parses with its export counts (%d polygon, %d sprite; vertices, faces, colours, flags, groups, slots) %s" % [n_poly, n_sprite, bad.slice(0, 5)],
		bad.is_empty() and n_poly == 156 and n_sprite == 64)
	_check("gradient faces (colour >= 16): %d, ramp bases 0x10..0xD0" % n_grad, n_grad == 46)
	# n-gons: the v5 face record holds up to 8 vertex bytes (export: idx = first 4, scratch = bytes 6..9).
	# The loader once kept 4, which holed CENTRIF's octagon roof, COIN, EGLISE, GARNIS, ... (audit 2026-10-08).
	var ngon_bad := []
	var n_ngon := 0
	for name in _models:
		var m := Model3D.load_model(name)
		if m == null or m.is_sprite():
			continue
		var faces: Array = _models[name].get("faces", [])
		for fi in mini(faces.size(), m.faces.size()):
			var n := int(faces[fi].n)
			var want := PackedInt32Array()
			for v in (faces[fi].idx as Array) + (faces[fi].scratch as Array):
				want.append(int(v))
			want = want.slice(0, mini(n, 8))
			if n > 4:
				n_ngon += 1
			if m.faces[fi] != want:
				ngon_bad.append("%s#%d" % [name, fi])
	var cen := Model3D.load_model("CENTRIF.3D")
	var coin := Model3D.load_model("COIN.3D")
	var roof := PackedInt32Array()
	for fc in (cen.faces if cen else []):
		if fc.size() == 8:
			roof = fc
	_check("n-gon faces load every vertex (%d faces of 5..8; CENTRIF roof %s, COIN %s) %s" % [n_ngon,
		roof, coin.faces[0] if coin and not coin.faces.is_empty() else [], ngon_bad.slice(0, 5)],
		ngon_bad.is_empty() and n_ngon >= 25 and roof == PackedInt32Array([12, 8, 15, 11, 13, 9, 10, 14])
		and coin != null and coin.faces.any(func(f): return f.size() == 8))
	var maipar := Model3D.load_model("MAIPAR.3D")
	var low := maipar.build_mesh_v5("low")
	var near := maipar.build_mesh_v5("near")
	var low_faces := 0
	for fi in maipar.faces.size():
		if maipar.group_of(fi) == 5:
			low_faces += 1
	_check("LOD: MAIPAR switches at depth 900 to group 5 (%s); near and low meshes split the faces (%d low)" % [maipar.lod(), low_faces],
		maipar.lod() == [900, 5] and low.get_surface_count() == 1 and near.get_surface_count() == 1 and low_faces > 0
		and Model3D.load_model("BADGE.3D").lod() == [100, -1] and Model3D.load_model("VEHIC01.3D").lod() == [0, -1])
	# a gradient face carries its ramp base and mode for the palette shader
	var gm: Model3D = null
	for name in _models:
		var m := Model3D.load_model(name)
		if m == null or m.is_sprite():
			continue
		for fi in m.faces.size():
			if m.face_colors[fi] >= 16 and m.faces[fi].size() >= 3:
				gm = m
		if gm:
			break
	var arrays := gm.build_mesh_v5("all").surface_get_arrays(0) if gm else []
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if not arrays.is_empty() else PackedVector2Array()
	var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2] if not arrays.is_empty() else PackedVector2Array()
	var has_grad := false
	for i in uv.size():
		if int(uv2[i].x) != Model3D.Grad.FLAT and int(uv[i].x) % 16 == 0 and int(uv[i].x) >= 16:
			has_grad = true
	_check("v5 mesh: colour index in UV.x, gradient mode in UV2.x (%s)" % (gm.name if gm else "?"), has_grad)
	_check("Model3D.instantiate: a sprite model gives a SpriteBillboard, a polygon model a MeshInstance3D",
		Model3D.instantiate("CRABE.3D") is SpriteBillboard and Model3D.instantiate("VEHIC01.3D") is MeshInstance3D)


func _sprites_check() -> void:
	var sj = _json("sprites/sprites.json")
	var missing := []
	var n := 0
	for name in sj.sprites:
		var b := Model3D.instantiate(name) as SpriteBillboard
		if b == null or b.slots.is_empty():
			missing.append(name)
			continue
		for s in b.slots:
			n += 1
			if not ResourceLoader.exists(s.png):
				missing.append(s.png)
		b.free()
	_check("sprites: every sprite model has its distance frames as textures (%d frames) %s" % [n, missing.slice(0, 5)],
		missing.is_empty() and sj.sprites.size() == 64 and n > 400)


# ------------------------------------------------------------------ worlds

func _worlds_check() -> void:
	var bad := []
	var total := 0
	for w in WORLDS:
		var path := AgeMain.world_path(w)
		var j = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		if j == null:
			bad.append("%s missing" % w)
			continue
		var wl := WorldLoader.new()
		add_child(wl)
		wl.load_world(path)
		total += wl.objects.size()
		if not wl.age or wl.objects.size() != j.objects.size() or int(j.version) != 15:
			bad.append("%s: %d of %d objects" % [w, wl.objects.size(), j.objects.size()])
		# the player start: the first object with id 1 (VEHIC01, NULOS in some 2D rooms), hidden
		if j.get("player_start", {}).has("obj_index") and w != "OBJ":
			var si := int(j.player_start.obj_index)
			if wl.player_start_index != si or not wl.objects[si].hidden:
				bad.append("%s: start %d vs %d" % [w, wl.player_start_index, si])
		# every object's model resolved (item placeholders with their catalogue model)
		for wo in wl.objects:
			if wo.model == null:
				bad.append("%s: %s" % [w, wo.model_name])
		wl.free()
	_check("all 17 .3DW worlds load (%d objects), object counts match, start object found and hidden %s" % [total, bad.slice(0, 6)],
		bad.is_empty())


func _levels_check() -> void:
	var bad := []
	var trig := 0
	for name in Game.def.levels:
		var d := AgeState.read_level(name)
		if d.is_empty():
			bad.append("%s missing" % name)
			continue
		var code: PackedByteArray = String(d.get("script_code_hex", "")).hex_decode()
		for t in d.triggers:
			trig += 1
			if int(t.script_offset) < 0 or int(t.script_offset) >= code.size() or not (t.has("w2") and t.has("w4")):
				bad.append("%s trigger %d" % [name, int(t.index)])
				break
		var msgs: Dictionary = d.messages_all
		if msgs.size() != 5 or d.messages != msgs["A"] or String(d.kind) != String(Game.def.levels[name].kind):
			bad.append("%s messages / kind" % name)
	_check("all 14 level logic files load: %d 10-byte triggers (key, event, param, offset, w2, w4) with valid offsets, strings in 5 languages %s" % [trig, bad.slice(0, 5)],
		bad.is_empty() and trig > 900)
	var vm := EventVM.new()
	add_child(vm)
	var d1 := AgeState.read_level("M1_00")
	vm.setup(self, d1)
	_check("EventVM.setup takes an AGE level (%d triggers, %d code bytes, %d strings, op table %d entries incl. AGE's)" % [vm.triggers.size(), vm.code.size(), vm.messages.size(), vm.oplen.size()],
		vm.triggers.size() == d1.triggers.size() and vm.code.size() > 5000 and vm.messages.size() == d1.messages.size())
	vm.free()


# ------------------------------------------------------------------ state

func _state_check() -> void:
	var s := Game.state() as AgeState
	s.new_game()
	_check("global items: %d from ALL.json, English names (%s)" % [s.items.size(), s.item_name(1)],
		s.items.size() == 96 and s.item_name(1) != "" and s.player_items().is_empty())
	s.load_level("M1_00")
	var here := s.items_in_level(100)
	var bound := here.filter(func(it): return int(it.world_obj) >= 0)
	_check("M1_00: %d items lie here, %d at their home placeholder object" % [here.size(), bound.size()],
		s.level == "M1_00" and s.level_code() == 100 and not here.is_empty() and bound.size() == here.filter(func(it): return int(it.home_level) == 100).size())
	var it0: Dictionary = bound[0] if not bound.is_empty() else {}
	_check("item_for_object finds the item of a placeholder", not it0.is_empty() and s.item_for_object(int(it0.world_obj)) == it0)
	s.put_item(int(it0.index))
	_check("put_item: in the inventory, no longer at its object", s.player_items().size() == 1 and s.item_for_object(int(it0.world_obj)).is_empty())
	var taken := s.stash_items(0, 95)
	_check("stash takes it, unstash gives it back", taken == [int(it0.index)] and s.player_items().is_empty()
		and s.unstash() == [int(it0.index)] and s.player_items().size() == 1)
	s.set_var(20, 3)
	s.inc_var(20)
	s.set_var(101, 9)
	_check("global vars 1..100: set / inc, out of range ignored", s.get_var(20) == 4 and s.get_var(101) == 0 and s.get_var(0) == 0)
	var dn = _json("palettes/daynight.json")
	var by_clock: Array = dn.night_weight.by_clock if dn else []
	var wrong := []
	for t in 360:
		if by_clock.size() != 360 or AgeState.night_weight_of(t) != int(by_clock[t]):
			wrong.append(t)
	_check("night weight of the clock matches daynight.json for all 360 values %s" % [wrong.slice(0, 5)], wrong.is_empty())
	s.cache_level("M1_00", {"objects": [1, 2]})
	var saved := s.to_dict()
	var s2 := AgeState.new()
	s2.from_dict(saved)
	_check("to_dict / from_dict round trip (items, vars, cache, clock)", s2.get_var(20) == 4 and s2.player_items().size() == 1
		and s2.has_cache("M1_00") and s2.clock == s.clock and s2.level == "M1_00")
	_check("level codes: M1_00 <-> 100, M6_04 <-> 604", AgeState.level_code_of("M1_00") == 100
		and AgeState.level_name_of(604) == "M6_04")
	s.new_game()


func _palette_check() -> void:
	var p := AgePalette.for_level("M1_00")
	var dn = _json("palettes/daynight.json")
	var t0: Array = dn.blend_e0_by_planet_and_weight["1"].tables_6bit[0][0]
	var t32: Array = dn.blend_e0_by_planet_and_weight["1"].tables_6bit[32][0]
	var day := p.color(0xE0)
	p.set_weight(32)
	var night := p.color(0xE0)
	_check("palette M1_00: JOUR_1 + the sky blend (0xE0 day %s, night %s)" % [day, night],
		p.colors.size() == 256 and day.is_equal_approx(Color8(int(t0[0]) * 255 / 63, int(t0[1]) * 255 / 63, int(t0[2]) * 255 / 63))
		and night.is_equal_approx(Color8(int(t32[0]) * 255 / 63, int(t32[1]) * 255 / 63, int(t32[2]) * 255 / 63))
		and p.texture.get_width() == 256 and p.material(true) != p.material(false))


# ------------------------------------------------------------------ host

func _host_check(level: String) -> void:
	var host := AgeMain.new()
	host.manual = true
	add_child(host)
	host.build(level)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var j = JSON.parse_string(FileAccess.get_file_as_string(AgeMain.world_path(level)))
	var st: Array = j.player_start.pos
	var me := host.player_obj()
	var eye_y := host.player.camera.global_position.y
	_check("%s: player start = object %d (id 1, %s, hidden), eye %.3f m = %d units above the ground" % [level, host.loader.player_start_index, me.model_name if me else "?", eye_y, -int(st[1])],
		me != null and me.id == 1 and me.model_name == "VEHIC01.3D" and me.hidden
		and absf(eye_y - (-float(st[1]) / 16.0)) < 0.01 and absf(host.player.eye - 15.0 / 16.0) < 0.001)
	var solid := 0
	for wo in host.loader.objects:
		if wo.collision and not wo.collision.disabled and wo.solid:
			solid += 1
	var carved: bool = host.collision.carved
	var here := WorldLoader.to_original(host.player.global_position)
	var lvl: Dictionary = host.state.level_data
	_check("%s: collision present: %d solid objects, roads %s (%d rectangles, start walkable); %d segments carry %d repeater copies" % [level, solid, carved, host.collision.rects.size(), host.collision.segments.size(), host.repeater_count],
		(solid > 0 or level in ["M2_09", "M4_01"]) and host.collision.walkable(here.x, here.z)
		and (not carved or host.collision.rects.size() > 0)
		and carved == (int(lvl.get("params_named", {}).get("p2C", 0)) != 0)
		and host.collision.segments.size() == j.segments.size() and (j.segments.is_empty() or host.repeater_count > 50))
	# drive: some direction lets the FORMEC move at the original's 12 units per tick; height kept
	var start := host.player.global_position
	var moved := 0.0
	var dt := get_physics_process_delta_time()
	const FRAMES := 20
	for yaw in [0.0, 90.0, 180.0, 270.0]:
		host.player.global_position = start
		host.player.rotation.y = deg_to_rad(yaw)
		for k in FRAMES:
			host.player.step(Vector2(0, -1), dt)
		moved = maxf(moved, Vector2(host.player.global_position.x - start.x, host.player.global_position.z - start.z).length())
	var full := FRAMES * dt * 12.0 / 16.0 / 0.07
	_check("%s: the FORMEC drives (best of 4 headings: %.2f m in %.2f s, full speed %.2f m) at a fixed height" % [level, moved, FRAMES * dt, full],
		moved > full * 0.5 and moved <= full + 0.01 and absf(host.player.global_position.y - start.y) < 0.001)
	host.player.global_position = start
	if level in ["M1_00", "M2_00", "M4_00"]:
		await _pont00_check(host, level)
		await _pont01_check(host, level)
	if level in ["M1_00", "M2_00"]:
		_viaduc_check(host, level)
	if level == "M1_00":
		# an off-road point is blocked, an on-road point is free (the start's road rectangle)
		var r: Rect2 = host.collision.rects[0]
		_check("M1_00 roads: inside a rectangle walkable, far outside every rectangle blocked",
			host.collision.walkable(r.get_center().x, r.get_center().y) and not host.collision.walkable(100000, 100000))
		host.set_classic_look(true)
		var mat_ok := true
		for wo in host.loader.objects:
			if wo.visual and wo.model and wo.model.version >= 5 and wo.visual.material_override != host.palette.material(false):
				mat_ok = false
		_check("M1_00 classic look: models flat in the VGA palette, sprites at distance frames, original sky",
			mat_ok and SpriteBillboard.classic and host.environment.sky.sky_material is ShaderMaterial)
		_classic_morph_check(host, 68, "GRILLE02.3D")
		_classic_morph_check(host, 93, "EXPLOS02.3D")
		host.set_classic_look(false)
		_check("M1_00 remake look: lit palette material, procedural sky", SpriteBillboard.classic == false
			and host.environment.sky.sky_material is ProceduralSkyMaterial)
		_check("M1_00 logic data: %d triggers ready for the event VM (inert in free-walk)" % host.vm.triggers.size(),
			host.vm.triggers.size() == 282 and not host.vm.is_processing())
	host.queue_free()
	await get_tree().process_frame


## PONT00, the overpass (id 716: never solid, 0600:1B1B takes 99 < id < 600; no script touches it): the player
## drives under it as in the original (fixed height). The original's road grid leaves the whole space under the
## deck free (the tag-3 channel spans the deck's z, the deck road's gap its x; M4_00 is not carved; only a corner
## of M1_00 #107 is cut off), so the FORMEC must get through wherever the original lets it: the FORMEC drives through under the span along the
## channel (the deck's x) at every z offset across the deck (-4.2..4.2 m, 0.7 m apart) and along the deck road
## (z; x 0, +-1.6, through both lifts at rest), both ways, 7 m each side, at full speed with collision on;
## no ray at 0.15 m, the eye or 1.2 m along those paths hits anything; and the remake art (the root's
## Detail and every mesh under it, remake look) has nothing below 1.3 m (the FORMEC's top is 1.24 m): no pier,
## post or debris to drive through (user report 2026-10-08 "bridge not solid underneath": the V pier of
## 2026-10-04 stood in the channel with no collision).
func _pont00_check(host: AgeMain, level: String) -> void:
	var ponts := []
	for wo in host.loader.objects:
		if wo.model_name == "PONT00.3D":
			ponts.append(wo)
	var static_ok := ponts.size() == (3 if level == "M1_00" else 1)
	for wo in ponts:
		var art: Node = wo.root.get_child(0) if wo.root and wo.root.get_child_count() > 0 else null
		# not solid: the body keeps only the crosshair's pick shape (layer 8), on no layer the FORMEC collides with
		var layer: int = (wo.root as CollisionObject3D).collision_layer if wo.root is CollisionObject3D else 0
		static_ok = static_ok and wo.id == 716 and not wo.solid 			and (layer & (1 | WorldLoader.WALL_LAYER | host.player.collision_mask)) == 0 			and art != null and art.has_meta("art_replacement") and art.get_node_or_null("Detail") != null
	_check("%s PONT00 x%d: id 716, not solid (pick shape only), its overpass art attached" % [level, ponts.size()], static_ok)
	var dt := get_physics_process_delta_time()
	var eye := host.player.eye
	var drive_ok := true
	var ray_ok := true
	var grid_blocked := 0
	var worst := ""
	var runs := 0
	var skipped := 0
	var space := host.player.get_world_3d().direct_space_state
	for wo in ponts:
		var xf: Transform3D = wo.root.global_transform
		var bx := xf.basis.x.normalized()
		var bz := xf.basis.z.normalized()
		var c := xf.origin
		# the original's grid: the deck's footprint is free (but for a corner of M1_00 #107)
		for gx in range(-6, 7):
			for gz in range(-8, 9):
				var o := WorldLoader.to_original(c + bx * (gx * 0.5) + bz * (gz * 0.5))
				if not host.collision.walkable(o.x, o.z):
					grid_blocked += 1
		# [axis to drive along, side axis, side offsets]: the channel below (deck x), the deck road (deck z)
		var across := []
		for i in 13:
			across.append(-4.2 + i * 0.7)
		for run in [[bx, bz, across], [bz, bx, [0.0, 1.6, -1.6]]]:
			var along: Vector3 = run[0]
			var side: Vector3 = run[1]
			for off in run[2]:
				for dir in [1.0, -1.0]:
					var d: Vector3 = along * dir
					var from := c + side * float(off) - d * 7.0
					# only where the original lets the player go: the whole path free in the road grid
					var free := true
					for si in 29:
						var o := WorldLoader.to_original(from + d * (si * 0.5))
						free = free and host.collision.walkable(o.x, o.z)
					if not free:
						skipped += 1
						continue
					host.player.global_position = Vector3(from.x, c.y, from.z)
					host.player.rotation = Vector3(0, atan2(-d.x, -d.z), 0)
					for i in int(14.0 / (12.0 / 16.0 / 0.07) / dt) + 10:
						host.player.step(Vector2(0, -1), dt)
					runs += 1
					var got := (host.player.global_position - c).dot(d)
					if got < 6.5:
						drive_ok = false
						worst = "%s #%d stopped at %.2f m (off %.1f)" % [level, wo.index, got, off]
					for h in [0.15, eye, 1.2]:
						var q := PhysicsRayQueryParameters3D.create(Vector3(from.x, c.y + h, from.z), Vector3(from.x, c.y + h, from.z) + d * 14.0)
						q.exclude = [host.player.get_rid()]
						q.collision_mask = 1 | WorldLoader.WALL_LAYER | host.player.collision_mask
						var hit := space.intersect_ray(q)
						if not hit.is_empty():
							ray_ok = false
							worst += " ray at %.2f m hit %s" % [h, str(hit.get("collider"))]
	_check("%s PONT00: %d of %d footprint points blocked by the road grid; %d runs under the span (channel z -4.2..4.2, deck road x 0, +-1.6; %d paths the grid blocks skipped), both ways, none stopped, no ray at 0.15 / eye / 1.2 m blocked %s" % [level, grid_blocked, 13 * 17 * ponts.size(), runs, skipped, worst],
		grid_blocked <= (12 if level == "M1_00" else 0) and drive_ok and ray_ok and runs >= 24 * ponts.size())
	# the art leaves the space under the deck open (one placement is enough: the scene is shared)
	var low := 0
	var n := 0
	var ymin := INF
	if not ponts.is_empty():
		var det := (ponts[0] as WorldObj).root.get_child(0).get_node_or_null("Detail") as MeshInstance3D
		var meshes: Array = [det] if det else []
		var stack: Array = [det] if det else []
		while not stack.is_empty():
			for ch in (stack.pop_back() as Node).get_children():
				stack.append(ch)
				if ch is MeshInstance3D:
					meshes.append(ch)
		for mi in meshes:
			if (mi as MeshInstance3D).mesh == null:
				continue
			var t: Transform3D = det.global_transform.affine_inverse() * (mi as Node3D).global_transform
			for si in mi.mesh.get_surface_count():
				for v in (mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					var p: Vector3 = t * v
					n += 1
					ymin = minf(ymin, p.y)
					if p.y < 1.3:
						if low < 3:
							print("    low PONT00 vertex %s in %s" % [p, mi.name])
						low += 1
	_check("%s PONT00 art: %d vertices (Detail + Fine), %d below 1.3 m (lowest %.2f m): nothing stands under the span" % [level, n, low, ymin], n > 1000 and low == 0)
	host.player.global_position = Vector3.ZERO


## PONT01, the bridge lifts (id 605 >= 600: never solid, 0600:1B1B; one at each deck end of every PONT00): with the
## lift down (as placed; the remake drives at ground level until the player's zone events run it) the player drives
## along the deck's road through both lifts both ways (x 0, +-1.6) at full speed with collision on and no
## eye-height ray is blocked; the art is the lift abutment (root meta lift): the static abutment (meta lift_follow /
## lift_cable) keeps out of the road the lift stands on (every vertex between 0.05 and 2.0 m at |x| >= 3.6 m, where
## the road grid has ended: checked at every lift), and the platform's art at the eye's height (0.84..1.04 m) is
## only its hoist frames, outside the lanes (|x| >= 2.6 m).
func _pont01_check(host: AgeMain, level: String) -> void:
	var lifts := []
	for wo in host.loader.objects:
		if wo.model_name == "PONT01.3D":
			lifts.append(wo)
	var static_ok := lifts.size() == (6 if level == "M1_00" else 2)
	for wo in lifts:
		var art: Node = wo.root.get_child(0) if wo.root and wo.root.get_child_count() > 0 else null
		var layer: int = (wo.root as CollisionObject3D).collision_layer if wo.root is CollisionObject3D else 0
		static_ok = static_ok and wo.id == 605 and not wo.solid \
			and (layer & (1 | WorldLoader.WALL_LAYER | host.player.collision_mask)) == 0 \
			and art != null and art.has_meta("art_replacement") and art.get_meta("lift", false) \
			and art.get_node_or_null("Detail/Abutment") != null
	_check("%s PONT01 x%d: id 605, not solid (pick shape only), its lift-abutment art attached" % [level, lifts.size()], static_ok)
	var dt := get_physics_process_delta_time()
	var eye := host.player.eye
	var space := host.player.get_world_3d().direct_space_state
	var drive_ok := true
	var worst := ""
	var road_ok := true
	for wo in lifts:
		var xf: Transform3D = wo.root.global_transform
		var bx := xf.basis.x.normalized()
		var bz := xf.basis.z.normalized()
		var c := xf.origin
		for off in [0.0, 1.6, -1.6]:
			for dir in [1.0, -1.0]:
				var d: Vector3 = bz * dir
				var from := c + bx * float(off) - d * 3.5
				host.player.global_position = Vector3(from.x, c.y, from.z)
				host.player.rotation = Vector3(0, atan2(-d.x, -d.z), 0)
				for i in int(7.0 / (12.0 / 16.0 / 0.07) / dt) + 10:
					host.player.step(Vector2(0, -1), dt)
				var got := (host.player.global_position - c).dot(d)
				if got < 3.0:
					drive_ok = false
					worst = "%s #%d stopped at %.2f m (off %.1f)" % [level, wo.index, got, off]
				var q := PhysicsRayQueryParameters3D.create(Vector3(from.x, c.y + eye, from.z), Vector3(from.x, c.y + eye, from.z) + d * 7.0)
				q.exclude = [host.player.get_rid()]
				q.collision_mask = 1 | WorldLoader.WALL_LAYER | host.player.collision_mask
				if not space.intersect_ray(q).is_empty():
					drive_ok = false
					worst += " ray hit at #%d" % wo.index
		# the road grid at the lift's road end (away from the deck: the acid channel under the deck is open
		# ground in the grid) ends inside |x| 3.6 m
		if host.collision.carved:
			var deck := Vector3.ZERO
			for o2 in host.loader.objects:
				if o2.model_name == "PONT00.3D" and (deck == Vector3.ZERO or o2.root.global_position.distance_to(c) < deck.distance_to(c)):
					deck = o2.root.global_position
			var far := -signf((deck - c).dot(bz))
			for xs in [-1.0, 1.0]:
				var o := WorldLoader.to_original(c + bx * (3.6 * xs) + bz * (0.9 * far))
				if host.collision.walkable(o.x, o.z):
					road_ok = false
					worst += " road at |x| 3.6 m by #%d" % wo.index
	_check("%s PONT01: driven through at ground level both ways along the deck's road (x 0, +-1.6), no ray blocked; the road grid ends inside |x| 3.6 m at every lift's road end %s" % [level, worst], drive_ok and road_ok)
	# the art at rest (shared scene: one placement is enough); parts are Detail's children (Detail = the root's
	# frame). Triangles reaching into a height band: abutment 0.05..1.5 m (above the flush pit frame, up to over
	# the eye), platform 0.84..1.04 m (the eye's height)
	var bad_static := 0
	var n_static := 0
	var bad_eye := 0
	var n_eye := 0
	if not lifts.is_empty():
		var det := (lifts[0] as WorldObj).root.get_child(0).get_node_or_null("Detail") as MeshInstance3D
		var parts: Array = [det] if det else []
		if det:
			parts.append_array(det.get_children())
		for mi in parts:
			if not (mi is MeshInstance3D) or (mi as MeshInstance3D).mesh == null:
				continue
			var fixed: bool = mi.has_meta("lift_follow") or mi.has_meta("lift_cable")
			var t: Transform3D = (mi as Node3D).transform if mi != det else Transform3D.IDENTITY
			var band := Vector2(0.05, 1.5) if fixed else Vector2(0.84, 1.04)
			var lim := 3.6 if fixed else 2.6
			for si in mi.mesh.get_surface_count():
				var arr: Array = mi.mesh.surface_get_arrays(si)
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ids = arr[Mesh.ARRAY_INDEX]
				var nt: int = (ids as PackedInt32Array).size() / 3 if ids != null else vs.size() / 3
				for ti in nt:
					var tri: Array[Vector3] = []
					for j in 3:
						tri.append(t * vs[int(ids[ti * 3 + j]) if ids != null else ti * 3 + j])
					# the part of the triangle inside the band: its corners there and its edges' crossings
					var xin := INF
					for j in 3:
						var p0: Vector3 = tri[j]
						var p1: Vector3 = tri[(j + 1) % 3]
						if p0.y >= band.x and p0.y <= band.y:
							xin = minf(xin, absf(p0.x))
						for yb in [band.x, band.y]:
							if (p0.y - yb) * (p1.y - yb) < 0.0:
								xin = minf(xin, absf(p0.lerp(p1, (yb - p0.y) / (p1.y - p0.y)).x))
					if xin == INF:
						continue
					if fixed:
						n_static += 1
						bad_static += 1 if xin < lim else 0
					else:
						n_eye += 1
						bad_eye += 1 if xin < lim else 0
	_check("%s PONT01 art: %d abutment triangles between 0.05 and 1.5 m, %d inside |x| 3.6 m (the road); %d platform triangles at the eye's height, %d inside |x| 2.6 m (the lanes)" % [level, n_static, bad_static, n_eye, bad_eye],
		n_static > 100 and bad_static == 0 and n_eye > 8 and bad_eye == 0)
	# the platform at rest is a flat road slab flush with the road: over its road part (|x| < 2.25 m, inside the
	# kerbs and hoist frames; |z| < 0.8 m) no moving-part vertex above 3 cm and its upward faces within 3 cm of 0
	if not lifts.is_empty():
		var top := -INF
		var low := INF
		var n_top := 0
		for tri in _art_tris((lifts[0] as WorldObj).root.get_child(0), true):
			var inside := true
			for p in tri:
				inside = inside and absf(p.x) < 2.25 and absf(p.z) < 0.8 and p.y > -0.1
			if not inside:
				continue
			for p in tri:
				top = maxf(top, p.y)
			if (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized().y > 0.95:
				n_top += 1
				for p in tri:
					low = minf(low, p.y)
		_check("%s PONT01 platform at rest: flat and flush with the road (%d upward faces over the road part at %.3f..%.3f m)" % [level, n_top, low, top],
			n_top > 10 and top <= 0.03 and low >= -0.03)
	host.player.global_position = Vector3.ZERO


## The art triangles (Detail and its direct children, in the art root's frame) of an art replacement `art`;
## `moving_only`: skip the PONT01 abutment parts (meta lift_follow / lift_cable).
func _art_tris(art: Node, moving_only := false) -> Array:
	var out := []
	var det := art.get_node_or_null("Detail") as MeshInstance3D if art else null
	if det == null:
		return out
	var parts: Array = [det]
	parts.append_array(det.get_children())
	for mi in parts:
		if not (mi is MeshInstance3D) or (mi as MeshInstance3D).mesh == null:
			continue
		if moving_only and (mi.has_meta("lift_follow") or mi.has_meta("lift_cable")):
			continue
		var t: Transform3D = det.transform * ((mi as Node3D).transform if mi != det else Transform3D.IDENTITY)
		for si in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ids = arr[Mesh.ARRAY_INDEX]
			var nt: int = (ids as PackedInt32Array).size() / 3 if ids != null else vs.size() / 3
			for ti in nt:
				var tri := []
				for j in 3:
					tri.append(t * vs[int(ids[ti * 3 + j]) if ids != null else ti * 3 + j])
				out.append(tri)
	return out


## VIADUC (user report 2026-10-11: the hump near the M1_00 start "looks like a mound"): the original is only its
## three top quads; the art is an open steel ramp: its deck top on the original's surface (the flat top at
## 1.875 m: nothing above it but the rails, masts and wire), and no solid body under the deck (no large side
## faces closing the space under the plates down to the ground, as the first art's concrete flanks did; triangles
## over 0.4 m2: stringer webs, columns and plates are smaller).
func _viaduc_check(host: AgeMain, level: String) -> void:
	var via: WorldObj = null
	for wo in host.loader.objects:
		if wo.model_name == "VIADUC.3D" and wo.root and wo.root.get_child_count() > 0:
			via = wo
			break
	if via == null:
		_check("%s VIADUC: a placement with its art" % level, false)
		return
	var flank := 0.0
	var over := 0
	var deck := 0
	for tri in _art_tris(via.root.get_child(0)):
		var n: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0])
		var area := n.length() * 0.5
		if area > 0.4 and absf(n.normalized().z) > 0.9 and tri[0].y < 1.9 and tri[1].y < 1.9 and tri[2].y < 1.9:
			flank += area
		var on_top := true
		for p in tri:
			on_top = on_top and p.x > -1.9 and p.x < -1.0 and absf(p.z) < 1.0 and p.y < 3.0
		if on_top:
			deck += 1
			for p in tri:
				over += int(p.y > 1.875 + 0.03)
	_check("%s VIADUC art: an open ramp (%.2f m2 of large z-facing faces under the deck, < 1), the flat top on the original's 1.875 m (%d faces, %d vertices more than 3 cm above)" % [level, flank, deck, over],
		flank < 1.0 and deck > 4 and over == 0)


## The lifts per the original (M1_00, scripts on): entering zone 119 (the lift on the start's side, #91) raises
## both lifts of the bridge 35 units (the deck top) carrying the player (ACTOR_ATTACH id 1: eye 15 above the deck);
## the art's platform rides with the object while its abutment stays on the ground and the counterweights sink
## (lift_follow 0 / -1); the player then drives over the deck at that height (collision on) to the other lift, and
## entering zone 120 there brings both down with the player (eye 15 again). The zone events come from the
## runtime's own player zone test (player_zone_tick, run by each step; test_age_zones drives them in real play).
func _pont01_lift_check() -> void:
	var st: AgeState = Game.state()
	st.new_game()
	AgeScriptStats.of(st).reset()
	var m: AgeMain = load("res://games/age/scenes/age_main.tscn").instantiate()
	m.manual = true
	m.scripts_on = true
	add_child(m)
	m.build("M1_00")
	for i in 3:
		await get_tree().process_frame
	var rt: AgeLevelRuntime = m.scripts.runtime if m.scripts else null
	if rt == null:
		_check("M1_00 lifts: scripts runtime", false)
		m.queue_free()
		return
	var rec := {}
	for i in m.loader.zones.size():
		rec[int(m.loader.zones[i].id)] = i
	var a: WorldObj = m.loader.objects[91]
	var b: WorldObj = m.loader.objects[92]
	var me := m.player_obj()
	me.pos = Vector3(3310, -15, 3116)
	m.scripts._player_to(me)
	for t in 40:
		await rt.step()
		await get_tree().process_frame
	var art: Node3D = a.root.get_child(0)
	var abut := art.get_node("Detail/Abutment") as Node3D
	var cw := art.get_node("Detail/Counterweights") as Node3D
	var cab := art.get_node("Detail/Cables") as Node3D
	var rise := 35.0 / 16.0
	var up_ok := a.pos.y == -35.0 and b.pos.y == -35.0 and me.pos.y == -50.0 and not rt.riding and a.var_byte == 1 \
		and absf(m.player.global_position.y - rise) < 0.01
	var art_ok := absf(art.global_position.y - rise) < 0.01 and absf(abut.global_position.y - art.global_position.y + rise) < 0.01 \
		and absf(cw.global_position.y - (art.global_position.y - 2.0 * rise)) < 0.01 and cab.scale.y < 0.2
	_check("M1_00 lifts: zone 119 raises #91 and #92 35 units (%.0f, %.0f) carrying the player (eye %.0f units, ride over: %s); art platform up %.2f m, abutment on the ground, counterweights down, cables short (%.2f)" % [-a.pos.y, -b.pos.y, -me.pos.y, not rt.riding, art.global_position.y, cab.scale.y],
		up_ok and art_ok)
	# drive over the deck (fixed height, collision on) to the other lift
	var dt := get_physics_process_delta_time()
	m.player.rotation = Vector3.ZERO   # Godot -Z = original +z: towards #92
	for i in 400:   # the scene's player may drive slower than full speed (gameplay): drive until past the deck
		m.player.step(Vector2(0, -1), dt)
		if WorldLoader.to_original(m.player.global_position).z > 3280.0:
			break
	# measured at once: the next tick's zone test enters zone 120 and the lifts start down
	var over := WorldLoader.to_original(m.player.global_position)
	var cross_ok := over.z > 3275.0 and absf(m.player.global_position.y - rise) < 0.01
	for i in 2:
		await get_tree().process_frame
	for t in 40:
		await rt.step()
		await get_tree().process_frame
	_check("M1_00 lifts: driven over the deck at the deck's height to z %.0f, zone 120 brings both down with the player (lifts %.0f / %.0f, eye %.0f units, abutment still on the ground)" % [over.z, -a.pos.y, -b.pos.y, -me.pos.y],
		cross_ok and a.pos.y == 0.0 and b.pos.y == 0.0 and me.pos.y == -15.0 and not rt.riding
		and absf(abut.global_position.y - art.global_position.y) < 0.01 and absf(art.global_position.y) < 0.01)
	m.queue_free()
	await get_tree().process_frame


## Classic look: an AGE morph (WorldObj.set_morph_frame, e.g. EXPLOS01 -> EXPLOS02 of the op-28 morph) is drawn
## like the static models: the v5 mesh (palette index in UV) under the level's flat VGA palette material, each
## vertex in the VGA colour of its face's index, the same colour the unmorphed model gives that index (it used to
## be built as a GE v3 mesh: no UV, so the palette shader drew index 0, black).
func _classic_morph_check(host: AgeMain, index: int, dst: String) -> void:
	var wo: WorldObj = host.loader.objects[index]
	var plain := wo.model.build_mesh()
	var want := {}   # palette index -> colour in the unmorphed model's mesh
	if plain.get_surface_count() > 0:
		var pa := plain.surface_get_arrays(0)
		for k in (pa[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size():
			want[int(pa[Mesh.ARRAY_TEX_UV][k].x)] = pa[Mesh.ARRAY_COLOR][k]
	else:
		# EXPLOS01 is collapsed (every face degenerate, nothing drawn) until it morphs: its faces' indices then
		for fi in wo.model.faces.size():
			var c := wo.model.face_colors[fi]
			var base := c if Model3D.gradient_mode(c, wo.model.face_flags[fi]) == Model3D.Grad.FLAT else (c & 0xF0)
			want[base] = Model3D.vga_color(base)
	var old_mesh := wo.visual.mesh
	wo.morph_src = wo.model
	wo.morph_dst = Model3D.load_model(dst)
	wo.set_morph_frame(16)
	var mesh := wo.visual.mesh as ArrayMesh
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	if mesh and mesh.get_surface_count() > 0:
		var a := mesh.surface_get_arrays(0)
		if a[Mesh.ARRAY_TEX_UV] != null:
			uv = a[Mesh.ARRAY_TEX_UV]
			col = a[Mesh.ARRAY_COLOR]
	var same := 0
	var ok := not uv.is_empty() and uv.size() == col.size() and not want.is_empty()
	for k in uv.size():
		var c := int(uv[k].x)
		if want.has(c) and col[k].is_equal_approx(want[c]) and col[k].is_equal_approx(Model3D.vga_color(c)):
			same += 1
		else:
			ok = false
	_check("M1_00 classic look: the %s -> %s morph (frame 16) is the v5 mesh under the VGA palette material; %d vertices in their face index's colour of the unmorphed model (%d indices)" % [wo.model_name, dst, same, want.size()],
		ok and wo.visual.material_override == host.palette.material(false) and wo._morphed.version >= 5)
	wo.morph_src = null
	wo.morph_dst = null
	wo.visual.mesh = old_mesh
