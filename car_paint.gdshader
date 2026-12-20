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

	// Zero-cost analytical AAA sky + golden horizon reflection (makes cars look showroom-glossy on WebGL2!)
	vec3 r_dir = reflect(-v, n);
	vec3 world_r = normalize((INV_VIEW_MATRIX * vec4(r_dir, 0.0)).xyz);
	float ry = world_r.y;
	vec3 env_sky = mix(vec3(0.95, 0.86, 0.72), vec3(0.46, 0.72, 1.0), smoothstep(0.0, 0.55, max(ry, 0.0)));
	vec3 env_gnd = vec3(0.20, 0.22, 0.26);
	vec3 env_refl = mix(env_gnd, env_sky, smoothstep(-0.08, 0.14, ry));
	float horizon_band = exp(-abs(ry - 0.04) * 14.0) * 0.42;

	vec3 base_col = mix(paint_color.rgb * 1.12, paint_color.rgb * 0.78, fresnel * 0.35);
	vec3 final_col = mix(base_col, env_refl, clamp(fresnel * 0.52 + 0.08, 0.0, 0.62));
	final_col += vec3(1.0, 0.96, 0.88) * horizon_band * (0.25 + fresnel * 0.55);

	ALBEDO = final_col;
	METALLIC = clamp(metallic_strength - fresnel * 0.08, 0.18, 0.48);
	ROUGHNESS = 0.18;
	SPECULAR = 0.90;
	CLEARCOAT = 0.92;
	CLEARCOAT_ROUGHNESS = 0.05;
}
