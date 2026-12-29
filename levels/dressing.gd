class_name Dressing
extends RefCounted
## Обстановка без столкновений: трубы, пульты, рамы проёмов, грязь.
## Почти всё лежит на слое, которого слепая не видит; рамы проёмов видит и она.

const HEIGHT: float = LevelBuilder.WALL_HEIGHT
const STEEL: Color = Color(0.55, 0.58, 0.62)

static var _poster_index: int = 0
static var _graffiti_index: int = 0
static var _stains: Dictionary[String, Texture2D] = {}


static func build(root: Node3D, level: LevelInfo) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	_poster_index = 0
	_graffiti_index = 0
	for corridor: Rect2i in LevelInfo.CORRIDORS:
		_ceiling_pipes(root, corridor)
		_grime(root, corridor, rng, 2)
		_wall_items(root, level, corridor, &"", rng)
		_papers(root, level, corridor, rng, 10)
		for room: StringName in LevelInfo.ROOMS:
			_doorway(root, corridor, room)
	for room: StringName in LevelInfo.ROOMS:
		_beams(root, LevelInfo.ROOMS[room])
		_grime(root, LevelInfo.ROOMS[room], rng, 12)
		_wall_items(root, level, LevelInfo.ROOMS[room], room, rng)
		_papers(root, level, LevelInfo.ROOMS[room], rng, 45)
		_debris(root, level, LevelInfo.ROOMS[room], rng)
		_ceiling(root, LevelInfo.ROOMS[room], room, rng)
		_floor_marks(root, LevelInfo.ROOMS[room], room)
	_airlock_door(root)
	for doc: Dictionary in Lore.placed():
		_clipboard(root, doc)


static func piece(root: Node3D, size: Vector3, point: Vector3, material: Material, layer: int = Types.LAYER_ACTORS) -> MeshInstance3D:
	var part: MeshInstance3D = Shapes.box(root, size, point, Color.WHITE)
	part.material_override = material
	part.layers = layer
	return part


static func pipe(root: Node3D, from: Vector3, to: Vector3, radius: float, material: Material) -> void:
	var part: MeshInstance3D = Shapes.cylinder(root, radius, from.distance_to(to), (from + to) * 0.5, Color.WHITE)
	part.material_override = material
	part.layers = Types.LAYER_ACTORS
	if absf(to.x - from.x) > 0.01:
		part.rotation.z = PI * 0.5
	elif absf(to.z - from.z) > 0.01:
		part.rotation.x = PI * 0.5


static func _ceiling_pipes(root: Node3D, area: Rect2i) -> void:
	var low := Vector3(area.position.x, 0, area.position.y) * LevelInfo.CELL
	var high := Vector3(area.end.x, 0, area.end.y) * LevelInfo.CELL
	var along_x: bool = area.size.x > area.size.y
	var materials: Array[Material] = [Surfaces.of("rust", 1.5), Surfaces.of("painted", 1.5), Surfaces.of("plate", 1.0)]
	for index: int in 3:
		var radius: float = [0.13, 0.07, 0.045][index]
		var side: float = [0.36, 0.62, 0.8][index]
		var y: float = HEIGHT - 0.22
		var from := Vector3(low.x, y, low.z + side) if along_x else Vector3(low.x + side, y, low.z)
		var to := Vector3(high.x, y, low.z + side) if along_x else Vector3(low.x + side, y, high.z)
		pipe(root, from, to, radius, materials[index])
	var length: float = (high.x - low.x) if along_x else (high.z - low.z)
	for index: int in floori(length / 2.0):
		var shift: float = 1.0 + index * 2.0
		var spot := Vector3(low.x + shift, HEIGHT - 0.2, low.z + 0.55) if along_x else Vector3(low.x + 0.55, HEIGHT - 0.2, low.z + shift)
		piece(root, Vector3(0.06, 0.34, 0.8) if along_x else Vector3(0.8, 0.34, 0.06), spot, Surfaces.of("plate", 1.0, Color(0.5, 0.5, 0.5)))


