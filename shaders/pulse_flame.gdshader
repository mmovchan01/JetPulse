shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Stage 3.5 physics-driven flame plume shader:
//   - Color and HDR radiance driven directly by ThermoOptics thermal blackbody emission
//     plus weaker blue premixed chemiluminescence (CH*/C2*) — NO preset colors!
//   - Lean/stoichiometric mixtures reveal a crisp blue inner flame cone; rich mixtures
//     shift strongly into glowing orange-amber incandescent soot.
//   - Subsonic jam-jar & U-tube exhaust NEVER renders shock diamonds (u_show_shock_diamonds == 0).

uniform float u_intensity : hint_range(0.0, 1.5) = 0.0;
uniform float u_pulse_phase : hint_range(0.0, 100.0) = 0.0;
uniform float u_phi : hint_range(0.0, 4.0) = 1.0;
uniform float u_thermal_lum : hint_range(0.0, 5.0) = 0.0;
uniform float u_chemi_lum : hint_range(0.0, 2.0) = 0.0;
uniform vec3 u_thermal_color : source_color = vec3(1.0, 0.45, 0.10);
uniform vec3 u_chemi_color : source_color = vec3(0.16, 0.44, 1.0);
uniform float u_lights_off : hint_range(0.0, 1.0) = 0.0;
uniform float u_soot : hint_range(0.0, 1.0) = 0.0;
uniform float u_spark : hint_range(0.0, 1.0) = 0.0;
uniform float u_show_shock_diamonds : hint_range(0.0, 1.0) = 0.0;

varying vec2 v_uv;
varying float v_height;

void vertex() {
	v_uv = UV;
	v_height = clamp(1.0 - UV.y, 0.0, 1.0);
	float flicker = sin(VERTEX.y * 28.0 - u_pulse_phase * 5.0) * 0.004 * u_intensity;
	float pulse_swell = 0.90 + 0.16 * sin(u_pulse_phase);
	VERTEX.x *= pulse_swell;
	VERTEX.z *= pulse_swell;
	VERTEX.x += flicker;
}

void fragment() {
	float h = v_height;
	float center = 1.0 - abs(v_uv.x * 2.0 - 1.0);
	float radial = clamp(center, 0.0, 1.0);
	float ripple = 0.5 + 0.5 * sin(h * 18.0 - u_pulse_phase * 3.8 + sin(v_uv.x * 12.0));
	float shape = pow(radial, 1.35) * (1.0 - smoothstep(0.55, 1.0, h)) * (0.72 + 0.28 * ripple);

	// Inner premixed chemiluminescence zone peaks near throat in lean/stoichiometric combustion
	float lean_inner = smoothstep(0.52, 0.02, h) * pow(radial, 2.0);
	float rich_mask = smoothstep(1.18, 1.75, u_phi);

	// Physically decomposed thermal soot + blue premixed emission
	float tot_lum = max(u_thermal_lum + u_chemi_lum, 0.001);
	float chemi_share = clamp((u_chemi_lum / tot_lum) * (1.15 - 0.80 * rich_mask), 0.0, 1.0);
	vec3 base_core = mix(u_thermal_color, u_chemi_color, clamp(chemi_share * (0.55 + 0.85 * lean_inner), 0.0, 0.95));
	vec3 outer_plume = mix(u_thermal_color, vec3(0.95, 0.34, 0.05), rich_mask * 0.55);
	vec3 flame_rgb = mix(outer_plume, base_core, clamp(lean_inner * 0.9 + (1.0 - h) * 0.35, 0.0, 1.0));

	// Hot blue-white spark arc inside throat
	vec3 spark_col = vec3(0.75, 0.90, 1.0) * u_spark * smoothstep(0.32, 0.0, h) * 3.8;

	// Luminance-driven HDR radiance (triggers subtle bloom strictly proportional to flame_luminance!)
	float hdr_scale = (0.70 + tot_lum * 1.15) * mix(1.0, 1.55, u_lights_off);
	// Dark soot tip attenuates tail when mixture is overly rich
	float soot_dim = 1.0 - u_soot * 0.45 * smoothstep(0.25, 0.95, h);
	vec3 out_col = flame_rgb * hdr_scale * soot_dim + spark_col;

	// Strictly zero shock diamonds unless u_show_shock_diamonds > 0.5 (never true on subsonic exhaust!)
	if (u_show_shock_diamonds > 0.5) {
		float shock = pow(0.5 + 0.5 * cos(h * 34.0), 6.0) * pow(radial, 2.2) * (1.0 - h);
		out_col += vec3(0.95, 0.90, 1.0) * shock * 2.0;
	}

	float alpha = clamp(shape * clamp(u_intensity * 1.05, 0.0, 1.0) + u_spark * 0.65 * smoothstep(0.25, 0.0, h), 0.0, 0.92);
	ALBEDO = out_col;
	ALPHA = alpha;
}
