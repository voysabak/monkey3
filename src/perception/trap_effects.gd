class_name TrapEffects
extends Node3D
## Как выглядят ловушки и коробки для пряток.

var _session: Session
var _lamps: Array[MeshInstance3D] = []
var _handles: Array[Node3D] = []
var _crates: Dictionary[int, Node3D] = {}
var _arcs: Dictionary[int, Node3D] = {}
var _fired: Array[float] = []
var _pulled: Array[float] = []
var _boxes: Array[Node3D] = []


static func create(session: Session) -> TrapEffects:
	var effects := TrapEffects.new()
	effects._session = session
	for index: int in LevelInfo.TRAPS.size():
		effects._fired.append(-100.0)
		effects._pulled.append(-100.0)
		effects._build_trap(index)
	for cell: Vector2i in LevelInfo.BOXES:
		effects._boxes.append(effects._build_box(LevelInfo.to_world(cell)))
	EventBus.trap_pulled.connect(func(index: int, _by: Types.Role) -> void: effects._pulled[index] = session.clock)
	EventBus.trap_fired.connect(effects._on_fired)
	return effects


func _build_trap(index: int) -> void:
	var middle: Vector3 = TrapService.center(index)
	var radius: float = TrapService.info(index).radius
	var kind: StringName = LevelInfo.TRAPS[index][0]
	var layer: int = Types.LAYER_ACTORS
	# Полосатый круг: сюда заманивать.
	var count: int = 28
	for step: int in count:
		var angle: float = TAU * step / count
		var paint: Material = Furniture.paint(Color(1.0, 0.78, 0.05) if step % 2 == 0 else Color(0.05, 0.05, 0.05), 0.7, 0.35 if step % 2 == 0 else 0.0)
		var dash: MeshInstance3D = Furniture.box(self, Vector3(0.24, 0.012, TAU * radius / count), middle + Vector3(cos(angle) * radius, 0.012, sin(angle) * radius), paint)
		dash.rotation.y = -angle
	_build_lever(index)
	match kind:
		&"crane":
			var crate := Node3D.new()
			add_child(crate)
			crate.position = middle + Vector3.UP * 3.3
			_crates[index] = crate
			Dressing.piece(crate, Vector3(1.5, 1.2, 1.5), Vector3.ZERO, Surfaces.of("crate", 1.4, Color(0.8, 0.65, 0.5)), layer)
			for side: float in [-0.6, 0.6]:
				Dressing.piece(crate, Vector3(0.12, 1.24, 1.54), Vector3(side, 0, 0), Surfaces.of("rust", 1.2), layer)
			var words := Label3D.new()
			words.text = "ОСТОРОЖНО\nНЕ ПАДАЕТ"
			words.font_size = 48
			words.pixel_size = 0.004
			words.position = Vector3(0, 0, 0.78)
			words.modulate = Color(0.1, 0.05, 0.03)
			words.outline_size = 0
			crate.add_child(words)
			Dressing.pipe(self, middle + Vector3.UP * 3.9, middle + Vector3.UP * LevelBuilder.WALL_HEIGHT, 0.04, Surfaces.of("rust", 1.0))
		&"current":
			var plate: MeshInstance3D = Furniture.tube(self, radius - 0.2, radius - 0.2, 0.01, middle + Vector3.UP * 0.006, Surfaces.of("tread", 1.2, Color(0.75, 0.8, 0.85)))
			(plate.mesh as CylinderMesh).radial_segments = 40
			var arcs := Node3D.new()
			arcs.position = middle
			add_child(arcs)
			_arcs[index] = arcs
			for bolt: int in 14:
				Furniture.box(arcs, Vector3(0.03, 1.1, 0.03), Vector3.ZERO, Furniture.paint(Color(0.6, 0.85, 1.0), 0.3, 9.0))
			var light := OmniLight3D.new()
			light.light_color = Color(0.5, 0.75, 1.0)
			light.light_energy = 6.0
			light.omni_range = 9.0
			light.position.y = 1.2
			arcs.add_child(light)
		&"frost":
			for turn: int in 3:
				var angle: float = turn * TAU / 3.0
				var head: Vector3 = middle + Vector3(cos(angle) * 1.2, 3.7, sin(angle) * 1.2)
				Furniture.tube(self, 0.08, 0.2, 0.3, head, Furniture.paint(Color(0.55, 0.85, 1.0), 0.2, 0.4))
				Dressing.pipe(self, head, Vector3(head.x, LevelBuilder.WALL_HEIGHT, head.z), 0.05, Surfaces.of("painted", 1.0))
			var tank: MeshInstance3D = Furniture.ball(self, Vector3(1.6, 0.02, 1.6), middle + Vector3.UP * 0.01, Furniture.paint(Color(0.7, 0.92, 1.0, 0.5), 0.05))
			tank.layers = layer


