class_name BotBrain
extends Node
## Напарник для игры без друзей. Действует через те же request_*, что и человек.
## Слепая кричит об атаке, немая передаёт жестом, глухая говорит слепой, куда бить.

## Сколько секунд живёт предупреждение и как хорошо уклоняются с ним и без него.
const WARNING_SECONDS: float = 5.0
const DODGE_WARNED: float = 0.8
const DODGE_SURPRISED: float = 0.15

const RELATIVE_NAMES: Array[String] = ["прямо", "направо", "назад", "налево"]

var player: Player
var session: Session
## Кого ждать и сопровождать. NONE — матч без человека.
var human: Types.Role = Types.Role.NONE

var _agent: PathAgent
var _holding: bool = false
var _order_point: Vector3 = Vector3.INF
var _order_until: float = 0.0
var _speak_at: float = 2.0
var _gesture_at: float = 1.0
var _marker_at: float = 4.0
var _dodge_at: float = INF
var _swing_at: float = 0.0
var _loot_since: float = -1.0
var _fight_since: float = -1.0
var _vote_at: float = -1.0
var _order: Types.Command = Types.Command.ATTACK
var _command_until: float = -1.0
var _swing_ordered_until: float = -1.0
var _lure_at: float = 0.0
var _ability_at: float = 0.0
## Куда вести: сказала глухая, крикнула слепая или услышала сама.
var _known: Vector3 = Vector3.INF
var _throw_at: float = 0.0
var _side_at: float = 0.0
var _call_at: float = 0.0
var _plan_until: float = -1.0
var _trap: int = 0
var _descend_at: float = -20.0
var _search: int = 0
var _warned_until: float = -1.0
var _track_at: float = 3.0
var _summoned_until: float = -1.0
var _note_id: int = 0
var _note_at: float = 0.0
var _asked: bool = false
var _follow_offset: Vector3


func setup(new_player: Player, human_role: Types.Role) -> void:
	player = new_player
	session = player.session
	human = human_role
	_agent = PathAgent.new(session.level, Player.RADIUS)
	_follow_offset = Vector3(1.7 if player.role == Types.Role.DEAF else -1.7, 0, 1.9)
	EventBus.enemy_windup_started.connect(_on_windup)
	EventBus.gesture_shown.connect(_on_gesture)
	EventBus.phase_changed.connect(_on_phase_changed)
	EventBus.command_given.connect(_on_command)
	EventBus.shout_given.connect(_on_shout)
	EventBus.enemy_inhaled.connect(_on_inhale)
	EventBus.critter_windup.connect(_on_critter_windup)


func _physics_process(_delta: float) -> void:
	player.wish = Vector2.ZERO
	if not session.is_running():
		return
	_answer_notes()
	if session.match_state.phase == Types.Phase.VOTING:
		_vote()
		return
	if session.match_state.phase == Types.Phase.CHOICE:
		_choose_ending()
		return
	if session.clock >= _dodge_at:
		_dodge_at = INF
		var threat: Monster = session.nearest_monster(player.global_position)
		if threat != null:
			session.request_dodge(player.role, threat.escape_direction(player))
	if player.climber.is_up():
		# Переждала наверху — и обратно к своим.
		if session.clock >= _descend_at:
			session.request_climb(player.role)
		if player.role == Types.Role.MUTE:
			_listen()
		return
	if player.role == Types.Role.MUTE and _do_trick():
		return
	_use_weapon()
	var critter: Critter = _critter_near()
	var brute: Brute = session.brute()
	if critter != null:
		_fight_critter(critter)
	elif brute != null and _outwit(brute):
		pass
	elif _enemy_near():
		if _fight_since < 0.0:
			_fight_since = session.clock
			_swing_at = session.clock + 1.5
		_fight()
	else:
		_fight_since = -1.0
		_travel()
	if player.role == Types.Role.DEAF:
		_speak()
		_call_tracks()
	elif player.role == Types.Role.MUTE:
		_listen()


