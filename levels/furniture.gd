class_name Furniture
extends RefCounted
## Крупная обстановка в занятых клетках. Лицом повёрнута в комнату (-Z держателя).
## Главные объёмы лежат на слое мира: их рисует и эхо слепой.

const W: int = Types.LAYER_WORLD
const STEEL: Color = Color(0.6, 0.63, 0.66)

static var _paints: Dictionary[String, StandardMaterial3D] = {}


static func build(root: Node3D, kind: StringName, base: Vector3, toward: Vector3) -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	holder.position = base
	var offset: Vector3 = toward - base
	holder.rotation.y = snappedf(atan2(-offset.x, -offset.z), PI * 0.5)
	match kind:
		&"bench": _bench(holder)
		&"fridge": _fridge(holder)
		&"vending": _vending(holder)
		&"servers": _servers(holder)
		&"generator": _generator(holder)
		&"vat": _vat(holder)
		&"tank_monkey": _tank(holder, "monkey_head", Color(0.35, 1.0, 0.5), 1.5, 1.05)
		&"tank_hand": _tank(holder, "hunter_arm_r", Color(0.9, 0.75, 0.25), 0.85, 1.95)
		&"tank_head": _tank(holder, "hunter_head", Color(0.75, 0.35, 1.0), 0.95, 1.1)
		&"table": _operating_table(holder)
		&"rack": _rack(holder)
		&"forklift": _forklift(holder)
		&"robot": _robot(holder)
		&"suits": _suits(holder)
		&"shower": _shower(holder)
		&"shelf": _shelf(holder)
		&"desk": _desk(holder)
		&"copier": _copier(holder)
		&"stove": _stove(holder)
		&"dining": _dining(holder)
		&"centrifuge": _centrifuge(holder)
		&"gurney": _gurney(holder)
		&"wheel": _wheel(holder)
		&"bananas": _bananas(holder)
		_: push_error("Нет такой мебели: %s" % kind)


## Стекло операционной лампы: гаснет вместе со всем светом.
static func lamp_paint() -> StandardMaterial3D:
	return paint(Color(1.0, 0.98, 0.9), 0.3, 2.0)


