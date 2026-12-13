shader_type spatial;
// FX bits 1/12 (X1): an outline around a hit object, drawn as an inflated back-face shell.
render_mode unshaded, cull_front, depth_draw_opaque;

uniform vec4 color : source_color = vec4(1.0);
uniform float width = 0.04;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = color.rgb;
}