## Большого не бьёт, а заманивает: одна у рычага, остальные — приманка за полосатым кругом.
func _outwit(brute: Brute) -> bool:
	if brute.is_frozen() and player.global_position.distance_to(brute.global_position) < 14.0:
		player.look_toward(brute.global_position, 0.3)
		if player.global_position.distance_to(brute.global_position) > 2.2:
			_walk(brute.global_position, false)
		else:
			session.request_attack(player.role)
		return true
	var trap: int = plan_trap()
	var lever: Vector3 = TrapService.lever(trap)
	var center: Vector3 = TrapService.center(trap)
	var here: int = session.traps.nearest(player.role)
	if here >= 0 and session.traps.is_ready(here) and TrapService.center(here).distance_to(brute.global_position) < TrapService.info(here).radius * 0.75 \
			and (human == Types.Role.NONE or session.traps.nearest(human) != here):
		return session.request_trap(player.role)
	if human != Types.Role.NONE and session.players[human].global_position.distance_to(lever) > 14.0:
		return _flee(brute)
	var puller: bool = player.role == (Types.Role.MUTE if human != Types.Role.MUTE else Types.Role.DEAF)
	var chased: bool = brute.is_hunting(player.role)
	if puller:
		if player.global_position.distance_to(lever) > 1.4:
			_walk(lever)
			return true
		player.look_toward(center, 0.3)
		if session.traps.is_ready(trap):
			_bait(brute, center)
		return true
	if not chased and session.clock >= _call_at and player.global_position.distance_to(center) < 9.0 and session.traps.is_ready(trap):
		_call_at = session.clock + session.rng.randf_range(3.0, 5.0)
		if player.role == Types.Role.BLIND:
			session.request_shout(player.role, Types.Shout.HEAR)
		else:
			session.request_command(player.role, Types.Command.COME)
	# Встаёт так, чтобы круг был между ней и монстром.
	var away: Vector3 = center - brute.global_position
	away.y = 0.0
	var spot: Vector3 = session.level.nearest_walkable(center + away.normalized() * (TrapService.info(trap).radius + 1.5))
	if player.global_position.distance_to(spot) > 0.8:
		_walk(spot)
	else:
		player.look_toward(brute.global_position, 0.2)
	return true


## Кидает в круг бейдж или игрушку, смотря что есть.
func _bait(brute: Brute, center: Vector3) -> void:
	if session.clock < _lure_at or player.role != Types.Role.MUTE:
		return
	if session.armory.held.has(player.role) and session.armory.held[player.role].kind == &"badge":
		if player.can_see(center, 12.0, 6.0):
			_lure_at = session.clock + 2.0
			player.pitch = 0.0
			session.request_throw(player.role)
	elif brute.global_position.distance_to(center) < 18.0 and session.request_lure(player.role, center):
		_lure_at = session.clock + 3.0


## Человек далеко от ловушек: убегает от погони, прячется в коробку, если его не видят.
func _flee(brute: Brute) -> bool:
	var distance: float = player.global_position.distance_to(brute.global_position)
	if distance > 9.0 or not session.level.has_line(player.global_position, brute.global_position):
		return false
	if not brute.is_hunting(player.role) and player.climber.offer() == &"box" and session.request_climb(player.role):
		_descend_at = session.clock + session.rng.randf_range(4.0, 7.0)
		return true
	_retreat(brute.global_position)
	return true


## Ловушка, к которой ближе всего отряду. Все боты считают одинаково.
func plan_trap() -> int:
	if session.clock < _plan_until:
		return _trap
	_plan_until = session.clock + 2.0
	var anchor: Vector3 = session.players[human if human != Types.Role.NONE else Types.Role.MUTE].global_position
	var best: float = INF
	for index: int in LevelInfo.TRAPS.size():
		var score: float = anchor.distance_to(TrapService.lever(index)) + session.traps.cooldown_left(index) * 3.0
		if score < best:
			best = score
			_trap = index
	return _trap


## Подбирает, что попадётся под лапу, и швыряет в монстра издалека. Слепая верна бите.
func _use_weapon() -> void:
	if player.role == Types.Role.BLIND or session.has_loot():
		return
	if not session.armory.held.has(player.role):
		session.request_take(player.role)
		return
	if session.clock < _throw_at or session.armory.held[player.role].kind == &"badge":
		return
	for monster: Monster in session.monsters():
		var distance: float = player.global_position.distance_to(monster.global_position)
		if distance < 3.0 or distance > 7.0 or not monster.is_sensed_by(player.role) or not player.can_see(monster.global_position, 7.0, 10.0):
			continue
		_throw_at = session.clock + session.rng.randf_range(2.0, 5.0)
		player.pitch = 0.0
		session.request_throw(player.role)
		return


