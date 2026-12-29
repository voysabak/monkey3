class_name BruteModel
extends Node3D
## Завхоз: один глаз, усы щёткой, швабра и связка ключей.

var _brute: Brute
var _body: Node3D = Node3D.new()
var _head: Node3D = Node3D.new()
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _eye: Node3D = Node3D.new()
var _badge: Node3D
var _ice: Node3D = Node3D.new()
var _walk: float = 0.0
var _hurt: float = 0.0
var _death: float = 0.0


static func create(brute: Brute) -> BruteModel:
	var model := BruteModel.new()
	model._brute = brute
	model._build()
	Shapes.set_layer(model, Types.LAYER_ACTORS)
	EventBus.critter_hurt.connect(func(id: int, _by: Types.Role) -> void:
		if id == brute.id:
			model._hurt = 1.0)
	return model


func _part(parent: Node3D, id: String) -> void:
	Surfaces.model(parent, id, Surfaces.skin(0.75, 0.15, 0.5))
	Surfaces.fur(parent, id, 0.08, 110.0)


func _build() -> void:
	add_child(_body)
	_part(_body, "brute_body")
	_head.position = Vector3(0, 2.08, -0.2)
	_body.add_child(_head)
	_part(_head, "brute_head")
	_eye.position = Vector3(0, 0.27, -0.27)
	_head.add_child(_eye)
	Shapes.ball(_eye, Vector3(0.27, 0.25, 0.17), Vector3.ZERO, Color(0.98, 0.95, 0.82))
	var iris: MeshInstance3D = Shapes.ball(_eye, Vector3(0.13, 0.13, 0.06), Vector3(0, 0, -0.068), Color(0.9, 0.35, 0.05))
	Shapes.glow(iris, Color(1.0, 0.4, 0.05), 1.6)
	Shapes.ball(_eye, Vector3(0.055, 0.09, 0.03), Vector3(0, 0, -0.092), Color(0.02, 0.01, 0.01))
	for side: float in [-1.0, 1.0]:
		var letter: String = "l" if side < 0.0 else "r"
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.66, 1.84, 0.04)
		_body.add_child(arm)
		_part(arm, "brute_arm_" + letter)
		_arms.append(arm)
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.27, 0.86, 0.02)
		add_child(leg)
		_part(leg, "brute_leg")
		_legs.append(leg)
	var mop := Node3D.new()
	mop.position = Vector3(0.1, -1.14, -0.2)
	_arms[1].add_child(mop)
	var stick: MeshInstance3D = Furniture.tube(mop, 0.03, 0.03, 2.0, Vector3(0, 0, -0.55), Surfaces.of("crate", 0.7, Color(0.85, 0.6, 0.38)))
	stick.rotation.x = PI * 0.5
	for index: int in 14:
		var strand: MeshInstance3D = Furniture.ball(mop, Vector3(0.07, 0.07, 0.5), Vector3(sin(index * 2.4) * 0.13, cos(index * 1.9) * 0.1, -1.7), Furniture.paint(Color(0.75, 0.73, 0.65).darkened((index % 3) * 0.12), 0.95))
		strand.rotation = Vector3(cos(index * 1.9) * 0.4, -sin(index * 2.4) * 0.4, 0)
	# Ключи от всех дверей, кроме нужной.
	for index: int in 7:
		var key: MeshInstance3D = Furniture.box(_body, Vector3(0.03, 0.17, 0.012), Vector3(-0.46 + index * 0.022, 0.68, -0.34), Furniture.paint(Color(0.9, 0.75, 0.3), 0.25, 0.0, 0.8))
		key.rotation.z = (index - 3) * 0.2
	_badge = HeldWeapon.build(&"badge")
	_badge.position = Vector3(0.0, 1.35, -0.6)
	_badge.rotation.x = 0.12
	_body.add_child(_badge)
	_add_ice()


## Глыба льда вокруг замороженного.
func _add_ice() -> void:
	add_child(_ice)
	var clear: StandardMaterial3D = Furniture.paint(Color(0.6, 0.88, 1.0, 0.42), 0.06, 0.25)
	for index: int in 9:
		var lump: MeshInstance3D = Furniture.box(_ice, Vector3(0.95, 1.3 + (index % 3) * 0.4, 0.95), Vector3(cos(index * 2.4) * 0.42, 0.75 + (index % 3) * 0.4, sin(index * 2.4) * 0.42), clear)
		lump.rotation = Vector3(sin(index * 3.1) * 0.25, index * 0.9, cos(index * 1.7) * 0.25)


func _process(delta: float) -> void:
	_hurt = maxf(0.0, _hurt - delta * 4.0)
	_badge.visible = not _brute.badge_lost
	_ice.visible = _brute.is_frozen()
	if not _brute.is_alive():
		_death = minf(1.0, _death + delta * 1.2)
		rotation.x = _death * PI * 0.48
		return
	if _brute.is_frozen():
		_body.position.x = randf_range(-1, 1) * _hurt * 0.05
		return
	var time: float = _brute.session.clock
	var speed: float = _brute.velocity.length()
	_walk += speed * delta * 1.7
	var stride: float = clampf(speed / 3.5, 0.0, 1.0)
	_body.position = Vector3(0, absf(sin(_walk)) * 0.09 * stride, 0)
	_body.rotation = Vector3(-0.12 * stride + _hurt * 0.12, 0, sin(_walk) * 0.09 * stride)
	_body.scale = Vector3(1.0 + sin(time * 2.0) * 0.012, 1, 1.0 + sin(time * 2.0) * 0.02)
	_head.rotation = Vector3(0, sin(time * 0.9) * 0.35 * (1.0 - stride), 0)
	_eye.rotation = Vector3(sin(time * 1.7) * 0.15, sin(time * 2.6) * 0.3, 0)
	for index: int in 2:
		var side: float = index * 2.0 - 1.0
		_legs[index].rotation.x = sin(_walk) * 0.7 * side * stride
		_arms[index].rotation = Vector3(0.3 - sin(_walk) * 0.4 * side * stride, 0, side * 0.12)
	match _brute.state:
		Brute.State.SEARCH:
			_head.rotation.y = sin(time * 3.0) * 0.9
		Brute.State.WINDUP:
			var rage: float = smoothstep(0.0, 0.6, _brute.windup_progress)
			_body.rotation.x = rage * 0.3
			for index: int in 2:
				_arms[index].rotation = Vector3(0.3 + rage * 2.6, 0, (0.5 - index) * 0.4)
		Brute.State.REST:
			# Швабра в полу.
			_body.rotation.x = -0.45
			for arm: Node3D in _arms:
				arm.rotation.x = 0.7
		Brute.State.FETCH:
			_body.rotation.x = -0.75 + sin(time * 9.0) * 0.05
			for arm: Node3D in _arms:
				arm.rotation.x = 1.2 + sin(time * 12.0) * 0.2
		Brute.State.STUN:
			_pose_stun(time)


func _pose_stun(time: float) -> void:
	var shock: bool = _brute.stun_kind == &"current"
	_body.rotation = Vector3(0, 0, sin(time * (60.0 if shock else 5.0)) * (0.07 if shock else 0.16))
	_head.rotation = Vector3(0.2, sin(time * 8.0) * 0.6, 0.2)
	for index: int in 2:
		var side: float = index * 2.0 - 1.0
		_arms[index].rotation = Vector3(0.2, 0, side * (1.5 + sin(time * 55.0 + index) * 0.12)) if shock else Vector3(0.9 + sin(time * 7.0 + index) * 0.4, 0, side * 0.5)
