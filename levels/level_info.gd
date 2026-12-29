class_name LevelInfo
extends RefCounted
## Данные лаборатории: из них строятся стены, пути монстра и карта немой.

const CELL: float = 2.0
const SIZE: Vector2i = Vector2i(44, 40)

const AIRLOCK: StringName = &"airlock"
const HUB: StringName = &"hub"
const STORAGE: StringName = &"storage"
const REACTOR: StringName = &"reactor"
const ISOLATOR: StringName = &"isolator"
const ARCHIVE: StringName = &"archive"
const CANTEEN: StringName = &"canteen"

const ROOMS: Dictionary[StringName, Rect2i] = {
	AIRLOCK: Rect2i(17, 31, 10, 8),
	HUB: Rect2i(15, 16, 14, 10),
	STORAGE: Rect2i(1, 16, 10, 11),
	REACTOR: Rect2i(33, 15, 10, 12),
	ISOLATOR: Rect2i(16, 1, 12, 10),
	ARCHIVE: Rect2i(1, 1, 9, 9),
	CANTEEN: Rect2i(33, 1, 10, 9),
}
const ROOM_NAMES: Dictionary[StringName, String] = {
	AIRLOCK: "ШЛЮЗ", HUB: "ЦЕНТРАЛЬНЫЙ УЗЕЛ", STORAGE: "СКЛАД",
	REACTOR: "РЕАКТОР", ISOLATOR: "ИЗОЛЯТОР", ARCHIVE: "АРХИВ", CANTEEN: "СТОЛОВАЯ",
}
const ROOM_COLORS: Dictionary[StringName, Color] = {
	AIRLOCK: Color(0.45, 0.75, 1.0), HUB: Color(0.85, 0.8, 0.65),
	STORAGE: Color(1.0, 0.62, 0.3), REACTOR: Color(0.35, 1.0, 0.5),
	ISOLATOR: Color(0.8, 0.45, 1.0), ARCHIVE: Color(1.0, 0.78, 0.45),
	CANTEEN: Color(1.0, 0.92, 0.5),
}
## Проходы шириной 6 метров: четыре кольца и два тупика (последние).
const CORRIDORS: Array[Rect2i] = [
	Rect2i(20, 26, 4, 5), Rect2i(11, 19, 4, 3), Rect2i(29, 19, 4, 3), Rect2i(20, 11, 4, 5),
	Rect2i(4, 10, 3, 6), Rect2i(10, 4, 6, 3), Rect2i(28, 4, 5, 3), Rect2i(36, 10, 3, 5),
	Rect2i(36, 27, 3, 8), Rect2i(27, 32, 9, 3), Rect2i(4, 27, 3, 8), Rect2i(7, 32, 10, 3),
	WEST_NOOK, EAST_NOOK,
]
const WEST_NOOK: Rect2i = Rect2i(10, 28, 3, 4)
const EAST_NOOK: Rect2i = Rect2i(30, 28, 3, 4)
## Занятые клетки. Середина комнат свободна: там дерутся.
const PROPS: Array[Vector2i] = [
	Vector2i(3, 1), Vector2i(8, 1), Vector2i(1, 3), Vector2i(9, 8), Vector2i(21, 1), Vector2i(2, 26), Vector2i(9, 16), Vector2i(33, 17), Vector2i(33, 18), Vector2i(42, 17), Vector2i(19, 10), Vector2i(27, 8), Vector2i(38, 7), Vector2i(41, 3), Vector2i(36, 1), Vector2i(16, 3), Vector2i(28, 18), Vector2i(17, 10), Vector2i(19, 25), Vector2i(27, 3), Vector2i(26, 36), Vector2i(42, 7), Vector2i(24, 25), Vector2i(24, 16), Vector2i(1, 8), Vector2i(17, 34), Vector2i(38, 26),
	Vector2i(17, 38), Vector2i(26, 38), Vector2i(17, 31), Vector2i(18, 31), Vector2i(26, 31), Vector2i(25, 31),
	Vector2i(17, 36), Vector2i(18, 19), Vector2i(25, 19), Vector2i(18, 22), Vector2i(25, 22), Vector2i(15, 16),
	Vector2i(17, 16), Vector2i(26, 16), Vector2i(17, 25), Vector2i(28, 16), Vector2i(15, 25), Vector2i(28, 25),
	Vector2i(26, 25), Vector2i(15, 23), Vector2i(28, 23), Vector2i(15, 18), Vector2i(4, 20), Vector2i(5, 20),
	Vector2i(1, 19), Vector2i(7, 23), Vector2i(10, 26), Vector2i(4, 24), Vector2i(1, 16), Vector2i(2, 16),
	Vector2i(8, 16), Vector2i(1, 26), Vector2i(8, 26), Vector2i(10, 16), Vector2i(9, 24), Vector2i(1, 22),
	Vector2i(1, 23), Vector2i(37, 20), Vector2i(38, 20), Vector2i(37, 21), Vector2i(38, 21), Vector2i(33, 15),
	Vector2i(34, 15), Vector2i(42, 26), Vector2i(41, 15), Vector2i(42, 20), Vector2i(33, 26), Vector2i(42, 23),
	Vector2i(33, 23), Vector2i(18, 3), Vector2i(25, 3), Vector2i(16, 1), Vector2i(27, 10), Vector2i(27, 1),
	Vector2i(19, 1), Vector2i(16, 10), Vector2i(24, 1), Vector2i(25, 8), Vector2i(18, 8), Vector2i(25, 10),
	Vector2i(16, 8), Vector2i(1, 1), Vector2i(2, 1), Vector2i(4, 1), Vector2i(5, 1), Vector2i(7, 1),
	Vector2i(9, 1), Vector2i(3, 3), Vector2i(7, 3), Vector2i(9, 9), Vector2i(1, 9), Vector2i(8, 9),
	Vector2i(1, 6), Vector2i(34, 1), Vector2i(35, 1), Vector2i(33, 1), Vector2i(41, 1), Vector2i(42, 1),
	Vector2i(35, 3), Vector2i(39, 3), Vector2i(40, 6), Vector2i(35, 7), Vector2i(42, 9), Vector2i(33, 9),
	Vector2i(10, 28), Vector2i(32, 28),
]
## Чем заняты особые клетки; остальные получают предмет по комнате: ящики, колонны, клетки.
const FURNITURE: Dictionary[Vector2i, StringName] = {
	Vector2i(3, 1): &"shelf", Vector2i(8, 1): &"shelf", Vector2i(1, 3): &"shelf", Vector2i(9, 8): &"shelf", Vector2i(21, 1): &"shelf", Vector2i(2, 26): &"bananas", Vector2i(9, 16): &"bananas", Vector2i(33, 17): &"rack", Vector2i(33, 18): &"rack", Vector2i(42, 17): &"bench", Vector2i(19, 10): &"bench", Vector2i(27, 8): &"bench", Vector2i(38, 7): &"dining", Vector2i(41, 3): &"dining", Vector2i(36, 1): &"stove", Vector2i(16, 3): &"servers", Vector2i(28, 18): &"servers", Vector2i(17, 10): &"centrifuge", Vector2i(19, 25): &"centrifuge", Vector2i(27, 3): &"gurney", Vector2i(26, 36): &"gurney", Vector2i(42, 7): &"desk", Vector2i(24, 25): &"desk", Vector2i(24, 16): &"fridge", Vector2i(1, 8): &"copier", Vector2i(17, 34): &"copier", Vector2i(38, 26): &"wheel",
	Vector2i(17, 31): &"suits", Vector2i(18, 31): &"suits", Vector2i(26, 31): &"shower", Vector2i(25, 31): &"gurney",
	Vector2i(17, 36): &"desk", Vector2i(15, 16): &"rack", Vector2i(17, 16): &"bench", Vector2i(26, 16): &"bench",
	Vector2i(17, 25): &"bench", Vector2i(28, 16): &"fridge", Vector2i(15, 25): &"vending", Vector2i(28, 25): &"servers",
	Vector2i(26, 25): &"centrifuge", Vector2i(15, 23): &"copier", Vector2i(28, 23): &"desk", Vector2i(15, 18): &"wheel",
	Vector2i(1, 16): &"rack", Vector2i(2, 16): &"rack", Vector2i(8, 16): &"rack", Vector2i(1, 26): &"rack",
	Vector2i(8, 26): &"rack", Vector2i(10, 16): &"robot", Vector2i(9, 24): &"forklift", Vector2i(1, 22): &"bananas",
	Vector2i(1, 23): &"bananas", Vector2i(33, 15): &"servers", Vector2i(34, 15): &"servers", Vector2i(42, 26): &"servers",
	Vector2i(41, 15): &"generator", Vector2i(42, 20): &"generator", Vector2i(33, 26): &"vat", Vector2i(42, 23): &"vat",
	Vector2i(33, 23): &"desk", Vector2i(16, 1): &"tank_head", Vector2i(27, 10): &"tank_head", Vector2i(27, 1): &"tank_monkey",
	Vector2i(19, 1): &"tank_monkey", Vector2i(16, 10): &"tank_hand", Vector2i(24, 1): &"tank_hand", Vector2i(25, 8): &"table",
	Vector2i(18, 8): &"gurney", Vector2i(25, 10): &"bench", Vector2i(16, 8): &"wheel", Vector2i(1, 1): &"shelf",
	Vector2i(2, 1): &"shelf", Vector2i(4, 1): &"shelf", Vector2i(5, 1): &"shelf", Vector2i(7, 1): &"shelf",
	Vector2i(9, 1): &"shelf", Vector2i(3, 3): &"shelf", Vector2i(7, 3): &"shelf", Vector2i(9, 9): &"shelf",
	Vector2i(1, 9): &"desk", Vector2i(8, 9): &"desk", Vector2i(1, 6): &"copier", Vector2i(34, 1): &"stove",
	Vector2i(35, 1): &"stove", Vector2i(33, 1): &"fridge", Vector2i(41, 1): &"vending", Vector2i(42, 1): &"vending",
	Vector2i(35, 3): &"dining", Vector2i(39, 3): &"dining", Vector2i(40, 6): &"dining", Vector2i(35, 7): &"dining",
	Vector2i(42, 9): &"bananas", Vector2i(33, 9): &"shelf", Vector2i(10, 28): &"bananas", Vector2i(32, 28): &"gurney",
}

