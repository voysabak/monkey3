class_name PathAgent
extends RefCounted
## Куда шагнуть, чтобы дойти до точки, не задевая стены.

const REPATH_SECONDS: float = 0.3

var _level: LevelInfo
var _radius: float
var _path: Array[Vector3] = []
var _next_update: float = 0.0
var _goal: Vector3 = Vector3.INF


func _init(level: LevelInfo, radius: float) -> void:
	_level = level
	_radius = radius


## Единичное направление по полу или ноль, если уже на месте.
func direction(from: Vector3, to: Vector3, clock: float) -> Vector3:
	return _flat(waypoint(from, to, clock) - from)


func waypoint(from: Vector3, to: Vector3, clock: float) -> Vector3:
	if clock >= _next_update or _goal.distance_to(to) > 2.0:
		_path = _level.find_path(from, to)
		_goal = to
		_next_update = clock + REPATH_SECONDS
	for index: int in range(_path.size() - 1, -1, -1):
		if _level.has_line(from, _path[index], _radius):
			return _path[index]
	return _path[0] if not _path.is_empty() else from


static func _flat(offset: Vector3) -> Vector3:
	offset.y = 0.0
	return offset.normalized() if offset.length() > 0.15 else Vector3.ZERO
