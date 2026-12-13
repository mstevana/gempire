// Explosion fire puffs (scripts/fx/explosion.gd): billboarded particle quads of churning flame that cool
// from white-yellow through orange and red to soot over the particle's life (INSTANCE_CUSTOM.y), with soft
// edges against the ground (depth fade). Unshaded HDR (the hot parts bloom); particle COLOR.a fades it out.
// No depth write (no prepass), so the billboard's MODEL_MATRIX use in vertex() is safe.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, unshaded;
#include "res://shaders/explosion_common.gdshaderinc"

uniform float soft = 0.7;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;

varying float v_age;
varying float v_seed;

void vertex() {
	v_age = INSTANCE_CUSTOM.y;
	v_seed = float(INSTANCE_ID) * 0.173;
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
	vec2 q = UV * 2.4 + vec2(v_seed * 5.3, v_seed * 2.1);
	float warp = ex_fbm2(q * 1.7 + vec2(TIME * 0.35, -TIME * 0.5));
	float n = ex_fbm2(q + vec2(0.0, -TIME * 0.9) + warp * 0.9);
	float fine = ex_fbm2(q * 3.1 - vec2(TIME * 0.7, TIME * 1.3));
	float edge = 1.0 - smoothstep(0.2, 0.95, r + (n - 0.5) * 0.9 + (fine - 0.5) * 0.35);
	float dens = clamp(edge * (0.45 + n * 1.0), 0.0, 1.0);
	float heat = dens * (1.15 - v_age * 1.45) * (1.0 - r * 0.25) + (n - 0.5) * 0.25 + (fine - 0.5) * 0.15;
	heat = clamp(heat, 0.0, 1.0);
	ALBEDO = ex_heat(heat) * ex_glow(heat);
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 world = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	world.xyz /= world.w;
	float fade = clamp((VERTEX.z - world.z) / soft, 0.0, 1.0);
	ALPHA = clamp(smoothstep(0.22, 0.75, dens) * COLOR.a * fade, 0.0, 1.0);
}
