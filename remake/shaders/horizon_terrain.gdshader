// Distant horizon terrain and structures (HorizonArt, remake looks only): eroded strata rock, dusty ledges,
// streaked cliffs, gullies; aerial perspective done here (fog_disabled), in the sky's haze colour (SkyArt), capped so
// the far silhouettes stay readable. Vertex COLOR.a picks the look: 0 = terrain, 0.5 = structure (COLOR.rgb = its
// paint, grime, optional lit windows), 1 = beacon light (blinking emission).
// (Shader rule: nothing per-instance from MODEL_MATRIX in vertex(); the world position is derived in fragment().)
shader_type spatial;
render_mode cull_back, fog_disabled, specular_schlick_ggx;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 rock_a : source_color = vec3(0.55, 0.42, 0.31);
uniform vec3 rock_b : source_color = vec3(0.36, 0.27, 0.21);
uniform vec3 rock_dark : source_color = vec3(0.17, 0.13, 0.11);
uniform vec3 dust_color : source_color = vec3(0.66, 0.55, 0.42);
uniform vec3 moss_color : source_color = vec3(0.2, 0.26, 0.15);
uniform float moss_amount = 0.0;
uniform float strata_freq = 0.35;     // strata bands per metre of height
uniform float streak_amount = 0.7;
uniform vec3 haze_color : source_color = vec3(0.76, 0.67, 0.55);
uniform float haze_density = 0.0025;  // per metre
uniform float haze_max = 0.86;
uniform vec3 sun_dir = vec3(0.0, 0.7, 0.7);  // towards the sun (world)
uniform vec3 mie_color : source_color = vec3(1.0, 0.8, 0.56);
uniform float window_amount = 0.0;
uniform vec3 window_color : source_color = vec3(1.0, 0.7, 0.4);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float kind = COLOR.a;
	float slope = 1.0 - clamp(wn.y, 0.0, 1.0);
	// triplanar-ish coordinates for the vertical faces
	vec2 side_uv = abs(wn.x) > abs(wn.z) ? vec2(wp.z, wp.y) : vec2(wp.x, wp.y);
	vec4 nz_top = texture(noise_tex, wp.xz * 0.006);
	vec4 nz_side = texture(noise_tex, side_uv * vec2(0.012, 0.02));
	vec4 nrm = texture(normal_tex, mix(wp.xz * 0.02, side_uv * 0.03, step(0.45, slope)));
	vec3 alb;
	vec3 emit = vec3(0.0);
	float rough = 0.95;
	if (kind < 0.25) {
		// strata: wavy height bands in two rock tones, dark seams, streaks running down the cliffs
		float warp = nz_side.r * 4.0 + nz_top.r * 3.0;
		float sb = sin(wp.y * strata_freq * 6.2832 + warp);
		float sb2 = sin(wp.y * strata_freq * 2.7 * 6.2832 + warp * 1.7);
		vec3 rock = mix(rock_b, rock_a, smoothstep(-0.4, 0.6, sb) * (0.7 + 0.3 * nz_side.g));
		rock = mix(rock, rock_dark, smoothstep(0.75, 0.98, sb2) * 0.55);
		float streak = texture(noise_tex, vec2(side_uv.x * 0.05, side_uv.y * 0.004)).a;
		rock = mix(rock, rock_dark, smoothstep(0.55, 0.85, streak) * streak_amount * 0.6 * slope);
		rock *= 0.8 + 0.35 * nz_side.g;
		// dusty / mossy ledges and plateaus, dark gullies
		float flat_t = smoothstep(0.42, 0.15, slope);
		vec3 top = mix(dust_color, rock_a, nz_top.r * 0.5) * (0.85 + 0.25 * nz_top.g);
		top = mix(top, moss_color, moss_amount * smoothstep(0.35, 0.65, nz_top.r));
		alb = mix(rock, top, flat_t);
		alb = mix(alb, rock_dark, smoothstep(0.18, 0.04, nz_top.b) * 0.5 * (1.0 - flat_t));
	} else if (kind < 0.75) {
		// structures: their paint, dirt and rust streaks, a darker foot; city towers get sparse lit windows
		float grime = texture(noise_tex, side_uv * vec2(0.08, 0.02)).a;
		alb = COLOR.rgb * (0.65 + 0.45 * nz_side.g);
		alb = mix(alb, rock_dark, smoothstep(0.5, 0.9, grime) * 0.5);
		alb = mix(alb, dust_color * 0.8, smoothstep(6.0, 0.0, wp.y) * 0.6);
		rough = 0.8;
		if (window_amount > 0.0 && slope > 0.6) {
			vec2 cell = floor(vec2(side_uv.x * 0.45, side_uv.y * 0.32));
			vec2 f = fract(vec2(side_uv.x * 0.45, side_uv.y * 0.32));
			float win = step(0.25, f.x) * step(f.x, 0.75) * step(0.3, f.y) * step(f.y, 0.75);
			float on = step(1.0 - window_amount, hash12(cell + floor(TIME * 0.02 + hash12(cell) * 3.0)));
			emit += window_color * win * on * 1.4;
			alb *= 1.0 - win * 0.5;
		}
	} else {
		// beacon: slow red blink, a different phase per mast
		alb = COLOR.rgb * 0.3;
		float ph = hash12(floor(wp.xz * 0.1));
		float blink = smoothstep(0.0, 0.05, fract(TIME * 0.45 + ph)) * smoothstep(0.25, 0.15, fract(TIME * 0.45 + ph));
		emit += COLOR.rgb * (0.4 + 7.0 * blink);
	}
	// gritty normal detail (world space -> view space)
	vec3 bump = vec3(nrm.r - 0.5, 0.0, nrm.g - 0.5) * 0.9 + vec3(nrm.b - 0.5, 0.0, nrm.a - 0.5) * 1.6;
	vec3 wn2 = normalize(wn + bump * (0.35 + 0.65 * slope));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn2, 0.0)).xyz);
	// aerial perspective: fade into the sky's haze (brighter towards the sun), capped
	float dist = length(VERTEX);
	float hz = min(1.0 - exp(-dist * haze_density), haze_max);
	vec3 vdir = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 hc = haze_color * (1.0 + mie_color * pow(max(dot(vdir, normalize(sun_dir)), 0.0), 6.0) * 0.5);
	ALBEDO = alb * (1.0 - hz);
	EMISSION = emit * (1.0 - hz * 0.7) + hc * hz;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
}
