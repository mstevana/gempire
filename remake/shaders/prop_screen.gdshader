// Scuffed, dusty displays of the props (terminals, dispensers, scanners; props detail pass 2026-10-03): the
// animated rows / bar graph of screen.gdshader seen through a worn cover glass: dust film and blotches, fine
// scratches, a darker burnt-in band, a dead row, uneven backlight and a slow flicker. UV 0..1 over the screen.
// `layout` 0 = data rows + bar graph, 1 = a big gauge bar (supply level: dispensers), 2 = radar sweep (scanners).
shader_type spatial;
render_mode blend_mix, cull_back, unshaded;
#include "res://shaders/fx_tint.gdshaderinc"

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 screen_color : source_color = vec3(0.3, 1.0, 0.6);
uniform float energy = 1.25;
uniform float layout_seed = 0.0;
uniform int layout = 0;
uniform vec3 dust_col : source_color = vec3(0.16, 0.15, 0.13);
uniform float dust_amount = 0.6;

float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233)) + layout_seed) * 43758.5453); }

void fragment() {
	vec2 uv = UV;
	float t = TIME;
	float v = 0.0;
	if (layout == 1) {
		// supply gauge: a segmented level bar that slowly breathes + a label row
		float lvl = 0.62 + 0.06 * sin(t * 0.7 + layout_seed);
		float seg = step(0.25, fract(uv.x * 12.0));
		v = step(0.32, uv.y) * step(uv.y, 0.62) * step(uv.x, lvl) * step(0.06, uv.x) * seg;
		float row = step(0.72, uv.y) * step(uv.y, 0.82) * step(0.4, h(vec2(floor(uv.x * 18.0), 3.0))) * step(uv.x, 0.7);
		v = max(v, row * 0.8);
	} else if (layout == 2) {
		vec2 c = uv - 0.5;
		float a = atan(c.y, c.x);
		float d = length(c);
		float sweep = fract((a / 6.2832) - t * 0.25);
		v = smoothstep(0.75, 1.0, sweep) * step(d, 0.45) * 0.8;
		v = max(v, (1.0 - smoothstep(0.004, 0.012, abs(d - 0.3))) * 0.5);
		v = max(v, (1.0 - smoothstep(0.004, 0.012, abs(d - 0.44))) * 0.6);
		v = max(v, step(0.985, h(floor(uv * 22.0))) * step(d, 0.42));
	} else {
		float rows = 14.0;
		float r = floor(uv.y * rows + t * 0.8);
		float fy = fract(uv.y * rows + t * 0.8);
		float len = 0.25 + 0.7 * h(vec2(r, 1.0));
		float cx = floor(uv.x * 40.0);
		float glyph = step(0.35, h(vec2(cx, r))) * step(uv.x, len) * step(0.2, fy) * step(fy, 0.75);
		float bars = 0.0;
		if (uv.x > 0.62 && uv.y > 0.55) {
			float bx = floor((uv.x - 0.62) * 30.0);
			float bh = 0.5 + 0.45 * sin(t * 1.5 + bx * 0.9 + layout_seed);
			bars = step(1.0 - (uv.y - 0.55) / 0.45, bh) * step(0.2, fract((uv.x - 0.62) * 30.0));
			glyph = 0.0;
		}
		v = max(glyph, bars);
	}
	float frame = step(uv.x, 0.02) + step(0.98, uv.x) + step(uv.y, 0.03) + step(0.97, uv.y);
	v = max(v, clamp(frame, 0.0, 1.0) * 0.5);
	// worn panel: uneven backlight, burn-in band, a dead row, scanlines, flicker
	vec4 nz = texture(noise_tex, uv * vec2(0.9, 0.6) + layout_seed * 0.17);
	float back = 0.7 + 0.45 * nz.r;
	float burn = 1.0 - 0.35 * smoothstep(0.1, 0.0, abs(uv.y - 0.2 - 0.1 * h(vec2(7.0, 1.0))));
	float dead = 1.0 - 0.8 * step(abs(uv.y - 0.37 - 0.3 * h(vec2(3.0, 9.0))), 0.008);
	float scan = 0.85 + 0.15 * sin(uv.y * 400.0);
	float flick = 0.93 + 0.07 * sin(t * 47.0) * sin(t * 3.1 + layout_seed);
	vec3 c = screen_color * (0.07 + v) * scan * flick * back * burn * dead;
	float vign = 1.0 - pow(length(uv - 0.5) * 1.25, 3.0);
	c *= vign;
	// cover glass: dust film, smudges and scratches
	vec4 sc = texture(noise_tex, uv * vec2(3.0, 0.25) + 0.5);
	float scratch = smoothstep(0.93, 0.97, sc.a) * 0.6;
	float film = clamp((smoothstep(0.35, 0.8, nz.g) * 0.7 + smoothstep(0.75, 1.0, uv.y) * 0.4) * dust_amount, 0.0, 0.85);
	c = mix(c * energy, dust_col, film) + dust_col * scratch * 0.6;
	ALBEDO = fx_light(c);
}
