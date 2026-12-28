class_name Dressing
extends RefCounted
## Обстановка без столкновений: трубы, пульты, рамы проёмов, грязь.
## Почти всё лежит на слое, которого слепая не видит; рамы проёмов видит и она.

const HEIGHT: float = 3.4
const STEEL: Color = Color(0.55, 0.58, 0.62)

static var _poster_index: int = 0
static var _stains: Dictionary[String, Texture2D] = {}


static func build(root: Node3D, level: LevelInfo) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	_poster_index = 0
	for corridor: Rect2i in LevelInfo.CORRIDORS:
		_ceiling_pipes(root, corridor)
		_grime(root, corridor, rng, 2)
		_wall_items(root, level, corridor, &"", rng)
		_papers(root, level, corridor, rng, 7)
		for room: StringName in LevelInfo.ROOMS:
			_doorway(root, corridor, room)
	for room: StringName in LevelInfo.ROOMS:
		_beams(root, LevelInfo.ROOMS[room])
		_grime(root, LevelInfo.ROOMS[room], rng, 7)
		_wall_items(root, level, LevelInfo.ROOMS[room], room, rng)
		_papers(root, level, LevelInfo.ROOMS[room], rng, 26)
		_debris(root, level, LevelInfo.ROOMS[room], rng)
	_airlock_door(root)
	for doc: Dictionary in Lore.DOCS:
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
	for doc: Dictionary in Lore.DOCS:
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
	match rng.randi_range(0, 13) if room != &"" else [5, 6, 7, 9, 10, 1, 11][rng.randi_range(0, 6)]:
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
	var ids: Array[String] = ["01_sneeze", "02_signs", "03_serum", "04_worker", "05_days", "06_feed", "07_wash", "08_lost"]
	var part: MeshInstance3D = Furniture.poster(holder, ids[_poster_index % ids.size()] + ".jpg", Vector2(0.86, 1.2), Vector3(0, 1.85, -0.03))
	_poster_index += 1
	part.rotation.z = rng.randf_range(-0.07, 0.07)
	if rng.randf() < 0.35:
		Furniture.poster(holder, "blood.svg", Vector2(0.9, 0.9), Vector3(rng.randf_range(-0.4, 0.4), 1.5, -0.036))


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
	for index: int in 16:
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
