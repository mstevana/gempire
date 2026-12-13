class_name ExplosionFX
extends Node3D
## Remake explosion (user request 2026-10-03): the look of a mine blast and other explosions. The original only
## runs the blast's FX script on the object (the mine's HIT 98: FX 9 colour 6, FX 8 colour cycling, FX 11 shrink,
## FX 5 border flash, sound 13 EXPLO); that stays as it is (gameplay, timing, sound and the classic look
## unchanged). In the remake look this adds, at the blast:
##   - a flash: a short, bright omni light (then the fire's flickering glow);
##   - the fireball: a noise-displaced sphere of churning fire (shaders/explosion_core.gdshader) plus a burst of
##     billboarded flame puffs (explosion_fire.gdshader), coloured by temperature from a white-yellow core through
##     orange and red to soot as they cool;
##   - a shockwave: a ring of dust and heat racing out over the ground (explosion_ring.gdshader);
##   - sparks (additive streaks along their velocity, explosion_spark.gdshader) and debris chunks
##     (GPUParticles3D, bouncing on the ground);
##   - a smoke column: lit soot puffs rising, billowing and drifting with the wind for ~8 s
##     (explosion_smoke.gdshader), glowing from the fire inside at first;
##   - a scorch decal left on the ground for ~30 s (embers glowing for the first seconds) (ExplosionPool);
##   - a camera shake near the player (ExplosionPool.shake: h_offset and roll only; the picture's vertical shift
##     stays the original's hit freeze / bump jolt).
## `size` (metres) is the blast's reach: a mine's |dx|, |dz| < 50 units box (MINE_SIZE = 3.1 m); a grenade is
## smaller. Instances are pooled (ExplosionPool, built during the shader warm-up) and share their shaders /
## materials; ShaderWarmup renders one playing instance (warm_instance) at planet load so nothing compiles at
## the first blast. Hooks: CombatSystem.mine_test (every mine: player, NPC, animal), grenades (the player's
## grenade shot, NPC grenade projectiles hitting) and a shot world grenade (id 950, the mine's own script).

## A mine's blast reach: CombatSystem.MINE_RANGE (50 units) in metres.
const MINE_SIZE := 50.0 / 16.0
## A grenade burst (the original's grenade hits only its target: no reach; a smaller look).
const GRENADE_SIZE := 1.5
## Seconds until an instance is free again (the smoke's last puffs have faded).
const LIFE := 9.5
## Steady wind the smoke drifts with (m/s^2).
const WIND := Vector3(0.32, 0.0, 0.18)

const _CORE := preload("res://shaders/explosion_core.gdshader")
const _FIRE := preload("res://shaders/explosion_fire.gdshader")
const _SMOKE := preload("res://shaders/explosion_smoke.gdshader")
const _SPARK := preload("res://shaders/explosion_spark.gdshader")
const _RING := preload("res://shaders/explosion_ring.gdshader")

## Shared materials / meshes (one shader per part for every instance: nothing compiles per explosion).
static var _shared := {}
## Warm-up instances that have rendered (ShaderWarmup; tests).
static var warm_count := 0

var size := 1.0
var active := false
## The warm-up copy: plays at once, no shake, no decal.
var warm := false
var _t := 0.0
var _seed := 0.0
var _core: MeshInstance3D
var _ring: MeshInstance3D
var _light: OmniLight3D
var _fire: GPUParticles3D
var _smoke: GPUParticles3D
var _sparks: GPUParticles3D
var _debris: GPUParticles3D
var _floor: GPUParticlesCollisionBox3D