func _build_lever(index: int) -> void:
	var spot := Node3D.new()
	spot.position = TrapService.lever(index)
	var toward: Vector3 = TrapService.center(index) - spot.position
	spot.rotation.y = atan2(-toward.x, -toward.z)
	add_child(spot)
	Dressing.piece(spot, Vector3(0.36, 1.0, 0.3), Vector3(0, 0.5, 0), Surfaces.of("painted", 0.9, Color(1.0, 0.85, 0.3)), Types.LAYER_WORLD)
	Dressing.piece(spot, Vector3(0.44, 0.08, 0.38), Vector3(0, 1.02, 0), Surfaces.of("plate", 0.8), Types.LAYER_ACTORS)
	var handle := Node3D.new()
	handle.position = Vector3(0, 1.04, 0)
	spot.add_child(handle)
	Furniture.tube(handle, 0.025, 0.025, 0.5, Vector3(0, 0.25, 0), Furniture.paint(Color(0.7, 0.7, 0.74), 0.25, 0.0, 0.8))
	Furniture.ball(handle, Vector3.ONE * 0.14, Vector3(0, 0.52, 0), Furniture.paint(Color(0.95, 0.1, 0.06), 0.25))
	_handles.append(handle)
	var lamp: MeshInstance3D = Shapes.ball(spot, Vector3.ONE * 0.09, Vector3(0.15, 1.1, 0.12), Color.WHITE)
	Shapes.glow(lamp, Color.GREEN, 4.0)
	lamp.layers = Types.LAYER_ACTORS
	_lamps.append(lamp)


func _build_box(point: Vector3) -> Node3D:
	var box := Node3D.new()
	box.position = point
	box.rotation.y = point.x * 1.7
	add_child(box)
	var card: Material = Surfaces.of("crate", 0.8, Color(0.95, 0.75, 0.5))
	Furniture.box(box, Vector3(1.05, 0.95, 1.05), Vector3(0, 0.5, 0), card)
	Furniture.box(box, Vector3(0.14, 0.96, 1.07), Vector3(0, 0.5, 0), Furniture.paint(Color(0.82, 0.68, 0.42), 0.5))
	# Две дырки для глаз.
	for side: float in [-1.0, 1.0]:
		Furniture.ball(box, Vector3(0.17, 0.12, 0.03), Vector3(side * 0.2, 0.66, -0.525), Furniture.paint(Color(0.02, 0.015, 0.01), 1.0))
	var words := Label3D.new()
	words.text = "ТУТ НИКОГО"
	words.font_size = 44
	words.pixel_size = 0.0034
	words.modulate = Color(0.12, 0.08, 0.05)
	words.outline_size = 0
	words.position = Vector3(0, 0.36, -0.535)
	words.rotation.y = PI
	box.add_child(words)
	Shapes.set_layer(box, Types.LAYER_ACTORS)
	return box


func _on_fired(index: int) -> void:
	_fired[index] = _session.clock
	var middle: Vector3 = TrapService.center(index)
	if LevelInfo.TRAPS[index][0] == &"frost":
		AttackEffects.burst(self, middle + Vector3.UP * 3.2, Color(0.85, 0.96, 1.0), 260, 7.0, 40.0, Vector3.DOWN, 0.13)
	elif LevelInfo.TRAPS[index][0] == &"crane":
		AttackEffects.burst(self, middle + Vector3.UP * 0.3, Color(0.6, 0.45, 0.3), 90, 7.0, 85.0, Vector3.UP, 0.08)


func _process(_delta: float) -> void:
	for index: int in _lamps.size():
		var ready: bool = _session.traps.is_ready(index)
		(_lamps[index].material_override as StandardMaterial3D).emission = Color(0.1, 1.0, 0.2) if ready else Color(1.0, 0.1, 0.05)
		_handles[index].rotation.x = -0.6 if ready else 0.6
	for index: int in _crates:
		var since: float = _session.clock - _pulled[index]
		var delay: float = TrapService.info(index).delay
		var height: float = 3.3
		if since < delay:
			height = lerpf(3.3, 0.62, pow(since / delay, 2.0))
		elif since < delay + 2.5:
			height = 0.62
		else:
			# Лебёдка медленно поднимает ящик обратно.
			height = lerpf(0.62, 3.3, clampf((since - delay - 2.5) / (TrapService.info(index).recharge - delay - 2.5), 0.0, 1.0))
		_crates[index].position.y = height
	for index: int in _arcs:
		var on: bool = _session.clock - _fired[index] < 1.4
		_arcs[index].visible = on
		if on:
			for bolt: Node in _arcs[index].get_children():
				if bolt is MeshInstance3D:
					(bolt as MeshInstance3D).position = Vector3(randf_range(-2.4, 2.4), randf_range(0.2, 1.6), randf_range(-2.4, 2.4))
					(bolt as MeshInstance3D).rotation = Vector3(randf(), randf(), randf()) * TAU
	for index: int in _boxes.size():
		var inside: bool = _session.players.values().any(func(player: Player) -> bool:
			return player.climber.is_boxed() and player.climber.cell == LevelInfo.BOXES[index])
		# Внутри кто-то дрожит.
		_boxes[index].rotation.z = sin(_session.clock * 31.0) * 0.015 if inside else 0.0
