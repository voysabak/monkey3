class_name LevelBuilder
extends RefCounted
## Строит лабораторию из LevelInfo: пол, стены, предметы, свет, вывески.

const WALL_HEIGHT: float = 4.2
const WALL_THICKNESS: float = 0.3
const FLOORS: Dictionary[StringName, String] = {
	LevelInfo.AIRLOCK: "tread", LevelInfo.HUB: "floor", LevelInfo.STORAGE: "ceiling",
	LevelInfo.REACTOR: "concrete", LevelInfo.ISOLATOR: "floor",
	LevelInfo.ARCHIVE: "ceiling", LevelInfo.CANTEEN: "floor",
}


static func build(level: LevelInfo) -> Node3D:
	var root := Node3D.new()
	root.name = "Laboratory"
	var floor_body: StaticBody3D = _body(root)
	var size := Vector3(LevelInfo.SIZE.x, 0.1, LevelInfo.SIZE.y) * LevelInfo.CELL
	_shape(floor_body, Vector3(size.x, 1.0, size.z), Vector3(size.x * 0.5, -0.5, size.z * 0.5))
	for id: StringName in LevelInfo.ROOMS:
		_floor_and_ceiling(root, LevelInfo.ROOMS[id], FLOORS[id])
		_room_light(root, id)
	for area: Rect2i in LevelInfo.CORRIDORS:
		_floor_and_ceiling(root, area, "tread")
		_corridor_light(root, area)
	_walls(root, level)
	_props(root)
	Dressing.build(root, level)
	_climb_marks(root, level)
	for index: int in LevelInfo.VENTS.size():
		_vent(root, index)
	return root


## Зелёные отпечатки лап на полу: здесь немая может залезть.
static func _climb_marks(root: Node3D, level: LevelInfo) -> void:
	for cell: Vector2i in LevelInfo.PERCHES:
		for side: Vector2i in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
			if level.is_cell_walkable(cell + side):
				_paw_print(root, LevelInfo.to_world(cell) + Vector3(side.x, 0, side.y) * 1.35, Vector3(-side.x, 0, -side.y))
				break