## Sets off an explosion of reach `size` metres at `at` (Godot space; the ground under it gets the ring and the
## scorch) under `host` (main.gd), after `delay` seconds. Nothing in the classic look (the original's own FX
## script is the whole look there). `obj` = the object that blows up (a mine): its model is hidden while its
## FX script's colour-cycling / shrinking look runs (it ends hidden). Returns the instance (null when delayed
## or not shown).
static func blast(host: Node, at: Vector3, size: float, delay := 0.0, obj: WorldObj = null) -> ExplosionFX:
	if host == null or not is_instance_valid(host) or not host.is_inside_tree() or host.get("classic_look") == true:
		return null
	var pool := ExplosionPool.of(host)
	if delay > 0.0:
		host.get_tree().create_timer(delay, false).timeout.connect(func() -> void:
			if is_instance_valid(pool) and host.get("classic_look") != true:
				pool.play(at, size, obj))
		return null
	return pool.play(at, size, obj)


## A playing instance for the shader warm-up (ShaderWarmup places it in its parked viewport).
static func warm_instance() -> ExplosionFX:
	var fx := ExplosionFX.new()
	fx.warm = true
	fx.name = "ExplosionWarm"
	return fx


func _init() -> void:
	_build()


func _ready() -> void:
	if warm:
		play(global_position, 0.6, global_position.y)
		var d := Decal.new()  # the scorch decal's textures in the decal atlas
		var tex := ExplosionPool.scorch_textures()
		d.texture_albedo = tex[0]
		d.texture_emission = tex[1]
		d.size = Vector3(1, 1, 1)
		add_child(d)


func _build() -> void:
	visible = false
	_core = MeshInstance3D.new()
	_core.mesh = _mesh("core")
	_core.material_override = _mat("core")
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)
	_ring = MeshInstance3D.new()
	_ring.mesh = _mesh("ring")
	_ring.material_override = _mat("ring")
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = 0.06
	add_child(_ring)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.72, 0.42)
	_light.shadow_enabled = false
	_light.light_specular = 0.4
	_light.omni_attenuation = 1.2
	add_child(_light)
	_floor = GPUParticlesCollisionBox3D.new()
	add_child(_floor)
	_fire = _particles("fire")
	_smoke = _particles("smoke")
	_sparks = _particles("sparks")
	_debris = _particles("debris")
	for p in [_smoke, _fire, _debris, _sparks]:
		add_child(p)


## Starts this instance at `at` (Godot space) with reach `s` metres; `ground` = the ground's height there.
func play(at: Vector3, s: float, ground := 0.0) -> void:
	size = s
	active = true
	_t = 0.0
	_seed = randf()
	global_position = at
	rotation.y = randf() * TAU
	visible = true
	# fireball centre a little above the ground; the burst goes up and out
	var lift := 0.35 * s
	_fire.position.y = lift
	_smoke.position.y = lift
	_sparks.position.y = 0.2 * s
	_debris.position.y = 0.15 * s
	_floor.size = Vector3(10.0 * s, 2.0, 10.0 * s)
	_floor.position.y = ground - at.y - 1.0 + 0.02  # its top on the ground
	_ring.position.y = ground - at.y + 0.06
	_light.omni_range = 7.0 * s
	_light.position.y = 0.8 * s
	_core.set_instance_shader_parameter("seed", _seed)
	_ring.set_instance_shader_parameter("seed", _seed)
	_configure(s)
	for p: GPUParticles3D in [_fire, _smoke, _sparks, _debris]:
		p.restart()
		p.emitting = true
	_step(0.0)


func stop() -> void:
	active = false
	visible = false
	for p: GPUParticles3D in [_fire, _smoke, _sparks, _debris]:
		p.emitting = false


func _process(delta: float) -> void:
	if active:
		_step(delta)


