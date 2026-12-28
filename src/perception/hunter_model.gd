class_name HunterModel
extends Node3D
## Охотник: сутулая туша с длинными руками, лишними глазами и слишком широкой улыбкой.

const HIDE: Color = Color(0.36, 0.22, 0.31)
const PALE: Color = Color(0.62, 0.5, 0.5)

var _hunter: Hunter
var _body: Node3D = Node3D.new()
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _eyes: Array[MeshInstance3D] = []
var _jaw: MeshInstance3D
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
	Shapes.ball(_body, Vector3(1.35, 1.5, 1.1), Vector3(0, 1.45, 0.1), HIDE)
	Shapes.ball(_body, Vector3(0.9, 0.9, 0.5), Vector3(0, 1.2, -0.3), PALE.darkened(0.35))
	Shapes.ball(_body, Vector3(1.0, 0.85, 0.85), Vector3(0, 2.15, -0.35), HIDE.lightened(0.05))
	Shapes.ball(_body, Vector3(0.82, 0.4, 0.3), Vector3(0, 1.98, -0.68), Color(0.25, 0.02, 0.04))
	_jaw = Shapes.ball(_body, Vector3(0.86, 0.22, 0.42), Vector3(0, 1.8, -0.62), PALE.darkened(0.2))
	for index: int in 9:
		var along: float = (index - 4) * 0.085
		var depth: float = -0.83 + absf(along) * 0.35
		var tooth: MeshInstance3D = Shapes.cone(_body, 0.035, 0.16, Vector3(along, 2.07, depth), Color(0.93, 0.88, 0.7))
		tooth.rotation.x = PI
	for spot: Vector3 in [Vector3(-0.22, 2.34, 0.17), Vector3(0.24, 2.3, 0.2), Vector3(-0.02, 2.48, 0.11),
			Vector3(0.38, 2.42, 0.09), Vector3(-0.4, 2.22, 0.1)]:
		var eye: MeshInstance3D = Shapes.ball(_body, Vector3.ONE * spot.z, Vector3(spot.x, spot.y, -0.7 + absf(spot.x) * 0.4), Color(1, 0.8, 0.2))
		Shapes.glow(eye, Color(1.0, 0.55, 0.1), 2.0)
		_eyes.append(eye)
	for index: int in 5:
		var spike: MeshInstance3D = Shapes.cone(_body, 0.1, 0.45, Vector3(0, 2.3 - index * 0.28, 0.45 + sin(index * 0.8) * 0.2), PALE)
		spike.rotation.x = 0.9
	for side: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.68, 1.95, 0)
		_body.add_child(arm)
		Shapes.ball(arm, Vector3(0.36, 1.0, 0.36), Vector3(side * 0.08, -0.4, 0), HIDE)
		Shapes.ball(arm, Vector3(0.28, 1.0, 0.28), Vector3(side * 0.12, -1.1, -0.1), HIDE.lightened(0.05))
		for claw: int in 3:
			var nail: MeshInstance3D = Shapes.cone(arm, 0.05, 0.36, Vector3(side * 0.12 + (claw - 1) * 0.1, -1.65, -0.18), PALE)
			nail.rotation.x = PI + 0.4
		_arms.append(arm)
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.3, 0.85, 0.1)
		_body.add_child(leg)
		Shapes.ball(leg, Vector3(0.4, 0.95, 0.42), Vector3(0, -0.38, 0), HIDE)
		Shapes.ball(leg, Vector3(0.38, 0.18, 0.6), Vector3(0, -0.78, -0.12), HIDE.lightened(0.05))
		_legs.append(leg)
	_glow.position = Vector3(0, 2.2, -1.1)
	_glow.omni_range = 5.0
	_glow.light_color = Color(1.0, 0.25, 0.08)
	add_child(_glow)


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
	_jaw.position.y = 1.8 - rage * 0.28 - absf(sin(_walk * 0.5)) * 0.04
	_glow.light_energy = (1.6 if _hunter.enraged else 0.3) + rage * 5.0
	for eye: MeshInstance3D in _eyes:
		(eye.material_override as StandardMaterial3D).emission_energy_multiplier = (4.0 if _hunter.enraged else 1.6) + rage * 8.0
