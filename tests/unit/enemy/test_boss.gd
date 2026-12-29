extends TestCase
## Босс на троих: немая срывает пластину, глухая видит трещину, слепая бьёт (Q-07).

const M := Types.Role.MUTE
const D := Types.Role.DEAF
const B := Types.Role.BLIND


func _world() -> Session:
	var session: Session = TestWorld.create()
	session.hunter.armored = true
	for role: Types.Role in Types.PLAYABLE_ROLES:
		TestWorld.hide(session, role)
	return session


func _strike_crack(session: Session, role: Types.Role) -> void:
	var player: Player = session.players[role]
	player.global_position = session.hunter.global_position + session.hunter.weak_direction() * 2.0
	player.look_toward(session.hunter.global_position)
	session.request_attack(role)


func _tear(session: Session) -> bool:
	session.players[M].global_position = session.hunter.global_position - session.hunter.facing() * 1.8
	return session.request_steal(M)


func test_armor_stops_everyone() -> void:
	var session: Session = _world()
	_strike_crack(session, B)
	check_equal(session.hunter.health, 1190, "под целой бронёй трещины нет")
	session.hunter.trapped(&"crane", 220, 1.0, D)
	check_equal(session.hunter.health, 1168, "ловушка босса только пугает")
	TestWorld.destroy(session)


func test_only_mute_opens_crack() -> void:
	for role: Types.Role in Types.PLAYABLE_ROLES:
		var session: Session = _world()
		session.players[role].global_position = session.hunter.global_position - session.hunter.facing() * 1.8
		check_equal(session.request_steal(role), role == M, "сорвала: " + Types.ROLE_NAMES[role])
		check_equal(session.hunter.is_open(), role == M, "трещина открыта")
		TestWorld.destroy(session)


func test_crack_takes_two_hits_then_closes() -> void:
	var session: Session = _world()
	check(_tear(session), "пластина сорвана")
	TestWorld.hide(session, M)
	_strike_crack(session, B)
	check_equal(session.hunter.health, 1000, "удар в трещину вдвое сильнее")
	session.clock += 1.1
	_strike_crack(session, B)
	check_equal(session.hunter.health, 800, "второй удар")
	check(not session.hunter.is_open(), "пластина наросла")
	session.clock += 5.0
	check(_tear(session), "можно сорвать снова")
	TestWorld.destroy(session)


func test_hits_beside_crack_are_weak() -> void:
	var session: Session = _world()
	_tear(session)
	TestWorld.hide(session, M)
	var blind: Player = session.players[B]
	blind.global_position = session.hunter.global_position + session.hunter.facing() * 2.0
	blind.look_toward(session.hunter.global_position)
	session.request_attack(B)
	check_equal(session.hunter.health, 1190, "мимо трещины — почти ничего")
	TestWorld.destroy(session)


func test_crack_closes_by_itself() -> void:
	var session: Session = _world()
	_tear(session)
	session.clock += session.hunter.data.crack_seconds + 0.1
	check(not session.hunter.is_open(), "время вышло")
	TestWorld.destroy(session)


func test_blind_bot_needs_deaf_command() -> void:
	for told: bool in [true, false]:
		var session: Session = _world()
		_tear(session)
		TestWorld.hide(session, M)
		var hunter: Hunter = session.hunter
		hunter.process_mode = Node.PROCESS_MODE_DISABLED
		hunter.state = Hunter.State.STAGGER
		hunter.weak_side = Types.Side.BACK
		for role: Types.Role in [D, B]:
			session.players[role].global_position = hunter.global_position + hunter.facing() * (6.0 if role == D else 2.2)
		var roles: Array[Types.Role] = [B]
		if told:
			roles.append(D)
		for role: Types.Role in roles:
			var bot := BotBrain.new()
			session.add_child(bot)
			bot.setup(session.players[role], Types.Role.NONE)
		await TestWorld.step(6.0)
		check_equal(hunter.health <= 1000, told, "слепая нашла трещину: %s" % told)
		TestWorld.destroy(session)
