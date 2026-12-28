class_name ViewArms
extends Node3D
## Руки перед камерой: удар и жесты.

var _player: Player
var _hands: Array[Node3D] = []
var _swing: float = 0.0


static func create(player: Player) -> ViewArms:
	var arms := ViewArms.new()
	arms._player = player
	for side: float in [-1.0, 1.0]:
		var hand := Node3D.new()
		arms.add_child(hand)
		arms._hands.append(hand)
		var sleeve: MeshInstance3D = Shapes.cylinder(hand, 0.055, 0.4, Vector3(0, 0, 0.2), MonkeyModel.FUR)
		sleeve.rotation.x = PI * 0.5
		var band: MeshInstance3D = Shapes.cylinder(hand, 0.062, 0.05, Vector3(0, 0, 0.05), Types.ROLE_COLORS[player.role])
		band.rotation.x = PI * 0.5
		Shapes.ball(hand, Vector3(0.12, 0.09, 0.15), Vector3(0, 0, -0.05), MonkeyModel.SKIN)
		for finger: int in 3:
			Shapes.ball(hand, Vector3(0.03, 0.035, 0.1), Vector3((finger - 1) * 0.035, 0, -0.14), MonkeyModel.SKIN)
		Shapes.ball(hand, Vector3(0.035, 0.035, 0.08), Vector3(-side * 0.065, 0.01, -0.07), MonkeyModel.SKIN)
	Shapes.set_layer(arms, Types.LAYER_ACTORS)
	EventBus.player_attacked.connect(func(role: Types.Role, _hit: bool) -> void:
		if role == player.role:
			arms._swing = 1.0)
	return arms


func _process(delta: float) -> void:
	_swing = maxf(0.0, _swing - delta * 3.5)
	var bob: float = sin(Time.get_ticks_msec() * 0.006) * 0.012 * clampf(_player.velocity.length(), 0.3, 4.0)
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		var spot := Vector3(side * 0.3, -0.27 + bob * side, -0.5)
		var turn := Vector3(0.25, side * 0.15, 0)
		if index == 1 and _swing > 0.0:
			var punch: float = sin(_swing * PI)
			spot += Vector3(-0.22, 0.12, -0.35) * punch
		if _player.session.clock < _player.gesture_until:
			var beat: float = sin(_player.session.clock * 11.0) * 0.04
			match _player.gesture:
				Types.Gesture.FORWARD:
					if index == 1:
						spot = Vector3(0.12, -0.12, -0.7 + beat)
				Types.Gesture.LEFT:
					if index == 0:
						spot = Vector3(-0.2 + beat, -0.1, -0.5)
						turn = Vector3(0, 1.4, 0)
				Types.Gesture.RIGHT:
					if index == 1:
						spot = Vector3(0.2 + beat, -0.1, -0.5)
						turn = Vector3(0, -1.4, 0)
				Types.Gesture.BACK, Types.Gesture.FOLLOW:
					if index == 1:
						spot = Vector3(0.16, -0.08 + beat, -0.45)
						turn = Vector3(1.9, 0, 0)
				Types.Gesture.STOP:
					spot = Vector3(side * 0.14, -0.08, -0.5)
					turn = Vector3(1.5, 0, 0)
		var weight: float = minf(1.0, delta * 16.0)
		_hands[index].position = _hands[index].position.lerp(spot, weight)
		_hands[index].rotation = _hands[index].rotation.lerp(turn, weight)
