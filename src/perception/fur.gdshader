shader_type spatial;
// Каждый экземпляр — слой меха чуть дальше от кожи. Длина записана в прозрачности вершин.
uniform float shells = 16.0;
uniform float fur_length = 0.035;
uniform float density = 210.0;
varying vec3 rest;
varying float shell;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void vertex() {
	shell = float(INSTANCE_ID + 1) / shells;
	rest = VERTEX;
	float reach = COLOR.a * fur_length;
	VERTEX += NORMAL * reach * shell + vec3(0.0, -0.75, 0.25) * reach * shell * shell;
}

void fragment() {
	vec3 spot = rest * density;
	float strand = hash(floor(spot));
	float height = 0.3 + 0.7 * strand;
	// Сглаживание краёв выводит цвет за границы: отрицательный дал бы белые вспышки.
	float width = 0.85 * (1.0 - shell / height) + 0.08;
	if (COLOR.a < 0.3 || shell > height || length(fract(spot) - 0.5) > width) {
		discard;
	}
	float patches = 0.85 + 0.3 * hash(floor(rest * 26.0));
	ALBEDO = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) * mix(0.4, 1.7, shell) * (0.75 + 0.5 * strand) * patches;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	RIM = 0.4;
	RIM_TINT = 0.7;
}
