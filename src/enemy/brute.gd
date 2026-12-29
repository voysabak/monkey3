class_name Brute
extends Monster
## Завхоз: обычные удары ему почти не вредят. От него прячутся, его отвлекают и заводят в ловушку.

enum State { PATROL, CHASE, SEARCH, WINDUP, REST, STUN, FETCH, DEAD }

const RADIUS: float = 0.7
const BODY_GAP: float = 1.4

var data: BruteBalance = load("res://data/enemies/caretaker.tres") as BruteBalance
var state: State = State.PATROL
var target: Types.Role = Types.Role.NONE
var windup_progress: float = 0.0
var stun_kind: StringName = &""
## Немая сорвала бейдж. Без него Завхоз сам не свой.
var badge_lost: bool = false
var _agent: PathAgent
var _facing: float = 0.0
var _until: float = 0.0
var _goal: Vector3
var _seen_at: float = -100.0
var _stun_ready_at: float = 0.0
var _last_track: Vector3


func setup(new_session: Session, new_id: int, spawn: Vector3) -> void:
	session = new_session
	id = new_id
	health = data.health
	position = spawn
	_goal = spawn
	_last_track = spawn
	_agent = PathAgent.new(session.level, RADIUS)
	name = "Brute%d" % id
	collision_layer = 4
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = 2.4
	shape.shape = capsule
	shape.position.y = 1.2
	add_child(shape)


func facing() -> Vector3:
	return Vector3(-sin(_facing), 0.0, -cos(_facing))


func is_hunting(role: Types.Role) -> bool:
	return role == target and state in [State.CHASE, State.WINDUP, State.REST]


func is_frozen() -> bool:
	return state == State.STUN and stun_kind == &"frost"


func watches(player: Player, arc: float) -> bool:
	return state not in [State.STUN, State.FETCH] and super.watches(player, arc)


func can_be_robbed() -> bool:
	return not badge_lost


func rob() -> void:
	badge_lost = true
	session.armory.give(Types.Role.MUTE, &"badge")
	EventBus.monster_robbed.emit(id, &"badge")


func receive_hit(role: Types.Role, damage: int) -> void:
	if not is_alive():
		return
	if is_frozen():
		_lose(role, int(damage * data.frozen_factor))
	else:
		EventBus.brute_shrugged.emit(id)
		_lose(role, maxi(1, int(damage * data.hide_factor)))
	if is_alive() and state in [State.PATROL, State.SEARCH]:
		_notice(role)


func trapped(kind: StringName, damage: int, seconds: float, by: Types.Role) -> void:
	_lose(by, damage)
	if not is_alive():
		return
	state = State.STUN
	stun_kind = kind
	windup_progress = 0.0
	_until = session.clock + seconds
	_stun_ready_at = _until + data.stun_immunity


func stun(kind: StringName, seconds: float, _push: Vector3 = Vector3.ZERO) -> bool:
	if not is_alive() or state == State.STUN or session.clock < _stun_ready_at:
		return false
	state = State.STUN
	stun_kind = kind
	windup_progress = 0.0
	_until = session.clock + seconds
	_stun_ready_at = _until + data.stun_immunity
	return true


func hear(_role: Types.Role, point: Vector3) -> void:
	if state in [State.PATROL, State.SEARCH]:
		state = State.PATROL
		_goal = session.level.nearest_walkable(point)
		_until = 0.0


func _lose(role: Types.Role, damage: int) -> void:
	health = maxi(0, health - damage)
	EventBus.critter_hurt.emit(id, role)
	if health == 0:
		state = State.DEAD
		velocity = Vector3.ZERO
		collision_layer = 0
		EventBus.critter_died.emit(id, &"caretaker", global_position)


func _physics_process(delta: float) -> void:
	if not is_alive() or not session.is_running():
		return
	_look_for_badge()
	if session.lure.attracts(global_position) and state in [State.PATROL, State.CHASE, State.SEARCH]:
		_go(session.lure.position, data.chase_speed, 0.8, delta)
	else:
		_think(delta)
	move_and_slide()
	global_position.y = 0.0
	rotation.y = _facing
	if global_position.distance_to(_last_track) > 1.9:
		EventBus.track_left.emit(global_position, global_position - _last_track, 0.0)
		_last_track = global_position


func _think(delta: float) -> void:
	match state:
		State.PATROL:
			if _look_around():
				return
			if _go(_goal, data.chase_speed if _badge_waits() else data.patrol_speed, 0.9, delta):
				if _until == 0.0:
					_until = session.clock + session.rng.randf_range(1.0, 2.5)
				elif session.clock >= _until:
					_until = 0.0
					_goal = _next_room()
		State.SEARCH:
			if _look_around():
				return
			if _go(_goal, data.chase_speed * 0.7, 0.9, delta):
				_facing += sin(session.clock * 2.0) * delta * 2.5
			if session.clock >= _until:
				state = State.PATROL
				target = Types.Role.NONE
				_until = 0.0
		State.CHASE:
			_chase(delta)
		State.WINDUP:
			_windup(delta)
		State.REST:
			_brake(delta)
			if session.clock >= _until:
				state = State.CHASE
				_seen_at = session.clock
		State.STUN:
			_brake(delta)
			if session.clock >= _until:
				stun_kind = &""
				state = State.SEARCH
				_goal = global_position
				_until = session.clock + data.search_seconds
		State.FETCH:
			_brake(delta)
			if session.clock >= _until:
				state = State.PATROL
				_until = 0.0


