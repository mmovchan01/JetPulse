shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Delicate glowing gas micro-tracer shader (Single-draw-call MultiMesh).
// Uses ThermoOptics.blackbody_rgb + thermal_opacity as single source of truth;
// crisp Gaussian radial/axial taper eliminates boxy confetti look.

varying vec4 v_col;
varying float v_hdr;
varying vec2 v_uv;

void vertex() {
	v_uv = UV;
	v_col = COLOR;
	v_hdr = 1.0 + clamp(INSTANCE_CUSTOM.r, 0.0, 1.4);
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 vel_dir = MODEL_MATRIX[1].xyz;
	float speed_len = max(length(vel_dir), 0.002);
	vec3 side_basis = MODEL_MATRIX[0].xyz;
	float width = max(length(side_basis), 0.0014);
	vec3 axis_u = vel_dir / speed_len;
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - center);
	vec3 axis_r = cross(view_dir, axis_u);
	if (length(axis_r) < 0.001) {
		axis_r = normalize(vec3(INV_VIEW_MATRIX[0].x, INV_VIEW_MATRIX[0].y, INV_VIEW_MATRIX[0].z));
		axis_u = normalize(vec3(INV_VIEW_MATRIX[1].x, INV_VIEW_MATRIX[1].y, INV_VIEW_MATRIX[1].z));
	} else {
		axis_r = normalize(axis_r);
	}
	vec3 world_pos = center + axis_r * (VERTEX.x * width) + axis_u * (VERTEX.y * speed_len);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	vec2 p = v_uv * 2.0 - 1.0;
	float d = dot(p * vec2(1.25, 1.0), p * vec2(1.25, 1.0));
	float mask = exp(-d * 3.4) * smoothstep(1.0, 0.25, d);
	float core = exp(-d * 9.0);
	ALBEDO = v_col.rgb * mix(v_hdr * 0.78, v_hdr * 1.25, core);
	ALPHA = clamp(mask * v_col.a * 0.85, 0.0, 0.82);
}
