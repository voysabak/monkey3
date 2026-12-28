class_name LevelBuilder
extends RefCounted
## Строит лабораторию из LevelInfo: пол, стены, предметы, свет, вывески.

const WALL_HEIGHT: float = 3.4
const WALL_THICKNESS: float = 0.3


static func build(level: LevelInfo) -> Node3D:
	var root := Node3D.new()
	root.name = "Laboratory"
	var floor_body: StaticBody3D = _body(root)
	var size := Vector3(LevelInfo.SIZE.x, 0.1, LevelInfo.SIZE.y) * LevelInfo.CELL
	_shape(floor_body, Vector3(size.x, 1.0, size.z), Vector3(size.x * 0.5, -0.5, size.z * 0.5))
	for id: StringName in LevelInfo.ROOMS:
		_floor_and_ceiling(root, LevelInfo.ROOMS[id], LevelInfo.ROOM_COLORS[id].lerp(Color(0.3, 0.32, 0.35), 0.8))
		_room_light(root, id)
	for area: Rect2i in LevelInfo.CORRIDORS:
		_floor_and_ceiling(root, area, Color(0.2, 0.21, 0.23))
		_corridor_light(root, area)
	_walls(root, level)
	_props(root)
	return root


static func _body(root: Node3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	root.add_child(body)
	return body


static func _shape(body: StaticBody3D, size: Vector3, center: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = center
	body.add_child(shape)


static func _floor_and_ceiling(root: Node3D, area: Rect2i, color: Color) -> void:
	var size := Vector3(area.size.x * LevelInfo.CELL, 0.1, area.size.y * LevelInfo.CELL)
	var center := Vector3((area.position.x + area.size.x * 0.5) * LevelInfo.CELL, -0.05,
			(area.position.y + area.size.y * 0.5) * LevelInfo.CELL)
	var floor_mesh: MeshInstance3D = Shapes.box(root, size, center, color)
	floor_mesh.material_override = Shapes.rough(color, 0.55)
	var ceiling: MeshInstance3D = Shapes.box(root, size, center + Vector3.UP * (WALL_HEIGHT + 0.1), color)
	ceiling.material_override = Shapes.rough(color.darkened(0.5), 0.95)


static func _walls(root: Node3D, level: LevelInfo) -> void:
	var body: StaticBody3D = _body(root)
	var cell: float = LevelInfo.CELL
	# Соседние отрезки объединяются в одну стену.
	for line: int in LevelInfo.SIZE.y + 1:
		var start: int = -1
		for x: int in LevelInfo.SIZE.x + 1:
			var edge: bool = level.is_floor(Vector2i(x, line)) != level.is_floor(Vector2i(x, line - 1))
			if edge and start < 0:
				start = x
			elif not edge and start >= 0:
				_wall(root, body, Vector3((start + x) * 0.5 * cell, 0, line * cell),
						Vector3((x - start) * cell + WALL_THICKNESS, WALL_HEIGHT, WALL_THICKNESS))
				start = -1
	for line: int in LevelInfo.SIZE.x + 1:
		var start: int = -1
		for y: int in LevelInfo.SIZE.y + 1:
			var edge: bool = level.is_floor(Vector2i(line, y)) != level.is_floor(Vector2i(line - 1, y))
			if edge and start < 0:
				start = y
			elif not edge and start >= 0:
				_wall(root, body, Vector3(line * cell, 0, (start + y) * 0.5 * cell),
						Vector3(WALL_THICKNESS, WALL_HEIGHT, (y - start) * cell + WALL_THICKNESS))
				start = -1


static func _wall(root: Node3D, body: StaticBody3D, base: Vector3, size: Vector3) -> void:
	_shape(body, size, base + Vector3.UP * WALL_HEIGHT * 0.5)
	var wall: MeshInstance3D = Shapes.box(root, size, base + Vector3.UP * WALL_HEIGHT * 0.5, Color.WHITE)
	wall.material_override = Shapes.rough(Color(0.34, 0.38, 0.4), 0.85)
	var trim := Vector3(size.x + 0.04, 0.35, size.z + 0.04)
	# Тонкая отделка на слое, которого слепая не видит: на её контурах она даёт рябь.
	Shapes.box(root, trim, base + Vector3.UP * 0.175, Color(0.1, 0.11, 0.13)).layers = Types.LAYER_ACTORS
	Shapes.box(root, Vector3(trim.x, 0.08, trim.z), base + Vector3.UP * 1.15, Color(0.5, 0.36, 0.1)).layers = Types.LAYER_ACTORS


static func _room_light(root: Node3D, id: StringName) -> void:
	var area: Rect2i = LevelInfo.ROOMS[id]
	var color: Color = LevelInfo.ROOM_COLORS[id]
	var middle := Vector3((area.position.x + area.size.x * 0.5) * LevelInfo.CELL, 0,
			(area.position.y + area.size.y * 0.5) * LevelInfo.CELL)
	for side: float in [-1.0, 1.0]:
		var point: Vector3 = middle + Vector3(side * area.size.x * 0.5, WALL_HEIGHT - 0.2, 0)
		_lamp(root, point, color, 1.5, 11.0, side > 0.0 and id != LevelInfo.AIRLOCK)
	var sign_text := Label3D.new()
	sign_text.text = LevelInfo.ROOM_NAMES[id]
	sign_text.font_size = 96
	sign_text.pixel_size = 0.0035
	sign_text.modulate = color
	sign_text.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sign_text.position = middle + Vector3.UP * (WALL_HEIGHT - 0.5)
	sign_text.layers = Types.LAYER_ACTORS
	root.add_child(sign_text)


static func _corridor_light(root: Node3D, area: Rect2i) -> void:
	var middle := Vector3((area.position.x + area.size.x * 0.5) * LevelInfo.CELL, WALL_HEIGHT - 0.2,
			(area.position.y + area.size.y * 0.5) * LevelInfo.CELL)
	_lamp(root, middle, Color(1.0, 0.85, 0.65), 0.7, 9.0, area.size.x * area.size.y % 3 == 0)


static func _lamp(root: Node3D, point: Vector3, color: Color, energy: float, reach: float, flicker: bool) -> void:
	var lamp := FlickerLight.new()
	lamp.position = point - Vector3.UP * 0.3
	lamp.light_color = color.lerp(Color.WHITE, 0.35)
	lamp.base_energy = energy
	lamp.flicker = flicker
	lamp.omni_range = reach
	lamp.shadow_enabled = energy > 1.0
	root.add_child(lamp)
	Shapes.glow(Shapes.box(root, Vector3(0.9, 0.08, 0.25), point, color), color, 2.0)


static func _props(root: Node3D) -> void:
	var body: StaticBody3D = _body(root)
	for cell: Vector2i in LevelInfo.PROPS:
		var base: Vector3 = LevelInfo.to_world(cell)
		_shape(body, Vector3(1.8, WALL_HEIGHT, 1.8), base + Vector3.UP * WALL_HEIGHT * 0.5)
		if LevelInfo.ROOMS[LevelInfo.STORAGE].has_point(cell):
			Shapes.box(root, Vector3(1.8, 1.5, 1.8), base + Vector3.UP * 0.75, Color(0.42, 0.28, 0.14))
			Shapes.box(root, Vector3(1.5, 1.2, 1.5), base + Vector3.UP * 2.1, Color(0.35, 0.25, 0.16))
		elif LevelInfo.ROOMS[LevelInfo.REACTOR].has_point(cell):
			Shapes.box(root, Vector3(1.99, 0.8, 1.99), base + Vector3.UP * 0.4, Color(0.15, 0.17, 0.18))
			Shapes.glow(Shapes.cylinder(root, 0.7, 2.6, base + Vector3.UP * 2.1, Color(0.2, 1, 0.45)),
					Color(0.15, 1.0, 0.4), 1.6)
		elif LevelInfo.ROOMS[LevelInfo.ISOLATOR].has_point(cell):
			Shapes.box(root, Vector3(1.8, 0.25, 1.8), base + Vector3.UP * 0.12, Color(0.2, 0.18, 0.24))
			Shapes.box(root, Vector3(1.8, 0.25, 1.8), base + Vector3.UP * 3.0, Color(0.2, 0.18, 0.24))
			for index: int in 16:
				var along: float = (index % 4) * 0.45 - 0.68
				var offsets: Array[Vector3] = [Vector3(along, 0, 0.8), Vector3(along, 0, -0.8),
						Vector3(0.8, 0, along), Vector3(-0.8, 0, along)]
				Shapes.cylinder(root, 0.04, 2.8, base + offsets[floori(index / 4.0)] + Vector3.UP * 1.5, Color(0.4, 0.4, 0.45))
		else:
			Shapes.box(root, Vector3(1.4, WALL_HEIGHT, 1.4), base + Vector3.UP * WALL_HEIGHT * 0.5, Color(0.26, 0.28, 0.3))
			Shapes.box(root, Vector3(1.7, 0.5, 1.7), base + Vector3.UP * 0.25, Color(0.5, 0.36, 0.1))
