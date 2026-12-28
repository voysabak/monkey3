class_name LureModel
extends Node3D
## Заводная обезьянка с тарелками.

var _session: Session
var _hands: Array[Node3D] = []


static func create(session: Session) -> LureModel:
	var model := LureModel.new()
	model._session = session
	Shapes.ball(model, Vector3(0.3, 0.36, 0.26), Vector3(0, 0.2, 0), Color(0.75, 0.1, 0.15))
	Shapes.ball(model, Vector3(0.28, 0.26, 0.26), Vector3(0, 0.48, 0), MonkeyModel.FUR)
	Shapes.ball(model, Vector3(0.2, 0.16, 0.12), Vector3(0, 0.46, -0.1), MonkeyModel.SKIN)
	Shapes.cone(model, 0.09, 0.16, Vector3(0, 0.67, 0), Color(1.0, 0.8, 0.2))
	for side: float in [-1.0, 1.0]:
		var hand := Node3D.new()
		hand.position = Vector3(side * 0.12, 0.3, -0.05)
		model.add_child(hand)
		var plate: MeshInstance3D = Shapes.cylinder(hand, 0.14, 0.02, Vector3(side * 0.03, 0, -0.2), Color(1.0, 0.85, 0.3))
		plate.rotation.z = PI * 0.5
		model._hands.append(hand)
	Shapes.set_layer(model, Types.LAYER_ACTORS)
	model.scale = Vector3.ONE * 1.5
	return model


func _process(_delta: float) -> void:
	visible = _session.lure.is_active()
	position = _session.lure.position
	var clap: float = absf(sin(_session.clock * 14.0))
	position.y = clap * 0.08
	rotation.y = sin(_session.clock * 5.0) * 0.5
	_hands[0].rotation.y = clap * 0.9
	_hands[1].rotation.y = -clap * 0.9