static func _paw_print(root: Node3D, point: Vector3, toward: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = point + Vector3.UP * 0.012
	holder.rotation.y = atan2(-toward.x, -toward.z)
	root.add_child(holder)
	for side: float in [-1.0, 1.0]:
		var spots: Array[Vector3] = [Vector3(0, 0.2, 0.05)]
		for toe: int in 4:
			spots.append(Vector3((toe - 1.5) * 0.06, 0.07, -0.1 - (0.03 if toe in [1, 2] else 0.0)))
		for spot: Vector3 in spots:
			var mark: MeshInstance3D = Shapes.ball(holder, Vector3(spot.y, 0.012, spot.y), Vector3(side * 0.19 + spot.x, 0, spot.z - side * 0.12), Types.ROLE_COLORS[Types.Role.MUTE])
			Shapes.glow(mark, Types.ROLE_COLORS[Types.Role.MUTE], 1.2)
			mark.layers = Types.LAYER_ACTORS


## Жестяная труба над потолком с двумя открытыми люками.
static func _vent(root: Node3D, index: int) -> void:
	var length: float = LevelInfo.vent_length(index)
	var holder := Node3D.new()
	holder.position = LevelInfo.vent_point(index, length * 0.5)
	var along: Vector3 = LevelInfo.vent_direction(index)
	holder.rotation.y = atan2(-along.x, -along.z)
	root.add_child(holder)
	var tin: Material = Surfaces.of("plate", 1.0, Color(0.6, 0.63, 0.66))
	for side: float in [-1.0, 1.0]:
		Dressing.piece(holder, Vector3(0.08, 1.4, length + 1.6), Vector3(side * 0.75, 0.65, 0), tin)
		Dressing.piece(holder, Vector3(1.5, 0.08, length + 1.6), Vector3(0, 0.65 + side * 0.7, 0), tin)
		Dressing.piece(holder, Vector3(1.5, 1.4, 0.08), Vector3(0, 0.65, side * (length * 0.5 + 0.8)), tin)
	var ribs: int = roundi(length / 2.0)
	for rib: int in ribs:
		var z: float = (float(rib) / (ribs - 1) - 0.5) * length
		for side: float in [-1.0, 1.0]:
			Dressing.piece(holder, Vector3(0.06, 1.3, 0.12), Vector3(side * 0.7, 0.65, z), Surfaces.of("rust", 1.0))
		if rib % 4 == 2:
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(0, 1.15, z)
			lamp.light_color = Types.ROLE_COLORS[Types.Role.MUTE].lerp(Color.WHITE, 0.4)
			lamp.light_energy = 0.8
			lamp.omni_range = 4.5
			holder.add_child(lamp)
			Shapes.glow(Shapes.box(holder, Vector3(0.3, 0.03, 0.1), Vector3(0, 1.3, z), Color.WHITE), lamp.light_color, 4.0)
	Furniture.banana(holder, Vector3(0.45, 0.05, length * 0.18), 0.45, 0.8)
	for cell: Vector2i in LevelInfo.VENTS[index]:
		var hatch := Node3D.new()
		hatch.position = LevelInfo.to_world(cell) + Vector3.UP * (WALL_HEIGHT - 0.03)
		root.add_child(hatch)
		Dressing.piece(hatch, Vector3(1.3, 0.06, 1.3), Vector3.ZERO, Surfaces.of("rust", 1.0))
		Dressing.piece(hatch, Vector3(1.1, 0.07, 1.1), Vector3.DOWN * 0.01, Furniture.paint(Color(0.01, 0.01, 0.01), 1.0))
		# Решётка висит на одной петле.
		var grille := Node3D.new()
		grille.position = Vector3(-0.6, -0.05, 0)
		grille.rotation.z = -1.25
		hatch.add_child(grille)
		for bar: int in 7:
			Dressing.piece(grille, Vector3(1.1, 0.03, 0.05), Vector3(0.55, 0, (bar - 3) * 0.17), tin)
		for bar: float in [0.03, 1.07]:
			Dressing.piece(grille, Vector3(0.06, 0.04, 1.1), Vector3(bar, 0, 0), tin)
		_paw_print(root, LevelInfo.to_world(cell), along)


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


static func _floor_and_ceiling(root: Node3D, area: Rect2i, surface: String) -> void:
	var size := Vector3(area.size.x * LevelInfo.CELL, 0.1, area.size.y * LevelInfo.CELL)
	var center := Vector3((area.position.x + area.size.x * 0.5) * LevelInfo.CELL, -0.05,
			(area.position.y + area.size.y * 0.5) * LevelInfo.CELL)
	var floor_mesh: MeshInstance3D = Shapes.box(root, size, center, Color.WHITE)
	floor_mesh.material_override = Surfaces.of(surface, 2.0, Color(0.8, 0.8, 0.8))
	var ceiling: MeshInstance3D = Shapes.box(root, size, center + Vector3.UP * (WALL_HEIGHT + 0.1), Color.WHITE)
	ceiling.material_override = Surfaces.of("ceiling", 3.0, Color(0.5, 0.5, 0.52))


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
	wall.material_override = Surfaces.of("concrete", 3.0, Color(0.85, 0.88, 0.9))
	# Тонкая отделка на слое, которого слепая не видит: на её контурах она даёт рябь.
	var layer: int = Types.LAYER_ACTORS
	Dressing.piece(root, Vector3(size.x + 0.04, 1.1, size.z + 0.04), base + Vector3.UP * 0.55, Surfaces.of("panel", 2.2, Color(0.75, 0.8, 0.82)), layer)
	Dressing.piece(root, Vector3(size.x + 0.1, 0.18, size.z + 0.1), base + Vector3.UP * 0.09, Surfaces.of("plate", 1.5, Color(0.4, 0.4, 0.42)), layer)
	Dressing.piece(root, Vector3(size.x + 0.09, 0.07, size.z + 0.09), base + Vector3.UP * 1.12, Surfaces.of("rust", 1.5, Color(0.95, 0.75, 0.4)), layer)


static func _room_light(root: Node3D, id: StringName) -> void:
	var area: Rect2i = LevelInfo.ROOMS[id]
	var color: Color = LevelInfo.ROOM_COLORS[id]
	var middle := Vector3((area.position.x + area.size.x * 0.5) * LevelInfo.CELL, 0,
			(area.position.y + area.size.y * 0.5) * LevelInfo.CELL)
	var columns: int = ceili(area.size.x / 5.0)
	var rows: int = ceili(area.size.y / 6.0)
	for index: int in columns * rows:
		var column: int = index % columns
		var row: int = floori(float(index) / columns)
		var shift := Vector3((column + 0.5) / columns - 0.5, 0, (row + 0.5) / rows - 0.5) * Vector3(area.size.x, 0, area.size.y) * LevelInfo.CELL
		# Соседние лампы через одну без тени: иначе свет слишком дорогой.
		_lamp(root, middle + shift + Vector3.UP * (WALL_HEIGHT - 0.2), color, 1.7, 12.0, index == 1, (column + row) % 2 == 0)


static func _corridor_light(root: Node3D, area: Rect2i) -> void:
	var middle := Vector3((area.position.x + area.size.x * 0.5) * LevelInfo.CELL, WALL_HEIGHT - 0.2,
			(area.position.y + area.size.y * 0.5) * LevelInfo.CELL)
	var along := Vector3(1, 0, 0) if area.size.x > area.size.y else Vector3(0, 0, 1)
	var length: int = maxi(area.size.x, area.size.y)
	var count: int = maxi(1, roundi(length / 5.0))
	for index: int in count:
		var shift: float = ((index + 0.5) / count - 0.5) * length * LevelInfo.CELL
		_lamp(root, middle + along * shift, Color(1.0, 0.85, 0.65), 0.95, 10.0, (area.position.x + index) % 3 == 0, true)


static func _lamp(root: Node3D, point: Vector3, color: Color, energy: float, reach: float, flicker: bool, shadow: bool) -> void:
	var tint: Color = color.lerp(Color.WHITE, 0.3)
	var glass: MeshInstance3D = Shapes.box(root, Vector3(1.0, 0.05, 0.2), point - Vector3.UP * 0.06, color)
	Shapes.glow(glass, tint, 6.0)
	Dressing.piece(root, Vector3(1.16, 0.1, 0.34), point + Vector3.UP * 0.02, Surfaces.of("plate", 1.0, Color(0.45, 0.45, 0.48)))
	for side: float in [-1.0, 1.0]:
		Dressing.pipe(root, point + Vector3(side * 0.42, 0, 0), point + Vector3(side * 0.42, 0.25, 0), 0.015, Surfaces.of("plate", 1.0))
	var fill := FlickerLight.new()
	fill.position = point - Vector3.UP * 0.5
	fill.light_color = tint
	fill.base_energy = energy * 0.8
	fill.flicker = flicker
	fill.omni_range = reach
	fill.light_volumetric_fog_energy = 0.3
	root.add_child(fill)
	# Луч вниз даёт тени и видимый конус в тумане.
	var beam := SpotLight3D.new()
	beam.position = Vector3.UP * 0.35
	beam.rotation.x = -PI * 0.5
	beam.light_color = tint
	beam.light_energy = energy * 4.0
	beam.spot_range = 8.0
	beam.spot_angle = 58.0
	beam.spot_angle_attenuation = 0.8
	beam.shadow_enabled = shadow
	beam.shadow_blur = 1.5
	beam.light_volumetric_fog_energy = 1.6
	beam.distance_fade_enabled = true
	beam.distance_fade_begin = 26.0
	beam.distance_fade_shadow = 20.0
	fill.add_child(beam)
	fill.beam = beam
	fill.glass = glass.material_override as StandardMaterial3D


static func _props(root: Node3D) -> void:
	var body: StaticBody3D = _body(root)
	var world: int = Types.LAYER_WORLD
	var index_in_room: int = 0
	for cell: Vector2i in LevelInfo.PROPS:
		var base: Vector3 = LevelInfo.to_world(cell)
		index_in_room += 1
		_shape(body, Vector3(1.8, WALL_HEIGHT, 1.8), base + Vector3.UP * WALL_HEIGHT * 0.5)
		if LevelInfo.FURNITURE.has(cell):
			Furniture.build(root, LevelInfo.FURNITURE[cell], base, base + _into_room(cell))
		elif LevelInfo.ROOMS[LevelInfo.STORAGE].has_point(cell):
			if index_in_room % 3 == 0:
				_barrels(root, base)
			else:
				_crate(root, base + Vector3.UP * 0.75, Vector3(1.75, 1.5, 1.75), 0.0)
				_crate(root, base + Vector3(0.08, 2.1, -0.05), Vector3(1.4, 1.2, 1.4), 0.18)
		elif LevelInfo.ROOMS[LevelInfo.REACTOR].has_point(cell):
			_reactor_cell(root, base)
		elif LevelInfo.ROOMS[LevelInfo.ISOLATOR].has_point(cell):
			_cage(root, base)
		elif LevelInfo.ROOMS[LevelInfo.AIRLOCK].has_point(cell):
			for side: float in [-0.45, 0.45]:
				Dressing.piece(root, Vector3(0.86, 2.3, 1.5), base + Vector3(side, 1.15, 0), Surfaces.of("painted", 1.4), world)
				Dressing.piece(root, Vector3(0.7, 0.5, 0.03), base + Vector3(side, 1.8, -0.77), Surfaces.of("plate", 1.0, Color(0.3, 0.3, 0.32)))
		else:
			Dressing.piece(root, Vector3(1.3, WALL_HEIGHT, 1.3), base + Vector3.UP * WALL_HEIGHT * 0.5, Surfaces.of("concrete", 2.0), world)
			Dressing.piece(root, Vector3(1.7, 0.5, 1.7), base + Vector3.UP * 0.25, Surfaces.of("tread", 1.0, Color(0.7, 0.7, 0.72)), world)
			for height: float in [1.0, 2.3]:
				Dressing.piece(root, Vector3(1.4, 0.16, 1.4), base + Vector3.UP * height, Surfaces.of("rust", 1.4))
			for turn: int in 4:
				var holder := Node3D.new()
				holder.position = base + Vector3.UP * 0.0
				holder.rotation.y = turn * PI * 0.5
				root.add_child(holder)
				if turn % 2 == 0:
					Dressing.piece(holder, Vector3(1.0, 0.7, 0.1), Vector3(0, 1.65, -0.68), Surfaces.of("painted", 1.0, Color(0.5, 0.5, 0.55)))
					Dressing._screen(holder, Vector2(0.88, 0.56), Vector3(0, 1.65, -0.74), LevelInfo.ROOM_COLORS[LevelInfo.HUB], index_in_room * 7 + turn)


## Куда мебель смотрит: от своей стены в комнату.
static func _into_room(cell: Vector2i) -> Vector3:
	for area: Rect2i in LevelInfo.all_areas():
		if not area.has_point(cell):
			continue
		if cell.y == area.position.y:
			return Vector3.BACK
		if cell.y == area.end.y - 1:
			return Vector3.FORWARD
		if cell.x == area.position.x:
			return Vector3.RIGHT
		if cell.x == area.end.x - 1:
			return Vector3.LEFT
		return Vector3.BACK if cell.y < area.get_center().y else Vector3.FORWARD
	return Vector3.BACK


static func _crate(root: Node3D, center: Vector3, size: Vector3, turn: float) -> void:
	var holder := Node3D.new()
	holder.position = center
	holder.rotation.y = turn
	root.add_child(holder)
	Dressing.piece(holder, size * 0.96, Vector3.ZERO, Surfaces.of("crate", 1.6, Color(0.7, 0.62, 0.52)), Types.LAYER_WORLD)
	var frame: Material = Surfaces.of("rust", 1.4, Color(0.6, 0.6, 0.62))
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]:
			Dressing.piece(holder, Vector3(0.1, size.y, 0.1), Vector3(a * (size.x * 0.5 - 0.05), 0, b * (size.z * 0.5 - 0.05)), frame)
			Dressing.piece(holder, Vector3(size.x, 0.1, 0.1), Vector3(0, a * (size.y * 0.5 - 0.05), b * (size.z * 0.5 - 0.05)), frame)
			Dressing.piece(holder, Vector3(0.1, 0.1, size.z), Vector3(a * (size.x * 0.5 - 0.05), b * (size.y * 0.5 - 0.05), 0), frame)


