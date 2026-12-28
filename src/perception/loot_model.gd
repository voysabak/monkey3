class_name LootModel
extends Node3D
## Светящийся банан-трофей на месте смерти монстра.

var _session: Session
var _spin: Node3D = Node3D.new()


static func create(session: Session) -> LootModel:
	var model := LootModel.new()
	model._session = session
	model.add_child(model._spin)
	for index: int in 7:
		var angle: float = (index - 3) * 0.32
		var size: float = 0.2 - absf(index - 3) * 0.025
		var part: MeshInstance3D = Shapes.ball(model._spin, Vector3(size, 0.2, size),
				Vector3(cos(angle) * 0.45 - 0.35, sin(angle) * 0.45, 0), Color(1, 0.85, 0.15))
		Shapes.glow(part, Color(1.0, 0.7, 0.1), 1.2)
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.8, 0.3)
	light.omni_range = 5.0
	light.light_energy = 2.0
	model._spin.add_child(light)
	Shapes.set_layer(model, Types.LAYER_ACTORS)
	light.layers = Types.LAYER_WORLD
	return model


func _process(_delta: float) -> void:
	visible = _session.has_loot()
	position = _session.loot_position
	_spin.position.y = 0.8 + sin(_session.clock * 2.5) * 0.12
	_spin.rotation.y = _session.clock * 1.8
