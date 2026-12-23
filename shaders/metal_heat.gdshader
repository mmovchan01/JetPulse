shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// Opaque brushed metal with lathe streaks, diagonal handling scratches, clearcoat sheen,
// mottled oxidation patina, soot buildup near exhaust lip, axial heat-temper bands,
// and incandescent glow. In cutaway mode (u_cutaway > 0.5), cleanly slices z > 0 open
// with vermilion technical-illustration cut edges.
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

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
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

	// Horizontal brushed lathe grooves + diagonal handling micro-scratches
	float streak = hash21(vec2(floor(UV.y * 240.0), floor(UV.x * 14.0)));
	float fine = hash21(vec2(floor(UV.y * 460.0), floor(UV.x * 52.0)));
	float scuff_line = smoothstep(0.965, 0.995, vnoise(vec2(UV.x * 18.0 + UV.y * 24.0, UV.y * 12.0 - UV.x * 8.0)));
	float scratch = clamp(mix(streak, fine, 0.34) + scuff_line * 0.45, 0.0, 1.0);

	// Mottled oxidation patina strongest on heated/aged surfaces
	float patina = vnoise(vec2(UV.x * 14.0, UV.y * 18.0)) * 0.65 + vnoise(vec2(UV.x * 38.0, UV.y * 42.0)) * 0.35;

	// Axial heat gradient: clamped base stays cooler while combustion chamber mid/shoulder peaks hot!
	float axial_hot = smoothstep(-0.10, 0.03, v_local_pos.y) * (1.0 - 0.16 * smoothstep(0.06, 0.12, v_local_pos.y));
	float local_heat = clamp(u_heat_norm * (0.44 + 0.72 * axial_hot) + (patina - 0.5) * 0.10 * u_heat_norm, 0.0, 1.0);

	// Steel / aluminum temper oxidation progression (straw -> bronze -> violet -> cobalt -> dark oxide)
	vec3 temper = u_base_color;
	temper = mix(temper, vec3(0.84, 0.66, 0.30), smoothstep(0.14, 0.32, local_heat));
	temper = mix(temper, vec3(0.56, 0.28, 0.62), smoothstep(0.32, 0.52, local_heat));
	temper = mix(temper, vec3(0.22, 0.38, 0.68), smoothstep(0.52, 0.74, local_heat));
	temper = mix(temper, vec3(0.18, 0.17, 0.20), smoothstep(0.74, 0.95, local_heat));
	// Subtle dark oxide flaking specks at high cumulative temperature
	float oxide_scale = smoothstep(0.45, 0.92, local_heat) * smoothstep(0.42, 0.85, patina);
	temper = mix(temper, vec3(0.14, 0.12, 0.11), oxide_scale * 0.45);

	// Detect true geometric inner cavity wall (works for both double-walled lathe meshes and cutaway!)
	bool is_inner = dot(v_local_pos.xz, v_local_nrm.xz) < -0.0001;

	// Soot accumulation concentrated near upper shoulder and exhaust lip
	float soot_grad = smoothstep(-0.08, 0.09, v_local_pos.y);
	float soot_amt = clamp(u_soot_level * (0.34 + 0.66 * soot_grad) * (0.8 + 0.35 * patina), 0.0, 0.86);
	vec3 final_col = mix(temper * (0.86 + 0.28 * scratch), vec3(0.05, 0.046, 0.042), soot_amt);
	if (is_inner) {
		final_col = mix(u_base_color * (0.34 + 0.22 * scratch), vec3(0.045, 0.040, 0.038), clamp(soot_amt * 1.18 + 0.28, 0.0, 0.92));
	}

	// Glowing incandescent red-orange emission at extreme local metal temperature
	float incand = smoothstep(0.66, 1.0, local_heat);
	vec3 glow = mix(vec3(0.95, 0.18, 0.03), vec3(1.0, 0.56, 0.15), incand) * incand * 1.15;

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
		METALLIC = (!is_inner) ? clamp(0.95 - soot_amt * 0.80 - oxide_scale * 0.55, 0.08, 0.97) : 0.72;
		ROUGHNESS = clamp(u_base_roughness + (scratch - 0.5) * 0.20 + soot_amt * 0.56 + oxide_scale * 0.28 + (is_inner ? 0.24 : 0.0), 0.11, 0.96);
		SPECULAR = 0.88;
		CLEARCOAT = (!is_inner) ? clamp((1.0 - soot_amt - oxide_scale * 0.6) * 0.48, 0.0, 0.52) : 0.0;
		CLEARCOAT_ROUGHNESS = 0.20;
		EMISSION = (!is_inner) ? glow : glow * 0.55;
		ALPHA = 1.0;
	}
}
