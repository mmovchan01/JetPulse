shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;

// Restrained Fresnel-masked refractive exhaust shimmer (restores 372dda7 cull_back & view-angle mask,
// driven cleanly by Stage 3.5 ThermoOptics temperature-gradient strength u_strength).
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

uniform float u_strength : hint_range(0.0, 1.0) = 0.0;
uniform float u_phase : hint_range(0.0, 6.283185) = 0.0;
uniform float u_time : hint_range(0.0, 10000.0) = 0.0;

void fragment() {
	float v_pos = clamp(UV.y, 0.0, 1.0);
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float edge_mask = pow(ndv, 1.25) * (1.0 - smoothstep(0.08, 0.96, v_pos)) * smoothstep(0.0, 0.12, v_pos);
	float strength = clamp(u_strength, 0.0, 1.0) * edge_mask;
	if (strength < 0.02) {
		discard;
	}

	float t = u_time > 0.0 ? u_time : TIME;
	float wave_a = sin(UV.y * 28.0 - u_phase * 2.2 - t * 7.5 + UV.x * 11.0);
	float wave_b = cos(UV.y * 19.0 - u_phase * 1.4 - t * 5.2 - UV.x * 15.0);
	vec2 disp = vec2(wave_a, wave_b * 0.5) * 0.0055 * strength;
	vec3 bg = textureLod(screen_tex, clamp(SCREEN_UV + disp, vec2(0.002), vec2(0.998)), 0.0).rgb;
	ALBEDO = bg;
	ALPHA = clamp(strength * 0.58, 0.0, 0.52);
}
