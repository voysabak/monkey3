class_name MatchState
extends RefCounted
## Фазы матча, здоровье отряда, время, условия победы и поражения.

var rules: MatchBalance = load("res://data/match.tres") as MatchBalance
var phase: Types.Phase = Types.Phase.LOBBY
var team_health: int
var time_left: float
## Сколько охот позади.
var kills: int = 0
var stages: Array[StringName] = []
var escorts: Array[int] = []
var victory: bool = false
var end_reason: StringName = &""
var ending: Types.Ending = Types.Ending.NONE
var _session: Session


func _init(session: Session) -> void:
	_session = session
	team_health = rules.team_health
	time_left = rules.time_limit
	stages = rules.stages.duplicate()
	escorts = rules.escorts.duplicate()
	EventBus.enemy_died.connect(func(_id: int, point: Vector3) -> void:
		if stage() == &"boss":
			_finish_hunt(point))
	EventBus.swarm_cleared.connect(func(point: Vector3) -> void:
		if stage() != &"boss":
			_finish_hunt(point))
	session.votes.decided.connect(_on_vote_decided)
	session.final_vote.decided.connect(_on_ending_decided)


func start() -> void:
	_begin_hunt()


func stage() -> StringName:
	return stages[mini(kills, stages.size() - 1)]


func _begin_hunt() -> void:
	_set_phase(Types.Phase.HUNT)
	_session.armory.restock()
	if stage() == &"swarm":
		_session.spawn_swarm(rules.swarm)
	elif stage() == &"brute":
		_session.spawn_brute()
	else:
		_session.spawn_hunter(1 if stages.count(&"boss") == 1 else kills + 1)
	_session.spawn_escort(escorts[mini(kills, escorts.size() - 1)])


func is_running() -> bool:
	return phase not in [Types.Phase.LOBBY, Types.Phase.RESULT]


func damage_team(amount: int) -> void:
	if not is_running():
		return
	team_health = maxi(0, team_health - amount)
	EventBus.team_health_changed.emit(team_health, rules.team_health)
	if team_health == 0:
		_finish(false, &"health")


func heal_team(amount: int) -> void:
	if is_running():
		team_health = mini(rules.team_health, team_health + amount)
		EventBus.team_health_changed.emit(team_health, rules.team_health)


func loot_taken() -> void:
	if phase == Types.Phase.LOOT:
		_session.votes.start()
		_set_phase(Types.Phase.VOTING)


func update(delta: float) -> void:
	# У разлома думают сколько нужно: часы стоят.
	if not is_running() or phase == Types.Phase.CHOICE:
		return
	time_left = maxf(0.0, time_left - delta)
	if time_left <= 0.0:
		_finish(false, &"time")
	elif phase == Types.Phase.EVACUATION and players_in_airlock() == _session.players.size():
		_session.final_vote.start()
		_set_phase(Types.Phase.CHOICE)


func players_in_airlock() -> int:
	var count: int = 0
	for player: Player in _session.players.values():
		if _session.level.room_at(player.global_position) == LevelInfo.AIRLOCK:
			count += 1
	return count


func _finish_hunt(point: Vector3) -> void:
	if phase != Types.Phase.HUNT:
		return
	kills += 1
	_session.scatter()
	_set_phase(Types.Phase.LOOT)
	_session.spawn_loot(kills, point)


func _on_vote_decided(winner: Types.Role) -> void:
	if phase != Types.Phase.VOTING:
		return
	_session.stats.apply_upgrade(winner)
	if kills >= stages.size():
		_set_phase(Types.Phase.EVACUATION)
	else:
		_begin_hunt()


func _on_ending_decided(choice: Types.Ending) -> void:
	if phase != Types.Phase.CHOICE:
		return
	ending = choice
	_finish(true, &"restored" if choice == Types.Ending.RESTORE else &"saved")


func _finish(won: bool, reason: StringName) -> void:
	victory = won
	end_reason = reason
	_set_phase(Types.Phase.RESULT)
	EventBus.match_ended.emit(won, reason)


func _set_phase(next: Types.Phase) -> void:
	var previous: Types.Phase = phase
	phase = next
	EventBus.phase_changed.emit(previous, next)
