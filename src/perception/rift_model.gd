class_name RiftModel
extends Node3D
## Разлом в шлюзе: открывается после последней охоты, а в финале раскрывается настежь или схлопывается.

const HUM_SECONDS: float = 1.6

var _session: Session
var _open: float = 0.0
var _hum_at: float = 0.0
var _material: ShaderMaterial = ShaderMaterial.new()
var _light: OmniLight3D = OmniLight3D.new()
var _shards: Array[MeshInstance3D] = []


static func create(session: Session, for_blind: bool) -> RiftModel:
	var model := RiftModel.new()
	model._session = session
	model.position = session.rift_point()
	model._material.shader = load("res://src/perception/rift.gdshader") as Shader
	var sheet := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(4.4, 3.3)
	sheet.mesh = quad
	sheet.material_override = model._material
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(sheet)
	Shapes.set_layer(sheet, Types.LAYER_ACTORS)
	# Осколки пола и стен кружат вокруг. По ним слепая и узнаёт разлом.
	var ring := Node3D.new()
	model.add_child(ring)
	for index: int in 14:
		var shard: MeshInstance3D = Shapes.ball(ring, Vector3(0.12, 0.2, 0.08) * (0.7 + index % 3 * 0.35), Vector3.ZERO, Color(0.4, 0.36, 0.46))
		shard.rotation = Vector3(index, index * 2.0, index * 0.7)
		model._shards.append(shard)
	Shapes.set_layer(ring, Types.LAYER_ACTORS)
	model._light.light_color = Color(0.75, 0.35, 1.0)
	model._light.omni_range = 9.0
	model._light.position.z = -0.8
	model.add_child(model._light)
	if for_blind:
		Silhouette.attach(session, ring, &"rift", Color(0.8, 0.4, 1.0))
	model._apply()
	return model


func _process(delta: float) -> void:
	var state: MatchState = _session.match_state
	var goal: float = 0.0
	if state.phase == Types.Phase.EVACUATION:
		goal = 0.4
	elif state.phase == Types.Phase.CHOICE:
		goal = 0.55
	elif state.ending == Types.Ending.RESTORE:
		goal = 1.0
	_open = move_toward(_open, goal, delta * 0.35)
	_apply()
	if visible and _session.clock >= _hum_at and state.is_running():
		_hum_at = _session.clock + HUM_SECONDS
		EventBus.noise_made.emit(&"rift", global_position, 0.8)


func _apply() -> void:
	visible = _open > 0.0
	_material.set_shader_parameter("open", _open)
	scale = Vector3.ONE * (0.75 + _open * 0.27)
	_light.light_energy = _open * 7.0
	var time: float = Time.get_ticks_msec() * 0.001
	for index: int in _shards.size():
		var angle: float = TAU * index / _shards.size() + time * 0.5
		_shards[index].position = Vector3(cos(angle) * 1.7, sin(angle) * 1.45, sin(time + index) * 0.3)
