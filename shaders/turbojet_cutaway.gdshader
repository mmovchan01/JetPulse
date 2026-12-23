shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

// Inline single-spool small turbojet axial X-ray cutaway shader.
// Separates: Intake [0..0.16] | Compressor [0.16..0.36] | Annular Combustor [0.36..0.62]
//          | Axial Turbine [0.62..0.80] | Converging Nozzle [0.80..1.00].
// Flow motion is rendered strictly by MultiMesh micro-tracers.

uniform sampler2D u_field_tex : filter_linear, repeat_disable;
uniform float u_rpm_norm : hint_range(0.0, 1.3) = 0.0;
uniform float u_flame_lit : hint_range(0.0, 1.0) = 0.0;
uniform float u_surge_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float u_surge_phase : hint_range(0.0, 6.283185) = 0.0;
uniform float u_lights_off : hint_range(0.0, 1.0) = 0.0;
uniform float u_active : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	if (u_active < 0.5) {
		discard;
	}
	float s = clamp(UV.x, 0.0, 1.0);
	float y_c = abs(UV.y - 0.5) * 2.0;

	// Taper silhouette smoothly along inline turbojet stations (bellmouth -> barrel -> nozzle)
	float half_h = 0.90;
	if (s < 0.16) {
		half_h = mix(0.96, 0.72, s / 0.16);
	} else if (s < 0.36) {
		half_h = mix(0.72, 0.86, (s - 0.16) / 0.20);
	} else if (s < 0.62) {
		half_h = 0.88;
	} else if (s < 0.80) {
		half_h = mix(0.86, 0.70, (s - 0.62) / 0.18);
	} else {
		half_h = mix(0.70, 0.44, (s - 0.80) / 0.20);
	}
	if (y_c > half_h) {
		discard;
	}

	vec4 fld = texture(u_field_tex, vec2(s, 0.5));
	float u_val = fld.r * 2.0 - 1.0;
	float t_val = clamp(fld.g, 0.0, 1.0);
	float p_val = clamp(fld.b, 0.0, 1.0);

	// Station base palette: cool cyan air -> warm compressed -> orange combustor -> crimson turbine -> exhaust
	vec3 col = vec3(0.07, 0.16, 0.28);
	if (s < 0.16) {
		col = mix(vec3(0.08, 0.20, 0.34), vec3(0.18, 0.52, 0.78), clamp(u_val * 0.85, 0.0, 1.0));
	} else if (s < 0.36) {
		col = mix(vec3(0.10, 0.30, 0.52), vec3(0.24, 0.78, 0.98), clamp(p_val * 0.90 + 0.15 * u_rpm_norm, 0.0, 1.0));
	} else if (s < 0.62) {
		float core_h = (1.0 - smoothstep(0.18, 0.82, y_c));
		vec3 comb_hot = mix(vec3(0.86, 0.26, 0.04), vec3(1.0, 0.74, 0.24), clamp(t_val * 1.15, 0.0, 1.0));
		col = mix(vec3(0.22, 0.24, 0.30), comb_hot, u_flame_lit * (0.48 + 0.52 * core_h) * clamp(t_val + 0.25, 0.0, 1.0));
	} else if (s < 0.80) {
		col = mix(vec3(0.28, 0.14, 0.16), vec3(0.96, 0.42, 0.12), clamp(t_val * 1.10, 0.0, 1.0));
	} else {
		col = mix(vec3(0.18, 0.14, 0.18), vec3(0.98, 0.58, 0.20), clamp(t_val * 0.95 + p_val * 0.25, 0.0, 1.0));
	}

	// Subtle horizontal pressure contour band along centerline
	float p_bar = smoothstep(0.025, 0.0, abs((1.0 - y_c / half_h) - clamp(p_val * 0.82 + 0.12, 0.05, 0.95)));
	col += vec3(0.45, 0.85, 1.0) * p_bar * 0.30;

	// Central rotating shaft axis line + inner annular combustor divider
	float shaft = smoothstep(0.032, 0.008, y_c) * step(0.14, s) * step(s, 0.80);
	col = mix(col, vec3(0.80, 0.86, 0.94), shaft * 0.65);

	// Station boundary hairline ticks (1|2|3|4|5|8)
	float tick = smoothstep(0.005, 0.0, abs(s - 0.16))
		+ smoothstep(0.005, 0.0, abs(s - 0.36))
		+ smoothstep(0.005, 0.0, abs(s - 0.62))
		+ smoothstep(0.005, 0.0, abs(s - 0.80));
	col = mix(col, vec3(0.92, 0.96, 1.0), clamp(tick, 0.0, 1.0) * 0.55);

	// Surge instability reverse-pressure crimson flash in intake & compressor
	if (s < 0.38 && u_surge_intensity > 0.05) {
		float pulse = max(0.0, sin(u_surge_phase));
		col = mix(col, vec3(1.0, 0.16, 0.08), u_surge_intensity * pulse * 0.68);
	}

	float edge_fade = smoothstep(half_h, half_h - 0.08, y_c);
	float gain = mix(0.84, 1.18, u_lights_off);
	ALBEDO = col * gain;
	ALPHA = clamp((0.36 + 0.32 * p_val + 0.24 * u_flame_lit * t_val) * edge_fade, 0.18, 0.82);
}
