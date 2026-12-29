extends Node
## Снимки экрана каждой роли для проверки глазами. Аргументы: --role=1..3 --out=папка [--part=fight|rooms]

var _game: Game
var _out: String
var _role: Types.Role
var _part: String = ""


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
		elif argument.begins_with("--role="):
			_role = int(argument.trim_prefix("--role=")) as Types.Role
		elif argument.begins_with("--part="):
			_part = argument.trim_prefix("--part=")
	if _role == Types.Role.NONE:
		add_child(MainMenu.new())
		await _wait(0.5)
		await _shot("menu")
		get_tree().quit()
		return
	GameSettings.briefed.clear()
	_game = Game.new()
	add_child(_game)
	_game.start(_role, 1)
	var session: Session = _game.session
	TestWorld.skip_to_hunter(session)
	var me: Player = session.players[_role]
	if _part == "rooms":
		_game._resume()
		await _wait(0.5)
		await _rooms(session, me)
		return
	if _part == "tricks":
		_game._resume()
		await _tricks(session, me)
		return
	await _wait(0.3)
	await _shot("briefing")
	_game._resume()
	await _wait(1.3)
	me.look_toward(session.players[Types.Role.MUTE if _role != Types.Role.MUTE else Types.Role.BLIND].global_position)
	await _shot("start")
	if _role == Types.Role.MUTE:
		_game._toggle_map()
		await _wait(0.2)
		await _shot("map")
		_game._close_screens()
	if _role == Types.Role.DEAF:
		_game.notes.open()
		await _wait(0.2)
		await _shot("notes")
		_game._close_screens()
	var hunter: Hunter = session.hunter
	if _role == Types.Role.MUTE:
		me.global_position = session.level.room_center(LevelInfo.HUB) + Vector3(0, 0, -1.0)
		me.look_toward(hunter.global_position)
		me.pitch = -0.25
		await _wait(0.3)
		await _shot("tracks")
		me.pitch = 0.0
	if _role == Types.Role.BLIND:
		await _wait(1.6)
		await _shot("guide")
	# Монстр бьёт слепую, остальные стоят сбоку.
	hunter.global_position = session.level.room_center(LevelInfo.ISOLATOR)
	for player: Player in session.players.values():
		player.global_position = hunter.global_position + Vector3((player.role - 3) * 1.6, 0, 2.6 if player.role == Types.Role.BLIND else 3.6)
	hunter.weak_side = Types.Side.LEFT
	hunter._weak_until = INF
	# Сразу к делу: вдох снимаем отдельно.
	hunter._notice(Types.Role.BLIND)
	hunter._tell_until = -1.0
	for index: int in 40:
		me.look_toward(hunter.global_position)
		await get_tree().physics_frame
	await _shot("breath")
	for index: int in 400:
		me.look_toward(hunter.global_position)
		if _role == Types.Role.DEAF:
			session.request_combat_marker(_role)
		await get_tree().physics_frame
		if hunter.state == Hunter.State.WINDUP and hunter.windup_left() < 0.75:
			break
	await _shot("windup")
	while hunter.state == Hunter.State.WINDUP and hunter.windup_left() > 0.3:
		me.look_toward(hunter.global_position)
		await get_tree().physics_frame
	await _shot("dodge")
	if _role == Types.Role.MUTE:
		session.request_lure(_role, session.level.nearest_walkable(hunter.global_position + Vector3(1.5, 0, 1.0)))
	session._echo_ready_at = 0.0
	session.request_echo(Types.Role.BLIND)
	await _wait(0.45)
	await _shot("fight")
	session.start_darkness(10.0, 2)
	await _wait(0.6)
	await _shot("dark")
	session.lights_out_until = -1.0
	if _part == "fight":
		get_tree().quit()
		return
	await _rooms(session, me)


## Добыча, голосование, залы, документы и итог.
## Ловушки, коробка и Завхоз в матче.
func _traps(session: Session, me: Player) -> void:
	session.hunter.global_position = session.level.room_center(LevelInfo.AIRLOCK)
	session.hunter.process_mode = Node.PROCESS_MODE_DISABLED
	for bot: BotBrain in _game.bots:
		bot.process_mode = Node.PROCESS_MODE_DISABLED
	session.spawn_brute()
	var brute: Brute = session.brute()
	brute.process_mode = Node.PROCESS_MODE_DISABLED
	for child: Node in brute.get_children():
		if child is BruteModel:
			child.process_mode = Node.PROCESS_MODE_ALWAYS
	for index: int in [0, 2, 3]:
		brute.stun_kind = &""
		brute.state = Brute.State.SEARCH
		me.global_position = TrapService.lever(index)
		me.global_position += (me.global_position - TrapService.center(index)).normalized() * 0.9
		me.look_toward(TrapService.center(index))
		me.pitch = -0.05
		brute.global_position = TrapService.center(index)
		brute.rotation.y = me.yaw + PI + 0.4
		await _wait(0.5)
		if index == 0:
			await _shot("trap-ready")
		session.request_trap(_role)
		await _wait(0.75)
		await _shot("trap-" + String(LevelInfo.TRAPS[index][0]))
		brute.health = brute.data.health
	me.global_position = LevelInfo.to_world(LevelInfo.BOXES[6]) + Vector3(0, 0, -2.6)
	me.look_toward(LevelInfo.to_world(LevelInfo.BOXES[6]))
	me.pitch = -0.3
	await _wait(0.4)
	await _shot("box")
	me.global_position = LevelInfo.to_world(LevelInfo.BOXES[6])
	session.request_climb(_role)
	brute.stun_kind = &""
	brute.state = Brute.State.SEARCH
	brute.global_position = me.global_position + Vector3(4, 0, 0)
	me.look_toward(brute.global_position)
	brute.rotation.y = me.yaw + PI
	await _wait(0.9)
	await _shot("box-inside")
	me.climber.place = Climber.Place.FLOOR
	brute.health = 0
	session.hunter.process_mode = Node.PROCESS_MODE_INHERIT


