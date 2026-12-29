class_name MonkeyModel
extends Node3D
## Меховая обезьяна из готовых частей. Роль узнаётся по цвету и снаряжению.

const FUR: Color = Color(0.47, 0.28, 0.155)
const SKIN: Color = Color(0.86, 0.66, 0.48)

var _player: Player
var _body: Node3D = Node3D.new()
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _head: Node3D
var _tumble: float = 0.0
var _eyes: Array[Node3D] = []
var _blink_at: float = 2.0
var _time: float = 0.0
var _walk: float = 0.0
var _swing: float = 0.0
## Лампочка на антенне немой: при жесте «Берегись!» мигает красным.
var _lamp: MeshInstance3D
var _bat: MeshInstance3D


static func create(player: Player) -> MonkeyModel:
	var model := MonkeyModel.new()
	model._player = player
	model._build()
	Shapes.set_layer(model, Types.LAYER_ACTORS)
	HeldWeapon.attach(model._arms[1], player, "monkey_arm")
	EventBus.player_attacked.connect(func(role: Types.Role, _hit: bool) -> void:
		if role == player.role:
			model._swing = 1.0)
	return model


func _build() -> void:
	add_child(_body)
	var color: Color = Types.ROLE_COLORS[_player.role]
	_part(_body, "monkey_body")
	var head := Node3D.new()
	head.position = Vector3(0, 1.09, -0.02)
	head.scale = Vector3.ONE * 1.25
	_head = head
	_body.add_child(head)
	_part(head, "monkey_head")
	for side: float in [-1.0, 1.0]:
		if _player.role != Types.Role.BLIND:
			_eye(head, side)
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.28, 1.08, 0.02)
		_body.add_child(arm)
		Paws.attach(arm, "monkey_arm", side, 0.042, 0.6, 0.3)
		_arms.append(arm)
		_legs.append(_limb(Vector3(side * 0.13, 0.5, 0.02), "monkey_leg"))
	_ring(_body, 0.15, 0.2, Vector3(0, 1.17, 0), color)
	match _player.role:
		Types.Role.MUTE:
			Shapes.ball(head, Vector3(0.35, 0.22, 0.27), Vector3(0, 0.055, -0.205), color)
			_ring(head, 0.25, 0.268, Vector3(0, 0.09, 0.01), color.darkened(0.4))
			for index: int in 3:
				Shapes.box(head, Vector3(0.16, 0.012, 0.02), Vector3(0, 0.015 + index * 0.035, -0.336 + absf(index - 1) * 0.008), color.darkened(0.7))
			var pack: MeshInstance3D = Shapes.box(_body, Vector3(0.36, 0.42, 0.18), Vector3(0, 0.92, 0.32), Color.WHITE)
			pack.material_override = Surfaces.of("painted", 0.8, color)
			Shapes.box(_body, Vector3(0.3, 0.14, 0.06), Vector3(0, 0.84, 0.43), color.darkened(0.5))
			Shapes.cylinder(_body, 0.01, 0.75, Vector3(0.13, 1.45, 0.34), Color(0.3, 0.3, 0.32))
			_lamp = Shapes.ball(_body, Vector3.ONE * 0.05, Vector3(0.13, 1.84, 0.34), color)
			Shapes.glow(_lamp, color, 5.0)
		Types.Role.DEAF:
			for side: float in [-1.0, 1.0]:
				var cup: MeshInstance3D = Shapes.cylinder(head, 0.13, 0.09, Vector3(side * 0.37, 0.19, 0.02), color)
				cup.rotation.z = PI * 0.5
				var pad: MeshInstance3D = Shapes.cylinder(head, 0.115, 0.06, Vector3(side * 0.32, 0.19, 0.02), Color(0.08, 0.08, 0.09))
				pad.rotation.z = PI * 0.5
			for index: int in 13:
				var angle: float = PI * index / 12.0
				var link: MeshInstance3D = Shapes.box(head, Vector3(0.095, 0.03, 0.07), Vector3(cos(angle) * 0.36, 0.2 + sin(angle) * 0.32, 0.02), color)
				link.rotation.z = angle + PI * 0.5
			var pad_board: MeshInstance3D = Shapes.box(_body, Vector3(0.24, 0.32, 0.025), Vector3(0.2, 0.62, -0.25), Color(0.32, 0.2, 0.1))
			pad_board.rotation.x = -0.15
			Shapes.box(_body, Vector3(0.2, 0.27, 0.01), Vector3(0.2, 0.61, -0.27), Color(0.9, 0.87, 0.76)).rotation.x = -0.15
		Types.Role.BLIND:
			var band: MeshInstance3D = Shapes.cylinder(head, 0.305, 0.15, Vector3(0, 0.215, 0.0), color.darkened(0.15))
			band.rotation.x = 0.06
			for side: float in [-1.0, 1.0]:
				var tail: MeshInstance3D = Shapes.box(head, Vector3(0.07, 0.3, 0.02), Vector3(side * 0.06, 0.06, 0.32), color.darkened(0.15))
				tail.rotation = Vector3(-0.2, 0, side * 0.25)
			_bat = Shapes.cylinder(_arms[1], 0.065, 0.95, Paws.grip_point("monkey_arm", 1.0) + Vector3(0, 0, -0.36), Color.WHITE)
			(_bat.mesh as CylinderMesh).bottom_radius = 0.026
			_bat.rotation.x = -PI * 0.5
			_bat.material_override = Surfaces.of("crate", 0.7, Color(0.8, 0.55, 0.35))


