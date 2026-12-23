shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Live 1D standing-wave cross-section shader for Level 2 Lockwood-Hiller U-tube.
// Reads a 20x1 RGB ImageTexture updated directly from UTubeSim PDE cells:
//   R = normalized gauge pressure (0.5 + 0.5 * p / 5200 Pa)
//   G = normalized gas temperature (t_norm 0..1)
//   B = normalized axial velocity  (0.5 + 0.5 * u / 40 m/s)
// UV.x runs 0.0 (open intake end) -> 0.5 (U-bend combustor antinode) -> 1.0 (open tail end).
// UV.y runs 0.0 -> 1.0 across tube inner height.
uniform sampler2D u_wave_tex : filter_linear, repeat_disable;
uniform float u_phase : hint_range(0.0, 6.283185) = 0.0;
uniform float u_enabled : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	if (u_enabled < 0.05) {
		discard;
	}

	float s = clamp(UV.x, 0.0, 1.0);
	float v = UV.y * 2.0 - 1.0;
	float radial = abs(v);
	float edge_fade = smoothstep(0.98, 0.72, radial);

	vec3 sample_data = texture(u_wave_tex, vec2(s, 0.5)).rgb;
	float local_dp = clamp((sample_data.r - 0.5) * 2.0, -1.0, 1.0);
	float local_t = clamp(sample_data.g, 0.0, 1.0);
	float local_u = clamp((sample_data.b - 0.5) * 2.0, -1.0, 1.0);

	// Diverging pressure palette: cyan suction (-ΔP) -> dark slate pressure node -> coral/red (+ΔP antinode)
	vec3 p_neg = vec3(0.06, 0.76, 1.00);
	vec3 p_mid = vec3(0.08, 0.14, 0.22);
	vec3 p_pos = vec3(1.00, 0.28, 0.10);
	vec3 p_col = local_dp >= 0.0
		? mix(p_mid, p_pos, smoothstep(0.0, 0.85, local_dp))
		: mix(p_mid, p_neg, smoothstep(0.0, 0.85, -local_dp));

	// Warm combustion thermal glow localized inside the curved U-bend (s ~ 0.5)
	vec3 t_col = mix(vec3(0.05, 0.12, 0.26), vec3(0.96, 0.42, 0.08), smoothstep(0.10, 0.65, local_t));
	t_col = mix(t_col, vec3(1.00, 0.84, 0.28), smoothstep(0.65, 1.00, local_t));

	vec3 col = mix(p_col, t_col, 0.36 * local_t);

	// Animated velocity chevrons flowing along centerline (direction matches real PDE velocity!)
	float flow_mag = abs(local_u);
	float dir = local_u >= 0.0 ? 1.0 : -1.0;
	float chev = sin((s * 24.0 - radial * 0.42 * dir) * 4.2 - u_phase * dir * 1.4);
	float arrow = smoothstep(0.70, 0.96, chev) * smoothstep(0.04, 0.26, flow_mag);
	vec3 arrow_col = (s < 0.5)
		? (local_u < 0.0 ? vec3(1.0, 0.82, 0.30) : vec3(0.30, 0.92, 1.0))
		: (local_u > 0.0 ? vec3(1.0, 0.82, 0.30) : vec3(0.30, 0.92, 1.0));
	col = mix(col, arrow_col, arrow * 0.82);

	// Subtle engineering markers: pressure nodes near open ends (0.04, 0.96), antinode tick at bend (0.50)
	float node_mark = (smoothstep(0.014, 0.0, abs(s - 0.04)) + smoothstep(0.014, 0.0, abs(s - 0.96))) * step(0.62, radial);
	float anti_mark = smoothstep(0.016, 0.0, abs(s - 0.50)) * step(0.55, radial);
	float tick = smoothstep(0.008, 0.0, abs(fract(s * 8.0) - 0.5)) * step(0.76, radial);
	col = mix(col, vec3(0.32, 0.90, 1.0), clamp(node_mark, 0.0, 1.0) * 0.85);
	col = mix(col, vec3(1.0, 0.88, 0.35), clamp(anti_mark, 0.0, 1.0) * 0.85);
	col = mix(col, vec3(0.84, 0.90, 0.96), tick * 0.28);

	// Thin standing-wave pressure envelope waveform drawn right across tube centerline!
	float env_y = local_dp * 0.68;
	float line = 1.0 - smoothstep(0.0, 0.085, abs(v - env_y));
	col = mix(col, vec3(1.0, 0.95, 0.78), line * 0.58 * clamp(abs(local_dp) + 0.15, 0.0, 1.0));

	ALBEDO = col;
	ALPHA = clamp(edge_fade * (0.34 + 0.32 * max(abs(local_dp), local_t * 0.8) + arrow * 0.22 + line * 0.24) * u_enabled, 0.0, 0.82);
}
