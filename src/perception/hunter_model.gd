class_name HunterModel
extends Node3D
## Охотник: сутулая туша с длинными руками, лишними глазами и слишком широкой улыбкой.

var _hunter: Hunter
var _body: Node3D = Node3D.new()
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _eyes: Array[MeshInstance3D] = []
var _head: Node3D = Node3D.new()
var _jaw: Node3D = Node3D.new()
var _weak: Node3D = Node3D.new()
var _glow: OmniLight3D = OmniLight3D.new()
var _walk: float = 0.0
var _flinch: float = 0.0
var _slam: float = 0.0
var _death: float = 0.0


static func create(hunter: Hunter) -> HunterModel:
	var model := HunterModel.new()
	model._hunter = hunter
	model._build()
	Shapes.set_layer(model, Types.LAYER_ACTORS)
	model._build_weak_spot()
	EventBus.enemy_damaged.connect(model._on_damaged)
	EventBus.enemy_attack_resolved.connect(model._on_attack)
	return model


func _on_damaged(id: int, _by: Types.Role, _amount: int) -> void:
	if id == _hunter.id:
		_flinch = 1.0


func _on_attack(id: int, _target: Types.Role, _avoided: bool) -> void:
	if id == _hunter.id:
		_slam = 1.0


func _build() -> void:
	add_child(_body)
	var hide: StandardMaterial3D = Surfaces.skin(0.75, 0.25, 0.7, true)
	Surfaces.model(_body, "hunter_body", hide)
	_head.position = Vector3(0, 2.1, -0.26)
	_body.add_child(_head)
	Surfaces.model(_head, "hunter_head", hide)
	_jaw.position = Vector3(0, -0.1, 0.0)
	_head.add_child(_jaw)
	Surfaces.model(_jaw, "hunter_jaw", hide)
	for index: int in 13:
		var along: float = (index - 6) / 6.0
		var size: float = 0.1 + 0.07 * absf(sin(index * 2.3))
		var depth: float = lerpf(-0.5, -0.31, absf(along))
		_tooth(_head, Vector3(along * 0.3, -0.07 - size * 0.45, depth), size, PI)
		_tooth(_jaw, Vector3(along * 0.24, 0.02 + size * 0.35, depth + 0.06), size * 0.85, 0.0)
	for spot: Vector3 in [Vector3(-0.16, 0.2, 0.17), Vector3(0.17, 0.18, 0.21), Vector3(0.01, 0.29, 0.1),
			Vector3(0.31, 0.27, 0.085), Vector3(-0.31, 0.12, 0.1)]:
		var lift: float = sqrt(maxf(0.0, 1.0 - pow(spot.x / 0.4, 2.0) - pow((spot.y - 0.16) / 0.33, 2.0)))
		var point := Vector3(spot.x, spot.y, -0.05 - 0.36 * lift)
		var eye: MeshInstance3D = Shapes.ball(_head, Vector3.ONE * spot.z, point, Color(1, 0.75, 0.2))
		(eye.material_override as StandardMaterial3D).roughness = 0.05
		Shapes.glow(eye, Color(1.0, 0.42, 0.05), 0.7)
		_eyes.append(eye)
		var outward: Vector3 = (Vector3(spot.x * 0.5, 0, -1)).normalized()
		Shapes.ball(_head, Vector3(0.16, 0.62, 0.2) * spot.z, point + outward * spot.z * 0.44, Color.BLACK)
	for side: float in [-1.0, 1.0]:
		var letter: String = "l" if side < 0.0 else "r"
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.66, 1.98, 0.04)
		_body.add_child(arm)
		Surfaces.model(arm, "hunter_arm_" + letter, hide).scale = Vector3.ONE * 0.92
		_arms.append(arm)
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.24, 0.95, 0.12)
		_body.add_child(leg)
		Surfaces.model(leg, "hunter_leg", hide)
		_legs.append(leg)
	_glow.position = Vector3(0, 2.2, -1.1)
	_glow.omni_range = 5.0
	_glow.light_color = Color(1.0, 0.25, 0.08)
	add_child(_glow)


