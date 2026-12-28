class_name HearingView
extends Control
## Слух слепой на экране. Дуга показывает, откуда донёсся звук, но не расстояние и не самого монстра.
## Кольцо замаха видят слепая (слышит вдох) и глухая (видит движение).

const RADIUS: float = 190.0
const ATTACK_NAMES: Dictionary[StringName, String] = {
	&"sneeze": "СЕЙЧАС ЧИХНЁТ", &"leap": "ПРЫГАЕТ", &"tongue": "ЯЗЫК",
	&"slam": "БЬЁТ ЛАПАМИ", &"swipe": "СЕРИЯ УДАРОВ", &"stomp": "ТОПОТ", &"charge": "ТАРАН — ВБОК!",
	&"throw": "КИДАЕТ БОЧКУ", &"roar": "РЁВ",
}
const NOISE_SECONDS: float = 0.7
const HEARING: Dictionary[StringName, float] = {&"hunter": 24.0, &"lure": 24.0}


class HeardSound:
	extends RefCounted
	var point: Vector3
	var born: float
	var strength: float


var session: Session
var player: Player
var _noises: Dictionary[StringName, HeardSound] = {}
var _pointed: Vector3
var _pointed_until: float = -1.0


func setup(new_session: Session, new_player: Player) -> void:
	session = new_session
	player = new_player
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	if player.role == Types.Role.BLIND:
		EventBus.noise_made.connect(_on_noise)
		EventBus.bot_pointed.connect(func(point: Vector3) -> void:
			_pointed = point
			_pointed_until = session.clock + 2.2)
		EventBus.enemy_windup_started.connect(func(_id: int, _target: Types.Role, _time: float) -> void: _pointed_until = -1.0)
		EventBus.phase_changed.connect(func(_from: Types.Phase, _to: Types.Phase) -> void: _pointed_until = -1.0)


func _on_noise(source: StringName, point: Vector3, loudness: float) -> void:
	if source == StringName(str(player.role)):
		return
	var strength: float = loudness * (1.0 - player.global_position.distance_to(point) / HEARING.get(source, 14.0))
	if strength <= 0.0:
		return
	var noise := HeardSound.new()
	noise.point = point
	noise.born = session.clock
	noise.strength = clampf(strength + 0.25, 0.0, 1.0)
	_noises[source] = noise


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if session == null or not session.is_running():
		return
	if player.role == Types.Role.BLIND:
		_draw_noises()
		_draw_pointer()
	_draw_windup()


## Угол на экране: вверх — вперёд, вправо — справа, вниз — сзади.
func screen_angle(point: Vector3) -> float:
	var offset: Vector3 = point - player.global_position
	return atan2(offset.dot(player.right()), offset.dot(player.forward())) - PI * 0.5


func _draw_noises() -> void:
	for source: StringName in _noises:
		var noise: HeardSound = _noises[source]
		var fade: float = 1.0 - (session.clock - noise.born) / NOISE_SECONDS
		if fade <= 0.0:
			continue
		var color: Color = UiKit.COMBAT
		if source == &"lure":
			color = Color(1.0, 0.85, 0.3)
		elif source != &"hunter":
			color = Types.ROLE_COLORS[int(String(source)) as Types.Role]
		var angle: float = screen_angle(noise.point)
		var monster: bool = source == &"hunter"
		var half: float = (0.5 if monster else 0.16) * (0.6 + noise.strength * 0.4)
		var width: float = (10.0 + 22.0 * noise.strength) if monster else 7.0
		draw_arc(size * 0.5, RADIUS + (1.0 - fade) * 26.0, angle - half, angle + half, 24,
				Color(color, fade * (0.35 + 0.6 * noise.strength)), width, true)


func _draw_pointer() -> void:
	if session.clock >= _pointed_until or player.global_position.distance_to(_pointed) < 0.8:
		return
	var direction: Vector2 = Vector2.from_angle(screen_angle(_pointed))
	var side: Vector2 = direction.orthogonal()
	var tip: Vector2 = size * 0.5 + direction * (RADIUS - 24.0 + sin(session.clock * 9.0) * 6.0)
	draw_colored_polygon(PackedVector2Array([tip, tip - direction * 52 + side * 32, tip - direction * 36, tip - direction * 52 - side * 32]),
			Types.ROLE_COLORS[Types.Role.DEAF])


func _draw_windup() -> void:
	var hunter: Hunter = session.hunter
	if hunter == null or hunter.state != Hunter.State.WINDUP or not hunter.threatens(Types.Role.BLIND) \
			or player.role == Types.Role.MUTE:
		return
	var center: Vector2 = size * 0.5
	if player.role == Types.Role.DEAF and not player.can_see(hunter.global_position, 25.0, 60.0):
		return
	var left: float = hunter.windup_left()
	var window: float = session.stats.get_value(Types.Role.BLIND, &"dodge_window")
	var open: bool = left <= window
	var color: Color = UiKit.ROUTE if open else UiKit.COMBAT
	var inner: float = 62.0
	draw_arc(center, inner, 0, TAU, 48, Color(1, 1, 1, 0.35), 3.0, true)
	draw_arc(center, inner + maxf(0.0, left - window) * 130.0, 0, TAU, 64, color, 14.0 if open else 7.0, true)
	var text: String = "ЖДИ"
	if open:
		text = "ПРОБЕЛ!" if player.role == Types.Role.BLIND else "ЖМИ 2"
	var title: String = ATTACK_NAMES.get(hunter.attack_id, "")
	var font: Font = ThemeDB.fallback_font
	if title != "":
		var title_width: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		draw_string_outline(font, center + Vector2(-title_width * 0.5, -150), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, Color(0, 0, 0, 0.8))
		draw_string(font, center + Vector2(-title_width * 0.5, -150), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UiKit.COMBAT)
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string_outline(font, center + Vector2(-width * 0.5, 34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, Color(0, 0, 0, 0.8))
	draw_string(font, center + Vector2(-width * 0.5, 34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, color)
