shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Photorealistic Circuit Safety Barrier Shader:
// Concrete Jersey base + vertical panel seams + rubber tire scuff marks + corrugated Armco steel top rail.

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

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float along = (world_pos.x + world_pos.z) * 0.25;
	float h = clamp(world_pos.y / 1.35, 0.0, 1.0);

	float grain = noise(vec2(along * 18.0, h * 26.0));
	float scuff = smoothstep(0.58, 0.84, noise(vec2(along * 2.2, h * 3.5))) * smoothstep(0.15, 0.45, h) * smoothstep(0.75, 0.45, h);
	float seam = smoothstep(0.96, 0.995, fract(along * 0.45));

	// Weathered dark urban concrete street parapet & steel guardrail (real city street look!)
	float is_steel = step(0.56, h) * step(h, 0.90);
	float armco_rib = sin(h * 56.0) * 0.5 + 0.5;

	vec3 concrete = vec3(0.24, 0.25, 0.27) * (0.86 + 0.22 * grain);
	concrete = mix(concrete, vec3(0.11, 0.12, 0.13), seam * 0.55);
	concrete = mix(concrete, vec3(0.08, 0.08, 0.09), scuff * 0.48);

	// Subtle dark steel top coping (no bright toy stripes!)
	float is_stripe = step(0.90, h);
	vec3 stripe_col = vec3(0.18, 0.20, 0.23);

	vec3 steel = vec3(0.32, 0.35, 0.39) * (0.80 + 0.30 * armco_rib);

	// Grounded base AO where concrete barrier meets asphalt + subtle reflective highway markers every ~8m!
	float base_ao = mix(0.52, 1.0, smoothstep(0.0, 0.22, h));
	float refl_band = step(0.68, h) * step(h, 0.77) * step(0.92, fract(along * 0.42));
	vec3 refl_col = mix(vec3(1.0, 0.68, 0.14), vec3(0.18, 0.92, 1.0), step(0.5, fract(along * 0.21)));

	vec3 col = mix(concrete, steel, is_steel);
	col = mix(col, stripe_col, is_stripe);
	col *= base_ao;
	col = mix(col, refl_col, refl_band);

	ALBEDO = col;
	EMISSION = refl_col * refl_band * 2.2;
	METALLIC = mix(0.05, 0.86, is_steel);
	ROUGHNESS = mix(0.82, 0.22, is_steel);
	SPECULAR = mix(0.38, 0.88, is_steel);
}
