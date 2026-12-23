shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

// Level 4 Turbocharger-Based Gas Turbine continuous-flow Brayton cutaway field.
// Clearly distinguishes three physical zones along UV.x (s = 0 -> 1):
//   [0.00..0.34] Compressor zone (cool ambient air -> pressurized warm air, blue-cyan)
//   [0.34..0.66] Combustor zone  (continuous flame heat addition, amber-white core)
//   [0.66..1.00] Turbine & nozzle zone (expansion & heat soak, cherry-orange -> exhaust)
// Flow motion is rendered strictly by MultiMesh micro-tracers.

uniform sampler2D u_field_tex : filter_linear, repeat_disable;
uniform float u_rpm_norm : hint_range(0.0, 1.3) = 0.0;
uniform float u_flame_lit : hint_range(0.0, 1.0) = 0.0;
uniform float u_surge_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float u_surge_phase : hint_range(0.0, 6.2832) = 0.0;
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

	vec3 data = texture(u_field_tex, vec2(s, 0.5)).rgb;
	float local_p = clamp(data.r, 0.0, 1.0);
	float local_t = clamp(data.g, 0.0, 1.0);
	float local_u = clamp((data.b - 0.5) * 2.0, -1.0, 1.0);

	// Distinct zone tint base so the player instantly reads Compressor | Combustor | Turbine
	vec3 comp_tint = mix(vec3(0.06, 0.24, 0.44), vec3(0.14, 0.68, 0.96), local_p * 0.85 + u_rpm_norm * 0.25);
	vec3 comb_tint = mix(vec3(0.16, 0.14, 0.18), vec3(1.00, 0.56, 0.10), clamp(local_t * 1.15, 0.0, 1.0));
	comb_tint = mix(comb_tint, vec3(1.00, 0.92, 0.62), smoothstep(0.62, 1.0, local_t) * u_flame_lit);
	vec3 turb_tint = mix(vec3(0.14, 0.12, 0.18), vec3(0.94, 0.28, 0.08), clamp(local_t * 0.95, 0.0, 1.0));

	float w_comb = smoothstep(0.30, 0.37, s) * (1.0 - smoothstep(0.63, 0.70, s));
	float w_turb = smoothstep(0.63, 0.70, s);
	float w_comp = max(0.0, 1.0 - w_comb - w_turb);
	vec3 col = comp_tint * w_comp + comb_tint * w_comb + turb_tint * w_turb;

	// Compressor surge instability pulse inside the compressor zone (s < 0.34)
	float rev_pulse = u_surge_intensity * max(0.0, sin(u_surge_phase)) * (1.0 - smoothstep(0.28, 0.38, s));
	col = mix(col, vec3(1.00, 0.34, 0.10), rev_pulse * 0.72);

	// Crisp thin vertical zone divider ticks at Station 2->3 (0.34) and Station 3->4 (0.66)
	float div1 = smoothstep(0.010, 0.0, abs(s - 0.34));
	float div2 = smoothstep(0.010, 0.0, abs(s - 0.66));
	float ticks = max(div1, div2) * step(0.16, radial);
	col = mix(col, vec3(0.92, 0.96, 1.0), ticks * 0.68);

	// Thin live static-pressure profile line across the Brayton cycle (clearly shows continuous plateau!)
	float p_y = local_p * 0.64 - 0.32;
	float p_line = 1.0 - smoothstep(0.0, 0.055, abs(v - p_y));
	col = mix(col, vec3(0.68, 0.95, 1.0), p_line * 0.65);

	// Thin horizontal shaft centerline hint between compressor and turbine
	float shaft_line = (1.0 - smoothstep(0.0, 0.045, abs(v))) * (0.28 + 0.25 * u_rpm_norm);
	col = mix(col, vec3(0.82, 0.86, 0.92), shaft_line * 0.45);

	float dark_trim = mix(1.0, 0.84, u_lights_off);
	ALBEDO = col * dark_trim;
	ALPHA = clamp(edge_fade * (0.34 + 0.24 * max(local_p, local_t) + ticks * 0.26 + p_line * 0.20 + rev_pulse * 0.24 + abs(local_u) * 0.04) * u_active, 0.0, 0.78);
}
