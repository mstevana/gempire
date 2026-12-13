extends Node3D
## Runtime script on the root of every AGE art scene of group 4 (games/age/art/<model>.tscn, built by
## scripts/art/age/age_g4_build.gd). art/README.md "AGE art (group 4)".
##
## Root = the original model: a MeshInstance3D whose mesh is the original blockout (= collision, the classic
## look's model; the AGE host puts its VGA palette material on it), or, for a sprite model (no geometry), a plain
## Node3D whose "Classic" child is the original's SpriteBillboard (created here). "Detail" holds the remake art.
##
## Look switch (F2): the AGE host calls `set_classic_look(on)` on the group "age_art" (age_main.gd
## set_classic_look); a root created later reads SpriteBillboard.classic (the host keeps it in step). Classic:
## the root's own mesh / the sprite billboard, Detail hidden. Remake: the art only.
##
## Door-art mode (op 28 morphs, e.g. PORCEL01 -> PORCEL02): WorldObj.set_morph_frame calls `set_morph(t, src,
## dst)`; parts with meta "morph" ({move, rot, scale: Vector3 at t = 1, span: Vector2}) are posed from their
## build pose. Root meta morph_pair = [SRC, DST], morph_rest = 0 | 1 (the DST scene starts at t = 1).
##
## Beings / creatures (root meta "being"): the Detail's "Rig" node and its parts (meta "role": head, arm_l,
## arm_r, leg_l, leg_r, gun, spin, glow, sway, hover, jaw, tail) play idle / move / attack (wind-up) / hit / death,
## following the gameplay: AgeCombat's record of the object (hp 0 = death, hp dropping = hit, rt_fire_delay != 0
## = the wind-up that AgeCombat.anim_state reports as the attack state, then the shot), and the root's own
## motion (move). `set_anim_state(name, t)` poses a state for previews (and stops following the gameplay).
##
## Lifts (root meta "lift": PONT01, the bridge lifts; the behaviour script moves the object up 35 units and down
## again): the root and Detail ride with the object; Detail parts with meta "lift_follow" f move f x the rise
## (0 = the static abutment, -1 = the counterweights), parts with meta "lift_cable" [length, k] are anchored cables
## hanging from their origin, stretched to length + k x rise. The rise is the object's height above its placement
## (WorldObj.init_pos, read through the host; the drawn height, so the parts follow the lift drawn between ticks);
## `set_lift(rise)` poses it for previews / shots.

const STATES := ["idle", "move", "attack", "hit", "death"]

var classic := false
var _detail: Node3D
var _classic_node: Node3D
var _remake_extras: Array = []
# morph rig
var _morph_parts: Array = []      # [node, base Transform3D, spec]
var _morph_t := -1.0
# being rig
var _rig: Node3D
var _rig_base := Transform3D.IDENTITY
var _parts: Array = []            # [node, base Transform3D, role, phase]
var _host = null
var _obj_index := -1
var _last_hp := -1
var _hit_t := 9.0
var _death_t := -1.0
var _fire_t := 9.0
var _last_delay := 0
var _last_pos := Vector3.ZERO
var _speed := 0.0
var _time := 0.0
var _forced := ""
var _forced_t := 0.0
var state := "idle"
var _seed := 0.0
# lift
var _lift_parts: Array = []       # [node, base Transform3D, follow, cable [length, k] or []]
var _lift_rise := 0.0
var _lift_forced := -1.0
var _lift_searched := false


func _ready() -> void:
	add_to_group("age_art")
	_detail = get_node_or_null("Detail")
	for c in get_children():
		if c != _detail and c.get_meta("remake_only", false):
			_remake_extras.append(c)
	if get_meta("sprite", false):
		var m := Model3D.load_model(String(get_meta("model", name)) + ".3D")
		if m and m.is_sprite():
			_classic_node = SpriteBillboard.create(m)
			_classic_node.name = "Classic"
			add_child(_classic_node)
	if get_meta("morph_pair", []).size() == 2 and _detail:
		_collect_morph(_detail)
		_pose_morph(float(get_meta("morph_rest", 0)))
	if get_meta("being", false) and _detail:
		_rig = _detail.get_node_or_null("Rig")
		if _rig:
			_rig_base = _rig.transform
			_collect_parts(_rig)
		_seed = float(hash(get_instance_id()) % 1000) * 0.0137
		_last_pos = global_position
	if get_meta("lift", false) and _detail:
		_collect_lift(_detail)
		_pose_lift(0.0, true)
		process_priority = 70   # after the host's drawing between ticks (AgeTickLerp, 60): the drawn rise
	set_process(get_meta("being", false) or not _lift_parts.is_empty())
	set_classic_look(SpriteBillboard.classic)


