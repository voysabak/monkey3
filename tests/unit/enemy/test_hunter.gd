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


func _attack(session: Session, id: StringName) -> EnemyAttack:
	for attack: EnemyAttack in session.hunter.data.specials:
		if attack.id == id:
			return attack
	return null


func _special(id: StringName, distance: float) -> Session:
	var session: Session = TestWorld.create()
	for role: Types.Role in [Types.Role.MUTE, Types.Role.DEAF]:
		TestWorld.hide(session, role)
	var blind: Player = TestWorld.face(session, Types.Role.BLIND, distance)
	session.hunter._facing = PI
	session.hunter.target = blind.role
	session.hunter._start_attack(_attack(session, id))
	return session


func test_sneeze_slimes_unless_dodged() -> void:
	for dodges: bool in [false, true]:
		var session: Session = _special(&"sneeze", 5.0)
		await TestWorld.step(1.4)
		if dodges:
			session.request_dodge(Types.Role.BLIND, Vector3.RIGHT)
		await TestWorld.step(0.4)
		check_equal(session.match_state.team_health, 9 if dodges else 8, "урон чиха, додж %s" % dodges)
		check_equal(session.players[Types.Role.BLIND].slimed_until > session.clock, not dodges, "слизь, додж %s" % dodges)
		TestWorld.destroy(session)


func test_area_attack_costs_one_health() -> void:
	var session: Session = _special(&"sneeze", 5.0)
	session.players[Types.Role.DEAF].global_position = session.hunter.global_position + Vector3(1.4, 0, 5.0)
	await TestWorld.step(1.8)
	check(session.players[Types.Role.DEAF].slimed_until > session.clock, "соседку тоже задело")
	check_equal(session.match_state.team_health, 8, "здоровье снято один раз")
	TestWorld.destroy(session)


func test_leap_lands_near_target() -> void:
	var session: Session = _special(&"leap", 6.0)
	await TestWorld.step(1.7)
	check(session.hunter.global_position.distance_to(session.players[Types.Role.BLIND].global_position) < 2.8, "долетел")
	check(session.level.is_walkable(session.hunter.global_position), "не в стене")
	check_equal(session.match_state.team_health, 8, "приземлился на цель")
	TestWorld.destroy(session)


func test_tongue_pulls_without_damage() -> void:
	var session: Session = _special(&"tongue", 7.0)
	await TestWorld.step(1.7)
	check(session.hunter.global_position.distance_to(session.players[Types.Role.BLIND].global_position) < 3.5, "подтащил")
	check_equal(session.match_state.team_health, 9, "сам язык не ранит")
	TestWorld.destroy(session)


func test_darkness_only_in_rage() -> void:
	var session: Session = _special(&"darkness", 5.0)
	await TestWorld.step(1.4)
	check(session.lights_out_until > session.clock, "свет погас")
	check(_attack(session, &"darkness").rage_only, "только в ярости")
	TestWorld.destroy(session)
