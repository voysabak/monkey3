class_name VoteService
extends RefCounted
## Голосование: нужны все три голоса, побеждают два одинаковых. Ничья 1-1-1 решается жребием.
## Голосовать за себя можно.

signal decided(winner: Types.Role)

var active: bool = false
## Победителя выбрал жребий, а не голоса.
var by_lot: bool = false
var _rng: RandomNumberGenerator
var _votes: Dictionary[Types.Role, Types.Role] = {}


func _init(rng: RandomNumberGenerator) -> void:
	_rng = rng


func start() -> void:
	active = true
	by_lot = false
	_votes.clear()


func has_voted(role: Types.Role) -> bool:
	return _votes.has(role)


func choice_of(role: Types.Role) -> Types.Role:
	return _votes.get(role, Types.Role.NONE)


func cast(role: Types.Role, choice: Types.Role) -> bool:
	if not active or _votes.has(role) or role == Types.Role.NONE or choice == Types.Role.NONE:
		return false
	_votes[role] = choice
	var voted: Array[Types.Role] = []
	voted.assign(_votes.keys())
	EventBus.vote_updated.emit(voted)
	if _votes.size() == Types.PLAYABLE_ROLES.size():
		_finish_round()
	return true


func _finish_round() -> void:
	var winner := Types.Role.NONE
	for candidate: Types.Role in Types.PLAYABLE_ROLES:
		if _votes.values().count(candidate) >= 2:
			winner = candidate
	by_lot = winner == Types.Role.NONE
	if by_lot:
		winner = Types.PLAYABLE_ROLES[_rng.randi_range(0, Types.PLAYABLE_ROLES.size() - 1)]
	_votes.clear()
	active = false
	EventBus.vote_finished.emit(winner)
	decided.emit(winner)
