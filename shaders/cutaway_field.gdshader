shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Crisp engineering cross-section field plane mapped strictly from JamJarState.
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

	vec2 p = vec2(UV.x * 2.0 - 1.0, UV.y);
	float radial = abs(p.x);
	float border_dist = 0.0;
	float in_chamber = 0.0;
	if (p.y > 0.72) {
		in_chamber = smoothstep(0.35, 0.22, radial);
		border_dist = abs(radial - 0.28);
	} else {
		in_chamber = smoothstep(0.95, 0.80, radial);
		border_dist = abs(radial - 0.86);
	}

	// Fine cyan engineering grid inside cutaway slice
	float grid = max(
		smoothstep(0.04, 0.0, abs(fract(UV.x * 12.0) - 0.5)),
		smoothstep(0.04, 0.0, abs(fract(UV.y * 20.0) - 0.5))
	);

	// Temperature gradient (rich sapphire -> fiery amber -> warm gold, avoiding whiteout)
	vec3 col_cool = vec3(0.06, 0.30, 0.78);
	vec3 col_mid = vec3(0.92, 0.44, 0.08);
	vec3 col_hot = vec3(0.98, 0.76, 0.28);
	float local_temp = clamp(u_temp_norm * (0.72 + 0.32 * (1.0 - radial)), 0.0, 1.0);
	vec3 temp_col = mix(col_cool, col_mid, smoothstep(0.0, 0.55, local_temp));
	temp_col = mix(temp_col, col_hot, smoothstep(0.55, 1.0, local_temp));

	// Pressure pulse wave tint (+dp warm coral, -dp suction cyan)
	vec3 p_col = u_pressure_norm >= 0.0 ? vec3(1.0, 0.32, 0.16) : vec3(0.16, 0.92, 1.0);
	vec3 field = mix(temp_col, p_col, abs(u_pressure_norm) * 0.48);

	// Flammable mixture emerald overlay
	float mix_band = 1.0 - abs(u_mixture_norm - 0.36) * 3.0;
	field = mix(field, vec3(0.20, 0.96, 0.58), clamp(mix_band, 0.0, 1.0) * 0.18);

	// Animated streamline chevron arrows
	float dir = sign(u_flow_norm == 0.0 ? 1.0 : u_flow_norm);
	float flow_speed = abs(u_flow_norm);
	float chev = sin((p.y - radial * 0.28 * dir) * 32.0 - u_phase * dir * 2.2);
	float arrow = smoothstep(0.58, 0.96, chev) * smoothstep(0.04, 0.28, flow_speed);
	vec3 arrow_col = u_flow_norm >= 0.0 ? vec3(1.0, 0.95, 0.70) : vec3(0.45, 0.98, 1.0);
	field = mix(field, arrow_col, arrow * 0.75);

	// Crisp blueprint rim outline
	float outline = 1.0 - smoothstep(0.0, 0.032, border_dist);
	field = mix(field, vec3(0.55, 0.90, 1.0), outline * 0.85 + grid * 0.14);

	ALBEDO = field;
	ALPHA = clamp((in_chamber * (0.28 + 0.36 * max(local_temp, flow_speed)) + outline * 0.58) * u_enabled, 0.0, 0.76);
}