func _step(delta: float) -> void:
	_t += delta
	var s := size
	# core: grows fast (ease-out), rises a little and burns out over 0.8 s (the flame puffs carry on)
	var ca := _t / 0.8
	_core.visible = ca < 1.0
	if _core.visible:
		var g := 1.0 - pow(1.0 - minf(_t / 0.4, 1.0), 3.0)
		_core.scale = Vector3.ONE * s * (0.25 + 1.0 * g + 0.2 * ca)
		_core.position.y = s * (0.45 + 0.4 * ca)
		_core.set_instance_shader_parameter("age", ca)
	var ra := _t / 0.85
	_ring.visible = ra < 1.0
	if _ring.visible:
		_ring.scale = Vector3(1, 1, 1) * s * 2.6
		_ring.set_instance_shader_parameter("age", ra)
	# light: a white flash (~0.15 s) then the fire's flickering glow, gone by 1.4 s
	var flash := 14.0 * exp(-_t * 18.0)
	var glow := 3.5 * clampf(1.0 - _t / 1.4, 0.0, 1.0) * (0.8 + 0.4 * randf())
	_light.light_energy = flash + glow
	_light.light_color = Color(1.0, 0.92, 0.8).lerp(Color(1.0, 0.55, 0.25), clampf(_t * 6.0, 0.0, 1.0))
	_light.visible = _t < 1.4
	if _t > LIFE:
		stop()
		if warm:
			queue_free()
	elif warm and _t > 0.0:
		warm_count += 1


## Size-dependent particle parameters (each instance owns its process materials; same features, so they all
## share one particle shader).
func _configure(s: float) -> void:
	var pm := _fire.process_material as ParticleProcessMaterial
	pm.emission_sphere_radius = 0.45 * s
	pm.initial_velocity_min = 1.4 * s
	pm.initial_velocity_max = 3.2 * s
	pm.damping_min = 2.6 * s
	pm.damping_max = 3.8 * s
	pm.gravity = Vector3(0, 0.7 * s, 0)
	pm.scale_min = 0.9 * s
	pm.scale_max = 1.7 * s
	pm = _smoke.process_material as ParticleProcessMaterial
	pm.emission_sphere_radius = 0.35 * s
	pm.initial_velocity_min = 0.3 * s
	pm.initial_velocity_max = 0.7 * s
	pm.damping_min = 0.05 * s
	pm.damping_max = 0.1 * s
	pm.gravity = WIND + Vector3(0, 0.1 * s, 0)
	pm.scale_min = 1.1 * s
	pm.scale_max = 1.7 * s
	pm = _sparks.process_material as ParticleProcessMaterial
	pm.emission_sphere_radius = 0.2 * s
	pm.initial_velocity_min = 2.6 * s
	pm.initial_velocity_max = 6.0 * s
	pm.scale_min = 0.12 * sqrt(s)
	pm.scale_max = 0.35 * sqrt(s)
	pm = _debris.process_material as ParticleProcessMaterial
	pm.emission_sphere_radius = 0.25 * s
	pm.initial_velocity_min = 1.5 * s
	pm.initial_velocity_max = 3.2 * s
	pm.scale_min = 0.025 * s
	pm.scale_max = 0.05 * s
	var box := AABB(Vector3(-6, -2, -6) * s, Vector3(12, 16, 12) * s)
	for p: GPUParticles3D in [_fire, _smoke, _sparks, _debris]:
		p.visibility_aabb = box


