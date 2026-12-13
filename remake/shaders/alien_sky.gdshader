// Alien planet sky (SkyArt, remake looks only; the classic look uses classic_sky.gdshader).
// Layers, back to front: scattering gradient (zenith / mid / horizon + sun-side Mie glow) -> faint stars where the
// sky is dark -> moons / gas giant with rings -> sun disc(s) -> high cirrus streaks -> low "volumetric" cloud
// deck (fbm density, light marched one step toward the sun: dark bellies, bright sun-side rims) -> the farthest
// mountain range as a sky impostor (silhouette band at the horizon) -> horizon haze / dust strata -> sun glare.
// The same shader feeds the radiance cubemap (ambient + reflections); AT_CUBEMAP_PASS drops the fine detail.
// LIGHT0 is the scene's DirectionalLight3D (the Sun), so the disc, glare and cloud lighting follow it.
shader_type sky;
render_mode use_debanding;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

group_uniforms scattering;
uniform vec3 zenith_color : source_color = vec3(0.13, 0.3, 0.38);
uniform vec3 mid_color : source_color = vec3(0.36, 0.52, 0.55);
uniform vec3 horizon_color : source_color = vec3(0.78, 0.7, 0.58);
uniform vec3 haze_color : source_color = vec3(0.78, 0.7, 0.6);   // = the distant terrain's haze (HorizonArt)
uniform vec3 floor_color : source_color = vec3(0.45, 0.38, 0.3);  // below the horizon, under the haze
uniform vec3 mie_color : source_color = vec3(1.0, 0.82, 0.6);
uniform float mie_amount = 0.5;
uniform float haze_height = 0.07;   // dust band thickness (sin of the elevation)
uniform float haze_amount = 0.85;
uniform float dust_strata = 0.5;    // streaky horizontal dust layers in the band
uniform float energy = 1.0;

group_uniforms sun;
uniform float sun_size = 0.011;     // angular radius (rad)
uniform float sun_glare = 1.0;
uniform vec3 sun2_dir = vec3(0.6, 0.2, 0.5);
uniform vec3 sun2_color : source_color = vec3(0.75, 0.85, 1.0);
uniform float sun2_size = 0.0;      // 0 = no companion star

group_uniforms clouds;
uniform vec3 cloud_lit : source_color = vec3(0.95, 0.87, 0.76);
uniform vec3 cloud_shade : source_color = vec3(0.42, 0.38, 0.36);
uniform float cloud_cover = 0.35;
uniform float cloud_density = 1.0;
uniform float cloud_scale = 1.0;
uniform vec2 wind = vec2(0.0035, 0.0012);
uniform float cirrus_amount = 0.4;

group_uniforms bodies;
uniform vec3 moon_dir = vec3(-0.55, 0.32, -0.77);
uniform float moon_size = 0.0;      // gas giant / big moon, angular radius
uniform vec3 moon_color_a : source_color = vec3(0.85, 0.74, 0.6);
uniform vec3 moon_color_b : source_color = vec3(0.55, 0.42, 0.34);
uniform float moon_bands = 1.0;     // 1 = gas giant bands, 0 = rocky craters
uniform float moon_ring = 0.0;
uniform float ring_tilt = 0.9;
uniform vec3 moon2_dir = vec3(0.35, 0.5, -0.8);
uniform float moon2_size = 0.0;
uniform vec3 moon2_color : source_color = vec3(0.6, 0.56, 0.52);
uniform vec3 moon3_dir = vec3(-0.2, 0.62, 0.75);
uniform float moon3_size = 0.0;
uniform vec3 moon3_color : source_color = vec3(0.7, 0.66, 0.62);
uniform float star_amount = 0.0;

group_uniforms ranges;
uniform vec3 range_color : source_color = vec3(0.42, 0.36, 0.32);
uniform float range_height = 0.05;  // peak elevation (sin) of the farthest range
uniform float range_haze = 0.72;    // how far into the haze it sits