## Лазание и кража глазами немой.
func _tricks(session: Session, me: Player) -> void:
	me.global_position = LevelInfo.to_world(Vector2i(3, 6))
	me.look_toward(LevelInfo.to_world(Vector2i(3, 3)))
	me.pitch = -0.2
	await _wait(0.5)
	await _shot("perch-marks")
	me.global_position = LevelInfo.to_world(Vector2i(3, 4))
	session.request_climb(_role)
	await _wait(0.8)
	me.look_toward(session.level.room_center(LevelInfo.ARCHIVE))
	me.pitch = -0.4
	await _wait(0.3)
	await _shot("perch")
	session.request_climb(_role)
	await _wait(0.8)
	me.global_position = LevelInfo.to_world(Vector2i(6, 6))
	me.look_toward(LevelInfo.to_world(Vector2i(8, 7)))
	me.pitch = 0.5
	await _wait(0.4)
	await _shot("hatch")
	me.global_position = LevelInfo.to_world(Vector2i(8, 7))
	me.pitch = 0.0
	session.request_climb(_role)
	await _wait(1.0)
	await _shot("vent")
	me.climber.place = Climber.Place.FLOOR
	me.global_position = LevelInfo.to_world(Vector2i(5, 7))
	me.look_toward(LevelInfo.to_world(Vector2i(5, 4)))
	for kind: StringName in [&"chair", &"extinguisher", &"pan"]:
		session.armory.held.erase(_role)
		session.armory.held[_role] = session.armory.spawn(kind, me.global_position)
		session.armory.items.erase(session.armory.held[_role])
		await _wait(0.4)
		if kind == &"extinguisher":
			session._spawn_critter(&"whisper", me.global_position + me.forward() * 3.0)
			session.request_attack(_role)
			await _wait(0.25)
		await _shot("hold-" + kind)
	session.armory.held.clear()
	await _traps(session, me)
	var hunter: Hunter = session.hunter
	hunter.stun(&"dance", 9.0)
	me.global_position = hunter.global_position - hunter.facing() * 2.0
	me.look_toward(hunter.global_position)
	await _wait(0.4)
	await _shot("steal")
	get_tree().quit()


func _rooms(session: Session, me: Player) -> void:
	session.hunter.receive_hit(Types.Role.BLIND, 5000)
	me.global_position = session.level.nearest_walkable(session.loot_position + Vector3(0, 0, 2.0))
	await _wait(0.3)
	me.look_toward(session.loot_position)
	me.pitch = -0.3
	await _wait(0.2)
	await _shot("loot")
	session.request_pickup(_role)
	await _wait(0.4)
	await _shot("vote")
	for role: Types.Role in Types.PLAYABLE_ROLES:
		session.request_vote(role, Types.Role.BLIND)
	me.pitch = 0.0
	for room: StringName in [LevelInfo.REACTOR, LevelInfo.STORAGE, LevelInfo.HUB]:
		me.global_position = session.level.nearest_walkable(session.level.room_center(room) + Vector3(0, 0, 5.0))
		me.look_toward(session.level.room_center(room))
		session._echo_ready_at = 0.0
		session.request_echo(Types.Role.BLIND)
		await _wait(0.45)
		await _shot(String(room))
	me.global_position = Lore.point_of(Lore.placed()[13])
	(_find_panel(_game) as LorePanel).toggle()
	await _wait(0.5)
	await _shot("lore")
	session.match_state.phase = Types.Phase.EVACUATION
	for role: Types.Role in Types.PLAYABLE_ROLES:
		session.players[role].global_position = session.rift_point() + Vector3((role - 2) * 1.6, -1.7, -5.0)
	session.players[Types.Role.MUTE if _role != Types.Role.MUTE else Types.Role.DEAF].global_position = session.level.room_center(LevelInfo.HUB)
	me.look_toward(session.rift_point())
	await _wait(2.0)
	await _shot("rift")
	for role: Types.Role in Types.PLAYABLE_ROLES:
		session.players[role].global_position = session.rift_point() + Vector3((role - 2) * 1.6, -1.7, -5.0)
	await _wait(0.5)
	await _shot("choice")
	for role: Types.Role in Types.PLAYABLE_ROLES:
		session.request_ending(role, Types.Ending.SAVE if _role == Types.Role.MUTE else Types.Ending.RESTORE)
	await _wait(1.5)
	await _shot("ending")
	await _wait(1.5)
	await _shot("result")
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%d-%s.jpg" % [_out, _role, title], 0.85)


func _find_panel(node: Node) -> Node:
	return node.find_children("*", "LorePanel", true, false)[0]
