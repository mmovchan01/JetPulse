shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

// Level 3 valved pulsejet quarter-wave (lambda/4 closed-open) cutaway field:
// antinode (+ΔP) sits right at the reed valve (s=0), node (ΔP≈0) at tailpipe exit (s=1).
// Shows reverse leakage glow near the reed seat when u_reverse_puff > 0 and traveling
// acoustic pressure bands moving at real c = sqrt(gamma*R*T) via u_wave_phase.
// Gas stream motion is rendered by crisp MultiMesh micro-tracers (FlowParticleSystem).

uniform sampler2D u_wave_tex : filter_linear, repeat_disable;
uniform float u_wave_phase : hint_range(0.0, 6.2832) = 0.0;
uniform float u_combustion_intensity : hint_range(0.0, 1.2) = 0.0;
uniform float u_reverse_puff : hint_range(0.0, 1.0) = 0.0;
uniform float u_valve_open : hint_range(0.0, 1.0) = 0.0;
uniform float u_lights_off : hint_range(0.0, 1.0) = 0.0;
uniform float u_active : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	if (u_active < 0.05) {
		discard;
	}

	float s = clamp(UV.x, 0.0, 1.0);
	float v = UV.y * 2.0 - 1.0;
	float radial = abs(v);
	float edge_fade = smoothstep(0.98, 0.72, radial);

	vec3 sample_data = texture(u_wave_tex, vec2(s, 0.5)).rgb;
	float local_dp = clamp((sample_data.r - 0.5) * 2.0, -1.0, 1.0);
	float local_t = clamp(sample_data.g, 0.0, 1.0);

	// Diverging pressure palette: cyan suction (-ΔP) <-> dark slate node <-> coral/red (+ΔP)
	vec3 p_neg = vec3(0.06, 0.76, 1.00);
	vec3 p_mid = vec3(0.07, 0.13, 0.20);
	vec3 p_pos = vec3(1.00, 0.28, 0.10);
	vec3 p_col = local_dp >= 0.0
		? mix(p_mid, p_pos, smoothstep(0.0, 0.85, local_dp))
		: mix(p_mid, p_neg, smoothstep(0.0, 0.85, -local_dp));

	// Combustor thermal kernel behind the reed cage
	vec3 t_col = mix(vec3(0.05, 0.12, 0.26), vec3(0.96, 0.42, 0.08), smoothstep(0.10, 0.65, local_t));
	t_col = mix(t_col, vec3(1.00, 0.84, 0.28), smoothstep(0.65, 1.00, local_t));
	vec3 col = mix(p_col, t_col, 0.34 * local_t + 0.12 * u_combustion_intensity * exp(-pow((s - 0.14) / 0.16, 2.0)));

	// Reverse leakage flash directly behind reed seat (s < 0.16)
	float leak_zone = exp(-pow(s / 0.10, 2.0)) * u_reverse_puff;
	col = mix(col, vec3(1.00, 0.44, 0.10), clamp(leak_zone * 0.85, 0.0, 0.85));

	// Cold fresh-air intake cyan tint when reed valve snaps open
	float intake_zone = exp(-pow(s / 0.08, 2.0)) * u_valve_open * max(0.0, -local_dp);
	col = mix(col, vec3(0.28, 0.88, 1.00), clamp(intake_zone * 0.55, 0.0, 0.55));

	// Subtle acoustic wavefront bands propagating valve -> tailpipe at c(T)
	float band = smoothstep(0.86, 0.99, sin(s * 20.0 - u_wave_phase * 2.4)) * abs(local_dp);
	col = mix(col, vec3(1.0, 0.92, 0.70), band * 0.30);

	// Engineering markers: antinode tick at valve (0.04), node marker at open tailpipe (0.96)
	float anti_mark = smoothstep(0.015, 0.0, abs(s - 0.04)) * step(0.55, radial);
	float node_mark = smoothstep(0.014, 0.0, abs(s - 0.96)) * step(0.62, radial);
	float tick = smoothstep(0.008, 0.0, abs(fract(s * 8.0) - 0.5)) * step(0.76, radial);
	col = mix(col, vec3(1.0, 0.88, 0.35), anti_mark * 0.88);
	col = mix(col, vec3(0.32, 0.90, 1.0), node_mark * 0.88);
	col = mix(col, vec3(0.84, 0.90, 0.96), tick * 0.28);

	// Crisp live quarter-wave pressure envelope waveform drawn along centerline
	float env_y = local_dp * 0.68;
	float line = 1.0 - smoothstep(0.0, 0.080, abs(v - env_y));
	col = mix(col, vec3(1.0, 0.95, 0.78), line * 0.62 * clamp(abs(local_dp) + 0.15, 0.0, 1.0));

	float dark_trim = mix(1.0, 0.82, u_lights_off);
	ALBEDO = col * dark_trim;
	ALPHA = clamp(edge_fade * (0.30 + 0.28 * max(abs(local_dp), local_t * 0.78) + band * 0.16 + leak_zone * 0.26 + line * 0.26) * u_active, 0.0, 0.76);
}
