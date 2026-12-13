// Player laser beams (scripts/fx/shot_fx.gd, weapon types 9, 10, 12, 13): an additive HDR beam from a gun at a
// bottom corner of the view to the point hit, drawn for the original's one frame (70 ms). UV.x runs along the beam
// (0 gun .. 1 target), UV.y across; COLOR.rgb = the glow colour, COLOR.a = intensity. A white-hot core inside a
// coloured glow, flickering, with energy pulses racing to the target; the glow blooms (environment glow). Like the
// original's lines it is not hidden by the scenery (depth test off; the target is the first thing hit anyway).
shader_type spatial;
render_mode blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, unshaded, fog_disabled;
#include "res://shaders/explosion_common.gdshaderinc"

uniform float energy = 5.0;

void fragment() {
	float d = abs(UV.y - 0.5) * 2.0;
	float core = exp(-d * d * 55.0);
	float glow = exp(-d * d * 5.5);
	float flick = 0.78 + 0.32 * ex_noise2(vec2(TIME * 75.0, 3.1));
	float pulse = 0.82 + 0.18 * sin(UV.x * 70.0 - TIME * 260.0);
	float n = ex_noise2(vec2(UV.x * 30.0 - TIME * 120.0, UV.y * 4.0));
	float ends = smoothstep(0.0, 0.02, UV.x) * (0.75 + 0.25 * smoothstep(0.7, 1.0, UV.x));
	vec3 c = COLOR.rgb * glow * (0.55 + 0.45 * n) + mix(COLOR.rgb, vec3(1.0), 0.8) * core * 2.2;
	ALBEDO = c * energy * flick * pulse * ends * COLOR.a;
}
