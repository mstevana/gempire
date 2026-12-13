// AGE models (Model3D.build_mesh_v5): the face's colour index is in UV.x, the gradient position (0 top ..
// 1 bottom of the face) in UV.y and the gradient mode in UV2.x (0 flat, 1 top bright -> dark, 2 reversed,
// 3 ping-pong 0..15..0, 4 = row / 4, here as 1; reveng age/docs/format_3d.md §1, fill 350F:04DF). This is the
// remake look's height-relative ramp; the classic look bands per screen row (age_palette_flat.gdshader). The colour is the entry of the
// level's live 256 x 1 palette (AgePalette: CLT + day / night blend), so ramps band in steps of one entry
// like the original's VGA fill.
uniform sampler2D palette : source_color, filter_nearest;

vec3 age_palette_colour(vec2 uv, vec2 uv2) {
	int mode = int(uv2.x + 0.5);
	float t = clamp(uv.y, 0.0, 1.0);
	float shade = 0.0;
	if (mode == 1 || mode == 4) {
		shade = floor(t * 15.999);
	} else if (mode == 2) {
		shade = 15.0 - floor(t * 15.999);
	} else if (mode == 3) {
		shade = floor((1.0 - abs(2.0 * t - 1.0)) * 15.999);
	}
	int idx = clamp(int(uv.x + 0.5) + int(shade), 0, 255);
	return texelFetch(palette, ivec2(idx, 0), 0).rgb;
}
