// Explosion fireball core (scripts/fx/explosion.gd): a noise-displaced sphere of churning fire. Unshaded HDR
// colour from the temperature ramp; hot in the middle of the silhouette, cooler and broken at the rim, cooling
// with `age` (0..1 over the core's life). Per-instance age / seed (pooled instances share the material).
// Only object-space VERTEX is used in vertex() (no MODEL_MATRIX varyings, see README "Shader rule").
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled, unshaded;
#include "res://shaders/explosion_common.gdshaderinc"

instance uniform float age = 0.0;
instance uniform float seed = 0.0;

varying vec3 v_obj;

void vertex() {
	vec3 p = VERTEX;
	float n = ex_fbm3(p * 1.6 + vec3(seed * 13.0, -TIME * 1.6, seed * 7.0));
	float n2 = ex_noise3(p * 4.5 + vec3(0.0, -TIME * 2.5, seed * 3.0));
	VERTEX = p * (0.6 + 0.75 * n + 0.18 * n2);
	v_obj = p;
}

void fragment() {
	float n = ex_fbm3(v_obj * 3.4 + vec3(seed * 5.0, -TIME * 2.2, TIME * 0.4));
	float n2 = ex_fbm3(v_obj * 7.5 - vec3(0.0, TIME * 3.1, seed));
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float heat = (0.3 + 0.7 * facing) * (0.3 + 1.0 * n) * (1.12 - 1.35 * age) + (n2 - 0.5) * 0.3;
	heat = clamp(heat, 0.0, 1.0);
	ALBEDO = ex_heat(heat) * ex_glow(heat);
	// the rim and the cooling end break up into wisps
	float body = smoothstep(0.08, 0.55, facing) * clamp(0.55 + 0.9 * n, 0.0, 1.0);
	ALPHA = clamp(body * (1.0 - smoothstep(0.3, 1.0, age)), 0.0, 1.0);
}
