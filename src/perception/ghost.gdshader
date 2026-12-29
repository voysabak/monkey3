shader_type spatial;
render_mode blend_add, unshaded, cull_back, shadows_disabled;
// Невидимка глазами глухой: дрожащий контур, как воздух над батареей.
uniform vec3 tint : source_color = vec3(0.35, 0.95, 1.0);

void vertex() {
	VERTEX += NORMAL * 0.012 * sin(TIME * 9.0 + VERTEX.y * 24.0);
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.6);
	float bands = 0.75 + 0.25 * sin(FRAGCOORD.y * 0.35 + TIME * 14.0);
	ALBEDO = tint * (rim + 0.12) * bands;
	ALPHA = 0.85;
}
