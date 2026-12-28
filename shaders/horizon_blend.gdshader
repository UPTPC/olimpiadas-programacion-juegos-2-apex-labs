shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never;

// Seamless 360° Atmospheric Horizon Shader:
// - Mirrored UV wrapping eliminates 100% of vertical seams ("no dividido por pedazos")
// - Smooth top alpha fade melts skyline naturally into the real 3D sky
// - Smooth bottom mist tint anchors the horizon seamlessly into the terrain

uniform sampler2D tex_pano : source_color, filter_linear_mipmap, repeat_enable;
uniform float uv_repeat = 4.0;
uniform vec4 fog_tint : source_color = vec4(0.10, 0.14, 0.24, 1.0);
uniform float fog_mix = 0.32;

void fragment() {
	// Mirrored horizontal UV: left edge meets left edge, right meets right -> ZERO visible seams!
	float raw_u = UV.x * uv_repeat;
	float mir_u = 1.0 - abs(fract(raw_u * 0.5) * 2.0 - 1.0);
	// Slight vertical crop to avoid top/bottom photo borders
	float v = clamp(UV.y * 0.86 + 0.07, 0.02, 0.98);

	vec3 col = texture(tex_pano, vec2(mir_u, v)).rgb;

	// Atmospheric perspective blend (integrates distant horizon into the 3D world lighting!)
	float bottom_mist = smoothstep(0.55, 0.96, UV.y);
	float top_fade = smoothstep(0.02, 0.42, UV.y);
	col = mix(col, fog_tint.rgb, clamp(fog_mix + bottom_mist * 0.52, 0.0, 0.88));

	ALBEDO = col;
	ALPHA = top_fade * (1.0 - smoothstep(0.88, 1.0, UV.y) * 0.65);
}
