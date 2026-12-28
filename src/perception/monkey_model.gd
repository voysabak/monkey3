class_name MonkeyModel
extends Node3D
## Меховая обезьяна из готовых частей. Роль узнаётся по цвету и снаряжению.

const FUR: Color = Color(0.33, 0.2, 0.12)
const SKIN: Color = Color(0.86, 0.66, 0.48)

var _player: Player
var _body: Node3D = Node3D.new()
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _walk: float = 0.0
var _swing: float = 0.0


static func create(player: Player) -> MonkeyModel:
	var model := MonkeyModel.new()
	model._player = player
	model._build()
	Shapes.set_layer(model, Types.LAYER_ACTORS)
	EventBus.player_attacked.connect(func(role: Types.Role, _hit: bool) -> void:
		if role == player.role:
			model._swing = 1.0)
	return model


func _build() -> void:
	add_child(_body)
	var color: Color = Types.ROLE_COLORS[_player.role]
	_part(_body, "monkey_body")
	var head := Node3D.new()
	head.position = Vector3(0, 1.21, -0.02)
	_body.add_child(head)
	_part(head, "monkey_head")
	for side: float in [-1.0, 1.0]:
		if _player.role != Types.Role.BLIND:
			_eye(head, side)
		var letter: String = "l" if side < 0.0 else "r"
		_arms.append(_limb(Vector3(side * 0.28, 1.08, 0.02), "monkey_arm_" + letter))
		_legs.append(_limb(Vector3(side * 0.13, 0.5, 0.02), "monkey_leg"))
	_ring(_body, 0.15, 0.2, Vector3(0, 1.17, 0), color)
	match _player.role:
		Types.Role.MUTE:
			Shapes.ball(head, Vector3(0.37, 0.27, 0.33), Vector3(0, 0.045, -0.21), color)
			_ring(head, 0.25, 0.268, Vector3(0, 0.09, 0.01), color.darkened(0.4))
			for index: int in 3:
				Shapes.box(head, Vector3(0.16, 0.012, 0.02), Vector3(0, 0.0 + index * 0.04, -0.372 + absf(index - 1) * 0.008), color.darkened(0.7))
			var pack: MeshInstance3D = Shapes.box(_body, Vector3(0.36, 0.42, 0.18), Vector3(0, 0.92, 0.32), Color.WHITE)
			pack.material_override = Surfaces.of("painted", 0.8, color)
			Shapes.box(_body, Vector3(0.3, 0.14, 0.06), Vector3(0, 0.84, 0.43), color.darkened(0.5))
			Shapes.cylinder(_body, 0.01, 0.75, Vector3(0.13, 1.45, 0.34), Color(0.3, 0.3, 0.32))
			Shapes.glow(Shapes.ball(_body, Vector3.ONE * 0.05, Vector3(0.13, 1.84, 0.34), color), color, 5.0)
		Types.Role.DEAF:
			for side: float in [-1.0, 1.0]:
				var cup: MeshInstance3D = Shapes.cylinder(head, 0.13, 0.09, Vector3(side * 0.34, 0.18, 0.02), color)
				cup.rotation.z = PI * 0.5
				var pad: MeshInstance3D = Shapes.cylinder(head, 0.115, 0.06, Vector3(side * 0.29, 0.18, 0.02), Color(0.08, 0.08, 0.09))
				pad.rotation.z = PI * 0.5
			for index: int in 13:
				var angle: float = PI * index / 12.0
				var link: MeshInstance3D = Shapes.box(head, Vector3(0.095, 0.03, 0.07), Vector3(cos(angle) * 0.34, 0.2 + sin(angle) * 0.3, 0.02), color)
				link.rotation.z = angle + PI * 0.5
			var pad_board: MeshInstance3D = Shapes.box(_body, Vector3(0.24, 0.32, 0.025), Vector3(0.2, 0.62, -0.25), Color(0.32, 0.2, 0.1))
			pad_board.rotation.x = -0.15
			Shapes.box(_body, Vector3(0.2, 0.27, 0.01), Vector3(0.2, 0.61, -0.27), Color(0.9, 0.87, 0.76)).rotation.x = -0.15
		Types.Role.BLIND:
			var band: MeshInstance3D = Shapes.cylinder(head, 0.292, 0.14, Vector3(0, 0.215, -0.005), color.darkened(0.15))
			band.rotation.x = 0.06
			for side: float in [-1.0, 1.0]:
				var tail: MeshInstance3D = Shapes.box(head, Vector3(0.07, 0.3, 0.02), Vector3(side * 0.06, 0.06, 0.31), color.darkened(0.15))
				tail.rotation = Vector3(-0.2, 0, side * 0.25)
			var bat: MeshInstance3D = Shapes.cylinder(_arms[1], 0.065, 0.95, Vector3(0.02, -0.6, -0.4), Color.WHITE)
			(bat.mesh as CylinderMesh).bottom_radius = 0.028
			bat.rotation.x = -PI * 0.5
			bat.material_override = Surfaces.of("crate", 0.7, Color(0.8, 0.55, 0.35))


