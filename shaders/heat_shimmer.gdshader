shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

// Ultra-lightweight restrained exhaust heat shimmer (NO decorative Mach diamonds).
// Enabled only on Medium/High quality presets so frame time stays flat on Low.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

uniform float u_intensity : hint_range(0.0, 1.5) = 0.0;
uniform float u_velocity_norm : hint_range(-1.0, 1.0) = 0.0;
uniform float u_phase : hint_range(0.0, 6.283185) = 0.0;

void fragment() {
	float v_pos = clamp(UV.y, 0.0, 1.0);
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float edge_mask = pow(ndv, 1.2) * (1.0 - smoothstep(0.08, 0.96, v_pos)) * smoothstep(0.0, 0.12, v_pos);
	float strength = clamp(u_intensity * max(0.0, u_velocity_norm + 0.18), 0.0, 1.0) * edge_mask;
	if (strength < 0.02) {
		discard;
	}

	float wave_a = sin(UV.y * 28.0 - u_phase * 2.2 - TIME * 7.5 + UV.x * 11.0);
	float wave_b = cos(UV.y * 19.0 - u_phase * 1.4 - TIME * 5.2 - UV.x * 15.0);
	vec2 disp = vec2(wave_a, wave_b * 0.5) * 0.0065 * strength;
	vec3 bg = textureLod(screen_tex, clamp(SCREEN_UV + disp, vec2(0.002), vec2(0.998)), 0.0).rgb;
	ALBEDO = bg;
	ALPHA = clamp(strength * 0.65, 0.0, 0.60);
}
