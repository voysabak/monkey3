class_name Critter
extends Monster
## Мелкий монстр: бродит у гнезда, бежит на шум, кусает и отбегает. Бьют его все.

enum State { WANDER, HUNT, WINDUP, REST, STUN, PANIC, DEAD }

const RADIUS: float = 0.3
const SPACING: float = 1.0
const HOME_RANGE: float = 6.0

var data: CritterBalance
var state: State = State.WANDER
var target: Types.Role = Types.Role.NONE
var home: Vector3
var windup_progress: float = 0.0
## Без вставной челюсти не кусает: бегает и ищет её.
var toothless: bool = false
var _agent: PathAgent
var _facing: float = 0.0
var _until: float = 0.0
var _goal: Vector3
var _seen_at: float = 0.0
var _push: Vector3 = Vector3.ZERO
var _last_track: Vector3


static func balance(kind: StringName) -> CritterBalance:
	return load("res://data/enemies/critters/%s.tres" % kind) as CritterBalance


func setup(new_session: Session, new_id: int, kind: StringName, spawn: Vector3) -> void:
	session = new_session
	id = new_id
	data = balance(kind)
	health = data.health
	unseen = data.unseen
	quiet = data.quiet
	home = spawn
	position = spawn
	_goal = spawn
	_last_track = spawn
	_facing = session.rng.randf_range(-PI, PI)
	_agent = PathAgent.new(session.level, RADIUS)
	name = "Critter%d" % id
	collision_layer = 4
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = RADIUS
	shape.shape = ball
	shape.position.y = RADIUS
	add_child(shape)


func facing() -> Vector3:
	return Vector3(-sin(_facing), 0.0, -cos(_facing))


func receive_hit(role: Types.Role, damage: int) -> void:
	if not is_alive():
		return
	health = maxi(0, health - damage)
	revealed_until = session.clock + data.reveal
	EventBus.critter_hurt.emit(id, role)
	if health == 0:
		state = State.DEAD
		velocity = Vector3.ZERO
		collision_layer = 0
		EventBus.critter_died.emit(id, data.id, global_position)
		return
	_push = (global_position - session.players[role].global_position).normalized() * 7.0
	if toothless:
		return
	_rest(0.5)
	target = role


func stun(_kind: StringName, seconds: float, push: Vector3 = Vector3.ZERO) -> bool:
	if not is_alive() or state == State.STUN:
		return false
	state = State.STUN
	windup_progress = 0.0
	_push = push
	_until = session.clock + seconds
	return true


func hear(role: Types.Role, point: Vector3) -> void:
	if state != State.WANDER:
		return
	if role != Types.Role.NONE:
		_notice(role)
		return
	_goal = session.level.nearest_walkable(point)
	_until = session.clock + 4.0


func _physics_process(delta: float) -> void:
	if not is_alive() or not session.is_running():
		return
	match state:
		State.WANDER:
			_wander(delta)
		State.HUNT:
			_hunt(delta)
		State.WINDUP:
			_windup(delta)
		State.REST:
			_back_away(delta)
		State.PANIC:
			_panic(delta)
		State.STUN:
			velocity = Vector3.ZERO
			if session.clock >= _until:
				state = State.PANIC if toothless else State.WANDER if target == Types.Role.NONE else State.HUNT
	var own: Vector3 = velocity
	velocity += _push + _separation()
	move_and_slide()
	velocity = own
	_push = _push.move_toward(Vector3.ZERO, delta * 22.0)
	global_position.y = 0.0
	rotation.y = _facing
	if global_position.distance_to(_last_track) > 2.4:
		# Длина шага говорит следам, какого они размера.
		EventBus.track_left.emit(global_position, (global_position - _last_track).normalized() * 0.7, 0.0)
		_last_track = global_position


func is_hunting(role: Types.Role) -> bool:
	return role == target and state in [State.HUNT, State.WINDUP, State.REST]


func can_be_robbed() -> bool:
	return not unseen and not toothless


func rob() -> void:
	toothless = true
	windup_progress = 0.0
	state = State.PANIC
	_until = 0.0
	EventBus.monster_robbed.emit(id, &"teeth")


