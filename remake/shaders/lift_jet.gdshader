// VOLANT lift thrusters (materials.gd "volant_lift", meshes built by models_props.gd volant()): additive glow in
// the visual language of the FORMEC01 hover field (hover_glow.gdshader). COLOR.a < 0.5 = halo card under an
// emitter (radial falloff from the UV centre), COLOR.a >= 0.5 = jet cone (UV.y = 0 at the nozzle, fades downwards,
// soft edges, heat-shimmer bands drifting down). COLOR.rgb scales glow_color. A slow soft throb plus a fast
// flicker, phase-shifted per instance. FX tint (fx_tint.gdshaderinc): the glow takes the tint colour.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/fx_tint.gdshaderinc"

uniform vec3 glow_color : source_color = vec3(1.0, 0.5, 0.22);
uniform float energy = 1.0;
uniform float pulse = 0.2;          // depth of the slow throb
uniform float pulse_speed = 2.4;
uniform float shimmer = 0.45;       // depth of the heat-shimmer bands in the cones

void fragment() {
	float t = TIME + dot(NODE_POSITION_WORLD, vec3(0.37, 0.0, 0.61));   // per-instance phase
	float throb = 1.0 - pulse + pulse * (0.5 + 0.5 * sin(t * pulse_speed));
	float a;
	if (COLOR.a < 0.5) {
		vec2 d = UV * 2.0 - 1.0;
		a = pow(clamp(1.0 - length(d), 0.0, 1.0), 2.2) * (0.9 + 0.1 * sin(t * 7.0));
	} else {
		float f = abs(dot(NORMAL, VIEW));
		float fall = 1.0 - UV.y;
		float s = sin(UV.y * 21.0 - t * 12.0 + 2.0 * sin(UV.x * 6.2832 * 3.0 + t * 1.7));
		a = fall * fall * (0.25 + 0.75 * f * f) * (1.0 - shimmer * 0.5 + shimmer * 0.5 * s)
			* (0.85 + 0.15 * sin(t * 23.0 + UV.y * 9.0));
	}
	vec3 hue = fx_tint.a > 0.0 ? mix(glow_color, fx_tint.rgb, fx_tint.a) : glow_color;
	ALBEDO = hue * COLOR.rgb * energy * a * throb;
}
