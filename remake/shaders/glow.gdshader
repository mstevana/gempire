// Emissive lamps, status LEDs, energy cores. COLOR.rgb = light colour (linear). Gentle pulse.
shader_type spatial;
render_mode blend_mix, cull_back, unshaded;
#include "res://shaders/fx_tint.gdshaderinc"

uniform float energy = 3.0;
uniform float pulse = 0.15;
uniform float pulse_speed = 2.0;

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float p = 1.0 + pulse * sin(TIME * pulse_speed + dot(wp, vec3(1.3, 0.7, 2.1)));
	float rim = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.6);
	ALBEDO = fx_light(COLOR.rgb * energy * p * (0.6 + 0.4 * rim));
}
