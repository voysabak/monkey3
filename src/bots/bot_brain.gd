class_name BotBrain
extends Node
## Напарник для игры без друзей. Действует через те же request_*, что и человек.
## Немая ведёт к цели, глухая подсказывает слепой, слепая дерётся.

const SEARCH_ORDER: Array[StringName] = [
	LevelInfo.ISOLATOR, LevelInfo.STORAGE, LevelInfo.REACTOR, LevelInfo.HUB,
]
const RELATIVE_NAMES: Array[String] = ["прямо", "направо", "назад", "налево"]

var player: Player
var session: Session
## Кого ждать и сопровождать. NONE — матч без человека.
var human: Types.Role = Types.Role.NONE

var _agent: PathAgent
var _search_index: int = 0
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
var _note_id: int = 0
var _note_at: float = 0.0
var _asked: bool = false
var _follow_offset: Vector3


func setup(new_player: Player, human_role: Types.Role) -> void:
	player = new_player
	session = player.session
	human = human_role
	_agent = PathAgent.new(session.level, Player.RADIUS)
	_follow_offset = Vector3(1.4 if player.role == Types.Role.DEAF else -1.4, 0, 1.2)
	EventBus.enemy_windup_started.connect(_on_windup)
	EventBus.gesture_shown.connect(_on_gesture)
	EventBus.phase_changed.connect(_on_phase_changed)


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
			session.request_dodge(player.role, player.global_position - session.hunter.global_position)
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
	var hunter: Hunter = session.hunter
	var point: Vector3 = hunter.global_position
	var distance: float = player.global_position.distance_to(point)
	var visible: bool = session.level.has_line(player.global_position, point)
	if player.role == Types.Role.BLIND:
		if not visible or distance > 2.1:
			_walk(point)
		if visible:
			player.look_toward(point, 0.2)
			if distance < 2.7 and session.clock >= _swing_at and session.request_attack(player.role):
				# Без красной метки слепая бьёт неуверенно: наводка глухой ускоряет бой.
				var marked: bool = session.markers.is_active(Types.MarkerKind.COMBAT)
				_swing_at = session.clock + (session.rng.randf_range(1.2, 1.7) if marked else session.rng.randf_range(2.4, 3.4))
		return
	player.look_toward(point, 0.2)
	if player.role == Types.Role.DEAF and session.clock - _fight_since > 1.0:
		session.request_combat_marker(player.role)
	if player.role == Types.Role.MUTE and _fight_since == session.clock:
		session.request_gesture(player.role, Types.Gesture.STOP)
	if hunter.state == Hunter.State.STAGGER and distance < 6.0:
		if distance > 2.3:
			_walk(point, false)
		else:
			session.request_attack(player.role)
	elif distance < 4.0:
		_retreat(point)
	elif distance > 8.0:
		_walk(point, false)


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
	elif session.match_state.phase == Types.Phase.HUNT:
		_search_index = (_search_index + 1) % SEARCH_ORDER.size()


## Куда команде идти дальше: осмотр комнат, предмет или выход.
func objective() -> Vector3:
	match session.match_state.phase:
		Types.Phase.LOOT:
			return session.loot_position
		Types.Phase.EVACUATION:
			return session.level.room_center(LevelInfo.AIRLOCK)
	return session.level.room_center(SEARCH_ORDER[_search_index])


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
		var side: String = relative_name(blind, hunter.global_position)
		var distance: float = blind.global_position.distance_to(hunter.global_position)
		if side == "прямо" and distance < 2.9:
			_say("Бей!", 1.0)
		elif side == "прямо":
			_say("Цель прямо, метров %d!" % roundi(distance), 1.6)
		else:
			_say("Цель %s!" % {"направо": "справа", "налево": "слева", "назад": "сзади"}[side], 1.2)
		return
	if human != Types.Role.BLIND:
		return
	var guide: Player = session.players[Types.Role.MUTE]
	var goal: Vector3 = session.loot_position if session.has_loot() else guide.global_position
	if session.has_loot() and blind.global_position.distance_to(goal) < Session.PICKUP_DISTANCE:
		_say("Добыча у ног. Подбирай!", 3.0)
	elif blind.global_position.distance_to(goal) > 2.5:
		var step: Vector3 = _agent.waypoint(blind.global_position, goal, session.clock)
		_say("Иди %s." % relative_name(blind, step), 2.5)


func _say(text: String, pause: float) -> void:
	_speak_at = session.clock + pause
	EventBus.bot_spoke.emit(player.role, text)


static func relative_name(viewer: Player, point: Vector3) -> String:
	var offset: Vector3 = point - viewer.global_position
	var angle: float = atan2(offset.dot(viewer.right()), offset.dot(viewer.forward()))
	return RELATIVE_NAMES[posmod(roundi(angle / (PI * 0.5)), 4)]


func _on_windup(_id: int, target: Types.Role, duration: float) -> void:
	if not is_inside_tree():
		return
	if player.role == Types.Role.DEAF and target == Types.Role.BLIND and human != Types.Role.DEAF:
		# Предупреждение приходит так, чтобы человек успел среагировать.
		_say_dodge(duration * 0.5)
	if target != player.role:
		return
	var chance: float = 0.75 if player.role == Types.Role.BLIND else 0.6
	if session.rng.randf() < chance:
		var window: float = session.stats.get_value(player.role, &"dodge_window")
		_dodge_at = session.clock + duration - window * 0.5


func _say_dodge(delay: float) -> void:
	_speak_at = session.clock + delay + 0.8
	await get_tree().create_timer(delay, false, true).timeout
	if session.hunter != null and session.hunter.state == Hunter.State.WINDUP:
		EventBus.bot_spoke.emit(player.role, "ДОДЖ НАЗАД!")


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
	if to == Types.Phase.HUNT and session.match_state.kills > 0:
		_search_index = 1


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