func _part(parent: Node3D, id: String) -> void:
	Surfaces.model(parent, id, Surfaces.skin(0.6, 0.0, 0.3))
	Surfaces.fur(parent, id, 0.042)


## Большие блестящие глаза. Веки закрываются, когда узел сплющен.
func _eye(head: Node3D, side: float) -> void:
	var eye := Node3D.new()
	eye.position = Vector3(side * 0.102, 0.205, -0.2)
	head.add_child(eye)
	_eyes.append(eye)
	for layer: Array in [[Vector3(0.15, 0.17, 0.13), Vector3.ZERO, Color(0.97, 0.96, 0.93)],
			[Vector3(0.115, 0.132, 0.05), Vector3(-side * 0.008, 0, -0.047), Color(0.36, 0.17, 0.05)],
			[Vector3(0.082, 0.1, 0.03), Vector3(-side * 0.008, 0, -0.063), Color(0.02, 0.012, 0.01)],
			[Vector3(0.036, 0.042, 0.016), Vector3(-side * 0.008 + 0.024, 0.03, -0.075), Color.WHITE],
			[Vector3(0.018, 0.02, 0.012), Vector3(-side * 0.008 - 0.02, -0.024, -0.077), Color.WHITE]]:
		var part: MeshInstance3D = Shapes.ball(eye, layer[0] as Vector3, layer[1] as Vector3, layer[2] as Color)
		(part.material_override as StandardMaterial3D).roughness = 0.06
		if (layer[0] as Vector3).x < 0.04:
			Shapes.glow(part, Color.WHITE, 0.6)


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
	_time += delta
	_body.visible = not (_player.climber.is_boxed() and _player.climber.place == Climber.Place.BOX)
	# Моргает, качает головой и косится на монстра.
	if _time > _blink_at:
		_blink_at = _time + (0.25 if randf() < 0.2 else randf_range(1.8, 4.5))
	var closed: float = clampf((_blink_at - _time - 0.12) * 12.0, 0.08, 1.0)
	var threat: Monster = _player.session.nearest_monster(_player.global_position)
	var scared: bool = threat != null and _player.global_position.distance_to(threat.global_position) < 6.0
	for eye: Node3D in _eyes:
		eye.scale = Vector3(1, closed, 1) * (1.12 if scared else 1.0)
	_head.rotation = Vector3(sin(_time * 1.3) * 0.04, sin(_time * 0.7) * 0.18, sin(_time * 1.9) * 0.07)
	if scared:
		_head.rotation += Vector3(0, 0, sin(_time * 45.0) * 0.02)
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
	_pose_knock(delta)
	if _player.climber.is_up():
		# Сидит на корточках, поджав лапы.
		_body.position.y = -0.22
		_body.rotation.x = -0.25
		for index: int in 2:
			_legs[index].rotation.x = 1.3
			_arms[index].rotation = Vector3(0.7, 0, (index * 2 - 1) * 0.35)
	Paws.pose_to(_arms[0], &"open")
	var armed: bool = _player.session.armory.held.has(_player.role)
	if _bat != null:
		_bat.visible = not armed
	if armed and _swing <= 0.0:
		_arms[1].rotation.x = 0.9
	Paws.pose_to(_arms[1], &"grip" if armed or _player.role == Types.Role.BLIND or _swing > 0.0 else &"open")
	var alarm: bool = _player.session.clock < _player.gesture_until and _player.gesture == Types.Gesture.DANGER
	if _lamp != null:
		var blink: bool = alarm and fmod(_time, 0.2) < 0.12
		_lamp.scale = Vector3.ONE * (0.2 if blink else 0.05)
		(_lamp.material_override as StandardMaterial3D).emission = Color(1, 0.05, 0.02) if alarm else Types.ROLE_COLORS[_player.role]
	if _player.session.clock < _player.gesture_until:
		_pose_gesture()