## Рама на границе коридора и комнаты с полосой цвета комнаты.
static func _doorway(root: Node3D, corridor: Rect2i, id: StringName) -> void:
	var room: Rect2i = LevelInfo.ROOMS[id]
	var color: Color = LevelInfo.ROOM_COLORS[id]
	var cell: float = LevelInfo.CELL
	var metal: Material = Surfaces.of("painted", 1.6, Color(0.75, 0.75, 0.78))
	var across_x: bool = corridor.end.y == room.position.y or corridor.position.y == room.end.y
	var across_z: bool = corridor.end.x == room.position.x or corridor.position.x == room.end.x
	var start: float
	var finish: float
	var line: float
	if across_x and corridor.position.x < room.end.x and corridor.end.x > room.position.x:
		start = maxi(corridor.position.x, room.position.x) * cell
		finish = mini(corridor.end.x, room.end.x) * cell
		line = (room.position.y if corridor.end.y == room.position.y else room.end.y) * cell
	elif across_z and corridor.position.y < room.end.y and corridor.end.y > room.position.y:
		start = maxi(corridor.position.y, room.position.y) * cell
		finish = mini(corridor.end.y, room.end.y) * cell
		line = (room.position.x if corridor.end.x == room.position.x else room.end.x) * cell
		across_x = false
	else:
		return
	var frame := Node3D.new()
	root.add_child(frame)
	frame.position = Vector3((start + finish) * 0.5, 0, line) if across_x else Vector3(line, 0, (start + finish) * 0.5)
	frame.rotation.y = 0.0 if across_x else PI * 0.5
	var width: float = finish - start
	piece(frame, Vector3(width, 0.55, 0.6), Vector3(0, HEIGHT - 0.27, 0), metal, Types.LAYER_WORLD)
	# Вывеска со стороны коридора: видно, куда ведёт проход.
	var facing: float = -1.0 if (corridor.end.y == room.position.y if across_x else corridor.end.x == room.position.x) else 1.0
	var title := Label3D.new()
	title.text = LevelInfo.ROOM_NAMES[id]
	title.font_size = 64
	title.pixel_size = 0.004
	title.modulate = color.lerp(Color.WHITE, 0.25)
	title.outline_size = 0
	title.position = Vector3(0, HEIGHT - 0.2, facing * 0.31)
	title.rotation.y = 0.0 if facing > 0.0 else PI
	title.layers = Types.LAYER_ACTORS
	frame.add_child(title)
	for side: float in [-1.0, 1.0]:
		piece(frame, Vector3(0.32, HEIGHT, 0.6), Vector3(side * (width * 0.5 - 0.12), HEIGHT * 0.5, 0), metal, Types.LAYER_WORLD)
		var strip: MeshInstance3D = Shapes.box(frame, Vector3(width - 1.0, 0.05, 0.03), Vector3(0, HEIGHT - 0.42, side * 0.31), color)
		Shapes.glow(strip, color, 2.2)
		strip.layers = Types.LAYER_ACTORS


static func _beams(root: Node3D, area: Rect2i) -> void:
	var steel: Material = Surfaces.of("rust", 2.0, Color(0.55, 0.55, 0.58))
	var middle: float = (area.position.x + area.size.x * 0.5) * LevelInfo.CELL
	for index: int in range(1, area.size.y):
		var z: float = (area.position.y + index) * LevelInfo.CELL
		piece(root, Vector3(area.size.x * LevelInfo.CELL, 0.16, 0.14), Vector3(middle, HEIGHT - 0.08, z), steel)
	var low := Vector3(area.position.x, 0, area.position.y) * LevelInfo.CELL
	var high := Vector3(area.end.x, 0, area.end.y) * LevelInfo.CELL
	pipe(root, Vector3(low.x, 3.0, low.z + 0.34), Vector3(high.x, 3.0, low.z + 0.34), 0.11, Surfaces.of("rust", 1.5))
	pipe(root, Vector3(low.x + 0.3, 2.9, low.z), Vector3(low.x + 0.3, 2.9, high.z), 0.08, Surfaces.of("painted", 1.5))


static func _wall_items(root: Node3D, level: LevelInfo, area: Rect2i, room: StringName, rng: RandomNumberGenerator) -> void:
	var taken: Dictionary[Vector3, bool] = {}
	for doc: Dictionary in Lore.placed():
		taken[Lore.point_of(doc)] = true
	for x: int in range(area.position.x, area.end.x):
		for y: int in range(area.position.y, area.end.y):
			for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var cell := Vector2i(x, y)
				var spot: Vector3 = LevelInfo.to_world(cell) + Vector3(step.x, 0, step.y) * 0.8
				# Дверь шлюза, документы и мебель занимают стену сами.
				var door: bool = room == LevelInfo.AIRLOCK and step == Vector2i.DOWN
				if level.is_floor(cell + step) or LevelInfo.PROPS.has(cell) or taken.has(spot) or door \
						or rng.randf() > (0.95 if room != &"" else 0.6):
					continue
				var holder := Node3D.new()
				root.add_child(holder)
				holder.position = LevelInfo.to_world(cell) + Vector3(step.x, 0, step.y) * (LevelInfo.CELL * 0.5 - 0.17)
				# Лицом в комнату: -Z держателя смотрит от стены.
				holder.rotation.y = atan2(step.x, step.y)
				_wall_item(holder, room, rng)


