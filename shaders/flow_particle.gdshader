shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Single-draw-call MultiMesh tracer particle shader for Stage 3.5 X-ray cutaway.
// Vertex color (from ThermoOptics.blackbody_rgb + thermal_opacity) is the single source of truth;
// INSTANCE_CUSTOM.r carries HDR radiance boost [0..3.0] driven by temperature so hot tracers
// glow visibly in lights-off mode while cold ambient air stays subtle and translucent.

varying vec4 v_col;
varying float v_hdr;
varying vec2 v_uv;

void vertex() {
	v_uv = UV;
	v_col = COLOR;
	v_hdr = 1.0 + clamp(INSTANCE_CUSTOM.r, 0.0, 3.2);
	// Billboard quad facing camera while keeping local Z elongation from transform basis
	vec3 cam_right = normalize(vec3(INV_VIEW_MATRIX[0].x, INV_VIEW_MATRIX[0].y, INV_VIEW_MATRIX[0].z));
	vec3 cam_up = normalize(vec3(INV_VIEW_MATRIX[1].x, INV_VIEW_MATRIX[1].y, INV_VIEW_MATRIX[1].z));
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 vel_dir = MODEL_MATRIX[1].xyz;
	float speed_len = max(length(vel_dir), 0.004);
	vec3 side_basis = MODEL_MATRIX[0].xyz;
	float width = max(length(side_basis), 0.003);
	vec3 axis_u = vel_dir / speed_len;
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - center);
	vec3 axis_r = normalize(cross(view_dir, axis_u));
	if (length(axis_r) < 0.001) {
		axis_r = cam_right;
		axis_u = cam_up;
	}
	vec3 world_pos = center + axis_r * (VERTEX.x * width) + axis_u * (VERTEX.y * speed_len);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	vec2 p = v_uv * 2.0 - 1.0;
	// Soft tapered aerodynamic streak ellipse
	float d = dot(p * vec2(1.05, 1.0), p * vec2(1.05, 1.0));
	float mask = smoothstep(1.0, 0.08, d);
	float core = smoothstep(0.45, 0.0, d);
	ALBEDO = v_col.rgb * mix(v_hdr * 0.85, v_hdr * 1.45, core);
	ALPHA = clamp(mask * v_col.a, 0.0, 0.96);
}
