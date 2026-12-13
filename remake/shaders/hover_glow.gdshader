// FORMEC01 hover field: additive glow. COLOR.a < 0.5 = ground pool (radial falloff from the UV centre),
// COLOR.a >= 0.5 = emitter jet cone (UV.y = 0 at the nozzle, fades downwards, soft edges).
// COLOR.rgb tints glow_color. Flickers with TIME, phase-shifted per instance.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 glow_color : source_color = vec3(0.35, 0.8, 1.0);
uniform float energy = 1.0;

void fragment() {
	float t = TIME + dot(NODE_POSITION_WORLD, vec3(0.37, 0.0, 0.61));   // per-instance phase (fragment only)
	float a;
	if (COLOR.a < 0.5) {
		vec2 d = UV * 2.0 - 1.0;
		a = pow(clamp(1.0 - length(d), 0.0, 1.0), 2.0) * (0.85 + 0.15 * sin(t * 6.0));
	} else {
		float f = abs(dot(NORMAL, VIEW));
		float fall = (1.0 - UV.y);
		a = fall * fall * f * f * (0.75 + 0.25 * sin(t * 23.0 + UV.y * 11.0));
	}
	ALBEDO = glow_color * COLOR.rgb * energy * a;
}
