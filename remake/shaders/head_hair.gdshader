// Talking-head hair: brows, lashes, beards, moustaches. Geometry = stacked shells or cards
// (scripts/art/heads_kit.gd). UV.x runs along the strands, UV.y across; COLOR.rgb = hair colour (linear),
// COLOR.a = shell height 0..1 (outer shells keep fewer, thinner strands; cards use 0).
// Strands: lanes across UV.y, each lane a row of tapered hairs of random length and phase along UV.x.
// Alpha-to-coverage (with MSAA) keeps them soft instead of aliased.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, alpha_to_coverage;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float density = 38.0;        // lanes per UV unit across
uniform float hair_len = 0.3;        // hair length in UV.x units
uniform float fill = 0.85;           // fraction of each lane covered by hair (vs gaps)
uniform float width = 0.52;          // strand width at the root, fraction of a lane
uniform float root_dark = 0.35;
uniform float shell_thin = 0.55;      // outer shells drop this fraction of the strands

varying float v_level;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	v_level = COLOR.a;
}

void fragment() {
	vec2 uv = UV;
	float lane = uv.y * density;
	float id = floor(lane);
	float f = fract(lane);
	float h = hash(vec2(id, 7.3));
	float h2 = hash(vec2(id, 1.9));
	float len = hair_len * (0.7 + 0.6 * h2);
	float sx = uv.x / len + h * 5.0;
	float strand_id = floor(sx);
	float seg = fract(sx);
	float h3 = hash(vec2(id, strand_id));
	// wave / lateral drift along the hair
	float cx = 0.5 + (h3 - 0.5) * 0.5 + (texture(noise_tex, vec2(uv.x * 0.5 + h, id * 0.021)).r - 0.5) * 0.5;
	float w = width * (1.0 - 0.75 * seg);
	float d = abs(f - cx);
	float a = 1.0 - smoothstep(w * 0.45, w, d);
	a *= step(seg, fill * (0.75 + 0.25 * h3));
	a *= step(v_level * shell_thin, h3 * 0.999);
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALPHA_ANTIALIASING_EDGE = 0.35;
	vec3 c = COLOR.rgb * mix(1.0 - root_dark, 1.0, clamp(v_level * 0.7 + seg * 0.5, 0.0, 1.0)) * (0.8 + 0.4 * h2);
	ALBEDO = c;
	ROUGHNESS = 0.5;
	SPECULAR = 0.35;
}
