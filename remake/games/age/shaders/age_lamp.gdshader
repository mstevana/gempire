// AGE street lamps (AgeStreetLamps): the lantern's lens (dirty amber glass; lit from dusk, sodium amber) on the
// lamp MultiMeshes. INSTANCE_CUSTOM: r = brightness (0 = a dead lamp), g = 1 for a failing (flickering) lamp,
// b = a per-lamp seed. lamp_state() is repeated in age_lamp_halo.gdshader (keep both in step).
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// AGE street lamps: a lamp's light (0..~1.1) from its INSTANCE_CUSTOM (r brightness, 0 = dead; g = 1 failing;
// b seed) and the time. A failing sodium lamp: mostly lit with a buzz, dropping out in short irregular bursts,
// and now and then off for a second or two. Keep AgeStreetLamps.lamp_state() (the real lights) and the other lamp shader in step.
float lamp_hash(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453);
}

float lamp_state(vec3 c, float t) {
	float s = c.r;
	if (c.g > 0.5) {
		float tt = t + c.b * 97.0;
		float burst = step(0.62, lamp_hash(floor(tt * 0.7)));          // a bad spell (~38 % of the time)
		float drop = step(0.45, lamp_hash(floor(tt * 13.0) + c.b * 17.0)); // fast dropouts inside it
		float off = step(0.9, lamp_hash(floor(tt * 0.35) + 5.0));       // fully off now and then
		float buzz = 0.9 + 0.1 * sin(tt * 120.0);
		s *= mix(buzz, mix(0.12, 1.0, drop), burst) * (1.0 - off * 0.88);
	}
	return s;
}

uniform vec3 lamp_color : source_color = vec3(1.0, 0.62, 0.28);
uniform float lamp_on = 0.0;       // 0 day .. 1 night (AgeStreetLamps.grade)
uniform float energy = 7.0;

varying vec3 lc;

void vertex() {
	lc = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	float s = lamp_state(lc, TIME);
	// grimy glass: darker at the rim, a dust film; the tube's hot core in the middle (COLOR.a = core weight)
	vec3 glass = vec3(0.32, 0.22, 0.12) * COLOR.rgb;
	ALBEDO = glass;
	ROUGHNESS = 0.35;
	SPECULAR = 0.5;
	float core = mix(0.55, 1.0, COLOR.a);
	EMISSION = lamp_color * energy * lamp_on * s * core;
}
