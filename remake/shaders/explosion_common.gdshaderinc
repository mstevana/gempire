// Shared helpers of the explosion shaders (scripts/fx/explosion.gd): value noise / fbm in 2D and 3D and the
// fire temperature ramp (white-yellow core -> orange -> deep red -> soot).

float ex_hash2(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float ex_noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(ex_hash2(i), ex_hash2(i + vec2(1.0, 0.0)), f.x),
		mix(ex_hash2(i + vec2(0.0, 1.0)), ex_hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

float ex_fbm2(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		v += a * ex_noise2(p);
		p = p * 2.03 + vec2(17.1, 9.7);
		a *= 0.5;
	}
	return v / 0.9375;
}

float ex_hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float ex_noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(ex_hash3(i), ex_hash3(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(ex_hash3(i + vec3(0.0, 1.0, 0.0)), ex_hash3(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(ex_hash3(i + vec3(0.0, 0.0, 1.0)), ex_hash3(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(ex_hash3(i + vec3(0.0, 1.0, 1.0)), ex_hash3(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

float ex_fbm3(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		v += a * ex_noise3(p);
		p = p * 2.01 + vec3(5.3, 1.7, 9.2);
		a *= 0.5;
	}
	return v / 0.9375;
}

// Fire colour by temperature t (0 = cold soot, 1 = white-hot), linear RGB, not yet scaled by brightness.
vec3 ex_heat(float t) {
	vec3 c = mix(vec3(0.035, 0.03, 0.028), vec3(0.42, 0.06, 0.015), smoothstep(0.05, 0.3, t));
	c = mix(c, vec3(1.0, 0.32, 0.04), smoothstep(0.25, 0.55, t));
	c = mix(c, vec3(1.0, 0.72, 0.25), smoothstep(0.5, 0.8, t));
	c = mix(c, vec3(1.0, 0.96, 0.82), smoothstep(0.8, 1.0, t));
	return c;
}

// Brightness that goes with temperature t (HDR: the hot parts bloom).
float ex_glow(float t) {
	return 0.25 + 4.0 * smoothstep(0.2, 1.0, t) * t;
}