## Одноцветный материал из общего запаса.
static func paint(color: Color, roughness: float = 0.5, glow: float = 0.0, metal: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s %s %s %s" % [color, roughness, glow, metal]
	if not _paints.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = roughness
		material.metallic = metal
		if color.a < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
		if glow > 0.0:
			material.emission_enabled = true
			material.emission = Color(color, 1.0)
			material.emission_energy_multiplier = glow
		_paints[key] = material
	return _paints[key]


static func box(root: Node3D, size: Vector3, point: Vector3, material: Material, layer: int = Types.LAYER_ACTORS) -> MeshInstance3D:
	return Dressing.piece(root, size, point, material, layer)


static func tube(root: Node3D, low: float, high: float, height: float, point: Vector3, material: Material, layer: int = Types.LAYER_ACTORS) -> MeshInstance3D:
	var part: MeshInstance3D = Shapes.cylinder(root, low, height, point, Color.WHITE)
	var mesh: CylinderMesh = part.mesh
	mesh.top_radius = high
	mesh.radial_segments = 20
	part.material_override = material
	part.layers = layer
	return part


static func ball(root: Node3D, size: Vector3, point: Vector3, material: Material) -> MeshInstance3D:
	var part: MeshInstance3D = Shapes.ball(root, size, point, Color.WHITE)
	part.material_override = material
	part.layers = Types.LAYER_ACTORS
	return part


## Стеклянная посуда: 0 — колба, 1 — круглая колба, 2 — пробирки, 3 — мензурка.
static func flask(root: Node3D, point: Vector3, kind: int, color: Color, size: float = 1.0) -> void:
	var glass: Material = paint(Color(0.75, 0.95, 1.0, 0.22), 0.05)
	var liquid: Material = paint(color, 0.2, 0.7)
	var holder := Node3D.new()
	root.add_child(holder)
	holder.position = point
	holder.scale = Vector3.ONE * size
	match kind:
		0:
			tube(holder, 0.085, 0.025, 0.16, Vector3(0, 0.08, 0), glass)
			tube(holder, 0.025, 0.028, 0.08, Vector3(0, 0.2, 0), glass)
			tube(holder, 0.076, 0.045, 0.08, Vector3(0, 0.045, 0), liquid)
		1:
			ball(holder, Vector3.ONE * 0.18, Vector3(0, 0.13, 0), glass)
			tube(holder, 0.022, 0.026, 0.14, Vector3(0, 0.27, 0), glass)
			ball(holder, Vector3(0.155, 0.12, 0.155), Vector3(0, 0.11, 0), liquid)
			tube(holder, 0.07, 0.05, 0.04, Vector3(0, 0.02, 0), paint(Color(0.15, 0.15, 0.16)))
		2:
			box(holder, Vector3(0.34, 0.03, 0.09), Vector3(0, 0.13, 0), paint(Color(0.5, 0.36, 0.2)))
			box(holder, Vector3(0.34, 0.02, 0.09), Vector3(0, 0.01, 0), paint(Color(0.5, 0.36, 0.2)))
			for index: int in 5:
				var x: float = index * 0.066 - 0.132
				tube(holder, 0.02, 0.02, 0.2, Vector3(x, 0.12, 0), glass)
				var hue: Color = Color.from_hsv(fposmod(color.h + index * 0.13, 1.0), 0.8, 1.0)
				tube(holder, 0.016, 0.016, 0.06 + (index * 7 % 4) * 0.02, Vector3(x, 0.06, 0), paint(hue, 0.2, 0.7))
		3:
			tube(holder, 0.055, 0.055, 0.17, Vector3(0, 0.085, 0), glass)
			tube(holder, 0.049, 0.049, 0.09, Vector3(0, 0.05, 0), liquid)


static func poster(root: Node3D, id: String, size: Vector2, point: Vector3, glow: float = 0.0) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	part.mesh = quad
	part.position = point
	part.rotation.y = PI
	part.layers = Types.LAYER_ACTORS
	var key: String = "poster %s %s" % [id, glow]
	if not _paints.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_texture = load("res://assets/posters/" + id) as Texture2D
		material.roughness = 0.75
		if id.ends_with(".svg"):
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if glow > 0.0:
			material.emission_enabled = true
			material.emission_texture = material.albedo_texture
			material.emission_energy_multiplier = glow
		_paints[key] = material
	part.material_override = _paints[key]
	root.add_child(part)
	return part


static func _bench(h: Node3D) -> void:
	box(h, Vector3(1.8, 0.08, 1.1), Vector3(0, 0.95, 0.3), Surfaces.of("plate", 1.0, STEEL), W)
	box(h, Vector3(1.7, 0.85, 0.9), Vector3(0, 0.47, 0.35), Surfaces.of("painted", 1.2, Color(0.75, 0.85, 0.88)), W)
	for index: int in 3:
		box(h, Vector3(0.5, 0.3, 0.03), Vector3(index * 0.56 - 0.56, 0.66, -0.12), Surfaces.of("plate", 1.0, Color(0.5, 0.55, 0.58)))
	box(h, Vector3(1.8, 0.05, 0.35), Vector3(0, 1.62, 0.72), Surfaces.of("plate", 1.0, STEEL))
	for side: float in [-0.85, 0.85]:
		box(h, Vector3(0.05, 0.7, 0.3), Vector3(side, 1.3, 0.72), Surfaces.of("plate", 1.0, STEEL))
	for index: int in 5:
		flask(h, Vector3(index * 0.36 - 0.7, 1.65, 0.72), index % 4, Color.from_hsv(index * 0.21, 0.85, 1.0), 1.15)
	flask(h, Vector3(-0.65, 0.99, 0.1), 0, Color(0.3, 1.0, 0.4), 1.5)
	flask(h, Vector3(-0.3, 0.99, 0.3), 1, Color(1.0, 0.3, 0.7), 1.3)
	flask(h, Vector3(-0.1, 0.99, -0.02), 2, Color(0.2, 0.7, 1.0), 1.2)
	# Микроскоп.
	var dark: Material = paint(Color(0.09, 0.1, 0.11), 0.3)
	box(h, Vector3(0.2, 0.04, 0.28), Vector3(0.5, 1.01, 0.1), dark)
	box(h, Vector3(0.05, 0.34, 0.06), Vector3(0.5, 1.18, 0.22), dark)
	tube(h, 0.03, 0.035, 0.26, Vector3(0.5, 1.28, 0.08), paint(Color(0.85, 0.87, 0.9), 0.25)).rotation.x = -0.35
	box(h, Vector3(0.13, 0.02, 0.13), Vector3(0.5, 1.12, 0.07), dark)
	# Перевёрнутая колба и лужица.
	ball(h, Vector3(0.5, 0.012, 0.3), Vector3(0.15, 1.0, -0.1), paint(Color(0.3, 1.0, 0.4, 0.8), 0.05, 0.6))


static func _fridge(h: Node3D) -> void:
	box(h, Vector3(1.5, 2.3, 0.9), Vector3(0, 1.15, 0.4), paint(Color(0.8, 0.84, 0.85), 0.3), W)
	box(h, Vector3(1.3, 1.9, 0.03), Vector3(0, 1.25, -0.06), paint(Color(0.6, 0.9, 1.0, 0.25), 0.05))
	for shelf: int in 4:
		box(h, Vector3(1.3, 0.03, 0.12), Vector3(0, 0.5 + shelf * 0.45, -0.02), paint(Color(0.9, 1.0, 1.0), 0.4, 0.5))
		for index: int in 5:
			flask(h, Vector3(index * 0.25 - 0.5, 0.52 + shelf * 0.45, -0.1), (index + shelf) % 4, Color.from_hsv(fposmod(shelf * 0.27 + index * 0.05, 1.0), 0.8, 1.0), 0.95)
	poster(h, "03_serum.jpg", Vector2(0.3, 0.42), Vector3(0.45, 2.0, -0.09))


static func _vending(h: Node3D) -> void:
	box(h, Vector3(1.45, 2.2, 0.9), Vector3(0, 1.1, 0.4), paint(Color(0.85, 0.6, 0.05), 0.35), W)
	poster(h, "09_vending.jpg", Vector2(1.35, 1.95), Vector3(0, 1.15, -0.07), 0.55)
	for index: int in 3:
		banana(h, Vector3(index * 0.3 - 0.3, 0.06, -0.45 - index * 0.1), 0.4, index * 1.3)


static func banana(h: Node3D, point: Vector3, size: float, turn: float) -> void:
	var part: MeshInstance3D = Surfaces.model(h, "banana", Surfaces.skin(0.4, 0.3, 0.5))
	part.position = point
	part.rotation = Vector3(PI * 0.5, turn, 0)
	part.scale = Vector3.ONE * size
	part.layers = Types.LAYER_ACTORS


static func _servers(h: Node3D) -> void:
	for unit: int in 2:
		var x: float = unit * 0.85 - 0.42
		box(h, Vector3(0.8, 2.5, 0.95), Vector3(x, 1.25, 0.35), paint(Color(0.07, 0.08, 0.09), 0.35), W)
		for row: int in 11:
			box(h, Vector3(0.7, 0.14, 0.03), Vector3(x, 0.35 + row * 0.19, -0.13), paint(Color(0.16, 0.17, 0.19), 0.3, 0.0, 0.6))
			for light: int in 4:
				var color: Color = [Color(0.2, 1.0, 0.4), Color(1.0, 0.3, 0.1), Color(0.2, 0.6, 1.0)][(row * 5 + light * 3 + unit) % 3]
				box(h, Vector3(0.03, 0.03, 0.01), Vector3(x - 0.28 + light * 0.07, 0.35 + row * 0.19, -0.15), paint(color, 0.4, 3.0))
	for index: int in 4:
		Dressing.pipe(h, Vector3(index * 0.3 - 0.45, 2.5, 0.4), Vector3(index * 0.3 - 0.45, LevelBuilder.WALL_HEIGHT, 0.4), 0.03, paint(Color(0.1, 0.1, 0.12)))


static func _generator(h: Node3D) -> void:
	box(h, Vector3(1.8, 0.3, 1.5), Vector3(0, 0.15, 0.1), Surfaces.of("tread", 1.0, Color(0.7, 0.7, 0.7)), W)
	var drum: MeshInstance3D = tube(h, 0.55, 0.55, 1.5, Vector3(0, 0.95, 0.15), Surfaces.of("rust", 1.2, Color(1.0, 0.85, 0.5)), W)
	drum.rotation.z = PI * 0.5
	for index: int in 5:
		var ring: MeshInstance3D = tube(h, 0.6, 0.6, 0.07, Vector3(index * 0.33 - 0.66, 0.95, 0.15), Surfaces.of("plate", 1.0, Color(0.5, 0.5, 0.5)))
		ring.rotation.z = PI * 0.5
	for index: int in 3:
		var dial: MeshInstance3D = tube(h, 0.12, 0.12, 0.05, Vector3(index * 0.35 - 0.35, 1.72, -0.12), paint(Color(0.95, 0.95, 0.88), 0.3, 0.25))
		dial.rotation.x = PI * 0.5
		box(h, Vector3(0.015, 0.09, 0.01), Vector3(index * 0.35 - 0.35, 1.74, -0.15), paint(Color(0.9, 0.1, 0.05))).rotation.z = index * 0.9 - 1.0
	box(h, Vector3(1.1, 0.34, 0.12), Vector3(0, 1.72, -0.04), Surfaces.of("painted", 1.0))
	Dressing.pipe(h, Vector3(0.6, 1.2, 0.3), Vector3(0.6, LevelBuilder.WALL_HEIGHT, 0.3), 0.11, Surfaces.of("rust", 1.2))


static func _vat(h: Node3D) -> void:
	tube(h, 0.85, 0.85, 1.3, Vector3(0, 0.65, 0.05), Surfaces.of("rust", 1.3, Color(0.9, 0.95, 0.9)), W)
	tube(h, 0.76, 0.76, 0.02, Vector3(0, 1.28, 0.05), paint(Color(0.45, 1.0, 0.1), 0.1, 1.6))
	for index: int in 9:
		ball(h, Vector3.ONE * (0.08 + index % 3 * 0.06), Vector3(cos(index * 2.4) * 0.5, 1.29, 0.05 + sin(index * 2.4) * 0.5), paint(Color(0.55, 1.0, 0.2), 0.1, 1.6))
	poster(h, "06_feed.jpg", Vector2(0.42, 0.6), Vector3(0, 0.75, -0.83))
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.8, 0)
	light.light_color = Color(0.5, 1.0, 0.2)
	light.light_energy = 0.8
	light.omni_range = 4.0
	h.add_child(light)


