shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Live cutaway visualization plane mapped straight from JamJarState.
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

	// Centered cross-section coordinates: x in [-1, 1], y in [0, 1] (bottom -> throat)
	vec2 p = vec2(UV.x * 2.0 - 1.0, UV.y);
	float radial = abs(p.x);
	float in_chamber = smoothstep(0.96, 0.78, radial);
	if (p.y > 0.72) {
		// Narrow throat corridor
		in_chamber = smoothstep(0.36, 0.20, radial);
	}

	// Base field: temperature gradient (cool blue -> warm amber -> hot red-white)
	vec3 col_cool = vec3(0.14, 0.42, 0.85);
	vec3 col_mid = vec3(0.95, 0.62, 0.16);
	vec3 col_hot = vec3(1.0, 0.94, 0.76);
	float local_temp = clamp(u_temp_norm * (0.7 + 0.35 * (1.0 - radial)), 0.0, 1.0);
	vec3 temp_col = mix(col_cool, col_mid, smoothstep(0.0, 0.55, local_temp));
	temp_col = mix(temp_col, col_hot, smoothstep(0.55, 1.0, local_temp));

	// Pressure tint ring (+dp warm magenta/white pulse, -dp suction cyan)
	vec3 p_col = u_pressure_norm >= 0.0 ? vec3(1.0, 0.35, 0.18) : vec3(0.18, 0.88, 1.0);
	float p_amt = abs(u_pressure_norm) * 0.45;
	vec3 field = mix(temp_col, p_col, p_amt);

	// Mixture subtle emerald tint inside chamber when near ignitable/optimal band
	float mix_band = 1.0 - abs(u_mixture_norm - 0.36) * 3.0;
	field = mix(field, vec3(0.25, 0.95, 0.55), clamp(mix_band, 0.0, 1.0) * 0.18);

	// Moving flow chevron streamlines (pointing up on exhaust +, down on intake -)
	float dir = sign(u_flow_norm == 0.0 ? 1.0 : u_flow_norm);
	float flow_speed = abs(u_flow_norm);
	float chev = sin((p.y - radial * 0.25 * dir) * 28.0 - u_phase * dir * 2.0);
	float arrow = smoothstep(0.55, 0.95, chev) * smoothstep(0.04, 0.30, flow_speed);
	vec3 arrow_col = u_flow_norm >= 0.0 ? vec3(1.0, 0.92, 0.65) : vec3(0.42, 0.96, 1.0);
	field = mix(field, arrow_col, arrow * 0.65);

	ALBEDO = field;
	ALPHA = clamp(in_chamber * u_enabled * (0.28 + 0.35 * max(local_temp, flow_speed)), 0.0, 0.78);
}