func _particles(kind: String) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Explosion_" + kind
	p.one_shot = true
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.fixed_fps = 0  # real frame time: in step with the core / ring / light (and no catch-up cap)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.direction = Vector3(0, 1, 0)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	var q := QuadMesh.new()
	match kind:
		"fire":
			p.amount = 32
			p.lifetime = 1.8
			p.explosiveness = 0.92
			pm.spread = 75.0
			pm.lifetime_randomness = 0.35
			pm.angular_velocity_min = -40.0
			pm.angular_velocity_max = 40.0
			pm.scale_curve = _curve([Vector2(0, 0.45), Vector2(0.3, 1.0), Vector2(1, 1.3)])
			pm.color_ramp = _ramp([[0.0, 1.0], [0.55, 1.0], [1.0, 0.0]])
			q.material = _mat("fire")
		"smoke":
			# a one-shot system ends (and drops its particles) one lifetime after the start: puffs are emitted over
			# the first ~3.6 s (the column keeps being fed from the ground) and fade out by 60 % of their life, so
			# the last ones are gone by then
			p.amount = 72
			p.lifetime = 9.0
			p.explosiveness = 0.6
			pm.spread = 20.0
			pm.lifetime_randomness = 0.3
			pm.angular_velocity_min = -12.0
			pm.angular_velocity_max = 12.0
			pm.scale_curve = _curve([Vector2(0, 0.45), Vector2(0.2, 1.2), Vector2(0.6, 2.2), Vector2(1, 2.6)])
			pm.color_ramp = _ramp([[0.0, 0.0], [0.03, 0.95], [0.3, 0.8], [0.6, 0.0], [1.0, 0.0]])
			q.material = _mat("smoke")
		"sparks":
			p.amount = 80
			p.lifetime = 1.2
			p.explosiveness = 1.0
			p.collision_base_size = 0.02
			pm.spread = 85.0
			pm.lifetime_randomness = 0.5
			pm.gravity = Vector3(0, -9.8, 0)
			pm.damping_min = 0.5
			pm.damping_max = 1.5
			pm.particle_flag_align_y = true
			pm.angle_min = 0.0
			pm.angle_max = 0.0
			pm.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
			pm.collision_bounce = 0.35
			pm.collision_friction = 0.2
			pm.color_ramp = _ramp([[0.0, 1.0], [0.7, 0.8], [1.0, 0.0]])
			q.material = _mat("sparks")
		"debris":
			p.amount = 16
			p.lifetime = 2.2
			p.explosiveness = 1.0
			p.collision_base_size = 0.05
			pm.spread = 55.0
			pm.lifetime_randomness = 0.3
			pm.gravity = Vector3(0, -9.8, 0)
			pm.particle_flag_rotate_y = true
			pm.angular_velocity_min = -540.0
			pm.angular_velocity_max = 540.0
			pm.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
			pm.collision_bounce = 0.3
			pm.collision_friction = 0.8
			pm.collision_use_scale = true
			pm.scale_curve = _curve([Vector2(0, 1.0), Vector2(0.85, 1.0), Vector2(1, 0.0)])
	p.process_material = pm
	p.draw_pass_1 = _mesh("chunk") if kind == "debris" else q
	return p


static func _mat(kind: String) -> Material:
	if not _shared.has("mat_" + kind):
		var m: Material
		match kind:
			"debris":
				var sm := StandardMaterial3D.new()
				sm.albedo_color = Color(0.07, 0.06, 0.05)
				sm.roughness = 0.95
				m = sm
			_:
				var shm := ShaderMaterial.new()
				shm.shader = {"core": _CORE, "fire": _FIRE, "smoke": _SMOKE, "sparks": _SPARK, "ring": _RING}[kind]
				m = shm
		_shared["mat_" + kind] = m
	return _shared["mat_" + kind]


static func _mesh(kind: String) -> Mesh:
	if not _shared.has("mesh_" + kind):
		var mesh: Mesh
		match kind:
			"core":
				var sp := SphereMesh.new()
				sp.radius = 1.0
				sp.height = 2.0
				sp.radial_segments = 64
				sp.rings = 32
				mesh = sp
			"ring":
				var pl := PlaneMesh.new()
				pl.size = Vector2(2, 2)
				mesh = pl
			"chunk":
				var bx := BoxMesh.new()
				bx.size = Vector3(1.0, 0.6, 0.8)
				bx.material = _mat("debris")
				mesh = bx
		_shared["mesh_" + kind] = mesh
	return _shared["mesh_" + kind]


## Every shared material of the effect (the shader warm-up / tests).
static func materials() -> Array[Material]:
	var out: Array[Material] = []
	for k in ["core", "fire", "smoke", "sparks", "ring", "debris"]:
		out.append(_mat(k))
	return out


static func _curve(points: Array) -> CurveTexture:
	var c := Curve.new()
	c.max_value = 3.0
	for pt: Vector2 in points:
		c.add_point(pt)
	var ct := CurveTexture.new()
	ct.curve = c
	return ct


## A white colour ramp with alpha keys [[offset, alpha], ...].
static func _ramp(keys: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(keys.map(func(k: Array) -> float: return k[0]))
	g.colors = PackedColorArray(keys.map(func(k: Array) -> Color: return Color(1, 1, 1, k[1])))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt
