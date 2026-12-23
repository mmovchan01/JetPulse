shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

// Soda-lime thick glass vessel shader with:
//   - Subtle screen-space refraction + chromatic dispersion on curved rims & crack seams
//   - Photoelastic thermal-stress fringes growing continuously with u_stress_norm
//   - Branching Voronoi thermal-shock cracks
//   - Progressive upper-shoulder soot coating
//   - Clear center window so live pulsating flame remains sharp inside!
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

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
	float fresnel = pow(1.0 - ndv, 2.8);
	float rim_sharp = pow(1.0 - ndv, 5.2);

	// Procedural Voronoi thermal-shock crack lines (coarse primary + branching micro fractures)
	vec2 cyl_uv = vec2(atan(v_local_pos.x, v_local_pos.z) / 6.283185 + 0.5, v_local_pos.y * 5.2);
	float edge_coarse = voronoi_edge(cyl_uv + vec2(0.11, 0.23), 6.2);
	float edge_fine = voronoi_edge(cyl_uv + vec2(0.47, 0.71), 16.0);
	float crack_mask = 0.0;
	if (u_crack_damage > 0.06) {
		float thresh = mix(0.008, 0.075, clamp(u_crack_damage, 0.0, 1.0));
		float coarse = 1.0 - smoothstep(0.0, thresh, edge_coarse);
		float fine = (1.0 - smoothstep(0.0, thresh * 0.58, edge_fine)) * smoothstep(0.26, 0.88, u_crack_damage);
		float zone = smoothstep(-0.08, 0.06, v_local_pos.y) * 0.65 + 0.35;
		crack_mask = clamp((coarse + fine * 0.92) * zone, 0.0, 1.0);
	}

	// Screen-space soda-lime refraction strongest on thickened curved rim & crack edges (never blurs center!)
	float thick_mask = clamp(fresnel * 1.15 + crack_mask * 0.85, 0.0, 1.0);
	vec2 refr_dir = n.xy * (0.011 * (0.35 + fresnel * 1.8) + crack_mask * 0.018);
	float r_ch = textureLod(screen_tex, clamp(SCREEN_UV + refr_dir * 1.12, vec2(0.002), vec2(0.998)), 0.0).r;
	float g_ch = textureLod(screen_tex, clamp(SCREEN_UV + refr_dir, vec2(0.002), vec2(0.998)), 0.0).g;
	float b_ch = textureLod(screen_tex, clamp(SCREEN_UV + refr_dir * 0.88, vec2(0.002), vec2(0.998)), 0.0).b;
	vec3 refr_col = vec3(r_ch, g_ch, b_ch);

	// Subtle glass graduation rings & neck thickness cue
	float grad_band = smoothstep(0.0018, 0.0, abs(fract((v_local_pos.y + 0.08) * 28.0) - 0.5)) * smoothstep(0.04, 0.0, abs(v_local_pos.y + 0.01));
	float neck_thick = smoothstep(0.045, 0.085, v_local_pos.y);

	vec3 glass_tint = mix(vec3(0.76, 0.92, 0.93), vec3(0.42, 0.76, 0.72), clamp(fresnel * 0.85 + neck_thick * 0.50, 0.0, 1.0));
	vec3 glass_col = mix(glass_tint, refr_col * vec3(0.92, 1.0, 0.98), thick_mask * 0.55);
	glass_col = mix(glass_col, vec3(0.96, 0.99, 1.0), rim_sharp * 0.72 + grad_band * 0.16);

	// Photoelastic birefringence stress fringe pattern (amber -> violet-cyan shimmer as stress climbs!)
	float stress_vis = smoothstep(0.38, 1.12, u_stress_norm);
	float fringe = 0.5 + 0.5 * sin((v_local_pos.y * 42.0 + sin(cyl_uv.x * 18.0) * 1.8) * (0.6 + u_stress_norm * 1.4));
	vec3 stress_col = mix(vec3(1.0, 0.52, 0.16), vec3(0.74, 0.36, 0.98), fringe * 0.65);
	glass_col = mix(glass_col, stress_col, stress_vis * (0.20 + 0.24 * fresnel));

	// Soot clinging hardest to upper shoulder
	float soot_grad = smoothstep(-0.09, 0.085, v_local_pos.y);
	float soot_amt = clamp(u_soot_level * (0.28 + 0.66 * soot_grad), 0.0, 0.82);
	glass_col = mix(glass_col, vec3(0.04, 0.038, 0.035), soot_amt);

	// Bright silver-white crack seams catching rim light
	glass_col = mix(glass_col, vec3(0.96, 0.99, 1.0), crack_mask * 0.94);

	float glow = smoothstep(0.42, 1.0, u_heat_norm);
	vec3 thermal_emission = mix(vec3(0.75, 0.18, 0.03), vec3(1.0, 0.48, 0.12), glow) * glow * 0.55;
	thermal_emission += stress_col * (crack_mask * stress_vis * 0.78 + fringe * stress_vis * fresnel * 0.18);
	thermal_emission += vec3(0.86, 0.94, 1.0) * crack_mask * 0.20;

	// Clear window through center so combustion pulses & diffuser stay razor-sharp
	float base_alpha = mix(0.035, 0.36, fresnel);
	float final_alpha = clamp(base_alpha + soot_amt * 0.38 + crack_mask * 0.72 + grad_band * 0.08, 0.03, 0.90);
	if (is_cut_edge) {
		glass_col = vec3(0.45, 0.88, 0.96);
		final_alpha = 0.86;
		thermal_emission = vec3(0.18, 0.50, 0.65);
	}

	ALBEDO = glass_col;
	ALPHA = final_alpha;
	ROUGHNESS = clamp(0.04 + soot_amt * 0.80 + crack_mask * 0.42, 0.035, 0.95);
	METALLIC = 0.04;
	SPECULAR = 0.50;
	CLEARCOAT = 0.52;
	CLEARCOAT_ROUGHNESS = 0.06;
	EMISSION = thermal_emission;
}
