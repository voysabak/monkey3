shader_type canvas_item;
// Плёнка поверх кадра: затемнение краёв, зерно и лёгкое расслоение цвета.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;

// 0…1: монстр рядом.
uniform float fear = 0.0;

void fragment() {
	vec2 away = SCREEN_UV - 0.5;
	float edge = dot(away, away);
	vec2 shift = away * edge * (0.012 + fear * 0.025);
	vec3 color = vec3(texture(screen, SCREEN_UV + shift).r, texture(screen, SCREEN_UV).g, texture(screen, SCREEN_UV - shift).b);
	float grain = fract(sin(dot(floor(FRAGCOORD.xy) + fract(TIME) * 61.0, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	color += grain * 0.028;
	color *= 1.0 - smoothstep(0.12, 0.62, edge) * (0.75 + fear * 0.25);
	float beat = pow(0.5 + 0.5 * sin(TIME * 9.0), 4.0) * fear;
	color = mix(color, color * vec3(1.15, 0.6, 0.6), clamp(edge * 1.6, 0.0, 1.0) * (fear * 0.25 + beat * 0.45));
	COLOR = vec4(color, 1.0);
}
