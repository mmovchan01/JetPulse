shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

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
	float wave = pow(0.5 + 0.5 * sin(u_phase), 1.5);
	float pulse_scale = 0.70 + 0.36 * wave;
	float flicker = sin(u_phase * 3.7 + VERTEX.y * 42.0 + TIME * 0.8) * 0.0020;
	if (u_is_exhaust > 0.5) {
		float sway_x = sin(VERTEX.y * 24.0 - u_phase * 2.3) * 0.012;
		float sway_z = cos(VERTEX.y * 19.0 - u_phase * 1.9) * 0.009;
		float v_fac = clamp(u_velocity_norm, 0.0, 1.0);
		VERTEX.x += (sway_x + flicker) * (0.35 + v_fac * 0.85);
		VERTEX.z += sway_z * (0.35 + v_fac * 0.85);
		VERTEX.xz *= 0.82 + 0.30 * v_fac;
	} else {
		VERTEX.xz *= pulse_scale;
		VERTEX.x += flicker * 0.6;
		VERTEX.y *= 0.84 + 0.22 * max(0.0, sin(u_phase));
	}
}

float fbm3(vec2 p) {
	float v = 0.0;
	float amp = 0.54;
	for (int i = 0; i < 3; i++) {
		v += amp * noise(p);
		p = p * 2.07 + vec2(17.1, 31.7);
		amp *= 0.48;
	}
	return v;
}

void fragment() {
	// Strong pulse contrast (never a flat static bulb glow)
	float wave = pow(0.5 + 0.5 * sin(u_phase), 2.1);
	float pulse = 0.14 + 1.40 * wave;
	float flow_t = u_phase * 1.85 + TIME * 0.45;

	// Warped 3-octave FBM turbulence produces organic flickering fire tongues
	vec2 warp_uv = vec2(v_uv.x * 5.5, v_uv.y * 6.5 - flow_t * 0.55);
	float w = fbm3(warp_uv);
	float tongues = fbm3(vec2(v_uv.x * 8.5 + w * 1.45, v_uv.y * 11.5 - flow_t * 1.15));
	float fine = noise(vec2(v_uv.x * 18.0 - w, v_uv.y * 22.0 - flow_t * 2.1));
	float turb = clamp(mix(tongues, fine, 0.28), 0.0, 1.0);

	// Electric sapphire-violet ethanol core -> crisp ice-blue inner -> warm amber soot tips (zero whiteout!)
	vec3 lean_col = vec3(0.14, 0.36, 0.98);
	vec3 opt_core = vec3(0.52, 0.72, 1.0);
	vec3 opt_mid = vec3(0.18, 0.32, 0.96);
	vec3 opt_outer = vec3(0.66, 0.26, 0.94);
	vec3 tip_amber = vec3(0.95, 0.50, 0.14);
	vec3 rich_col = vec3(0.92, 0.34, 0.06);

	float radial = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float h_uv = clamp(v_uv.y, 0.0, 1.0);
	vec3 base_col = mix(lean_col, opt_mid, smoothstep(0.52, 1.05, u_phi));
	base_col = mix(base_col, opt_outer, smoothstep(0.20, 0.76, turb + (1.0 - radial) * 0.38) * 0.70);
	base_col = mix(base_col, opt_core, pow(radial, 2.0) * (1.0 - h_uv * 0.45) * 0.72);
	base_col = mix(base_col, tip_amber, smoothstep(0.52, 0.95, h_uv) * smoothstep(0.45, 0.90, turb) * 0.45);
	base_col = mix(base_col, rich_col, smoothstep(1.18, 2.35, u_phi));

	float mask = 1.0;
	if (u_is_exhaust > 0.5) {
		float edge_break = smoothstep(0.14 + h_uv * 0.28, 0.86, turb + 0.16);
		float outflow_only = smoothstep(0.02, 0.30, u_velocity_norm);
		mask = (1.0 - smoothstep(0.10, 0.97, h_uv)) * pow(radial, 0.78) * edge_break * outflow_only * (0.50 + 1.05 * wave);
	} else {
		float core = pow(radial, 0.68) * smoothstep(0.16, 0.92, turb + 0.22);
		float intake_dim = mix(0.26, 1.15, smoothstep(-0.35, 0.50, u_velocity_norm));
		mask = core * pulse * intake_dim;
	}

	float soot_dim = mix(1.0, 0.54, u_soot * 0.62);
	float a = clamp(u_intensity * mask * soot_dim * (u_is_exhaust > 0.5 ? 0.92 : 0.80), 0.0, 0.82);

	ALBEDO = base_col * (0.82 + 0.42 * wave + 0.16 * turb);
	ALPHA = a;
}
