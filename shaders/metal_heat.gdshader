shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_back, specular_schlick_ggx;

// Opaque brushed metal that exhibits soot, oxidation, and temperature-driven temper colors.
// Becomes semi-transparent ONLY when u_cutaway is active (never magically transparent).
uniform vec3 u_base_color : source_color = vec3(0.58, 0.56, 0.53);
uniform float u_base_roughness : hint_range(0.0, 1.0) = 0.38;
uniform float u_heat_norm : hint_range(0.0, 1.0) = 0.0;
uniform float u_soot_level : hint_range(0.0, 1.0) = 0.0;
uniform float u_cutaway : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

void fragment() {
	// Procedural horizontal brushed scratches
	float streak = hash21(vec2(floor(UV.y * 160.0), floor(UV.x * 16.0)));
	float micro = hash21(UV * 120.0);
	float scratch = mix(streak, micro, 0.25);

	// Steel temper oxidation colors driven by heat (straw -> violet -> blue -> dark oxide)
	vec3 temper = u_base_color;
	temper = mix(temper, vec3(0.76, 0.58, 0.26), smoothstep(0.18, 0.38, u_heat_norm));
	temper = mix(temper, vec3(0.46, 0.28, 0.58), smoothstep(0.38, 0.58, u_heat_norm));
	temper = mix(temper, vec3(0.24, 0.34, 0.56), smoothstep(0.58, 0.78, u_heat_norm));

	// Soot & dark oxidation coating
	float soot = clamp(u_soot_level * 0.72, 0.0, 0.78);
	vec3 final_col = mix(temper * (0.86 + 0.24 * scratch), vec3(0.07, 0.065, 0.06), soot);

	// Subtle red heat glow at extreme metal temperature
	float incand = smoothstep(0.72, 1.0, u_heat_norm);
	vec3 glow = vec3(1.0, 0.28, 0.05) * incand * 0.75;

	ALBEDO = final_col;
	METALLIC = clamp(0.88 - soot * 0.72, 0.08, 0.92);
	ROUGHNESS = clamp(u_base_roughness + (scratch - 0.5) * 0.16 + soot * 0.55, 0.15, 0.96);
	EMISSION = glow;
	ALPHA = mix(1.0, 0.24, u_cutaway);
}
