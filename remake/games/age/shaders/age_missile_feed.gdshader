// AGE missile flight, remake looks: a subtle "camera feed" over the 3D view (README "Missile camera"). The
// original's missile view is a grey camera feed (the launch script's PALETTE 4..14 greys, one flat sky and
// ground colour, 327B:0000); the remake keeps its own art and light and only desaturates them a little, with a
// cool tint and faint scanlines. Drawn on a canvas layer under the HUD, so only the windscreen shows it.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float desaturate = 0.5;   // 0 = colour, 1 = grey
uniform float lines = 0.06;       // scanline darkening
uniform float rows = 270.0;       // scanlines over the screen height

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 g = mix(c, vec3(l) * vec3(0.95, 1.0, 1.05), desaturate);
	float scan = 1.0 - lines * (0.5 + 0.5 * cos(SCREEN_UV.y * rows * 6.2831853));
	COLOR = vec4(g * scan, 1.0);
}
