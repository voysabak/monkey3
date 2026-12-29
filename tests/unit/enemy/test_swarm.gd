extends TestCase
## Гнездо мелких, слух монстров и невидимка.

const M := Types.Role.MUTE
const D := Types.Role.DEAF
const B := Types.Role.BLIND


## Один мелкий в пустом изоляторе, Охотника нет, обезьяны далеко.
func _world(kind: StringName) -> Session:
	var session: Session = TestWorld.create()
	session.hunter.health = 0
	session.hunter.state = Hunter.State.DEAD
	for role: Types.Role in Types.PLAYABLE_ROLES:
		TestWorld.hide(session, role)
	session._spawn_critter(kind, session.level.room_center(LevelInfo.ISOLATOR))
	return session


func _face(session: Session, role: Types.Role, distance: float) -> void:
	var spot: Vector3 = session.others[0].global_position
	session.players[role].global_position = spot + Vector3(0, 0, distance)
	session.players[role].look_toward(spot)


func test_everyone_can_kill_small_ones() -> void:
	for role: Types.Role in Types.PLAYABLE_ROLES:
		var session: Session = _world(&"sneezer")
		var swings: int = 0
		while session.others[0].is_alive() and swings < 5:
			session.clock += 1.1
			_face(session, role, 1.5)
			session.request_attack(role)
			swings += 1
		check_equal(swings, 1 if role == B else 2, "ударов: " + Types.ROLE_NAMES[role])
		TestWorld.destroy(session)


func test_bat_sweeps_everyone_in_front() -> void:
	for role: Types.Role in [B, M]:
		var session: Session = _world(&"sneezer")
		session._spawn_critter(&"sneezer", session.others[0].global_position)
		_face(session, role, 1.5)
		session.request_attack(role)
		var hurt: int = session.others.filter(func(monster: Monster) -> bool: return monster.health < 40).size()
		check_equal(hurt, 2 if role == B else 1, "задето: " + Types.ROLE_NAMES[role])
		TestWorld.destroy(session)


func test_monsters_hear_everyone_but_mute() -> void:
	for role: Types.Role in Types.PLAYABLE_ROLES:
		var session: Session = _world(&"sneezer")
		var critter: Critter = session.others[0] as Critter
		_face(session, role, 5.0)
		# Стоит спиной: увидеть не может, только услышать.
		critter._facing = 0.0
		session.make_noise(role, Session.STEP_NOISE)
		check_equal(critter.target, Types.Role.NONE if role == M else role, "услышал: " + Types.ROLE_NAMES[role])
		TestWorld.destroy(session)


func test_only_deaf_senses_whisper() -> void:
	var session: Session = _world(&"whisper")
	var whisper: Monster = session.others[0]
	check(whisper.is_sensed_by(D), "глухая видит")
	check(not whisper.is_sensed_by(M), "немая нет")
	check(not whisper.is_sensed_by(B), "слепая нет: она беззвучна")
	_face(session, D, 5.0)
	check(session.request_combat_marker(D), "глухая ставит метку на невидимку")
	check_equal(session.markers.marked, whisper, "метка на ней")
	whisper.receive_hit(M, 1)
	check(whisper.is_revealed(), "от удара проявилась")
	TestWorld.destroy(session)


func test_bite_hurts_once_and_can_be_dodged() -> void:
	for dodges: bool in [false, true]:
		var session: Session = _world(&"sneezer")
		_face(session, B, 1.2)
		(session.others[0] as Critter)._notice(B)
		await TestWorld.step(0.55)
		if dodges:
			session.request_dodge(B, Vector3(0, 0, 1))
		await TestWorld.step(0.5)
		check_equal(session.match_state.team_health, 9 if dodges else 8, "укус, додж %s" % dodges)
		TestWorld.destroy(session)


func test_swarm_stage_ends_with_loot() -> void:
	var session: Session = TestWorld.create()
	session.hunter.health = 0
	session.hunter.state = Hunter.State.DEAD
	session.match_state.stages.assign([&"swarm", &"boss", &"boss"])
	session.spawn_swarm([&"sneezer", &"whisper"])
	session.others[0].receive_hit(B, 100)
	check_equal(int(session.match_state.phase), int(Types.Phase.HUNT), "невидимка ещё жива")
	session.others[1].receive_hit(B, 100)
	check_equal(int(session.match_state.phase), int(Types.Phase.LOOT), "гнездо очищено")
	check(session.has_loot(), "добыча есть")
	TestWorld.destroy(session)
