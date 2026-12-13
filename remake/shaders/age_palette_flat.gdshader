// AGE classic look (F2): the original models in the level's VGA palette, flat and unlit (age_palette.gdshaderinc).
// Gradient faces band per ORIGINAL SCREEN ROW as the fill 350F:04DF does: the shade counts rows from the face's
// first drawn row (its top on screen, clipped to the view's top row), entry = (colour & 0xF0) + shade:
//   mode 1 (flag nibble 0x00): min(r, 31) / 2      mode 4 (0xC0): min(r, 63) / 4
//   mode 2 (0x40): (31 - min(r, 31)) / 2           mode 3 (any other): ping-pong 0..15..1, period 30
// The face's corners come in CUSTOM0..2 (Model3D.build_mesh_v5); `classic_rows` = original rows spanning the
// viewport's height, `classic_row0` = the original view row at the viewport's top (AgeShell sets both from the
// classic frame; view row 0 = screen row 31). classic_rows <= 0 (no classic frame: previews, shot tools) falls
// back to the height-relative ramp of the include.
// Far objects (`far_interlace` = 1, set per instance by AgeMain.update_far_interlace from 2B22:0531's test) are
// filled by 350F:0CB4 instead: only ODD view rows (= even screen rows) are written, the even ones keep what was
// drawn before (discarded here, so the sky / farther objects show through), and every face is one flat entry,
// colour & 15 (UV2.y; no gradient). Lines (UV2.y < 0) are never interlaced.
// Sidedness (AGE step 8; Model3D.age_side_code, face loop 2B22:0D4A..15E8): COLOR.a = 1 - code / 4 with code 0 both
// sides (flag 2, the gradient flags 16..19 / 33, lines, meshes without the code), 1 only FRONT_FACING (flag 0: the
// facing test 3316:0598 negative, pass 1), 2 only the back (flag 1: test >= 0, pass 2), 3 never (flag 3). Both
// sides use the face's own colour (no half-bright entries in AGE). `sidedness` = false draws every face (tests).
shader_type spatial;
render_mode cull_disabled, unshaded;

#include "res://shaders/age_palette.gdshaderinc"

uniform float classic_rows = 0.0;
uniform float classic_row0 = 0.0;
uniform bool sidedness = true;
instance uniform float far_interlace = 0.0;

varying float top_row;
varying flat int side_code;

const float NEAR_Z = -0.01;

float row_of(vec3 v, mat4 proj) {
	vec4 c = proj * vec4(v, 1.0);
	return (1.0 + c.y / c.w) * 0.5 * classic_rows + classic_row0;  // clip y points DOWN the screen here (measured on a shot)
}

void vertex() {
	side_code = int(round((1.0 - COLOR.a) * 4.0));
	top_row = 0.0;
	if (classic_rows > 0.0 && int(UV2.x + 0.5) != 0) {
		vec3 p[4];
		p[0] = (MODELVIEW_MATRIX * vec4(CUSTOM0.xyz, 1.0)).xyz;
		p[1] = (MODELVIEW_MATRIX * vec4(CUSTOM1.xyz, 1.0)).xyz;
		p[2] = (MODELVIEW_MATRIX * vec4(CUSTOM2.xyz, 1.0)).xyz;
		p[3] = (MODELVIEW_MATRIX * vec4(CUSTOM0.w, CUSTOM1.w, CUSTOM2.w, 1.0)).xyz;
		float top = 1e9;
		for (int i = 0; i < 4; i++) {
			vec3 a = p[i];
			vec3 b = p[(i + 1) % 4];
			bool ina = a.z < NEAR_Z;
			bool inb = b.z < NEAR_Z;
			if (ina) {
				top = min(top, row_of(a, PROJECTION_MATRIX));
			}
			if (ina != inb) {
				// the edge crosses the near plane: its clipped end (the original clips at view z 5)
				vec3 q = mix(a, b, (NEAR_Z - a.z) / (b.z - a.z));
				top = min(top, row_of(q, PROJECTION_MATRIX));
			}
		}
		top_row = max(floor(top), 0.0);
	}
}

void fragment() {
	if (sidedness && side_code != 0 && (side_code == 3 || (side_code == 1) != FRONT_FACING)) {
		discard;
	}
	int mode = int(UV2.x + 0.5);
	if (classic_rows > 0.0 && far_interlace > 0.5 && UV2.y > -0.5) {
		float vrow = floor(FRAGCOORD.y / VIEWPORT_SIZE.y * classic_rows + classic_row0);
		if (mod(vrow, 2.0) < 0.5) {
			discard;
		}
		ALBEDO = texelFetch(palette, ivec2(clamp(int(UV2.y + 0.5), 0, 15), 0), 0).rgb;
	} else if (classic_rows > 0.0 && mode != 0) {
		// the fragment's row from FRAGCOORD (origin top-left)
		float r = max(floor(FRAGCOORD.y / VIEWPORT_SIZE.y * classic_rows + classic_row0) - top_row, 0.0);
		float shade;
		if (mode == 1) {
			shade = floor(min(r, 31.0) / 2.0);
		} else if (mode == 4) {
			shade = floor(min(r, 63.0) / 4.0);
		} else if (mode == 2) {
			shade = floor((31.0 - min(r, 31.0)) / 2.0);
		} else {
			float k = mod(r, 30.0);
			shade = k <= 15.0 ? k : 30.0 - k;
		}
		int idx = clamp(int(UV.x + 0.5) + int(shade), 0, 255);
		ALBEDO = texelFetch(palette, ivec2(idx, 0), 0).rgb;
	} else {
		ALBEDO = age_palette_colour(UV, UV2);
	}
}
