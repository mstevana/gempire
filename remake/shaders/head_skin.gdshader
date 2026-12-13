// Talking-head skin (scripts/art/heads_kit.gd). Vertex COLOR.rgb = painted skin (linear: flush, lips,
// stubble, creases), COLOR.a = shine (T-zone, lips). UV / UV2.x = the vertex's REST position, so pores
// and freckles stay glued to the skin while blend shapes move it. Custom light: wrapped diffuse with a
// red scatter band at the terminator (cheap subsurface look), GGX-ish specular, a soft peach-fuzz sheen.
// Alien skin (per head material, masked by UV2.y = pattern mask painted by the kit): `scales` (3D Voronoi
// cells in rest space: dark creases + a bump), `spots` (random pigment spots), `stripes` (bands around the
// head, weaker on the face front). All three follow the rest position, so they stick to the skin.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float pore_scale = 55.0;      // tiles per metre (rest space)
uniform float pore_normal = 0.35;
uniform float blotch_amount = 0.09;   // large mottling / freckles
uniform float roughness_dry = 0.62;
uniform float roughness_wet = 0.3;
uniform float wrap = 0.45;
uniform vec3 scatter_color : source_color = vec3(0.85, 0.22, 0.12);
uniform float scatter_amount = 0.55;
uniform float sheen = 0.12;
uniform float spec_amount = 0.35;
uniform vec3 tint : source_color = vec3(1.0);
uniform float scales = 0.0;            // 0..1
uniform float scale_size = 260.0;      // cells per metre
uniform float scale_bump = 0.5;
uniform vec3 scale_color : source_color = vec3(0.5);   // colour multiplier in the creases
uniform float spots = 0.0;             // 0..1
uniform float spot_size = 140.0;       // cells per metre
uniform float spot_density = 0.35;     // fraction of cells with a spot
uniform vec3 spot_color : source_color = vec3(0.3, 0.25, 0.2);
uniform float stripes = 0.0;
uniform float stripe_freq = 7.0;       // bands around the head
uniform float stripe_front = 0.3;      // stripe strength on the face front
uniform vec3 stripe_color : source_color = vec3(0.3, 0.22, 0.15);

varying vec3 v_rest;
varying vec3 v_rest_n;
varying float v_mask;

void vertex() {
	v_rest = vec3(UV.x, UV.y, UV2.x);
	v_rest_n = NORMAL;
	v_mask = UV2.y;
}

vec4 tri4(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z;
}

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

// x = F1, y = F2 - F1 (crease), z = cell id hash
vec3 voronoi(vec3 p) {
	vec3 b = floor(p);
	vec3 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int k = -1; k <= 1; k++)
	for (int j = -1; j <= 1; j++)
	for (int i = -1; i <= 1; i++) {
		vec3 g = vec3(float(i), float(j), float(k));
		vec3 h = hash3(b + g);
		vec3 d = g + h * 0.85 - f;
		float dd = dot(d, d);
		if (dd < d1) { d2 = d1; d1 = dd; id = h.x; }
		else if (dd < d2) { d2 = dd; }
	}
	d1 = sqrt(d1);
	d2 = sqrt(d2);
	return vec3(d1, d2 - d1, id);
}