static func _barrels(root: Node3D, base: Vector3) -> void:
	for index: int in 4:
		var spot: Vector3 = base + Vector3(0.44 if index % 2 == 0 else -0.44, 0.6, 0.44 if index < 2 else -0.44)
		var paint: Material = Surfaces.of("rust", 1.6, Color(1.0, 0.75, 0.45)) if index % 3 == 0 else Surfaces.of("painted", 1.2)
		var barrel: MeshInstance3D = Shapes.cylinder(root, 0.41, 1.2, spot, Color.WHITE)
		(barrel.mesh as CylinderMesh).radial_segments = 28
		barrel.material_override = paint
		for height: float in [-0.58, -0.2, 0.2, 0.58]:
			var hoop: MeshInstance3D = Shapes.cylinder(root, 0.432, 0.05, spot + Vector3.UP * height, Color.WHITE)
			hoop.material_override = paint
			hoop.layers = Types.LAYER_ACTORS


static func _reactor_cell(root: Node3D, base: Vector3) -> void:
	var green := Color(0.15, 1.0, 0.4)
	Dressing.piece(root, Vector3(1.99, 0.8, 1.99), base + Vector3.UP * 0.4, Surfaces.of("tread", 1.2, Color(0.6, 0.62, 0.62)), Types.LAYER_WORLD)
	var core: MeshInstance3D = Shapes.cylinder(root, 0.5, 2.2, base + Vector3.UP * 1.9, green)
	Shapes.glow(core, green, 2.6)
	core.layers = Types.LAYER_ACTORS
	var glass: MeshInstance3D = Shapes.cylinder(root, 0.72, 2.2, base + Vector3.UP * 1.9, Color(0.6, 1.0, 0.75, 0.16))
	(glass.mesh as CylinderMesh).radial_segments = 32
	if Surfaces.detailed:
		var clear: StandardMaterial3D = glass.material_override
		clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		clear.roughness = 0.04
		clear.metallic = 0.4
	for height: float in [0.88, 1.9, 2.95]:
		var hoop: MeshInstance3D = Shapes.cylinder(root, 0.82, 0.16, base + Vector3.UP * height, Color.WHITE)
		(hoop.mesh as CylinderMesh).radial_segments = 32
		hoop.material_override = Surfaces.of("rust", 1.2, Color(0.7, 0.75, 0.72))
	for turn: int in 4:
		var side: Vector3 = Vector3(0.78, 0, 0.78).rotated(Vector3.UP, turn * PI * 0.5)
		Dressing.pipe(root, base + side, base + side + Vector3.UP * WALL_HEIGHT, 0.07, Surfaces.of("painted", 1.0))
	var light := OmniLight3D.new()
	light.position = base + Vector3.UP * 1.6
	light.light_color = green
	light.light_energy = 0.7
	light.omni_range = 6.0
	root.add_child(light)


