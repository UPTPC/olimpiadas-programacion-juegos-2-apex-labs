shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Photorealistic Animated Mediterranean Coastal Ocean Shader:
// Multi-directional scrolling wave normals + Fresnel sky reflection + deep turquoise water.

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

float wave_height(vec2 p, float t) {
	float w1 = noise(p * 0.12 + vec2(t * 0.32, t * 0.18)) * 0.55;
	float w2 = noise(p * 0.31 + vec2(-t * 0.45, t * 0.28)) * 0.30;
	float w3 = noise(p * 0.85 + vec2(t * 0.65, -t * 0.50)) * 0.15;
	return w1 + w2 + w3;
}

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float t = TIME;

	float h  = wave_height(p, t);
	float hx = wave_height(p + vec2(0.35, 0.0), t);
	float hz = wave_height(p + vec2(0.0, 0.35), t);

	vec3 n_pert = normalize(vec3((h - hx) * 1.45, 1.0, (h - hz) * 1.45));
	NORMAL = normalize(NORMAL + (TANGENT * n_pert.x + BINORMAL * n_pert.z) * 0.42);

	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 4.0);

	vec3 deep_navy  = vec3(0.015, 0.12, 0.24);
	vec3 coastal_tq = vec3(0.04, 0.34, 0.46);
	vec3 sky_refl   = vec3(0.56, 0.78, 0.94);

	float shore_mix = smoothstep(-280.0, -45.0, world_pos.x);
	vec3 water_col = mix(deep_navy, coastal_tq, shore_mix * 0.75 + h * 0.25);
	water_col = mix(water_col, sky_refl, fresnel * 0.78);

	// Subtle whitecap foam near shoreline & wave crests
	float foam = smoothstep(0.76, 0.90, h) * shore_mix * 0.35;
	water_col = mix(water_col, vec3(0.92, 0.96, 0.98), foam);

	ALBEDO = water_col;
	METALLIC = 0.12;
	ROUGHNESS = clamp(0.06 + foam * 0.45, 0.04, 0.55);
	SPECULAR = 0.95;
}
