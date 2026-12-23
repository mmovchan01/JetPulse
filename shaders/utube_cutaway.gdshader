shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Stage 3.5 Level 2 U-tube X-ray cutaway interior (pressure bands + blackbody heat).
// Reads 20-cell 1D simulation wave texture (R=pressure, G=temp, B=velocity) and adds
// acoustic pressure wave bands propagating at simulated c = sqrt(gamma*R*T).
// Tracer particle advection is rendered by FlowParticleSystem (MultiMesh).

uniform sampler2D u_wave_tex : filter_linear, repeat_disable;
uniform float u_wave_phase : hint_range(0.0, 6.2832) = 0.0;
uniform float u_combustion_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float u_lights_off : hint_range(0.0, 1.0) = 0.0;
uniform float u_active : hint_range(0.0, 1.0) = 1.0;

varying vec2 v_uv;

vec3 blackbody_lut(float t_norm) {
	vec3 c0 = vec3(0.08, 0.20, 0.38);
	vec3 c1 = vec3(0.58, 0.08, 0.02);
	vec3 c2 = vec3(0.98, 0.34, 0.05);
	vec3 c3 = vec3(1.00, 0.78, 0.42);
	if (t_norm < 0.30) return mix(c0, c1, t_norm / 0.30);
	if (t_norm < 0.65) return mix(c1, c2, (t_norm - 0.30) / 0.35);
	return mix(c2, c3, clamp((t_norm - 0.65) / 0.35, 0.0, 1.0));
}

void vertex() {
	v_uv = UV;
}

void fragment() {
	float s = clamp(v_uv.x, 0.0, 1.0); // 0 = intake end, 0.46 = U-bend, 1 = tailpipe exit
	float r = abs(v_uv.y * 2.0 - 1.0); // 0 = centerline, 1 = wall

	vec3 smp = texture(u_wave_tex, vec2(s, 0.5)).rgb;
	float p_norm = smp.r * 2.0 - 1.0;  // [-1..1] standing wave pressure
	float t_norm = smp.g;              // [0..1] normalized gas temp
	float u_norm = smp.b * 2.0 - 1.0;  // [-1..1] normalized velocity

	// Acoustic pressure wave bands travelling away from U-bend antinode toward both open ends
	float dist_bend = abs(s - 0.46);
	float band = pow(0.5 + 0.5 * sin(dist_bend * 26.0 - u_wave_phase * 2.4), 2.8);

	vec3 p_col = p_norm >= 0.0 ? vec3(1.00, 0.28, 0.08) : vec3(0.10, 0.46, 0.98);
	vec3 t_col = blackbody_lut(t_norm);

	// Blend thermal blackbody interior with acoustic pressure compression/rarefaction bands
	float p_amp = abs(p_norm);
	vec3 col = mix(t_col, p_col, clamp(p_amp * (0.35 + 0.45 * band), 0.0, 0.68));
	// Highlight combustion core near bend (s ≈ 0.46) when firing
	float bend_core = exp(-pow((s - 0.46) / 0.14, 2.0));
	col += vec3(1.0, 0.72, 0.36) * bend_core * u_combustion_intensity * (0.45 + 0.65 * u_lights_off);
	// Soft contour showing acoustic nodal zones near ends
	float node_ring = smoothstep(0.92, 0.99, abs(sin(dist_bend * 13.0 - u_wave_phase * 1.2)));
	col += p_col * node_ring * p_amp * 0.22;

	float radial_mask = smoothstep(1.0, 0.32, r);
	float alpha = radial_mask * (0.14 + 0.34 * max(p_amp, t_norm) + 0.18 * u_combustion_intensity * bend_core);
	float dark_trim = mix(1.0, 0.85, u_lights_off);
	ALBEDO = col * (0.95 + 0.55 * u_combustion_intensity * bend_core) * dark_trim;
	ALPHA = clamp(alpha * u_active, 0.0, 0.72);
}
