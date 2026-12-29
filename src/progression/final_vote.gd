class_name FinalVote
extends RefCounted
## Тайный выбор финала: голосуют все трое, решают два голоса. Ничьей не бывает.
## Наружу видно только, кто уже решил, и общий счёт — но не кто за что.

signal decided(ending: Types.Ending)

var active: bool = false
## Был ли кто-то против. Имени игра не называет.
var unanimous: bool = false
var _votes: Dictionary[Types.Role, Types.Ending] = {}


func start() -> void:
	active = true
	_votes.clear()


func has_voted(role: Types.Role) -> bool:
	return _votes.has(role)


func cast(role: Types.Role, ending: Types.Ending) -> bool:
	if not active or _votes.has(role) or role == Types.Role.NONE or ending == Types.Ending.NONE:
		return false
	_votes[role] = ending
	if _votes.size() == Types.PLAYABLE_ROLES.size():
		active = false
		var restore: int = _votes.values().count(Types.Ending.RESTORE)
		unanimous = restore in [0, Types.PLAYABLE_ROLES.size()]
		decided.emit(Types.Ending.RESTORE if restore >= 2 else Types.Ending.SAVE)
	return true
