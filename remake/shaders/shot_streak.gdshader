// Shot streaks (scripts/fx/shot_fx.gd): additive HDR quads stretched along an axis (MODEL_MATRIX[1], tail at
// y -0.5, head at +0.5), turned about it to face the camera. Mode (INSTANCE_CUSTOM.w integer part):
//   0 tracer / spark: a thin hot line, brightest at the head, fading to the tail (needle tracers, turret bolts,
//     impact sparks and ice shards);
//   1 arc: a crackling lightning arc between the ends, re-forming ~24 times a second (stunner charges, impacts).
// COLOR.rgb = tint, COLOR.a = fade, INSTANCE_CUSTOM.z = energy.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, shadows_disabled, unshaded, fog_disabled, skip_vertex_transform;
#include "res://shaders/explosion_common.gdshaderinc"
#include "res://shaders/shot_common.gdshaderinc"

varying vec4 v_c;

void vertex() {
	v_c = INSTANCE_CUSTOM;
	VERTEX = shot_axial(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float mode = floor(v_c.w);
	float seed = fract(v_c.w) * 53.0;
	float along = 1.0 - UV.y;   // 0 tail .. 1 head
	vec3 col;
	if (mode < 0.5) {
		float d = abs(UV.x * 2.0 - 1.0);
		float line = exp(-d * d * 14.0);
		float hot = exp(-d * d * 60.0);
		float fade = smoothstep(0.0, 0.85, along) * smoothstep(1.0, 0.94, along);
		col = (COLOR.rgb * line + vec3(1.0) * hot * 0.6) * fade;
	} else {
		float frame = floor(TIME * 24.0 + seed);
		float off = (ex_fbm2(vec2(along * 4.0, seed + frame * 3.7)) - 0.5) * 0.75
			+ (ex_noise2(vec2(along * 19.0, seed * 2.0 + frame)) - 0.5) * 0.22;
		off *= sin(along * 3.14159);
		float d = abs(UV.x - 0.5 - off) * 2.0;
		float core = exp(-d * d * 900.0);
		float glow = exp(-d * d * 45.0) * 0.45;
		float flick = step(0.25, ex_hash2(vec2(frame, seed)));
		col = (vec3(1.0) * core + COLOR.rgb * (glow + core)) * (0.35 + 0.65 * flick);
	}
	ALBEDO = col * v_c.z * COLOR.a;
}
