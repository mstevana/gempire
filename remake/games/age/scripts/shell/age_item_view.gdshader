// AgeItemView's composite: the item's 3D view (a transparent SubViewport) over its dashboard screen.
// Classic: the empty pixels take the screen's fill, palette entry `fill_index` of the live palette (1DEE:083A fills
// the rect with colour 1 while the selector item is switched on, else 0), so the view is opaque and the classic
// HUD can show it through a window in its own pixels (its pointer stays on top). Remake looks: the view as is.
shader_type canvas_item;

uniform sampler2D palette : filter_nearest, repeat_disable;
uniform int fill_index = 0;
uniform bool classic = true;

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	if (classic) {
		vec3 f = texelFetch(palette, ivec2(fill_index, 0), 0).rgb;
		COLOR = vec4(mix(f, t.rgb, t.a), 1.0);
	} else {
		COLOR = t;
	}
}
