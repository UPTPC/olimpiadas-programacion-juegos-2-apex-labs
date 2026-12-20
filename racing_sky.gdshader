shader_type sky;

// Cinematic Apex Velocity Blue-Hour Urban Sky Shader
// time_mode: 0.0 = Blue-Hour Dusk (Default — exact Apex Velocity look!), 1.0 = Golden Sunset, 2.0 = Bright Day

uniform float time_mode = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i + vec2(0.0, 0.0)), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = rot * p * 2.04;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float y = dir.y;

	float w_dusk   = clamp(1.0 - time_mode, 0.0, 1.0);
	float w_sunset = clamp(1.0 - abs(time_mode - 1.0), 0.0, 1.0);
	float w_day    = clamp(time_mode - 1.0, 0.0, 1.0);

	// Rich Apex Velocity Blue-Hour Sky (steel-indigo zenith, luminous slate-blue mid, crisp cool-blue horizon)
	vec3 zenith = vec3(0.06, 0.12, 0.26) * w_dusk
		+ vec3(0.14, 0.18, 0.38) * w_sunset
		+ vec3(0.11, 0.38, 0.82) * w_day;

	vec3 mid = vec3(0.18, 0.30, 0.52) * w_dusk
		+ vec3(0.58, 0.32, 0.36) * w_sunset
		+ vec3(0.36, 0.66, 0.94) * w_day;

	vec3 horiz = vec3(0.42, 0.56, 0.76) * w_dusk
		+ vec3(0.96, 0.54, 0.28) * w_sunset
		+ vec3(0.78, 0.88, 0.96) * w_day;

	vec3 col = mix(horiz, mid, smoothstep(0.0, 0.24, max(y, 0.0)));
	col = mix(col, zenith, smoothstep(0.18, 0.78, max(y, 0.0)));

	// Subtle warm city horizon glow at blue-hour
	if (w_dusk > 0.05) {
		float hglow = exp(-max(y, 0.0) * 12.0);
		col += vec3(0.28, 0.18, 0.12) * hglow * 0.45 * w_dusk;
	}

	// Sun / dusk glow
	vec3 sun_dir = normalize(
		vec3(-0.55, 0.14, -0.82) * w_dusk
		+ vec3(0.72, 0.16, -0.67) * w_sunset
		+ vec3(0.45, 0.56, -0.68) * w_day
	);
	float sdot = max(dot(dir, sun_dir), 0.0);
	vec3 halo = vec3(0.62, 0.74, 0.95) * w_dusk
		+ vec3(1.0, 0.52, 0.24) * w_sunset
		+ vec3(1.0, 0.94, 0.78) * w_day;
	col += halo * pow(sdot, 8.0) * (0.20 + w_sunset * 0.32);
	col += vec3(1.0, 0.96, 0.90) * smoothstep(0.997, 0.9994, sdot) * (0.32 + w_day * 0.48 + w_sunset * 0.42);

	// Soft realistic evening/day clouds
	if (y > 0.02) {
		// Static clouds: using TIME forced the sky + radiance cubemap to re-render EVERY frame (very slow on WebGL2)
		vec2 cuv = dir.xz / (y + 0.24) * 1.15;
		float n = fbm(cuv);
		float cm = smoothstep(0.45, 0.78, n) * smoothstep(0.02, 0.16, y);
		vec3 cl = vec3(0.56, 0.66, 0.80) * w_dusk
			+ vec3(1.0, 0.68, 0.44) * w_sunset
			+ vec3(0.98, 0.99, 1.0) * w_day;
		col = mix(col, cl, cm * 0.65);
	}

	if (y < 0.0) {
		vec3 ground_b = vec3(0.08, 0.12, 0.18) * w_dusk
			+ vec3(0.24, 0.18, 0.18) * w_sunset
			+ vec3(0.24, 0.36, 0.44) * w_day;
		col = mix(horiz * 0.55, ground_b, smoothstep(0.0, -0.18, y));
	}

	COLOR = col;
}