## Немая-напарница ворует, если монстр занят другими, и прячется наверх, если гонятся за ней.
func _do_trick() -> bool:
	if session.request_steal(player.role):
		return true
	var hunter: Hunter = session.hunter
	if hunter == null or not hunter.is_alive() or not _enemy_near():
		return false
	if hunter.target == player.role:
		if player.climber.offer() == &"perch" and session.clock > _descend_at + 20.0 and session.request_climb(player.role):
			_descend_at = session.clock + session.rng.randf_range(4.0, 7.0)
			return true
		return false
	var spot: Vector3 = hunter.global_position - hunter.facing() * 1.8
	if not hunter.can_be_robbed() or not hunter.is_fighting() or hunter.windup_progress > 0.0 or session.clock - _fight_since < 3.0 \
			or player.global_position.distance_to(spot) > 9.0 or not session.level.is_walkable(spot):
		return false
	_walk(spot)
	return true


## Ближайший мелкий, о котором обезьяна знает сама или по метке глухой.
func _critter_near() -> Critter:
	var best: Critter = null
	for monster: Monster in session.monsters():
		var known: bool = monster.is_sensed_by(player.role) or session.markers.marked == monster
		var distance: float = player.global_position.distance_to(monster.global_position)
		if monster is Critter and known and distance < 9.0 and session.level.has_line(player.global_position, monster.global_position) \
				and (best == null or distance < player.global_position.distance_to(best.global_position)):
			best = monster as Critter
	# Пока рядом большой, мелких бьют, только если те вплотную.
	if best != null and _enemy_near() and player.global_position.distance_to(best.global_position) > 3.0:
		return null
	return best


func _fight_critter(critter: Critter) -> void:
	player.look_toward(critter.global_position, 0.3)
	if player.role == Types.Role.DEAF and critter.unseen:
		session.request_combat_marker(player.role)
	if player.global_position.distance_to(critter.global_position) > 2.2:
		_walk(critter.global_position, false)
	elif session.clock >= _swing_at and session.request_attack(player.role):
		_swing_at = session.clock + session.rng.randf_range(1.0, 1.7)


func _on_critter_windup(id: int, target: Types.Role, seconds: float) -> void:
	if target != player.role or not is_inside_tree():
		return
	for monster: Monster in session.others:
		if monster.id == id and monster.is_sensed_by(player.role) and session.rng.randf() < 0.6:
			_dodge_at = session.clock + seconds - session.stats.get_value(player.role, &"dodge_window") * 0.5


func _enemy_near() -> bool:
	var hunter: Hunter = session.hunter
	if hunter == null or not hunter.is_alive():
		return false
	var distance: float = player.global_position.distance_to(hunter.global_position)
	if player.role == Types.Role.BLIND:
		# Слепая не видит монстра: ей нужен слух вблизи или красная метка.
		return distance < 7.0 and hunter.is_fighting() \
				or distance < 18.0 and session.markers.is_active(Types.MarkerKind.COMBAT)
	return distance < 13.0 and session.level.has_line(player.global_position, hunter.global_position)


func _fight() -> void:
	_use_abilities()
	var hunter: Hunter = session.hunter
	# Выходит из опасной зоны. Слепая под командой человека сама этого не делает.
	if hunter.windup_progress > 0.3 and hunter.attack_id not in [&"slam", &"swipe"] and hunter.threatens(player.role) \
			and not (player.role == Types.Role.BLIND and human == Types.Role.DEAF):
		_steer(hunter.escape_direction(player))
		return
	if player.role == Types.Role.BLIND:
		_fight_as_blind()
		return
	var point: Vector3 = hunter.global_position
	var distance: float = player.global_position.distance_to(point)
	player.look_toward(point, 0.2)
	if player.role == Types.Role.DEAF and session.clock - _fight_since > 1.0:
		session.request_combat_marker(player.role)
	if player.role == Types.Role.DEAF and _call_side(hunter):
		return
	if player.role == Types.Role.MUTE:
		if _fight_since == session.clock:
			session.request_gesture(player.role, Types.Gesture.STOP)
			_lure_at = session.clock + session.rng.randf_range(2.5, 5.0)
		if session.clock >= _lure_at and hunter.state == Hunter.State.CHASE and _throw_lure(point):
			_lure_at = session.clock + 18.0
	if hunter.state == Hunter.State.STAGGER and distance < 7.0:
		if distance > 2.3:
			_walk(point, false)
		else:
			session.request_attack(player.role)
	elif distance < 4.0:
		_retreat(point)
	elif distance > 8.0:
		_walk(point, false)