## Аквариум с образцом: внутри плавает часть настоящей модели.
static func _tank(h: Node3D, specimen: String, color: Color, size: float, height: float) -> void:
	tube(h, 0.88, 0.82, 0.5, Vector3(0, 0.25, 0), Surfaces.of("rust", 1.2, Color(0.75, 0.78, 0.8)), W)
	tube(h, 0.82, 0.88, 0.4, Vector3(0, 3.0, 0), Surfaces.of("rust", 1.2, Color(0.75, 0.78, 0.8)), W)
	tube(h, 0.74, 0.74, 2.3, Vector3(0, 1.65, 0), paint(Color(color, 0.17), 0.04), W)
	var body: MeshInstance3D = Surfaces.model(h, specimen, Surfaces.skin(0.35, 0.8, 0.4))
	body.position = Vector3(0, height, 0)
	body.scale = Vector3.ONE * size
	body.rotation = Vector3(0.25, 0.4, 0.2)
	body.layers = Types.LAYER_ACTORS
	for index: int in 4:
		Dressing.pipe(h, Vector3(index * 0.12 - 0.18, height + 0.3, 0.05), Vector3(index * 0.12 - 0.18, 2.85, 0.05), 0.018, paint(Color(0.1, 0.1, 0.1)))
	var bubbles := CPUParticles3D.new()
	bubbles.position.y = 0.6
	bubbles.amount = 22
	bubbles.lifetime = 3.2
	bubbles.preprocess = 3.0
	bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bubbles.emission_sphere_radius = 0.45
	bubbles.gravity = Vector3.ZERO
	bubbles.direction = Vector3.UP
	bubbles.spread = 3.0
	bubbles.initial_velocity_min = 0.5
	bubbles.initial_velocity_max = 0.7
	bubbles.scale_amount_min = 0.4
	var drop := SphereMesh.new()
	drop.radius = 0.03
	drop.height = 0.06
	drop.radial_segments = 8
	drop.rings = 4
	drop.material = paint(Color(color.lightened(0.6), 0.5), 0.05, 0.6)
	bubbles.mesh = drop
	bubbles.layers = Types.LAYER_ACTORS
	h.add_child(bubbles)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 0.8, -0.2)
	light.light_color = color
	light.light_energy = 1.5
	light.omni_range = 4.5
	h.add_child(light)


