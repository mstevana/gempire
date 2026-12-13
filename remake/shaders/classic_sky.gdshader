// Classic look (EnvironmentArt.classic_environment): the original's 3D-view background (2243:12A5, VGA build).
// Every frame the 320x90 view is filled with two vertical ramps before the models are drawn (band filler
// 3341:064C): sky rows 0..H-1 take entry 0x30 + min(row >> 1, 15) counted from the TOP of the view, ground rows
// H..89 entry 0x40 + min((row - H) >> 1, 15) counted from the horizon row H. The 16-step ramps are built at
// world load from the planet palette entries named by the .3DW header (+0x36 sky, +0x38 ground; 1B7D:159D,
// 1B7D:1700). Rows are the original's (90 per view height); main.gd feeds the view rect and the horizon.
// Then the ground-dot grid (2D3F:0091, ClassicGroundDots): its pixels of the 320x90 view, filled every frame
// on the CPU, are drawn over the ramps (the models are drawn after both and cover them).
shader_type sky;

uniform vec3 sky_ramp[16];      // linear colours
uniform vec3 ground_ramp[16];
uniform float view_top = 0.0;      // the 3D view (windscreen) in screen UV
uniform float view_height = 1.0;
uniform float horizon = 0.5;       // screen UV row of the horizon
uniform float rows = 90.0;
uniform float view_left = 0.0;
uniform float view_width = 1.0;
uniform float cols = 320.0;
uniform sampler2D dots : source_color, filter_nearest;  // alpha 0 = no dot

void sky() {
	float r = floor((SCREEN_UV.y - view_top) / view_height * rows);
	float h = (horizon - view_top) / view_height * rows;
	bool ground = AT_CUBEMAP_PASS ? EYEDIR.y < 0.0 : r >= floor(h);
	if (ground) {
		int i = AT_CUBEMAP_PASS ? 8 : clamp(int(floor((r - floor(h)) / 2.0)), 0, 15);
		COLOR = ground_ramp[i];
	} else {
		int i = AT_CUBEMAP_PASS ? 15 : clamp(int(floor(r / 2.0)), 0, 15);
		COLOR = sky_ramp[i];
	}
	if (!AT_CUBEMAP_PASS) {
		float c = floor((SCREEN_UV.x - view_left) / view_width * cols);
		if (c >= 0.0 && c < cols && r >= 0.0 && r < rows) {
			vec4 d = texelFetch(dots, ivec2(int(c), int(r)), 0);
			if (d.a > 0.5) {
				COLOR = d.rgb;
			}
		}
	}
}
