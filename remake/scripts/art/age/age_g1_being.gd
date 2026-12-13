extends SpriteBillboard
## Root script of an AGE sprite-model art replacement (group 1 of the AGE art pass: the Beings ALIEN, BONZE,
## BONZE2, BOSSU, BOSSU2, the creatures BOUYON, BOUYON2 and the sprite props BALISE, CACTUS; built by
## `scripts/art/age/age_g1_build.gd`). The original has no geometry for these, only pre-drawn distance frames.
##
##   <NAME> (Node3D, this script = a SpriteBillboard)   no mesh: no collision (as the original sprite)
##     Detail (Node3D)                                    the 3D remake: part MeshInstance3Ds named by role
##     Frame (Sprite3D, made at load, not saved)          the original frames (SpriteBillboard)
##
## Classic look (F2, `SpriteBillboard.classic`): exactly the SpriteBillboard (the original frame for the view
## depth, fixed screen size); the 3D model is hidden. Remake look: the 3D model, the billboard hidden.
## The scene stays a SpriteBillboard with its distance slots filled at instantiation (`art_model` setter), so the
## code and tests that treat sprite models as billboards keep working.
##
## Animation (remake look), from the gameplay (AgeGameplay.combat = AgeCombat, found on the host ancestor):
##   idle    breathing, looking around, part sway (always, scaled down while dead)
##   move    measured from the node's own motion (the host draws Beings / creatures between ticks)
##   windup  AgeCombat.anim_state(o) == the record's attack state (Being +0x20 / species +0x0B) = its 10-tick
##           wind-up before the hit-scan shot: arms raised / charge glow / lunge
##   hit     AgeCombat.npc_hit / creature_hit for this object: a recoil of ~0.45 s
##   death   the record's hp reaching 0: a collapse kept for good (the object stays where the scripts leave it)
## Parts animated by name (any may be missing): Body (breath), Head (look / nod), Jaw, ArmL / ArmR, Stalk<n>
## (eye stalks), Tent<n> (tentacles), Spin (slow turn, a hover ring), Charge (glow grown during the wind-up),
## Glow (dimmed at death), Hover (bob). Built facing -Z (the original's forward axis +z).

## The original model (sprite) name, e.g. "ALIEN"; setting it fills the billboard's slots (SpriteBillboard.create).
@export var art_model := "":
	set(v):
		art_model = v
		_fill()
## Size of the remake model relative to the frames: built for focal 200, scaled by 200 / focal (M1_01: 250),
## so it matches the billboard's world size in every level.
@export var build_focal := 200.0
## Idle style: 0 standing (sway), 1 floating (bob), 2 rooted (plants / props: only a slight sway).
@export var idle_style := 0

var detail: Node3D
var _rest := {}            # part node -> rest Transform3D
var _parts := {}           # role -> Array of nodes
var _t := 0.0
var _seed := 0.0
var _last_pos := Vector3.INF
var _speed := 0.0
var _move := 0.0           # smoothed 0..1
var _wind := 0.0           # smoothed 0..1
var _hit := 0.0            # 1 at the hit, decays
var _dead := 0.0           # 0..1 collapse progress
var _dead_on := false
var _combat: Object = null
var _obj: Object = null    # the WorldObj
var _looked := 0           # frames spent looking for the gameplay
var _focal_used := -1.0
## Preview override (art previews / screenshots): {"move": 0..1, "wind": 0..1, "hit": 0..1, "dead": 0..1, "t": s}.
var pose_override := {}


func _fill() -> void:
	if art_model == "" or not slots.is_empty():
		return
	var m := Model3D.load_model(art_model + ".3D")
	if m == null:
		return
	model_name = art_model.to_upper()
	draw_limit = int(m.sprite.get("draw_limit", -1))
	var info: Dictionary = SpriteBillboard._sprites().get(m.name.to_upper(), {})
	for f in info.get("frames", []):
		if not f is Dictionary or int(f.get("frame", -1)) < 0 or String(f.get("png", "")) == "":
			continue
		var sz: Array = f.get("size", [1, 1])
		slots.append({"dist": int(f.get("max_depth", 0)), "png": Game.data("sprites/" + String(f.png)),
			"size": Vector2(sz[0], sz[1])})
	if sprite == null:
		sprite = Sprite3D.new()
		sprite.name = "Frame"
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.shaded = false
		sprite.double_sided = true
		add_child(sprite)
	if not slots.is_empty():
		_set_slot(0)


func _ready() -> void:
	if sprite == null:
		_fill()
	if slots.is_empty():
		world_px = Model3D.unit_scale
		_apply_look()
	else:
		super._ready()
	detail = get_node_or_null("Detail") as Node3D
	_seed = fmod(absf(global_position.x * 0.731 + global_position.z * 0.377), 100.0) if is_inside_tree() else 0.0
	if detail:
		_collect(detail)
	_apply_look()


