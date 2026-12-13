// Shot smoke / gas / mist / dust puffs (scripts/fx/shot_fx.gd): billowing, lit, camera-facing puffs tinted by
// COLOR.rgb, alpha COLOR.a, soft against the scene (depth fade). Mode (INSTANCE_CUSTOM.w integer part):
//   0 smoke (missile exhaust, grenade trail, burnt wisps): billow shading, a little darker with age;
//   1 gas: a denser cloud with faintly glowing pockets (the gas launcher's yellow-green gas);
//   2 mist: thin, smooth, bright frost vapour with a cold glow;
//   3 dust: a quick, grainy ground puff.
// INSTANCE_CUSTOM.z = energy of the glowing parts. Alpha blended, no depth write.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled, skip_vertex_transform;
#include "res://shaders/explosion_common.gdshaderinc"
#include "res://shaders/shot_common.gdshaderinc"

uniform float soft = 0.4;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;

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
	float seed = fract(v_c.w) * 37.0;
	float age = v_c.y;
	vec2 q = UV * 2.0 + vec2(seed, seed * 0.37);
	float warp = ex_fbm2(q * 1.3 + vec2(TIME * 0.08, seed));
	float n = ex_fbm2(q + warp * 1.1 + vec2(0.0, -TIME * 0.25));
	float puff;
	vec3 alb = COLOR.rgb;
	vec3 em = vec3(0.0);
	if (mode < 0.5) {
		puff = smoothstep(1.0, 0.25, r + (n - 0.5) * 0.6) * smoothstep(0.15, 0.55, n);
		vec2 qs = q + warp * 1.1;
		float shade = 0.85 + 1.8 * (ex_fbm2(qs * 1.6 + vec2(0.0, 0.06)) - ex_fbm2(qs * 1.6 - vec2(0.0, 0.06)));
		alb *= clamp(shade, 0.5, 1.35) * (0.85 + 0.3 * n) * (1.0 - 0.25 * age);
	} else if (mode < 1.5) {
		puff = smoothstep(1.0, 0.15, r + (n - 0.5) * 0.7) * smoothstep(0.1, 0.5, n);
		float pocket = smoothstep(0.55, 0.85, ex_fbm2(q * 2.3 - vec2(TIME * 0.4, 0.0)));
		em = COLOR.rgb * pocket * v_c.z * (1.0 - age);
		alb *= 0.75 + 0.35 * n;
	} else if (mode < 2.5) {
		puff = smoothstep(1.0, 0.0, r + (n - 0.5) * 0.35) * (0.5 + 0.5 * n);
		em = COLOR.rgb * v_c.z * 0.25 * (1.0 - age);
	} else {
		float grain = ex_noise2(UV * 24.0 + seed);
		puff = smoothstep(1.0, 0.3, r + (n - 0.5) * 0.8) * smoothstep(0.2, 0.6, n) * (0.7 + 0.3 * grain);
		alb *= 0.8 + 0.3 * n;
	}
	ALBEDO = alb;
	EMISSION = em;
	ALPHA = clamp(puff * COLOR.a * shot_soft(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, soft), 0.0, 1.0);
}