void fragment() {
	vec3 n = normalize(v_rest_n);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = v_rest * pore_scale;
	vec4 nz = tri4(noise_tex, p, w);
	vec4 nz2 = tri4(noise_tex, v_rest * pore_scale * 0.13 + 3.1, w);
	vec4 nn = tri4(normal_tex, p * 1.7, w);
	float pores = nz.b;                          // cellular: pits
	float mott = (nz2.r - 0.5) * 2.0;           // large blotches
	vec3 col = COLOR.rgb * tint;
	col *= 1.0 + mott * blotch_amount;
	col = mix(col, col * vec3(0.93, 0.86, 0.84), (1.0 - pores) * 0.18);
	// alien patterning
	float msk = v_mask;
	float bumph = 0.0;
	if (scales > 0.0 && msk > 0.01) {
		vec3 vs = voronoi(v_rest * scale_size);
		float crease = 1.0 - smoothstep(0.0, 0.22, vs.y);
		col = mix(col, col * scale_color, crease * scales * msk);
		col *= 1.0 + (vs.z - 0.5) * 0.12 * scales * msk;
		bumph = (smoothstep(0.0, 0.3, vs.y) - 0.5 * vs.x) * scales * msk;
	}
	if (spots > 0.0 && msk > 0.01) {
		vec3 vp = voronoi(v_rest * spot_size + 17.0);
		float on = step(vp.z, spot_density);
		float rr = 0.28 + 0.25 * fract(vp.z * 13.7);
		float sp = on * (1.0 - smoothstep(rr - 0.08, rr + 0.04, vp.x));
		col = mix(col, spot_color, sp * spots * msk);
	}
	if (stripes > 0.0 && msk > 0.01) {
		float ang = atan(v_rest.x, v_rest.z);
		// smooth warp (the fbm channel, not the fine grain) and a slow wave, so the bands meander like a
		// tiger's instead of fraying; the edge is antialiased over one pixel
		float warp = (tri4(noise_tex, v_rest * 2.5 + 7.7, w).r - 0.5) * 2.4;   // ~0.5 tile per head: broad meanders
		float st = sin(abs(ang) * stripe_freq + v_rest.y * 22.0 + warp * 1.3 + sin(v_rest.y * 28.0 + abs(ang) * 2.0) * 0.4);
		float aa = fwidth(st) * 0.75;
		float band = smoothstep(0.5 - aa, 0.62 + aa, st);
		float front = mix(stripe_front, 1.0, smoothstep(0.5, 1.3, abs(ang)));
		col = mix(col, stripe_color, band * stripes * front * msk);
	}
	ALBEDO = col;
	float shine = COLOR.a;
	ROUGHNESS = mix(roughness_dry, roughness_wet, shine) + (1.0 - pores) * 0.12;
	SPECULAR = 0.5;
	// fine pore normal (object-space perturbation, converted to view space)
	vec3 pn = vec3((nn.r - 0.5), (nn.g - 0.5), 0.0) * pore_normal;
	vec3 obj_pert = (w.x * vec3(0.0, pn.y, pn.x) + w.y * vec3(pn.x, 0.0, pn.y) + w.z * vec3(pn.x, pn.y, 0.0));
	vec3 vpert = (VIEW_MATRIX * MODEL_MATRIX * vec4(obj_pert, 0.0)).xyz;
	NORMAL = normalize(NORMAL + vpert * 0.25);
	// scale bump: surface-gradient bump from the screen-space derivatives of the cell height
	if (scales > 0.0) {
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		float dhx = dFdx(bumph);
		float dhy = dFdy(bumph);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
		float hm = scale_bump * 0.0004 * length(MODEL_MATRIX[0].xyz);   // bump height, view-space metres
		NORMAL = normalize(abs(det) * NORMAL - grad * hm);
	}
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float d0 = max(ndl, 0.0);
	float dw = max((ndl + wrap) / (1.0 + wrap), 0.0);
	vec3 scatter = scatter_color * max(dw - d0, 0.0) * scatter_amount;
	vec3 lc = LIGHT_COLOR * ATTENUATION;
	DIFFUSE_LIGHT += (vec3(mix(d0, dw, 0.35)) + scatter) * lc / PI;
	// GGX-ish specular
	vec3 h = normalize(VIEW + LIGHT);
	float ndh = max(dot(NORMAL, h), 0.0);
	float a = max(ROUGHNESS * ROUGHNESS, 0.02);
	float a2 = a * a;
	float dd = ndh * ndh * (a2 - 1.0) + 1.0;
	float D = a2 / (PI * dd * dd);
	float fres = 0.028 + 0.972 * pow(1.0 - max(dot(VIEW, h), 0.0), 5.0);
	SPECULAR_LIGHT += lc * D * fres * d0 * spec_amount * 0.25;
	// peach-fuzz sheen at grazing angles
	float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	SPECULAR_LIGHT += lc * rim * dw * sheen * vec3(1.0, 0.9, 0.85);
}
