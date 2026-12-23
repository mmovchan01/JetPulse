shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

// Stage 3.5 polished engineering X-ray cutaway for Level 1 (restores 372dda7 exact jar/can
// shoulder silhouette mask, diverging cyan/coral ΔP palette, wavefront isobars & wall scale ticks,
// driven by real acoustic wave phase u_wave_phase from c = sqrt(gamma*R*T)).
// Gas flow motion itself is shown cleanly by crisp MultiMesh micro-tracers (FlowParticleSystem).

uniform float u_pressure_norm : hint_range(-1.0, 1.0) = 0.0;
uniform float u_temp_norm : hint_range(0.0, 1.0) = 0.0;
uniform float u_mixture_norm : hint_range(0.0, 1.0) = 0.0;
uniform float u_flow_norm : hint_range(-1.0, 1.0) = 0.0;
uniform float u_wave_phase : hint_range(0.0, 6.2832) = 0.0;
uniform float u_acoustic_speed : hint_range(200.0, 1200.0) = 343.0;
uniform float u_combustion_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float u_active : hint_range(0.0, 1.0) = 0.0;
uniform float u_lights_off : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	if (u_active < 0.05) {
		discard;
	}

	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float radial = abs(p.x);

	// Exact curved jar/can half-profile silhouette mask (never bleeds outside vessel shoulders!)
	float half_w = 0.88;
	if (p.y > 0.72) {
		float t = clamp((p.y - 0.72) / 0.28, 0.0, 1.0);
		half_w = mix(0.88, 0.68, smoothstep(0.0, 1.0, t));
	}
	if (p.y < 0.06 || p.y > 0.96 || radial > half_w) {
		discard;
	}

	float rn = radial / max(half_w, 0.1);
	float edge_fade = smoothstep(half_w, half_w - 0.09, radial) * smoothstep(0.06, 0.12, p.y) * smoothstep(0.96, 0.88, p.y);

	// Standing + traveling Helmholtz acoustic wave driven by real simulated c(T) phase
	float standing_mode = cos(clamp(p.y, 0.0, 1.0) * 1.48);
	float wave_travel = sin(p.y * 5.2 - u_wave_phase * 2.0);
	float wave_echo = cos(p.y * 3.8 + u_wave_phase * 1.5) * 0.35;
	float dp_mag = max(abs(u_pressure_norm), 0.16 * abs(u_flow_norm));
	float local_dp = clamp(
		u_pressure_norm * (0.45 + 0.72 * standing_mode) + (wave_travel + wave_echo) * 0.62 * dp_mag,
		-1.0,
		1.0
	);

	// Clean diverging pressure palette: suction cyan (-ΔP) <-> slate <-> coral/red (+ΔP)
	vec3 p_neg = vec3(0.06, 0.72, 0.96);
	vec3 p_mid = vec3(0.07, 0.14, 0.22);
	vec3 p_pos = vec3(0.98, 0.28, 0.10);
	vec3 p_col = local_dp >= 0.0
		? mix(p_mid, p_pos, smoothstep(0.0, 0.85, local_dp))
		: mix(p_mid, p_neg, smoothstep(0.0, 0.85, -local_dp));

	// Subtle propagating wavefront isobar lines advancing at c = sqrt(gamma*R*T)
	float front = smoothstep(0.88, 0.99, sin(p.y * 14.0 - u_wave_phase * 2.0 - rn * 1.1)) * dp_mag;

	// Localized combustion thermal kernel inside chamber core
	float kernel = exp(-pow((p.y - 0.38) / 0.34, 2.0) - pow(rn / 0.72, 2.0));
	float local_temp = clamp(u_temp_norm * (0.40 + 0.76 * kernel), 0.0, 1.0);
	vec3 temp_col = mix(vec3(0.04, 0.12, 0.30), vec3(0.92, 0.38, 0.06), smoothstep(0.08, 0.60, local_temp));
	temp_col = mix(temp_col, vec3(1.0, 0.78, 0.28), smoothstep(0.60, 1.0, local_temp));

	vec3 field = mix(p_col, temp_col, 0.42 * local_temp + 0.16 * kernel + 0.12 * u_combustion_intensity * kernel);
	field = mix(field, vec3(1.0, 0.92, 0.72), front * 0.36);

	// Crisp axial engineering tick marks along inner chamber wall (0.25, 0.50, 0.75)
	float tick = smoothstep(0.014, 0.0, abs(fract(p.y * 4.0) - 0.5)) * smoothstep(half_w - 0.16, half_w - 0.04, radial);
	field = mix(field, vec3(0.85, 0.90, 0.94), tick * 0.32);

	float dark_trim = mix(1.0, 0.80, u_lights_off);
	ALBEDO = field * dark_trim;
	ALPHA = clamp(edge_fade * (0.24 + 0.26 * max(abs(local_dp), local_temp * 0.82) + front * 0.16) * u_active, 0.0, 0.62);
}