static func _operating_table(h: Node3D) -> void:
	box(h, Vector3(0.9, 0.14, 1.9), Vector3(0, 0.95, 0), paint(Color(0.35, 0.55, 0.5), 0.5), W)
	tube(h, 0.16, 0.12, 0.9, Vector3(0, 0.45, 0), Surfaces.of("plate", 1.0, STEEL), W)
	for z: float in [-0.55, 0.0, 0.55]:
		box(h, Vector3(0.96, 0.05, 0.09), Vector3(0, 1.03, z), paint(Color(0.25, 0.14, 0.07)))
	ball(h, Vector3(0.7, 0.01, 0.9), Vector3(0.05, 1.025, 0.2), paint(Color(0.28, 0.02, 0.03), 0.1))
	tube(h, 0.42, 0.28, 0.16, Vector3(0, 2.6, 0), paint(Color(0.8, 0.82, 0.84), 0.3))
	tube(h, 0.34, 0.34, 0.02, Vector3(0, 2.51, 0), lamp_paint())
	Dressing.pipe(h, Vector3(0, 2.65, 0), Vector3(0, LevelBuilder.WALL_HEIGHT, 0), 0.04, paint(Color(0.6, 0.6, 0.62)))
	box(h, Vector3(0.4, 0.04, 0.5), Vector3(0.68, 1.0, -0.4), Surfaces.of("plate", 1.0, STEEL))
	for index: int in 5:
		box(h, Vector3(0.02, 0.015, 0.26), Vector3(0.55 + index * 0.06, 1.03, -0.4), paint(Color(0.9, 0.9, 0.92), 0.15, 0.0, 0.8))


static func _rack(h: Node3D) -> void:
	var steel: Material = Surfaces.of("painted", 1.2)
	for x: float in [-0.85, 0.85]:
		for z: float in [0.0, 0.8]:
			box(h, Vector3(0.09, 3.0, 0.09), Vector3(x, 1.5, z), steel, W)
	for level: int in 4:
		var y: float = 0.25 + level * 0.82
		box(h, Vector3(1.8, 0.07, 0.95), Vector3(0, y, 0.4), Surfaces.of("rust", 1.2), W)
		for index: int in 3:
			var x: float = index * 0.56 - 0.56
			match (level * 2 + index) % 5:
				0:
					box(h, Vector3(0.48, 0.42, 0.55), Vector3(x, y + 0.25, 0.4), Surfaces.of("crate", 1.0, Color(0.75, 0.65, 0.5)))
				1:
					tube(h, 0.2, 0.2, 0.5, Vector3(x, y + 0.28, 0.4), Surfaces.of("painted", 0.9, Color(1.0, 0.6, 0.5)))
				2:
					flask(h, Vector3(x, y + 0.04, 0.2), 1, Color(0.3, 1.0, 0.5), 1.7)
					flask(h, Vector3(x + 0.18, y + 0.04, 0.4), 0, Color(1.0, 0.6, 0.1), 1.5)
				3:
					# Старый телевизор.
					box(h, Vector3(0.5, 0.42, 0.45), Vector3(x, y + 0.25, 0.4), paint(Color(0.3, 0.28, 0.25), 0.5))
					Dressing._screen(h, Vector2(0.38, 0.28), Vector3(x, y + 0.26, 0.16), Color(0.5, 0.9, 1.0), level * 13)
				4:
					for fruit: int in 3:
						banana(h, Vector3(x + fruit * 0.1 - 0.1, y + 0.1 + fruit * 0.05, 0.25), 0.42, 0.3 * fruit)


