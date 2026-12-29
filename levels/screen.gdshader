shader_type spatial;
render_mode unshaded;
// Экран пульта: бегущий график, строки данных, помехи.
uniform vec3 tint : source_color = vec3(0.4, 1.0, 0.6);
uniform float variant = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float light = 0.05;
	float wave = 0.3 + 0.12 * sin(uv.x * 14.0 + TIME * 2.0 + variant) * sin(uv.x * 5.0 - TIME + variant);
	light += smoothstep(0.018, 0.0, abs(uv.y - wave)) * 1.3 * step(uv.x, 0.62) * step(0.04, uv.x);
	vec2 cell = floor(vec2(uv.x * 34.0, uv.y * 13.0));
	float text = step(0.45, hash(cell + floor(TIME * 0.6 + cell.y * 0.37) + variant)) * step(0.25, fract(uv.y * 13.0));
	light += text * 0.55 * step(0.67, uv.x) * step(uv.x, 0.96) * step(0.08, uv.y) * step(uv.y, 0.92);
	light += step(0.6, uv.y) * step(uv.y, 0.92) * step(uv.x, 0.62) * step(0.04, uv.x) * step(uv.y, 0.93)
		* step(1.0 - uv.y, 0.1 + 0.28 * hash(vec2(floor(uv.x * 22.0), variant + floor(TIME * 2.0)))) * 0.6;
	light *= 0.82 + 0.18 * sin(uv.y * 260.0);
	light *= 0.92 + 0.08 * hash(vec2(floor(TIME * 24.0), variant));
	ALBEDO = tint * light * 1.7;
}