static func _wall_item(holder: Node3D, room: StringName, rng: RandomNumberGenerator) -> void:
	var color: Color = LevelInfo.ROOM_COLORS.get(room, Color(1.0, 0.85, 0.6))
	var steel: Material = Surfaces.of("plate", 1.0, STEEL)
	match rng.randi_range(0, 19) if room != &"" else [5, 6, 7, 9, 10, 1, 11, 14, 15, 16, 18][rng.randi_range(0, 10)]:
		14:
			_hang_poster(holder, rng)
		15:
			_graffiti(holder, rng)
		16:
			_clock(holder, rng)
		17:
			_monitors(holder, color, rng)
		18:
			_coats(holder)
		19:
			_jars(holder, rng)
		5, 6, 7, 8:
			_hang_poster(holder, rng)
		9:
			_flask_shelf(holder, rng)
		10:
			# Огнетушитель и аптечка.
			Furniture.tube(holder, 0.1, 0.1, 0.5, Vector3(-0.3, 1.2, -0.12), Furniture.paint(Color(0.8, 0.05, 0.05), 0.25))
			Furniture.tube(holder, 0.05, 0.03, 0.12, Vector3(-0.3, 1.5, -0.12), Furniture.paint(Color(0.08, 0.08, 0.08)))
			piece(holder, Vector3(0.5, 0.4, 0.16), Vector3(0.35, 1.65, -0.06), Furniture.paint(Color(0.92, 0.94, 0.92), 0.4))
			piece(holder, Vector3(0.24, 0.07, 0.01), Vector3(0.35, 1.65, -0.145), Furniture.paint(Color(0.85, 0.08, 0.08)))
			piece(holder, Vector3(0.07, 0.24, 0.01), Vector3(0.35, 1.65, -0.146), Furniture.paint(Color(0.85, 0.08, 0.08)))
		11:
			Furniture.poster(holder, "claws.svg", Vector2(1.5, 1.5), Vector3(0, 1.75, -0.025)).rotation.z = rng.randf_range(-0.6, 0.6)
		12:
			Furniture.poster(holder, "10_board.jpg", Vector2(1.6, 0.96), Vector3(0, 1.8, -0.05))
			piece(holder, Vector3(1.7, 1.05, 0.03), Vector3(0, 1.8, -0.02), steel)
		13:
			Furniture.poster(holder, "11_cork.jpg", Vector2(1.6, 0.96), Vector3(0, 1.8, -0.05))
			piece(holder, Vector3(1.7, 1.05, 0.03), Vector3(0, 1.8, -0.02), Furniture.paint(Color(0.3, 0.17, 0.07)))
		0:
			# Пульт с экраном.
			piece(holder, Vector3(1.3, 0.8, 0.12), Vector3(0, 1.75, -0.05), Surfaces.of("painted", 1.0, Color(0.5, 0.5, 0.55)))
			_screen(holder, Vector2(1.1, 0.6), Vector3(0, 1.78, -0.12), color, rng.randi())
			piece(holder, Vector3(1.3, 0.1, 0.32), Vector3(0, 1.22, -0.12), steel).rotation.x = -0.35
			for index: int in 7:
				var lamp: MeshInstance3D = Shapes.box(holder, Vector3(0.06, 0.03, 0.06), Vector3(index * 0.16 - 0.48, 1.29, -0.13), color)
				Shapes.glow(lamp, [color, Color(1, 0.25, 0.1), Color(1, 0.8, 0.3)][rng.randi_range(0, 2)] as Color, 2.5)
				lamp.layers = Types.LAYER_ACTORS
		1:
			# Вентиляция.
			piece(holder, Vector3(0.95, 0.6, 0.06), Vector3(0, 2.4, -0.02), steel)
			for index: int in 6:
				piece(holder, Vector3(0.82, 0.05, 0.05), Vector3(0, 2.19 + index * 0.085, -0.06), Surfaces.of("rust", 1.0, Color(0.3, 0.3, 0.3))).rotation.x = 0.7
		2:
			# Стояки с вентилем.
			for index: int in 3:
				pipe(holder, Vector3(index * 0.24 - 0.3, 0, -0.09), Vector3(index * 0.24 - 0.3, HEIGHT, -0.09), 0.085 - index * 0.02, Surfaces.of("rust" if index != 1 else "painted", 1.2))
			var wheel := MeshInstance3D.new()
			var ring := TorusMesh.new()
			ring.inner_radius = 0.12
			ring.outer_radius = 0.165
			wheel.mesh = ring
			wheel.position = Vector3(-0.3, 1.35, -0.24)
			wheel.rotation.x = PI * 0.5
			wheel.material_override = Surfaces.of("rust", 1.0, Color(1.0, 0.35, 0.3))
			wheel.layers = Types.LAYER_ACTORS
			holder.add_child(wheel)
		3:
			# Электрощит.
			piece(holder, Vector3(0.7, 1.0, 0.2), Vector3(0, 1.6, -0.08), Surfaces.of("rust", 1.4, Color(0.8, 0.85, 0.8)))
			piece(holder, Vector3(0.6, 0.9, 0.03), Vector3(0, 1.6, -0.19), Surfaces.of("painted", 1.0))
			pipe(holder, Vector3(0.2, 2.1, -0.06), Vector3(0.2, HEIGHT, -0.06), 0.035, steel)
			var mark: MeshInstance3D = Shapes.box(holder, Vector3(0.14, 0.14, 0.01), Vector3(0, 1.75, -0.21), Color(1, 0.75, 0.1))
			mark.rotation.z = PI * 0.25
			mark.layers = Types.LAYER_ACTORS
		4:
			# Узкий шкаф.
			piece(holder, Vector3(1.0, 2.0, 0.3), Vector3(0, 1.0, -0.1), Surfaces.of("painted", 1.3, Color(0.8, 0.82, 0.8)))
			for side: float in [-1.0, 1.0]:
				piece(holder, Vector3(0.46, 1.86, 0.02), Vector3(side * 0.24, 1.02, -0.26), Surfaces.of("rust", 1.6, Color(0.75, 0.8, 0.85)))
				piece(holder, Vector3(0.03, 0.2, 0.05), Vector3(side * 0.05, 1.1, -0.28), steel)


