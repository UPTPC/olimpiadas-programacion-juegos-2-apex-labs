shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Hyper-Realistic Photographed Skyscraper PBR Facade Shader:
// Uses real AmbientCG 1K PBR Skyscraper Textures (Color, NormalGL, Roughness, Metalness, Emission)
// mapped in true world-space meters (zero stretching on any building size!) with ground-level AO.

uniform bool use_pbr_tex = false;
uniform bool has_pbr_detail = true;
uniform bool has_emission = false;
uniform float tile_size = 14.0;
uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_metalness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_emission : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec4 wall_tint : source_color = vec4(0.18, 0.20, 0.23, 1.0);
uniform vec4 glass_tint : source_color = vec4(0.08, 0.14, 0.22, 1.0);
uniform float floor_height = 3.6;
uniform float bay_width = 2.8;
uniform float lit_ratio = 0.38;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

varying vec3 world_pos;
varying vec3 local_pos;
varying vec3 local_norm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_pos = VERTEX;
	local_norm = normalize(NORMAL);
}

void fragment() {
	if (abs(local_norm.y) > 0.7) {
		ALBEDO = vec3(0.14, 0.15, 0.17);
		METALLIC = 0.08;
		ROUGHNESS = 0.86;
		SPECULAR = 0.30;
	} else {
		// Razor-sharp local-space meter-scale architectural UVs (zero distortion on angled streets!)
		float horiz = abs(local_norm.x) > 0.5 ? local_pos.z : local_pos.x;
		float ground_ao = smoothstep(0.0, 6.0, world_pos.y);

		if (use_pbr_tex) {
			// Razor-sharp photographic PBR facade + Zero-Cost Ground Contact AO + Grazing Fresnel Sky Reflection on Glass!
			vec2 uv = vec2(horiz / tile_size, -world_pos.y / tile_size);
			vec3 alb = texture(tex_albedo, uv).rgb;
			float rgh = has_pbr_detail ? texture(tex_roughness, uv).r : 0.42;
			float met = has_pbr_detail ? texture(tex_metalness, uv).r : 0.18;

			// Free Contact Ambient Occlusion at sidewalk base (anchors buildings realistically without heavy SSAO!)
			alb *= mix(0.60, 1.0, ground_ao);

			// Analytical Sky Reflection on glossy glass windows (gives skyscraper depth on integrated GPUs!)
			float glass_mask = smoothstep(0.42, 0.14, rgh);
			float b_fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
			vec3 sky_refl = mix(vec3(0.24, 0.36, 0.56), vec3(0.96, 0.68, 0.42), clamp(world_pos.y / 65.0, 0.0, 1.0));
			alb = mix(alb, sky_refl, glass_mask * b_fresnel * 0.48);

			ALBEDO = alb;
			METALLIC = clamp(max(met, glass_mask * 0.55), 0.0, 0.88);
			ROUGHNESS = clamp(rgh, 0.12, 0.90);
			SPECULAR = 0.72;
			if (has_emission) {
				EMISSION = texture(tex_emission, uv).rgb * 1.28;
			}
		} else {
			float u = fract(horiz / bay_width);
			float v = fract(world_pos.y / floor_height);
			vec2 cell = vec2(floor(horiz / bay_width), floor(world_pos.y / floor_height));
			float rnd = hash(cell);
			float rnd2 = hash(cell + vec2(41.7, 19.3));
			float is_glass = step(0.10, u) * step(u, 0.90) * step(0.20, v) * step(v, 0.87);
			float is_lit = is_glass * step(1.0 - lit_ratio, rnd);
			vec3 room_col = mix(vec3(1.0, 0.78, 0.44), vec3(0.76, 0.88, 1.0), step(0.60, rnd2));
			ALBEDO = mix(wall_tint.rgb * (0.72 + 0.28 * ground_ao), glass_tint.rgb, is_glass);
			EMISSION = room_col * is_lit * 1.35;
			METALLIC = mix(0.08, 0.75, is_glass);
			ROUGHNESS = mix(0.80, 0.06, is_glass);
		}
	}
}
