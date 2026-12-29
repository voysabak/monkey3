class_name MarkerService
extends RefCounted
## Зелёная метка немой и красная метка глухой. КД считается с момента установки.

const COMBAT_RANGE: float = 25.0
const COMBAT_AIM_DEGREES: float = 15.0
const AUTHORS: Dictionary[Types.MarkerKind, Types.Role] = {
	Types.MarkerKind.ROUTE: Types.Role.MUTE,
	Types.MarkerKind.COMBAT: Types.Role.DEAF,
}

var positions: Dictionary[Types.MarkerKind, Vector3] = {}
## На ком стоит красная метка.
var marked: Monster = null
var _session: Session
var _expires: Dictionary[Types.MarkerKind, float] = {}
var _ready_at: Dictionary[Types.MarkerKind, float] = {}


func _init(session: Session) -> void:
	_session = session


func is_active(kind: Types.MarkerKind) -> bool:
	return positions.has(kind)


func cooldown_left(kind: Types.MarkerKind) -> float:
	return maxf(0.0, _ready_at.get(kind, 0.0) - _session.clock)


func place_route(role: Types.Role, point: Vector3) -> bool:
	if not _session.level.is_walkable(point):
		return false
	return _place(role, Types.MarkerKind.ROUTE, point)


func place_combat(role: Types.Role) -> bool:
	var author: Player = _session.players[role]
	var best: Monster = null
	for monster: Monster in _session.monsters():
		if author.can_see(monster.global_position, COMBAT_RANGE, COMBAT_AIM_DEGREES) and (best == null \
				or author.global_position.distance_to(monster.global_position) < author.global_position.distance_to(best.global_position)):
			best = monster
	if best == null or not _place(role, Types.MarkerKind.COMBAT, best.global_position):
		return false
	marked = best
	return true


func remove(kind: Types.MarkerKind) -> void:
	if positions.erase(kind):
		EventBus.marker_removed.emit(kind)


func update() -> void:
	for kind: Types.MarkerKind in positions.keys():
		if _session.clock >= _expires[kind]:
			remove(kind)
	if not is_active(Types.MarkerKind.COMBAT):
		return
	if not is_instance_valid(marked) or not marked.is_alive():
		marked = null
		remove(Types.MarkerKind.COMBAT)
	elif _session.level.has_line(_session.players[Types.Role.DEAF].global_position, marked.global_position):
		# За углом метка замирает там, где глухая видела монстра последний раз (Q-05).
		positions[Types.MarkerKind.COMBAT] = marked.global_position


func _place(role: Types.Role, kind: Types.MarkerKind, point: Vector3) -> bool:
	if AUTHORS[kind] != role or cooldown_left(kind) > 0.0:
		return false
	var duration: float = _session.stats.get_value(role, &"marker_duration")
	var cooldown: float = _session.stats.get_value(role, &"marker_cooldown")
	positions[kind] = point
	_expires[kind] = _session.clock + duration
	_ready_at[kind] = _session.clock + cooldown
	EventBus.marker_placed.emit(kind, point, duration, cooldown)
	return true
