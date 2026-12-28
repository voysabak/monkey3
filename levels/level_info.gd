class_name LevelInfo
extends RefCounted
## Данные лаборатории: из них строятся стены, пути монстра и карта немой.

const CELL: float = 2.0
const SIZE: Vector2i = Vector2i(30, 26)

const AIRLOCK: StringName = &"airlock"
const HUB: StringName = &"hub"
const STORAGE: StringName = &"storage"
const REACTOR: StringName = &"reactor"
const ISOLATOR: StringName = &"isolator"

const ROOMS: Dictionary[StringName, Rect2i] = {
	AIRLOCK: Rect2i(12, 20, 6, 5),
	HUB: Rect2i(11, 11, 8, 6),
	STORAGE: Rect2i(1, 11, 6, 7),
	REACTOR: Rect2i(23, 10, 6, 8),
	ISOLATOR: Rect2i(11, 1, 8, 6),
}
const ROOM_NAMES: Dictionary[StringName, String] = {
	AIRLOCK: "ШЛЮЗ", HUB: "ЦЕНТРАЛЬНЫЙ УЗЕЛ", STORAGE: "СКЛАД",
	REACTOR: "РЕАКТОР", ISOLATOR: "ИЗОЛЯТОР",
}
const ROOM_COLORS: Dictionary[StringName, Color] = {
	AIRLOCK: Color(0.45, 0.75, 1.0), HUB: Color(0.85, 0.8, 0.65),
	STORAGE: Color(1.0, 0.62, 0.3), REACTOR: Color(0.35, 1.0, 0.5),
	ISOLATOR: Color(0.8, 0.45, 1.0),
}
## Два кольца (запад и восток) и тупик на северо-востоке.
const CORRIDORS: Array[Rect2i] = [
	Rect2i(14, 17, 2, 3), Rect2i(7, 13, 4, 2), Rect2i(19, 13, 4, 2), Rect2i(14, 7, 2, 4),
	Rect2i(3, 3, 2, 8), Rect2i(5, 3, 6, 2),
	Rect2i(25, 18, 2, 5), Rect2i(18, 21, 7, 2),
	Rect2i(25, 3, 2, 7), Rect2i(22, 3, 3, 2),
]
## Занятые клетки: ящики, колонны, камеры, ядро реактора.
const PROPS: Array[Vector2i] = [
	Vector2i(2, 12), Vector2i(2, 13), Vector2i(5, 12), Vector2i(2, 16), Vector2i(4, 16), Vector2i(5, 16),
	Vector2i(12, 12), Vector2i(17, 12), Vector2i(12, 15), Vector2i(17, 15),
	Vector2i(25, 13), Vector2i(26, 13), Vector2i(25, 14), Vector2i(26, 14),
	Vector2i(12, 2), Vector2i(17, 2), Vector2i(12, 5), Vector2i(17, 5),
	Vector2i(12, 24), Vector2i(17, 24),
	Vector2i(1, 17), Vector2i(6, 17), Vector2i(6, 11), Vector2i(1, 11),
	Vector2i(11, 11), Vector2i(18, 11), Vector2i(11, 16), Vector2i(18, 16),
	Vector2i(23, 10), Vector2i(28, 10), Vector2i(23, 17), Vector2i(28, 17),
	Vector2i(11, 1), Vector2i(18, 1), Vector2i(11, 6), Vector2i(18, 6),
	Vector2i(12, 20), Vector2i(17, 20),
]
## Чем заняты особые клетки; остальные получают предмет по комнате: ящики, колонны, клетки.
const FURNITURE: Dictionary[Vector2i, StringName] = {
	Vector2i(1, 17): &"rack", Vector2i(5, 16): &"forklift", Vector2i(5, 12): &"robot", Vector2i(1, 11): &"rack",
	Vector2i(12, 15): &"bench", Vector2i(17, 12): &"bench", Vector2i(18, 11): &"fridge", Vector2i(11, 16): &"vending",
	Vector2i(11, 11): &"rack", Vector2i(18, 16): &"servers",
	Vector2i(23, 10): &"servers", Vector2i(28, 10): &"generator", Vector2i(23, 17): &"vat", Vector2i(28, 17): &"servers",
	Vector2i(12, 2): &"tank_head", Vector2i(17, 2): &"tank_monkey", Vector2i(12, 5): &"tank_hand", Vector2i(17, 5): &"table",
	Vector2i(12, 20): &"suits", Vector2i(17, 20): &"shower",
}

