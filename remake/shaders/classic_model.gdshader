// Classic look (ClassicModels.material): an original model as EMPIRE.EXE (VGA) drew it. The face colour byte
// indexes DAC entries 0..15, which hold the planet's 16-colour palette (not the standard EGA colours the
// blockout meshes carry as vertex colours); no lighting.
// Sidedness (renderer 2701:00D5): pass 1 (2701:0D28) draws the faces whose facing test (2F39:056F) is negative
// and whose flag byte is 0 or 2, with colour + 0x80 (the same palette at half brightness, entries 0x80..0x8F set
// at 1B7D:14A9..1593; 2701:10C5..10E1); pass 2 (2701:112A) draws the faces whose test is >= 0 and whose flag is
// 1 or 2, in their own colour; flag 3 is never drawn. The original's "test >= 0" side is Godot's back face
// (!FRONT_FACING) with the meshes Model3D.build_mesh makes: checked in DOSBox 2026-10-04 (house fronts, pods and
// the planet 1 start view show the full colours where the camera sees the outside; the planet 2 hall's walls are
// half-bright from inside). UV2.x carries the flag byte + 1 (Model3D.face_side_code; 0 = unknown -> both sides,
// 5 = a line's boxes, always full colour).
// Far objects (`far_interlace` = 1, set per instance by main.gd update_far_interlace from 2701:058B..05A0's test:
// depth - radius > [0x127E] = view range [0x1280] x [0x128C] >> 4) are filled by 2DAF:07CC instead of 2DAF:0333
// (2EB6:0189 / 0309): only ODD view rows are written (2DAF:080D..0824 with the parity cs:[4] = 0, the default;
// view row 0 = screen row 31, so even screen rows), the even ones keep what was drawn before (discarded here, so
// the backdrop / farther objects show through). Same colour as the normal fill (sidedness kept). `classic_rows` =
// original rows spanning the viewport's height, `classic_row0` = the original view row at the viewport's top
// (main.gd sets both from the classic cockpit's windscreen); 0 = no row grid (talking head, previews).
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 ega[16];                    // the vertex colours build_mesh() writes (Palette.EGA)
uniform vec3 front[16];   // planet palette (linear)
uniform vec3 back[16];    // planet palette halved, linear (entries 0x80..0x8F)
uniform float classic_rows = 0.0;
uniform float classic_row0 = 0.0;
instance uniform float far_interlace = 0.0;

varying flat int idx;
varying flat int side;

void vertex() {
	int best = 0;
	float bd = 1e9;
	for (int i = 0; i < 16; i++) {
		vec3 d = COLOR.rgb - ega[i];
		float e = dot(d, d);
		if (e < bd) {
			bd = e;
			best = i;
		}
	}
	idx = best;
	side = int(UV2.x + 0.5);
}

void fragment() {
	if (classic_rows > 0.0 && far_interlace > 0.5 && side != 5) {
		float vrow = floor(FRAGCOORD.y / VIEWPORT_SIZE.y * classic_rows + classic_row0);
		if (mod(vrow, 2.0) < 0.5) {
			discard;
		}
	}
	if (side == 5) {
		ALBEDO = front[idx];
	} else if (FRONT_FACING) {
		// the original's pass 1 side: flag 0 or 2 (code 1 / 3; 0 = unknown), half-bright
		if (side == 2 || side == 4) {
			discard;
		}
		ALBEDO = back[idx];
	} else {
		// pass 2: flag 1 or 2 (code 2 / 3; 0 = unknown), own colour
		if (side == 1 || side == 4) {
			discard;
		}
		ALBEDO = front[idx];
	}
}
