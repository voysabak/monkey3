class_name Vibrations
extends Node3D
## Глухая чувствует пол: шаги и удары монстров расходятся кругами, видными и сквозь стены.

const REACH: float = 22.0
const SECONDS: float = 0.9

var _session: Session
var _mesh: TorusMesh = TorusMesh.new()


static func create(session: Session) -> Vibrations:
	var view := Vibrations.new()
	view._session = session
	view._mesh.inner_radius = 0.93
	view._mesh.outer_radius = 1.0
	view._mesh.rings = 48
	view._mesh.ring_segments = 4
	EventBus.noise_made.connect(view._on_noise)
	EventBus.impact.connect(func(point: Vector3, power: float) -> void: view._ripple(point, 4.0 * power))
	return view


func _on_noise(source: StringName, point: Vector3, loudness: float) -> void:
	# Рычание пол не трясёт — только шаги.
	if source == &"hunter" and loudness >= 1.0:
		_ripple(point, 2.2)
	elif source.begins_with("m"):
		_ripple(point, 1.9 if loudness >= 1.0 else 0.9)


func _ripple(point: Vector3, size: float) -> void:
	var distance: float = point.distance_to(_session.players[Types.Role.DEAF].global_position)
	if distance > REACH:
		return
	var strength: float = 1.0 - distance / REACH * 0.7
	for delay: float in [0.0, 0.16]:
		var ring := MeshInstance3D.new()
		ring.mesh = _mesh
		ring.layers = Types.LAYER_TRACKS
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.no_depth_test = true
		material.albedo_color = Color(0.3, 0.9, 1.0, 0.0)
		ring.material_override = material
		add_child(ring)
		ring.global_position = Vector3(point.x, 0.06, point.z)
		ring.scale = Vector3(0.2, 0.2, 0.2)
		var tween: Tween = ring.create_tween()
		tween.tween_interval(delay)
		tween.tween_property(material, "albedo_color:a", 0.5 * strength, 0.05)
		tween.tween_property(ring, "scale", Vector3(size, 0.2, size), SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.parallel().tween_property(material, "albedo_color:a", 0.0, SECONDS)
		tween.tween_callback(ring.queue_free)
