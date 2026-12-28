class_name AttackEffects
extends Node3D
## Предупреждения и эффекты атак монстра: зона на полу, слизь, язык, брызги.

var _session: Session
var _zone: MeshInstance3D = MeshInstance3D.new()
var _zone_material: StandardMaterial3D = StandardMaterial3D.new()
var _tongue: MeshInstance3D
var _tongue_until: float = -1.0
var _barrel: Node3D = Node3D.new()
var _ring_mesh: TorusMesh = TorusMesh.new()
var _tongue_role: Types.Role = Types.Role.NONE


static func create(session: Session) -> AttackEffects:
	var effects := AttackEffects.new()
	effects._session = session
	effects._build()
	return effects


func _build() -> void:
	_zone_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_zone_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_zone_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_zone.material_override = _zone_material
	_zone.layers = Types.LAYER_ACTORS
	_zone.visible = false
	add_child(_zone)
	_tongue = Furniture.tube(self, 0.09, 0.05, 1.0, Vector3.ZERO, Furniture.paint(Color(0.75, 0.12, 0.2), 0.15))
	_tongue.visible = false
	add_child(_barrel)
	Furniture.tube(_barrel, 0.41, 0.41, 1.1, Vector3.ZERO, Surfaces.of("rust", 1.6, Color(1.0, 0.75, 0.45)))
	for height: float in [-0.5, 0.0, 0.5]:
		Furniture.tube(_barrel, 0.44, 0.44, 0.06, Vector3.UP * height, Surfaces.of("rust", 1.6, Color(1.0, 0.75, 0.45)))
	_barrel.visible = false
	_ring_mesh.inner_radius = 0.86
	_ring_mesh.outer_radius = 1.0
	EventBus.impact.connect(_on_impact)
	EventBus.enemy_windup_started.connect(_on_windup)
	EventBus.enemy_attack_resolved.connect(_on_resolved)
	EventBus.enemy_damaged.connect(func(_id: int, _by: Types.Role, amount: int) -> void:
		_burst(_session.hunter.global_position + Vector3.UP * 1.5, Color(0.35, 0.02, 0.05), mini(26, 8 + floori(amount / 6.0)), 3.5, 180.0, Vector3.UP, 0.05))


func _on_windup(_id: int, target: Types.Role, _duration: float) -> void:
	var hunter: Hunter = _session.hunter
	_zone.visible = hunter.attack_id in [&"sneeze", &"leap", &"tongue", &"swipe", &"stomp", &"charge", &"throw", &"roar"]
	_tongue_role = target
	if _zone.visible:
		_zone.mesh = _lane(hunter._attack.reach, 1.5) if hunter.attack_id == &"charge" else _fan(hunter._attack.reach, minf(hunter._attack.arc, 179.9))


## Ударная волна: кольцо пыли и осколки пола.
func _on_impact(point: Vector3, power: float) -> void:
	_burst(point + Vector3.UP * 0.15, Color(0.4, 0.38, 0.35), int(45 * power), 6.0 * power, 80.0, Vector3.UP, 0.08)
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh
	ring.layers = Types.LAYER_ACTORS
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.8, 0.72, 0.6, 0.5)
	ring.material_override = material
	add_child(ring)
	ring.global_position = point + Vector3.UP * 0.12
	ring.scale = Vector3(0.4, 0.5, 0.4)
	var tween: Tween = ring.create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3(4.6, 0.3, 4.6) * power, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.45)
	tween.chain().tween_callback(ring.queue_free)


func _on_resolved(_id: int, role: Types.Role, _avoided: bool) -> void:
	var hunter: Hunter = _session.hunter
	if role != hunter.target:
		return
	match hunter.attack_id:
		&"sneeze":
			_burst(hunter.global_position + Vector3.UP * 2.0 + hunter.facing() * 0.8, Color(0.5, 0.85, 0.15), 130, 13.0, 24.0, hunter.facing(), 0.09)
		&"tongue":
			_tongue_until = _session.clock + 0.45


func _process(_delta: float) -> void:
	var hunter: Hunter = _session.hunter
	if hunter == null:
		return
	_zone.visible = _zone.visible and hunter.state == Hunter.State.WINDUP
	if _zone.visible:
		var leap: bool = hunter.attack_id in [&"leap", &"throw"]
		_zone.global_position = (hunter.leap_to if leap else hunter.global_position) + Vector3.UP * 0.05
		_zone.rotation.y = hunter.rotation.y
		var pulse: float = 0.06 + 0.16 * hunter.windup_progress + 0.04 * sin(_session.clock * 22.0)
		_zone_material.albedo_color = Color(Color(0.45, 0.9, 0.1) if hunter.attack_id == &"sneeze" else Color(1.0, 0.1, 0.05), pulse)
	_update_barrel(hunter)
	_tongue.visible = _session.clock < _tongue_until and hunter.is_alive()
	if _tongue.visible:
		var from: Vector3 = hunter.global_position + Vector3.UP * 1.95 + hunter.facing() * 0.6
		var to: Vector3 = _session.players[_tongue_role].global_position + Vector3.UP * 1.0
		_tongue.global_position = (from + to) * 0.5
		_tongue.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
		_tongue.scale = Vector3(1, from.distance_to(to), 1)


## Сначала бочка поднята над головой, потом летит по дуге.
func _update_barrel(hunter: Hunter) -> void:
	_barrel.visible = hunter.attack_id == &"throw" and hunter.state == Hunter.State.WINDUP and hunter.windup_progress > 0.15
	if not _barrel.visible:
		return
	var held: Vector3 = hunter.global_position + Vector3.UP * 3.2 + hunter.facing() * 0.2
	var part: float = hunter.leap_progress
	_barrel.global_position = held.lerp(hunter.leap_to + Vector3.UP * 0.4, part) + Vector3.UP * sin(part * PI) * 0.6
	_barrel.rotation = Vector3(part * 11.0, hunter.rotation.y, PI * 0.5)


static func _lane(length: float, half: float) -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(half * 2.0, length)
	mesh.orientation = PlaneMesh.FACE_Y
	mesh.center_offset = Vector3(0, 0, -length * 0.5)
	return mesh


## Сектор на полу, вершина в начале координат, смотрит в -Z.
static func _fan(reach: float, arc: float) -> ArrayMesh:
	var points := PackedVector3Array()
	var steps: int = 28
	for index: int in steps:
		points.append(Vector3.ZERO)
		for next: int in [index, index + 1]:
			var angle: float = deg_to_rad(lerpf(-arc, arc, float(next) / steps))
			points.append(Vector3(sin(angle), 0, -cos(angle)) * reach)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _burst(point: Vector3, color: Color, amount: int, speed: float, spread: float, direction: Vector3, size: float) -> void:
	var drops := CPUParticles3D.new()
	drops.one_shot = true
	drops.explosiveness = 0.92
	drops.amount = amount
	drops.lifetime = 0.9
	drops.direction = direction
	drops.spread = spread
	drops.initial_velocity_min = speed * 0.4
	drops.initial_velocity_max = speed
	drops.gravity = Vector3(0, -7, 0)
	drops.scale_amount_min = 0.3
	drops.scale_amount_max = 1.4
	var drop := SphereMesh.new()
	drop.radius = size
	drop.height = size * 2.0
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = Furniture.paint(color, 0.1, 0.05 if color.g > 0.5 else 0.0)
	drops.mesh = drop
	drops.layers = Types.LAYER_ACTORS
	add_child(drops)
	drops.global_position = point
	drops.finished.connect(drops.queue_free)
	drops.emitting = true
