// Explosion shockwave (scripts/fx/explosion.gd): a flat quad on the ground; a ring of dust and heat races out
// (ease-out) over `age` 0..1 and thins out, with a scorching glow inside early on. Lit dust + emissive heat,
// alpha blended, no depth write. Per-instance age / seed (pooled instances share the material).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
#include "res://shaders/explosion_common.gdshaderinc"

instance uniform float age = 0.0;
instance uniform float seed = 0.0;

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float a = atan(c.y, c.x);
	float t = clamp(age, 0.0, 1.0);
	float front = 1.0 - pow(1.0 - t, 3.0);
	float n = ex_fbm2(vec2(a * 2.6 + seed * 11.0, r * 5.0 - t * 3.0));
	float w = 0.05 + 0.16 * t;
	float band = exp(-pow((r - front * 0.92 + (n - 0.5) * 0.12) / w, 2.0));
	// dust trailing inside the front
	float trail = smoothstep(front * 0.92, front * 0.35, r) * (0.35 + 0.65 * n) * 0.45;
	float dust = (band * (0.6 + 0.6 * n) + trail) * pow(1.0 - t, 1.4);
	ALBEDO = mix(vec3(0.34, 0.29, 0.23), vec3(0.2, 0.17, 0.14), n);
	float hot = (1.0 - smoothstep(0.0, 0.35, t)) * (band + smoothstep(0.5, 0.0, r) * 0.6);
	EMISSION = ex_heat(0.6) * hot * 2.5;
	ALPHA = clamp(dust * 1.1 + hot * 0.4, 0.0, 1.0) * smoothstep(1.0, 0.96, r);
}
