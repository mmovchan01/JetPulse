shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

// Stage 3.5 polished 1D standing-wave cross-section for Level 2 Lockwood-Hiller U-tube:
// restores 372dda7 diverging cyan/coral ΔP palette, open-end node markers, U-bend antinode
// tick, wall ticks, and live centerline standing-wave ΔP waveform envelope, with propagating
// pressure wave bands driven by real c = sqrt(gamma*R*T) via u_wave_phase.
// Gas flow motion is rendered cleanly by crisp MultiMesh micro-tracers (FlowParticleSystem).

uniform sampler2D u_wave_tex : filter_linear, repeat_disable;
uniform float u_wave_phase : hint_range(0.0, 6.2832) = 0.0;
uniform float u_combustion_intensity : hint_range(0.0, 1.0) = 0.0;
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

	// Diverging pressure palette: cyan suction (-ΔP) <-> dark slate node <-> coral/red (+ΔP antinode)
	vec3 p_neg = vec3(0.06, 0.76, 1.00);
	vec3 p_mid = vec3(0.07, 0.13, 0.20);
	vec3 p_pos = vec3(1.00, 0.28, 0.10);
	vec3 p_col = local_dp >= 0.0
		? mix(p_mid, p_pos, smoothstep(0.0, 0.85, local_dp))
		: mix(p_mid, p_neg, smoothstep(0.0, 0.85, -local_dp));

	// Warm combustion thermal glow localized near combustor barrel / U-bend
	vec3 t_col = mix(vec3(0.05, 0.12, 0.26), vec3(0.96, 0.42, 0.08), smoothstep(0.10, 0.65, local_t));
	t_col = mix(t_col, vec3(1.00, 0.84, 0.28), smoothstep(0.65, 1.00, local_t));

	vec3 col = mix(p_col, t_col, 0.34 * local_t + 0.10 * u_combustion_intensity * exp(-pow((s - 0.46) / 0.16, 2.0)));

	// Subtle acoustic wavefront bands propagating outward from combustor bend at simulated c(T)
	float dist_bend = abs(s - 0.46);
	float band = smoothstep(0.86, 0.99, sin(dist_bend * 22.0 - u_wave_phase * 2.4)) * abs(local_dp);
	col = mix(col, vec3(1.0, 0.92, 0.70), band * 0.32);

	// Engineering markers: pressure nodes near open ends (0.04, 0.96), antinode tick at bend (0.50)
	float node_mark = (smoothstep(0.014, 0.0, abs(s - 0.04)) + smoothstep(0.014, 0.0, abs(s - 0.96))) * step(0.62, radial);
	float anti_mark = smoothstep(0.016, 0.0, abs(s - 0.50)) * step(0.55, radial);
	float tick = smoothstep(0.008, 0.0, abs(fract(s * 8.0) - 0.5)) * step(0.76, radial);
	col = mix(col, vec3(0.32, 0.90, 1.0), clamp(node_mark, 0.0, 1.0) * 0.85);
	col = mix(col, vec3(1.0, 0.88, 0.35), clamp(anti_mark, 0.0, 1.0) * 0.85);
	col = mix(col, vec3(0.84, 0.90, 0.96), tick * 0.28);

	// Crisp live standing-wave pressure envelope waveform drawn along tube centerline!
	float env_y = local_dp * 0.68;
	float line = 1.0 - smoothstep(0.0, 0.080, abs(v - env_y));
	col = mix(col, vec3(1.0, 0.95, 0.78), line * 0.62 * clamp(abs(local_dp) + 0.15, 0.0, 1.0));

	float dark_trim = mix(1.0, 0.82, u_lights_off);
	ALBEDO = col * dark_trim;
	ALPHA = clamp(edge_fade * (0.30 + 0.28 * max(abs(local_dp), local_t * 0.78) + band * 0.18 + line * 0.26) * u_active, 0.0, 0.74);
}
