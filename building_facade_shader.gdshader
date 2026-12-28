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
			// Photorealistic PBR Facade with Mirrored Seamless Horizontal Tiling & Upper-Floor Continuity (zero slice lines!)
			float raw_u = horiz / tile_size;
			float mir_u = 1.0 - abs(fract(raw_u * 0.5) * 2.0 - 1.0);
			float y_norm = max(world_pos.y, 0.0) / tile_size;
			// Ground floor uses bottom of photo (storefronts); upper floors seamlessly loop upper window stories only!
			float v_coord = (y_norm < 1.0) ? (1.0 - y_norm) : (0.76 - fract((y_norm - 1.0) * 1.35) * 0.72);
			vec2 uv = vec2(mir_u, clamp(v_coord, 0.02, 0.98));
			vec3 alb = texture(tex_albedo, uv).rgb;
			float luma = dot(alb, vec3(0.299, 0.587, 0.114));
			float rgh = has_pbr_detail ? texture(tex_roughness, uv).r : mix(0.12, 0.76, smoothstep(0.18, 0.55, luma));
			float met = has_pbr_detail ? texture(tex_metalness, uv).r : mix(0.64, 0.08, smoothstep(0.18, 0.55, luma));

			if (has_pbr_detail) {
				NORMAL_MAP = texture(tex_normal, uv).rgb;
				NORMAL_MAP_DEPTH = 1.35;
			}

			// Subtle architectural weathering & floor-by-floor tonal variation (eliminates visible tiling!)
			float floor_id = floor(world_pos.y / 3.8);
			float bay_id = floor(horiz / 4.2);
			float tile_var = hash(vec2(bay_id + floor(world_pos.x * 0.05), floor_id));
			alb *= mix(0.88, 1.08, tile_var);

			// Contact Ambient Occlusion at sidewalk base (anchors buildings realistically to the street!)
			alb *= mix(0.46, 1.06, ground_ao);

			// Photorealistic Glass Window Reflection (upper twilight sky + lower neon street bounce!)
			float glass_mask = smoothstep(0.44, 0.14, rgh);
			float b_fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
			vec3 sky_refl = mix(vec3(0.22, 0.38, 0.62), vec3(1.0, 0.72, 0.44), clamp(world_pos.y / 55.0, 0.0, 1.0));
			vec3 street_neon = mix(vec3(0.16, 0.68, 0.92), vec3(0.96, 0.54, 0.24), hash(vec2(bay_id, 3.1)));
			vec3 env_refl = mix(street_neon * 0.55, sky_refl, smoothstep(3.0, 22.0, world_pos.y));
			alb = mix(alb, env_refl, glass_mask * (0.18 + b_fresnel * 0.64));

			ALBEDO = alb;
			METALLIC = clamp(max(met, glass_mask * 0.76), 0.0, 0.92);
			ROUGHNESS = clamp(mix(rgh, 0.06, glass_mask * 0.65), 0.05, 0.88);
			SPECULAR = 0.90;
			if (has_emission) {
				vec3 em = texture(tex_emission, uv).rgb;
				// Natural warm apartment vs cool office interior light variation per window room!
				vec3 room_tint = mix(vec3(1.08, 0.86, 0.58), vec3(0.82, 0.94, 1.08), step(0.58, tile_var));
				float room_on = mix(0.42, 1.35, smoothstep(0.22, 0.85, tile_var));
				float shop_boost = mix(1.45, 1.0, smoothstep(0.0, 5.0, world_pos.y));
				EMISSION = em * room_tint * room_on * shop_boost * 1.45;
			} else {
				// Auto-extract glowing warm lit windows & storefronts directly from US building photographs!
				float warm_lit = smoothstep(0.42, 0.72, luma) * smoothstep(0.04, 0.22, alb.r - alb.b * 0.75);
				float shop_boost = mix(1.65, 1.0, smoothstep(0.0, 4.8, world_pos.y));
				EMISSION = alb * warm_lit * shop_boost * 1.35;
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