func _part(parent: Node3D, id: String) -> void:
	Surfaces.model(parent, id, Surfaces.skin(0.6, 0.0, 0.3))
	Surfaces.fur(parent, id, 0.042)


func _eye(head: Node3D, side: float) -> void:
	var white: MeshInstance3D = Shapes.ball(head, Vector3.ONE * 0.115, Vector3(side * 0.095, 0.215, -0.215), Color(0.95, 0.93, 0.88))
	(white.material_override as StandardMaterial3D).roughness = 0.08
	var iris: MeshInstance3D = Shapes.ball(head, Vector3(0.062, 0.062, 0.03), Vector3(side * 0.088, 0.213, -0.262), Color(0.4, 0.2, 0.05))
	(iris.material_override as StandardMaterial3D).roughness = 0.08
	var pupil: MeshInstance3D = Shapes.ball(head, Vector3(0.034, 0.034, 0.02), Vector3(side * 0.086, 0.213, -0.272), Color.BLACK)
	(pupil.material_override as StandardMaterial3D).roughness = 0.02


func _ring(parent: Node3D, inner: float, outer: float, point: Vector3, color: Color) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = inner
	ring.outer_radius = outer
	Shapes.add(parent, ring, point, color)


func _limb(point: Vector3, id: String) -> Node3D:
	var joint := Node3D.new()
	joint.position = point
	_body.add_child(joint)
	_part(joint, id)
	return joint


func _process(delta: float) -> void:
	var speed: float = _player.velocity.length()
	_walk += speed * delta * 2.4
	_swing = maxf(0.0, _swing - delta * 3.0)
	var stride: float = clampf(speed / 4.5, 0.0, 1.0)
	_body.position.y = absf(sin(_walk)) * 0.1 * stride
	_body.rotation = Vector3(-0.12 * stride, 0, sin(_walk) * 0.09 * stride)
	_body.scale = Vector3(1, 0.8, 1) if speed > 7.0 else Vector3.ONE
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		_legs[index].rotation.x = sin(_walk) * 0.8 * side * stride
		_arms[index].rotation = Vector3(-sin(_walk) * 0.7 * side * stride, 0, side * 0.25)
	if _swing > 0.0:
		_arms[1].rotation = Vector3(lerpf(-0.6, 2.6, _swing), 0, 0)
	elif _player.role == Types.Role.BLIND and stride < 0.1:
		_arms[1].rotation.x = 0.5
	if _player.session.clock < _player.gesture_until:
		_pose_gesture()


## Поворот руки: x = PI/2 — рука смотрит вперёд, z — в сторону.
func _pose_gesture() -> void:
	var beat: float = sin(_player.session.clock * 11.0)
	match _player.gesture:
		Types.Gesture.FORWARD:
			_arms[1].rotation = Vector3(1.55 + beat * 0.2, 0, 0)
		Types.Gesture.BACK:
			_arms[0].rotation = Vector3(-1.2 + beat * 0.2, 0, -0.3)
			_arms[1].rotation = Vector3(-1.2 + beat * 0.2, 0, 0.3)
		Types.Gesture.LEFT:
			_arms[0].rotation = Vector3(0, 0, -1.6 + beat * 0.15)
		Types.Gesture.RIGHT:
			_arms[1].rotation = Vector3(0, 0, 1.6 + beat * 0.15)
		Types.Gesture.STOP:
			_arms[0].rotation = Vector3(2.3, 0, 0.45)
			_arms[1].rotation = Vector3(2.3, 0, -0.45)
		Types.Gesture.FOLLOW:
			_arms[1].rotation = Vector3(2.4 + beat * 0.7, 0, 0.2)
