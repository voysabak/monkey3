class_name Hunter
extends Monster
## Охотник: ждёт, замечает, преследует отставшего, замахивается и бьёт.

enum State { PATROL, CHASE, WINDUP, STAGGER, DEAD, CHARGE }

const RADIUS: float = 0.75
## Ближе монстр не подходит, чтобы не залезать игроку в камеру.
const PERSONAL_SPACE: float = 2.0
const ISOLATION_DISTANCE: float = 7.0
const ISOLATION_BONUS: float = 5.0
## Если за это время ударить не вышло, он вдыхает заново.
const STALE_BREATH: float = 3.0

## Сила сотрясения от удара об пол.
const IMPACTS: Dictionary[StringName, float] = {
	&"slam": 0.6, &"stomp": 1.1, &"leap": 1.1, &"throw": 0.9, &"roar": 0.7,
}

var state: State = State.PATROL
var target: Types.Role = Types.Role.NONE
var data: EnemyBalance
## Доля пройденного замаха, для анимации.
var windup_progress: float = 0.0
var weak_side: Types.Side = Types.Side.LEFT
var enraged: bool = false
## Фаза боя: 1, 2 или 3 (ярость).
var phase: int = 1
## Какой удар серии сейчас идёт, с нуля.
var combo_index: int = 0
## Чем атакует: slam, swipe, stomp, charge, throw, sneeze, leap, tongue, darkness, roar.
var attack_id: StringName = &"slam"
## Чем оглушён, пока состояние STAGGER: dance, slip, ears, scream, crash или пусто.
var stun_kind: StringName = &""
## Доля прыжка или полёта бочки: 0 — ещё на земле, 0,5 — верхняя точка.
var leap_progress: float = 0.0
var leap_to: Vector3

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
var _attack: EnemyAttack
var _windup_total: float = 1.0
var _leap_from: Vector3
var _special_ready_at: float = 0.0
var _ready_at: Dictionary[StringName, float] = {}
var _used_at: Dictionary[StringName, float] = {}
var _last_attack: StringName = &""
var _retreat_until: float = -1.0
var _roar_pending: bool = false
## Когда кончится вдох перед атакой; отрицательное — ещё не вдыхал.
var _tell_until: float = -1.0
var robbed: bool = false
## Броня: пока трещина закрыта, удары почти не вредят.
var armored: bool = true
var _open_until: float = -1.0
var _crack_hits: int = 0
## Что задумал на вдохе.
var _planned: StringName = &""
var _charge_direction: Vector3
var _charge_started: float = 0.0
var _charge_met: Array[Types.Role] = []
## Отдача от ударов по туше.
var _shove: Vector3 = Vector3.ZERO
var _push: Vector3 = Vector3.ZERO
var _stun_ready_at: float = 0.0


func setup(new_session: Session, new_id: int, spawn: Vector3) -> void:
	session = new_session
	id = new_id
	data = load("res://data/enemies/hunter.tres") as EnemyBalance
	health = data.max_health
	_agent = PathAgent.new(session.level, RADIUS)
	_patrol_point = spawn
	_special_ready_at = session.clock + 1.0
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


func is_hunting(role: Types.Role) -> bool:
	return role == target and is_fighting()


func is_fighting() -> bool:
	return state in [State.CHASE, State.WINDUP, State.STAGGER, State.CHARGE]


func facing() -> Vector3:
	return Vector3(-sin(_facing), 0.0, -cos(_facing))


func windup_left() -> float:
	return maxf(0.0, _state_until - session.clock) if state == State.WINDUP else 0.0


## На шум идёт проверять, если пока никого не видит.
func hear(_role: Types.Role, point: Vector3) -> void:
	if state == State.PATROL:
		_patrol_point = session.level.nearest_walkable(point)
		_state_until = -100.0


## Со спины срывается пластина брони, а в первый раз ещё и банан из кармана.
func can_be_robbed() -> bool:
	return armored and not is_open() or not robbed


func watches(player: Player, arc: float) -> bool:
	return not is_distracted() and state != State.STAGGER and super.watches(player, arc)


func rob() -> void:
	if armored and not is_open():
		_open_until = session.clock + data.crack_seconds
		_crack_hits = data.crack_hits
		_change_weak_side()
		EventBus.armor_torn.emit(id)
	if robbed:
		return
	robbed = true
	session.match_state.heal_team(session.players[Types.Role.MUTE].climber.balance.banana_health)
	EventBus.monster_robbed.emit(id, &"banana")


