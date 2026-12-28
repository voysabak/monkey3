class_name MonkeyModel
extends Node3D
## Обезьяна из простых форм. Роль узнаётся по цвету и снаряжению.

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
	Shapes.ball(_body, Vector3(0.62, 0.8, 0.52), Vector3(0, 0.82, 0), FUR)
	Shapes.ball(_body, Vector3(0.42, 0.56, 0.2), Vector3(0, 0.8, -0.2), SKIN)
	Shapes.ball(_body, Vector3(0.62, 0.58, 0.58), Vector3(0, 1.42, 0), FUR)
	Shapes.ball(_body, Vector3(0.48, 0.42, 0.2), Vector3(0, 1.4, -0.23), SKIN)
	Shapes.ball(_body, Vector3(0.34, 0.22, 0.22), Vector3(0, 1.3, -0.3), SKIN.lightened(0.1))
	for side: float in [-1.0, 1.0]:
		Shapes.ball(_body, Vector3(0.26, 0.3, 0.1), Vector3(side * 0.36, 1.45, 0), SKIN)
		if _player.role != Types.Role.BLIND:
			Shapes.ball(_body, Vector3(0.14, 0.16, 0.08), Vector3(side * 0.11, 1.48, -0.32), Color.WHITE)
			Shapes.ball(_body, Vector3(0.06, 0.08, 0.05), Vector3(side * 0.1, 1.48, -0.36), Color.BLACK)
		_arms.append(_limb(Vector3(side * 0.33, 1.08, 0), 0.62, 0.15))
		_legs.append(_limb(Vector3(side * 0.16, 0.5, 0), 0.45, 0.18))
	for index: int in 7:
		Shapes.ball(_body, Vector3.ONE * 0.1, Vector3(sin(index * 0.7) * 0.18, 0.55 + index * 0.1, 0.28 + index * 0.05), FUR)
	Shapes.cylinder(_body, 0.33, 0.12, Vector3(0, 1.12, 0), color)
	match _player.role:
		Types.Role.MUTE:
			Shapes.ball(_body, Vector3(0.44, 0.2, 0.3), Vector3(0, 1.27, -0.28), color)
			Shapes.box(_body, Vector3(0.44, 0.5, 0.22), Vector3(0, 0.92, 0.34), color.darkened(0.3))
			Shapes.cylinder(_body, 0.015, 0.7, Vector3(0.16, 1.5, 0.36), Color.GRAY)
			Shapes.glow(Shapes.ball(_body, Vector3.ONE * 0.08, Vector3(0.16, 1.86, 0.36), color), color, 2.0)
		Types.Role.DEAF:
			for side: float in [-1.0, 1.0]:
				Shapes.ball(_body, Vector3(0.18, 0.36, 0.36), Vector3(side * 0.38, 1.45, 0), color)
			Shapes.box(_body, Vector3(0.7, 0.08, 0.12), Vector3(0, 1.74, 0), color)
			Shapes.box(_body, Vector3(0.3, 0.38, 0.06), Vector3(0.28, 0.72, -0.3), Color(0.95, 0.93, 0.85))
		Types.Role.BLIND:
			Shapes.cylinder(_body, 0.325, 0.18, Vector3(0, 1.48, -0.01), color)
			Shapes.box(_body, Vector3(0.1, 0.32, 0.04), Vector3(0.12, 1.32, 0.34), color)
			var bat: MeshInstance3D = Shapes.cylinder(_arms[1], 0.08, 0.95, Vector3(0, -0.62, -0.42), Color(0.62, 0.42, 0.22))
			(bat.mesh as CylinderMesh).bottom_radius = 0.035
			bat.rotation.x = -PI * 0.5


func _limb(point: Vector3, length: float, width: float) -> Node3D:
	var joint := Node3D.new()
	joint.position = point
	_body.add_child(joint)
	Shapes.ball(joint, Vector3(width, length, width), Vector3(0, -length * 0.45, 0), FUR)
	Shapes.ball(joint, Vector3.ONE * width * 1.15, Vector3(0, -length * 0.92, -0.03), SKIN)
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
