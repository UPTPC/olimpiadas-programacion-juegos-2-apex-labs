shader_type canvas_item;

// Triple-A Racing Camera Post-Processing Overlay (100% iGPU-friendly):
// - Razor-sharp native image during normal driving
// - Dynamic Nitro chromatic aberration
// - Animated Raindrops on Camera Lens during Urban Rainstorm (rain_amount > 0)
// - 4 Interactive Photo Mode Cinema Filters (0=Original, 1=Cine 35mm, 2=Neón Urbano, 3=B&N Alto Contraste)

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float nitro_amount = 0.0;
uniform float speed_amount = 0.0;
uniform float rain_amount = 0.0;
uniform int photo_filter = 0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 rain_layer(vec2 uv, float t, float scale) {
	vec2 a = vec2(scale * 1.4, scale);
	vec2 st = uv * a;
	vec2 id = floor(st);
	float n = hash21(id);
	st.y += t * (0.35 + n * 0.45);
	vec2 gv = fract(st) - 0.5;
	float x = (n - 0.5) * 0.55;
	float y = -sin(t * 1.8 + n * 6.28) * 0.25;
	vec2 p = gv - vec2(x, y);
	float d = length(p * vec2(1.4, 0.85));
	float drop = smoothstep(0.24, 0.06, d);
	float trail = smoothstep(0.11, 0.02, abs(gv.x - x)) * smoothstep(-0.1, 0.45, gv.y - y) * smoothstep(0.5, 0.15, gv.y - y);
	return p * (drop * 0.85 + trail * 0.25) * step(0.42, n);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - vec2(0.5);
	float dist = length(centered);

	// Raindrops sliding on camera lens during Storm (refraction + subtle specular glint)
	vec2 drop_off = vec2(0.0);
	float glint = 0.0;
	if (rain_amount > 0.02) {
		float rt = TIME * (0.85 + speed_amount * 1.15);
		drop_off += rain_layer(uv, rt, 6.5) * 0.022;
		drop_off += rain_layer(uv + vec2(0.37, 0.19), rt * 1.25, 11.0) * 0.014;
		drop_off *= rain_amount * smoothstep(0.12, 0.52, dist);
		glint = clamp(length(drop_off) * 18.0, 0.0, 0.22);
	}

	vec2 sample_uv = clamp(uv + drop_off, vec2(0.001), vec2(0.999));
	vec3 col = texture(screen_tex, sample_uv).rgb;
	col += vec3(0.75, 0.86, 1.0) * glint;

	// v19.0.0: Subtle AAA Filmic Split-Tone Color Grading (warm golden highlights, deep cool shadows, crisp micro-contrast & soft optical vignette — 100% razor-sharp!)
	if (photo_filter == 0) {
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 shadow_tint = col * vec3(0.96, 0.99, 1.05);
		vec3 hi_tint = col * vec3(1.04, 1.01, 0.96);
		col = mix(shadow_tint, hi_tint, smoothstep(0.18, 0.78, luma));
		// Gentle filmic S-curve contrast without crushing blacks or clipping skies
		col = mix(col, smoothstep(0.0, 1.0, col), 0.14);
		// Subtle cinema lens vignette + Nitro peripheral energy boost
		float vig = mix(1.0, 0.86, smoothstep(0.46, 0.88, dist));
		col *= vig;
		if (nitro_amount > 0.02) {
			float rim = smoothstep(0.42, 0.85, dist) * clamp(nitro_amount, 0.0, 1.0);
			col += vec3(0.04, 0.14, 0.24) * rim * 0.65;
		}
	}

	// Interactive Photo Mode Cinema Filters
	if (photo_filter == 1) {
		// Cine 35mm: warm golden highlights + deep teal shadows + lens vignette
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 warm = col * vec3(1.09, 1.02, 0.90);
		vec3 cool = col * vec3(0.88, 0.98, 1.08);
		col = mix(cool, warm, smoothstep(0.20, 0.75, luma));
		col = (col - 0.5) * 1.12 + 0.5;
		col *= mix(1.0, 0.72, smoothstep(0.38, 0.82, dist));
	} else if (photo_filter == 2) {
		// Neón Urbano: high-contrast twilight cyan/magenta pop
		col = (col - 0.48) * 1.18 + 0.48;
		col *= vec3(0.96, 1.02, 1.14);
		col += vec3(0.04, 0.0, 0.05) * smoothstep(0.35, 0.85, dist);
	} else if (photo_filter == 3) {
		// Blanco & Negro Alto Contraste (Monocromo Alto Contraste)
		float g = dot(col, vec3(0.299, 0.587, 0.114));
		g = clamp((g - 0.48) * 1.32 + 0.50, 0.0, 1.0);
		col = vec3(g) * mix(1.0, 0.74, smoothstep(0.36, 0.82, dist));
	}

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
