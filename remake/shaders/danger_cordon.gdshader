// Danger cordon: a worn red-and-transparent hazard-stripe band painted on the ground around a restricted zone
// (scripts/art/danger_cordon.gd): red diagonal stripes and red edge lines, the ground shows through between
// the stripes. UV.x = metres along the perimeter, UV.y = 0..1 across the band.
// Alpha blended; the material's render_priority (set by the script) draws it before the other transparent
// things (lasers, glows), which all stand above the ground, so it never covers them. No depth write.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 red : source_color = vec3(0.8, 0.035, 0.025);
uniform float paint_alpha = 0.95;    // opacity of the red paint
uniform float glow = 0.18;           // faint self-lit share (reflective road paint): keeps it red in shadow and on red soil
uniform float far_alpha = 0.55;      // far away the stripes average out to a semi-transparent red band
uniform float period = 1.1;          // metres per red + clear pair, measured along the band
uniform float band_width = 0.7;      // metres (set by the script; stripes run at 45 degrees)
uniform float edge = 0.12;           // solid red edge lines, fraction of the band width
uniform float wear = 0.24;           // chipped paint amount
uniform float fade_distance = 45.0;  // wear / grime detail fades out beyond this
uniform float view_pull = 0.9985;    // draws the band a hair nearer the camera (no z-fight with the ground)

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Position only: a uniform scale of the view-space position keeps the pixel where it is and moves its
// depth a little toward the camera (0.15 % of the distance).
void vertex() {
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vp.xyz *= view_pull;
	POSITION = PROJECTION_MATRIX * vp;
}

void fragment() {
	vec3 w_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float dist = length(CAMERA_POSITION_WORLD - w_pos);
	float fine_w = 1.0 - smoothstep(fade_distance * 0.5, fade_distance, dist);

	// diagonal stripes, antialiased (the band is seen at grazing angles)
	float s = (UV.x + UV.y * band_width) / period;
	float fw = max(fwidth(s), 1e-4);
	float tri = abs(fract(s) - 0.5) * 2.0;            // 0 at the middle of a clear stripe, 1 at a red one
	float is_red = smoothstep(0.5 - fw, 0.5 + fw, tri);
	// far away the stripes average out: a semi-transparent red band, still readable
	is_red = mix(is_red, far_alpha / paint_alpha, smoothstep(0.35, 0.9, fw));
	float fv = max(fwidth(UV.y), 1e-4);
	float edges = 1.0 - smoothstep(edge - fv, edge + fv, UV.y) * (1.0 - smoothstep(1.0 - edge - fv, 1.0 - edge + fv, UV.y));
	is_red = max(is_red, edges);

	// weathering: chipped paint shows the soil (antialiased), grime and scuffs darken the red
	float n1 = vnoise(w_pos.xz * 3.1);
	float n2 = vnoise(w_pos.xz * 17.0 + 7.3);
	float chip = n1 * 0.65 + n2 * 0.35;
	float ragged = (hash(floor(w_pos.xz * 40.0)) - 0.5) * 0.08 * fine_w;
	float c = chip + ragged - wear * fine_w * (0.7 + 0.6 * vnoise(w_pos.xz * 0.4));
	float fc = max(fwidth(chip), 1e-4);
	float paint = smoothstep(-fc, fc, c);
	float grime = vnoise(w_pos.xz * 0.9 + 3.1);
	vec3 col = red * mix(1.0, 0.72 + 0.28 * n2, fine_w);
	col *= 0.86 + 0.14 * grime;

	ALBEDO = col;
	EMISSION = col * glow;
	ALPHA = clamp(is_red * paint * paint_alpha, 0.0, 1.0);
	ROUGHNESS = mix(0.55, 0.85, grime * 0.6 + n2 * 0.4 * fine_w);
	SPECULAR = 0.4;
}
