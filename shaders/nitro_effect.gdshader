shader_type canvas_item;

// Need for Speed Nitro Screen-Space Post-Processing Shader:
// Radial Blur (8 samples) + Chromatic Aberration + Dynamic Vignette
// Zero-cost early exit when intensity == 0.0!

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	if (intensity <= 0.001) {
		COLOR = texture(screen_texture, SCREEN_UV);
	} else {
		vec2 center = vec2(0.5, 0.5);
		vec2 dir = SCREEN_UV - center;
		float dist = length(dir);
		float edge_mask = smoothstep(0.16, 0.78, dist);

		// 1. Radial Blur (8 muestras hacia el centro, más fuerte en los bordes)
		vec2 blur_step = dir * (0.018 * intensity * edge_mask);
		vec3 accum = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			float fi = float(i) / 7.0;
			accum += texture(screen_texture, SCREEN_UV - blur_step * fi).rgb;
		}
		vec3 col = accum / 8.0;

		// 2. Aberración cromática radial (R hacia afuera, B hacia adentro)
		vec2 ca_off = dir * (0.012 * intensity * edge_mask);
		float r_ch = texture(screen_texture, clamp(SCREEN_UV + ca_off, vec2(0.0), vec2(1.0))).r;
		float b_ch = texture(screen_texture, clamp(SCREEN_UV - ca_off, vec2(0.0), vec2(1.0))).b;
		col.r = mix(col.r, r_ch, 0.65 * intensity);
		col.b = mix(col.b, b_ch, 0.65 * intensity);

		// 3. Viñeta dinámica + sutil tinte cian nitro en las esquinas
		float vig = smoothstep(0.35, 0.92, dist) * (0.48 * intensity);
		col *= (1.0 - vig);
		col += vec3(0.02, 0.14, 0.24) * (vig * 0.35);

		COLOR = vec4(col, 1.0);
	}
}
