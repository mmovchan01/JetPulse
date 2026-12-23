shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Subtle refractive convective shimmer proportional to local exit temperature gradient.
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float u_strength : hint_range(0.0, 1.0) = 0.0;
uniform float u_time : hint_range(0.0, 10000.0) = 0.0;

varying vec2 v_uv;

void vertex() {
	v_uv = UV;
}

void fragment() {
	float x_fade = 1.0 - abs(v_uv.x * 2.0 - 1.0);
	float y_fade = sin(clamp(v_uv.y, 0.0, 1.0) * 3.14159);
	float mask = pow(max(0.0, x_fade), 1.6) * y_fade;
	vec2 disp = vec2(
		sin(v_uv.y * 28.0 - u_time * 16.0) * cos(v_uv.x * 16.0 + u_time * 8.0),
		cos(v_uv.y * 22.0 - u_time * 12.0)
	) * (0.0085 * u_strength * mask);
	vec2 suv = clamp(SCREEN_UV + disp, vec2(0.001), vec2(0.999));
	vec3 refr = texture(SCREEN_TEXTURE, suv).rgb;
	ALBEDO = refr;
	ALPHA = clamp(mask * u_strength * 0.52, 0.0, 0.55);
}