static func _hang_poster(holder: Node3D, rng: RandomNumberGenerator) -> void:
	var ids: Array[String] = ["01_sneeze", "02_signs", "03_serum", "04_worker", "05_days", "06_feed", "07_wash", "08_lost",
		"13_wheel", "14_hang", "15_eyes", "16_run", "17_dark", "18_banana", "19_quiet", "20_month", "21_tail", "22_lift", "23_choir", "24_heart", "25_space", "26_missing", "27_vaccine", "28_stop"]
	var part: MeshInstance3D = Furniture.poster(holder, ids[_poster_index * 7 % ids.size()] + ".jpg", Vector2(0.86, 1.2), Vector3(0, 1.85, -0.03))
	_poster_index += 1
	part.rotation.z = rng.randf_range(-0.07, 0.07)
	if rng.randf() < 0.35:
		Furniture.poster(holder, "blood.svg", Vector2(0.9, 0.9), Vector3(rng.randf_range(-0.4, 0.4), 1.5, -0.036))


## Надписи тех, кто здесь прятался.
static func _graffiti(holder: Node3D, rng: RandomNumberGenerator) -> void:
	var lines: Array[String] = ["ОН НЕ ОДИН", "УГУК = БЕГИ", "НЕ ОТСТАВАЙ", "ПАЛЫЧ, ПРОСТИ", "ТРОЕ ВОЙДУТ\nТРОЕ ВЫЙДУТ", "СВЕТ НЕ ПОМОЖЕТ",
			"ОН ДОЕДАЕТ\nЗА ВСЕМИ", "БУБНОВ — ТРУС", "СЛУШАЙ СЛЕПУЮ", "ВБОК! ВБОК!", "Я ТОЖЕ ЧИХНУЛ", "ЗДЕСЬ БЫЛА ДВЕРЬ"]
	var text := Label3D.new()
	text.text = lines[_graffiti_index % lines.size()]
	_graffiti_index += 1
	text.font_size = 96
	text.pixel_size = 0.0021
	text.outline_size = 0
	text.modulate = [Color(0.45, 0.03, 0.03), Color(0.08, 0.08, 0.09), Color(0.2, 0.55, 0.15)][rng.randi_range(0, 2)]
	text.shaded = true
	text.double_sided = false
	text.position = Vector3(0, rng.randf_range(1.6, 2.4), -0.03)
	text.rotation = Vector3(0, PI, rng.randf_range(-0.16, 0.16))
	text.layers = Types.LAYER_ACTORS
	holder.add_child(text)


static func _clock(holder: Node3D, rng: RandomNumberGenerator) -> void:
	Furniture.tube(holder, 0.36, 0.36, 0.08, Vector3(0, 2.6, -0.05), Furniture.paint(Color(0.12, 0.12, 0.13), 0.3)).rotation.x = PI * 0.5
	Furniture.tube(holder, 0.31, 0.31, 0.02, Vector3(0, 2.6, -0.1), Furniture.paint(Color(0.93, 0.91, 0.82), 0.4, 0.15)).rotation.x = PI * 0.5
	for index: int in 12:
		var turn: float = index * TAU / 12.0
		piece(holder, Vector3(0.02, 0.05, 0.01), Vector3(sin(turn) * 0.26, 2.6 + cos(turn) * 0.26, -0.115), Furniture.paint(Color(0.1, 0.1, 0.1))).rotation.z = -turn
	for length: float in [0.14, 0.22]:
		var turn: float = rng.randf() * TAU
		piece(holder, Vector3(0.02, length, 0.01), Vector3(sin(turn), cos(turn), 0) * length * 0.5 + Vector3(0, 2.6, -0.12), Furniture.paint(Color(0.6, 0.05, 0.05))).rotation.z = -turn


## Стена мониторов охраны.
static func _monitors(holder: Node3D, color: Color, rng: RandomNumberGenerator) -> void:
	for index: int in 6:
		var spot := Vector3((index % 3) * 0.58 - 0.58, 1.6 + floori(index / 3.0) * 0.5, -0.12)
		piece(holder, Vector3(0.54, 0.46, 0.3), spot, Furniture.paint(Color(0.14, 0.14, 0.15), 0.4))
		_screen(holder, Vector2(0.44, 0.34), spot + Vector3(0, 0, -0.16), color if index != 4 else Color(1.0, 0.2, 0.1), rng.randi())


