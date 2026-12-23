shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Contoured engineering cross-section airflow/temperature slice strictly fitted inside
// the sliced vessel cavity (zero boxy square poking outside the cylinder silhouette!).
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

	float edge_fade = smoothstep(half_w, half_w - 0.10, radial) * smoothstep(0.06, 0.12, p.y) * smoothstep(0.96, 0.88, p.y);

	// Temperature gradient (subtle deep navy -> warm amber -> glowing orange)
	vec3 col_cool = vec3(0.03, 0.12, 0.34);
	vec3 col_mid = vec3(0.76, 0.28, 0.04);
	vec3 col_hot = vec3(0.98, 0.62, 0.10);
	float local_temp = clamp(u_temp_norm * (0.72 + 0.32 * (1.0 - radial / max(half_w, 0.1))), 0.0, 1.0);
	vec3 temp_col = mix(col_cool, col_mid, smoothstep(0.0, 0.55, local_temp));
	temp_col = mix(temp_col, col_hot, smoothstep(0.55, 1.0, local_temp));

	// Pressure pulse tint (+dp warm coral, -dp suction cyan)
	vec3 p_col = u_pressure_norm >= 0.0 ? vec3(0.90, 0.26, 0.08) : vec3(0.06, 0.66, 0.86);
	vec3 field = mix(temp_col, p_col, abs(u_pressure_norm) * 0.38);

	// Animated streamline chevrons showing inflow (down/cyan) vs exhaust (up/gold) strictly inside chamber
	float dir = sign(u_flow_norm == 0.0 ? 1.0 : u_flow_norm);
	float flow_speed = abs(u_flow_norm);
	float chev = sin((p.y * 1.1 - radial * 0.35 * dir) * 28.0 - u_phase * dir * 2.1);
	float arrow = smoothstep(0.66, 0.94, chev) * smoothstep(0.05, 0.30, flow_speed);
	vec3 arrow_col = u_flow_norm >= 0.0 ? vec3(1.0, 0.84, 0.34) : vec3(0.28, 0.86, 0.98);
	field = mix(field, arrow_col, arrow * 0.82);

	ALBEDO = field;
	ALPHA = clamp(edge_fade * (0.18 + 0.28 * max(local_temp, flow_speed) + arrow * 0.30) * u_enabled, 0.0, 0.58);
}
