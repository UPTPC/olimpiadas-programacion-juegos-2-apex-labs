shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Photorealistic Urban Street Asphalt Shader with Real AmbientCG PBR Textures:
// Real 1K/2K Asphalt Color + NormalGL + Roughness layered with wet reflective puddles,
// double yellow street lines, zebra crosswalks, urban concrete curbs & checkered finish.

uniform bool use_pbr_tex = false;
uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_sidewalk_tex = false;
uniform sampler2D tex_sidewalk : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wetness = 0.62;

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

float asphalt_height(vec2 uv) {
	float h = noise(vec2(uv.x * 24.0, uv.y * 2.5)) * 0.65;
	h += noise(vec2(uv.x * 64.0, uv.y * 6.5)) * 0.35;
	return h;
}

void fragment() {
	float u = UV.x;
	float v = UV.y;

	float h_c = asphalt_height(vec2(u, v));
	float h_x = asphalt_height(vec2(u + 0.0012, v));
	float h_y = asphalt_height(vec2(u, v + 0.018));

	float macro = noise(vec2(u * 9.0, v * 0.16));
	float wear = noise(vec2(u * 32.0, v * 0.85));

	// Declare sidewalk mask FIRST so all asphalt layers can cleanly exclude sidewalks!
	float is_sidewalk = clamp(step(u, 0.105) + step(0.895, u), 0.0, 1.0);

	// Rich, deep charcoal-black motorsport tarmac (zero white glare, crisp contrast for lane markings & LED lights!)
	vec2 tex_uv = vec2(u * 4.5, v * 0.30);
	vec3 tarmac = vec3(0.11, 0.115, 0.125);
	float pbr_rough = 0.72;
	if (use_pbr_tex) {
		tarmac = texture(tex_albedo, tex_uv).rgb * mix(0.62, 0.44, wetness);
		pbr_rough = clamp(texture(tex_roughness, tex_uv).r, 0.48, 0.86);
	} else {
		tarmac *= mix(1.0, 0.70, wetness);
	}
	// Realistic subtle dark tire-wear tracks along left & right driving lanes
	float track_l = smoothstep(0.12, 0.02, abs(u - 0.31));
	float track_r = smoothstep(0.12, 0.02, abs(u - 0.69));
	float tire_wear = clamp(track_l + track_r, 0.0, 1.0) * (1.0 - is_sidewalk);
	tarmac *= (1.0 - tire_wear * 0.18);

	// Smooth wet sheen variation across asphalt lanes
	float wet_band = smoothstep(0.32, 0.74, macro) * wetness;

	// Authentic 2-Lane American Street Markings (razor-sharp, zero noisy pixel dots!)
	float yellow_center = smoothstep(0.006, 0.002, abs(u - 0.50)) * step(0.45, fract(v * 0.075));
	float white_curb_line = smoothstep(0.007, 0.002, abs(u - 0.11)) + smoothstep(0.007, 0.002, abs(u - 0.89));

	// Realistic cast-iron street manhole covers & roadside storm drains
	float mh_v = fract(v * 0.028) - 0.5;
	float mh_d = length(vec2((u - 0.34) * 19.0, mh_v * 35.0));
	float is_manhole = smoothstep(0.55, 0.48, mh_d);
	float drain_v = fract(v * 0.055);
	float is_drain = step(0.115, u) * step(u, 0.145) * step(0.45, drain_v) * step(drain_v, 0.54);

	// American residential intersection Zebra Crosswalks + Solid White Stop Bars!
	float cw_v = mod(v + 24.0, 120.0);
	float is_crosswalk = smoothstep(0.0, 0.25, cw_v) * smoothstep(3.8, 3.55, cw_v) * step(0.12, u) * step(u, 0.88);
	float cw_bar = step(0.45, fract(u * 9.0));
	float crosswalk_mask = is_crosswalk * cw_bar;
	float stop_bar = smoothstep(4.9, 5.05, cw_v) * smoothstep(5.65, 5.50, cw_v) * step(0.51, u) * step(u, 0.88);

	// Classic US Residential Concrete Sidewalk with Real Photographed Concrete PBR + Slab Joints!
	float sw_joint = smoothstep(0.93, 0.99, fract(v * 0.45));
	vec3 sw_base = use_sidewalk_tex ? (texture(tex_sidewalk, vec2(u * 6.0, v * 0.35)).rgb * 0.82) : vec3(0.46, 0.46, 0.44);
	vec3 sw_col = mix(sw_base, sw_base * 0.58, sw_joint);

	vec3 col = tarmac;
	col = mix(col, vec3(0.22, 0.23, 0.25), clamp(is_manhole + is_drain * 0.85, 0.0, 1.0));
	col = mix(col, vec3(0.92, 0.70, 0.14), clamp(yellow_center * 0.92, 0.0, 1.0));
	col = mix(col, vec3(0.92, 0.93, 0.94), clamp(max(white_curb_line * 0.55, max(crosswalk_mask * 0.88, stop_bar * 0.90)), 0.0, 1.0));
	col = mix(col, sw_col, clamp(is_sidewalk, 0.0, 1.0));

	// Start/Finish checkered line
	float sf_mask = smoothstep(0.0, 0.25, v) * smoothstep(4.2, 3.95, v) * step(0.088, u) * step(u, 0.912);
	if (sf_mask > 0.01) {
		float check = mod(floor(u * 22.0) + floor(v * 1.5), 2.0);
		col = mix(col, vec3(check * 0.90 + 0.06), sf_mask);
	}

	if (use_pbr_tex) {
		NORMAL_MAP = texture(tex_normal, tex_uv).rgb;
		NORMAL_MAP_DEPTH = 0.28;
	}

	// Subtle, grounded satin-wet Fresnel sky sheen (keeps tarmac rich dark charcoal with zero white washout!)
	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 4.5) * (1.0 - is_sidewalk);
	float refl_strength = clamp(wetness * 0.55 + wet_band * 0.20, 0.0, 0.75) * fresnel;
	vec3 sky_tint = vec3(0.18, 0.24, 0.36);

	ALBEDO = mix(col, sky_tint, clamp(refl_strength * 0.24, 0.0, 0.20));
	METALLIC = clamp(0.04 + wetness * 0.08 * (1.0 - is_sidewalk) + is_manhole * 0.45, 0.0, 0.48);
	float wet_rough = mix(pbr_rough, 0.28, clamp(wetness * 0.55 + wet_band * 0.25 + tire_wear * 0.12, 0.0, 0.82));
	ROUGHNESS = mix(wet_rough, 0.86, is_sidewalk);
	SPECULAR = mix(mix(0.45, 0.68, wetness), 0.32, is_sidewalk);
}