static func _forklift(h: Node3D) -> void:
	var yellow: Material = Surfaces.of("rust", 1.5, Color(1.4, 1.1, 0.35))
	var dark: Material = paint(Color(0.07, 0.07, 0.08), 0.6)
	box(h, Vector3(1.15, 0.6, 1.2), Vector3(0, 0.62, 0.25), yellow, W)
	box(h, Vector3(1.1, 0.45, 0.4), Vector3(0, 1.1, 0.7), yellow, W)
	box(h, Vector3(0.6, 0.12, 0.45), Vector3(0, 0.98, 0.25), dark)
	box(h, Vector3(0.6, 0.5, 0.1), Vector3(0, 1.25, 0.46), dark)
	for x: float in [-0.52, 0.52]:
		for z: float in [-0.25, 0.8]:
			box(h, Vector3(0.06, 1.25, 0.06), Vector3(x, 1.65, z), dark)
			var wheel: MeshInstance3D = tube(h, 0.28, 0.28, 0.2, Vector3(x * 1.05, 0.28, z), dark, W)
			wheel.rotation.z = PI * 0.5
		box(h, Vector3(0.09, 2.3, 0.1), Vector3(x * 0.65, 1.2, -0.45), Surfaces.of("plate", 1.0, STEEL), W)
		box(h, Vector3(0.12, 0.05, 0.75), Vector3(x * 0.6, 0.12, -0.85), Surfaces.of("plate", 1.0, STEEL))
	box(h, Vector3(1.15, 0.07, 1.2), Vector3(0, 2.28, 0.28), yellow)
	tube(h, 0.09, 0.07, 0.14, Vector3(0.3, 2.38, 0.3), paint(Color(1.0, 0.5, 0.05), 0.3, 3.0))
	var steering := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.12
	ring.outer_radius = 0.16
	steering.mesh = ring
	steering.material_override = dark
	steering.position = Vector3(0, 1.3, -0.08)
	steering.rotation.x = 0.6
	steering.layers = Types.LAYER_ACTORS
	h.add_child(steering)
	poster(h, "05_days.jpg", Vector2(0.3, 0.42), Vector3(0.4, 0.65, -0.36))


## Робот-манипулятор, который так и не донёс банан.
static func _robot(h: Node3D) -> void:
	var orange: Material = paint(Color(0.95, 0.4, 0.05), 0.35)
	var dark: Material = paint(Color(0.1, 0.1, 0.11), 0.4)
	tube(h, 0.6, 0.5, 0.35, Vector3(0, 0.17, 0.2), Surfaces.of("tread", 1.0), W)
	tube(h, 0.32, 0.26, 0.5, Vector3(0, 0.6, 0.2), orange, W)
	var points: Array[Vector3] = [Vector3(0, 0.9, 0.2), Vector3(0, 1.95, 0.45), Vector3(0.05, 2.25, -0.5), Vector3(0.05, 1.75, -0.75)]
	for index: int in 3:
		var from: Vector3 = points[index]
		var to: Vector3 = points[index + 1]
		var arm: MeshInstance3D = tube(h, 0.15 - index * 0.03, 0.13 - index * 0.03, from.distance_to(to), (from + to) * 0.5, orange, W)
		arm.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
		ball(h, Vector3.ONE * (0.36 - index * 0.07), from, dark)
	ball(h, Vector3.ONE * 0.16, points[3], dark)
	for side: float in [-1.0, 1.0]:
		box(h, Vector3(0.03, 0.22, 0.07), points[3] + Vector3(side * 0.07, -0.13, 0), dark)
	banana(h, points[3] + Vector3(0, -0.25, 0), 0.45, 0.6)
	box(h, Vector3(0.5, 0.35, 0.1), Vector3(0.62, 1.1, -0.1), Surfaces.of("painted", 1.0))
	Dressing._screen(h, Vector2(0.42, 0.27), Vector3(0.62, 1.1, -0.16), Color(1.0, 0.5, 0.2), 41)


static func _suits(h: Node3D) -> void:
	Dressing.pipe(h, Vector3(-0.85, 2.1, 0.3), Vector3(0.85, 2.1, 0.3), 0.035, Surfaces.of("plate", 1.0, STEEL))
	box(h, Vector3(1.8, 2.5, 0.12), Vector3(0, 1.25, 0.75), Surfaces.of("plate", 1.4, Color(0.6, 0.62, 0.65)), W)
	for index: int in 3:
		var x: float = index * 0.58 - 0.58
		var suit: Material = paint([Color(0.95, 0.8, 0.1), Color(0.95, 0.8, 0.1), Color(0.9, 0.45, 0.1)][index], 0.55)
		ball(h, Vector3(0.44, 0.95, 0.3), Vector3(x, 1.35, 0.35), suit)
		ball(h, Vector3(0.32, 0.36, 0.3), Vector3(x, 1.95, 0.33), suit)
		ball(h, Vector3(0.22, 0.17, 0.1), Vector3(x, 1.96, 0.2), paint(Color(0.05, 0.07, 0.09), 0.05))
		tube(h, 0.06, 0.05, 0.08, Vector3(x, 1.82, 0.17), paint(Color(0.1, 0.1, 0.1))).rotation.x = PI * 0.5
		for side: float in [-1.0, 1.0]:
			ball(h, Vector3(0.14, 0.75, 0.15), Vector3(x + side * 0.22, 1.25, 0.33), suit)
			ball(h, Vector3(0.17, 0.85, 0.18), Vector3(x + side * 0.1, 0.65, 0.36), suit)


