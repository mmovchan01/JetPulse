shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Volumetric-feel subsonic pulsating combustion & exhaust plume (NO Mach diamonds).
// Sharp dynamic phase contrast reveals individual pulses clearly through the glass jar.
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
	float pulse_scale = 0.68 + 0.42 * pow(0.5 + 0.5 * sin(u_phase), 1.6);
	if (u_is_exhaust > 0.5) {
		float sway = sin(VERTEX.y * 22.0 - u_phase * 2.2) * 0.011 * clamp(u_velocity_norm, 0.0, 1.0);
		VERTEX.x += sway;
		VERTEX.xz *= 0.85 + 0.25 * clamp(u_velocity_norm, 0.0, 1.0);
	} else {
		VERTEX.xz *= pulse_scale;
		VERTEX.y *= 0.82 + 0.24 * max(0.0, sin(u_phase));
	}
}

void fragment() {
	// Strong pulse contrast (never a flat static bulb glow)
	float wave = pow(0.5 + 0.5 * sin(u_phase), 2.4);
	float pulse = 0.10 + 1.45 * wave;

	float n1 = noise(vec2(v_uv.x * 7.0, v_uv.y * 9.0 - u_phase * 1.1));
	float n2 = noise(vec2(v_uv.x * 13.0 + 3.1, v_uv.y * 17.0 - u_phase * 1.7));
	float turb = mix(n1, n2, 0.42);

	// Equivalence-ratio flame palette:
	// Lean -> icy cobalt-blue flicker; Optimal -> incandescent white-cyan core + golden outer; Rich -> crimson-amber
	vec3 lean_col = vec3(0.28, 0.56, 1.0);
	vec3 opt_core = vec3(0.76, 0.96, 1.0);
	vec3 opt_mid = vec3(0.26, 0.78, 1.0);
	vec3 opt_outer = vec3(1.0, 0.62, 0.14);
	vec3 rich_col = vec3(1.0, 0.28, 0.04);

	float radial = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	vec3 base_col = mix(lean_col, opt_mid, smoothstep(0.55, 1.05, u_phi));
	base_col = mix(base_col, opt_outer, smoothstep(0.18, 0.78, turb + (1.0 - radial) * 0.35) * smoothstep(0.65, 1.35, u_phi));
	base_col = mix(base_col, opt_core, pow(radial, 2.2) * smoothstep(0.72, 1.35, u_phi) * 0.65);
	base_col = mix(base_col, rich_col, smoothstep(1.30, 2.55, u_phi));

	float mask = 1.0;
	if (u_is_exhaust > 0.5) {
		float h = clamp(v_uv.y, 0.0, 1.0);
		float puff = smoothstep(0.12, 0.88, turb + 0.22);
		float outflow_only = smoothstep(0.02, 0.34, u_velocity_norm);
		mask = (1.0 - smoothstep(0.10, 0.98, h)) * pow(radial, 0.95) * puff * outflow_only * (0.35 + 1.05 * wave);
	} else {
		float core = pow(radial, 0.78) * (0.50 + 0.72 * turb);
		float intake_dim = mix(0.24, 1.25, smoothstep(-0.35, 0.50, u_velocity_norm));
		mask = core * pulse * intake_dim;
	}

	float soot_dim = mix(1.0, 0.52, u_soot * 0.65);
	float energy = u_intensity * mask * soot_dim * (u_is_exhaust > 0.5 ? 1.45 : 1.32);

	ALBEDO = base_col * energy;
	ALPHA = clamp(energy * 0.85, 0.0, 0.90);
}