func _collect(n: Node) -> void:
	for c in n.get_children():
		if c is Node3D:
			_rest[c] = (c as Node3D).transform
			var role := String(c.get_meta("role", _role_of(String(c.name))))
			if role != "":
				if not _parts.has(role):
					_parts[role] = []
				_parts[role].append(c)
			_collect(c)


static func _role_of(n: String) -> String:
	for r in ["Body", "Head", "Jaw", "ArmL", "ArmR", "Stalk", "Tent", "Spin", "Charge", "Glow", "Hover", "LegL", "LegR"]:
		if n.begins_with(r):
			return r
	return ""


func _apply_look() -> void:
	super._apply_look()
	if sprite:
		if not classic:
			sprite.visible = false
	if detail:
		detail.visible = not classic


func _process(delta: float) -> void:
	super._process(delta)
	if classic or detail == null:
		return
	if SpriteBillboard.focal != _focal_used:
		_focal_used = SpriteBillboard.focal
		detail.scale = Vector3.ONE * clampf(build_focal / maxf(_focal_used, 1.0), 0.5, 2.0)
	_t += delta
	_track(delta)
	_animate()


# ------------------------------------------------------------------ gameplay state

func _find_combat() -> void:
	_looked += 1
	if _looked > 600 and _looked % 60 != 0:
		return
	var n := get_parent()
	var idx := -1
	while n:
		if idx < 0 and n.has_meta("obj_index"):
			idx = int(n.get_meta("obj_index"))
		var g = n.get("gameplay") if "gameplay" in n else null
		if g != null and g.get("combat") != null:
			_combat = g.combat
			break
		n = n.get_parent()
	if _combat == null or idx < 0:
		_combat = null
		return
	var w = _combat.get("world")
	if w and idx < w.objects.size():
		_obj = w.objects[idx]
	_combat.npc_hit.connect(_on_hit)
	_combat.creature_hit.connect(_on_hit)


func _on_hit(rec: Dictionary, _damage: int, _kind: int) -> void:
	if _obj and int(rec.get("obj_index", -1)) == int(_obj.index):
		_hit = 1.0


func _track(delta: float) -> void:
	var p := global_position
	if _last_pos != Vector3.INF and delta > 0.0:
		var v := Vector2(p.x - _last_pos.x, p.z - _last_pos.z).length() / delta
		_speed = lerpf(_speed, v, clampf(delta * 6.0, 0.0, 1.0))
	_last_pos = p
	var wind_on := false
	if pose_override.is_empty():
		if _combat == null:
			_find_combat()
		if _combat and _obj:
			var rec: Dictionary = _combat.npc_of(_obj.index)
			if rec.is_empty():
				rec = _combat.creature_of(_obj.index)
			if not rec.is_empty():
				if int(rec.get("hp", 1)) == 0:
					_dead_on = true
				# the wind-up = the attack frame the render hook picks (AgeCombat.anim_state), i.e. a running
				# fire delay of an armed record
				var st: int = _combat.anim_state(_obj)
				wind_on = st != 0 and int(rec.get("rt_fire_delay", 0)) != 0
		_move = lerpf(_move, clampf(_speed / 1.2, 0.0, 1.0), clampf(delta * 5.0, 0.0, 1.0))
		_wind = lerpf(_wind, 1.0 if wind_on else 0.0, clampf(delta * 8.0, 0.0, 1.0))
		_hit = maxf(0.0, _hit - delta / 0.45)
		if _dead_on:
			_dead = minf(1.0, _dead + delta / 1.1)
	else:
		_move = float(pose_override.get("move", 0.0))
		_wind = float(pose_override.get("wind", 0.0))
		_hit = float(pose_override.get("hit", 0.0))
		_dead = float(pose_override.get("dead", 0.0))
		_t = float(pose_override.get("t", _t))


# ------------------------------------------------------------------ pose

func _r(n: Node3D) -> Transform3D:
	return _rest.get(n, n.transform)


func _set_rot(n: Node3D, euler: Vector3, offset := Vector3.ZERO, scl := Vector3.ONE) -> void:
	var r := _r(n)
	n.transform = Transform3D(r.basis * Basis.from_euler(euler).scaled(scl), r.origin + offset)