static func _shower(h: Node3D) -> void:
	tube(h, 0.85, 0.85, 0.12, Vector3(0, 0.06, 0), Surfaces.of("tread", 0.9), W)
	for side: float in [-1.0, 1.0]:
		box(h, Vector3(0.05, 2.5, 1.6), Vector3(side * 0.82, 1.3, 0), paint(Color(0.6, 0.9, 1.0, 0.25), 0.05), W)
	tube(h, 0.3, 0.12, 0.12, Vector3(0, 2.55, 0), Surfaces.of("plate", 0.8, STEEL))
	Dressing.pipe(h, Vector3(0, 2.6, 0), Vector3(0, LevelBuilder.WALL_HEIGHT, 0), 0.05, Surfaces.of("painted", 1.0))
	poster(h, "07_wash.jpg", Vector2(0.5, 0.7), Vector3(0, 1.6, 0.78))
	box(h, Vector3(1.6, 2.5, 0.05), Vector3(0, 1.3, 0.82), Surfaces.of("floor", 1.0, Color(0.9, 1.0, 1.0)), W)
	for index: int in 7:
		ball(h, Vector3.ONE * (0.12 + index % 3 * 0.07), Vector3(cos(index * 2.1) * 0.5, 0.15, sin(index * 2.1) * 0.5), paint(Color(0.95, 1.0, 1.0, 0.6), 0.1))


## Стеллаж архива: папки, банки и чей-то череп.
static func _shelf(h: Node3D) -> void:
	var wood: Material = Surfaces.of("crate", 1.2, Color(0.5, 0.36, 0.25))
	box(h, Vector3(1.8, 2.9, 0.08), Vector3(0, 1.45, 0.75), wood, W)
	for side: float in [-0.88, 0.88]:
		box(h, Vector3(0.07, 2.9, 0.75), Vector3(side, 1.45, 0.4), wood, W)
	for level: int in 6:
		var y: float = 0.12 + level * 0.54
		box(h, Vector3(1.75, 0.05, 0.75), Vector3(0, y, 0.4), wood, W)
		if level == 5:
			continue
		var x: float = -0.8
		var index: int = level * 3
		while x < 0.72:
			index += 1
			var kind: int = (index * 7 + level) % 11
			if kind == 0:
				flask(h, Vector3(x + 0.12, y + 0.03, 0.2), 3, Color(0.8, 0.9, 0.3), 1.6)
				x += 0.28
			elif kind == 5:
				box(h, Vector3(0.32, 0.26, 0.36), Vector3(x + 0.17, y + 0.16, 0.25), Surfaces.of("crate", 1.0, Color(0.85, 0.7, 0.5)))
				x += 0.37
			else:
				var tall: float = 0.3 + (index * 5 % 4) * 0.04
				var color: Color = [Color(0.45, 0.12, 0.1), Color(0.12, 0.25, 0.4), Color(0.7, 0.6, 0.35), Color(0.15, 0.35, 0.2), Color(0.75, 0.72, 0.65)][index % 5]
				var folder: MeshInstance3D = box(h, Vector3(0.065, tall, 0.3), Vector3(x + 0.04, y + 0.03 + tall * 0.5, 0.22), paint(color, 0.85))
				folder.rotation.z = -0.14 if kind == 3 else 0.0
				x += 0.075 if kind != 3 else 0.13


static func _desk(h: Node3D) -> void:
	var wood: Material = Surfaces.of("crate", 1.4, Color(0.55, 0.4, 0.3))
	box(h, Vector3(1.75, 0.07, 0.95), Vector3(0, 0.82, 0.3), wood, W)
	for side: float in [-0.62, 0.62]:
		box(h, Vector3(0.45, 0.78, 0.85), Vector3(side, 0.4, 0.32), Surfaces.of("painted", 1.2, Color(0.7, 0.72, 0.7)), W)
		for drawer: int in 3:
			box(h, Vector3(0.38, 0.2, 0.02), Vector3(side, 0.18 + drawer * 0.24, -0.12), Surfaces.of("plate", 1.0, STEEL))
	box(h, Vector3(0.6, 0.45, 0.45), Vector3(-0.4, 1.1, 0.45), paint(Color(0.75, 0.72, 0.62), 0.5))
	Dressing._screen(h, Vector2(0.48, 0.34), Vector3(-0.4, 1.12, 0.21), Color(0.4, 1.0, 0.6), 77)
	box(h, Vector3(0.5, 0.03, 0.17), Vector3(-0.4, 0.87, 0.02), paint(Color(0.2, 0.2, 0.2)))
	# Лампа, кружка и гора бумаг.
	tube(h, 0.1, 0.1, 0.03, Vector3(0.65, 0.87, 0.5), paint(Color(0.1, 0.3, 0.15)))
	tube(h, 0.015, 0.015, 0.4, Vector3(0.65, 1.06, 0.5), paint(Color(0.7, 0.6, 0.3), 0.2, 0.0, 0.8))
	tube(h, 0.16, 0.07, 0.13, Vector3(0.65, 1.28, 0.42), paint(Color(0.15, 0.5, 0.25), 0.3, 0.8))
	tube(h, 0.05, 0.05, 0.11, Vector3(0.12, 0.91, 0.1), paint(Color(0.9, 0.3, 0.2), 0.3))
	for index: int in 7:
		box(h, Vector3(0.24, 0.012, 0.32), Vector3(0.32, 0.865 + index * 0.013, 0.2), paint(Color(0.9, 0.88, 0.8), 0.9)).rotation.y = sin(index * 2.0) * 0.3


