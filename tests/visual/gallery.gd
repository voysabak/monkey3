extends Node
## Снимки моделей и комнат вблизи, а также время кадра видеокарты. Аргументы: --out=папка [--fast]

var _camera := Camera3D.new()
var _out: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
		elif argument == "--fast":
			GameSettings.high_graphics = false
	var game := Game.new()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	var began: int = Time.get_ticks_msec()
	game.start(Types.Role.NONE, 3)
	print("Загрузка матча: %d мс" % (Time.get_ticks_msec() - began))
	var session: Session = game.session
	var level: LevelInfo = session.level
	add_child(_camera)
	_camera.cull_mask = Types.LAYER_WORLD | Types.LAYER_ACTORS
	_camera.fov = 75.0
	_camera.make_current()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for index: int in 12:
		await get_tree().process_frame
	get_tree().paused = true
	var hub: Vector3 = level.room_center(LevelInfo.HUB)
	var shift: float = -1.1
	for player: Player in session.players.values():
		player.global_position = hub + Vector3(shift, 0, -1.0)
		player.rotation.y = PI
		shift += 1.1
	await _shot("monkeys", hub + Vector3(0.3, 1.45, 1.35), hub + Vector3(0, 0.95, -1.0))
	await _shot("monkeys_back", hub + Vector3(-1.2, 1.7, -3.4), hub + Vector3(0, 0.9, -1.0))
	session.hunter.global_position = level.room_center(LevelInfo.ISOLATOR)
	session.hunter.rotation.y = PI
	var beast: Vector3 = session.hunter.global_position
	await _shot("hunter", beast + Vector3(0.9, 1.6, 3.0), beast + Vector3(0, 1.45, 0))
	await _shot("hunter_face", beast + Vector3(0.45, 2.1, 1.75), beast + Vector3(0, 2.1, 0))
	await _shot("hunter_side", beast + Vector3(-3.2, 1.5, 0.4), beast + Vector3(0, 1.3, 0))
	# Картинки для меню: портреты и монстр на фоне. Переносит в assets/ui скрипт tools/portraits.sh.
	await _shot("menu", beast + Vector3(-0.9, 1.0, 2.5), beast + Vector3(-0.1, 1.75, 0))
	for player: Player in session.players.values():
		player.global_position = hub + Vector3(0, -20 * player.role, 0)
	for player: Player in session.players.values():
		var back: Vector3 = player.global_position
		player.global_position = hub + Vector3(0, 0, -1.0)
		await _shot("portrait_%d" % player.role, hub + Vector3(0.22, 1.42, 0.0), hub + Vector3(0, 1.32, -1.0))
		player.global_position = back
	await _action(game)
	session.hunter.global_position = Vector3(0, -20, 0)
	for player: Player in session.players.values():
		player.global_position = Vector3(player.role * 2.0, -20, 0)
	for id: StringName in LevelInfo.ROOMS:
		var area: Rect2i = LevelInfo.ROOMS[id]
		var middle: Vector3 = Vector3(area.get_center().x, 0, area.get_center().y) * LevelInfo.CELL
		var corner: Vector3 = Vector3(area.end.x - 0.6, 0.85, area.end.y - 0.5) * LevelInfo.CELL
		if id == LevelInfo.AIRLOCK:
			corner = Vector3(area.position.x + 0.7, 0.85, area.position.y + 0.6) * LevelInfo.CELL
		await _shot("room_" + id, corner, middle + Vector3(-1.5, 0.9, -1.5))
	await _shot("vending", LevelInfo.to_world(Vector2i(13, 14)) + Vector3(0, 1.5, 1.0), LevelInfo.to_world(Vector2i(11, 16)) + Vector3.UP)
	await _shot("bench", LevelInfo.to_world(Vector2i(17, 14)) + Vector3(-0.8, 1.7, -0.6), LevelInfo.to_world(Vector2i(17, 12)) + Vector3.UP)
	await _shot("tanks", LevelInfo.to_world(Vector2i(14, 3)) + Vector3(0, 1.6, 1), LevelInfo.to_world(Vector2i(12, 2)) + Vector3.UP * 1.4)
	await _shot("forklift", LevelInfo.to_world(Vector2i(4, 14)) + Vector3(0, 1.6, 0), LevelInfo.to_world(Vector2i(5, 16)) + Vector3.UP * 0.8)
	await _shot("corridor", Vector3(30, 1.6, 21.6), Vector3(30, 1.4, 12))
	get_tree().paused = false
	get_tree().quit()