func noise_name() -> StringName:
	return &"hunter"


func is_seen_by(role: Types.Role) -> bool:
	return session.level.has_line(session.players[role].global_position, global_position)


## Идёт ли монстр на приманку: в этот момент он не смотрит на игроков.
func is_distracted() -> bool:
	return state in [State.PATROL, State.CHASE] and session.lure.attracts(global_position)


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
	weak_side = ((weak_side + session.rng.randi_range(1, 2)) % 3) as Types.Side
	_weak_until = session.clock + data.weak_spot_seconds


## Удар игрока с его места: в слабое место — вдвое больнее.
func take_attack(role: Types.Role, damage: int, from: Vector3) -> void:
	if not is_alive():
		return
	var struck_crack: bool = is_open() and is_weak_from(from)
	if struck_crack:
		damage = int(damage * data.critical_multiplier)
		EventBus.enemy_critical.emit(id, role)
		if armored:
			_crack_hits -= 1
			if _crack_hits <= 0:
				_close_crack()
		else:
			_change_weak_side()
	session.lure.disturb()
	var recoil: Vector3 = global_position - from
	recoil.y = 0.0
	_shove = recoil.normalized() * damage * 0.03
	if struck_crack:
		_wound(role, damage)
	else:
		receive_hit(role, damage)


func receive_hit(role: Types.Role, damage: int) -> void:
	if armored and is_alive():
		damage = maxi(1, int(damage * data.armor_factor))
		EventBus.brute_shrugged.emit(id)
	_wound(role, damage)


func is_open() -> bool:
	return not armored or session.clock < _open_until


func _close_crack() -> void:
	_open_until = -1.0
	EventBus.armor_grown.emit(id)


func _wound(role: Types.Role, damage: int) -> void:
	if not is_alive():
		return
	health = maxi(0, health - damage)
	EventBus.enemy_damaged.emit(id, role, damage)
	if role == Types.Role.BLIND:
		session.strike_in_dark()
	if health == 0:
		state = State.DEAD
		velocity = Vector3.ZERO
		EventBus.enemy_died.emit(id, global_position)
	else:
		if not enraged and health <= data.max_health * data.rage_health:
			enraged = true
			EventBus.enemy_enraged.emit(id)
		var now: int = 3 if enraged else (2 if health <= data.max_health * data.phase_two_health else 1)
		if now > phase:
			phase = now
			_roar_pending = true
			EventBus.enemy_phase.emit(id, phase)
		if state == State.PATROL:
			_notice(role)


## Способности обезьян сбивают монстра с толку и прерывают замах.
func stun(kind: StringName, seconds: float, push: Vector3 = Vector3.ZERO) -> bool:
	if not is_alive() or session.clock < _stun_ready_at or state == State.CHARGE \
			or attack_id == &"leap" and leap_progress > 0.0:
		return false
	state = State.STAGGER
	stun_kind = kind
	_tell_until = -1.0
	windup_progress = 0.0
	leap_progress = 0.0
	_push = push
	_state_until = session.clock + seconds
	_stun_ready_at = _state_until + data.stun_immunity
	_attack_ready_at = maxf(_attack_ready_at, _state_until + 0.4)
	EventBus.enemy_stunned.emit(id, kind, seconds)
	return true


func _physics_process(delta: float) -> void:
	if not is_alive() or not session.is_running():
		return
	if armored:
		if _open_until > 0.0 and session.clock >= _open_until:
			_close_crack()
	elif session.clock >= _weak_until:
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
		State.CHARGE:
			_charge(delta)
		State.STAGGER:
			if _push == Vector3.ZERO:
				_brake(delta)
			else:
				velocity = _push
			_push = _push.move_toward(Vector3.ZERO, delta * 26.0)
			if session.clock >= _state_until:
				stun_kind = &""
				state = State.PATROL if target == Types.Role.NONE else State.CHASE
	_finish_step()