static func _coats(holder: Node3D) -> void:
	piece(holder, Vector3(1.4, 0.1, 0.06), Vector3(0, 2.0, -0.03), Surfaces.of("crate", 1.0, Color(0.5, 0.38, 0.28)))
	for index: int in 3:
		var x: float = index * 0.45 - 0.45
		var coat: MeshInstance3D = Furniture.tube(holder, 0.21, 0.1, 0.95, Vector3(x, 1.4, -0.12), Furniture.paint([Color(0.82, 0.84, 0.82), Color(0.75, 0.78, 0.76), Color(0.35, 0.45, 0.4)][index] as Color, 0.95))
		coat.scale.z = 0.4
		Furniture.tube(holder, 0.07, 0.05, 0.08, Vector3(x, 1.9, -0.1), Furniture.paint(Color(0.7, 0.72, 0.7), 0.95))
		piece(holder, Vector3(0.012, 0.85, 0.01), Vector3(x, 1.38, -0.205), Furniture.paint(Color(0.35, 0.36, 0.36)))
		for side: float in [-1.0, 1.0]:
			Furniture.tube(holder, 0.055, 0.05, 0.7, Vector3(x + side * 0.17, 1.5, -0.12), Furniture.paint(Color(0.7, 0.73, 0.71), 0.95)).rotation.z = side * 0.14
	Furniture.ball(holder, Vector3(0.18, 0.26, 0.02), Vector3(-0.4, 1.3, -0.21), Furniture.paint(Color(0.35, 0.02, 0.03), 0.4))


## Банки с образцами: глаза, хвосты, один банан.
static func _jars(holder: Node3D, rng: RandomNumberGenerator) -> void:
	for level: int in 3:
		var y: float = 1.1 + level * 0.5
		piece(holder, Vector3(1.6, 0.05, 0.3), Vector3(0, y, -0.13), Surfaces.of("plate", 1.0, STEEL))
		for index: int in 5:
			var spot := Vector3(index * 0.31 - 0.62, y + 0.17, -0.14)
			var tint: Color = Color.from_hsv(rng.randf_range(0.12, 0.45), 0.6, 1.0)
			Furniture.tube(holder, 0.11, 0.11, 0.28, spot, Furniture.paint(Color(tint, 0.3), 0.05, 0.25))
			Furniture.tube(holder, 0.115, 0.115, 0.04, spot + Vector3.UP * 0.16, Furniture.paint(Color(0.2, 0.2, 0.2), 0.4))
			match (index + level) % 4:
				0, 2:
					Furniture.ball(holder, Vector3.ONE * 0.11, spot, Furniture.paint(Color(0.95, 0.93, 0.88), 0.1))
					Furniture.ball(holder, Vector3.ONE * 0.05, spot + Vector3(0, 0, -0.045), Furniture.paint(Color(0.5, 0.1, 0.05), 0.1))
				1:
					for bead: int in 5:
						Furniture.ball(holder, Vector3.ONE * 0.045, spot + Vector3(sin(bead * 1.4) * 0.05, bead * 0.04 - 0.09, 0), Furniture.paint(MonkeyModel.FUR, 0.9))
				3:
					Furniture.banana(holder, spot, 0.22, 0.4)


static func _flask_shelf(holder: Node3D, rng: RandomNumberGenerator) -> void:
	for level: int in 2:
		var y: float = 1.35 + level * 0.5
		piece(holder, Vector3(1.5, 0.05, 0.28), Vector3(0, y, -0.12), Surfaces.of("crate", 1.0, Color(0.6, 0.5, 0.4)))
		for index: int in 6:
			if rng.randf() < 0.85:
				Furniture.flask(holder, Vector3(index * 0.24 - 0.6, y + 0.025, -0.13), rng.randi_range(0, 3), Color.from_hsv(rng.randf(), 0.8, 1.0), rng.randf_range(0.9, 1.25))


static func _clipboard(root: Node3D, doc: Dictionary) -> void:
	var step: Vector2i = doc["step"]
	var holder := Node3D.new()
	root.add_child(holder)
	holder.position = Lore.point_of(doc) + Vector3(step.x, 0, step.y) * 0.03
	holder.rotation.y = atan2(step.x, step.y)
	piece(holder, Vector3(0.52, 0.72, 0.03), Vector3(0, 1.5, -0.02), Furniture.paint(Color(0.35, 0.2, 0.1)))
	Furniture.poster(holder, "12_paper.jpg", Vector2(0.44, 0.62), Vector3(0, 1.48, -0.045), 0.35)
	piece(holder, Vector3(0.2, 0.06, 0.04), Vector3(0, 1.83, -0.05), Surfaces.of("plate", 1.0, STEEL))
	var lamp := SpotLight3D.new()
	lamp.position = Vector3(0, 2.4, -0.7)
	lamp.rotation = Vector3(-0.9, PI, 0)
	lamp.light_color = Color(1.0, 0.9, 0.7)
	lamp.light_energy = 2.5
	lamp.spot_range = 2.2
	lamp.spot_angle = 26.0
	holder.add_child(lamp)