## F2: the original model (classic) or the remake art.
func set_classic_look(on: bool) -> void:
	classic = on
	var me: Object = self
	if me is VisualInstance3D:
		set("layers", 1 if on else 0)
		if on and get("material_override") == null and Model3D.vga_material != null:
			set("material_override", Model3D.vga_material)  # a host that did not set the palette material
	if _detail:
		_detail.visible = not on
	if _classic_node:
		_classic_node.visible = on
	for c in _remake_extras:
		c.visible = not on


# ------------------------------------------------------------------ door-art mode

func _collect_morph(n: Node) -> void:
	for c in n.get_children():
		if c is Node3D and c.has_meta("morph"):
			_morph_parts.append([c, c.transform, c.get_meta("morph")])
		_collect_morph(c)


func set_morph(t: float, src: String, _dst: String) -> void:
	var pair: Array = get_meta("morph_pair", [])
	if pair.size() == 2 and src.get_basename().to_upper() == String(pair[1]):
		t = 1.0 - t
	_pose_morph(t)


func _pose_morph(t: float) -> void:
	if is_equal_approx(t, _morph_t):
		return
	_morph_t = t
	for p in _morph_parts:
		var node: Node3D = p[0]
		var base: Transform3D = p[1]
		var spec: Dictionary = p[2]
		var span: Vector2 = spec.get("span", Vector2(0, 1))
		var u := clampf((t - span.x) / maxf(span.y - span.x, 0.0001), 0.0, 1.0)
		u = ease(u, float(spec.get("ease", -1.6)))
		var r: Vector3 = spec.get("rot", Vector3.ZERO) * u
		var s: Vector3 = Vector3.ONE.lerp(spec.get("scale", Vector3.ONE), u)
		var mv: Vector3 = spec.get("move", Vector3.ZERO) * u
		node.transform = Transform3D(base.basis * Basis.from_euler(r).scaled(s), base.origin + mv)
		if spec.has("hide_at"):
			node.visible = t < float(spec.hide_at)


# ------------------------------------------------------------------ lifts

func _collect_lift(n: Node) -> void:
	for c in n.get_children():
		if c is Node3D and (c.has_meta("lift_follow") or c.has_meta("lift_cable")):
			_lift_parts.append([c, c.transform, float(c.get_meta("lift_follow", 0.0)), c.get_meta("lift_cable", [])])
		_collect_lift(c)


## Previews / shots: the lift raised by `rise` metres (the root is not moved; < 0 = follow the object again).
func set_lift(rise: float) -> void:
	_lift_forced = rise
	if rise >= 0.0:
		_pose_lift(rise)


## The current rise (metres) the parts are posed for.
func lift_rise() -> float:
	return _lift_rise


## The object's rise above its placement (metres), from the host's WorldObj; 0 without a host.
func _object_rise() -> float:
	if _host == null and not _lift_searched:
		_lift_searched = true
		_find_host()
	if _host == null or not ("loader" in _host) or _host.loader == null:
		return 0.0
	var objs: Array = _host.loader.objects
	if _obj_index < 0 or _obj_index >= objs.size():
		return 0.0
	var wo: WorldObj = objs[_obj_index]
	if wo.root:
		# the drawn height (AgeTickLerp draws the lift between ticks; = -pos.y at a tick)
		return wo.root.position.y + wo.init_pos.y * Model3D.unit_scale
	return (wo.init_pos.y - wo.pos.y) * Model3D.unit_scale


func _pose_lift(r: float, force := false) -> void:
	if is_equal_approx(r, _lift_rise) and not force:
		return
	_lift_rise = r
	for p in _lift_parts:
		var node: Node3D = p[0]
		var base: Transform3D = p[1]
		var cab: Array = p[3]
		if cab.size() == 2:
			var s := maxf((float(cab[0]) + float(cab[1]) * r) / float(cab[0]), 0.001)
			node.transform = Transform3D(base.basis * Basis.from_scale(Vector3(1, s, 1)), base.origin - Vector3(0, r, 0))
		else:
			node.transform = Transform3D(base.basis, base.origin - Vector3(0, r * (1.0 - float(p[2])), 0))


# ------------------------------------------------------------------ Beings / creatures

func _collect_parts(n: Node) -> void:
	for c in n.get_children():
		if c is Node3D and c.has_meta("role"):
			_parts.append([c, c.transform, String(c.get_meta("role")), float(c.get_meta("phase", 0.0))])
		_collect_parts(c)


## Previews / screenshots: pose `s` (idle, move, attack, hit, death) at its phase t (0..1).
func set_anim_state(s: String, t := 0.4) -> void:
	_forced = s
	_forced_t = t
	_apply(s, t, t * 2.0)


