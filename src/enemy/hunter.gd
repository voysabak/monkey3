class_name Hunter
extends CharacterBody3D
## Охотник: ждёт, замечает, преследует отставшего, замахивается и бьёт.

enum State { PATROL, CHASE, WINDUP, STAGGER, DEAD }

const RADIUS: float = 0.7
## Ближе монстр не подходит, чтобы не залезать игроку в камеру.
const PERSONAL_SPACE: float = 1.9
const ISOLATION_DISTANCE: float = 7.0
const ISOLATION_BONUS: float = 5.0

var id: int
var state: State = State.PATROL
var health: int
var target: Types.Role = Types.Role.NONE
var data: EnemyBalance
## Доля пройденного замаха, для анимации.
var windup_progress: float = 0.0
var weak_side: Types.Side = Types.Side.LEFT
var enraged: bool = false

var _session: Session
var _agent: PathAgent
var _facing: float = 0.0
var _state_until: float = 0.0
var _attack_ready_at: float = 0.0
var _last_seen_at: float = 0.0
var _last_seen_point: Vector3
var _retarget_at: float = 0.0
var _patrol_point: Vector3
var _weak_until: float = 0.0
var _last_track: Vector3


func setup(session: Session, new_id: int, spawn: Vector3) -> void:
	_session = session
	id = new_id
	data = load("res://data/enemies/hunter.tres") as EnemyBalance
	health = data.max_health
	_agent = PathAgent.new(session.level, RADIUS)
	_patrol_point = spawn
	_last_track = spawn
	_change_weak_side()
	position = spawn
	collision_layer = 4
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = 2.4
	shape.shape = capsule
	shape.position.y = 1.2
	add_child(shape)


func is_alive() -> bool:
	return state != State.DEAD


func is_fighting() -> bool:
	return state in [State.CHASE, State.WINDUP, State.STAGGER]


func facing() -> Vector3:
	return Vector3(-sin(_facing), 0.0, -cos(_facing))


func windup_left() -> float:
	return maxf(0.0, _state_until - _session.clock) if state == State.WINDUP else 0.0


func is_seen_by(role: Types.Role) -> bool:
	return _session.level.has_line(_session.players[role].global_position, global_position)


## Идёт ли монстр на приманку: в этот момент он не смотрит на игроков.
func is_distracted() -> bool:
	return state in [State.PATROL, State.CHASE] and _session.lure.attracts(global_position)


## Направление от монстра к открытому боку.
func weak_direction() -> Vector3:
	match weak_side:
		Types.Side.LEFT:
			return facing().rotated(Vector3.UP, PI * 0.5)
		Types.Side.RIGHT:
			return facing().rotated(Vector3.UP, -PI * 0.5)
	return -facing()


func is_weak_from(point: Vector3) -> bool:
	return Player.is_in_cone(global_position, weak_direction(), point, INF, 50.0)


func _change_weak_side() -> void:
	weak_side = ((weak_side + _session.rng.randi_range(1, 2)) % 3) as Types.Side
	_weak_until = _session.clock + data.weak_spot_seconds


## Удар игрока с его места: в слабое место — вдвое больнее.
func take_attack(role: Types.Role, damage: int, from: Vector3) -> void:
	if not is_alive():
		return
	if is_weak_from(from):
		damage = int(damage * data.critical_multiplier)
		EventBus.enemy_critical.emit(id, role)
		_change_weak_side()
	_session.lure.disturb()
	receive_hit(role, damage)


func receive_hit(role: Types.Role, damage: int) -> void:
	if not is_alive():
		return
	health = maxi(0, health - damage)
	EventBus.enemy_damaged.emit(id, role, damage)
	if health == 0:
		state = State.DEAD
		velocity = Vector3.ZERO
		EventBus.enemy_died.emit(id, global_position)
	else:
		if not enraged and health <= data.max_health * data.rage_health:
			enraged = true
			EventBus.enemy_enraged.emit(id)
		if state == State.PATROL:
			_notice(role)


func _physics_process(delta: float) -> void:
	if not is_alive() or not _session.is_running():
		return
	if _session.clock >= _weak_until:
		_change_weak_side()
	if is_distracted():
		_investigate(delta)
		_finish_step()
		return
	match state:
		State.PATROL:
			_patrol(delta)
		State.CHASE:
			_chase(delta)
		State.WINDUP:
			_windup(delta)
		State.STAGGER:
			velocity = Vector3.ZERO
			if _session.clock >= _state_until:
				state = State.CHASE
	_finish_step()


func _finish_step() -> void:
	move_and_slide()
	global_position.y = 0.0
	rotation.y = _facing
	if global_position.distance_to(_last_track) > 1.7:
		EventBus.track_left.emit(global_position, global_position - _last_track, 0.0)
		_last_track = global_position


