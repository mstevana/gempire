// FORMEC01 signal lights (beacons, light bars) with per-instance colours and flash patterns.
// Vertex COLOR.rgb are channel weights: r -> signal_a, g -> signal_b, b -> plain white.
// flash: 0 = steady, 1 = alternating strobe (a / b, police), 2 = rotating sweep (customs beacon),
// 3 = slow breathing pulse (military beacon). Set up by scripts/art/formec_pod.gd.
shader_type spatial;
render_mode blend_mix, cull_back, unshaded, shadows_disabled;
#include "res://shaders/fx_tint.gdshaderinc"

uniform float energy = 4.0;
instance uniform vec3 signal_a : source_color, instance_index(3) = vec3(1.0, 0.25, 0.1);
instance uniform vec3 signal_b : source_color, instance_index(4) = vec3(0.15, 0.35, 1.0);
instance uniform float flash : instance_index(5) = 0.0;

varying vec3 v_obj;

// The per-instance phase is computed in fragment(), not as a vertex() varying (depth-prepass mismatch rule,
// art/README.md "leopard blotches").
void vertex() {
	v_obj = VERTEX;
}

void fragment() {
	float t = TIME + dot(NODE_POSITION_WORLD, vec3(0.73, 0.0, 1.37));
	float fa = 1.0;
	float fb = 1.0;
	if (flash > 0.5 && flash < 1.5) {
		float ph = fract(t * 1.3);
		float strobe = step(0.5, fract(t * 10.4));
		fa = ph < 0.5 ? 0.35 + 0.65 * strobe : 0.12;
		fb = ph >= 0.5 ? 0.35 + 0.65 * strobe : 0.12;
	} else if (flash > 1.5 && flash < 2.5) {
		float sweep = 0.5 + 0.5 * sin(t * 7.0 - v_obj.x * 14.0);
		fa = 0.18 + 0.82 * pow(sweep, 6.0);
		fb = fa;
	} else if (flash > 2.5) {
		fa = 0.45 + 0.55 * (0.5 + 0.5 * sin(t * 2.2));
		fb = fa;
	}
	float rim = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.5);
	ALBEDO = fx_light((signal_a * COLOR.r * fa + signal_b * COLOR.g * fb + vec3(COLOR.b)) * energy * (0.65 + 0.35 * rim));
}
