shader_type canvas_item;
// Плёнка поверх кадра: затемнение краёв, зерно и лёгкое расслоение цвета.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;

void fragment() {
	vec2 away = SCREEN_UV - 0.5;
	float edge = dot(away, away);
	vec2 shift = away * edge * 0.012;
	vec3 color = vec3(texture(screen, SCREEN_UV + shift).r, texture(screen, SCREEN_UV).g, texture(screen, SCREEN_UV - shift).b);
	float grain = fract(sin(dot(floor(FRAGCOORD.xy) + fract(TIME) * 61.0, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	color += grain * 0.028;
	color *= 1.0 - smoothstep(0.12, 0.62, edge) * 0.75;
	COLOR = vec4(color, 1.0);
}