var _floor: Dictionary[Vector2i, bool] = {}
var _grid: AStarGrid2D = AStarGrid2D.new()


func _init() -> void:
	for area: Rect2i in all_areas():
		for x: int in range(area.position.x, area.end.x):
			for y: int in range(area.position.y, area.end.y):
				_floor[Vector2i(x, y)] = true
	_grid.region = Rect2i(Vector2i.ZERO, SIZE)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for x: int in SIZE.x:
		for y: int in SIZE.y:
			var cell := Vector2i(x, y)
			_grid.set_point_solid(cell, not is_cell_walkable(cell))


static func all_areas() -> Array[Rect2i]:
	var areas: Array[Rect2i] = []
	areas.assign(ROOMS.values())
	areas.append_array(CORRIDORS)
	return areas


static func to_cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.z / CELL))


static func to_world(cell: Vector2i) -> Vector3:
	return Vector3((cell.x + 0.5) * CELL, 0.0, (cell.y + 0.5) * CELL)


func is_floor(cell: Vector2i) -> bool:
	return _floor.has(cell)


func is_cell_walkable(cell: Vector2i) -> bool:
	return _floor.has(cell) and not PROPS.has(cell)


func is_walkable(point: Vector3) -> bool:
	return is_cell_walkable(to_cell(point))


func room_center(id: StringName) -> Vector3:
	var area: Rect2i = ROOMS[id]
	var middle: Vector2 = Vector2(area.position) + Vector2(area.size) * 0.5
	return nearest_walkable(Vector3(middle.x * CELL, 0.0, middle.y * CELL))


func room_at(point: Vector3) -> StringName:
	for id: StringName in ROOMS:
		if ROOMS[id].has_point(to_cell(point)):
			return id
	return &""


func nearest_walkable(point: Vector3) -> Vector3:
	if is_walkable(point):
		return Vector3(point.x, 0.0, point.z)
	var best := Vector3.ZERO
	var best_distance: float = INF
	for cell: Vector2i in _floor:
		if not is_cell_walkable(cell):
			continue
		var distance: float = to_world(cell).distance_squared_to(Vector3(point.x, 0.0, point.z))
		if distance < best_distance:
			best_distance = distance
			best = to_world(cell)
	return best


## Прямая без стен. radius > 0 — для прохода тела, 0 — для взгляда и удара.
func has_line(from: Vector3, to: Vector3, radius: float = 0.0) -> bool:
	var a := Vector3(from.x, 0.0, from.z)
	var b := Vector3(to.x, 0.0, to.z)
	var side: Vector3 = (b - a).normalized().cross(Vector3.UP) * radius
	var steps: int = maxi(1, ceili(a.distance_to(b) / 0.2))
	for index: int in steps + 1:
		var point: Vector3 = a.lerp(b, float(index) / steps)
		if not is_walkable(point):
			return false
		if radius > 0.0 and not (is_walkable(point + side) and is_walkable(point - side)):
			return false
	return true


func find_path(from: Vector3, to: Vector3) -> Array[Vector3]:
	var start: Vector2i = to_cell(nearest_walkable(from))
	var finish: Vector3 = nearest_walkable(to)
	var path: Array[Vector3] = []
	for cell: Vector2i in _grid.get_id_path(start, to_cell(finish)):
		path.append(to_world(cell))
	if not path.is_empty():
		path[-1] = finish
	return path
