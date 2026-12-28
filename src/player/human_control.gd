class_name HumanControl
extends Node
## Клавиатура и мышь → действия обезьяны. Клавиши физические: раскладка не важна.

signal map_requested
signal notes_requested
signal pause_requested
## E, когда подбирать нечего: прочитать документ рядом.
signal use_requested

const GESTURE_KEYS: Dictionary[Key, Types.Gesture] = {
	KEY_1: Types.Gesture.FORWARD, KEY_2: Types.Gesture.LEFT, KEY_3: Types.Gesture.RIGHT,
	KEY_4: Types.Gesture.BACK, KEY_5: Types.Gesture.STOP, KEY_6: Types.Gesture.FOLLOW,
}

const COMMAND_KEYS: Dictionary[Key, Types.Command] = {
	KEY_1: Types.Command.ATTACK, KEY_2: Types.Command.DODGE, KEY_3: Types.Command.LEFT,
	KEY_4: Types.Command.RIGHT, KEY_5: Types.Command.BEHIND, KEY_6: Types.Command.COME,
}

var player: Player
var camera: Camera3D = Camera3D.new()
## Открыт экран с мышью: ходить и бить нельзя.
var ui_open: bool = false
var _bob: float = 0.0
var _shake: float = 0.0


func setup(new_player: Player) -> void:
	player = new_player
	camera.position.y = Player.EYE_HEIGHT
	camera.fov = 80.0
	camera.near = 0.05
	camera.far = 80.0
	camera.cull_mask = Types.CAMERA_MASKS[player.role]
	if player.role != Types.Role.BLIND:
		camera.add_child(ViewArms.create(player))
	player.add_child(camera)
	camera.make_current()
	EventBus.enemy_attack_resolved.connect(func(_id: int, target: Types.Role, avoided: bool) -> void:
		if target == player.role and not avoided:
			_shake = 0.5)


func _process(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta)
	var speed: float = player.velocity.length()
	_bob += speed * delta * 1.9
	camera.position = Vector3(sin(_bob) * 0.03, Player.EYE_HEIGHT + absf(cos(_bob)) * 0.05, 0.0) \
			+ Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.12
	camera.rotation.x = player.pitch


func _physics_process(_delta: float) -> void:
	player.wish = Vector2.ZERO
	if ui_open:
		return
	player.wish = Vector2(_axis(KEY_A, KEY_D), _axis(KEY_S, KEY_W))


static func _axis(negative: Key, positive: Key) -> float:
	return float(Input.is_physical_key_pressed(positive)) - float(Input.is_physical_key_pressed(negative))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: Vector2 = (event as InputEventMouseMotion).relative * 0.0025 * GameSettings.mouse_sensitivity
		player.yaw = wrapf(player.yaw - motion.x, -PI, PI)
		player.pitch = clampf(player.pitch - motion.y, -1.4, 1.4)
	elif event is InputEventMouseButton and event.is_pressed() and not ui_open:
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			player.session.request_attack(player.role)
		elif (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
			_right_click()
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		_key((event as InputEventKey).physical_keycode)


func _key(key: Key) -> void:
	if key == KEY_ESCAPE:
		pause_requested.emit()
	elif key == KEY_M or key == KEY_TAB:
		map_requested.emit()
	elif ui_open:
		return
	elif key == KEY_N:
		notes_requested.emit()
	elif key == KEY_SPACE:
		player.session.request_dodge(player.role, player.right() * player.wish.x + player.forward() * player.wish.y)
	elif key == KEY_E:
		if not player.session.request_pickup(player.role):
			use_requested.emit()
	elif key == KEY_Q:
		_place_marker()
	elif key == KEY_R:
		_right_click()
	elif key == KEY_F or key == KEY_G:
		player.session.request_ability(player.role, 0 if key == KEY_F else 1)
	elif player.role == Types.Role.MUTE and GESTURE_KEYS.has(key):
		player.session.request_gesture(player.role, GESTURE_KEYS[key])
	elif player.role == Types.Role.DEAF and COMMAND_KEYS.has(key):
		player.session.request_command(player.role, COMMAND_KEYS[key])


func _right_click() -> void:
	if player.role == Types.Role.BLIND:
		player.session.request_echo(player.role)
	elif player.role == Types.Role.MUTE:
		player.session.request_lure(player.role, aim_point(Lure.THROW_DISTANCE))


func _place_marker() -> void:
	if player.role == Types.Role.BLIND:
		player.session.request_echo(player.role)
	elif player.role == Types.Role.DEAF:
		player.session.request_combat_marker(player.role)
	elif player.role == Types.Role.MUTE:
		player.session.request_route_marker(player.role, aim_point())


## Точка на полу под прицелом, не дальше limit и не за стеной.
func aim_point(limit: float = 18.0) -> Vector3:
	if player.pitch < -0.02:
		limit = minf(limit, Player.EYE_HEIGHT / tan(-player.pitch))
	var point: Vector3 = player.global_position
	var distance: float = 0.5
	while distance <= limit:
		var next: Vector3 = player.global_position + player.forward() * distance
		if not player.session.level.is_walkable(next):
			break
		point = next
		distance += 0.25
	return point
