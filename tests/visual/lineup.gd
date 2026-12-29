extends Node3D
## Модели вблизи на сером фоне, без матча вокруг. Аргументы: --out=папка

var _out: String = ""
var _camera := Camera3D.new()
var _session: Session


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.25, 0.28, 0.32)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.5
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.7, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	add_child(sun)
	add_child(_camera)
	_camera.fov = 50.0
	_camera.make_current()
	await _paws()
	await _gestures()
	await _cracks()
	await _critters()
	await _weapons()
	await _brute()
	await _plate()
	get_tree().quit()


func _paws() -> void:
	var stand := Node3D.new()
	add_child(stand)
	for index: int in Paws.POSES.size():
		for side: float in [-1.0, 1.0]:
			var hand := Node3D.new()
			stand.add_child(hand)
			hand.position = Vector3((index - 1) * 0.62 + side * 0.13, 0, 0)
			Paws.attach(hand, "view_arm", side, 0.02, 0.55, 0.22)
			Paws.pose_to(hand, Paws.POSES[index])
	await _shot("paws_top", Vector3(0, 0.75, 0.55), Vector3(0, 0, -0.03))
	await _shot("paws_front", Vector3(0, 0.12, -1.0), Vector3(0, 0, 0))
	stand.queue_free()


func _gestures() -> void:
	_session = TestWorld.create()
	_session.process_mode = Node.PROCESS_MODE_DISABLED
	_session.visible = false
	var mute: Player = _session.players[Types.Role.MUTE]
	for index: int in Types.Gesture.size():
		mute.gesture = index as Types.Gesture
		mute.gesture_until = 100.0
		var model: MonkeyModel = MonkeyModel.create(mute)
		add_child(model)
		model.position = Vector3(index * 1.3, 0, 0)
		# Обезьяна одна на все копии: каждая застывает в своём жесте.
		await get_tree().process_frame
		await get_tree().process_frame
		model.process_mode = Node.PROCESS_MODE_DISABLED
	var blind: MonkeyModel = MonkeyModel.create(_session.players[Types.Role.BLIND])
	add_child(blind)
	blind.position = Vector3(-1.5, 0, 0)
	await get_tree().process_frame
	await _shot("gestures", Vector3(2.6, 1.3, -5.0), Vector3(2.6, 0.95, 0))
	await _shot("grip", Vector3(-2.7, 1.0, -1.3), Vector3(-1.5, 0.45, -0.1))


## Трещина с каждой стороны, как её видит глухая.
func _cracks() -> void:
	var hunter: Hunter = _session.hunter
	var model: HunterModel = HunterModel.create(hunter)
	add_child(model)
	model.position = Vector3(0, 0, 20)
	for side: Types.Side in Types.Side.values():
		hunter.weak_side = side
		var from: Vector3 = {Types.Side.LEFT: Vector3(-2.6, 1.7, -2.6), Types.Side.RIGHT: Vector3(2.6, 1.7, -2.6), Types.Side.BACK: Vector3(0.6, 1.8, 3.6)}[side]
		await _shot("crack_%d" % side, model.position + from, model.position + Vector3(0, 1.6, 0))
	model.queue_free()


func _critters() -> void:
	for index: int in 2:
		_session._spawn_critter([&"sneezer", &"whisper"][index] as StringName, _session.hunter.global_position)
		var critter: Critter = _session.others[-1] as Critter
		critter.revealed_until = INF if index == 0 else -1.0
		for copy: int in 2:
			var model: CritterModel = CritterModel.create(critter)
			add_child(model)
			model.position = Vector3(index * 2.0 + copy * 0.9, 0, 40)
			model.rotation.y = 0.35
			await get_tree().process_frame
			model.process_mode = Node.PROCESS_MODE_DISABLED
			# Вторая копия Тихони — проявленная.
			model._solid.visible = index == 0 or copy == 1
			model._ghost.visible = index == 1 and copy == 0
	await _shot("critters", Vector3(1.3, 1.0, 36.8), Vector3(1.45, 0.5, 40))


func _weapons() -> void:
	var kinds: Array[StringName] = [&"chair", &"leg", &"flask", &"extinguisher", &"pan", &"plunger"]
	for index: int in kinds.size():
		var item: Armory.Item = _session.armory.spawn(kinds[index], Vector3.ZERO)
		_session.armory.held[Types.Role.DEAF] = item
		var model: MonkeyModel = MonkeyModel.create(_session.players[Types.Role.DEAF])
		add_child(model)
		model.position = Vector3((index - 2.5) * 1.2, 0, 60)
		model.rotation.y = 0.5
		await get_tree().process_frame
		await get_tree().process_frame
		model.process_mode = Node.PROCESS_MODE_DISABLED
		var lying: Node3D = HeldWeapon.build(kinds[index])
		add_child(lying)
		lying.transform = HeldWeapon.rest_pose(kinds[index])
		lying.position += Vector3((index - 2.5) * 1.2, 0, 58.8)
	await _shot("weapons", Vector3(0, 1.7, 54.8), Vector3(0, 0.6, 60))


func _brute() -> void:
	_session.spawn_brute()
	var brute: Brute = _session.brute()
	for index: int in 3:
		brute.state = [Brute.State.PATROL, Brute.State.WINDUP, Brute.State.STUN][index] as Brute.State
		brute.windup_progress = 1.0 if index == 1 else 0.0
		brute.stun_kind = &""
		var model: BruteModel = BruteModel.create(brute)
		add_child(model)
		model.position = Vector3((index - 1) * 2.4, 0, 80)
		model.rotation.y = 0.35 if index < 2 else PI - 0.5
		await get_tree().process_frame
		await get_tree().process_frame
		if index == 2:
			brute.stun_kind = &"frost"
			await get_tree().process_frame
		model.process_mode = Node.PROCESS_MODE_DISABLED
	await _shot("brute", Vector3(0.6, 1.9, 74.4), Vector3(0, 1.35, 80))


## Спина босса: с пластиной и без неё.
func _plate() -> void:
	_session.hunter.armored = true
	for index: int in 2:
		_session.hunter._open_until = -1.0 if index == 0 else INF
		_session.hunter.weak_side = Types.Side.BACK
		var model: HunterModel = HunterModel.create(_session.hunter)
		add_child(model)
		model.position = Vector3((index - 0.5) * 2.6, 0, 100)
		model.rotation.y = PI - 0.4
		await get_tree().process_frame
		await get_tree().process_frame
		model.process_mode = Node.PROCESS_MODE_DISABLED
	await _shot("plate", Vector3(0, 2.3, 94.6), Vector3(0, 1.5, 100))


func _shot(title: String, from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to)
	for index: int in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/l-%s.jpg" % [_out, title], 0.9)