static func _copier(h: Node3D) -> void:
	box(h, Vector3(1.3, 1.05, 0.9), Vector3(0, 0.52, 0.3), paint(Color(0.72, 0.73, 0.7), 0.5), W)
	box(h, Vector3(1.2, 0.08, 0.8), Vector3(0, 1.1, 0.32), paint(Color(0.2, 0.22, 0.24)), W).rotation.x = -0.25
	box(h, Vector3(1.0, 0.02, 0.6), Vector3(0, 1.065, 0.25), paint(Color(0.5, 1.0, 0.7), 0.1, 2.2))
	for index: int in 8:
		# Кто-то откопировал свой хвост восемьдесят раз.
		poster(h, "12_paper.jpg", Vector2(0.24, 0.32), Vector3(sin(index * 2.3) * 0.5, 0.03 + index * 0.004, -0.45 + cos(index * 1.9) * 0.2)).rotation = Vector3(-PI * 0.5, index * 1.1, 0)


static func _stove(h: Node3D) -> void:
	box(h, Vector3(1.75, 0.95, 1.0), Vector3(0, 0.47, 0.3), Surfaces.of("plate", 1.2, STEEL), W)
	for index: int in 3:
		tube(h, 0.2, 0.2, 0.03, Vector3(index * 0.55 - 0.55, 0.96, 0.25), paint(Color(1.0, 0.25, 0.05) if index == 1 else Color(0.1, 0.1, 0.1), 0.4, 2.5 if index == 1 else 0.0))
	tube(h, 0.26, 0.28, 0.4, Vector3(0, 1.18, 0.25), Surfaces.of("rust", 0.9, STEEL))
	tube(h, 0.25, 0.25, 0.02, Vector3(0, 1.36, 0.25), paint(Color(0.5, 0.9, 0.2), 0.1, 1.0))
	for side: float in [-1.0, 1.0]:
		banana(h, Vector3(side * 0.1, 1.42, 0.25), 0.4, side)
	box(h, Vector3(1.7, 0.5, 0.8), Vector3(0, 2.6, 0.4), Surfaces.of("rust", 1.2, STEEL), W)
	Dressing.pipe(h, Vector3(0, 2.8, 0.5), Vector3(0, LevelBuilder.WALL_HEIGHT, 0.5), 0.16, Surfaces.of("plate", 1.0, STEEL))
	for index: int in 5:
		tube(h, 0.01, 0.01, 0.35, Vector3(index * 0.3 - 0.6, 2.15, 0.1), paint(Color(0.8, 0.8, 0.82), 0.2, 0.0, 0.9))
		tube(h, 0.07, 0.04, 0.06, Vector3(index * 0.3 - 0.6, 1.96, 0.1), paint(Color(0.8, 0.8, 0.82), 0.2, 0.0, 0.9))


static func _dining(h: Node3D) -> void:
	box(h, Vector3(1.75, 0.07, 0.85), Vector3(0, 0.78, 0), paint(Color(0.9, 0.75, 0.35), 0.4), W)
	for side: float in [-1.0, 1.0]:
		box(h, Vector3(0.08, 0.76, 0.6), Vector3(side * 0.7, 0.38, 0), Surfaces.of("plate", 1.0, STEEL), W)
		box(h, Vector3(1.6, 0.06, 0.28), Vector3(0, 0.46, side * 0.75), paint(Color(0.75, 0.3, 0.12), 0.5), W)
		box(h, Vector3(0.42, 0.02, 0.3), Vector3(side * 0.45, 0.83, 0.1 * side), paint(Color(0.3, 0.5, 0.45), 0.4))
		tube(h, 0.1, 0.13, 0.04, Vector3(side * 0.45, 0.86, 0.1 * side), paint(Color(0.93, 0.93, 0.9), 0.2))
		ball(h, Vector3(0.18, 0.05, 0.18), Vector3(side * 0.45, 0.88, 0.1 * side), paint(Color(0.5, 0.85, 0.2), 0.1, 0.4))
	banana(h, Vector3(0, 0.86, -0.1), 0.45, 0.8)
	tube(h, 0.045, 0.04, 0.12, Vector3(0.12, 0.87, 0.25), paint(Color(0.9, 0.95, 1.0, 0.4), 0.05))