## Под потолком: короб вентиляции, провода, цепи, качели из покрышек и таблички.
static func _ceiling(root: Node3D, area: Rect2i, room: StringName, rng: RandomNumberGenerator) -> void:
	var low := Vector3(area.position.x, 0, area.position.y) * LevelInfo.CELL
	var high := Vector3(area.end.x, 0, area.end.y) * LevelInfo.CELL
	var middle: Vector3 = (low + high) * 0.5
	var tin: Material = Surfaces.of("plate", 1.6, Color(0.6, 0.62, 0.64))
	var z: float = lerpf(low.z, high.z, 0.27)
	piece(root, Vector3(high.x - low.x, 0.55, 0.8), Vector3(middle.x, HEIGHT - 0.5, z), tin)
	for index: int in floori((high.x - low.x) / 3.0):
		var x: float = low.x + 1.5 + index * 3.0
		piece(root, Vector3(0.09, 0.62, 0.88), Vector3(x, HEIGHT - 0.5, z), Surfaces.of("rust", 1.0))
		if index % 2 == 0:
			piece(root, Vector3(0.8, 0.03, 0.5), Vector3(x + 1.4, HEIGHT - 0.79, z), Furniture.paint(Color(0.05, 0.05, 0.05)))
	var black: Material = Furniture.paint(Color(0.05, 0.05, 0.055), 0.6)
	for index: int in 10:
		var spot := Vector3(rng.randf_range(low.x + 1.5, high.x - 1.5), HEIGHT, rng.randf_range(low.z + 1.5, high.z - 1.5))
		match index % 5:
			0, 1:
				# Провод провис дугой.
				var last: Vector3 = spot
				for step: int in range(1, 9):
					var part: float = step / 8.0
					var next: Vector3 = spot + Vector3(part * 3.2, -sin(part * PI) * 0.75, part * 0.8)
					var wire: MeshInstance3D = Furniture.tube(root, 0.018, 0.018, last.distance_to(next), (last + next) * 0.5, black)
					wire.quaternion = Quaternion(Vector3.UP, (next - last).normalized())
					last = next
			2:
				# Качели из покрышки: выше головы, проходу не мешают.
				pipe(root, spot, spot + Vector3.DOWN * 1.3, 0.015, Furniture.paint(Color(0.45, 0.33, 0.18), 0.9))
				var tyre := MeshInstance3D.new()
				var torus := TorusMesh.new()
				torus.inner_radius = 0.2
				torus.outer_radius = 0.42
				tyre.mesh = torus
				tyre.material_override = black
				tyre.position = spot + Vector3.DOWN * 1.68
				tyre.rotation = Vector3(PI * 0.5, rng.randf() * TAU, 0)
				tyre.layers = Types.LAYER_ACTORS
				root.add_child(tyre)
			3:
				for link: int in 14:
					var ring := MeshInstance3D.new()
					var torus := TorusMesh.new()
					torus.inner_radius = 0.03
					torus.outer_radius = 0.055
					ring.mesh = torus
					ring.material_override = Surfaces.of("rust", 1.0)
					ring.position = spot + Vector3.DOWN * link * 0.09
					ring.rotation = Vector3(PI * 0.5, link * PI * 0.5, 0)
					ring.layers = Types.LAYER_ACTORS
					root.add_child(ring)
			4:
				# Оторванный плафон болтается на проводе.
				pipe(root, spot, spot + Vector3.DOWN * 0.9, 0.012, black)
				var lamp: MeshInstance3D = piece(root, Vector3(1.0, 0.08, 0.26), spot + Vector3.DOWN * 0.95, tin)
				lamp.rotation = Vector3(0.2, rng.randf() * TAU, 0.55)
	# Табличка с названием сектора посреди комнаты, читается с обеих сторон.
	piece(root, Vector3(3.6, 0.62, 0.06), Vector3(middle.x, HEIGHT - 0.75, middle.z), Furniture.paint(Color(0.06, 0.07, 0.08), 0.5))
	for side: float in [-1.0, 1.0]:
		pipe(root, Vector3(middle.x + side * 1.5, HEIGHT, middle.z), Vector3(middle.x + side * 1.5, HEIGHT - 0.45, middle.z), 0.02, black)
		var title := Label3D.new()
		title.text = LevelInfo.ROOM_NAMES[room]
		title.font_size = 72
		title.pixel_size = 0.0034
		title.modulate = LevelInfo.ROOM_COLORS[room]
		title.outline_size = 0
		title.double_sided = false
		title.position = Vector3(middle.x, HEIGHT - 0.75, middle.z + side * 0.04)
		title.rotation.y = 0.0 if side > 0.0 else PI
		title.layers = Types.LAYER_ACTORS
		root.add_child(title)