func _finish_step() -> void:
	# Отдача складывается с движением, но не разгоняет саму тушу.
	var own: Vector3 = velocity
	velocity += _shove
	move_and_slide()
	velocity = own
	_shove = _shove.move_toward(Vector3.ZERO, get_physics_process_delta_time() * 14.0)
	global_position.y = 0.0
	rotation.y = _facing
	if global_position.distance_to(_last_track) > 1.7:
		EventBus.track_left.emit(global_position, global_position - _last_track, 0.0)
		_last_track = global_position


func _investigate(delta: float) -> void:
	var point: Vector3 = session.lure.position
	if global_position.distance_to(point) > 1.2:
		_move(point, data.chase_speed, delta)
	else:
		_brake(delta)
	if state == State.CHASE:
		_last_seen_at = session.clock


func _patrol(delta: float) -> void:
	var seen: Types.Role = _pick_target()
	if seen != Types.Role.NONE:
		_notice(seen)
		return
	if global_position.distance_to(_patrol_point) < 0.8:
		if _state_until < session.clock - 3.0:
			_state_until = session.clock + session.rng.randf_range(0.5, 2.0)
		elif session.clock >= _state_until:
			# Обходит всю лабораторию, поэтому искать его надо по следам.
			var rooms: Array[StringName] = LevelInfo.ROOMS.keys()
			rooms.erase(LevelInfo.AIRLOCK)
			_patrol_point = session.level.room_center(rooms[session.rng.randi_range(0, rooms.size() - 1)])
			_state_until = -100.0
		_brake(delta)
		return
	_move(_patrol_point, data.patrol_speed, delta)


func _chase(delta: float) -> void:
	if session.clock >= _retarget_at:
		_retarget_at = session.clock + 1.0
		var best: Types.Role = _pick_target()
		if best != Types.Role.NONE:
			target = best
	var player: Player = session.players[target]
	if session.sees(global_position, player):
		_last_seen_at = session.clock
		_last_seen_point = player.global_position
	elif session.clock - _last_seen_at < 1.5 and not player.climber.is_safe():
		# Короткое время помнит, куда свернула цель.
		_last_seen_point = player.global_position
	elif session.clock - _last_seen_at > data.forget_after:
		state = State.PATROL
		_tell_until = -1.0
		_patrol_point = global_position
		target = Types.Role.NONE
		return
	var distance: float = global_position.distance_to(player.global_position)
	var visible: bool = _last_seen_at == session.clock
	if _roar_pending:
		_roar_pending = false
		_start_attack(data.roar)
		return
	if visible and session.clock < _retreat_until:
		_back_off(player, delta)
		return
	if visible and session.clock >= _attack_ready_at and _has_inhaled(player, distance):
		var choice: StringName = _planned if _can_do(_planned, player, distance) else _choose_attack(player, distance)
		if choice != &"":
			var special: EnemyAttack = _find_special(choice)
			if special != null:
				target = _aim(special, player).role
			_start_attack(special)
			return
	var plan: EnemyAttack = _find_special(_planned) if _tell_until > 0.0 else null
	if visible and plan != null and plan.min_range > 0.0 and distance < plan.max_range - 1.0:
		# Задумал дальнюю атаку: не подходит, а то и пятится.
		if distance < plan.min_range + 1.0:
			_back_off(player, delta)
		else:
			_turn(player.global_position, delta)
			_brake(delta)
		return
	if visible and distance <= PERSONAL_SPACE:
		_turn(player.global_position, delta)
		_brake(delta)
		return
	_move(_last_seen_point, data.rage_speed if enraged else data.chase_speed, delta)


## Перед каждой атакой монстр вдыхает. Зрячие этого не замечают, слепая слышит и успевает крикнуть.
func _has_inhaled(player: Player, distance: float) -> bool:
	if _tell_until < 0.0 or session.clock > _tell_until + STALE_BREATH:
		_planned = _choose_attack(player, distance)
		if _planned == &"":
			_tell_until = -1.0
			return false
		_tell_until = session.clock + data.tell_seconds
		EventBus.enemy_inhaled.emit(id, data.tell_seconds)
	return session.clock >= _tell_until


func _can_do(attack: StringName, player: Player, distance: float) -> bool:
	if attack == &"slam":
		return distance <= data.windup_range
	var special: EnemyAttack = _find_special(attack)
	return special != null and _aim(special, player) != null


