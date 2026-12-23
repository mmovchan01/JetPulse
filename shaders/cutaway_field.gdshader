shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Contoured engineering cross-section airflow, temperature, and PROPAGATING
// Helmholtz acoustic pressure field strictly fitted inside the sliced vessel cavity.
// Shows standing/traveling wave fronts between the closed chamber base (pressure
// antinode) and the open neck (velocity antinode) — never one flat color.
uniform float u_pressure_norm : hint_range(-1.0, 1.0) = 0.0;
uniform float u_temp_norm : hint_range(0.0, 1.0) = 0.0;
uniform float u_mixture_norm : hint_range(0.0, 1.0) = 0.0;
uniform float u_flow_norm : hint_range(-1.0, 1.0) = 0.0;
uniform float u_phase : hint_range(0.0, 6.283185) = 0.0;
uniform float u_enabled : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	if (u_enabled < 0.05) {
		discard;
	}

	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float radial = abs(p.x);

	// Smooth jar/can half-profile width mask (cylinder -> curved shoulder -> narrow neck)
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

	// 1D acoustic standing + traveling wave along chamber axis:
	//   closed bottom (y=0) holds highest ΔP amplitude, open throat (y=1) carries velocity wave.
	float standing_mode = cos(clamp(p.y, 0.0, 1.0) * 1.48);
	float wave_travel = sin(p.y * 5.2 - u_phase * 1.0);
	float wave_echo = cos(p.y * 3.8 + u_phase * 0.75) * 0.35;
	float dp_mag = max(abs(u_pressure_norm), 0.16 * abs(u_flow_norm));
	float local_dp = clamp(
		u_pressure_norm * (0.45 + 0.72 * standing_mode) + (wave_travel + wave_echo) * 0.68 * dp_mag,
		-1.0,
		1.0
	);

	// Diverging pressure palette: deep suction cyan (-ΔP) -> neutral slate -> warm coral/red (+ΔP)
	vec3 p_neg = vec3(0.06, 0.72, 0.96);
	vec3 p_mid = vec3(0.08, 0.16, 0.26);
	vec3 p_pos = vec3(0.98, 0.28, 0.10);
	vec3 p_col = local_dp >= 0.0
		? mix(p_mid, p_pos, smoothstep(0.0, 0.85, local_dp))
		: mix(p_mid, p_neg, smoothstep(0.0, 0.85, -local_dp));

	// Propagating wavefront contour bands (subtle isobars so motion reads instantly in slow-mo/strobe!)
	float front = smoothstep(0.86, 0.99, sin(p.y * 14.0 - u_phase * 1.0 - rn * 1.1)) * dp_mag;

	// Localized combustion thermal kernel near chamber mid-axis
	float kernel = exp(-pow((p.y - 0.38) / 0.34, 2.0) - pow(rn / 0.72, 2.0));
	float local_temp = clamp(u_temp_norm * (0.42 + 0.78 * kernel), 0.0, 1.0);
	vec3 temp_col = mix(vec3(0.04, 0.12, 0.32), vec3(0.92, 0.38, 0.06), smoothstep(0.08, 0.60, local_temp));
	temp_col = mix(temp_col, vec3(1.0, 0.78, 0.24), smoothstep(0.60, 1.0, local_temp));

	vec3 field = mix(p_col, temp_col, 0.42 * local_temp + 0.18 * kernel);
	field = mix(field, vec3(1.0, 0.92, 0.68), front * 0.42);

	// Crisp animated streamline chevrons showing inflow (down/cyan) vs exhaust (up/gold)
	float dir = sign(u_flow_norm == 0.0 ? 1.0 : u_flow_norm);
	float flow_speed = abs(u_flow_norm);
	float chev = sin((p.y * 1.1 - radial * 0.38 * dir) * 28.0 - u_phase * dir * 2.0);
	float arrow = smoothstep(0.68, 0.95, chev) * smoothstep(0.04, 0.28, flow_speed);
	vec3 arrow_col = u_flow_norm >= 0.0 ? vec3(1.0, 0.86, 0.36) : vec3(0.32, 0.90, 1.0);
	field = mix(field, arrow_col, arrow * 0.80);

	// Subtle horizontal axial tick marks at chamber wall (0.25, 0.50, 0.75) for engineering scale
	float tick = smoothstep(0.014, 0.0, abs(fract(p.y * 4.0) - 0.5)) * smoothstep(half_w - 0.16, half_w - 0.04, radial);
	field = mix(field, vec3(0.85, 0.90, 0.94), tick * 0.30);

	ALBEDO = field;
	ALPHA = clamp(edge_fade * (0.26 + 0.28 * max(abs(local_dp), local_temp * 0.85) + arrow * 0.28 + front * 0.16) * u_enabled, 0.0, 0.70);
}
