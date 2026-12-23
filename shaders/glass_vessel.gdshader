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

// Voronoi edge distance used for procedural glass thermal-shock crack lines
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
	float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 3.0);

	// Procedural crack pattern grows outward as u_crack_damage increases
	vec2 cyl_uv = vec2(atan(v_local_pos.x, v_local_pos.z) / 6.283185 + 0.5, v_local_pos.y * 5.0);
	float edge_coarse = voronoi_edge(cyl_uv + vec2(0.11, 0.23), 6.0);
	float edge_fine = voronoi_edge(cyl_uv + vec2(0.47, 0.71), 13.0);
	float crack_mask = 0.0;
	if (u_crack_damage > 0.08) {
		float thresh = mix(0.005, 0.065, clamp(u_crack_damage, 0.0, 1.0));
		float coarse = 1.0 - smoothstep(0.0, thresh, edge_coarse);
		float fine = (1.0 - smoothstep(0.0, thresh * 0.65, edge_fine)) * smoothstep(0.35, 0.9, u_crack_damage);
		// Bias cracks near hottest shoulder/upper zone
		float zone = smoothstep(-0.08, 0.06, v_local_pos.y) * 0.65 + 0.35;
		crack_mask = clamp((coarse + fine * 0.85) * zone, 0.0, 1.0);
	}

	// Base glass tint (slight green-cyan soda-lime hue)
	vec3 glass_col = vec3(0.76, 0.90, 0.92);
	// Subtle stress tint (amber-orange shimmer when thermal stress exceeds 55% limit)
	float stress_vis = smoothstep(0.50, 1.15, u_stress_norm);
	vec3 stress_col = vec3(1.0, 0.55, 0.22);
	glass_col = mix(glass_col, stress_col, stress_vis * 0.22);

	// Soot accumulates strongest toward upper wall and shoulder
	float soot_grad = smoothstep(-0.09, 0.09, v_local_pos.y);
	float soot_amt = clamp(u_soot_level * (0.28 + 0.62 * soot_grad), 0.0, 0.78);
	glass_col = mix(glass_col, vec3(0.05, 0.045, 0.04), soot_amt);

	// Bright silver-white crack highlights
	glass_col = mix(glass_col, vec3(0.92, 0.96, 1.0), crack_mask * 0.85);

	// Thermal glow from hot glass surface
	float glow = smoothstep(0.45, 1.0, u_heat_norm);
	vec3 thermal_emission = mix(vec3(0.75, 0.20, 0.04), vec3(1.0, 0.45, 0.12), glow) * glow * 0.55;
	thermal_emission += stress_col * crack_mask * stress_vis * 0.6;

	float base_alpha = mix(0.14, 0.52, fresnel);
	base_alpha = mix(base_alpha, 0.10, u_cutaway * 0.65);
	float final_alpha = clamp(base_alpha + soot_amt * 0.42 + crack_mask * 0.62, 0.06, 0.90);

	ALBEDO = glass_col;
	ALPHA = final_alpha;
	ROUGHNESS = clamp(0.06 + soot_amt * 0.78 + crack_mask * 0.45, 0.04, 0.95);
	METALLIC = 0.04;
	EMISSION = thermal_emission;
}