func _use_abilities() -> void:
	if session.clock < _ability_at:
		return
	_ability_at = session.clock + session.rng.randf_range(0.5, 1.3)
	var hunter: Hunter = session.hunter
	if hunter.state == Hunter.State.STAGGER and player.role != Types.Role.BLIND:
		return
	var distance: float = player.global_position.distance_to(hunter.global_position)
	match player.role:
		Types.Role.MUTE:
			if distance < 6.5 and hunter.state == Hunter.State.WINDUP and session.request_ability(player.role, 0):
				return
			if distance < 7.0:
				session.request_ability(player.role, 1)
		Types.Role.DEAF:
			if not session.request_ability(player.role, 0) and distance < 7.0:
				session.request_ability(player.role, 1)
		Types.Role.BLIND:
			if hunter.state != Hunter.State.WINDUP and player.can_see(hunter.global_position, 10.0, 12.0):
				if not session.request_ability(player.role, 0):
					session.request_ability(player.role, 1)


## Бросает игрушку за спину монстру, чтобы он отвернулся от отряда.
func _throw_lure(point: Vector3) -> bool:
	var away: Vector3 = (point - player.global_position).normalized()
	for reach: float in [5.0, 3.0]:
		var spot: Vector3 = point + away * reach
		if session.level.is_walkable(spot) and session.request_lure(player.role, spot):
			return true
	return false


func _fight_as_blind() -> void:
	var hunter: Hunter = session.hunter
	var point: Vector3 = hunter.global_position
	var visible: bool = session.level.has_line(player.global_position, point)
	var commanded: bool = session.clock < _command_until
	if commanded and _order == Types.Command.COME:
		_walk(session.players[Types.Role.DEAF].global_position)
		return
	var spot: Vector3 = point + (player.global_position - point).normalized() * 2.0
	if commanded:
		spot = point + _ordered_side() * 2.0
	if not session.level.is_walkable(spot):
		spot = point
	if player.global_position.distance_to(spot) > 0.4 and (commanded or player.global_position.distance_to(point) > 2.1 or spot != point):
		if visible:
			_orbit(point, spot)
		else:
			_walk(point)
	if not visible:
		return
	player.look_toward(point, 0.3)
	if player.global_position.distance_to(point) > 2.8:
		return
	var ordered: bool = session.clock < _swing_ordered_until
	if (ordered or session.clock >= _swing_at) and session.request_attack(player.role):
		_swing_ordered_until = -1.0
		# Без приказа и метки слепая бьёт неуверенно: наводка глухой ускоряет бой.
		var marked: bool = session.markers.is_active(Types.MarkerKind.COMBAT)
		_swing_at = session.clock + (session.rng.randf_range(1.3, 2.0) if marked else session.rng.randf_range(2.8, 4.0))


## Глухая видит трещину и говорит слепой, с какой стороны заходить. true — сама ищет место, откуда видно.
func _call_side(hunter: Hunter) -> bool:
	if not hunter.is_open() or session.is_dark():
		return false
	var view: Vector3 = hunter.global_position - player.global_position
	view.y = 0.0
	view = view.normalized()
	var weak: Vector3 = hunter.weak_direction()
	if weak.dot(view) < -0.6:
		# Трещина смотрит на саму глухую: такой команды нет, обходит монстра.
		var spot: Vector3 = hunter.global_position + weak.rotated(Vector3.UP, PI * 0.5) * 5.0
		if session.level.is_walkable(spot):
			_walk(spot, false)
			return true
	if session.clock >= _side_at:
		_side_at = session.clock + 0.8
		var side: float = weak.dot(view.cross(Vector3.UP))
		var command: Types.Command = Types.Command.BEHIND
		if absf(side) > 0.6:
			command = Types.Command.RIGHT if side > 0.0 else Types.Command.LEFT
		session.request_command(player.role, command)
	return false


## Идёт вокруг монстра, а не сквозь него.
func _orbit(center: Vector3, spot: Vector3) -> void:
	var from: Vector3 = player.global_position - center
	var to: Vector3 = spot - center
	var angle: float = from.signed_angle_to(to, Vector3.UP)
	var next: Vector3 = center + from.normalized().rotated(Vector3.UP, clampf(angle, -0.6, 0.6)) * 2.0
	if not session.level.is_walkable(next):
		next = spot
	var offset: Vector3 = next - player.global_position
	offset.y = 0.0
	if offset.length() > 0.2:
		_steer(offset.normalized())


