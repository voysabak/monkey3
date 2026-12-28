class_name Dressing
extends RefCounted
## Обстановка без столкновений: трубы, пульты, рамы проёмов, грязь.
## Почти всё лежит на слое, которого слепая не видит; рамы проёмов видит и она.

const HEIGHT: float = 3.4
const STEEL: Color = Color(0.55, 0.58, 0.62)

static var _stains: Dictionary[String, Texture2D] = {}


static func build(root: Node3D, level: LevelInfo) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for corridor: Rect2i in LevelInfo.CORRIDORS:
		_ceiling_pipes(root, corridor)
		_grime(root, corridor, rng, 2)
		for room: StringName in LevelInfo.ROOMS:
			_doorway(root, corridor, room)
	for room: StringName in LevelInfo.ROOMS:
		_beams(root, LevelInfo.ROOMS[room])
		_grime(root, LevelInfo.ROOMS[room], rng, 7)
		_wall_items(root, level, room, rng)
	_airlock_door(root)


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


static func _wall_items(root: Node3D, level: LevelInfo, room: StringName, rng: RandomNumberGenerator) -> void:
	var area: Rect2i = LevelInfo.ROOMS[room]
	for x: int in range(area.position.x, area.end.x):
		for y: int in range(area.position.y, area.end.y):
			for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var cell := Vector2i(x, y)
				if level.is_floor(cell + step) or rng.randf() > 0.62:
					continue
				var holder := Node3D.new()
				root.add_child(holder)
				holder.position = LevelInfo.to_world(cell) + Vector3(step.x, 0, step.y) * (LevelInfo.CELL * 0.5 - 0.17)
				# Лицом в комнату: -Z держателя смотрит от стены.
				holder.rotation.y = atan2(step.x, step.y)
				_wall_item(holder, room, rng)


static func _wall_item(holder: Node3D, room: StringName, rng: RandomNumberGenerator) -> void:
	var color: Color = LevelInfo.ROOM_COLORS[room]
	var steel: Material = Surfaces.of("plate", 1.0, STEEL)
	match rng.randi_range(0, 4):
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