static func _centrifuge(h: Node3D) -> void:
	tube(h, 0.75, 0.65, 0.95, Vector3(0, 0.47, 0.05), paint(Color(0.85, 0.87, 0.88), 0.3), W)
	tube(h, 0.6, 0.6, 0.04, Vector3(0, 0.96, 0.05), paint(Color(0.12, 0.13, 0.14), 0.2))
	for index: int in 8:
		var turn: float = index * TAU / 8.0
		var vial: MeshInstance3D = tube(h, 0.035, 0.035, 0.26, Vector3(cos(turn) * 0.4, 1.05, 0.05 + sin(turn) * 0.4), paint(Color.from_hsv(index / 8.0, 0.85, 1.0), 0.15, 1.2))
		vial.rotation = Vector3(sin(turn) * -0.5, 0, cos(turn) * 0.5)
	var lid: MeshInstance3D = tube(h, 0.62, 0.62, 0.06, Vector3(0, 1.4, 0.7), paint(Color(0.7, 0.95, 1.0, 0.3), 0.05))
	lid.rotation.x = 1.25
	box(h, Vector3(0.5, 0.2, 0.05), Vector3(0, 0.65, -0.68), paint(Color(0.1, 0.12, 0.12)))
	Dressing._screen(h, Vector2(0.4, 0.14), Vector3(0, 0.65, -0.72), Color(1.0, 0.4, 0.2), 19)


## Каталка: под простынёй кто-то лежал. Хвост остался.
static func _gurney(h: Node3D) -> void:
	box(h, Vector3(0.85, 0.1, 1.8), Vector3(0, 0.75, 0), Surfaces.of("plate", 1.0, STEEL), W)
	for x: float in [-0.35, 0.35]:
		for z: float in [-0.75, 0.75]:
			tube(h, 0.025, 0.025, 0.65, Vector3(x, 0.4, z), Surfaces.of("plate", 1.0, STEEL))
			tube(h, 0.09, 0.09, 0.05, Vector3(x, 0.09, z), paint(Color(0.08, 0.08, 0.08))).rotation.z = PI * 0.5
	var sheet: Material = paint(Color(0.75, 0.78, 0.74), 0.95)
	ball(h, Vector3(0.75, 0.35, 1.0), Vector3(0, 0.85, 0.1), sheet)
	ball(h, Vector3(0.4, 0.36, 0.42), Vector3(0, 0.92, -0.6), sheet)
	box(h, Vector3(0.95, 0.45, 1.6), Vector3(0, 0.6, 0.05), sheet)
	ball(h, Vector3(0.4, 0.05, 0.5), Vector3(0.1, 1.02, 0.1), paint(Color(0.3, 0.02, 0.03), 0.3))
	for index: int in 9:
		ball(h, Vector3.ONE * 0.09, Vector3(0.2 + sin(index * 0.5) * 0.12, 0.72 - index * 0.06, 0.93), paint(MonkeyModel.FUR, 0.9))
	Dressing.pipe(h, Vector3(-0.55, 0, 0.6), Vector3(-0.55, 1.9, 0.6), 0.02, Surfaces.of("plate", 1.0, STEEL))
	ball(h, Vector3(0.2, 0.32, 0.1), Vector3(-0.5, 1.75, 0.6), paint(Color(0.5, 1.0, 0.3, 0.6), 0.1, 0.6))


## Беговое колесо для подопытных. Счётчик — 41 километр.
static func _wheel(h: Node3D) -> void:
	for side: float in [-0.35, 0.35]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.82
		torus.outer_radius = 0.9
		ring.mesh = torus
		ring.material_override = Surfaces.of("rust", 1.0, STEEL)
		ring.position = Vector3(0, 1.0, side)
		ring.rotation.x = PI * 0.5
		ring.layers = W
		h.add_child(ring)
	for index: int in 18:
		var turn: float = index * TAU / 18.0
		var bar: MeshInstance3D = tube(h, 0.022, 0.022, 0.72, Vector3(cos(turn) * 0.86, 1.0 + sin(turn) * 0.86, 0), Surfaces.of("plate", 1.0, STEEL), W)
		bar.rotation.x = PI * 0.5
	box(h, Vector3(0.12, 1.05, 0.12), Vector3(0, 0.5, 0.5), Surfaces.of("painted", 1.0), W)
	box(h, Vector3(0.12, 1.05, 0.12), Vector3(0, 0.5, -0.5), Surfaces.of("painted", 1.0), W)
	box(h, Vector3(0.5, 0.24, 0.08), Vector3(0, 0.45, -0.6), paint(Color(0.06, 0.07, 0.07)))
	var label := Label3D.new()
	label.text = "41 КМ"
	label.font_size = 48
	label.pixel_size = 0.003
	label.modulate = Color(1.0, 0.35, 0.15)
	label.position = Vector3(0, 0.45, -0.65)
	label.rotation.y = PI
	label.layers = Types.LAYER_ACTORS
	h.add_child(label)


static func _bananas(h: Node3D) -> void:
	for spot: Array in [[Vector3(-0.42, 0.35, 0.1), 0.0], [Vector3(0.45, 0.35, 0.15), 0.12], [Vector3(-0.05, 1.05, 0.2), -0.15]]:
		var point: Vector3 = spot[0]
		var crate: MeshInstance3D = box(h, Vector3(0.82, 0.62, 0.95), point, Surfaces.of("crate", 1.0, Color(0.95, 0.75, 0.45)), W)
		crate.rotation.y = spot[1]
		box(h, Vector3(0.5, 0.2, 0.01), point + Vector3(0, 0, -0.5), paint(Color(1.0, 0.8, 0.1), 0.7))
		for index: int in 4:
			banana(h, point + Vector3(index * 0.16 - 0.25, 0.36, sin(index * 2.0) * 0.2), 0.42, index * 0.9)
