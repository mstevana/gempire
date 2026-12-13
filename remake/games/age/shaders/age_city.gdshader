shader_type spatial;
// The rust-glow city of AGE's capital (AgeCityArt, games/age/scripts/art/age_city_art.gd; setting bible
// art/reference/rust_glow_setting.md): one material for every piece of the city's scenery, so each chunk is one
// draw. Per vertex: COLOR.rgb = paint, COLOR.a = wear; UV = face-local metres (u across, v up); UV2.x = kind,
// UV2.y = seed. Kinds: 0 facade (window grid, floors, panels, rust bleed, soot, stencils), 1 metal (pipes, trusses,
// rail, cranes: rivets, rust), 2 neon (invented glyph tubes, flicker), 3 awning canvas (stripes), 4 foliage,
// 5 panelled sphere (window rows, stencil numbers), 6 stone block (masonry courses), 7 roof (tar, grime),
// 8 lamp / bulb (warm emission), 9 roller shutter (corrugated, flaking paint), 10 grating (fire escapes),
// 11 beacon / navigation light (slow blink).
// Instanced kits (close-up facade detail, MultiMesh): UV2.y < 0 = take the seed (and a uv offset) from the
// instance's position, COLOR = the kit's white x the instance colour (paint, wear).
// Distant craft (MultiMesh with custom data): INSTANCE_CUSTOM = (s0, speed m/s, path length m, weave m) with
// z > 0: the craft flies along its instance's local +z, wrapping over the path length, weaving and banking.
// Aerial perspective is drawn here (not by denser scene fog, which would change what the player can see):
// distance fades every surface to the haze colour, so layers dissolve to pale silhouettes.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 haze_color : source_color = vec3(0.78, 0.66, 0.5);
uniform float haze_k = 0.0013;          // per metre
uniform float haze_max = 0.93;
uniform float haze_glow = 0.85;         // haze emission (lit air)
uniform vec3 window_color : source_color = vec3(1.0, 0.66, 0.3);
uniform float window_lit = 0.14;        // share of lit windows (day ~0.14, night ~0.5)
uniform float window_energy = 1.6;
uniform float neon_energy = 1.4;
uniform float night = 0.0;
// AGE street lamps (AgeStreetLamps): the road lamps' light on the lower facades near them (the ground's field)
uniform sampler2D lamp_field : hint_default_black, filter_linear, repeat_disable;
uniform vec4 lamp_rect = vec4(0.0, 0.0, 0.001, 0.001);
uniform vec3 lamp_light = vec3(0.0);

varying vec3 w_pos;
varying float kind;
varying float seed;
varying vec3 w_nrm;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	kind = UV2.x;
	seed = UV2.y;
	if (INSTANCE_CUSTOM.z > 0.0) {
		// a distant craft on its path (local +z), wrapping; darting craft weave and bank
		float L = INSTANCE_CUSTOM.z;
		float s = mod(INSTANCE_CUSTOM.x + TIME * INSTANCE_CUSTOM.y, L) - 0.5 * L;
		float wv = INSTANCE_CUSTOM.w;
		float ph = s * 0.012 + INSTANCE_CUSTOM.x * 0.37;
		float bank = -0.5 * cos(ph) * clamp(wv / 40.0, 0.0, 1.0);
		float cb = cos(bank);
		float sb = sin(bank);
		VERTEX.xy = vec2(VERTEX.x * cb - VERTEX.y * sb, VERTEX.x * sb + VERTEX.y * cb);
		NORMAL.xy = vec2(NORMAL.x * cb - NORMAL.y * sb, NORMAL.x * sb + NORMAL.y * cb);
		float sc = max(length(MODEL_MATRIX[0].xyz), 0.001);
		VERTEX += vec3(wv * sin(ph), wv * 0.12 * sin(ph * 0.6), s) / sc;
		seed = fract(INSTANCE_CUSTOM.x * 0.0137);
	} else if (seed < 0.0) {
		vec3 o = MODEL_MATRIX[3].xyz;
		seed = fract(o.x * 0.1371 + o.z * 0.0713 + o.y * 0.031);
		UV += vec2(seed * 17.0, fract(seed * 7.3) * 5.0);
	}
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// an invented stencil / neon glyph (5 x 3 bit grid from a hash): never real letters
float glyph(vec2 f, float s) {
	vec2 g = floor(f * vec2(3.0, 5.0));
	if (f.x < 0.0 || f.x >= 1.0 || f.y < 0.0 || f.y >= 1.0) return 0.0;
	float on = step(0.45, h21(g + vec2(s * 17.0, s * 3.1)));
	// keep a spine so it reads as lettering
	on = max(on, step(g.x, 0.5) * step(0.3, h21(vec2(s, 9.0))));
	// strokes, not blocks: bars across the even rows, uprights in the odd ones
	vec2 l = fract(f * vec2(3.0, 5.0));
	float stroke = mod(g.y, 2.0) < 0.5 ? step(abs(l.y - 0.5), 0.2) : step(abs(l.x - 0.5), 0.17);
	return on * stroke;
}