## Стороны считаются так, как их видит глухая.
func _ordered_side() -> Vector3:
	var deaf: Player = session.players[Types.Role.DEAF]
	var view: Vector3 = session.hunter.global_position - deaf.global_position
	view.y = 0.0
	view = view.normalized()
	match _order:
		Types.Command.LEFT:
			return view.rotated(Vector3.UP, PI * 0.5)
		Types.Command.RIGHT:
			return view.rotated(Vector3.UP, -PI * 0.5)
	return view


func _on_command(command: Types.Command) -> void:
	if command == Types.Command.TRACK and player.role == Types.Role.MUTE:
		_known = session.last_track
	if player.role != Types.Role.BLIND:
		return
	match command:
		Types.Command.TRACK:
			return
		Types.Command.ATTACK:
			_swing_ordered_until = session.clock + 1.5
		Types.Command.DODGE:
			var threat: Monster = session.nearest_monster(player.global_position)
			session.request_dodge(player.role, threat.escape_direction(player) if threat != null else -player.forward())
		_:
			_order = command
			_command_until = session.clock + 4.0


## Вдох слышит только слепая. Она кричит, немая машет, глухая видит — цепочка.
func _on_inhale(_id: int, _seconds: float) -> void:
	if player.role != Types.Role.BLIND or not is_inside_tree() \
			or player.global_position.distance_to(session.hunter.global_position) > Silhouette.HEARING:
		return
	await _pause(session.rng.randf_range(0.2, 0.5))
	session.request_shout(player.role, Types.Shout.DANGER)


func _on_shout(shout: Types.Shout) -> void:
	if player.role != Types.Role.MUTE or not is_inside_tree():
		return
	match shout:
		Types.Shout.DANGER:
			_warned_until = session.clock + WARNING_SECONDS
			await _pause(session.rng.randf_range(0.25, 0.5))
			session.request_gesture(player.role, Types.Gesture.DANGER)
		Types.Shout.HEAR:
			for monster: Monster in session.monsters():
				if monster.is_sensed_by(Types.Role.BLIND):
					_known = monster.global_position
		Types.Shout.COME:
			_summoned_until = session.clock + 5.0
		Types.Shout.WHERE:
			session.request_route_marker(player.role, session.level.nearest_walkable(
					_agent.waypoint(session.players[Types.Role.BLIND].global_position, objective(), session.clock)))


