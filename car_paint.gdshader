shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Photorealistic Automotive Metallic Clearcoat Paint Shader:
// Two-tone Fresnel depth + micro metallic sparkle flakes + mirror clearcoat.

uniform vec4 paint_color : source_color = vec4(0.86, 0.06, 0.08, 1.0);
uniform float metallic_strength = 0.34;
uniform float flake_scale = 260.0;
uniform float flake_intensity = 0.14;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndotv = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.8);

	// Photorealistic studio + sky + golden horizon reflection + subtle metallic micro-flake sparkle
	vec3 r_dir = reflect(-v, n);
	vec3 world_r = normalize((INV_VIEW_MATRIX * vec4(r_dir, 0.0)).xyz);
	float ry = world_r.y;
	vec3 env_sky = mix(vec3(0.98, 0.90, 0.78), vec3(0.42, 0.74, 1.0), smoothstep(0.0, 0.52, max(ry, 0.0)));
	vec3 env_gnd = vec3(0.14, 0.16, 0.20);
	vec3 env_refl = mix(env_gnd, env_sky, smoothstep(-0.06, 0.12, ry));
	float horizon_band = exp(-abs(ry - 0.04) * 16.0) * 0.58;
	float top_studio = exp(-abs(ry - 0.68) * 10.0) * 0.34;
	float flake = hash31(floor(local_pos * flake_scale)) * flake_intensity * (0.4 + 0.6 * ndotv);

	vec3 base_col = mix(paint_color.rgb * 1.15, paint_color.rgb * 0.72, fresnel * 0.42) + vec3(flake);
	vec3 final_col = mix(base_col, env_refl, clamp(fresnel * 0.62 + 0.10, 0.0, 0.72));
	final_col += vec3(1.0, 0.97, 0.92) * (horizon_band * (0.30 + fresnel * 0.65) + top_studio);

	ALBEDO = final_col;
	METALLIC = clamp(metallic_strength + 0.14 - fresnel * 0.06, 0.26, 0.64);
	ROUGHNESS = 0.12;
	SPECULAR = 0.96;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.03;
}
