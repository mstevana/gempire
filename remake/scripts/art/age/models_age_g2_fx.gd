extends RefCounted
## AGE art pass, group 2: effect models. EXPLOS01 / EXPLOS02 (the scripted explosion, a morph from one to the
## other; root script age_g2_explos.gd) and FOND01 (M2_09's one-point marker, 19 m below the ground: a red marker
## lamp). The flak burst DCA1 and the countdown COMREB are sprite models: models_age_g2_beings.gd.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const K := preload("res://scripts/art/age/age_g2_kit.gd")
const Save := preload("res://scripts/art/age/age_g2_save.gd")

const MODELS := {
	"EXPLOS01": "explos01",
	"EXPLOS02": "explos02",
	"FOND01": "fond01",
}

const EXPLOS := "res://scripts/art/age/age_g2_explos.gd"


static func explos01(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _explos(k, rng, "EXPLOS01", 0.0)


static func explos02(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	return _explos(k, rng, "EXPLOS02", 1.0)


## The Detail is only a small scorch / ember core (the moving parts are its children): eight torn shards (the
## original's red triangles), a fireball (glow layers), a smoke cloud (dark puffs), plus a flash light.
static func _explos(k: MeshKit, rng: RandomNumberGenerator, model: String, fixed_t: float) -> Dictionary:
	k.push_tint(Color(1.0, 0.5, 0.15))
	k.sphere("glow", Vector3.ZERO, Vector3.ONE * 0.04, 3, 6)
	k.pop_tint()
	var extras := []
	for i in 8:
		var s := MeshKit.new()
		var r := rng.randf_range(0.12, 0.3)
		var pts := [Vector3(r, 0, 0), Vector3(-r * 0.6, r * 0.7, 0.03), Vector3(-r * 0.4, -r * 0.8, -0.02), Vector3(0.1 * r, 0.1 * r, r * 0.5)]
		var hot := Color(1.0, 0.75, 0.35) if i % 3 == 0 else Color(0.9, 0.25, 0.08)
		K.plate(s, "glow" if i % 2 == 0 else "soot", [pts[0], pts[1], pts[2]], 0.025, hot if i % 2 == 0 else Color(0.25, 0.1, 0.06))
		s.push_tint(Color(1.0, 0.45, 0.12))
		s.sphere("glow_soft", Vector3.ZERO, Vector3.ONE * r * 0.35, 3, 6)
		s.pop_tint()
		var mi := Save.child_mesh(s, model, "shard%d" % i, 0.0, false, false)
		mi.name = "Shard%d" % i
		extras.append(mi)
	var core := MeshKit.new()
	core.push_tint(Color(1.0, 0.85, 0.5))
	core.sphere("glow", Vector3.ZERO, Vector3.ONE * 0.35, 6, 12)
	core.pop_tint()
	core.push_tint(Color(1.0, 0.35, 0.06))
	core.sphere("glow_soft", Vector3.ZERO, Vector3.ONE * 0.6, 6, 12)
	core.pop_tint()
	var cm := Save.child_mesh(core, model, "core", 0.0, false, false)
	cm.name = "Core"
	extras.append(cm)
	var sm := MeshKit.new()
	for i in 12:
		var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 1), rng.randf_range(-1, 1)).normalized()
		sm.push_tint(Color(0.12, 0.11, 0.1).lerp(Color(0.3, 0.27, 0.24), rng.randf()))
		sm.sphere("matte", n * rng.randf_range(0.2, 0.5) + Vector3(0, 0.3, 0), Vector3.ONE * rng.randf_range(0.25, 0.4), 5, 8)
		sm.pop_tint()
	var smm := Save.child_mesh(sm, model, "smoke", 0.0, false, false)
	smm.name = "Smoke"
	extras.append(smm)
	var fl := OmniLight3D.new()
	fl.name = "Flash"
	fl.light_color = Color(1.0, 0.6, 0.3)
	fl.omni_range = 12.0
	fl.light_energy = 0.0
	fl.shadow_enabled = false
	return {"detail_extras": extras, "extras": [fl], "script": EXPLOS, "no_shadow": true, "lods": false,
		"metas": {"fixed_t": fixed_t}}


## FOND01: M2_09's single-point marker (one red point, 19 m under the ground: never seen in either look) as a small
## red marker lamp in a dented housing.
static func fond01(k: MeshKit, rng: RandomNumberGenerator) -> Dictionary:
	K.box(k, "grimy", Vector3(0, -0.05, 0), Vector3(0.12, 0.08, 0.12), Color(0.2, 0.2, 0.2), 0.01)
	K.sphere_tint(k, "glow_blink", Vector3(0, 0.02, 0), 0.05, Color(1.0, 0.12, 0.06))
	return {"no_shadow": true, "lods": false, "visibility_end": 120.0}
