class_name BlindVision
extends MeshInstance3D
## Экран слепой: темнота, контуры стен во время импульса эха и вокруг каждого звука.

## Столько звуков помнит шейдер.
const SOUNDS: int = 8

var _session: Session
var _material: ShaderMaterial = ShaderMaterial.new()
var _pulse_at: float = -100.0
var _sounds: Array[Vector4] = []
var _heard_at: Array[float] = []
var _next: int = 0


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
	for index: int in SOUNDS:
		vision._sounds.append(Vector4.ZERO)
		vision._heard_at.append(-100.0)
	EventBus.noise_made.connect(func(_source: StringName, point: Vector3, loudness: float) -> void:
		if loudness > 0.0:
			vision._on_sound(point, 1.5 + 2.5 * loudness))
	EventBus.impact.connect(func(point: Vector3, power: float) -> void: vision._on_sound(point, 7.0 * power))
	return vision


func _on_pulse(origin: Vector3) -> void:
	_pulse_at = _session.clock
	_material.set_shader_parameter("pulse_origin", origin + Vector3.UP * Player.EYE_HEIGHT)


func _on_sound(point: Vector3, reach: float) -> void:
	_sounds[_next] = Vector4(point.x, 0.6, point.z, reach)
	_heard_at[_next] = _session.clock
	_next = (_next + 1) % SOUNDS


func _process(_delta: float) -> void:
	var ages := PackedFloat32Array()
	for born: float in _heard_at:
		ages.append(_session.clock - born)
	_material.set_shader_parameter("sounds", _sounds)
	_material.set_shader_parameter("sound_ages", ages)
	_material.set_shader_parameter("pulse_age", _session.clock - _pulse_at)
