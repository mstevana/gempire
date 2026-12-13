// AGE classic look (F2): the original's 3D-view background, the day / night sky and ground ramps of the level
// palette (AgePalette: 0xE0..0xEF sky counted from the top of the view, 0xF0..0xFF ground counted from the
// horizon row; one entry per two of the original's rows: DOSBox 2026-10-04, M1_00 sky entries 0xE0..0xEF on screen
// rows 31..62 from the view's top, the ground ramp from the horizon row, two rows each, then 0xFF). `top` is the
// view's top and `rows` the original rows per screen height (SCREEN_UV units), so the ramps follow the view, not
// the window. age_main.gd / age_room_host.gd feed the ramps, the view and the horizon row every frame.
// Missile mode (`flat_mode`): the original draws 327B:0000 instead (1DEE:148F): one flat sky colour (world +0x36) and
// one flat ground colour (world +0x38) split along the true horizon of the camera, so it tilts with the bank.
shader_type sky;

uniform vec3 sky_ramp[16];      // linear colours
uniform vec3 ground_ramp[16];
uniform float horizon = 0.5;       // screen UV row of the horizon
uniform float rows = 90.0;         // original rows per screen height
uniform float top = 0.0;           // screen UV row of the view's top
uniform bool flat_mode = false;
uniform vec3 flat_sky = vec3(0.0, 0.0, 1.0);
uniform vec3 flat_ground = vec3(0.0);

void sky() {
	if (flat_mode) {
		COLOR = EYEDIR.y < 0.0 ? flat_ground : flat_sky;
	} else {
		float r = floor((SCREEN_UV.y - top) * rows);
		float h = (horizon - top) * rows;
		bool ground = AT_CUBEMAP_PASS ? EYEDIR.y < 0.0 : r >= floor(h);
		if (ground) {
			int i = AT_CUBEMAP_PASS ? 8 : clamp(int(floor((r - floor(h)) / 2.0)), 0, 15);
			COLOR = ground_ramp[i];
		} else {
			int i = AT_CUBEMAP_PASS ? 15 : clamp(int(floor(r / 2.0)), 0, 15);
			COLOR = sky_ramp[i];
		}
	}
}
