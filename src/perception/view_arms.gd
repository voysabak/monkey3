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
		Paws.attach(hand, "view_arm", side, 0.02, 0.55, 0.22)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.04
		ring.outer_radius = 0.062
		var band: MeshInstance3D = Shapes.add(hand, ring, Vector3(0, 0, 0.075), Types.ROLE_COLORS[player.role], Vector3(1, 1.5, 1))
		band.rotation.x = PI * 0.5
	HeldWeapon.attach(arms._hands[1], player, "view_arm")
	Shapes.set_layer(arms, Types.LAYER_ACTORS)
	EventBus.player_attacked.connect(func(role: Types.Role, _hit: bool) -> void:
		if role == player.role:
			arms._swing = 1.0)
	return arms


## Матч начинается с паузы и подсказки, а лапы уже должны быть на месте.
func _ready() -> void:
	_process(1.0)


func _process(delta: float) -> void:
	_swing = maxf(0.0, _swing - delta * 3.5)
	var bob: float = sin(Time.get_ticks_msec() * 0.006) * 0.012 * clampf(_player.velocity.length(), 0.3, 4.0)
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		var spot := Vector3(side * 0.3, -0.27 + bob * side, -0.5)
		var turn := Vector3(0.25, side * 0.15, 0)
		var pose: StringName = &"open"
		if index == 1 and _player.session.armory.held.has(_player.role):
			spot = Vector3(0.34, -0.26 + bob, -0.6)
			pose = &"grip"
		if index == 1 and _swing > 0.0:
			var punch: float = sin(_swing * PI)
			spot += Vector3(-0.22, 0.12, -0.35) * punch
			pose = &"grip"
		if _player.session.clock < _player.gesture_until:
			var beat: float = sin(_player.session.clock * 11.0) * 0.04
			match _player.gesture:
				Types.Gesture.FORWARD:
					if index == 1:
						spot = Vector3(0.12, -0.12, -0.7 + beat)
						pose = &"point"
				Types.Gesture.LEFT:
					if index == 0:
						spot = Vector3(-0.2 + beat, -0.1, -0.5)
						turn = Vector3(0, 1.4, 0)
						pose = &"point"
				Types.Gesture.RIGHT:
					if index == 1:
						spot = Vector3(0.2 + beat, -0.1, -0.5)
						turn = Vector3(0, -1.4, 0)
						pose = &"point"
				Types.Gesture.BACK, Types.Gesture.FOLLOW:
					if index == 1:
						spot = Vector3(0.16, -0.08 + beat, -0.45)
						turn = Vector3(1.9, 0, 0)
				Types.Gesture.DANGER:
					spot = Vector3(side * 0.24 + beat * 3.0, 0.06, -0.5)
					turn = Vector3(1.5, 0, 0)
				Types.Gesture.STOP:
					spot = Vector3(side * 0.14, -0.08, -0.5)
					turn = Vector3(1.5, 0, 0)
		Paws.pose_to(_hands[index], pose)
		var weight: float = minf(1.0, delta * 16.0)
		_hands[index].position = _hands[index].position.lerp(spot, weight)
		_hands[index].rotation = _hands[index].rotation.lerp(turn, weight)