## Отскакивает, не сводя глаз с цели: готовит дальнюю атаку.
func _back_off(player: Player, delta: float) -> void:
	var away: Vector3 = global_position - player.global_position
	away.y = 0.0
	away = away.normalized()
	if not session.level.has_line(global_position, global_position + away * 1.5, RADIUS):
		_retreat_until = -1.0
		return
	velocity = velocity.move_toward(away * data.rage_speed, data.acceleration * 2.0 * delta)
	_turn(player.global_position, delta)


## Берёт то, чем давно не бил. Одну атаку дважды подряд — только если выбора нет.
func _choose_attack(player: Player, distance: float) -> StringName:
	var options: Array[StringName] = []
	if distance <= data.windup_range:
		options.append(&"slam")
	if session.clock >= _special_ready_at:
		for attack: EnemyAttack in data.specials:
			if session.clock < _ready_at.get(attack.id, 0.0) or phase < attack.phase \
					or _aim(attack, player) == null:
				continue
			if attack.id == &"darkness" and session.is_dark():
				continue
			options.append(attack.id)
	if options.size() > 1:
		options.erase(_last_attack)
	var best: StringName = &""
	var best_score: float = INF
	for option: StringName in options:
		var score: float = _used_at.get(option, session.clock - 12.0) + session.rng.randf_range(0.0, 6.0)
		if score < best_score:
			best_score = score
			best = option
	return best


## В кого бить: в свою цель, а если она не на той дистанции — в того, кто стоит поодаль.
func _aim(attack: EnemyAttack, first: Player) -> Player:
	var best: Player = null
	var best_distance: float = -1.0
	for player: Player in session.players.values():
		var distance: float = global_position.distance_to(player.global_position)
		if distance < attack.min_range or distance > attack.max_range:
			continue
		var width: float = RADIUS if attack.id in [&"leap", &"charge"] else 0.0
		if not session.sees(global_position, player, width):
			continue
		if player == first:
			return first
		if distance > best_distance:
			best_distance = distance
			best = player
	return best


func _find_special(wanted: StringName) -> EnemyAttack:
	for attack: EnemyAttack in data.specials:
		if attack.id == wanted:
			return attack
	return null


## null — обычный удар лапами.
func _start_attack(attack: EnemyAttack) -> void:
	_attack = attack
	attack_id = attack.id if attack != null else &"slam"
	_last_attack = attack_id
	_used_at[attack_id] = session.clock
	combo_index = 0
	_tell_until = -1.0
	if attack != null:
		_ready_at[attack.id] = session.clock + attack.cooldown
	_begin_windup(attack.windup if attack != null else data.windup_duration)


func _begin_windup(seconds: float) -> void:
	_windup_total = seconds
	state = State.WINDUP
	windup_progress = 0.0
	leap_progress = 0.0
	leap_to = session.players[target].global_position
	_state_until = session.clock + seconds
	EventBus.enemy_windup_started.emit(id, target, seconds)


func _windup(delta: float) -> void:
	var player: Player = session.players[target]
	windup_progress = 1.0 - windup_left() / _windup_total
	match attack_id:
		&"slam", &"swipe":
			var gap: float = global_position.distance_to(player.global_position)
			if gap > PERSONAL_SPACE:
				# Каждый взмах серии — ещё и рывок вперёд.
				var lunge: bool = attack_id == &"swipe" and windup_left() < 0.25
				_move(player.global_position, _attack.effect_power if lunge else data.windup_speed, delta)
			else:
				_turn(player.global_position, delta)
				_brake(delta)
		&"leap":
			_leap(player, delta)
		&"throw":
			_throw(player, delta)
		_:
			# В последний миг направление уже не меняется: из-под чиха, языка и тарана можно уйти.
			_brake(delta)
			if windup_left() > 0.35:
				_turn(player.global_position, delta * (1.0 if attack_id == &"charge" else 0.7))
	if session.clock < _state_until:
		return
	windup_progress = 0.0
	leap_progress = 0.0
	if attack_id == &"charge":
		state = State.CHARGE
		_charge_direction = facing()
		_charge_started = session.clock
		_charge_met.clear()
		return
	state = State.STAGGER
	stun_kind = &""
	_push = Vector3.ZERO
	velocity = Vector3.ZERO
	_resolve_attack()