## Кувыркается в полёте, шлёпается и встаёт.
func _pose_knock(delta: float) -> void:
	if _player.airborne:
		_tumble += delta * 9.0
		_body.rotation = Vector3(_tumble, 0, _tumble * 0.3)
		_body.position.y = 0.35
		for index: int in 2:
			_arms[index].rotation = Vector3(2.4 + sin(_time * 30.0 + index) * 0.6, 0, (index * 2 - 1) * 1.1)
			_legs[index].rotation.x = sin(_time * 27.0 + index * PI) * 1.1
	elif _player.is_down():
		_tumble = 0.0
		var rise: float = clampf((_player.down_until - _player.session.clock) / Player.STAND_UP_SECONDS, 0.0, 1.0)
		_body.rotation.x = -1.4 * rise
		_body.position.y = 0.15 * rise
	else:
		_tumble = 0.0


## Поворот руки: x = PI/2 — рука смотрит вперёд, z — в сторону.
func _pose_gesture() -> void:
	var beat: float = sin(_player.session.clock * 11.0)
	match _player.gesture:
		Types.Gesture.FORWARD:
			_arms[1].rotation = Vector3(1.55 + beat * 0.2, 0, 0)
			Paws.pose_to(_arms[1], &"point")
		Types.Gesture.BACK:
			_arms[0].rotation = Vector3(-1.2 + beat * 0.2, 0, -0.3)
			_arms[1].rotation = Vector3(-1.2 + beat * 0.2, 0, 0.3)
		Types.Gesture.LEFT:
			_arms[0].rotation = Vector3(0, 0, -1.6 + beat * 0.15)
			Paws.pose_to(_arms[0], &"point")
		Types.Gesture.RIGHT:
			_arms[1].rotation = Vector3(0, 0, 1.6 + beat * 0.15)
			Paws.pose_to(_arms[1], &"point")
		Types.Gesture.STOP:
			_arms[0].rotation = Vector3(2.3, 0, 0.45)
			_arms[1].rotation = Vector3(2.3, 0, -0.45)
		Types.Gesture.DANGER:
			# Прыгает и машет обеими лапами над головой.
			var wave: float = sin(_time * 22.0) * 0.55
			_arms[0].rotation = Vector3(2.8, 0, 0.5 + wave)
			_arms[1].rotation = Vector3(2.8, 0, -0.5 + wave)
			_body.position.y = absf(sin(_time * 11.0)) * 0.22
		Types.Gesture.FOLLOW:
			_arms[1].rotation = Vector3(2.4 + beat * 0.7, 0, 0.2)