func _find_host() -> void:
	var body := get_parent()
	if body == null or not body.has_meta("obj_index"):
		return
	_obj_index = int(body.get_meta("obj_index"))
	var n := body.get_parent()
	while n and not ("gameplay" in n):
		n = n.get_parent()
	_host = n


func _record() -> Dictionary:
	if _host == null:
		_find_host()
	if _host == null or _host.gameplay == null or _host.gameplay.combat == null:
		return {}
	var c: AgeCombat = _host.gameplay.combat
	var r := c.npc_of(_obj_index)
	if r.is_empty():
		r = c.creature_of(_obj_index)
	return r


func _process(delta: float) -> void:
	if not _lift_parts.is_empty() and _lift_forced < 0.0:
		_pose_lift(_object_rise())
	if classic or _rig == null or not is_visible_in_tree():
		return
	_time += delta
	if _forced != "":
		_apply(_forced, _forced_t, _time)
		return
	var p := global_position
	var v := (p - _last_pos).length() / maxf(delta, 0.001)
	_last_pos = p
	_speed = lerpf(_speed, minf(v, 8.0), clampf(delta * 6.0, 0.0, 1.0))
	var rec := _record()
	var s := "idle"
	var t := 0.0
	if not rec.is_empty():
		var hp := int(rec.get("hp", 1))
		if hp <= 0:
			if _death_t < 0.0:
				_death_t = 0.0 if _last_hp > 0 else 2.0   # killed now: play it; dead at load: lying
			_death_t += delta
			_apply("death", clampf(_death_t / 1.4, 0.0, 1.0), _time)
			_last_hp = hp
			return
		if _last_hp > 0 and hp < _last_hp:
			_hit_t = 0.0
		_last_hp = hp
		var delay := int(rec.get("rt_fire_delay", 0))
		if _last_delay != 0 and delay == 0:
			_fire_t = 0.0
		_last_delay = delay
		if delay != 0:
			s = "attack"
			t = clampf(1.0 - float(delay) / float(AgeCombat.WINDUP), 0.0, 1.0)
		if int(rec.get("rt_freeze", 0)) != 0:
			_hit_t = minf(_hit_t, 0.2)
	_hit_t += delta
	_fire_t += delta
	if _hit_t < 0.45:
		s = "hit"
		t = _hit_t / 0.45
	elif _fire_t < 0.25:
		s = "attack"
		t = 1.0 + _fire_t / 0.25   # 1..2: the shot's recoil
	elif s == "idle" and _speed > 0.25:
		s = "move"
		t = clampf(_speed / 2.0, 0.2, 1.0)
	_apply(s, t, _time)