## Сначала припадает к земле, потом летит туда, где цель стояла в миг прыжка.
func _leap(player: Player, delta: float) -> void:
	_brake(delta)
	var flight: float = _attack.effect_seconds
	if windup_left() > flight:
		_turn(player.global_position, delta)
		_leap_from = global_position
		var offset: Vector3 = player.global_position - global_position
		leap_to = global_position + offset.normalized() * maxf(0.0, offset.length() - 1.5)
		if not session.level.has_line(global_position, leap_to, RADIUS):
			leap_to = global_position
		return
	leap_progress = 1.0 - windup_left() / flight
	global_position = _leap_from.lerp(leap_to, leap_progress)


## Бочка летит туда, где цель стояла в миг броска.
func _throw(player: Player, delta: float) -> void:
	_brake(delta)
	if windup_left() > _attack.effect_seconds:
		_turn(player.global_position, delta)
		leap_to = player.global_position
		leap_to.y = 0.0
		return
	leap_progress = 1.0 - windup_left() / _attack.effect_seconds


## Таран: несётся по прямой и свернуть уже не может. Стена его оглушает.
func _charge(delta: float) -> void:
	velocity = velocity.move_toward(_charge_direction * _attack.effect_power, delta * 60.0)
	for role: Types.Role in session.players:
		var player: Player = session.players[role]
		if role in _charge_met or global_position.distance_to(player.global_position) > 1.9:
			continue
		_charge_met.append(role)
		var avoided: bool = player.resolve_incoming(global_position, session.clock - _charge_started)
		if not avoided:
			var side: Vector3 = player.global_position - global_position
			side -= _charge_direction * side.dot(_charge_direction)
			player.knock(_charge_direction * _attack.knock + side.normalized() * 3.0, _attack.lift)
			_hurt_team(_attack.damage)
		EventBus.enemy_attack_resolved.emit(id, role, avoided)
	var ahead: Vector3 = global_position + _charge_direction * (RADIUS + 0.4)
	var crashed: bool = not session.level.is_walkable(ahead)
	if not crashed and session.clock - _charge_started < _attack.effect_seconds:
		return
	if target not in _charge_met:
		EventBus.enemy_attack_resolved.emit(id, target, true)
	state = State.STAGGER
	stun_kind = &"crash" if crashed else &""
	_push = -_charge_direction * 4.0 if crashed else Vector3.ZERO
	_state_until = session.clock + (data.crash_stagger if crashed else data.stagger_duration)
	_attack_ready_at = _state_until + 0.3
	if crashed:
		velocity = Vector3.ZERO
		EventBus.impact.emit(ahead, 1.3)
		EventBus.enemy_stunned.emit(id, &"crash", data.crash_stagger)


func _hurt_team(damage: int) -> void:
	if damage > 0:
		session.match_state.damage_team(damage * (data.dark_damage if session.is_dark() else 1))


## Кого заденет атака, если ударит сейчас.
func threatens(role: Types.Role) -> bool:
	if state != State.WINDUP or attack_id == &"darkness":
		return false
	if attack_id == &"charge":
		return role == target or _in_lane(session.players[role])
	return role == target or attack_id != &"slam" and _in_zone(session.players[role])


## Куда лучше отпрыгнуть: от тарана — вбок, от остального — прочь.
func escape_direction(player: Player) -> Vector3:
	var away: Vector3 = player.global_position - global_position
	away.y = 0.0
	if attack_id == &"throw" and state == State.WINDUP:
		away = player.global_position - leap_to
		away.y = 0.0
		return away.normalized() if away.length() > 0.2 else player.right()
	if attack_id != &"charge" or state not in [State.WINDUP, State.CHARGE]:
		return away.normalized()
	var side: Vector3 = facing().cross(Vector3.UP)
	if away.dot(side) < 0.0:
		side = -side
	return side if session.level.is_walkable(player.global_position + side * 2.0) else -side


func _in_lane(player: Player) -> bool:
	var offset: Vector3 = player.global_position - global_position
	var along: float = offset.dot(facing())
	return along > 0.0 and along < _attack.reach and absf(offset.dot(facing().cross(Vector3.UP))) < 1.9


func _in_zone(player: Player) -> bool:
	var from: Vector3 = global_position
	var reach: float = data.strike_range
	var arc: float = data.strike_arc
	if attack_id != &"slam":
		reach = _attack.reach
		arc = _attack.arc
	if attack_id == &"throw" or attack_id == &"leap" and state == State.WINDUP:
		from = leap_to
	return Player.is_in_cone(from, facing(), player.global_position, reach, arc) \
			and session.sees(from, player)


