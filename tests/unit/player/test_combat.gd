extends TestCase
## B-01…B-04, E-02, E-03.


func test_damage_by_role() -> void:
	var expected: Dictionary[Types.Role, int] = {Types.Role.MUTE: 20, Types.Role.DEAF: 20, Types.Role.BLIND: 100}
	for role: Types.Role in expected:
		var session: Session = TestWorld.create()
		TestWorld.face(session, role, 2.5)
		check(session.request_attack(role), "удар разрешён")
		check_equal(1200 - session.hunter.health, expected[role], "урон без метки " + Types.ROLE_NAMES[role])
		check(not session.request_attack(role), "КД удара")
		TestWorld.destroy(session)


func test_attack_needs_distance_direction_and_line() -> void:
	var session: Session = TestWorld.create()
	var blind: Player = TestWorld.face(session, Types.Role.BLIND, 3.0)
	session.request_attack(Types.Role.BLIND)
	check_equal(session.hunter.health, 1200, "дальше 2,9 м не достаёт")
	session.clock += 2.0
	TestWorld.face(session, Types.Role.BLIND, 2.0)
	blind.yaw += PI
	session.request_attack(Types.Role.BLIND)
	check_equal(session.hunter.health, 1200, "спиной не попадает")
	session.clock += 2.0
	# Изолятор и коридор под ним: между точками угол стены.
	session.hunter.global_position = Vector3(39.0, 0, 21.4)
	blind.global_position = Vector3(40.6, 0, 22.9)
	blind.look_toward(session.hunter.global_position)
	check(blind.global_position.distance_to(session.hunter.global_position) < 2.9, "дистанция подходит")
	session.request_attack(Types.Role.BLIND)
	check_equal(session.hunter.health, 1200, "через угол стены не попадает")
	TestWorld.destroy(session)


func test_blind_kills_in_twelve_plain_hits() -> void:
	var session: Session = TestWorld.create()
	TestWorld.face(session, Types.Role.BLIND, 2.0)
	for index: int in 11:
		session.request_attack(Types.Role.BLIND)
		session.clock += 1.01
	check(session.hunter.is_alive(), "после 11 ударов жив")
	session.request_attack(Types.Role.BLIND)
	check(not session.hunter.is_alive(), "после 12 ударов мёртв")
	TestWorld.destroy(session)


func test_dodge_window_edges() -> void:
	var away := Vector3.BACK
	var enemy := Vector3.FORWARD
	for window: float in [0.2, 0.4]:
		check(Player.is_dodge_valid(0.0, window, away, enemy), "начало окна")
		check(Player.is_dodge_valid(window - 0.01, window, away, enemy), "конец окна %s" % window)
		check(not Player.is_dodge_valid(window + 0.01, window, away, enemy), "после окна %s" % window)
	check(Player.is_dodge_valid(0.1, 0.2, Vector3.RIGHT, enemy), "вбок спасает")
	check(not Player.is_dodge_valid(0.1, 0.2, enemy, enemy), "на монстра не спасает")


func test_repeat_dodge_does_not_extend_window() -> void:
	var session: Session = TestWorld.create()
	var mute: Player = session.players[Types.Role.MUTE]
	var enemy: Vector3 = mute.global_position + Vector3.FORWARD
	check(session.request_dodge(Types.Role.MUTE, Vector3.BACK), "первый додж")
	session.clock += 0.15
	check(not session.request_dodge(Types.Role.MUTE, Vector3.BACK), "повтор отклонён")
	check(mute.resolve_incoming(enemy), "внутри окна")
	session.clock += 0.1
	check(not mute.resolve_incoming(enemy), "окно не продлилось")
	TestWorld.destroy(session)


func test_hunter_hits_only_after_windup() -> void:
	var session: Session = TestWorld.create()
	TestWorld.hide(session, Types.Role.MUTE)
	TestWorld.hide(session, Types.Role.DEAF)
	TestWorld.face(session, Types.Role.BLIND, 2.0)
	var started: Array[float] = []
	EventBus.enemy_windup_started.connect(func(_id: int, _target: Types.Role, _time: float) -> void: started.append(session.clock))
	await TestWorld.step(1.0)
	check_equal(started.size(), 1, "замах начался")
	check_equal(session.match_state.team_health, 9, "во время замаха урона нет")
	await TestWorld.step(0.5)
	check_equal(session.match_state.team_health, 8, "после замаха минус 1")
	TestWorld.destroy(session)


func test_dodge_in_time_saves_and_late_does_not() -> void:
	for case: Array in [[0.3, 9], [0.7, 8]]:
		var session: Session = TestWorld.create()
		TestWorld.hide(session, Types.Role.MUTE)
		TestWorld.hide(session, Types.Role.DEAF)
		var blind: Player = TestWorld.face(session, Types.Role.BLIND, 2.0)
		while session.hunter.state != Hunter.State.WINDUP:
			await TestWorld.step(0.01)
		while session.hunter.windup_left() > float(case[0]):
			await TestWorld.step(0.01)
		session.request_dodge(Types.Role.BLIND, blind.right())
		# Остаёмся в зоне удара: проверяется именно окно, а не убегание.
		while session.hunter.state == Hunter.State.WINDUP:
			blind.global_position = session.hunter.global_position + session.hunter.facing() * 2.0
			await TestWorld.step(0.01)
		check_equal(session.match_state.team_health, case[1], "додж за %s с до удара" % case[0])
		TestWorld.destroy(session)


func test_weak_spot_doubles_damage_and_moves() -> void:
	for side: Types.Side in [Types.Side.LEFT, Types.Side.RIGHT, Types.Side.BACK]:
		var session: Session = TestWorld.create()
		var hunter: Hunter = session.hunter
		hunter.weak_side = side
		var blind: Player = session.players[Types.Role.BLIND]
		blind.global_position = hunter.global_position + hunter.weak_direction() * 2.0
		blind.look_toward(hunter.global_position)
		session.request_attack(Types.Role.BLIND)
		check_equal(hunter.health, 1000, "двойной урон, сторона %d" % side)
		check(hunter.weak_side != side, "слабое место сместилось")
		TestWorld.destroy(session)


func test_front_is_never_weak() -> void:
	var session: Session = TestWorld.create()
	for side: Types.Side in [Types.Side.LEFT, Types.Side.RIGHT, Types.Side.BACK]:
		session.hunter.weak_side = side
		check(not session.hunter.is_weak_from(session.hunter.global_position + session.hunter.facing() * 2.0), "в лоб обычный урон")
	TestWorld.destroy(session)
