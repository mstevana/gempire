// Shot glows (scripts/fx/shot_fx.gd): additive, camera-facing HDR light sprites (the hot parts bloom through the
// environment glow). Mode (INSTANCE_CUSTOM.w integer part):
//   0 energy ball: white-hot core and a coloured, churning, pulsing halo (plasma, bolt heads, muzzle flashes);
//   1 sparkle: a four-ray glint that twinkles (frost crystals);
//   2 ember: a small hot dot cooling from yellow to deep red over its life;
//   3 shock ring: a thin bright ring expanding over its life (impact flash).
// COLOR.rgb = tint, COLOR.a = fade; INSTANCE_CUSTOM.z = energy.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, shadows_disabled, unshaded, fog_disabled, skip_vertex_transform;
#include "res://shaders/explosion_common.gdshaderinc"
#include "res://shaders/shot_common.gdshaderinc"

varying vec4 v_c;

void vertex() {
	v_c = INSTANCE_CUSTOM;
	VERTEX = shot_billboard(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INSTANCE_CUSTOM.x);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float mode = floor(v_c.w);
	float seed = fract(v_c.w);
	float age = v_c.y;
	vec3 col;
	if (mode < 0.5) {
		float core = exp(-r * r * 22.0);
		float n = ex_fbm2(c * 2.2 + vec2(TIME * 3.1 + seed * 17.0, -TIME * 2.3));
		float halo = exp(-r * r * 4.0) * (0.55 + 0.9 * n);
		float pulse = 0.8 + 0.2 * sin(TIME * 41.0 + seed * 60.0) + 0.1 * sin(TIME * 17.0 + seed * 9.0);
		col = COLOR.rgb * halo * pulse + mix(COLOR.rgb, vec3(1.0), 0.75) * core * 1.8;
	} else if (mode < 1.5) {
		float rays = max(exp(-abs(c.x) * 26.0) * exp(-abs(c.y) * 2.8), exp(-abs(c.y) * 26.0) * exp(-abs(c.x) * 2.8));
		float tw = 0.55 + 0.45 * sin(TIME * 23.0 + seed * 71.0);
		col = COLOR.rgb * (rays * tw + exp(-r * r * 9.0) * 0.5) + vec3(1.0) * exp(-r * r * 60.0);
	} else if (mode < 2.5) {
		float dot_ = exp(-r * r * 10.0);
		col = ex_heat(1.0 - age * 0.75) * dot_ * 1.6 * COLOR.rgb;
	} else {
		float rr = 0.25 + 0.7 * sqrt(age);
		float ring = exp(-pow((r - rr) * 9.0, 2.0)) * (1.0 - age);
		col = COLOR.rgb * (ring + exp(-r * r * 12.0) * (1.0 - age) * 0.8);
	}
	ALBEDO = col * v_c.z * COLOR.a * smoothstep(1.0, 0.75, r);
}