func _tooth(parent: Node3D, point: Vector3, size: float, turn: float) -> void:
	var tooth: MeshInstance3D = Shapes.cone(parent, 0.026, size, point, Color(0.86, 0.78, 0.55))
	tooth.rotation.x = turn
	(tooth.material_override as StandardMaterial3D).roughness = 0.25


## Пульсирующая рана на открытом боку. Рисуется поверх тела, но только для глухой.
func _build_weak_spot() -> void:
	add_child(_weak)
	for size: float in [0.62, 0.34]:
		var part: MeshInstance3D = Shapes.ball(_weak, Vector3.ONE * size, Vector3.ZERO, Color(0.2, 1.0, 1.0))
		var material: StandardMaterial3D = part.material_override
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.no_depth_test = true
		material.albedo_color = Color(0.1, 0.95, 1.0, 0.4) if size > 0.5 else Color(0.9, 1.0, 1.0, 0.95)
	Shapes.set_layer(_weak, Types.LAYER_WEAK_SPOT)


func _update_weak_spot() -> void:
	# Рана рисуется поверх тела, поэтому за стеной её надо прятать самим.
	_weak.visible = _hunter.is_alive() and _hunter.is_seen_by(Types.Role.DEAF)
	var spots: Dictionary[Types.Side, Vector3] = {
		Types.Side.LEFT: Vector3(-0.95, 1.4, 0), Types.Side.RIGHT: Vector3(0.95, 1.4, 0), Types.Side.BACK: Vector3(0, 1.5, 0.95),
	}
	_weak.position = spots[_hunter.weak_side]
	_weak.scale = Vector3.ONE * (1.0 + 0.2 * sin(Time.get_ticks_msec() * 0.009))


func _process(delta: float) -> void:
	_update_weak_spot()
	_flinch = maxf(0.0, _flinch - delta * 4.0)
	_slam = maxf(0.0, _slam - delta * 2.0)
	if not _hunter.is_alive():
		_death = minf(1.0, _death + delta * 1.4)
		_body.rotation.x = -_death * PI * 0.48
		_body.position.y = -_death * 0.1
		_glow.light_energy = 0.0
		for eye: MeshInstance3D in _eyes:
			(eye.material_override as StandardMaterial3D).emission_energy_multiplier = 0.0
		return
	var speed: float = _hunter.velocity.length()
	_walk += speed * delta * 1.7
	var rage: float = _hunter.windup_progress
	var stride: float = clampf(speed / 4.0, 0.0, 1.0)
	_body.position = Vector3(randf_range(-1, 1) * rage * 0.05, absf(sin(_walk)) * 0.12 * stride, _flinch * 0.25)
	_body.rotation = Vector3(-0.22 * stride + rage * 0.3 - _slam * 0.25 + _flinch * 0.25, 0, sin(_walk) * 0.08 * stride)
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		_legs[index].rotation.x = sin(_walk) * 0.8 * side * stride
		var raised: float = 2.9 * smoothstep(0.0, 0.45, rage)
		_arms[index].rotation.x = maxf(raised, _slam * 0.9) + sin(_walk) * 0.4 * -side * stride * (1.0 - rage)
		_arms[index].rotation.z = side * (0.12 + rage * 0.35)
	_jaw.rotation.x = -0.12 - rage * 0.65 - absf(sin(_walk * 0.5)) * 0.08
	_head.rotation = Vector3(0.1 * stride + rage * 0.2, sin(_walk * 0.5) * 0.12 * (1.0 - rage), randf_range(-1, 1) * rage * 0.05)
	_glow.light_energy = (1.0 if _hunter.enraged else 0.3) + rage * 1.8
	for eye: MeshInstance3D in _eyes:
		(eye.material_override as StandardMaterial3D).emission_energy_multiplier = (2.5 if _hunter.enraged else 0.8) + rage * 2.0