func _pause(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout


## Немая слышит монстра рядом и без подсказок.
func _listen() -> void:
	for monster: Monster in session.monsters():
		if not monster.quiet and player.global_position.distance_to(monster.global_position) < 16.0:
			_known = monster.global_position
			return


## Глухая видит следы и говорит немой, куда они ведут.
func _call_tracks() -> void:
	if human == Types.Role.DEAF or session.clock < _track_at or session.last_track == Vector3.INF \
			or session.match_state.phase != Types.Phase.HUNT or _enemy_near():
		return
	_track_at = session.clock + 5.0
	session.request_command(player.role, Types.Command.TRACK)


func _retreat(from: Vector3) -> void:
	var away: Vector3 = (player.global_position - from).normalized()
	for angle: float in [0.0, 0.8, -0.8, 1.6, -1.6]:
		var direction: Vector3 = away.rotated(Vector3.UP, angle)
		if session.level.has_line(player.global_position, player.global_position + direction * 1.5, 0.4):
			_steer(direction)
			return


func _travel() -> void:
	if session.has_loot():
		_go_to_loot()
		return
	var leader: bool = player.role == Types.Role.MUTE and human != Types.Role.MUTE
	if leader:
		_lead()
	elif _order_point != Vector3.INF and session.clock < _order_until:
		_walk(_order_point)
	elif not _holding:
		_follow(human if human != Types.Role.NONE else Types.Role.MUTE)


func _go_to_loot() -> void:
	var distance: float = player.global_position.distance_to(session.loot_position)
	if distance > 1.8:
		_walk(session.loot_position)
	# В толпе соседи толкают: отсчёт сбрасывается, только если отошла совсем.
	if distance > Session.PICKUP_DISTANCE:
		_loot_since = -1.0
		return
	if _loot_since < 0.0:
		_loot_since = session.clock
	# Сначала право подобрать — у человека.
	var patience: float = 1.0 if human == Types.Role.NONE else 8.0
	if session.clock - _loot_since > patience:
		session.request_pickup(player.role)


func _follow(role: Types.Role) -> void:
	var target: Player = session.players[role]
	var spot: Vector3 = target.global_position + target.right() * _follow_offset.x \
			- target.forward() * _follow_offset.z
	if not session.level.has_line(target.global_position, spot, 0.4):
		spot = target.global_position
	if session.match_state.phase == Types.Phase.EVACUATION \
			and session.level.room_at(target.global_position) == LevelInfo.AIRLOCK:
		spot = session.level.room_center(LevelInfo.AIRLOCK) + _follow_offset
	if player.global_position.distance_to(spot) > 1.2:
		_walk(spot)


func _lead() -> void:
	if session.clock < _summoned_until:
		_walk(session.players[Types.Role.BLIND].global_position)
		return
	var goal: Vector3 = objective()
	var slowest: Player = null
	var farthest: float = 0.0
	for role: Types.Role in session.players:
		if role == player.role or (human != Types.Role.NONE and role != human):
			continue
		var distance: float = player.global_position.distance_to(session.players[role].global_position)
		if distance > farthest:
			farthest = distance
			slowest = session.players[role]
	if farthest > 14.0:
		_walk(slowest.global_position)
		return
	# Ждём только отставших: ушедшего вперёд к цели надо догонять.
	var behind: bool = slowest != null \
			and slowest.global_position.distance_to(goal) > player.global_position.distance_to(goal)
	if farthest > 6.5 and behind:
		player.look_toward(slowest.global_position, 0.15)
		if session.clock >= _gesture_at:
			_gesture_at = session.clock + 4.0
			session.request_gesture(player.role, Types.Gesture.FOLLOW)
		if human == Types.Role.BLIND and session.clock >= _marker_at:
			_marker_at = session.clock + 22.0
			session.request_route_marker(player.role, player.global_position)
		return
	if player.global_position.distance_to(goal) > 1.5:
		_walk(goal)
		if session.clock >= _gesture_at:
			_gesture_at = session.clock + 6.0
			session.request_gesture(player.role, Types.Gesture.FORWARD)


## Куда команде идти дальше: к монстру, к предмету или к выходу.
func objective() -> Vector3:
	match session.match_state.phase:
		Types.Phase.LOOT:
			return session.loot_position
		Types.Phase.EVACUATION:
			return session.level.room_center(LevelInfo.AIRLOCK)
	if session.brute() != null:
		return TrapService.lever(plan_trap())
	if _known != Vector3.INF and player.global_position.distance_to(_known) < 2.5:
		_known = Vector3.INF
	if _known != Vector3.INF:
		return _known
	# Никто не подсказал: обходит залы по очереди.
	var rooms: Array[StringName] = [LevelInfo.ISOLATOR, LevelInfo.CANTEEN, LevelInfo.REACTOR, LevelInfo.HUB, LevelInfo.STORAGE, LevelInfo.ARCHIVE]
	var goal: Vector3 = session.level.room_center(rooms[_search % rooms.size()])
	if player.global_position.distance_to(goal) < 3.0:
		_search += 1
	return goal


func _walk(point: Vector3, turn: bool = true) -> void:
	var direction: Vector3 = _agent.direction(player.global_position, point, session.clock)
	if direction == Vector3.ZERO:
		return
	if turn:
		player.look_toward(player.global_position + direction, 0.15)
	_steer(direction)


func _steer(direction: Vector3) -> void:
	player.wish = Vector2(direction.dot(player.right()), direction.dot(player.forward()))


func _speak() -> void:
	if session.clock < _speak_at or human == Types.Role.DEAF:
		return
	var blind: Player = session.players[Types.Role.BLIND]
	var hunter: Hunter = session.hunter
	var sees_enemy: bool = hunter != null and hunter.is_alive() and hunter.is_fighting() \
			and session.level.has_line(player.global_position, hunter.global_position)
	if sees_enemy:
		_guide_attack(blind, hunter)
		return
	if human != Types.Role.BLIND:
		return
	var small: Monster = session.nearest_monster(blind.global_position)
	if small is Critter and small.global_position.distance_to(blind.global_position) < 7.0 \
			and session.level.has_line(player.global_position, small.global_position):
		_guide_to_critter(blind, small as Critter)
		return
	if small is Brute and small.global_position.distance_to(blind.global_position) < 11.0:
		_guide_from_brute(blind, small as Brute)
		return
	var guide: Player = session.players[Types.Role.MUTE]
	var goal: Vector3 = session.loot_position if session.has_loot() else guide.global_position
	if session.has_loot() and blind.global_position.distance_to(goal) < Session.PICKUP_DISTANCE:
		_say("Добыча у ног. Жми E!", 3.0)
	elif blind.global_position.distance_to(goal) > 2.5:
		var step: Vector3 = _agent.waypoint(blind.global_position, goal, session.clock)
		EventBus.bot_pointed.emit(step)
		_say("Иди %s." % relative_name(blind, step), 1.4)
	elif not session.has_loot():
		_say("Стой, мы рядом.", 3.0)


func _guide_to_critter(blind: Player, critter: Critter) -> void:
	EventBus.bot_pointed.emit(critter.global_position)
	var title: String = "Невидимка" if critter.unseen else "Мелкий"
	var side: String = relative_name(blind, critter.global_position)
	if side != "прямо":
		_say("%s %s!" % [title, {"направо": "справа", "налево": "слева", "назад": "сзади"}[side]], 0.8)
	elif critter.global_position.distance_to(blind.global_position) > 2.6:
		_say("%s прямо!" % title, 0.8)
	else:
		_say("Перед тобой! БЕЙ!", 0.7)


## От Завхоза слепую уводят, а замороженного велят бить.
func _guide_from_brute(blind: Player, brute: Brute) -> void:
	var side: String = {"прямо": "впереди", "направо": "справа", "налево": "слева", "назад": "сзади"}[relative_name(blind, brute.global_position)]
	var trap: int = session.traps.nearest(Types.Role.BLIND)
	if brute.is_frozen():
		EventBus.bot_pointed.emit(brute.global_position)
		_say("Он замёрз, он %s! БЕЙ!" % side, 0.8)
	elif trap >= 0 and session.traps.is_ready(trap):
		_say("Дёргай рычаг! Жми E!" if session.traps.holds(trap, brute.global_position) else "Ты у рычага. Жди...", 0.7)
	else:
		var step: Vector3 = _agent.waypoint(blind.global_position, TrapService.lever(plan_trap()), session.clock)
		EventBus.bot_pointed.emit(step)
		_say("Завхоз %s! Иди %s!" % [side, relative_name(blind, step)], 1.0)


## Ведёт слепую в бою: к слабому месту, когда монстр открыт, иначе прямо к нему.
func _guide_attack(blind: Player, hunter: Hunter) -> void:
	var point: Vector3 = hunter.global_position
	var open: bool = hunter.is_distracted() or hunter.state == Hunter.State.STAGGER or hunter.target != Types.Role.BLIND
	if session.is_dark():
		EventBus.bot_pointed.emit(point)
		_say("Темно! Бей ты, свет вернётся!", 1.3)
		return
	open = open and hunter.is_open()
	if open and not hunter.is_weak_from(blind.global_position) \
			and session.level.is_walkable(point + hunter.weak_direction() * 2.0):
		var spot: Vector3 = point + hunter.weak_direction() * 2.0
		EventBus.bot_pointed.emit(spot)
		_say("Трещина! Обойди %s!" % {"прямо": "вперёд", "направо": "справа", "налево": "слева", "назад": "сзади"}[relative_name(blind, spot)], 0.9)
		return
	EventBus.bot_pointed.emit(point)
	var side: String = relative_name(blind, point)
	var distance: float = blind.global_position.distance_to(point)
	if side != "прямо":
		_say("Он %s! Повернись!" % {"направо": "справа", "налево": "слева", "назад": "сзади"}[side], 0.9)
	elif distance > 2.8:
		_say("Он прямо, %d шага!" % roundi(distance / 0.9), 0.9)
	elif hunter.is_open() and hunter.is_weak_from(blind.global_position):
		_say("Трещина прямо перед тобой! БЕЙ!", 0.8)
	else:
		_say("Бей!", 0.9)


func _say(text: String, pause: float) -> void:
	_speak_at = session.clock + pause
	EventBus.bot_spoke.emit(player.role, text)


static func relative_name(viewer: Player, point: Vector3) -> String:
	var offset: Vector3 = point - viewer.global_position
	var angle: float = atan2(offset.dot(viewer.right()), offset.dot(viewer.forward()))
	return RELATIVE_NAMES[posmod(roundi(angle / (PI * 0.5)), 4)]


## Слепая уклоняется по слуху, остальные — только если до них дошло предупреждение.
func _on_windup(_id: int, _target: Types.Role, duration: float) -> void:
	if not is_inside_tree() or not session.hunter.threatens(player.role):
		return
	var warned: bool = player.role == Types.Role.BLIND or session.clock < _warned_until
	if session.rng.randf() < (DODGE_WARNED if warned else DODGE_SURPRISED):
		var window: float = session.stats.get_value(player.role, &"dodge_window")
		_dodge_at = session.clock + duration - window * 0.5


func _on_gesture(gesture: Types.Gesture) -> void:
	if gesture == Types.Gesture.DANGER:
		if player.role == Types.Role.DEAF and is_inside_tree() \
				and session.level.has_line(player.global_position, session.players[Types.Role.MUTE].global_position):
			_warned_until = session.clock + WARNING_SECONDS
		return
	if human != Types.Role.MUTE or not is_inside_tree():
		return
	var mute: Player = session.players[Types.Role.MUTE]
	_order_point = Vector3.INF
	match gesture:
		Types.Gesture.STOP:
			_holding = true
		Types.Gesture.FOLLOW:
			_holding = false
		_:
			var direction: Vector3 = {
				Types.Gesture.FORWARD: mute.forward(), Types.Gesture.BACK: -mute.forward(),
				Types.Gesture.LEFT: -mute.right(), Types.Gesture.RIGHT: mute.right(),
			}[gesture]
			_order_point = mute.global_position
			for step: int in range(1, 9):
				if session.level.has_line(mute.global_position, mute.global_position + direction * step, 0.4):
					_order_point = mute.global_position + direction * step
			_order_until = session.clock + 6.0


func _on_phase_changed(_from: Types.Phase, to: Types.Phase) -> void:
	_holding = false
	_loot_since = -1.0
	_vote_at = -1.0
	_dodge_at = INF


## Боты ждут голоса человека, и один из них его поддерживает: решает игрок.
func _vote() -> void:
	if session.votes.has_voted(player.role):
		return
	if human != Types.Role.NONE and not session.votes.has_voted(human):
		return
	if _vote_at < 0.0:
		_vote_at = session.clock + session.rng.randf_range(0.6, 1.8)
	if session.clock < _vote_at:
		return
	var choice: Types.Role = _weakest_role()
	if human != Types.Role.NONE and _is_first_bot():
		choice = session.votes.choice_of(human)
	session.request_vote(player.role, choice)


## Напарники голосуют за разное, поэтому финал решает человек. Без человека — как карта ляжет.
func _choose_ending() -> void:
	if session.final_vote.has_voted(player.role) or human != Types.Role.NONE and not session.final_vote.has_voted(human):
		return
	if _vote_at < 0.0:
		_vote_at = session.clock + session.rng.randf_range(0.8, 2.2)
	if session.clock < _vote_at:
		return
	var restore: bool = _is_first_bot() if human != Types.Role.NONE else session.rng.randf() < 0.5
	session.request_ending(player.role, Types.Ending.RESTORE if restore else Types.Ending.SAVE)


func _is_first_bot() -> bool:
	for role: Types.Role in Types.PLAYABLE_ROLES:
		if role != human:
			return role == player.role
	return false


## Бот просит улучшение тому, у кого их меньше; при равенстве выбирает случайно.
func _weakest_role() -> Types.Role:
	var fewest: int = 1000
	var options: Array[Types.Role] = []
	for role: Types.Role in Types.PLAYABLE_ROLES:
		var level: int = session.stats.get_level(role)
		if level < fewest:
			fewest = level
			options.clear()
		if level == fewest:
			options.append(role)
	return options[session.rng.randi_range(0, options.size() - 1)]


func _answer_notes() -> void:
	if player.role == Types.Role.DEAF:
		if human != Types.Role.NONE and not _asked and session.clock > 12.0:
			_asked = true
			session.request_note(player.role, human, "Я ничего не слышу. Что вокруг?")
		return
	var note: NoteService.Note = session.notes.pending_for(player.role)
	if note == null:
		return
	if note.id != _note_id:
		_note_id = note.id
		_note_at = session.clock + 3.0
	if session.clock < _note_at:
		return
	var text: String = "Слышу рык рядом!"
	var threat: Monster = session.nearest_monster(player.global_position)
	if threat == null:
		text = "Тихо. Монстров нет."
	elif player.global_position.distance_to(threat.global_position) > 16.0:
		text = "Пока тихо."
	if player.role == Types.Role.MUTE:
		var room: StringName = session.level.room_at(player.global_position)
		text += " Мы тут: %s." % LevelInfo.ROOM_NAMES.get(room, "коридор").to_lower()
	session.request_reply(player.role, note.id, text)