func _investigate(delta: float) -> void:
	var point: Vector3 = _session.lure.position
	if global_position.distance_to(point) > 1.2:
		_move(point, data.chase_speed, delta)
	else:
		velocity = Vector3.ZERO
	if state == State.CHASE:
		_last_seen_at = _session.clock


func _patrol(delta: float) -> void:
	var seen: Types.Role = _pick_target()
	if seen != Types.Role.NONE:
		_notice(seen)
		return
	if global_position.distance_to(_patrol_point) < 0.8:
		if _state_until < _session.clock - 3.0:
			_state_until = _session.clock + _session.rng.randf_range(0.5, 2.0)
		elif _session.clock >= _state_until:
			# Обходит всю лабораторию, поэтому искать его надо по следам.
			var rooms: Array[StringName] = LevelInfo.ROOMS.keys()
			rooms.erase(LevelInfo.AIRLOCK)
			_patrol_point = _session.level.room_center(rooms[_session.rng.randi_range(0, rooms.size() - 1)])
			_state_until = -100.0
		velocity = Vector3.ZERO
		return
	_move(_patrol_point, data.patrol_speed, delta)


func _chase(delta: float) -> void:
	if _session.clock >= _retarget_at:
		_retarget_at = _session.clock + 1.0
		var best: Types.Role = _pick_target()
		if best != Types.Role.NONE:
			target = best
	var player: Player = _session.players[target]
	if _session.level.has_line(global_position, player.global_position):
		_last_seen_at = _session.clock
		_last_seen_point = player.global_position
	elif _session.clock - _last_seen_at < 1.5:
		# Короткое время помнит, куда свернула цель.
		_last_seen_point = player.global_position
	elif _session.clock - _last_seen_at > data.forget_after:
		state = State.PATROL
		_patrol_point = global_position
		target = Types.Role.NONE
		return
	var distance: float = global_position.distance_to(player.global_position)
	var visible: bool = _last_seen_at == _session.clock
	if visible and distance <= data.windup_range:
		if _session.clock >= _attack_ready_at:
			state = State.WINDUP
			_state_until = _session.clock + data.windup_duration
			windup_progress = 0.0
			EventBus.enemy_windup_started.emit(id, target, data.windup_duration)
		_turn(player.global_position, delta)
		velocity = Vector3.ZERO
		return
	_move(_last_seen_point, data.rage_speed if enraged else data.chase_speed, delta)


func _windup(delta: float) -> void:
	var player: Player = _session.players[target]
	windup_progress = 1.0 - windup_left() / data.windup_duration
	if global_position.distance_to(player.global_position) > PERSONAL_SPACE:
		_move(player.global_position, data.windup_speed, delta)
	else:
		_turn(player.global_position, delta)
		velocity = Vector3.ZERO
	if _session.clock < _state_until:
		return
	windup_progress = 0.0
	state = State.STAGGER
	velocity = Vector3.ZERO
	var in_zone: bool = Player.is_in_cone(global_position, facing(), player.global_position,
			data.strike_range, data.strike_arc) \
			and _session.level.has_line(global_position, player.global_position)
	var avoided: bool = not in_zone or player.resolve_incoming(global_position)
	var pause: float = data.rage_attack_pause if enraged else data.attack_pause
	_state_until = _session.clock + (data.miss_stagger if avoided else data.stagger_duration)
	_attack_ready_at = _session.clock + pause
	EventBus.enemy_attack_resolved.emit(id, target, avoided)
	if not avoided:
		_session.match_state.damage_team(data.attack_damage)


func _notice(role: Types.Role) -> void:
	state = State.CHASE
	target = role
	_last_seen_at = _session.clock
	_last_seen_point = _session.players[role].global_position
	_retarget_at = _session.clock + 1.0


## Ближайший видимый игрок; отставший от своих привлекает сильнее.
func _pick_target() -> Types.Role:
	var best := Types.Role.NONE
	var best_score: float = INF
	for role: Types.Role in _session.players:
		var player: Player = _session.players[role]
		var distance: float = global_position.distance_to(player.global_position)
		if distance > data.detect_range \
				or not _session.level.has_line(global_position, player.global_position):
			continue
		var score: float = distance
		if _session.nearest_teammate_distance(role) > ISOLATION_DISTANCE:
			score -= ISOLATION_BONUS
		if score < best_score:
			best_score = score
			best = role
	return best


func _move(point: Vector3, speed: float, delta: float) -> void:
	var direction: Vector3 = _agent.direction(global_position, point, _session.clock)
	velocity = direction * speed
	if direction != Vector3.ZERO:
		_turn(global_position + direction, delta)


func _turn(point: Vector3, delta: float) -> void:
	var offset: Vector3 = point - global_position
	_facing = rotate_toward(_facing, atan2(-offset.x, -offset.z), data.turn_speed * delta)