## Мечется вокруг в поисках зубов.
func _panic(delta: float) -> void:
	if session.clock > _until or global_position.distance_to(_goal) < 0.6:
		_until = session.clock + 1.5
		_goal = session.level.nearest_walkable(global_position + Vector3(session.rng.randf_range(-1, 1), 0, session.rng.randf_range(-1, 1)) * 5.0)
	_move(_goal, data.speed, delta)


func _wander(delta: float) -> void:
	for role: Types.Role in session.players:
		var player: Player = session.players[role]
		if Player.is_in_cone(global_position, facing(), player.global_position, data.sight, data.sight_arc) \
				and session.sees(global_position, player):
			_notice(role)
			return
	if global_position.distance_to(_goal) > 0.8 and session.clock < _until:
		_move(_goal, data.speed * 0.35, delta)
		return
	velocity = velocity.move_toward(Vector3.ZERO, data.acceleration * delta)
	if session.clock > _until + 1.0:
		_until = session.clock + session.rng.randf_range(2.0, 5.0)
		_goal = session.level.nearest_walkable(home + Vector3(session.rng.randf_range(-1, 1), 0, session.rng.randf_range(-1, 1)) * HOME_RANGE)


func _hunt(delta: float) -> void:
	var player: Player = session.players[target]
	var clear: bool = session.sees(global_position, player)
	if clear:
		_seen_at = session.clock
	elif session.clock - _seen_at > data.forget_after:
		target = Types.Role.NONE
		state = State.WANDER
		home = global_position
		return
	if clear and global_position.distance_to(player.global_position) < data.bite_range:
		state = State.WINDUP
		_until = session.clock + data.windup
		EventBus.critter_windup.emit(id, target, data.windup)
		return
	_move(player.global_position, data.speed, delta)


func _windup(delta: float) -> void:
	var player: Player = session.players[target]
	_turn(player.global_position, delta)
	velocity = velocity.move_toward(Vector3.ZERO, data.acceleration * delta)
	windup_progress = 1.0 - maxf(0.0, _until - session.clock) / data.windup
	if session.clock < _until:
		return
	var reached: bool = global_position.distance_to(player.global_position) < data.bite_range + 0.5
	var avoided: bool = not reached or player.resolve_incoming(global_position)
	revealed_until = session.clock + data.reveal
	if not avoided:
		# Стая не загрызает за миг: после укуса короткая передышка.
		player.safe_until = session.clock + Player.SAFE_SECONDS
		session.match_state.damage_team(data.damage)
	EventBus.critter_bit.emit(id, target, avoided)
	_rest(data.pause)


func _back_away(delta: float) -> void:
	if session.clock >= _until:
		state = State.HUNT
		_seen_at = session.clock
		return
	var player: Player = session.players[target]
	var away: Vector3 = (global_position - player.global_position).normalized()
	_turn(player.global_position, delta)
	var near: bool = global_position.distance_to(player.global_position) < 4.5
	velocity = velocity.move_toward(away * data.speed * 0.6 if near else Vector3.ZERO, data.acceleration * delta)


func _rest(seconds: float) -> void:
	state = State.REST
	windup_progress = 0.0
	_until = session.clock + seconds


func _notice(role: Types.Role) -> void:
	state = State.HUNT
	target = role
	_seen_at = session.clock
	EventBus.critter_noticed.emit(id)


func _separation() -> Vector3:
	var push := Vector3.ZERO
	for other: Monster in session.others:
		var offset: Vector3 = global_position - other.global_position
		offset.y = 0.0
		if other != self and other.is_alive() and offset.length() < SPACING:
			push += (offset.normalized() if offset.length() > 0.01 else Vector3.RIGHT) * (SPACING - offset.length()) * 5.0
	return push


func _move(point: Vector3, speed: float, delta: float) -> void:
	var direction: Vector3 = _agent.direction(global_position, point, session.clock)
	velocity = velocity.move_toward(direction * speed, data.acceleration * delta)
	if direction != Vector3.ZERO:
		_turn(global_position + direction, delta)


func _turn(point: Vector3, delta: float) -> void:
	var offset: Vector3 = point - global_position
	_facing = rotate_toward(_facing, atan2(-offset.x, -offset.z), 9.0 * delta)
