extends Node
## Checks of AGE art group 4 in the real levels (art/README.md "AGE art (group 4)"):
##   * every placed object of a group-4 model gets its art scene (no blockout / plain billboard left);
##   * F2: the classic look shows the original (polygon roots drawn, sprite frames shown) and hides the art,
##     and back;
##   * a Being turned towards the player (AgeCombat.turn_toward + search_heading) faces it with its art's -Z;
##   * the door-art rigs follow the morph (PORCEL01 / TUNNEL / PORTAIL1 at frame 31);
##   * the polygon Beings' rig follows the gameplay (hp 0 -> death, a running wind-up -> attack).
## Run: ./godot_bg.sh --headless --path . res://tests/age_art_g4_check.tscn --quit-after 20000 -- --game=age --sandbox

var fails := 0
var checks := 0


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL: ", what)


func _ready() -> void:
	await get_tree().process_frame
	(Game.state() as AgeState).new_game()
	var names: Dictionary = preload("res://scripts/art/age/age_g4_build.gd").catalog()
	for level in ["M1_00", "M1_01", "M2_00", "M4_00", "M4_01", "M2_09"]:
		var host := AgeMain.new()
		host.manual = true
		add_child(host)
		host.build(level)
		host.set_classic_look(false)
		if host.gameplay:
			host.gameplay.set_process(false)
		await get_tree().process_frame
		var arts := []
		for o in host.loader.objects:
			var n := o.model_name.get_basename()
			if not names.has(n) or o.root == null:
				continue
			var art: Node = o.root.get_child(0) if o.root.get_child_count() > 0 else null
			_check(art != null and art.get_meta("art_replacement", false), "%s %s #%d has its art scene" % [level, n, o.index])
			if art:
				arts.append([o, art])
		# F2 both ways
		host.set_classic_look(true)
		await get_tree().process_frame
		for p in arts:
			var art: Node = p[1]
			var det := art.get_node_or_null("Detail") as Node3D
			_check(det != null and not det.visible, "%s classic: %s art hidden" % [level, art.name])
			if art is VisualInstance3D:
				_check((art as VisualInstance3D).layers == 1, "%s classic: %s original drawn" % [level, art.name])
			elif art is SpriteBillboard:
				_check(not (art as SpriteBillboard).slots.is_empty(), "%s classic: %s has its frames" % [level, art.name])
		host.set_classic_look(false)
		await get_tree().process_frame
		for p in arts:
			var art: Node = p[1]
			var det := art.get_node_or_null("Detail") as Node3D
			_check(det != null and det.visible, "%s remake: %s art shown" % [level, art.name])
			if art is VisualInstance3D:
				_check((art as VisualInstance3D).layers == 0, "%s remake: %s original hidden" % [level, art.name])
		print("%s: %d group-4 objects with art" % [level, arts.size()])
		# facing: a Being turned to the player faces it with -Z
		var c: AgeCombat = host.gameplay.combat if host.gameplay else null
		if c:
			for p in arts:
				var o: WorldObj = p[0]
				if not c.is_being(o):
					continue
				var pp := c.player_pos()
				var target := c.search_heading(int(o.pos.x), int(o.pos.z), 0)
				for i in 40:
					AgeCombat.turn_toward(o, target)
				o.sync()
				var fwd := -(o.root.global_transform.basis.z)
				var to := WorldLoader.to_godot([pp.x, 0, pp.z]) - o.root.global_position
				to.y = 0
				fwd.y = 0
				_check(fwd.normalized().dot(to.normalized()) > 0.7, "%s %s #%d faces the player (dot %.2f)" % [level, o.model_name, o.index, fwd.normalized().dot(to.normalized())])
				break
		# door-art rigs
		for p in arts:
			var o: WorldObj = p[0]
			var art: Node = p[1]
			var pair: Array = art.get_meta("morph_pair", [])
			if pair.size() != 2 or o.model_name.get_basename() != String(pair[0]):
				continue
			o.morph_src = Model3D.load_model(String(pair[0]) + ".3D")
			o.morph_dst = Model3D.load_model(String(pair[1]) + ".3D")
			var parts := []
			for d in art.find_children("*", "Node3D", true, false):
				if d.has_meta("morph"):
					parts.append([d, (d as Node3D).transform])
			o.set_morph_frame(31)
			var moved := false
			for q in parts:
				moved = moved or not (q[0] as Node3D).transform.is_equal_approx(q[1])
			_check(moved, "%s %s #%d: rig follows the morph" % [level, o.model_name, o.index])
			o.set_morph_frame(0)
			for q in parts:
				_check((q[0] as Node3D).transform.is_equal_approx(q[1]), "%s %s: rig back at frame 0" % [level, o.model_name])
			break
		# polygon Beings' rig follows the gameplay
		if c:
			for p in arts:
				var o: WorldObj = p[0]
				var art: Node = p[1]
				if not art.get_meta("being", false):
					continue
				var rec := c.npc_of(o.index)
				if rec.is_empty() or int(rec.get("hp", 0)) <= 0:
					continue
				rec["rt_fire_delay"] = 5
				await get_tree().process_frame
				await get_tree().process_frame
				_check(String(art.get("state")) == "attack", "%s %s: wind-up -> attack (%s)" % [level, o.model_name, art.get("state")])
				rec["rt_fire_delay"] = 0
				var hp := int(rec.hp)
				rec["hp"] = 0
				for i in 4:
					await get_tree().process_frame
				_check(String(art.get("state")) == "death", "%s %s: hp 0 -> death (%s)" % [level, o.model_name, art.get("state")])
				rec["hp"] = hp
				break
		host.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	print("checks: %d, failures: %d" % [checks, fails])
	print("RESULT: %s" % ("PASS" if fails == 0 else "FAIL"))
	get_tree().quit(0 if fails == 0 else 1)
