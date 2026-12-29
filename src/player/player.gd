class_name Player
extends CharacterBody3D
## Тело обезьяны. Кто им управляет — человек или бот — тело не знает.

const EYE_HEIGHT: float = 1.45
const RADIUS: float = 0.4
const SPACING: float = 1.3
const BODY_GAP: float = 1.5
const GRAVITY: float = 17.0
const STAND_UP_SECONDS: float = 0.45
const SAFE_SECONDS: float = 1.0
const STEP_LENGTH: float = 2.1

var role: Types.Role
var session: Session
var yaw: float = 0.0
var pitch: float = 0.0
## Желаемое движение: x — вправо, y — вперёд.
var wish: Vector2 = Vector2.ZERO
var gesture_until: float = -1.0
var gesture: Types.Gesture

## Слизь после чиха: ходит медленнее.
var slimed_until: float = -1.0
## Отбрасывание: летит, падает, поднимается. До safe_until второй раз не задеть.
var airborne: bool = false
var down_until: float = -1.0
var safe_until: float = -1.0
## Напарник-бот: уступает дорогу человеку, а не толкает его.
var yields: bool = false
var climber: Climber
var _stepped: float = 0.0
var _knock: Vector3 = Vector3.ZERO
var _lift: float = 0.0
var _slime_factor: float = 1.0
var _pull: Vector3 = Vector3.ZERO
var _pull_until: float = -1.0
var _attack_ready_at: float = 0.0
var _dodge_ready_at: float = 0.0
var _dodge_started: float = -100.0
var _dodge_direction: Vector3 = Vector3.ZERO


func setup(new_session: Session, new_role: Types.Role) -> void:
	session = new_session
	role = new_role
	name = "Player%d" % role
	climber = Climber.new(self)
	collision_layer = 2
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = 1.6
	shape.shape = capsule
	shape.position.y = 0.8
	add_child(shape)


func forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func right() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))


func look_toward(point: Vector3, weight: float = 1.0) -> void:
	var offset: Vector3 = point - global_position
	yaw = lerp_angle(yaw, atan2(-offset.x, -offset.z), weight)


func attack_cooldown_left() -> float:
	return maxf(0.0, _attack_ready_at - session.clock)


func dodge_cooldown_left() -> float:
	return maxf(0.0, _dodge_ready_at - session.clock)


func can_see(point: Vector3, distance: float, arc: float) -> bool:
	return is_in_cone(global_position, forward(), point, distance, arc) \
			and session.level.has_line(global_position, point)


func seconds_since_dodge() -> float:
	return session.clock - _dodge_started


func slime(seconds: float, factor: float) -> void:
	slimed_until = session.clock + seconds
	_slime_factor = factor
	EventBus.player_slimed.emit(role, seconds)


## Язык монстра тащит обезьяну к себе.
func pull(point: Vector3, speed: float, stop_at: float) -> void:
	var offset: Vector3 = point - global_position
	offset.y = 0.0
	_pull = offset.normalized() * speed
	_pull_until = session.clock + maxf(0.0, offset.length() - stop_at) / speed


## Удар монстра подбрасывает обезьяну. Управление возвращается, когда она встанет.
func knock(push: Vector3, lift: float) -> void:
	_knock = push
	_lift = lift
	airborne = true
	_pull_until = -1.0
	EventBus.player_knocked.emit(role, push)


func is_down() -> bool:
	return airborne or session.clock < down_until


func attack() -> bool:
	if climber.is_up() or is_down() or attack_cooldown_left() > 0.0:
		return false
	_attack_ready_at = session.clock + session.stats.get_value(role, &"attack_cooldown")
	if session.armory.spray(role):
		EventBus.player_attacked.emit(role, false)
		return true
	var struck: Array[Monster] = []
	for monster: Monster in session.monsters():
		if can_see(monster.global_position, session.stats.get_value(role, &"attack_range"), session.stats.get_value(role, &"attack_arc")):
			struck.append(monster)
	struck.sort_custom(func(a: Monster, b: Monster) -> bool:
		return global_position.distance_to(a.global_position) < global_position.distance_to(b.global_position))
	# Бита слепой сметает всех перед ней, остальные бьют одного.
	if role != Types.Role.BLIND and not session.armory.sweeps(role):
		struck = struck.slice(0, 1)
	for monster: Monster in struck:
		monster.take_attack(role, int(session.stats.get_value(role, &"attack_damage")) + session.armory.bonus(role), global_position)
	if not struck.is_empty():
		session.armory.wear(role, struck[0].global_position)
	EventBus.player_attacked.emit(role, not struck.is_empty())
	return true