func _animate() -> void:
	var t := _t + _seed
	var alive := 1.0 - _dead
	var idle := alive * (1.0 - 0.5 * _move)
	var ph := t * (4.5 if idle_style == 0 else 3.0)
	var hit_k := sin(clampf(_hit, 0.0, 1.0) * PI) # 0 -> 1 -> 0 over the recoil
	# whole body (Detail): bob, lean into the motion / the lunge, recoil, collapse
	var root_t := Transform3D.IDENTITY
	var bob := 0.0
	if idle_style == 1:
		bob = alive * (0.05 * sin(t * 1.6) + 0.02 * sin(t * 3.7))
	elif idle_style == 0:
		bob = alive * _move * 0.04 * absf(sin(ph))
	var lean := alive * (0.09 * _move + 0.16 * _wind) - 0.35 * hit_k * alive
	var roll := alive * (_move * 0.05 * sin(ph * 0.5) + (0.02 * sin(t * 0.9) if idle_style != 2 else 0.0))
	if idle_style == 2:
		lean = 0.04 * sin(t * 0.7) * alive - 0.2 * hit_k
		roll = 0.03 * sin(t * 0.53 + 1.0) * alive
	var sink := 0.0
	var fall := 0.0
	if _dead > 0.0:
		var d := ease(_dead, 0.6)
		fall = d * (1.35 if idle_style != 2 else 0.5)
		sink = -d * (0.35 if idle_style == 1 else 0.12)
	root_t = Transform3D(Basis.from_euler(Vector3(-lean, 0.0, roll + fall)), Vector3(0, bob + sink, 0.08 * hit_k * alive))
	var sc := detail.scale
	detail.transform = root_t.scaled_local(sc)
	# parts
	for n: Node3D in _parts.get("Body", []):
		var br := 1.0 + idle * 0.025 * sin(t * 1.9) + 0.05 * _wind * alive
		_set_rot(n, Vector3(0.05 * _wind, 0, 0), Vector3.ZERO, Vector3(1.0 + 0.4 * (br - 1.0), br, 1.0 + 0.4 * (br - 1.0)))
	for n: Node3D in _parts.get("Head", []):
		var look := idle * (0.35 * sin(t * 0.37) * sin(t * 0.17 + 1.3)) * (1.0 - _wind)
		var nod := idle * 0.06 * sin(t * 0.8) + alive * (0.12 * _wind - 0.25 * hit_k) + _dead * 0.5
		_set_rot(n, Vector3(-nod, look, 0.0))
	for n: Node3D in _parts.get("Jaw", []):
		var open := alive * (0.06 * (0.5 + 0.5 * sin(t * 0.83)) + 0.45 * _wind + 0.3 * hit_k) + 0.25 * _dead
		_set_rot(n, Vector3(open, 0, 0))
	for side in ["ArmL", "ArmR"]:
		var s := -1.0 if side == "ArmL" else 1.0
		for n: Node3D in _parts.get(side, []):
			var swing := alive * (_move * 0.45 * sin(ph + (PI if s > 0 else 0.0)) + idle * 0.05 * sin(t * 1.3 + s))
			var raise_ := alive * (_wind * 1.1 + hit_k * 0.5)
			_set_rot(n, Vector3(swing - raise_, 0.0, s * (0.08 * idle * sin(t * 0.9) + 0.35 * _wind * alive + 0.3 * _dead)))
	for side in ["LegL", "LegR"]:
		var s2 := -1.0 if side == "LegL" else 1.0
		for n: Node3D in _parts.get(side, []):
			_set_rot(n, Vector3(alive * _move * 0.5 * sin(ph + (PI if s2 > 0 else 0.0)), 0, 0))
	var i := 0
	for n: Node3D in _parts.get("Stalk", []):
		var a := float(i) * 1.7
		var sway := (0.25 * idle + 0.1) * alive
		var retract := 0.6 * hit_k + 0.9 * _dead
		_set_rot(n, Vector3(sway * sin(t * 1.4 + a) + retract * 0.6 - _wind * 0.35 * alive, 0.0, sway * cos(t * 1.1 + a * 1.3)),
			Vector3.ZERO, Vector3.ONE * (1.0 - 0.25 * retract))
		i += 1
	i = 0
	for n: Node3D in _parts.get("Tent", []):
		var a2 := float(i) * 2.3
		var w := alive * (0.18 + 0.35 * _move + 0.25 * _wind)
		_set_rot(n, Vector3(w * sin(t * (2.2 + 2.5 * _move) + a2) + 0.6 * _dead, 0.0, 0.5 * w * cos(t * 1.7 + a2)))
		i += 1
	for n: Node3D in _parts.get("Spin", []):
		_set_rot(n, Vector3(0.0, t * 0.6 * alive, 0.0))
	for n: Node3D in _parts.get("Charge", []):
		var c := alive * clampf(_wind, 0.0, 1.0)
		n.visible = c > 0.02
		_set_rot(n, Vector3.ZERO, Vector3.ZERO, Vector3.ONE * maxf(0.05, c * (1.0 + 0.15 * sin(t * 30.0))))
	for n: Node3D in _parts.get("Glow", []):
		n.visible = _dead < 0.6
	for n: Node3D in _parts.get("Hover", []):
		_set_rot(n, Vector3.ZERO, Vector3(0, alive * 0.03 * sin(t * 2.4), 0))