func _resolve_attack() -> void:
	var hurt: bool = false
	if attack_id == &"darkness":
		session.start_darkness(_attack.effect_seconds, int(_attack.effect_power))
	else:
		for role: Types.Role in session.players:
			var player: Player = session.players[role]
			var reached: bool = (role == target or attack_id != &"slam") and _in_zone(player)
			if not reached and role != target:
				continue
			var deaf_to_it: bool = role == Types.Role.DEAF and _attack != null and _attack.scream
			var avoided: bool = not reached or deaf_to_it or player.resolve_incoming(leap_to if attack_id == &"throw" else global_position)
			if not avoided:
				hurt = true
				_affect(player)
			EventBus.enemy_attack_resolved.emit(id, role, avoided)
	if attack_id in IMPACTS:
		EventBus.impact.emit(leap_to if attack_id == &"throw" else global_position + facing() * (1.6 if attack_id == &"slam" else 0.0), IMPACTS[attack_id])
	if hurt:
		# Сколько бы обезьян ни задело, отряд теряет здоровье один раз.
		_hurt_team(data.attack_damage if attack_id == &"slam" else _attack.damage)
	elif _attack != null and combo_index + 1 < _attack.hits and session.is_running():
		combo_index += 1
		_begin_windup(_attack.effect_seconds)
		return
	var opened: bool = not hurt and attack_id not in [&"darkness", &"roar"]
	_state_until = session.clock + (data.miss_stagger if opened else data.stagger_duration)
	_attack_ready_at = session.clock + (data.rage_attack_pause if enraged else data.attack_pause)
	if attack_id in [&"slam", &"swipe", &"stomp"] and session.rng.randf() < data.retreat_chance:
		_retreat_until = _state_until + data.retreat_seconds
		_attack_ready_at = maxf(_attack_ready_at, _retreat_until)


func _affect(player: Player) -> void:
	var away: Vector3 = player.global_position - (leap_to if attack_id == &"throw" else global_position)
	away.y = 0.0
	if away.length() < 0.1:
		away = facing()
	if attack_id == &"swipe":
		# Лапа бьёт сбоку и сносит в сторону взмаха.
		away = away.normalized() + facing().cross(Vector3.UP) * (0.8 if combo_index % 2 == 0 else -0.8)
	var power: float = data.strike_knock if _attack == null else _attack.knock
	if power > 0.0:
		player.knock(away.normalized() * power, data.strike_lift if _attack == null else _attack.lift)
	match attack_id:
		&"sneeze":
			player.slime(_attack.effect_seconds, _attack.effect_power)
		&"tongue":
			player.pull(global_position, _attack.effect_power, PERSONAL_SPACE)


func _notice(role: Types.Role) -> void:
	state = State.CHASE
	target = role
	_last_seen_at = session.clock
	_last_seen_point = session.players[role].global_position
	_retarget_at = session.clock + 1.0


## Ближайший видимый игрок; отставший от своих привлекает сильнее.
func _pick_target() -> Types.Role:
	var best := Types.Role.NONE
	var best_score: float = INF
	for role: Types.Role in session.players:
		var player: Player = session.players[role]
		var distance: float = global_position.distance_to(player.global_position)
		if distance > data.detect_range \
				or not session.sees(global_position, player):
			continue
		var score: float = distance
		if session.nearest_teammate_distance(role) > ISOLATION_DISTANCE:
			score -= ISOLATION_BONUS
		if score < best_score:
			best_score = score
			best = role
	return best


func _move(point: Vector3, speed: float, delta: float) -> void:
	var direction: Vector3 = _agent.direction(global_position, point, session.clock)
	velocity = velocity.move_toward(direction * speed, data.acceleration * delta)
	if direction != Vector3.ZERO:
		_turn(global_position + direction, delta)


func _brake(delta: float) -> void:
	velocity = velocity.move_toward(Vector3.ZERO, data.brake * delta)


func _turn(point: Vector3, delta: float) -> void:
	var offset: Vector3 = point - global_position
	_facing = rotate_toward(_facing, atan2(-offset.x, -offset.z), data.turn_speed * delta)
