extends TestCase
## E-01, E-03.


func test_chases_around_corners_without_entering_walls() -> void:
	var session: Session = TestWorld.create()
	for role: Types.Role in [Types.Role.MUTE, Types.Role.DEAF]:
		TestWorld.hide(session, role)
	var blind: Player = TestWorld.face(session, Types.Role.BLIND, 4.0)
	await TestWorld.step(0.1)
	check(session.hunter.is_fighting(), "заметил")
	var agent := PathAgent.new(session.level, 0.4)
	var goal: Vector3 = session.level.room_center(LevelInfo.STORAGE)
	var inside: bool = true
	for index: int in 60 * 8:
		var direction: Vector3 = agent.direction(blind.global_position, goal, session.clock)
		blind.wish = Vector2(direction.dot(blind.right()), direction.dot(blind.forward()))
		blind.look_toward(blind.global_position + direction)
		await TestWorld.step(0.01)
		inside = inside and session.level.is_walkable(session.hunter.global_position)
	check(inside, "ни разу не оказался в стене")
	check(session.hunter.global_position.distance_to(blind.global_position) < 8.0, "догнал через проходы")
	TestWorld.destroy(session)


func test_does_not_see_through_walls() -> void:
	var session: Session = TestWorld.create()
	for role: Types.Role in Types.PLAYABLE_ROLES:
		TestWorld.hide(session, role)
	await TestWorld.step(1.0)
	check_equal(int(session.hunter.state), int(Hunter.State.PATROL), "никого не видит")
	TestWorld.destroy(session)


func test_health_does_not_grow() -> void:
	var session: Session = TestWorld.create()
	for number: int in 3:
		check_equal(session.hunter.health, 1000, "HP монстра %d" % (number + 1))
		session.stats.apply_upgrade(Types.Role.BLIND)
		session.spawn_hunter(number + 2)
	TestWorld.destroy(session)


func test_isolated_player_is_preferred() -> void:
	var session: Session = TestWorld.create()
	session.hunter.global_position = LevelInfo.to_world(Vector2i(14, 13))
	session.players[Types.Role.MUTE].global_position = LevelInfo.to_world(Vector2i(13, 13))
	session.players[Types.Role.DEAF].global_position = LevelInfo.to_world(Vector2i(13, 14))
	session.players[Types.Role.BLIND].global_position = LevelInfo.to_world(Vector2i(17, 13))
	check_equal(int(session.hunter._pick_target()), int(Types.Role.BLIND), "выбран отставший")
	TestWorld.destroy(session)


func test_lure_turns_hunter_away() -> void:
	var session: Session = TestWorld.create()
	TestWorld.hide(session, Types.Role.DEAF)
	TestWorld.hide(session, Types.Role.BLIND)
	var mute: Player = TestWorld.face(session, Types.Role.MUTE, 5.0)
	await TestWorld.step(0.1)
	var spot: Vector3 = session.hunter.global_position + Vector3(3, 0, 0)
	check(not session.request_lure(Types.Role.DEAF, spot), "глухая не бросает")
	check(session.request_lure(Types.Role.MUTE, spot), "немая бросает")
	check(not session.request_lure(Types.Role.MUTE, spot), "КД")
	var before: float = session.hunter.global_position.distance_to(mute.global_position)
	await TestWorld.step(1.5)
	check(session.hunter.is_distracted(), "отвлёкся")
	check(session.hunter.global_position.distance_to(spot) < 1.6, "пришёл к игрушке")
	check(session.hunter.global_position.distance_to(mute.global_position) > before - 0.5, "не пошёл на немую")
	await TestWorld.step(3.5)
	check(not session.hunter.is_distracted(), "через 4,5 с опомнился")
	TestWorld.destroy(session)


func test_rage_at_half_health() -> void:
	var session: Session = TestWorld.create()
	session.hunter.receive_hit(Types.Role.BLIND, 499)
	check(not session.hunter.enraged, "501 HP — ещё спокоен")
	session.hunter.receive_hit(Types.Role.BLIND, 1)
	check(session.hunter.enraged, "500 HP — ярость")
	TestWorld.destroy(session)


func test_weak_spot_hidden_behind_walls() -> void:
	var session: Session = TestWorld.create()
	TestWorld.face(session, Types.Role.DEAF, 4.0)
	check(session.hunter.is_seen_by(Types.Role.DEAF), "рядом видно")
	session.players[Types.Role.DEAF].global_position = session.level.room_center(LevelInfo.STORAGE)
	check(not session.hunter.is_seen_by(Types.Role.DEAF), "за стеной нет")
	TestWorld.destroy(session)
