// FX bits 1/12 outline for animals (main.gd apply_fx -> FxTint.outline_shader -> animal_rig.gd): the same
// inflated back-face shell as fx_outline.gdshader, but posed by the creature rig first, so it follows the
// walk / flap / head motion instead of inflating the rest pose. Same uniforms as fx_outline (color, width).
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;
#include "res://shaders/creature_rig.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0);
uniform float width = 0.04;

void vertex() {
	vec3 p = VERTEX;
	mat3 R = creature_pose(p, CUSTOM0, COLOR.a, TIME + seed * 37.0);
	VERTEX = p + normalize(R * NORMAL) * width;
}

void fragment() {
	ALBEDO = color.rgb;
}
