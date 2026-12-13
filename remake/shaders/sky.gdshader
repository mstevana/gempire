// Planet sky: gradient + sun disc/halo + drifting cloud layer + an optional big moon / gas giant + faint stars.
shader_type sky;
render_mode use_debanding;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 zenith_color : source_color = vec3(0.22, 0.36, 0.55);
uniform vec3 horizon_color : source_color = vec3(0.8, 0.72, 0.62);
uniform vec3 ground_color : source_color = vec3(0.35, 0.3, 0.26);
uniform float horizon_sharpness = 3.0;
uniform vec3 sun_tint : source_color = vec3(1.0, 0.9, 0.75);
uniform float sun_size = 0.012;
uniform float sun_halo = 0.35;
uniform vec3 cloud_color : source_color = vec3(0.95, 0.88, 0.8);
uniform float cloud_amount = 0.4;
uniform float cloud_speed = 0.004;
uniform vec3 moon_dir = vec3(-0.5, 0.35, -0.8);
uniform float moon_size = 0.0;          // angular radius (radians), 0 = none
uniform vec3 moon_color_a : source_color = vec3(0.8, 0.7, 0.6);
uniform vec3 moon_color_b : source_color = vec3(0.5, 0.4, 0.35);
uniform float moon_ring = 0.0;
uniform float star_amount = 0.0;
uniform float energy = 1.0;

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	float t = pow(1.0 - clamp(h, 0.0, 1.0), horizon_sharpness);
	vec3 col = mix(zenith_color, horizon_color, t);
	if (h < 0.0) {
		col = mix(horizon_color, ground_color, 1.0 - exp(h * 12.0));
	}
	// sun
	vec3 sd = normalize(LIGHT0_DIRECTION);
	float sdot = max(dot(d, sd), 0.0);
	float disc = smoothstep(cos(sun_size * 1.15), cos(sun_size), sdot);
	col += sun_tint * (pow(sdot, 8.0) * sun_halo * 0.6 + pow(sdot, 64.0) * sun_halo) * LIGHT0_ENERGY * 0.5;
	// big moon / gas giant (drawn behind clouds)
	if (moon_size > 0.0 && h > -0.02) {
		vec3 md = normalize(moon_dir);
		float ang = acos(clamp(dot(d, md), -1.0, 1.0));
		if (ang < moon_size * 1.8) {
			vec3 up = abs(md.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
			vec3 mx = normalize(cross(up, md));
			vec3 my = cross(md, mx);
			vec2 q = vec2(dot(d, mx), dot(d, my)) / sin(moon_size);
			float r = length(q);
			if (r < 1.0) {
				float z = sqrt(1.0 - r * r);
				vec3 n = normalize(mx * q.x + my * q.y + md * z * -1.0);
				float lit = clamp(dot(-n, sd) * 0.9 + 0.12, 0.0, 1.0);
				float band = texture(noise_tex, vec2(q.x * 0.15 + q.y * 0.05, q.y * 1.3 + 0.2)).r;
				vec3 mc = mix(moon_color_b, moon_color_a, smoothstep(0.3, 0.7, band + sin(q.y * 9.0) * 0.12));
				float limb = pow(z, 0.35);
				vec3 m = mc * lit * limb;
				float haze = t * 0.65;
				col = mix(col, m + col * 0.25, smoothstep(1.0, 0.985, r) * (1.0 - haze));
			} else if (moon_ring > 0.0) {
				// thin tilted ring
				vec2 rq = vec2(q.x, q.y * 3.2 + q.x * 0.9);
				float rr = length(rq);
				float ring = smoothstep(1.35, 1.4, rr) * smoothstep(1.75, 1.68, rr) * moon_ring;
				col = mix(col, moon_color_a * 0.9, ring * (1.0 - t * 0.6));
			}
		}
	}
	// stars (only visible where the sky is dark)
	if (star_amount > 0.0 && h > 0.0) {
		vec3 sp = floor(d * 380.0);
		float s = fract(sin(dot(sp, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		col += vec3(step(0.9985, s)) * star_amount * (1.0 - t);
	}
	// clouds: two octaves projected on a dome
	if (h > 0.0 && cloud_amount > 0.0) {
		vec2 uv = d.xz / (h + 0.18);
		float c1 = texture(noise_tex, uv * 0.07 + TIME * cloud_speed).r;
		float c2 = texture(noise_tex, uv * 0.23 - TIME * cloud_speed * 1.7).g;
		float c = smoothstep(0.52, 0.8, c1 * 0.8 + c2 * 0.3) * cloud_amount;
		c *= smoothstep(0.0, 0.12, h);
		vec3 cc = cloud_color * (0.75 + 0.35 * pow(sdot, 4.0));
		col = mix(col, cc, c);
	}
	col += sun_tint * disc * 6.0;
	COLOR = col * energy;
}