void fragment() {
	vec3 base = COLOR.rgb;
	float wear = COLOR.a;
	vec2 uv = UV;
	int k = int(kind + 0.5);
	vec3 col = base;
	vec3 emit = vec3(0.0);
	float rough = 0.85;
	float metal = 0.0;
	float aa = max(fwidth(uv.x), fwidth(uv.y));   // metres per pixel: details fade out at distance
	vec4 n0 = texture(noise_tex, uv * 0.11 + seed * 7.3);
	vec4 n1 = texture(noise_tex, uv * vec2(0.9, 0.12) + seed * 3.1);   // vertical streaks
	vec4 n2 = texture(noise_tex, uv * 0.53 + seed);

	if (k == 0 || k == 6) {
		// --- facade: floors of windows; stone giants: masonry courses with few small windows
		bool stone = k == 6;
		vec2 cell = stone ? vec2(4.2, 5.6) : vec2(2.6 + fract(seed * 13.0) * 0.8, 3.3);
		vec2 c = uv / cell;
		vec2 id = floor(c);
		vec2 f = fract(c);
		float r = h21(id + seed * 31.0);
		float detail = clamp(1.0 - aa / (cell.x * 0.5), 0.0, 1.0);
		// panel seams and courses
		float seam = max(step(0.97, fract(uv.y / (stone ? 1.4 : 3.3))), step(0.985, fract(uv.x / (stone ? 2.8 : 1.7))));
		col *= 1.0 - seam * 0.25 * detail;
		// paint patches (repainted panels) and fading
		float patch = step(0.62, texture(noise_tex, floor(uv / vec2(3.4, 3.3)) * 0.137 + seed).r);
		col = mix(col, col * vec3(1.08, 1.0, 0.9), patch * 0.5);
		// rust bleed below windows / rivets, soot from the top, grime from the ground
		float bleed = smoothstep(0.55, 0.9, n1.r) * (0.5 + wear);
		col = mix(col, vec3(0.36, 0.17, 0.08), bleed * 0.45);
		float soot = smoothstep(0.4, 0.95, n1.g) * 0.35 + smoothstep(4.0, 0.0, uv.y) * 0.45;
		col *= 1.0 - soot * (0.4 + wear * 0.4);
		col *= 0.88 + n0.g * 0.24;
		// windows
		vec2 wmin = stone ? vec2(0.38, 0.3) : vec2(0.16, 0.24);
		vec2 wmax = stone ? vec2(0.62, 0.62) : vec2(0.84, 0.82);
		float win = step(wmin.x, f.x) * step(f.x, wmax.x) * step(wmin.y, f.y) * step(f.y, wmax.y);
		if (stone && r > 0.35) win = 0.0;
		if (uv.y < 3.0 && !stone) win *= step(0.5, r);   // the ground floor: shutters / shopfronts
		float boarded = step(0.93, r);
		float lit = step(r, window_lit) * (1.0 - boarded);
		vec3 glass = mix(vec3(0.08, 0.075, 0.07), vec3(0.22, 0.24, 0.26), n2.b * 0.6);
		vec3 wl = window_color * mix(0.65, 1.25, fract(r * 7.7));
		wl = mix(wl, vec3(1.0, 0.86, 0.6), step(0.8, fract(r * 3.3)) * 0.6);   // warm-white tubes
		wl = mix(wl, vec3(0.35, 0.8, 0.95), step(0.985, fract(r * 11.1)));     // the rare cyan screen
		// inside the lit rooms: blinds, a hanging lamp's falloff, curtains drawn on some
		vec2 wf = (f - wmin) / max(wmax - wmin, vec2(0.01));
		float blind = mix(1.0, 0.55 + 0.45 * step(0.45, fract(wf.y * 7.0)), step(0.6, fract(r * 5.1)));
		float curtain = mix(1.0, smoothstep(0.0, 0.35, abs(wf.x - 0.5) * 2.0 - 0.3) * 0.7 + 0.3, step(0.75, fract(r * 9.7)));
		wl *= blind * curtain * (0.7 + 0.45 * (1.0 - wf.y));
		vec3 wcol = mix(glass, base * 0.5, boarded);
		// the window frames and sills
		float frame = win * (1.0 - step(wmin.x + 0.04, f.x) * step(f.x, wmax.x - 0.04) * step(wmin.y + 0.05, f.y) * step(f.y, wmax.y - 0.03));
		col = mix(col, wcol, win * detail);
		col = mix(col, base * 0.45, frame * detail);
		// far: windows average out to a warm speckle (thousands of tiny lights)
		float far_lit = window_lit * 0.35 * (stone ? 0.3 : 1.0);
		emit += wl * window_energy * mix(far_lit, lit * win * (1.0 - frame), detail);
		rough = mix(0.85, 0.25, win * detail * (1.0 - boarded));
		// stencils: big invented codes near the base and on some panels
		vec2 sp = (uv - vec2(fract(seed * 5.0) * 6.0 + 2.0, 1.4 + fract(seed * 9.0) * 3.0)) / vec2(0.8, 1.1);
		float gi = floor(sp.x / 1.25);
		float st = (gi >= 0.0 && gi < 3.0) ? glyph(vec2(fract(sp.x / 1.25) * 1.25, sp.y), seed + gi) : 0.0;
		col = mix(col, vec3(0.05, 0.045, 0.04), st * detail * 0.8 * step(0.35, fract(seed * 2.9)));
		// hazard stripes along the base
		float hz = step(uv.y, 0.7) * step(0.25, uv.y) * step(0.5, fract((uv.x + uv.y) * 0.9));
		col = mix(col, vec3(0.62, 0.45, 0.1), hz * 0.6 * step(0.5, fract(seed * 4.1)) * detail);
	} else if (k == 1) {
		// --- metal: pipes, trusses, rail, cranes
		float rust = smoothstep(0.45, 0.85, n0.r * 0.7 + n2.g * 0.3) * (0.4 + wear);
		col = mix(col, vec3(0.32, 0.15, 0.07), rust * 0.7);
		col *= 0.85 + n2.r * 0.3;
		float riv = step(0.9, fract(uv.x * 2.0)) * step(0.9, fract(uv.y * 2.0));
		col *= 1.0 - riv * 0.3 * clamp(1.0 - aa * 4.0, 0.0, 1.0);
		metal = 0.35 * (1.0 - rust);
		rough = 0.55 + rust * 0.4;
	} else if (k == 2) {
		// --- neon: invented glyph tubes on a dark board; stacked signs; some flicker
		vec2 gp = uv / vec2(0.9, 1.3);
		float gx = floor(gp.x);
		float g = glyph(vec2(fract(gp.x) * 1.25 - 0.12, fract(gp.y) * 1.2 - 0.1), seed + gx);
		float rim = step(fract(uv.x * 4.0 + 0.1), 0.06) * 0.0;
		float fl = 1.0;
		if (fract(seed * 7.0) > 0.85) fl = step(0.25, fract(sin(TIME * (3.0 + seed * 5.0)) * 43758.5));
		col = mix(vec3(0.05, 0.045, 0.04), vec3(0.3, 0.22, 0.15), step(0.5, fract(seed * 5.3)));   // board / bare wall
		float on = g * fl;
		float detail = clamp(1.0 - aa * 2.0, 0.0, 1.0);
		float lum = mix(0.45, on, detail);
		emit += base * neon_energy * mix(0.55, 1.0, night) * (lum + 0.06 + rim);
		rough = 0.4;
	} else if (k == 3) {
		// --- awning canvas: faded stripes, stains, sag-darkened folds
		float s = step(0.5, fract(uv.x / 0.55));
		col = mix(base, vec3(0.86, 0.79, 0.64), s * step(0.4, fract(seed * 3.7)));
		col *= 0.8 + n0.g * 0.3;
		col = mix(col, col * vec3(0.7, 0.62, 0.5), smoothstep(0.5, 0.9, n1.b) * 0.6);
		rough = 0.95;
	} else if (k == 4) {
		// --- foliage (planters, palms, rooftop gardens)
		col = mix(base, base * vec3(1.2, 1.15, 0.7), n2.g);
		col = mix(col, vec3(0.65, 0.18, 0.08), step(0.93, n2.r) * 0.8);   // tomatoes
		rough = 0.9;
	} else if (k == 5) {
		// --- panelled sphere: mustard plates, rows of lit windows, stencilled number
		vec2 pc = uv / vec2(6.0, 4.0);
		vec2 pf = fract(pc);
		float seamp = max(step(0.96, pf.x), step(0.95, pf.y));
		col *= 1.0 - seamp * 0.35;
		col = mix(col, vec3(0.38, 0.18, 0.08), smoothstep(0.6, 0.9, n1.r) * 0.5);
		float row = step(0.3, pf.y) * step(pf.y, 0.6) * step(0.5, fract(pc.y * 0.5));
		float wl = step(0.5, fract(uv.x / 1.4)) * row;
		emit += window_color * window_energy * wl * mix(0.35, 0.9, night) * step(0.3, h21(floor(uv / vec2(1.4, 4.0)) + seed));
		rough = 0.6;
	} else if (k == 7) {
		// --- roofs: tar, patched sheets, grime pools
		col *= 0.75 + n0.r * 0.35;
		col = mix(col, vec3(0.1, 0.09, 0.08), smoothstep(0.55, 0.85, n2.b) * 0.6);
		rough = 0.95;
	} else if (k == 9) {
		// --- roller shutter: corrugated slats, faded paint flaking to rust, a darker grimy base
		float slat = fract(uv.y / 0.11);
		float rib = smoothstep(0.0, 0.25, slat) * smoothstep(1.0, 0.75, slat);
		float dd = clamp(1.0 - aa * 12.0, 0.0, 1.0);
		col *= mix(1.0, 0.72 + 0.28 * rib, dd);
		float flake = smoothstep(0.55, 0.8, n0.b * 0.6 + n2.r * 0.4) * (0.4 + wear);
		col = mix(col, vec3(0.34, 0.17, 0.08), flake * 0.7);
		col *= 1.0 - smoothstep(0.9, 0.0, uv.y) * 0.35;
		metal = 0.25 * (1.0 - flake);
		rough = 0.6 + flake * 0.3;
	} else if (k == 10) {
		// --- grating (fire-escape landings and treads): a dark see-through-looking mesh with a rusty frame
		vec2 gg = fract(uv / 0.09);
		float bar = max(step(gg.x, 0.3), step(gg.y, 0.3));
		float dd = clamp(1.0 - aa * 10.0, 0.0, 1.0);
		col = mix(col * 0.35, col, mix(0.5, bar, dd));
		col = mix(col, vec3(0.3, 0.14, 0.07), smoothstep(0.5, 0.85, n0.r) * 0.6);
		metal = 0.2;
		rough = 0.7;
	} else if (k == 11) {
		// --- beacon / navigation light: slow blink, dim between flashes
		float bl = step(0.82, fract(TIME * 0.7 + seed * 5.0));
		col = base * 0.3;
		emit += base * window_energy * mix(0.9, 2.2, night) * (0.25 + 0.75 * bl);
	} else {
		// --- lamps / bulbs / lanterns
		col = base * 0.3;
		emit += base * window_energy * mix(0.6, 1.4, night);
	}

	// street lamps: their pools spill onto the walls below the lantern heads (not onto undersides above them)
	if (lamp_light.r > 0.0 && w_pos.y < 14.0) {
		vec2 lu = (w_pos.xz - lamp_rect.xy) * lamp_rect.zw;
		if (lu.x > 0.0 && lu.y > 0.0 && lu.x < 1.0 && lu.y < 1.0) {
			float lh = (1.0 - smoothstep(3.0, 10.0, w_pos.y)) * ((w_nrm.y < -0.3 && w_pos.y > 8.0) ? 0.0 : 0.4 + 0.3 * max(w_nrm.y, 0.0));
			emit += col * lamp_light * texture(lamp_field, lu).r * lh;
		}
	}

	// aerial perspective: layers dissolve to warm, pale silhouettes
	float d = length(w_pos - CAMERA_POSITION_WORLD);
	float hf = haze_max * (1.0 - exp(-d * haze_k)) * (1.0 - smoothstep(150.0, 900.0, w_pos.y) * 0.25);
	ALBEDO = col * (1.0 - hf);
	EMISSION = emit * (1.0 - hf * 0.75) + haze_color * hf * haze_glow;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.3;
}
