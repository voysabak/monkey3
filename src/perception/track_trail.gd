class_name TrackTrail
extends Node3D
## Светящиеся следы монстра. Их видит только глухая; чем ярче, тем свежее.

const LIFETIME: float = 40.0

var _session: Session
var _prints: Array[Node3D] = []
var _born: Dictionary[Node3D, float] = {}
var _left: bool = false


static func create(session: Session) -> TrackTrail:
	var trail := TrackTrail.new()
	trail._session = session
	EventBus.track_left.connect(trail._on_track)
	return trail


func _on_track(point: Vector3, direction: Vector3, age: float) -> void:
	direction.y = 0.0
	if direction.length() < 0.01:
		return
	_left = not _left
	var mark := Node3D.new()
	add_child(mark)
	mark.position = point + Vector3.UP * 0.03
	# Мелкие монстры оставляют маленькие следы.
	mark.scale = Vector3.ONE * clampf(direction.length() / 1.7, 0.4, 1.0)
	mark.rotation.y = atan2(-direction.x, -direction.z)
	var side: float = -0.3 if _left else 0.3
	Shapes.ball(mark, Vector3(0.34, 0.02, 0.5), Vector3(side, 0, 0), Color.WHITE)
	for claw: int in 3:
		# Когти вытянуты вперёд: по ним видно, куда монстр ушёл.
		Shapes.ball(mark, Vector3(0.1, 0.02, 0.34), Vector3(side + (claw - 1) * 0.17, 0, -0.4), Color.WHITE)
	for part: Node in mark.get_children():
		var material: StandardMaterial3D = (part as MeshInstance3D).material_override
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	Shapes.set_layer(mark, Types.LAYER_TRACKS)
	_prints.append(mark)
	_born[mark] = _session.clock - age


func _process(_delta: float) -> void:
	for mark: Node3D in _prints.duplicate():
		var freshness: float = 1.0 - (_session.clock - _born[mark]) / LIFETIME
		if freshness <= 0.0:
			_prints.erase(mark)
			_born.erase(mark)
			mark.queue_free()
			continue
		var color: Color = Color(0.75, 0.25, 0.1).lerp(Color(1.0, 0.85, 0.25), freshness)
		color.a = 0.15 + 0.75 * freshness
		for part: Node in mark.get_children():
			((part as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = color
