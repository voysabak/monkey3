extends TestCase
## Способности ролей: открываются улучшениями, у каждой своя перезарядка.

const M := Types.Role.MUTE
const D := Types.Role.DEAF
const B := Types.Role.BLIND


func _world(role: Types.Role, level: int, distance: float) -> Session:
	var session: Session = TestWorld.create()
	for other: Types.Role in Types.PLAYABLE_ROLES:
		TestWorld.hide(session, other)
	for index: int in level:
		session.stats.apply_upgrade(role)
	TestWorld.face(session, role, distance)
	return session


func test_locked_until_upgrade() -> void:
	for role: Types.Role in Types.PLAYABLE_ROLES:
		var session: Session = _world(role, 0, 4.0)
		check(not session.request_ability(role, 0), "без улучшения нельзя")
		session.stats.apply_upgrade(role)
		check(session.request_ability(role, 0), "первая открыта")
		check(not session.request_ability(role, 0), "перезарядка")
		check(not session.request_ability(role, 1), "вторая ещё закрыта")
		session.stats.apply_upgrade(role)
		check(session.request_ability(role, 1), "вторая открыта")
		var before: float = session.abilities.cooldown_of(role, 0)
		session.stats.apply_upgrade(role)
		check(session.abilities.cooldown_of(role, 0) < before, "третье ускоряет")
		TestWorld.destroy(session)


func test_laser_burns_only_in_front() -> void:
	for faces: bool in [true, false]:
		var session: Session = _world(B, 1, 6.0)
		var blind: Player = session.players[B]
		session.request_ability(B, 0)
		for index: int in 120:
			blind.look_toward(session.hunter.global_position if faces else blind.global_position + Vector3(0, 0, 5))
			await TestWorld.step(0.01)
		check_equal(session.hunter.health < 1200, faces, "лазер попал: %s" % faces)
		TestWorld.destroy(session)


func test_ears_find_monster_behind_walls() -> void:
	var session: Session = _world(D, 1, 5.0)
	session.players[D].global_position = session.level.room_center(LevelInfo.HUB)
	session.hunter.global_position = session.level.room_center(LevelInfo.ISOLATOR)
	session.request_ability(D, 0)
	for index: int in 60 * 8:
		if session.hunter.health < 1200:
			break
		await TestWorld.step(0.01)
	check(session.hunter.health < 1200, "уши долетели")
	check(session.hunter.health >= 1150, "урон ушей ниже удара слепой")
	TestWorld.destroy(session)


func test_disco_scream_and_peel_stun() -> void:
	var cases: Dictionary[StringName, Array] = {&"scream": [M, 0], &"peel": [M, 1], &"dance": [D, 1]}
	for kind: StringName in cases:
		var session: Session = _world(cases[kind][0], 2, 3.0)
		session.request_ability(cases[kind][0], cases[kind][1])
		for index: int in 90:
			if session.hunter.stun_kind != &"":
				break
			await TestWorld.step(0.01)
		check_equal(session.hunter.stun_kind, &"slip" if kind == &"peel" else kind, "оглушение %s" % kind)
		check(not session.hunter.stun(&"dance", 3.0), "сразу повторно нельзя")
		TestWorld.destroy(session)


func test_boomerang_can_hit_twice() -> void:
	var session: Session = _world(B, 2, 4.0)
	session.hunter.stun(&"dance", 3.0)
	session.hunter.weak_side = Types.Side.LEFT
	session.request_ability(B, 1)
	await TestWorld.step(2.0)
	check(session.hunter.health <= 1200 - 220 * 0.95, "туда и обратно")
	check(session.abilities.flyers.is_empty(), "бита вернулась")
	TestWorld.destroy(session)


func test_echo_is_manual() -> void:
	var session: Session = TestWorld.create()
	var pulses: Array[Vector3] = []
	EventBus.echo_pulsed.connect(func(origin: Vector3) -> void: pulses.append(origin))
	await TestWorld.step(1.0)
	check(pulses.is_empty(), "само не включается")
	check(not session.request_echo(D), "только слепая")
	check(session.request_echo(B), "по кнопке")
	check(not session.request_echo(B), "перезарядка")
	check_equal(pulses.size(), 1, "один импульс")
	TestWorld.destroy(session)


func test_helpers_stay_weaker_than_blind() -> void:
	for id: StringName in [&"ears", &"scream", &"peel", &"disco"]:
		var data: AbilityBalance = load("res://data/abilities/%s.tres" % id) as AbilityBalance
		check(data.damage * maxi(1, data.count) < 100, "урон %s ниже удара слепой" % id)
