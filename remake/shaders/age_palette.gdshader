// AGE remake look for original models without art: lit, palette colours (age_palette.gdshaderinc).
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/age_palette.gdshaderinc"

void fragment() {
	ALBEDO = age_palette_colour(UV, UV2);
	ROUGHNESS = 0.85;
}
