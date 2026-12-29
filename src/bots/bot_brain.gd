class_name BotBrain
extends Node
## Напарник для игры без друзей. Действует через те же request_*, что и человек.
## Немая ведёт к цели, глухая подсказывает слепой, слепая дерётся.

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
var _vote_round: int = 0
var _order: Types.Command = Types.Command.ATTACK
var _command_until: float = -1.0
var _swing_ordered_until: float = -1.0
var _lure_at: float = 0.0
var _ability_at: float = 0.0
var _last_track: Vector3 = Vector3.INF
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
	EventBus.track_left.connect(_on_track)


func _physics_process(_delta: float) -> void:
	player.wish = Vector2.ZERO
	if not session.is_running():
		return
	_answer_notes()
	if session.match_state.phase == Types.Phase.VOTING:
		_vote()
		return
	if session.clock >= _dodge_at:
		_dodge_at = INF
		if session.hunter != null:
			session.request_dodge(player.role, session.hunter.escape_direction(player))
	if _enemy_near():
		if _fight_since < 0.0:
			_fight_since = session.clock
			_swing_at = session.clock + 1.5
		_fight()
	else:
		_fight_since = -1.0
		_travel()
	if player.role == Types.Role.DEAF:
		_speak()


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
	elif human != Types.Role.DEAF and (hunter.is_distracted() or hunter.state == Hunter.State.STAGGER):
		# Глухая-напарница подсказала слабое место.
		spot = point + hunter.weak_direction() * 2.0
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
	if player.role != Types.Role.BLIND:
		return
	match command:
		Types.Command.ATTACK:
			_swing_ordered_until = session.clock + 1.5
		Types.Command.DODGE:
			session.request_dodge(player.role, session.hunter.escape_direction(player) if session.hunter != null else -player.forward())
		_:
			_order = command
			_command_until = session.clock + 4.0


func _on_track(point: Vector3, _direction: Vector3, _age: float) -> void:
	_last_track = point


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
		_loot_since = -1.0
		_walk(session.loot_position)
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


## Куда команде идти дальше: по следам монстра, к предмету или к выходу.
func objective() -> Vector3:
	match session.match_state.phase:
		Types.Phase.LOOT:
			return session.loot_position
		Types.Phase.EVACUATION:
			return session.level.room_center(LevelInfo.AIRLOCK)
	return _last_track if _last_track != Vector3.INF else session.level.room_center(LevelInfo.ISOLATOR)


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


## Ведёт слепую в бою: к слабому месту, когда монстр открыт, иначе прямо к нему.
func _guide_attack(blind: Player, hunter: Hunter) -> void:
	var point: Vector3 = hunter.global_position
	var open: bool = hunter.is_distracted() or hunter.state == Hunter.State.STAGGER or hunter.target != Types.Role.BLIND
	if session.is_dark():
		EventBus.bot_pointed.emit(point)
		_say("Темно! Бей ты, свет вернётся!", 1.3)
		return
	if open and not hunter.is_weak_from(blind.global_position) \
			and session.level.is_walkable(point + hunter.weak_direction() * 2.0):
		var spot: Vector3 = point + hunter.weak_direction() * 2.0
		EventBus.bot_pointed.emit(spot)
		_say("Он открыт! Обойди %s!" % {"прямо": "вперёд", "направо": "справа", "налево": "слева", "назад": "сзади"}[relative_name(blind, spot)], 0.9)
		return
	EventBus.bot_pointed.emit(point)
	var side: String = relative_name(blind, point)
	var distance: float = blind.global_position.distance_to(point)
	if side != "прямо":
		_say("Он %s! Повернись!" % {"направо": "справа", "налево": "слева", "назад": "сзади"}[side], 0.9)
	elif distance > 2.8:
		_say("Он прямо, %d шага!" % roundi(distance / 0.9), 0.9)
	elif hunter.is_weak_from(blind.global_position):
		_say("Слабое место! БЕЙ!", 0.8)
	else:
		_say("Бей!", 0.9)


func _say(text: String, pause: float) -> void:
	_speak_at = session.clock + pause
	EventBus.bot_spoke.emit(player.role, text)


static func relative_name(viewer: Player, point: Vector3) -> String:
	var offset: Vector3 = point - viewer.global_position
	var angle: float = atan2(offset.dot(viewer.right()), offset.dot(viewer.forward()))
	return RELATIVE_NAMES[posmod(roundi(angle / (PI * 0.5)), 4)]


func _on_windup(_id: int, _target: Types.Role, duration: float) -> void:
	if not is_inside_tree():
		return
	var threatened: bool = session.hunter.threatens(player.role)
	if player.role == Types.Role.DEAF and session.hunter.threatens(Types.Role.BLIND) and human != Types.Role.DEAF:
		# На реакцию человека закладывается 0,2 с сверх окна доджа.
		var window: float = session.stats.get_value(Types.Role.BLIND, &"dodge_window")
		_say_dodge(duration - window - 0.2)
	if not threatened:
		return
	var chance: float = 0.6
	if player.role == Types.Role.BLIND and human == Types.Role.DEAF:
		# За слепую отвечает команда человека: сама она почти не успевает.
		chance = 0.15
	if session.rng.randf() < chance:
		var window: float = session.stats.get_value(player.role, &"dodge_window")
		_dodge_at = session.clock + duration - window * 0.5


func _say_dodge(delay: float) -> void:
	_speak_at = session.clock + delay + 1.0
	EventBus.bot_spoke.emit(player.role, "Замах! Готовься…")
	await get_tree().create_timer(delay, false, true).timeout
	if session.hunter != null and session.hunter.state == Hunter.State.WINDUP:
		EventBus.bot_spoke.emit(player.role, "ДОДЖ!")


func _on_gesture(gesture: Types.Gesture) -> void:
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
	_vote_round = 0
	_dodge_at = INF


## Боты ждут голоса человека, и один из них его поддерживает: решает игрок.
func _vote() -> void:
	if session.votes.has_voted(player.role):
		return
	if human != Types.Role.NONE and not session.votes.has_voted(human):
		_vote_round = 0
		return
	if _vote_round != session.votes.round_number:
		_vote_round = session.votes.round_number
		_vote_at = session.clock + session.rng.randf_range(0.6, 1.8)
	if session.clock < _vote_at:
		return
	var choice: Types.Role = _weakest_role()
	if human != Types.Role.NONE and _is_first_bot():
		choice = session.votes.choice_of(human)
	elif human == Types.Role.NONE and _vote_round > 1:
		choice = Types.Role.BLIND
	session.request_vote(player.role, choice)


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
	var hunter: Hunter = session.hunter
	if hunter == null or not hunter.is_alive():
		text = "Тихо. Монстра нет."
	elif player.global_position.distance_to(hunter.global_position) > 16.0:
		text = "Пока тихо."
	if player.role == Types.Role.MUTE:
		var room: StringName = session.level.room_at(player.global_position)
		text += " Мы тут: %s." % LevelInfo.ROOM_NAMES.get(room, "коридор").to_lower()
	session.request_reply(player.role, note.id, text)
