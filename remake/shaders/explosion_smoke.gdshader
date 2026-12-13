// Explosion smoke (scripts/fx/explosion.gd): billowing, lit, camera-facing puffs of dark soot that lighten to
// ash grey as they age (INSTANCE_CUSTOM.y = particle life fraction); young puffs glow from the fire inside.
// Alpha blended, no depth write, soft against the ground (depth fade). Particle COLOR.a fades each puff.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled;
#include "res://shaders/explosion_common.gdshaderinc"

uniform float density = 0.85;
uniform float soft = 1.0;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;

varying float v_age;
varying float v_seed;

void vertex() {
	v_age = INSTANCE_CUSTOM.y;
	v_seed = float(INSTANCE_ID) * 0.291;
	mat4 bb = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float sc = length(MODEL_MATRIX[0].xyz);
	float ang = INSTANCE_CUSTOM.x;
	mat2 rot = mat2(vec2(cos(ang), -sin(ang)), vec2(sin(ang), cos(ang)));
	VERTEX.xy = rot * VERTEX.xy * sc;
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	vec2 q = UV * 2.2 + vec2(v_seed * 7.0, v_seed * 3.0);
	float warp = ex_fbm2(q * 1.3 + vec2(TIME * 0.05, v_seed));
	float n = ex_fbm2(q + warp * 1.1 + vec2(0.0, -TIME * 0.12));
	float puff = smoothstep(1.0, 0.2, r + (n - 0.5) * 0.5) * smoothstep(0.18, 0.6, n);
	// billow shading: the upper side of each lump catches the light
	vec2 qs = q + warp * 1.1;
	float shade = 0.8 + 2.0 * (ex_fbm2(qs * 1.6 + vec2(0.0, 0.06)) - ex_fbm2(qs * 1.6 - vec2(0.0, 0.06)));
	vec3 soot = mix(vec3(0.035, 0.032, 0.03), vec3(0.15, 0.145, 0.14), smoothstep(0.05, 0.6, v_age));
	ALBEDO = soot * clamp(shade, 0.45, 1.4) * (0.8 + 0.4 * n);
	float fire = (1.0 - smoothstep(0.0, 0.05, v_age)) * smoothstep(0.7, 0.0, r);
	EMISSION = ex_heat(0.5 + 0.3 * n) * fire * 1.5;
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 world = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	world.xyz /= world.w;
	float fade = clamp((VERTEX.z - world.z) / soft, 0.0, 1.0);
	ALPHA = clamp(puff * density * COLOR.a * fade, 0.0, 1.0);
}
