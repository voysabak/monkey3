class_name LooseProps
extends Node3D
## Лёгкие вещи с настоящей физикой: их пинают на бегу и разносит ударами монстра.
## Только для вида: проход они не загораживают и на правила не влияют.

const BODY_LAYER: int = 8
const PER_ROOM: int = 13

var _session: Session
var _bodies: Array[RigidBody3D] = []


static func create(session: Session) -> LooseProps:
	var props := LooseProps.new()
	props._session = session
	props._build()
	return props


func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for id: StringName in LevelInfo.ROOMS:
		var area: Rect2i = LevelInfo.ROOMS[id]
		for index: int in PER_ROOM:
			var point := Vector3(rng.randf_range(area.position.x + 0.3, area.end.x - 0.3), 0, rng.randf_range(area.position.y + 0.3, area.end.y - 0.3)) * LevelInfo.CELL
			if _session.level.is_walkable(point):
				_spawn(point, index % 6, rng)
	EventBus.impact.connect(_on_impact)


func _spawn(point: Vector3, kind: int, rng: RandomNumberGenerator) -> void:
	var body := RigidBody3D.new()
	body.collision_layer = BODY_LAYER
	body.collision_mask = 1 | BODY_LAYER
	body.mass = 1.0
	body.can_sleep = true
	body.angular_damp = 1.2
	body.linear_damp = 0.4
	var size := Vector3(0.3, 0.3, 0.3)
	match kind:
		0:
			size = Vector3(0.34, 0.36, 0.34)
			Furniture.tube(body, 0.13, 0.17, 0.36, Vector3.ZERO, Furniture.paint(Color(0.25, 0.45, 0.6), 0.4, 0.0, 0.4))
		1:
			size = Vector3(0.5, 0.36, 0.42)
			Furniture.box(body, size, Vector3.ZERO, Surfaces.of("crate", 0.8, Color(0.95, 0.75, 0.5)))
			Furniture.box(body, Vector3(0.08, 0.37, 0.43), Vector3.ZERO, Furniture.paint(Color(0.8, 0.65, 0.4), 0.5))
		2:
			size = Vector3(0.1, 0.24, 0.1)
			Furniture.flask(body, Vector3(0, -0.12, 0), 0, Color.from_hsv(rng.randf(), 0.8, 1.0), 1.1)
		3:
			# Табурет.
			size = Vector3(0.36, 0.5, 0.36)
			Furniture.tube(body, 0.19, 0.19, 0.06, Vector3(0, 0.22, 0), Furniture.paint(Color(0.75, 0.2, 0.12), 0.4))
			for leg: int in 4:
				Furniture.tube(body, 0.015, 0.015, 0.45, Vector3(cos(leg * PI * 0.5) * 0.14, 0, sin(leg * PI * 0.5) * 0.14), Furniture.paint(Color(0.7, 0.7, 0.72), 0.3, 0.0, 0.7))
		4:
			size = Vector3(0.14, 0.18, 0.14)
			Furniture.tube(body, 0.07, 0.07, 0.18, Vector3.ZERO, Furniture.paint(Color(0.85, 0.8, 0.2), 0.3, 0.0, 0.6))
		5:
			size = Vector3.ONE * 0.3
			Furniture.ball(body, size, Vector3.ZERO, Furniture.paint(Color(0.9, 0.35, 0.2), 0.5))
	var shape := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = size
	shape.shape = form
	if kind == 5:
		var ball := SphereShape3D.new()
		ball.radius = 0.15
		shape.shape = ball
	body.add_child(shape)
	body.position = point + Vector3.UP * (size.y * 0.5 + 0.02)
	body.rotation.y = rng.randf() * TAU
	add_child(body)
	_bodies.append(body)


func _physics_process(_delta: float) -> void:
	for player: Player in _session.players.values():
		_kick(player.global_position, player.velocity, 0.6, 0.9)
	for monster: Monster in _session.monsters():
		if monster is Critter:
			_kick(monster.global_position, monster.velocity, 0.5, 0.6)
		else:
			_kick(monster.global_position, monster.velocity, 1.3, 1.5)


func _kick(point: Vector3, velocity: Vector3, reach: float, force: float) -> void:
	velocity.y = 0.0
	if velocity.length() < 1.0:
		return
	for body: RigidBody3D in _bodies:
		var offset: Vector3 = body.global_position - point
		offset.y = 0.0
		if offset.length() > reach or body.linear_velocity.length() > velocity.length():
			continue
		body.apply_impulse((velocity * 0.7 + offset.normalized() * 1.5 + Vector3.UP * 1.2) * force, Vector3(0, 0.08, 0))


func _on_impact(point: Vector3, power: float) -> void:
	for body: RigidBody3D in _bodies:
		var offset: Vector3 = body.global_position - point
		var near: float = 1.0 - offset.length() / (8.0 * power)
		if near > 0.0:
			offset.y = 0.0
			body.apply_impulse((offset.normalized() * 6.0 + Vector3.UP * 5.0) * near * power, Vector3(0.05, 0.1, 0))
