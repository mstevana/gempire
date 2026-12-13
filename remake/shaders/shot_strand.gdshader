// Web strands (scripts/fx/shot_fx.gd): thin, slightly wavy silk threads along an axial quad (see shot_streak),
// alpha blended, with small glue beads; COLOR.rgb = silk colour, COLOR.a = fade.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, unshaded, skip_vertex_transform;
#include "res://shaders/explosion_common.gdshaderinc"
#include "res://shaders/shot_common.gdshaderinc"

varying vec4 v_c;

void vertex() {
	v_c = INSTANCE_CUSTOM;
	VERTEX = shot_axial(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float seed = fract(v_c.w) * 41.0;
	float along = 1.0 - UV.y;
	float wave = sin(along * 9.0 + seed + TIME * 6.0) * 0.12 * sin(along * 3.14159);
	float d = abs(UV.x - 0.5 - wave) * 2.0;
	float line = exp(-d * d * 220.0);
	float bead = step(0.82, ex_noise2(vec2(along * 40.0, seed)));
	float beads = 0.75 + 0.25 * bead;
	float blob = exp(-d * d * 40.0) * bead * 0.6;
	ALBEDO = COLOR.rgb * (0.8 + 0.4 * beads);
	ALPHA = clamp((line * beads + blob) * COLOR.a * smoothstep(0.0, 0.08, along) * smoothstep(1.0, 0.92, along), 0.0, 1.0);
}
