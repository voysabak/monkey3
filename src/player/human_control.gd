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
	KEY_7: Types.Gesture.DANGER,
}

const COMMAND_KEYS: Dictionary[Key, Types.Command] = {
	KEY_1: Types.Command.ATTACK, KEY_2: Types.Command.DODGE, KEY_3: Types.Command.LEFT,
	KEY_4: Types.Command.RIGHT, KEY_5: Types.Command.BEHIND, KEY_6: Types.Command.COME,
	KEY_7: Types.Command.TRACK,
}
const SHOUT_KEYS: Dictionary[Key, Types.Shout] = {
	KEY_1: Types.Shout.DANGER, KEY_2: Types.Shout.HEAR, KEY_3: Types.Shout.COME, KEY_4: Types.Shout.WHERE,
}

var player: Player
var camera: Camera3D = Camera3D.new()
## Открыт экран с мышью: ходить и бить нельзя.
var ui_open: bool = false
var _eye: float = Player.EYE_HEIGHT
var _bob: float = 0.0
var _shake: float = 0.0
var _roll: float = 0.0
var _roll_side: float = 1.0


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
	EventBus.impact.connect(func(point: Vector3, power: float) -> void:
		var near: float = 1.0 - player.global_position.distance_to(point) / 16.0
		_shake = maxf(_shake, near * power * 0.55))
	EventBus.player_knocked.connect(func(role: Types.Role, push: Vector3) -> void:
		if role == player.role:
			_roll_side = 1.0 if push.dot(player.right()) > 0.0 else -1.0)


func _process(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta)
	var speed: float = 0.0 if player.airborne else player.velocity.length()
	_bob += speed * delta * 1.9
	_eye = lerpf(_eye, Climber.EYE_HEIGHT if player.climber.is_up() else Player.EYE_HEIGHT, minf(1.0, delta * 9.0))
	camera.position = Vector3(sin(_bob) * 0.03, _eye + absf(cos(_bob)) * 0.05, 0.0) \
			+ Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.12
	# В полёте голова заваливается, лёжа видно пол.
	var fallen: float = 1.0 if player.airborne else (0.6 if player.is_down() else 0.0)
	_roll = lerpf(_roll, fallen, minf(1.0, delta * (9.0 if fallen > 0.0 else 5.0)))
	camera.position.y -= _roll * 0.55
	camera.rotation = Vector3(player.pitch + _roll * 0.25, 0, -_roll_side * _roll * 0.7)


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
		var direction: Vector3 = player.right() * player.wish.x + player.forward() * player.wish.y
		var threat: Monster = player.session.nearest_monster(player.global_position)
		if direction == Vector3.ZERO and threat != null:
			direction = threat.escape_direction(player)
		player.session.request_dodge(player.role, direction)
	elif key == KEY_E:
		if not (player.session.request_pickup(player.role) or player.session.request_steal(player.role) or player.session.request_trap(player.role) or player.session.request_take(player.role) or player.session.request_climb(player.role)):
			use_requested.emit()
	elif key == KEY_T:
		player.session.request_throw(player.role)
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
	elif player.role == Types.Role.BLIND and SHOUT_KEYS.has(key):
		player.session.request_shout(player.role, SHOUT_KEYS[key])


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
		limit = minf(limit, (_eye + player.global_position.y) / tan(-player.pitch))
	var point: Vector3 = player.global_position
	var distance: float = 0.5
	while distance <= limit:
		var next: Vector3 = player.global_position + player.forward() * distance
		if player.climber.is_up() and LevelInfo.to_cell(next) == player.climber.cell:
			distance += 0.25
			continue
		if not player.session.level.is_walkable(next):
			break
		point = next
		distance += 0.25
	return point
