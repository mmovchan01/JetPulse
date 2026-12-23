shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// Opaque brushed metal with micro-scratches, clearcoat sheen, soot coating,
// heat temper oxidation bands, and incandescent glow.
// In cutaway mode (u_cutaway > 0.5), slices the front half (z > 0) cleanly open
// like a true CAD engineering cross-section: back half stays 100% solid opaque metal,
// interior wall is darkened oxidized brushed steel, and the cut wall edge is painted red.
uniform vec3 u_base_color : source_color = vec3(0.58, 0.56, 0.53);
uniform float u_base_roughness : hint_range(0.0, 1.0) = 0.34;
uniform float u_heat_norm : hint_range(0.0, 1.0) = 0.0;
uniform float u_soot_level : hint_range(0.0, 1.0) = 0.0;
uniform float u_cutaway : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_local_pos;
varying vec3 v_local_nrm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

void vertex() {
	v_local_pos = VERTEX;
	v_local_nrm = NORMAL;
}

void fragment() {
	bool is_cut_edge = false;
	if (u_cutaway > 0.5) {
		if (v_local_pos.z > 0.002) {
			discard;
		}
		if (v_local_pos.z > -0.0045) {
			is_cut_edge = true;
		}
	}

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

	// Detect true geometric inner cavity wall (works cleanly for both solid double-walled lathe meshes and cutaway!)
	bool is_inner = dot(v_local_pos.xz, v_local_nrm.xz) < -0.0001;

	// Darken exposed inner cavity wall so it reads clearly as a thick machined chamber
	float soot_amt = clamp(u_soot_level * (0.45 + 0.55 * UV.y), 0.0, 0.84);
	vec3 final_col = mix(temper * (0.88 + 0.24 * scratch), vec3(0.055, 0.05, 0.048), soot_amt);
	if (is_inner) {
		final_col = mix(u_base_color * (0.36 + 0.20 * scratch), vec3(0.05, 0.045, 0.04), clamp(soot_amt * 1.15 + 0.26, 0.0, 0.90));
	}

	// Glowing incandescent red-orange emission at extreme metal temperature
	float incand = smoothstep(0.68, 1.0, u_heat_norm);
	vec3 glow = mix(vec3(0.95, 0.18, 0.03), vec3(1.0, 0.54, 0.14), incand) * incand * 1.10;

	if (is_cut_edge) {
		// Classic technical-illustration vermilion section-cut wall edge
		ALBEDO = vec3(0.84, 0.22, 0.13);
		METALLIC = 0.05;
		ROUGHNESS = 0.48;
		SPECULAR = 0.35;
		CLEARCOAT = 0.0;
		EMISSION = vec3(0.18, 0.04, 0.02);
		ALPHA = 1.0;
	} else {
		ALBEDO = final_col;
		METALLIC = (!is_inner) ? clamp(0.94 - soot_amt * 0.78, 0.10, 0.96) : 0.76;
		ROUGHNESS = clamp(u_base_roughness + (scratch - 0.5) * 0.18 + soot_amt * 0.58 + (is_inner ? 0.22 : 0.0), 0.12, 0.96);
		SPECULAR = 0.85;
		CLEARCOAT = (!is_inner) ? clamp((1.0 - soot_amt) * 0.45, 0.0, 0.5) : 0.0;
		CLEARCOAT_ROUGHNESS = 0.22;
		EMISSION = (!is_inner) ? glow : glow * 0.55;
		ALPHA = 1.0;
	}
}
