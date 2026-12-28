class_name BlindVision
extends MeshInstance3D
## Экран слепой: темнота и контуры стен во время импульса эха.

var _session: Session
var _material: ShaderMaterial = ShaderMaterial.new()
var _pulse_at: float = -100.0


static func create(session: Session) -> BlindVision:
	var vision := BlindVision.new()
	vision._session = session
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	vision.mesh = quad
	vision._material.shader = load("res://src/perception/blind_vision.gdshader") as Shader
	vision._material.render_priority = 100
	vision._material.set_shader_parameter("pulse_radius", session.stats.get_value(Types.Role.BLIND, &"echo_radius"))
	vision._material.set_shader_parameter("pulse_duration", session.stats.get_value(Types.Role.BLIND, &"echo_duration"))
	vision.material_override = vision._material
	vision.extra_cull_margin = 16384.0
	vision.position.z = -1.0
	EventBus.echo_pulsed.connect(vision._on_pulse)
	return vision


func _on_pulse(origin: Vector3) -> void:
	_pulse_at = _session.clock
	_material.set_shader_parameter("pulse_origin", origin + Vector3.UP * Player.EYE_HEIGHT)


func _process(_delta: float) -> void:
	_material.set_shader_parameter("pulse_age", _session.clock - _pulse_at)
