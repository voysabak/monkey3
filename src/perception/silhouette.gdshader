shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_back, fog_disabled, shadows_disabled;
// Светится край формы, середина почти прозрачна.
uniform vec3 tint : source_color = vec3(1.0, 0.3, 0.2);
uniform float level = 0.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	ALBEDO = tint * (rim * 0.9 + 0.05);
	ALPHA = level;
}
