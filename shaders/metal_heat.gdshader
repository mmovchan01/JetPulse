shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_back, specular_schlick_ggx;

// Opaque brushed metal with micro-scratches, clearcoat sheen, soot coating,
// heat temper oxidation bands, and incandescent glow. Transparent ONLY on u_cutaway.
uniform vec3 u_base_color : source_color = vec3(0.58, 0.56, 0.53);
uniform float u_base_roughness : hint_range(0.0, 1.0) = 0.34;
uniform float u_heat_norm : hint_range(0.0, 1.0) = 0.0;
uniform float u_soot_level : hint_range(0.0, 1.0) = 0.0;
uniform float u_cutaway : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

void fragment() {
	// Horizontal brushed lathe grooves + subtle vertical handling micro-scratches
	float streak = hash21(vec2(floor(UV.y * 220.0), floor(UV.x * 12.0)));
	float fine = hash21(vec2(floor(UV.y * 420.0), floor(UV.x * 48.0)));
	float scratch = mix(streak, fine, 0.30);

	// Steel / aluminum temper oxidation progression (straw -> bronze -> violet -> cobalt -> dark oxide)
	vec3 temper = u_base_color;
	temper = mix(temper, vec3(0.84, 0.66, 0.30), smoothstep(0.16, 0.34, u_heat_norm));
	temper = mix(temper, vec3(0.56, 0.30, 0.60), smoothstep(0.34, 0.54, u_heat_norm));
	temper = mix(temper, vec3(0.24, 0.38, 0.66), smoothstep(0.54, 0.76, u_heat_norm));
	temper = mix(temper, vec3(0.20, 0.19, 0.22), smoothstep(0.76, 0.96, u_heat_norm));

	// Vertical heat gradient (hotter upper wall) + matte black soot coating
	float soot_amt = clamp(u_soot_level * (0.45 + 0.55 * UV.y), 0.0, 0.84);
	vec3 final_col = mix(temper * (0.88 + 0.24 * scratch), vec3(0.055, 0.05, 0.048), soot_amt);

	// Glowing incandescent red-orange emission at extreme metal temperature
	float incand = smoothstep(0.68, 1.0, u_heat_norm);
	vec3 glow = mix(vec3(0.95, 0.18, 0.03), vec3(1.0, 0.54, 0.14), incand) * incand * 1.15;

	// Clean holographic Fresnel rim when cutaway mode makes the shell translucent
	float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 3.0);
	float cut_rim = fresnel * u_cutaway;
	glow += vec3(0.22, 0.72, 1.0) * cut_rim * 0.45;

	ALBEDO = final_col;
	METALLIC = clamp(0.94 - soot_amt * 0.78, 0.10, 0.96);
	ROUGHNESS = clamp(u_base_roughness + (scratch - 0.5) * 0.18 + soot_amt * 0.58, 0.12, 0.96);
	SPECULAR = 0.85;
	CLEARCOAT = clamp((1.0 - soot_amt) * 0.45, 0.0, 0.5);
	CLEARCOAT_ROUGHNESS = 0.22;
	EMISSION = glow;
	ALPHA = mix(1.0, 0.20 + cut_rim * 0.35, u_cutaway);
}