## Poses the rig for state s at phase t (attack: 0..1 wind-up, 1..2 recoil; hit / death 0..1; move: amount).
func _apply(s: String, t: float, time: float) -> void:
	state = s
	if _rig == null:
		return
	var sc := float(get_meta("anim_scale", 1.0))
	var tt := time + _seed
	var rig := _rig_base
	var walk := 0.0
	var amt := 0.0
	match s:
		"idle":
			rig.origin.y += sin(tt * 1.7) * 0.012 * sc
			rig = rig.rotated_local(Vector3.FORWARD, sin(tt * 0.9) * 0.015)
		"move":
			amt = t
			walk = tt * (5.0 + 3.0 * t)
			rig.origin.y += absf(sin(walk)) * 0.025 * sc * t
			rig = rig.rotated_local(Vector3.RIGHT, -0.09 * t)
			rig = rig.rotated_local(Vector3.FORWARD, sin(walk * 0.5) * 0.04 * t)
		"attack":
			if t <= 1.0:
				rig = rig.rotated_local(Vector3.RIGHT, 0.06 * t)
				rig.origin.x += sin(tt * 40.0) * 0.004 * sc * t
			else:
				var k := 1.0 - (t - 1.0)
				rig = rig.rotated_local(Vector3.RIGHT, 0.14 * k)
				rig.origin.z += 0.05 * sc * k
		"hit":
			var k := sin(t * PI) * (1.0 - t * 0.5)
			rig = rig.rotated_local(Vector3.RIGHT, 0.22 * k)
			rig = rig.rotated_local(Vector3.FORWARD, sin(t * 30.0) * 0.08 * (1.0 - t))
			rig.origin.z += 0.08 * sc * k
		"death":
			var k := ease(t, 2.4)
			var axis: Vector3 = get_meta("death_axis", Vector3.FORWARD)
			rig = rig.rotated_local(axis, float(get_meta("death_angle", 1.45)) * k)
			rig.origin.y += (float(get_meta("death_drop", -0.15)) * sc) * k
	_rig.transform = rig
	for p in _parts:
		var node: Node3D = p[0]
		var base: Transform3D = p[1]
		var role: String = p[2]
		var ph: float = p[3]
		var x := base
		var dead := s == "death"
		match role:
			"head":
				if dead:
					x = x.rotated_local(Vector3.RIGHT, 0.5 * t)
				elif s == "attack" and t <= 1.0:
					x = x.rotated_local(Vector3.RIGHT, -0.12 * t)
				else:
					x = x.rotated_local(Vector3.UP, sin(tt * 0.6 + ph) * 0.35 + (sin(tt * 7.0) * 0.05 if s == "hit" else 0.0))
			"arm_l", "arm_r":
				var side := -1.0 if role == "arm_l" else 1.0
				if s == "move":
					x = x.rotated_local(Vector3.RIGHT, sin(walk + (0.0 if side < 0 else PI)) * 0.45 * amt)
				elif s == "attack":
					x = x.rotated_local(Vector3.RIGHT, -1.1 * minf(t, 1.0) + (0.25 * (t - 1.0) if t > 1.0 else 0.0))
				elif s == "hit":
					x = x.rotated_local(Vector3.FORWARD, side * 0.5 * sin(t * PI))
				elif dead:
					x = x.rotated_local(Vector3.FORWARD, side * 0.7 * t)
				else:
					x = x.rotated_local(Vector3.RIGHT, sin(tt * 1.2 + ph) * 0.06)
			"leg_l", "leg_r":
				var lside := 0.0 if role == "leg_l" else PI
				if s == "move":
					x = x.rotated_local(Vector3.RIGHT, sin(walk + lside) * 0.5 * amt)
				elif dead:
					x = x.rotated_local(Vector3.RIGHT, 0.6 * t * (1.0 if role == "leg_l" else -0.6))
			"gun":
				if s == "attack":
					if t <= 1.0:
						x = x.rotated_local(Vector3.RIGHT, -0.25 * t)
					else:
						x.origin += x.basis.z * 0.06 * sc * (1.0 - (t - 1.0))
				elif dead:
					x = x.rotated_local(Vector3.RIGHT, 0.6 * t)
				else:
					x = x.rotated_local(Vector3.UP, sin(tt * 0.5 + ph) * 0.25)
			"spin":
				var rate := 0.0 if dead else (2.0 + amt * 6.0 + (6.0 if s == "attack" else 0.0))
				node.set_meta("_spin", float(node.get_meta("_spin", 0.0)) + rate * get_process_delta_time())
				x = x.rotated_local(Vector3.UP, float(node.get_meta("_spin", 0.0)) + ph)
			"glow":
				var g := 1.0 + 0.08 * sin(tt * 3.0 + ph)
				if s == "attack":
					g = 1.0 + 0.9 * minf(t, 1.0) if t <= 1.0 else 1.6 - 0.6 * (t - 1.0)
				elif s == "hit":
					g = 1.0 + 0.5 * sin(t * 25.0)
				node.visible = not (dead and t > 0.3) and not (s == "hit" and fmod(t * 12.0, 2.0) > 1.6)
				x = Transform3D(base.basis.scaled(Vector3.ONE * g), base.origin)
			"sway":
				x = x.rotated_local(Vector3.FORWARD, sin(tt * (1.3 + amt * 3.0) + ph) * (0.12 + amt * 0.15))
			"tail":
				x = x.rotated_local(Vector3.UP, sin(tt * (1.5 + amt * 4.0) + ph) * (0.25 + amt * 0.2))
			"jaw":
				var o := 0.05 + 0.04 * sin(tt * 1.1)
				if s == "attack":
					o = 0.45 * minf(t, 1.0)
				elif s == "hit" or dead:
					o = 0.35
				x = x.rotated_local(Vector3.RIGHT, o)
			"hover":
				var hv := 1.0 + 0.1 * sin(tt * 9.0 + ph) + amt * 0.4
				if dead:
					hv = maxf(0.0, 1.0 - t * 2.0)
				node.visible = hv > 0.02
				x = Transform3D(base.basis.scaled(Vector3(1, maxf(hv, 0.01), 1)), base.origin)
			"leg_walk":
				# multi-legged creatures: legs paddle in alternate pairs
				if s == "move":
					x = x.rotated_local(Vector3.UP, sin(walk * 1.3 + ph) * 0.35 * amt)
				elif dead:
					x = x.rotated_local(Vector3.FORWARD, 0.6 * t * (1.0 if ph < PI else -1.0))
				else:
					x = x.rotated_local(Vector3.UP, sin(tt * 0.8 + ph) * 0.05)
		node.transform = x
