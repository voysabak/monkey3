class_name AttackEffects
extends Node3D
## Предупреждения и эффекты атак монстра: зона на полу, слизь, язык, брызги.

var _session: Session
var _zone: MeshInstance3D = MeshInstance3D.new()
var _zone_material: StandardMaterial3D = StandardMaterial3D.new()
var _tongue: MeshInstance3D
var _tongue_until: float = -1.0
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
	EventBus.enemy_windup_started.connect(_on_windup)
	EventBus.enemy_attack_resolved.connect(_on_resolved)
	EventBus.enemy_damaged.connect(func(_id: int, _by: Types.Role, amount: int) -> void:
		_burst(_session.hunter.global_position + Vector3.UP * 1.5, Color(0.35, 0.02, 0.05), mini(26, 8 + floori(amount / 6.0)), 3.5, 180.0, Vector3.UP, 0.05))


func _on_windup(_id: int, target: Types.Role, _duration: float) -> void:
	var hunter: Hunter = _session.hunter
	_zone.visible = hunter.attack_id in [&"sneeze", &"leap", &"tongue"]
	_tongue_role = target
	if _zone.visible:
		_zone.mesh = _fan(hunter._attack.reach, minf(hunter._attack.arc, 179.9))


func _on_resolved(_id: int, role: Types.Role, _avoided: bool) -> void:
	var hunter: Hunter = _session.hunter
	if role != hunter.target:
		return
	match hunter.attack_id:
		&"sneeze":
			_burst(hunter.global_position + Vector3.UP * 2.0 + hunter.facing() * 0.8, Color(0.5, 0.85, 0.15), 130, 13.0, 24.0, hunter.facing(), 0.09)
		&"tongue":
			_tongue_until = _session.clock + 0.45
		&"leap":
			_burst(hunter.global_position + Vector3.UP * 0.2, Color(0.4, 0.38, 0.35), 40, 5.0, 85.0, Vector3.UP, 0.08)


func _process(_delta: float) -> void:
	var hunter: Hunter = _session.hunter
	if hunter == null:
		return
	_zone.visible = _zone.visible and hunter.state == Hunter.State.WINDUP
	if _zone.visible:
		var leap: bool = hunter.attack_id == &"leap"
		_zone.global_position = (hunter.leap_to if leap else hunter.global_position) + Vector3.UP * 0.05
		_zone.rotation.y = hunter.rotation.y
		var pulse: float = 0.06 + 0.16 * hunter.windup_progress + 0.04 * sin(_session.clock * 22.0)
		_zone_material.albedo_color = Color(Color(0.45, 0.9, 0.1) if hunter.attack_id == &"sneeze" else Color(1.0, 0.1, 0.05), pulse)
	_tongue.visible = _session.clock < _tongue_until and hunter.is_alive()
	if _tongue.visible:
		var from: Vector3 = hunter.global_position + Vector3.UP * 1.95 + hunter.facing() * 0.6
		var to: Vector3 = _session.players[_tongue_role].global_position + Vector3.UP * 1.0
		_tongue.global_position = (from + to) * 0.5
		_tongue.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
		_tongue.scale = Vector3(1, from.distance_to(to), 1)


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
