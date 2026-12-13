// FX bits 1/12 outline for foliage surfaces (FxTint.set_outline puts it as the next pass of each foliage
// surface): the same inflated back-face shell as fx_outline.gdshader, swayed by the same wind first
// (foliage_sway.gdshaderinc), so the shell stays on the moving leaves. FxTint copies `sway` / `sway_speed`
// from the surface's foliage material. Same uniforms as fx_outline (color, width).
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;
#include "res://shaders/foliage_sway.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0);
uniform float width = 0.04;

void vertex() {
	VERTEX += foliage_sway(VERTEX, COLOR.a, MODEL_MATRIX, TIME) + NORMAL * width;
}

void fragment() {
	ALBEDO = color.rgb;
}
