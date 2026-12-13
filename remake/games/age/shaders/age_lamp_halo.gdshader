// AGE street lamps (AgeStreetLamps): the glow of a lit lantern in the haze: a camera-facing additive halo at the
// lens (bright core, wide soft scatter, a faint flare stretched sideways), growing a little with distance so the
// lamp lines read far down the roads, faded by the fog (fog_k ~ the Environment's density) and near the camera.
// One MultiMesh per chunk (a 1 x 1 quad); INSTANCE_CUSTOM as age_lamp.gdshader.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform;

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
uniform float lamp_on = 0.0;
uniform float energy = 1.5;
uniform float size = 2.6;          // halo diameter near (m)
uniform float fog_k = 0.004;       // per metre

varying vec3 lc;
varying float fade;

void vertex() {
	lc = INSTANCE_CUSTOM.rgb;
	vec3 c = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = length(c - CAMERA_POSITION_WORLD);
	float grow = 1.0 + d * 0.006;
	// face the camera; pulled 0.6 m toward it so the lantern housing does not cut the halo
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - c);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_cam));
	vec3 up = cross(to_cam, right);
	vec3 w = c + to_cam * 0.6 + (right * VERTEX.x + up * VERTEX.y) * size * grow;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	fade = exp(-d * fog_k) * smoothstep(2.0, 7.0, d) * (lamp_on > 0.001 ? 1.0 : 0.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r2 = dot(q, q);
	float core = exp(-r2 * 38.0);
	float glow = exp(-r2 * 7.0) * 0.4 + exp(-r2 * 2.2) * 0.08;
	float flare = exp(-q.y * q.y * 260.0) * exp(-q.x * q.x * 3.0) * 0.18;
	float s = lamp_state(lc, TIME);
	ALBEDO = lamp_color * energy * lamp_on * s * fade * (core + glow + flare);
}
