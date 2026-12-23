shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

uniform float u_heat_norm : hint_range(0.0, 1.0) = 0.0;
uniform float u_stress_norm : hint_range(0.0, 1.5) = 0.0;
uniform float u_crack_damage : hint_range(0.0, 1.0) = 0.0;
uniform float u_soot_level : hint_range(0.0, 1.0) = 0.0;
uniform float u_cutaway : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float voronoi_edge(vec2 uv, float scale) {
	vec2 p = uv * scale;
	vec2 ip = floor(p);
	vec2 fp = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(hash21(ip + g), hash21(ip + g + 17.3));
			vec2 r = g + o - fp;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return sqrt(d2) - sqrt(d1);
}

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	bool is_cut_edge = false;
	if (u_cutaway > 0.5) {
		if (v_local_pos.z > 0.002) {
			discard;
		}
		if (v_local_pos.z > -0.0038) {
			is_cut_edge = true;
		}
	}

	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(abs(dot(n, v)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.0);
	float rim_sharp = pow(1.0 - ndv, 5.5);

	// Procedural Voronoi thermal-shock crack lines (crisp bright refractive seams)
	vec2 cyl_uv = vec2(atan(v_local_pos.x, v_local_pos.z) / 6.283185 + 0.5, v_local_pos.y * 5.2);
	float edge_coarse = voronoi_edge(cyl_uv + vec2(0.11, 0.23), 6.5);
	float edge_fine = voronoi_edge(cyl_uv + vec2(0.47, 0.71), 15.0);
	float crack_mask = 0.0;
	if (u_crack_damage > 0.08) {
		float thresh = mix(0.008, 0.072, clamp(u_crack_damage, 0.0, 1.0));
		float coarse = 1.0 - smoothstep(0.0, thresh, edge_coarse);
		float fine = (1.0 - smoothstep(0.0, thresh * 0.60, edge_fine)) * smoothstep(0.30, 0.90, u_crack_damage);
		float zone = smoothstep(-0.08, 0.06, v_local_pos.y) * 0.65 + 0.35;
		crack_mask = clamp((coarse + fine * 0.90) * zone, 0.0, 1.0);
	}

	// Subtle glass graduation rings near lower-middle cylinder for scale cue
	float grad_band = smoothstep(0.0018, 0.0, abs(fract((v_local_pos.y + 0.08) * 28.0) - 0.5)) * smoothstep(0.04, 0.0, abs(v_local_pos.y + 0.01));
	float neck_thick = smoothstep(0.045, 0.085, v_local_pos.y);

	// Soda-lime thick glass tint (deeper aqua-green at base, shoulder, and rim edges)
	vec3 glass_col = mix(vec3(0.76, 0.91, 0.93), vec3(0.48, 0.78, 0.76), clamp(fresnel * 0.8 + neck_thick * 0.45, 0.0, 1.0));
	glass_col = mix(glass_col, vec3(0.95, 0.98, 1.0), rim_sharp * 0.70 + grad_band * 0.16);

	// Subtle amber stress shimmer as glass approaches brittle limit
	float stress_vis = smoothstep(0.50, 1.15, u_stress_norm);
	vec3 stress_col = vec3(1.0, 0.52, 0.16);
	glass_col = mix(glass_col, stress_col, stress_vis * 0.28);

	// Soot clinging hardest to upper shoulder
	float soot_grad = smoothstep(-0.09, 0.085, v_local_pos.y);
	float soot_amt = clamp(u_soot_level * (0.28 + 0.66 * soot_grad), 0.0, 0.82);
	glass_col = mix(glass_col, vec3(0.04, 0.038, 0.035), soot_amt);

	// Bright silver-white crack lines with orange stress glint
	glass_col = mix(glass_col, vec3(0.96, 0.98, 1.0), crack_mask * 0.92);

	float glow = smoothstep(0.42, 1.0, u_heat_norm);
	vec3 thermal_emission = mix(vec3(0.75, 0.18, 0.03), vec3(1.0, 0.48, 0.12), glow) * glow * 0.60;
	thermal_emission += stress_col * crack_mask * stress_vis * 0.75;
	thermal_emission += vec3(0.85, 0.93, 1.0) * crack_mask * 0.18;

	// Clear window through center so combustion pulses & diffuser stay razor-sharp (zero white blowout!)
	float base_alpha = mix(0.032, 0.30, fresnel);
	float final_alpha = clamp(base_alpha + soot_amt * 0.36 + crack_mask * 0.68 + grad_band * 0.08, 0.025, 0.88);
	if (is_cut_edge) {
		glass_col = vec3(0.45, 0.88, 0.96);
		final_alpha = 0.82;
		thermal_emission = vec3(0.18, 0.50, 0.65);
	}

	ALBEDO = glass_col;
	ALPHA = final_alpha;
	ROUGHNESS = clamp(0.045 + soot_amt * 0.80 + crack_mask * 0.40, 0.04, 0.95);
	METALLIC = 0.04;
	SPECULAR = 0.42;
	CLEARCOAT = 0.40;
	CLEARCOAT_ROUGHNESS = 0.07;
	EMISSION = thermal_emission;
}
