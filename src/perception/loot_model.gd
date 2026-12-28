class_name LootModel
extends Node3D
## Светящийся банан-трофей на месте смерти монстра.

var _session: Session
var _spin: Node3D = Node3D.new()


static func create(session: Session) -> LootModel:
	var model := LootModel.new()
	model._session = session
	model.add_child(model._spin)
	var peel: StandardMaterial3D = Surfaces.skin(0.4, 0.3, 0.5)
	peel.emission_enabled = true
	peel.emission = Color(1.0, 0.65, 0.1)
	peel.emission_energy_multiplier = 0.35
	Surfaces.model(model._spin, "banana", peel).rotation.z = 0.3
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
