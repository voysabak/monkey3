class_name TrapService
extends RefCounted
## Ловушки лаборатории: рычаг, полосатый круг на полу и перезарядка. Решает хост.

const REACH: float = 2.2

var _session: Session
var _ready_at: Array[float] = []
var _fires_at: Array[float] = []
var _by: Array[Types.Role] = []


func _init(session: Session) -> void:
	_session = session
	for index: int in LevelInfo.TRAPS.size():
		_ready_at.append(0.0)
		_fires_at.append(INF)
		_by.append(Types.Role.NONE)


static func info(index: int) -> TrapBalance:
	return load("res://data/traps/%s.tres" % LevelInfo.TRAPS[index][0]) as TrapBalance


static func center(index: int) -> Vector3:
	return LevelInfo.to_world(LevelInfo.TRAPS[index][1] as Vector2i)


static func lever(index: int) -> Vector3:
	return LevelInfo.to_world(LevelInfo.TRAPS[index][2] as Vector2i)


func is_ready(index: int) -> bool:
	return _session.clock >= _ready_at[index]


func cooldown_left(index: int) -> float:
	return maxf(0.0, _ready_at[index] - _session.clock)


## Рычаг под лапой или -1.
func nearest(role: Types.Role) -> int:
	for index: int in LevelInfo.TRAPS.size():
		if _session.players[role].global_position.distance_to(lever(index)) < REACH:
			return index
	return -1


func pull(role: Types.Role) -> bool:
	var index: int = nearest(role)
	if index < 0 or not is_ready(index) or _session.players[role].climber.is_up() or _session.players[role].is_down():
		return false
	_ready_at[index] = _session.clock + info(index).recharge
	_fires_at[index] = _session.clock + info(index).delay
	_by[index] = role
	EventBus.trap_pulled.emit(index, role)
	return true


func holds(index: int, point: Vector3) -> bool:
	return point.distance_to(center(index)) < info(index).radius


func update() -> void:
	for index: int in LevelInfo.TRAPS.size():
		if _session.clock >= _fires_at[index]:
			_fires_at[index] = INF
			_fire(index)


func _fire(index: int) -> void:
	var data: TrapBalance = info(index)
	EventBus.trap_fired.emit(index)
	for monster: Monster in _session.monsters():
		if holds(index, monster.global_position):
			monster.trapped(data.id, data.damage, data.stun, _by[index])
	for player: Player in _session.players.values():
		# Свои тоже попадаются: обидно, но не больно.
		if holds(index, player.global_position) and not player.airborne and not player.climber.is_up():
			if data.knock > 0.0:
				var away: Vector3 = player.global_position - center(index)
				player.knock((away.normalized() if away.length() > 0.1 else player.right()) * data.knock, 4.0)
			else:
				player.slime(data.stun * 0.5, 0.4)
