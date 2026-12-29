shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, shadows_disabled;
// Разлом: рваная трещина в воздухе, внутри чернота со звёздами, по краю — кипящий свет.
uniform float open : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float jag = (noise(vec2(p.y * 7.0, TIME * 0.5)) - 0.5) * 0.3 + (noise(vec2(p.y * 23.0, TIME * 1.7)) - 0.5) * 0.09;
	float width = (1.0 - p.y * p.y) * mix(0.02, 0.62, open);
	float edge = abs(p.x + jag * (1.0 - abs(p.y))) - width;
	float inside = smoothstep(0.02, -0.02, edge);
	// Закрученная воронка: поворот тем сильнее, чем ближе к середине.
	float turn = 2.2 / (length(p) + 0.35) + TIME * 0.5;
	vec2 spun = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	float swirl = noise(spun * 4.0) * 0.65 + noise(spun * 9.0) * 0.35;
	float star = step(0.985, hash(floor((p + vec2(TIME * 0.03, 0.0)) * 60.0)));
	vec3 deep = mix(vec3(0.02, 0.0, 0.06), vec3(0.42, 0.06, 0.62), swirl * swirl * swirl) + star * vec3(1.0, 0.9, 1.0);
	float glow = exp(-abs(edge) * 16.0);
	vec3 rim = mix(vec3(0.85, 0.2, 1.0), vec3(0.3, 1.0, 0.85), noise(vec2(p.y * 5.0, TIME)));
	float fade = smoothstep(1.0, 0.8, abs(p.y)) * smoothstep(1.0, 0.8, abs(p.x));
	ALBEDO = deep * inside + rim * glow * 2.2;
	ALPHA = clamp(inside + glow, 0.0, 1.0) * fade * smoothstep(0.0, 0.05, open);
}
