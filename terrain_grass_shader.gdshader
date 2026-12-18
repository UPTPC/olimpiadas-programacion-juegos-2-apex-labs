shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Photorealistic American Suburban Lawn & Coastal Meadow Shader
// Uses real photographed AmbientCG PBR Grass004 (Color + NormalGL + Roughness)
// with organic macro color variation and subtle mowed front-yard stripes!

uniform bool use_pbr_tex = false;
uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_roughness : filter_linear_mipmap_anisotropic, repeat_enable;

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
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.06;
		a *= 0.5;
	}
	return v;
}

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 uv_near = p * 0.28;
	vec2 uv_far  = p * 0.055;

	float macro = fbm(p * 0.022);
	float mow = sin(p.x * 0.42 + p.y * 0.14) * 0.5 + 0.5;

	vec3 col = mix(vec3(0.14, 0.24, 0.11), vec3(0.20, 0.30, 0.13), macro);
	float rough = 0.86;

	if (use_pbr_tex) {
		vec3 g_near = texture(tex_albedo, uv_near).rgb;
		vec3 g_far  = texture(tex_albedo, uv_far).rgb;
		col = mix(g_near, g_far, 0.30) * 0.92;
		// Subtle natural sun-baked / lush-shade macro variation + mowed lawn bands
		col *= mix(vec3(0.88, 0.94, 0.86), vec3(1.08, 1.04, 0.92), macro);
		col *= (0.94 + 0.10 * mow);
		rough = clamp(texture(tex_roughness, uv_near).r * 0.95, 0.65, 0.95);
		NORMAL_MAP = texture(tex_normal, uv_near).rgb;
		NORMAL_MAP_DEPTH = 0.95;
	} else {
		float blade = noise(p * 3.8) * 0.6 + noise(p * 11.5) * 0.4;
		col *= (0.85 + 0.25 * blade) * (0.94 + 0.10 * mow);
	}

	ALBEDO = col;
	METALLIC = 0.0;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
}
