// Animated display: scrolling data rows, bar graphs, scanlines, flicker. UV 0..1 over the screen.
shader_type spatial;
render_mode blend_mix, cull_back, unshaded;
#include "res://shaders/fx_tint.gdshaderinc"

uniform vec3 screen_color : source_color = vec3(0.3, 1.0, 0.6);
uniform float energy = 1.6;
uniform float layout_seed = 0.0;

float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233)) + layout_seed) * 43758.5453); }

void fragment() {
	vec2 uv = UV;
	float t = TIME;
	float rows = 14.0;
	float r = floor(uv.y * rows + t * 0.8);
	float fy = fract(uv.y * rows + t * 0.8);
	float len = 0.25 + 0.7 * h(vec2(r, 1.0));
	float cols = 40.0;
	float cx = floor(uv.x * cols);
	float glyph = step(0.35, h(vec2(cx, r))) * step(uv.x, len) * step(0.2, fy) * step(fy, 0.75);
	// bar graph in the lower right
	float bars = 0.0;
	if (uv.x > 0.62 && uv.y > 0.55) {
		float bx = floor((uv.x - 0.62) * 30.0);
		float bh = 0.5 + 0.45 * sin(t * 1.5 + bx * 0.9 + layout_seed);
		bars = step(1.0 - (uv.y - 0.55) / 0.45, bh) * step(0.2, fract((uv.x - 0.62) * 30.0));
		glyph *= 0.0;
	}
	float frame = step(uv.x, 0.02) + step(0.98, uv.x) + step(uv.y, 0.03) + step(0.97, uv.y);
	float scan = 0.85 + 0.15 * sin(uv.y * 400.0);
	float flick = 0.95 + 0.05 * sin(t * 50.0);
	float v = max(max(glyph, bars), clamp(frame, 0.0, 1.0) * 0.6);
	vec3 c = screen_color * (0.08 + v) * scan * flick;
	float vign = 1.0 - pow(length(uv - 0.5) * 1.2, 3.0);
	ALBEDO = fx_light(c * energy * vign);
}
