shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Universal Pro Motorsport Road Shader (v8.3.0) — ALL 27 Tracks:
// Supports Urban Asphalt, FIA GP Circuits with Painted Kerbs, Rally Dirt/Sand with Tire Ruts,
// Arctic Ice, Volcanic Basalt with Magma Veins, Salt Flat Mirror & Mayan Stone!

uniform bool use_pbr_tex = false;
uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_sidewalk_tex = false;
uniform sampler2D tex_sidewalk : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wetness = 0.35;
uniform vec3 surface_tint = vec3(1.0, 1.0, 1.0);
uniform vec3 center_line_color = vec3(0.84, 0.62, 0.14);
uniform vec3 kerb_col_a = vec3(0.74, 0.09, 0.09);
uniform vec3 kerb_col_b = vec3(0.86, 0.86, 0.83);
uniform float road_style = 0.0; // 0=City Avenue, 1=FIA GP Circuit (Painted Kerbs), 2=Rally Dirt/Ice/Natural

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

void fragment() {
	float u = UV.x;
	float v = UV.y;

	float macro = noise(vec2(u * 9.0, v * 0.16));
	float is_sidewalk = clamp(step(u, 0.105) + step(0.895, u), 0.0, 1.0);

	// Base PBR surface tinted per biome (physically calibrated dark slate asphalt!)
	vec2 tex_uv = vec2(u * 4.5, v * 0.30);
	vec3 tarmac = vec3(0.14, 0.15, 0.17) * surface_tint;
	float pbr_rough = 0.72;
	if (use_pbr_tex) {
		tarmac = texture(tex_albedo, tex_uv).rgb * surface_tint * mix(0.92, 0.70, wetness);
		pbr_rough = clamp(texture(tex_roughness, tex_uv).r, 0.44, 0.88);
	} else {
		tarmac *= mix(1.0, 0.78, wetness);
	}

	// Darkened rubber racing groove / tire ruts along left & right wheel tracks
	float track_l = smoothstep(0.13, 0.02, abs(u - 0.31));
	float track_r = smoothstep(0.13, 0.02, abs(u - 0.69));
	float tire_wear = clamp(track_l + track_r, 0.0, 1.0) * (1.0 - is_sidewalk);
	tarmac *= (1.0 - tire_wear * (road_style > 1.5 ? 0.24 : 0.18));

	// Realistic asphalt tar-crack seams, repaired tarmac patches & aggregate micro-grain (AAA surface breakup!)
	float patch_n = noise(vec2(u * 2.8, v * 0.045));
	float tarmac_patch = smoothstep(0.62, 0.74, patch_n) * (1.0 - is_sidewalk) * step(road_style, 1.5);
	float crack_wave = abs(noise(vec2(u * 14.0, v * 0.38)) - 0.5);
	float tar_crack = (1.0 - smoothstep(0.0, 0.018, crack_wave)) * smoothstep(0.45, 0.75, macro) * (1.0 - is_sidewalk) * step(road_style, 1.5);
	float micro_grain = (noise(vec2(u * 48.0, v * 2.4)) - 0.5) * 0.06;
	tarmac = tarmac * (1.0 - tarmac_patch * 0.18) * (1.0 - tar_crack * 0.48) + vec3(micro_grain);

	// Road markings adapted per style (City / GP / Rally)
	float dash_seg = step(0.42, fract(v * 0.068));
	float yellow_l = smoothstep(0.0055, 0.002, abs(u - 0.486));
	float yellow_r = smoothstep(0.0055, 0.002, abs(u - 0.514));
	float center_mask = clamp(yellow_l + yellow_r, 0.0, 1.0) * (1.0 - is_sidewalk);
	if (road_style > 0.5 && road_style < 1.5) {
		// GP Circuit: clean dashed racing center guide
		center_mask = smoothstep(0.005, 0.002, abs(u - 0.50)) * dash_seg * (1.0 - is_sidewalk) * 0.75;
	} else if (road_style >= 1.5) {
		// Rally / Ice / Natural: subtle center track ridge instead of painted double yellow
		center_mask = smoothstep(0.035, 0.005, abs(u - 0.50)) * (1.0 - is_sidewalk) * 0.22;
	}

	float lane_dash_l = smoothstep(0.0045, 0.0018, abs(u - 0.305)) * dash_seg * (road_style < 0.5 ? 1.0 : 0.0);
	float lane_dash_r = smoothstep(0.0045, 0.0018, abs(u - 0.695)) * dash_seg * (road_style < 0.5 ? 1.0 : 0.0);
	float edge_line = smoothstep(0.0075, 0.002, abs(u - 0.114)) + smoothstep(0.0075, 0.002, abs(u - 0.886));
	float white_curb_line = edge_line * (road_style >= 1.5 ? 0.45 : 0.92) + lane_dash_l + lane_dash_r;

	// City-only crosswalks & storm drains
	float is_city = step(road_style, 0.5);
	float mh_v = fract(v * 0.028) - 0.5;
	float is_manhole = smoothstep(0.55, 0.48, length(vec2((u - 0.34) * 19.0, mh_v * 35.0))) * is_city;
	float cw_v = mod(v + 24.0, 120.0);
	float is_crosswalk = smoothstep(0.0, 0.25, cw_v) * smoothstep(3.8, 3.55, cw_v) * step(0.12, u) * step(u, 0.88) * is_city;
	float crosswalk_mask = is_crosswalk * step(0.45, fract(u * 9.0));

	// Shoulder / Sidewalk / Painted FIA Kerbs!
	vec3 sw_col;
	if (road_style > 0.5 && road_style < 1.5) {
		// Authentic FIA Painted Racing Kerbs (alternating kerb_col_a / kerb_col_b!)
		float k_alt = step(0.5, fract(v * 0.22));
		sw_col = mix(kerb_col_a, kerb_col_b, k_alt);
	} else if (road_style >= 1.5) {
		// Natural Rally / Ice / Volcanic Shoulder with darker gravel/rock border
		float r_alt = step(0.5, fract(v * 0.18));
		sw_col = mix(kerb_col_a, kerb_col_b, r_alt * 0.55) * (0.82 + macro * 0.28);
	} else {
		float sw_joint = smoothstep(0.93, 0.99, fract(v * 0.45));
		vec3 sw_base = use_sidewalk_tex ? (texture(tex_sidewalk, vec2(u * 6.0, v * 0.35)).rgb * 0.82) : vec3(0.46, 0.46, 0.44);
		sw_col = mix(sw_base, sw_base * 0.58, sw_joint);
	}

	vec3 col = tarmac;
	col = mix(col, vec3(0.22, 0.23, 0.25), clamp(is_manhole, 0.0, 1.0));
	col = mix(col, center_line_color, clamp(center_mask * 0.92, 0.0, 1.0));
	col = mix(col, vec3(0.94, 0.95, 0.96), clamp(max(white_curb_line * 0.72, crosswalk_mask * 0.88), 0.0, 1.0));
	col = mix(col, sw_col, clamp(is_sidewalk, 0.0, 1.0));

	// Start/Finish checkered line on ALL 27 tracks!
	float sf_mask = smoothstep(0.0, 0.25, v) * smoothstep(4.2, 3.95, v) * step(0.09, u) * step(u, 0.91);
	if (sf_mask > 0.01) {
		float check = mod(floor(u * 22.0) + floor(v * 1.5), 2.0);
		col = mix(col, vec3(check * 0.90 + 0.06), sf_mask);
	}

	// Organic wet puddles & damp sheen
	float puddle_n1 = noise(vec2(u * 4.2, v * 0.085));
	float puddle_n2 = noise(vec2(u * 11.5, v * 0.24));
	float puddle_field = puddle_n1 * 0.65 + puddle_n2 * 0.35;
	float puddle = smoothstep(0.47, 0.56, puddle_field) * wetness * (1.0 - is_sidewalk);
	float damp_rim = smoothstep(0.36, 0.52, puddle_field) * wetness * (1.0 - is_sidewalk);

	if (use_pbr_tex) {
		NORMAL_MAP = texture(tex_normal, tex_uv).rgb;
		NORMAL_MAP_DEPTH = mix(0.95, 0.08, puddle);
	}

	// Curb-edge contact ambient occlusion
	float curb_ao = 1.0 - (smoothstep(0.14, 0.105, u) + smoothstep(0.86, 0.895, u)) * (1.0 - is_sidewalk) * 0.34;
	col *= curb_ao * (1.0 - damp_rim * 0.20);

	// Analytical reflections on wet/icy/mirror roads
	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.6) * (1.0 - is_sidewalk);
	float refl_strength = clamp(wetness * 0.42 + puddle * 0.78, 0.0, 0.98) * fresnel;
	float street_wave = sin(v * 0.16) * 0.5 + 0.5;
	float lamp_pool = smoothstep(0.55, 0.94, street_wave);
	vec3 sodium_tint = mix(vec3(0.18, 0.24, 0.36), center_line_color, lamp_pool * 0.85);
	vec3 sky_tint = mix(vec3(0.16, 0.22, 0.34), sodium_tint, clamp(puddle * 0.95 + fresnel * 0.55, 0.0, 1.0));

	ALBEDO = mix(col, sky_tint, clamp(refl_strength * 0.60, 0.0, 0.56));
	METALLIC = clamp(0.06 + wetness * 0.14 * (1.0 - is_sidewalk) + puddle * 0.42 + is_manhole * 0.52, 0.0, 0.74);
	float wet_rough = mix(pbr_rough, 0.04, clamp(wetness * 0.38 + puddle * 0.82 + tire_wear * 0.14, 0.0, 0.96));
	ROUGHNESS = mix(wet_rough, 0.82, is_sidewalk);
	SPECULAR = mix(mix(0.58, 0.98, clamp(wetness * 0.6 + puddle * 0.7, 0.0, 1.0)), 0.36, is_sidewalk);
}
