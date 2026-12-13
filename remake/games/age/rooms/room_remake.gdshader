// AGE 2D room, remake look (placeholder until remade room art exists): the room surface (R8 colour indices;
// `mask`: 255 where an animation layer drew) upscaled with Scale4x (EPX applied twice, decided on the
// colour indices, so edges are smoothed without inventing colours), then shown with sharp-bilinear blending
// between the 4x cells. With a remade backdrop (`use_remade`), the backdrop pixels come from that texture and
// only the animation pixels from the original (or, with remade sheets, their high-resolution pieces).
shader_type canvas_item;

uniform sampler2D palette : filter_nearest, repeat_disable;
// the same texture as the TextureRect's (TEXTURE can only be read in fragment())
uniform sampler2D src : filter_nearest, repeat_disable;
uniform sampler2D remade : filter_linear_mipmap, repeat_disable;
uniform sampler2D mask : filter_nearest, repeat_disable;
uniform bool use_remade = false;
// remade animation layers (art pass): the visible pieces (draw order) from the remade sheets, alpha over the
// backdrop: dst rect in surface UV (x, y, w, h), src rect in sheet UV, sheet 0 / 1 (AgeRoom._compose)
uniform sampler2D sheet_a : filter_linear, repeat_disable;
uniform sampler2D sheet_b : filter_linear, repeat_disable;
uniform vec4 piece_dst[48];
uniform vec4 piece_src[48];
uniform int piece_sheet[48];
uniform int piece_count = 0;
uniform float brightness = 1.0;
uniform float vignette = 0.18;

ivec2 src_size() {
	return textureSize(src, 0);
}

int s1(ivec2 p) {
	ivec2 hi = src_size() - 1;
	return int(texelFetch(src, clamp(p, ivec2(0), hi), 0).r * 255.0 + 0.5);
}

int epx(int e, int b, int d, int f, int h, ivec2 sub) {
	if (sub.x == 0 && sub.y == 0) { return (d == b && b != f && d != h) ? d : e; }
	if (sub.x == 1 && sub.y == 0) { return (b == f && b != d && f != h) ? f : e; }
	if (sub.x == 0 && sub.y == 1) { return (d == h && d != b && h != f) ? d : e; }
	return (h == f && d != h && b != f) ? f : e;
}

int s2(ivec2 q) {
	ivec2 hi = src_size() * 2 - 1;
	q = clamp(q, ivec2(0), hi);
	ivec2 p = q / 2;
	return epx(s1(p), s1(p + ivec2(0, -1)), s1(p + ivec2(-1, 0)), s1(p + ivec2(1, 0)), s1(p + ivec2(0, 1)), q - p * 2);
}

int s4(ivec2 r) {
	ivec2 hi = src_size() * 4 - 1;
	r = clamp(r, ivec2(0), hi);
	ivec2 q = r / 2;
	return epx(s2(q), s2(q + ivec2(0, -1)), s2(q + ivec2(-1, 0)), s2(q + ivec2(1, 0)), s2(q + ivec2(0, 1)), r - q * 2);
}

vec3 pal(int i) {
	return texelFetch(palette, ivec2(i, 0), 0).rgb;
}

void fragment() {
	vec2 size4 = vec2(src_size() * 4);
	vec2 t = UV * size4 - 0.5;
	vec2 base = floor(t);
	vec2 f = t - base;
	vec2 k = 1.0 / max(fwidth(UV * size4), vec2(1e-5));
	f = clamp((f - 0.5) * k + 0.5, 0.0, 1.0);
	ivec2 b = ivec2(base);
	vec3 c = mix(mix(pal(s4(b)), pal(s4(b + ivec2(1, 0))), f.x),
		mix(pal(s4(b + ivec2(0, 1))), pal(s4(b + ivec2(1, 1))), f.x), f.y);
	if (use_remade) {
		ivec2 p = clamp(ivec2(UV * vec2(src_size())), ivec2(0), src_size() - 1);
		if (texelFetch(mask, p, 0).r < 0.5) {
			c = texture(remade, UV).rgb;
		}
		for (int i = 0; i < piece_count; i++) {
			vec4 d = piece_dst[i];
			vec2 q = (UV - d.xy) / d.zw;
			if (q.x < 0.0 || q.y < 0.0 || q.x >= 1.0 || q.y >= 1.0) {
				continue;
			}
			vec4 s = piece_src[i];
			// stay half a sheet texel inside the rect (no bleeding from the neighbouring sprites)
			vec2 ts = 0.5 / vec2(textureSize(sheet_a, 0));
			vec2 uv = clamp(s.xy + q * s.zw, s.xy + ts, s.xy + s.zw - ts);
			vec4 a = piece_sheet[i] == 0 ? texture(sheet_a, uv) : texture(sheet_b, uv);
			c = mix(c, a.rgb, a.a);
		}
	}
	vec2 d = UV - 0.5;
	c *= brightness * (1.0 - vignette * dot(d, d) * 2.0);
	COLOR = vec4(c, 1.0);
}