## Разметка пола: полосы по кругу зала, стоки и кабели.
static func _floor_marks(root: Node3D, area: Rect2i, room: StringName) -> void:
	var middle := Vector3(area.position.x + area.size.x * 0.5, 0, area.position.y + area.size.y * 0.5) * LevelInfo.CELL
	var color: Color = LevelInfo.ROOM_COLORS[room].darkened(0.35)
	var line: Material = Furniture.paint(Color(color, 0.55), 0.8)
	var half := Vector2(area.size.x - 5.0, area.size.y - 5.0) * LevelInfo.CELL * 0.5
	for side: float in [-1.0, 1.0]:
		piece(root, Vector3(half.x * 2.0, 0.006, 0.14), middle + Vector3(0, 0.004, side * half.y), line)
		piece(root, Vector3(0.14, 0.006, half.y * 2.0), middle + Vector3(side * half.x, 0.004, 0), line)
		piece(root, Vector3(0.9, 0.012, 0.9), middle + Vector3(side * half.x * 0.55, 0.004, half.y * 0.4), Surfaces.of("tread", 0.7, Color(0.35, 0.35, 0.36)))
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.75
	torus.outer_radius = 1.95
	ring.mesh = torus
	ring.scale.y = 0.03
	ring.position = middle + Vector3.UP * 0.004
	ring.material_override = line
	ring.layers = Types.LAYER_ACTORS
	root.add_child(ring)
	for index: int in 9:
		var along: float = index / 8.0
		var from: Vector3 = middle + Vector3(lerpf(-half.x, half.x, along), 0.02, half.y + 0.6 + sin(index * 1.7) * 0.35)
		var next: Vector3 = middle + Vector3(lerpf(-half.x, half.x, along + 0.125), 0.02, half.y + 0.6 + sin((index + 1) * 1.7) * 0.35)
		var cable: MeshInstance3D = Furniture.tube(root, 0.025, 0.025, from.distance_to(next), (from + next) * 0.5, Furniture.paint(Color(0.06, 0.06, 0.07), 0.5))
		cable.quaternion = Quaternion(Vector3.UP, (next - from).normalized())


## Разлетевшиеся отчёты.
static func _papers(root: Node3D, level: LevelInfo, area: Rect2i, rng: RandomNumberGenerator, count: int) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(0.24, 0.34)
	multi.mesh = sheet
	multi.instance_count = count
	for index: int in count:
		var point := Vector3(rng.randf_range(area.position.x + 0.15, area.end.x - 0.15), 0, rng.randf_range(area.position.y + 0.15, area.end.y - 0.15)) * LevelInfo.CELL
		point.y = 0.012 + index * 0.0004 if level.is_walkable(point) else -1.0
		var turn := Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, rng.randf_range(-0.05, 0.05))
		multi.set_instance_transform(index, Transform3D(turn, point))
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = (Furniture.poster(root, "12_paper.jpg", Vector2.ONE * 0.01, Vector3(0, -5, 0))).material_override
	node.layers = Types.LAYER_ACTORS
	root.add_child(node)


## Мелочь под ногами: осколки, пролитые колбы, шприцы, кожура, пятна крови.
static func _debris(root: Node3D, level: LevelInfo, area: Rect2i, rng: RandomNumberGenerator) -> void:
	for index: int in 30:
		var point := Vector3(rng.randf_range(area.position.x + 0.2, area.end.x - 0.2), 0, rng.randf_range(area.position.y + 0.2, area.end.y - 0.2)) * LevelInfo.CELL
		if not level.is_walkable(point):
			continue
		var color: Color = Color.from_hsv(rng.randf(), 0.8, 1.0)
		match index % 5:
			0:
				for shard: int in 7:
					var glass: MeshInstance3D = piece(root, Vector3(0.09, 0.008, 0.05), point + Vector3(rng.randf_range(-0.3, 0.3), 0.02, rng.randf_range(-0.3, 0.3)), Furniture.paint(Color(0.8, 0.97, 1.0, 0.45), 0.03))
					glass.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, 0)
				Furniture.ball(root, Vector3(0.6, 0.012, 0.45), point, Furniture.paint(Color(color, 0.8), 0.05, 0.5))
			1:
				var holder := Node3D.new()
				root.add_child(holder)
				holder.position = point + Vector3(0, 0.08, 0)
				holder.rotation = Vector3(PI * 0.5, 0, rng.randf() * TAU)
				Furniture.flask(holder, Vector3.ZERO, 0, color, 1.1)
			2:
				var syringe: MeshInstance3D = Furniture.tube(root, 0.025, 0.025, 0.2, point + Vector3.UP * 0.03, Furniture.paint(Color(0.9, 1.0, 1.0, 0.6), 0.1))
				syringe.rotation = Vector3(PI * 0.5, rng.randf() * TAU, 0)
			3:
				if Surfaces.detailed:
					var blood := Decal.new()
					blood.texture_albedo = load("res://assets/posters/blood.svg") as Texture2D
					blood.size = Vector3(1, 0, 1) * rng.randf_range(1.0, 2.4) + Vector3.UP * 0.5
					blood.position = point
					blood.rotation.y = rng.randf() * TAU
					blood.cull_mask = Types.LAYER_WORLD
					root.add_child(blood)
			4:
				Furniture.banana(root, point + Vector3.UP * 0.06, 0.4, rng.randf() * TAU)