float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float lum(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

// Local frame of a sky body: q = position on its disc (|q| = 1 at the limb).
vec2 body_q(vec3 d, vec3 md, float size, out vec3 mx, out vec3 my) {
	vec3 up = abs(md.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	mx = normalize(cross(up, md));
	my = cross(md, mx);
	return vec2(dot(d, mx), dot(d, my)) / sin(size);
}

// A rocky moon: cratered (cellular noise), lit by the sun; returns colour and coverage.
vec4 rocky(vec3 d, vec3 dir, float size, vec3 colr, vec3 sd) {
	vec3 md = normalize(dir);
	if (dot(d, md) < cos(size * 1.3)) {
		return vec4(0.0);
	}
	vec3 mx;
	vec3 my;
	vec2 q = body_q(d, md, size, mx, my);
	float r = length(q);
	if (r >= 1.0) {
		return vec4(0.0);
	}
	float z = sqrt(1.0 - r * r);
	vec3 n = normalize(mx * q.x + my * q.y - md * z);
	float lit = smoothstep(-0.08, 0.25, dot(n, sd));
	vec4 nz = textureLod(noise_tex, q * 0.35 + vec2(dir.x, dir.z), 0.0);
	float crater = smoothstep(0.15, 0.45, nz.b);
	vec3 c = colr * (0.55 + 0.45 * crater) * (0.75 + 0.5 * nz.r);
	c *= lit * pow(z, 0.25) + 0.03;
	return vec4(c, smoothstep(1.0, 0.97, r));
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	float hp = max(h, 0.0);
	vec3 sd = normalize(LIGHT0_DIRECTION);
	vec3 sun_col = LIGHT0_COLOR * LIGHT0_ENERGY;
	float sdot = dot(d, sd);
	float sfw = max(sdot, 0.0);
	bool cube = AT_CUBEMAP_PASS;
	// azimuth 0..1 (texture lookups along it use textureLod: the atan seam would break the mip choice)
	float az = atan(d.x, d.z) * 0.15915494 + 0.5;

	// --- scattering gradient
	vec3 col = mix(horizon_color, mid_color, smoothstep(0.0, 0.32, hp));
	col = mix(col, zenith_color, smoothstep(0.18, 0.95, hp));
	float mie = pow(sfw, 5.0) * 0.55 + pow(sfw, 28.0) * 0.9;
	col += mie_color * mie * mie_amount * (0.35 + 0.65 * (1.0 - hp));
	col *= 1.0 - 0.12 * pow(max(-sdot, 0.0), 2.0) * hp;  // the anti-solar sky is a little darker

	// --- stars, only where the sky is dark
	if (!cube && star_amount > 0.0 && h > 0.02) {
		vec3 sp = d * 260.0;
		vec3 cell = floor(sp);
		float s = hash13(cell);
		if (s > 0.9965) {
			vec3 off = vec3(hash13(cell + 17.1), hash13(cell + 41.7), hash13(cell + 73.3)) * 0.6 + 0.2;
			float dd = length(fract(sp) - off);
			float tw = 0.7 + 0.3 * sin(TIME * (1.5 + s * 40.0) + s * 300.0);
			float vis = star_amount * smoothstep(0.22, 0.03, lum(col)) * smoothstep(0.02, 0.2, h);
			vec3 sc = mix(vec3(1.0, 0.85, 0.7), vec3(0.75, 0.85, 1.0), hash13(cell + 5.0));
			col += sc * smoothstep(0.22, 0.0, dd) * (s - 0.9965) / 0.0035 * vis * tw * 1.4;
		}
	}

	// --- bodies: gas giant / big moon with rings, two small moons
	float atm = 1.0 - smoothstep(0.0, 0.35, hp);   // how much of the low sky's haze veils them
	if (moon_size > 0.0 && h > -0.05) {
		vec3 md = normalize(moon_dir);
		if (dot(d, md) > cos(moon_size * 2.4)) {
			vec3 mx;
			vec3 my;
			vec2 q = body_q(d, md, moon_size, mx, my);
			float r = length(q);
			// ring plane (tilted ellipse); its back half is hidden by the planet
			float ry = q.y - q.x * ring_tilt * 0.35;
			vec2 rq = vec2(q.x, ry * 3.4);
			float rr = length(rq);
			float ring_a = 0.0;
			vec3 ring_c = vec3(0.0);
			if (moon_ring > 0.0) {
				float bands = textureLod(noise_tex, vec2(rr * 0.9, 0.31), 0.0).g;
				ring_a = smoothstep(1.32, 1.36, rr) * smoothstep(2.15, 2.05, rr) * moon_ring;
				ring_a *= 0.35 + 0.65 * smoothstep(0.3, 0.7, bands) * (1.0 - 0.7 * smoothstep(1.66, 1.68, rr) * smoothstep(1.74, 1.72, rr));
				ring_c = mix(moon_color_b, moon_color_a, bands) * (0.55 + 0.6 * max(dot(sd, normalize(mx * 0.2 + my + md * 0.1)), 0.15));
			}
			bool ring_front = ry < 0.0;
			if (!ring_front || r >= 1.0) {
				col = mix(col, col * 0.5 + ring_c, ring_a * (1.0 - atm * 0.6));
			}
			if (r < 1.0) {
				float z = sqrt(1.0 - r * r);
				vec3 n = normalize(mx * q.x + my * q.y - md * z);
				float lit = smoothstep(-0.12, 0.35, dot(n, sd));
				vec3 mc;
				if (moon_bands > 0.5) {
					float lat = q.y / max(z, 0.2) * 0.25 + q.y * 0.6;
					float sw = textureLod(noise_tex, vec2(q.x * 0.12 + lat * 0.08, lat * 1.1 + 0.2), 0.0).r;
					float storm = textureLod(noise_tex, q * 0.6 + 0.37, 0.0).b;
					mc = mix(moon_color_b, moon_color_a, smoothstep(0.25, 0.75, sw + sin(lat * 16.0 + sw * 5.0) * 0.18));
					mc = mix(mc, moon_color_b * 0.6, smoothstep(0.08, 0.0, storm) * 0.8);
				} else {
					vec4 nz = textureLod(noise_tex, q * 0.3 + 0.13, 0.0);
					mc = mix(moon_color_b, moon_color_a, smoothstep(0.2, 0.8, nz.r)) * (0.6 + 0.4 * smoothstep(0.1, 0.4, nz.b));
				}
				// ring shadow band across the disc, thin atmosphere rim
				if (moon_ring > 0.0) {
					mc *= 1.0 - 0.45 * smoothstep(0.06, 0.0, abs(ry + 0.12)) * moon_ring;
				}
				vec3 m = mc * (lit * pow(z, 0.3) + 0.04) + moon_color_a * pow(1.0 - z, 4.0) * lit * 0.4;
				float a = smoothstep(1.0, 0.985, r) * (1.0 - atm * 0.7);
				col = mix(col, col * 0.3 + m, a);
			}
			if (ring_front && r < 1.0) {
				col = mix(col, col * 0.5 + ring_c, ring_a * (1.0 - atm * 0.6));
			}
		}
	}
	if (moon2_size > 0.0 && h > -0.02) {
		vec4 m = rocky(d, moon2_dir, moon2_size, moon2_color, sd);
		col = mix(col, col * 0.35 + m.rgb, m.a * (1.0 - atm * 0.75));
	}
	if (moon3_size > 0.0 && h > -0.02) {
		vec4 m = rocky(d, moon3_dir, moon3_size, moon3_color, sd);
		col = mix(col, col * 0.35 + m.rgb, m.a * (1.0 - atm * 0.75));
	}

	// --- sun disc(s) (behind the clouds); the radiance pass leaves the hot disc out (the light already lights)
	float disc = smoothstep(cos(sun_size * 1.2), cos(sun_size), sdot);
	if (!cube) {
		col += sun_col * disc * 7.0;
	}
	if (sun2_size > 0.0) {
		float s2 = dot(d, normalize(sun2_dir));
		col += sun2_color * (smoothstep(cos(sun2_size * 1.3), cos(sun2_size), s2) * (cube ? 1.0 : 5.0)
			+ pow(max(s2, 0.0), 300.0) * 0.6 + pow(max(s2, 0.0), 40.0) * 0.12);
	}

	// --- clouds
	float cov_total = 0.0;
	if (h > 0.0) {
		vec2 w = TIME * wind;
		// high cirrus: stretched streaks on a high plane
		if (cirrus_amount > 0.0) {
			vec2 cu = d.xz / (h + 0.32) * 0.045;
			// wisps: thin filaments along the iso-lines of a warped fbm, in patches
			float wn = texture(noise_tex, cu * 1.7 + w * 0.6).r + texture(noise_tex, cu * 5.3 - w).g * 0.15;
			float br = texture(noise_tex, cu * 0.6 - w * 0.3 + 0.4).r;
			float fil = 1.0 - smoothstep(0.0, 0.045, abs(fract(wn * 3.0) - 0.5) * 0.5);
			float ci = fil * smoothstep(0.45, 0.7, br) * cirrus_amount;
			ci *= smoothstep(0.0, 0.18, h);
			vec3 cc = mix(cloud_shade, cloud_lit, 0.75) * (0.9 + 0.5 * pow(sfw, 6.0)) * (0.35 + 0.65 * LIGHT0_ENERGY);
			col = mix(col, cc, ci * 0.55);
			cov_total = ci * 0.4;
		}
		// low deck: fbm density on a plane, one light step toward the sun
		if (cloud_cover > 0.0) {
			vec2 cu = d.xz / (h + 0.1) * 0.06 * cloud_scale;
			float c0 = texture(noise_tex, cu + w).r;
			float c1 = texture(noise_tex, cu * 2.7 - w * 1.4 + 0.31).r;
			float c2 = cube ? 0.5 : texture(noise_tex, cu * 8.3 + w * 2.1).g;
			float bank = texture(noise_tex, cu * 0.23 + w * 0.5 + 0.71).r;  // cloud banks and clear gaps
			float dens = c0 * 0.62 + c1 * 0.28 + c2 * 0.1 + (bank - 0.5) * 0.5;
			float th = 1.0 - cloud_cover;
			float cov = smoothstep(th, th + 0.2, dens);
			if (cov > 0.001) {
				vec2 so = normalize(sd.xz + vec2(1e-4)) * 0.035 / (0.3 + sd.y);
				float l0 = texture(noise_tex, cu + so + w).r;
				float l1 = texture(noise_tex, (cu + so) * 2.7 - w * 1.4 + 0.31).r;
				float dl = l0 * 0.62 + l1 * 0.28 + c2 * 0.1 + (bank - 0.5) * 0.5;
				float occl = clamp((dl - th) * 3.5 * cloud_density, 0.0, 1.0);
				float light = exp(-occl * 2.2) * (1.0 - 0.35 * smoothstep(th + 0.1, th + 0.4, dens));
				float rim = cov * (1.0 - cov) * 4.0 * pow(sfw, 4.0);
				vec3 cc = mix(cloud_shade, cloud_lit * (0.4 + 0.6 * LIGHT0_COLOR), light);
				cc *= 0.45 + 0.55 * LIGHT0_ENERGY;
				cc += sun_col * rim * 0.6 + mie_color * pow(sfw, 12.0) * light * 0.5;
				// clouds near the horizon sink into the haze
				cc = mix(cc, haze_color, (1.0 - smoothstep(0.0, 0.3, h)) * 0.55);
				cov *= smoothstep(0.0, 0.07, h);
				col = mix(col, cc, cov);
				cov_total = max(cov_total, cov);
			}
		}
	}

	// below the horizon (mostly hidden by the HorizonArt terrain): the hazy floor
	if (h < 0.0) {
		col = mix(haze_color, floor_color, 1.0 - exp(h * 14.0));
	}

	// --- the farthest range: a silhouette band painted into the sky (an impostor far beyond the geometry)
	if (range_height > 0.0 && h < range_height * 1.3) {
		float n1 = textureLod(noise_tex, vec2(az * 3.0, 0.11), 0.0).r;
		float n2 = textureLod(noise_tex, vec2(az * 11.0, 0.53), 0.0).r;
		float n3 = textureLod(noise_tex, vec2(az * 37.0, 0.79), 1.0).r;
		float ridge = 1.0 - abs(n2 * 2.0 - 1.0);
		float e = range_height * (0.18 + 0.75 * pow(n1, 1.6) + 0.35 * ridge * ridge + 0.1 * n3);
		float in_r = smoothstep(e + 0.0012, e - 0.0012, h);
		if (in_r > 0.0) {
			float depth = clamp((e - h) / max(e, 1e-3), 0.0, 1.0);
			// lit slopes: the side of a peak facing the sun's azimuth reads a little brighter
			float e2 = textureLod(noise_tex, vec2(az * 11.0 + 0.004, 0.53), 0.0).r;
			float facing = clamp((e2 - n2) * 40.0 * sign(dot(vec2(d.z, -d.x), sd.xz)), -1.0, 1.0);
			vec3 rc = range_color * (0.85 + 0.25 * facing + 0.2 * n3) * (0.6 + 0.4 * LIGHT0_ENERGY);
			rc = mix(rc, haze_color, range_haze + (1.0 - range_haze) * 0.5 * depth);
			col = mix(col, rc, in_r);
		}
	}

	// --- horizon haze + dust strata
	float hv = textureLod(noise_tex, vec2(az * 4.0, 0.37), 0.0).r;
	float band = exp(-hp / (haze_height * (0.6 + 0.8 * hv)));
	if (dust_strata > 0.0 && !cube) {
		float strata = textureLod(noise_tex, vec2(h * 30.0 + 0.2, az * 2.0 + TIME * wind.x * 0.15), 0.0).a;
		band *= 1.0 - dust_strata * 0.6 * smoothstep(0.35, 0.75, strata) * smoothstep(0.0, 0.02, hp);
	}
	vec3 hc = haze_color * (1.0 + mie_color * pow(sfw, 6.0) * 0.5);
	col = mix(col, hc, clamp(band * haze_amount, 0.0, 1.0));

	// --- glare (over everything; dimmed where a thick cloud covers the sun)
	float g = (pow(sfw, 80.0) * 0.9 + pow(sfw, 600.0) * 2.5) * sun_glare;
	col += sun_col * g * (1.0 - cov_total * 0.7);

	COLOR = col * energy;
}