func dodge(direction: Vector3) -> bool:
	if climber.is_up():
		return climber.climb_down()
	if is_down() or dodge_cooldown_left() > 0.0:
		return false
	direction.y = 0.0
	_dodge_direction = direction.normalized() if direction.length() > 0.1 else -forward()
	_dodge_started = session.clock
	_dodge_ready_at = session.clock + session.stats.get_value(role, &"dodge_cooldown")
	EventBus.player_dodged.emit(role)
	return true


## Вызывается в момент удара монстра. true — урона нет.
func resolve_incoming(attacker: Vector3, grace: float = 0.0) -> bool:
	if climber.is_boxed() and climber.exposed:
		climber.eject()
		return false
	if airborne or climber.is_safe() or session.clock < safe_until:
		return true
	return is_dodge_valid(session.clock - _dodge_started, session.stats.get_value(role, &"dodge_window") + grace,
			_dodge_direction, attacker - global_position)


## Додж спасает внутри окна, если рывок был не в сторону монстра (Q-02).
static func is_dodge_valid(elapsed: float, window: float, direction: Vector3, to_attacker: Vector3) -> bool:
	to_attacker.y = 0.0
	return elapsed >= 0.0 and elapsed <= window + 0.0001 \
			and direction.dot(to_attacker.normalized()) < cos(deg_to_rad(45.0))


static func is_in_cone(from: Vector3, facing: Vector3, point: Vector3, distance: float, arc: float) -> bool:
	var offset: Vector3 = point - from
	offset.y = 0.0
	if offset.length() > distance:
		return false
	return offset.length() < 0.3 or facing.dot(offset.normalized()) >= cos(deg_to_rad(arc))


## Обезьяны мягко расталкивают друг друга, чтобы никто не стоял внутри соседа.
func _separation() -> Vector3:
	var push := Vector3.ZERO
	for other: Player in session.players.values():
		var offset: Vector3 = global_position - other.global_position
		offset.y = 0.0
		if other == self or other.yields and not yields:
			continue
		if offset.length() < SPACING:
			var away: Vector3 = offset.normalized() if offset.length() > 0.01 else right() * (role - 2.1)
			push += away * (SPACING - offset.length()) * (9.0 if yields and not other.yields else 5.0)
	var brute: Brute = session.brute()
	if brute != null:
		var apart: Vector3 = global_position - brute.global_position
		apart.y = 0.0
		if apart.length() < Brute.BODY_GAP:
			push += (apart.normalized() if apart.length() > 0.01 else right()) * (Brute.BODY_GAP - apart.length()) * 10.0
	# Туша монстра твёрдая: сквозь неё не пройти.
	if session.hunter != null and session.hunter.is_alive():
		var gap: Vector3 = global_position - session.hunter.global_position
		gap.y = 0.0
		if gap.length() < BODY_GAP:
			push += (gap.normalized() if gap.length() > 0.01 else right()) * (BODY_GAP - gap.length()) * 10.0
	return push


## Полёт, отскок от стен и один прыжок по полу.
func _fly(delta: float) -> void:
	velocity = _knock
	var height: float = global_position.y + _lift * delta
	_lift -= GRAVITY * delta
	move_and_slide()
	for index: int in get_slide_collision_count():
		var normal: Vector3 = get_slide_collision(index).get_normal()
		if absf(normal.y) < 0.5 and _knock.dot(normal) < 0.0:
			_knock = _knock.bounce(normal) * 0.45
	if height <= 0.0 and _lift < 0.0:
		height = 0.0
		if _lift < -3.0:
			_lift *= -0.35
			_knock *= 0.55
		else:
			airborne = false
			velocity = Vector3.ZERO
			down_until = session.clock + STAND_UP_SECONDS
			safe_until = down_until + SAFE_SECONDS
	global_position.y = maxf(0.0, height)
	rotation.y = yaw


func _physics_process(delta: float) -> void:
	if not session.is_running():
		velocity = Vector3.ZERO
		return
	if airborne:
		_fly(delta)
		return
	if climber.is_up():
		climber.update(delta)
		return
	if session.clock < down_until:
		velocity = Vector3.ZERO
	elif session.clock < _pull_until:
		velocity = _pull
	elif session.clock - _dodge_started < session.stats.get_value(role, &"dodge_duration"):
		velocity = _dodge_direction * session.stats.get_value(role, &"dodge_speed")
	else:
		var input: Vector2 = wish.limit_length(1.0)
		var speed: float = session.stats.get_value(role, &"move_speed")
		if session.clock < slimed_until:
			speed *= _slime_factor
		if input.y < -0.1:
			speed *= session.stats.get_value(role, &"back_speed_factor")
		velocity = (right() * input.x + forward() * input.y) * speed
	_stepped += velocity.length() * delta
	if _stepped >= STEP_LENGTH:
		_stepped = 0.0
		session.make_noise(role, Session.STEP_NOISE)
	velocity += _separation()
	move_and_slide()
	global_position.y = 0.0
	rotation.y = yaw