## Бейдж дороже обезьян: бросает погоню и идёт поднимать.
func _look_for_badge() -> void:
	if not badge_lost or state in [State.STUN, State.WINDUP, State.FETCH]:
		return
	for item: Armory.Item in session.armory.items:
		if item.kind != &"badge" or item.flying:
			continue
		state = State.PATROL
		target = Types.Role.NONE
		_goal = item.position
		_until = 0.0
		if global_position.distance_to(item.position) < 1.6:
			session.armory.items.erase(item)
			badge_lost = false
			state = State.FETCH
			_until = session.clock + data.badge_seconds
		return


## Бродит туда, где пахнет бананами: к комнате случайной обезьяны.
func _next_room() -> Vector3:
	var prey: Player = session.players[Types.PLAYABLE_ROLES[session.rng.randi_range(0, 2)]]
	var best: Vector3 = _goal
	var best_distance: float = INF
	for room: StringName in LevelInfo.ROOMS:
		var middle: Vector3 = session.level.room_center(room)
		var distance: float = middle.distance_to(prey.global_position)
		if room != LevelInfo.AIRLOCK and distance < best_distance:
			best_distance = distance
			best = middle
	return best


## Бейдж лежит где-то на полу: до обезьян ли тут.
func _badge_waits() -> bool:
	return badge_lost and session.armory.items.any(func(item: Armory.Item) -> bool: return item.kind == &"badge" and not item.flying)


func _look_around() -> bool:
	if _badge_waits():
		return false
	for role: Types.Role in session.players:
		if _spots(session.players[role]):
			_notice(role)
			return true
	return false


func _spots(player: Player) -> bool:
	return Player.is_in_cone(global_position, facing(), player.global_position, data.sight, data.sight_arc) \
			and session.sees(global_position, player)


func _notice(role: Types.Role) -> void:
	state = State.CHASE
	target = role
	_seen_at = session.clock
	_goal = session.players[role].global_position
	EventBus.critter_noticed.emit(id)


func _chase(delta: float) -> void:
	var player: Player = session.players[target]
	if session.sees(global_position, player):
		_seen_at = session.clock
		_goal = player.global_position
		if global_position.distance_to(player.global_position) < data.strike_range - 0.4:
			state = State.WINDUP
			_until = session.clock + data.windup
			EventBus.critter_windup.emit(id, target, data.windup)
			return
	elif session.clock - _seen_at > data.forget_after:
		state = State.SEARCH
		_until = session.clock + data.search_seconds
		return
	_go(_goal, data.chase_speed, 0.6, delta)


func _windup(delta: float) -> void:
	var player: Player = session.players[target]
	windup_progress = 1.0 - maxf(0.0, _until - session.clock) / data.windup
	_brake(delta)
	if session.clock < _until - 0.3:
		_turn(player.global_position, delta)
	if session.clock < _until:
		return
	windup_progress = 0.0
	var hurt: bool = false
	for role: Types.Role in session.players:
		var other: Player = session.players[role]
		var reached: bool = Player.is_in_cone(global_position, facing(), other.global_position, data.strike_range, 60.0) and session.sees(global_position, other)
		if not reached and role != target:
			continue
		var avoided: bool = not reached or other.resolve_incoming(global_position)
		if not avoided:
			hurt = true
			other.knock((other.global_position - global_position).normalized() * data.knock, data.lift)
		EventBus.critter_bit.emit(id, role, avoided)
	EventBus.impact.emit(global_position + facing() * 1.4, 0.7)
	if hurt:
		session.match_state.damage_team(data.damage)
	state = State.REST
	_until = session.clock + data.pause


## true — дошёл.
func _go(point: Vector3, speed: float, near: float, delta: float) -> bool:
	if global_position.distance_to(point) < near:
		_brake(delta)
		return true
	var direction: Vector3 = _agent.direction(global_position, point, session.clock)
	velocity = velocity.move_toward(direction * speed, data.acceleration * delta)
	if direction != Vector3.ZERO:
		_turn(global_position + direction, delta)
	return direction == Vector3.ZERO


func _brake(delta: float) -> void:
	velocity = velocity.move_toward(Vector3.ZERO, data.acceleration * 2.0 * delta)


func _turn(point: Vector3, delta: float) -> void:
	var offset: Vector3 = point - global_position
	_facing = rotate_toward(_facing, atan2(-offset.x, -offset.z), 4.5 * delta)
