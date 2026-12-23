shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Subsonic pulsating flame and exhaust plume (no Mach diamonds).
// High dynamic pulse contrast so crouching close to the glass jar clearly reveals individual pulses.
uniform float u_intensity : hint_range(0.0, 1.5) = 0.0;
uniform float u_phi : hint_range(0.0, 4.0) = 1.0;
uniform float u_velocity_norm : hint_range(-1.0, 1.0) = 0.0;
uniform float u_phase : hint_range(0.0, 6.283185) = 0.0;
uniform float u_soot : hint_range(0.0, 1.0) = 0.0;
uniform float u_is_exhaust : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_pos;
varying vec2 v_uv;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_pos = VERTEX;
	v_uv = UV;
	// Rhythmic radial expansion/contraction driven by cycle phase
	float pulse_scale = 0.72 + 0.36 * max(0.0, sin(u_phase));
	if (u_is_exhaust > 0.5) {
		float sway = sin(VERTEX.y * 18.0 - u_phase * 2.0) * 0.009 * clamp(u_velocity_norm, 0.0, 1.0);
		VERTEX.x += sway;
	} else {
		VERTEX.xz *= pulse_scale;
	}
}

void fragment() {
	// Strong pulse contrast (never a flat static glow)
	float wave = pow(0.5 + 0.5 * sin(u_phase), 2.2);
	float pulse = 0.12 + 1.25 * wave;

	float n1 = noise(vec2(v_uv.x * 6.0, v_uv.y * 8.0 - u_phase * 0.9));
	float n2 = noise(vec2(v_uv.x * 11.0 + 3.1, v_uv.y * 14.0 - u_phase * 1.4));
	float turb = mix(n1, n2, 0.45);

	// Color strictly driven by equivalence ratio phi:
	// Lean -> pale blue-violet flicker; Optimal -> cyan-blue core + bright amber; Rich -> orange-red smoky
	vec3 lean_col = vec3(0.32, 0.56, 1.0);
	vec3 opt_col = vec3(0.45, 0.88, 1.0);
	vec3 opt_outer = vec3(1.0, 0.64, 0.18);
	vec3 rich_col = vec3(1.0, 0.32, 0.06);

	vec3 flame_col = mix(lean_col, opt_col, smoothstep(0.55, 1.05, u_phi));
	flame_col = mix(flame_col, opt_outer, smoothstep(0.22, 0.80, turb) * smoothstep(0.65, 1.35, u_phi));
	flame_col = mix(flame_col, rich_col, smoothstep(1.30, 2.55, u_phi));

	float mask = 1.0;
	if (u_is_exhaust > 0.5) {
		float h = clamp(v_uv.y, 0.0, 1.0);
		float radial = abs(dot(normalize(NORMAL), normalize(VIEW)));
		float puff = smoothstep(0.15, 0.85, turb + 0.25);
		float outflow_only = smoothstep(0.02, 0.35, u_velocity_norm);
		mask = (1.0 - smoothstep(0.15, 0.98, h)) * pow(radial, 0.85) * puff * outflow_only * (0.4 + 0.9 * wave);
	} else {
		float radial = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
		float core = pow(radial, 0.72) * (0.55 + 0.65 * turb);
		float intake_dim = mix(0.28, 1.22, smoothstep(-0.35, 0.5, u_velocity_norm));
		mask = core * pulse * intake_dim;
	}

	float soot_dim = mix(1.0, 0.50, u_soot * 0.65);
	float energy = u_intensity * mask * soot_dim * (u_is_exhaust > 0.5 ? 2.5 : 2.35);

	ALBEDO = flame_col * energy;
	ALPHA = clamp(energy * 0.9, 0.0, 0.95);
}
