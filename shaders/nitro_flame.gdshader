shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// Authentic Need for Speed (Heat / Most Wanted) Twin-Exhaust Nitro Flame Shader
// Sharp, high-pressure combustion tongue: White-hot ignition -> Electric Cyan -> Royal Blue -> Fiery Amber outer licks

uniform float intensity : hint_range(0.0, 2.0) = 1.0;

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
	// UV.x = 0..1 across width (center = 0.5), UV.y = 0 at tail tip, 1 at exhaust pipe nozzle
	float x = abs(UV.x - 0.5) * 2.0; // 0 at center, 1 at side edge
	float v = clamp(1.0 - UV.y, 0.0, 1.0); // 0 at exhaust pipe, 1 at flame tip

	// High-pressure turbulent fire scrolling backwards from exhaust
	float n1 = noise(vec2(UV.x * 5.0, v * 5.5 - TIME * 28.0));
	float n2 = noise(vec2(UV.x * 11.0 + 3.1, v * 9.0 - TIME * 42.0));
	float turb = n1 * 0.65 + n2 * 0.35;

	// Tapered dagger-like Need for Speed flame profile (wide at pipe, sharp flickering point at tail)
	float width_profile = pow(1.0 - v, 0.68) * (0.78 + turb * 0.36);
	float radial = 1.0 - smoothstep(width_profile * 0.25, max(width_profile, 0.02), x);
	float tip_cut = 1.0 - smoothstep(0.62 + turb * 0.34, 0.98, v);
	float base_in = smoothstep(0.0, 0.06, v);

	// Supersonic Mach shock-diamonds pulsing along center axis
	float mach = (0.5 + 0.5 * sin(v * 30.0 - TIME * 58.0)) * smoothstep(0.55, 0.0, x);
	float core = exp(-v * 4.5) * smoothstep(0.55, 0.0, x) + mach * 0.35 * (1.0 - v);

	// Iconic Need for Speed Nitro color ramp: White core -> Cyan -> Deep Royal Blue -> Subtle Orange-Gold outer spark
	vec3 col_white  = vec3(1.00, 0.99, 1.00);
	vec3 col_cyan   = vec3(0.18, 0.86, 1.00);
	vec3 col_blue   = vec3(0.03, 0.24, 1.00);
	vec3 col_spark  = vec3(1.00, 0.52, 0.12);

	vec3 col = mix(col_blue, col_cyan, smoothstep(0.68, 0.08, v) + mach * 0.3);
	col = mix(col, col_white, clamp(core * 1.25, 0.0, 1.0));
	// Crisp fiery orange/gold edge licks at the outer tail (classic NFS exhaust combustion!)
	float outer_lick = smoothstep(0.35, 0.82, v) * smoothstep(0.55, 0.88, n2);
	col = mix(col, col_spark, outer_lick * 0.55);

	float flicker = 0.86 + 0.28 * sin(TIME * 72.0 + n1 * 8.0);
	float alpha = clamp(radial * tip_cut * base_in * flicker * intensity, 0.0, 1.0);

	ALBEDO = col * (2.8 * intensity);
	ALPHA = alpha;
}
