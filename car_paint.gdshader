shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Photorealistic Automotive Metallic Clearcoat Paint Shader:
// Two-tone Fresnel depth + micro metallic sparkle flakes + mirror clearcoat.

uniform vec4 paint_color : source_color = vec4(0.86, 0.06, 0.08, 1.0);
uniform float metallic_strength = 0.78;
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
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.2);

	// Clean liquid-metallic automotive paint (zero noisy pixel flake dots!)
	vec3 base_col = mix(paint_color.rgb * 1.04, paint_color.rgb * 0.48, fresnel * 0.68);

	ALBEDO = base_col;
	METALLIC = clamp(metallic_strength - fresnel * 0.16, 0.30, 0.90);
	ROUGHNESS = 0.14;
	SPECULAR = 0.85;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.04;
}
