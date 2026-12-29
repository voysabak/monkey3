shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D normal_texture : hint_normal_roughness_texture, repeat_disable, filter_nearest;
uniform vec3 pulse_origin;
uniform float pulse_age = 100.0;
uniform float pulse_duration = 1.0;
uniform float pulse_radius = 12.0;
// Недавние звуки: место и радиус, который они освещают; отдельно — возраст в секундах.
uniform vec4 sounds[8];
uniform float sound_ages[8];
uniform vec3 pulse_color : source_color = vec3(0.45, 0.85, 1.0);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 view_position(vec2 uv, mat4 inverse_projection) {
	vec4 view = inverse_projection * vec4(uv * 2.0 - 1.0, texture(depth_texture, uv).r, 1.0);
	return view.xyz / view.w;
}

void fragment() {
	vec2 texel = 1.0 / VIEWPORT_SIZE * 1.5;
	vec3 center = view_position(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec3 normal = texture(normal_texture, SCREEN_UV).xyz * 2.0 - 1.0;
	float edge = 0.0;
	vec2 offsets[4] = {vec2(1, 0), vec2(-1, 0), vec2(0, 1), vec2(0, -1)};
	for (int i = 0; i < 4; i++) {
		vec2 uv = SCREEN_UV + offsets[i] * texel;
		edge = max(edge, smoothstep(0.15, 0.5, distance(normal, texture(normal_texture, uv).xyz * 2.0 - 1.0)));
		vec3 other = view_position(uv, INV_PROJECTION_MATRIX);
		edge = max(edge, smoothstep(0.15, 0.5, abs(dot(other - center, normalize(normal)))));
	}
	vec3 world = (INV_VIEW_MATRIX * vec4(center, 1.0)).xyz;
	float from_origin = distance(world, pulse_origin);
	float front = pulse_radius * clamp(pulse_age / (pulse_duration * 0.4), 0.0, 1.0);
	float fade = 1.0 - smoothstep(pulse_duration * 0.55, pulse_duration, pulse_age);
	float inside = (1.0 - smoothstep(front - 0.1, front, from_origin)) * (1.0 - smoothstep(pulse_radius * 0.6, pulse_radius, from_origin));
	float ring = smoothstep(front - 1.2, front, from_origin) * step(from_origin, front) * step(front, pulse_radius - 0.01);
	vec2 lines = abs(fract(world.xz) - 0.5);
	float grid = smoothstep(0.485, 0.5, max(lines.x, lines.y)) * 0.12;
	float shade = 0.025 + 0.05 * abs(normal.z);
	float light = (edge * 1.1 + grid + shade) * inside + ring * 0.35;
	float heard = 0.0;
	for (int i = 0; i < 8; i++) {
		float reach = sounds[i].w;
		if (reach <= 0.0 || sound_ages[i] > 1.2) {
			continue;
		}
		float away = distance(world, sounds[i].xyz);
		float wave = reach * clamp(sound_ages[i] / 0.3, 0.0, 1.0);
		heard = max(heard, (1.0 - smoothstep(reach * 0.35, reach, away)) * step(away, wave) * (1.0 - sound_ages[i] / 1.2));
	}
	light = light * fade + (edge * 0.9 + grid + shade) * heard;
	// Между импульсами осталось лишь ощущение стен на расстоянии вытянутой руки.
	float touch = edge * 0.16 * (1.0 - smoothstep(0.8, 2.6, length(center)));
	ALBEDO = pulse_color * (light + touch) + vec3(0.004, 0.006, 0.01);
}
