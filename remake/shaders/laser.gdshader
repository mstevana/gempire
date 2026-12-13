// Laser fence beam: additive, unshaded, flickering energy travelling along UV.x / object X.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

uniform vec3 beam_color : source_color = vec3(1.0);  // multiplied by vertex COLOR.rgb
uniform float energy = 4.0;
uniform float speed = 6.0;

varying vec3 v_pos;
void vertex() {
	v_pos = VERTEX;
}

void fragment() {
	// UV.y runs across the beam (0..1), core in the middle
	float d = abs(UV.y - 0.5) * 2.0;
	float core = exp(-d * d * 18.0);
	float halo = exp(-d * d * 3.0) * 0.35;
	float flow = 0.75 + 0.25 * sin(v_pos.x * 9.0 - TIME * speed) * sin(v_pos.x * 2.3 + TIME * speed * 0.37);
	float flick = 0.9 + 0.1 * sin(TIME * 37.0);
	vec3 c = beam_color * COLOR.rgb * (halo + core * 1.6) + vec3(1.0) * core * 0.6;
	ALBEDO = c * energy * flow * flick;
}
