class_name Lure
extends RefCounted
## Заводная игрушка немой: монстр идёт на шум и отворачивается от отряда.

const THROW_DISTANCE: float = 12.0
## После удара монстр ещё миг не понимает, что происходит.
const DISTURB_SECONDS: float = 1.2

var position: Vector3
var _session: Session
var _until: float = -1.0
var _ready_at: float = 0.0


func _init(session: Session) -> void:
	_session = session


func is_active() -> bool:
	return _session.clock < _until


func attracts(point: Vector3) -> bool:
	return is_active() and point.distance_to(position) <= _session.stats.get_value(Types.Role.MUTE, &"lure_hearing")


func cooldown_left() -> float:
	return maxf(0.0, _ready_at - _session.clock)


func disturb() -> void:
	_until = minf(_until, _session.clock + DISTURB_SECONDS)


func throw(role: Types.Role, point: Vector3) -> bool:
	var from: Vector3 = _session.players[role].global_position
	if role != Types.Role.MUTE or cooldown_left() > 0.0 or from.distance_to(point) > THROW_DISTANCE + 0.5 \
			or not _session.level.has_line(from if not _session.players[role].climber.is_up() else _session.players[role].climber.footing, point):
		return false
	position = Vector3(point.x, 0.0, point.z)
	var duration: float = _session.stats.get_value(role, &"lure_duration")
	_until = _session.clock + duration
	_ready_at = _session.clock + _session.stats.get_value(role, &"lure_cooldown")
	EventBus.lure_thrown.emit(position, duration)
	return true