## Способности и атаки в действии: мир ненадолго оживает и снова замирает.
func _action(game: Game) -> void:
	var session: Session = game.session
	var center: Vector3 = session.level.room_center(LevelInfo.ISOLATOR) + Vector3(0, 0, -1.0)
	for bot: BotBrain in game.bots:
		bot.process_mode = Node.PROCESS_MODE_DISABLED
	for role: Types.Role in Types.PLAYABLE_ROLES:
		for index: int in 2:
			session.stats.apply_upgrade(role)
	session.hunter._special_ready_at = INF
	var scenes: Array[Array] = [["laser", Types.Role.BLIND, 0], ["ears", Types.Role.DEAF, 0], ["disco", Types.Role.DEAF, 1],
			["scream", Types.Role.MUTE, 0], ["peel", Types.Role.MUTE, 1], ["boomerang", Types.Role.BLIND, 1], ["sneeze_zone", 0, 0], ["sneeze", 0, 0], ["leap_zone", 0, 0], ["leap", 0, 0], ["tongue", 0, 0], ["darkness", 0, 0]]
	for scene: Array in scenes:
		var hunter: Hunter = session.hunter
		session.abilities._laser_until = -1.0
		session.abilities.disco_until = -1.0
		session.abilities.peels.clear()
		session.abilities.flyers.clear()
		game.find_children("*", "AbilityEffects", true, false).map(func(node: Node) -> void: (node as AbilityEffects)._scream_at = -10.0)
		hunter.velocity = Vector3.ZERO
		hunter.global_position = center
		hunter._stun_ready_at = 0.0
		hunter.health = 1000
		hunter._facing = PI
		for player: Player in session.players.values():
			player.wish = Vector2.ZERO
			player.global_position = center + Vector3((player.role - 2) * 1.7, 0, 5.0)
			player.look_toward(center)
		var title: String = scene[0]
		hunter.target = Types.Role.DEAF
		var wait: float = 0.35
		if scene[1] != 0:
			hunter.state = Hunter.State.STAGGER
			hunter.stun_kind = &""
			hunter._state_until = session.clock + 0.25
			if title == "peel":
				session.players[Types.Role.MUTE].global_position = center + Vector3(0, 0, 2.0)
			session.request_ability(scene[1] as Types.Role, scene[2] as int)
			wait = 0.7 if title == "disco" or title == "peel" else 0.35
		else:
			for attack: EnemyAttack in hunter.data.specials:
				if attack.id == StringName(title.trim_suffix("_zone")):
					hunter._start_attack(attack)
			wait = {"sneeze_zone": 1.2, "leap_zone": 0.6, "sneeze": 1.72, "leap": 1.25, "tongue": 1.3, "darkness": 2.2}[title]
		get_tree().paused = false
		await get_tree().create_timer(wait).timeout
		get_tree().paused = true
		await _shot("do_" + title, center + Vector3(5.2, 2.3, 5.4), center + Vector3(-0.3, 1.1, 2.0))
	# Свет должен успеть вернуться.
	session.lights_out_until = -1.0
	get_tree().paused = false
	await get_tree().create_timer(0.6).timeout
	get_tree().paused = true


func _shot(title: String, from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to)
	var total: float = 0.0
	for index: int in 24:
		await get_tree().process_frame
		if index >= 12:
			total += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	await RenderingServer.frame_post_draw
	print("GPU %s %.1f мс" % [title, total / 12.0])
	get_viewport().get_texture().get_image().save_jpg("%s/g-%s.jpg" % [_out, title], 0.9)