static func _cage(root: Node3D, base: Vector3) -> void:
	var steel: Material = Surfaces.of("rust", 1.2, Color(0.7, 0.68, 0.72))
	for height: float in [0.12, 3.0]:
		Dressing.piece(root, Vector3(1.8, 0.25, 1.8), base + Vector3.UP * height, steel, Types.LAYER_WORLD)
	for index: int in 24:
		var along: float = (index % 6) * 0.29 - 0.725
		var offsets: Array[Vector3] = [Vector3(along, 0, 0.8), Vector3(along, 0, -0.8), Vector3(0.8, 0, along), Vector3(-0.8, 0, along)]
		var bar: MeshInstance3D = Shapes.cylinder(root, 0.032, 2.8, base + offsets[floori(index / 6.0)] + Vector3.UP * 1.5, Color.WHITE)
		bar.material_override = steel
	# Внутри — солома и цепь.
	for index: int in 9:
		var straw: MeshInstance3D = Shapes.ball(root, Vector3(0.7, 0.1, 0.35), base + Vector3(sin(index * 2.4) * 0.4, 0.28, cos(index * 1.7) * 0.4), Color(0.45, 0.35, 0.16))
		straw.rotation.y = index * 1.1
		straw.layers = Types.LAYER_ACTORS
	for index: int in 11:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.025
		ring.outer_radius = 0.045
		var link: MeshInstance3D = Shapes.add(root, ring, base + Vector3(0.25, 2.85 - index * 0.075, 0.1), Color.WHITE)
		link.material_override = steel
		link.rotation = Vector3(PI * 0.5, index * PI * 0.5, 0)
		link.layers = Types.LAYER_ACTORS