static func _screen(holder: Node3D, size: Vector2, point: Vector3, color: Color, random_seed: int) -> void:
	var part := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	part.mesh = quad
	part.position = point
	part.rotation.y = PI
	part.layers = Types.LAYER_ACTORS
	var material := ShaderMaterial.new()
	material.shader = load("res://levels/screen.gdshader") as Shader
	material.set_shader_parameter("tint", color)
	material.set_shader_parameter("variant", float(random_seed % 97))
	part.material_override = material
	holder.add_child(part)


static func _airlock_door(root: Node3D) -> void:
	var area: Rect2i = LevelInfo.ROOMS[LevelInfo.AIRLOCK]
	var holder := Node3D.new()
	root.add_child(holder)
	holder.position = Vector3((area.position.x + area.size.x * 0.5) * LevelInfo.CELL, 0, area.end.y * LevelInfo.CELL - 0.17)
	piece(holder, Vector3(4.4, 3.2, 0.2), Vector3(0, 1.6, 0), Surfaces.of("rust", 2.0, Color(0.7, 0.72, 0.75)))
	for side: float in [-1.0, 1.0]:
		piece(holder, Vector3(1.85, 2.75, 0.14), Vector3(side * 0.95, 1.42, -0.12), Surfaces.of("painted", 1.8))
		piece(holder, Vector3(1.5, 0.12, 0.1), Vector3(side * 0.95, 1.2, -0.2), Surfaces.of("plate", 1.0, STEEL))
		for index: int in 6:
			var stripe: MeshInstance3D = Shapes.box(holder, Vector3(0.14, 0.42, 0.02), Vector3(side * (0.25 + index * 0.27), 0.32, -0.2),
					Color(0.95, 0.65, 0.08) if index % 2 == 0 else Color(0.06, 0.06, 0.07))
			stripe.rotation.z = 0.5
			stripe.layers = Types.LAYER_ACTORS
	var lamp: MeshInstance3D = Shapes.box(holder, Vector3(1.6, 0.12, 0.08), Vector3(0, 2.98, -0.14), Color(0.4, 0.8, 1.0))
	Shapes.glow(lamp, Color(0.4, 0.8, 1.0), 3.0)
	lamp.layers = Types.LAYER_ACTORS


static func _grime(root: Node3D, area: Rect2i, rng: RandomNumberGenerator, count: int) -> void:
	if not Surfaces.detailed:
		return
	for index: int in count:
		var decal := Decal.new()
		var wet: bool = index % 2 == 0
		var size: float = rng.randf_range(1.6, 3.6)
		decal.size = Vector3(size, 0.5, size)
		decal.texture_albedo = _stain("wet" if wet else "dirt")
		if wet:
			decal.texture_orm = _stain("shine")
		decal.modulate = Color(0.035, 0.04, 0.04) if wet else Color(0.1, 0.075, 0.05)
		decal.albedo_mix = 0.75 if wet else 0.8
		decal.position = Vector3(rng.randf_range(area.position.x + 0.8, area.end.x - 0.8), 0, rng.randf_range(area.position.y + 0.8, area.end.y - 0.8)) * LevelInfo.CELL
		decal.rotation.y = rng.randf() * TAU
		decal.cull_mask = Types.LAYER_WORLD
		decal.distance_fade_enabled = true
		decal.distance_fade_begin = 22.0
		root.add_child(decal)


static func _stain(kind: String) -> Texture2D:
	if _stains.has(kind):
		return _stains[kind]
	var noise := FastNoiseLite.new()
	noise.frequency = 0.022 if kind != "dirt" else 0.05
	var image := Image.create(128, 128, true, Image.FORMAT_RGBA8)
	for y: int in 128:
		for x: int in 128:
			var away: float = Vector2(x - 64, y - 64).length() / 64.0
			var amount: float = noise.get_noise_2d(x, y) + 0.55 - away * away * 1.1
			var alpha: float = smoothstep(0.0, 0.12, amount) if kind != "dirt" else clampf(amount, 0.0, 1.0) * 0.9
			# Для блеска: затенения нет, шероховатость почти ноль, металла нет.
			image.set_pixel(x, y, Color(1, 0.06, 0, alpha) if kind == "shine" else Color(1, 1, 1, alpha))
	image.generate_mipmaps()
	_stains[kind] = ImageTexture.create_from_image(image)
	return _stains[kind]