## Куда может залезть немая: клетка мебели и высота её верха.
const PERCHES: Dictionary[Vector2i, float] = {
	Vector2i(3, 3): 2.86, Vector2i(7, 3): 2.86, Vector2i(33, 9): 2.86, Vector2i(21, 1): 2.86,
	Vector2i(18, 3): 3.14, Vector2i(25, 3): 3.14, Vector2i(5, 20): 2.72, Vector2i(7, 23): 2.72,
	Vector2i(24, 16): 2.32, Vector2i(17, 38): 2.32, Vector2i(26, 38): 2.32,
}
## Где лежит смешное оружие в начале каждой охоты.
const WEAPONS: Array[Array] = [
	[&"chair", Vector2i(19, 33)], [&"plunger", Vector2i(24, 32)], [&"pan", Vector2i(20, 28)],
	[&"chair", Vector2i(17, 21)], [&"flask", Vector2i(26, 18)], [&"extinguisher", Vector2i(23, 13)],
	[&"flask", Vector2i(18, 5)], [&"flask", Vector2i(26, 6)], [&"chair", Vector2i(20, 9)],
	[&"extinguisher", Vector2i(3, 18)], [&"plunger", Vector2i(6, 22)], [&"chair", Vector2i(5, 5)],
	[&"pan", Vector2i(35, 2)], [&"chair", Vector2i(37, 4)], [&"extinguisher", Vector2i(40, 18)], [&"flask", Vector2i(35, 24)],
]
## Ловушки: вид, середина полосатого круга, клетка у рычага.
const TRAPS: Array[Array] = [
	[&"crane", Vector2i(8, 20), Vector2i(6, 17)], [&"crane", Vector2i(21, 21), Vector2i(24, 24)],
	[&"current", Vector2i(39, 23), Vector2i(36, 24)], [&"frost", Vector2i(21, 6), Vector2i(24, 8)],
	[&"current", Vector2i(37, 5), Vector2i(34, 4)],
]
## Картонные коробки: в них помещается любая обезьяна.
const BOXES: Array[Vector2i] = [
	Vector2i(16, 24), Vector2i(27, 17), Vector2i(2, 24), Vector2i(8, 18), Vector2i(34, 21), Vector2i(41, 25),
	Vector2i(17, 7), Vector2i(26, 2), Vector2i(2, 7), Vector2i(8, 4), Vector2i(41, 8), Vector2i(34, 8), Vector2i(11, 30), Vector2i(31, 30),
]
## Трубы вентиляции под потолком: клетки, над которыми висят люки.
const VENTS: Array[Array] = [
	[Vector2i(8, 7), Vector2i(16, 20)], [Vector2i(34, 6), Vector2i(27, 20)], [Vector2i(6, 25), Vector2i(19, 35)],
]
const VENT_FLOOR: float = 4.6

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


static func vent_length(index: int) -> float:
	return to_world(VENTS[index][0]).distance_to(to_world(VENTS[index][1]))


static func vent_direction(index: int) -> Vector3:
	return (to_world(VENTS[index][1]) - to_world(VENTS[index][0])).normalized()


static func vent_point(index: int, along: float) -> Vector3:
	return to_world(VENTS[index][0]) + vent_direction(index) * along + Vector3.UP * VENT_FLOOR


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


## Название комнаты или ближайшей к проходу комнаты.
func place_name(point: Vector3) -> String:
	var best: StringName = AIRLOCK
	var best_distance: float = INF
	for id: StringName in ROOMS:
		var area := Rect2(ROOMS[id])
		var spot := Vector2(point.x, point.z) / CELL
		var distance: float = spot.distance_to(spot.clamp(area.position, area.end))
		if distance < best_distance:
			best_distance = distance
			best = id
	return ROOM_NAMES[best]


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
		# Середина последней клетки остаётся: к вещи у самой мебели крупный монстр иначе не подойдёт.
		path.append(finish)
	return path
