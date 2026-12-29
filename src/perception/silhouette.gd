class_name Silhouette
extends Node3D
## Силуэт для слепой: пока источник шумит, видны его очертания, даже сквозь стены.
## Затих — исчез. Обычную модель слепая по-прежнему не видит.

const SECONDS: float = 1.3
const HEARING: float = 24.0

var level: float = 0.0
var _source: StringName
var _session: Session
var _material: ShaderMaterial = ShaderMaterial.new()


## Повторяет все части модели и двигается вместе с ними.
static func attach(session: Session, model: Node3D, source: StringName, color: Color) -> Silhouette:
	var view := Silhouette.new()
	view._session = session
	view._source = source
	view._material.shader = load("res://src/perception/silhouette.gdshader") as Shader
	view._material.set_shader_parameter("tint", color)
	view._material.set_shader_parameter("level", 0.0)
	view._material.render_priority = 110
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		if part.layers != Types.LAYER_ACTORS:
			continue
		var copy := MeshInstance3D.new()
		copy.mesh = part.mesh
		copy.layers = Types.LAYER_ECHO
		copy.material_override = view._material
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.add_child(copy)
	model.add_child(view)
	EventBus.noise_made.connect(view._on_noise)
	return view


func _on_noise(source: StringName, point: Vector3, loudness: float) -> void:
	if source != _source or loudness <= 0.0:
		return
	var distance: float = point.distance_to(_session.players[Types.Role.BLIND].global_position)
	level = maxf(level, clampf((1.0 - distance / HEARING) * (0.6 + loudness), 0.0, 0.8))


func _process(delta: float) -> void:
	level = maxf(0.0, level - delta / SECONDS)
	_material.set_shader_parameter("level", level)
