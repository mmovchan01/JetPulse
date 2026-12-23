shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Stage 3.5 Level 1 X-ray cutaway interior field (pressure bands + blackbody heat).
// Shows propagating acoustic pressure bands advancing at simulated speed c = sqrt(gamma*R*T)
// via u_wave_phase, overlaid with calibrated blackbody thermal gas radiance.
// Physical gas motion itself is rendered by FlowParticleSystem (MultiMesh tracers).

uniform float u_pressure_norm : hint_range(-1.0, 1.0) = 0.0;
uniform float u_temp_norm : hint_range(0.0, 1.0) = 0.0;
uniform float u_mixture_norm : hint_range(0.0, 1.0) = 0.0;
uniform float u_flow_norm : hint_range(-1.0, 1.0) = 0.0;
uniform float u_wave_phase : hint_range(0.0, 6.2832) = 0.0;
uniform float u_acoustic_speed : hint_range(200.0, 1200.0) = 343.0;
uniform float u_combustion_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float u_active : hint_range(0.0, 1.0) = 0.0;
uniform float u_lights_off : hint_range(0.0, 1.0) = 0.0;

varying vec2 v_uv;

vec3 blackbody_lut(float t_norm) {
	vec3 c0 = vec3(0.08, 0.16, 0.30); // cold ambient air (~293 K)
	vec3 c1 = vec3(0.55, 0.06, 0.01); // ~750 K faint red
	vec3 c2 = vec3(0.98, 0.32, 0.05); // ~1300 K orange
	vec3 c3 = vec3(1.00, 0.72, 0.36); // ~1950 K amber-yellow
	vec3 c4 = vec3(1.00, 0.94, 0.84); // ~2800 K hot white
	if (t_norm < 0.25) return mix(c0, c1, t_norm / 0.25);
	if (t_norm < 0.55) return mix(c1, c2, (t_norm - 0.25) / 0.30);
	if (t_norm < 0.82) return mix(c2, c3, (t_norm - 0.55) / 0.27);
	return mix(c3, c4, clamp((t_norm - 0.82) / 0.18, 0.0, 1.0));
}

void vertex() {
	v_uv = UV;
}

void fragment() {
	float x = v_uv.x * 2.0 - 1.0;
	float y = v_uv.y; // 0 = top neck, 1 = chamber floor (PlaneMesh UV orientation)
	float inv_y = 1.0 - y;

	// Propagating acoustic pressure band advancing upward on exhaust, downward on suction
	float wave_dir = u_flow_norm >= 0.0 ? -1.0 : 1.0;
	float band_coord = inv_y * 12.0 + wave_dir * u_wave_phase * 2.0;
	float p_wave = 0.5 + 0.5 * sin(band_coord);
	float p_band = pow(p_wave, 2.6);

	vec3 raref_col = vec3(0.08, 0.42, 0.98);
	vec3 comp_col = vec3(1.00, 0.26, 0.08);
	vec3 p_col = u_pressure_norm >= 0.0 ? comp_col : raref_col;
	float p_amp = abs(u_pressure_norm);

	// Soft radial gas temperature distribution (hottest core inside upper chamber)
	float core_r = length(vec2(x * 1.15, (inv_y - 0.42) * 1.45));
	float core_mask = smoothstep(0.95, 0.05, core_r);
	vec3 therm_col = blackbody_lut(u_temp_norm * (0.45 + 0.55 * core_mask));

	// Subtle horizontal iso-pressure contour lines + soft mixture tint when cold
	float fine_ring = smoothstep(0.92, 0.99, abs(sin(band_coord * 0.5)));
	vec3 cold_mix_tint = mix(vec3(0.10, 0.34, 0.72), vec3(0.88, 0.46, 0.14), clamp(u_mixture_norm * 1.15, 0.0, 1.0));
	vec3 base_col = mix(cold_mix_tint * 0.45, therm_col, clamp(u_temp_norm * 1.35 + u_combustion_intensity * 0.5, 0.0, 1.0));

	// Combine propagating pressure bands + thermal field + luminous core
	vec3 col = mix(base_col, p_col, clamp(p_amp * (0.28 + 0.42 * p_band), 0.0, 0.65));
	col += p_col * fine_ring * p_amp * 0.28;
	col += vec3(1.0, 0.76, 0.42) * u_combustion_intensity * core_mask * (0.45 + 0.85 * u_lights_off);

	float edge_fade = smoothstep(1.0, 0.58, abs(x)) * smoothstep(0.0, 0.08, inv_y) * smoothstep(1.0, 0.90, inv_y);
	float alpha = edge_fade * (0.12 + 0.38 * max(p_amp, u_temp_norm * 0.8) + 0.22 * u_combustion_intensity);
	// Slightly dimmer field in dark mode so glowing tracers and flame take center stage
	float dark_trim = mix(1.0, 0.82, u_lights_off);
	ALBEDO = col * (0.85 + 0.75 * u_combustion_intensity) * dark_trim;
	ALPHA = clamp(alpha * u_active, 0.0, 0.68);
}
