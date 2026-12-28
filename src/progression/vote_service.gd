class_name VoteService
extends RefCounted
## Голосование: нужны все три голоса, побеждают два одинаковых, иначе заново.

signal decided(winner: Types.Role)

var active: bool = false
var round_number: int = 0
var _votes: Dictionary[Types.Role, Types.Role] = {}


func start() -> void:
	active = true
	round_number = 1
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
	_votes.clear()
	if winner == Types.Role.NONE:
		round_number += 1
	else:
		active = false
	EventBus.vote_finished.emit(winner)
	decided.emit(winner)
