extends TestCase
## M-01…M-03.


func _finish_hunt(session: Session) -> void:
	TestWorld.kill_hunter(session)
	session.players[Types.Role.MUTE].global_position = session.loot_position
	session.request_pickup(Types.Role.MUTE)
	for role: Types.Role in Types.PLAYABLE_ROLES:
		session.request_vote(role, Types.Role.BLIND)


func test_full_match() -> void:
	var session: Session = TestWorld.create()
	for number: int in 3:
		check_equal(int(session.match_state.phase), int(Types.Phase.HUNT), "охота %d" % (number + 1))
		_finish_hunt(session)
	check_equal(int(session.match_state.phase), int(Types.Phase.EVACUATION), "эвакуация")
	TestWorld.hide(session, Types.Role.MUTE)
	TestWorld.hide(session, Types.Role.DEAF)
	session.players[Types.Role.BLIND].global_position = session.level.room_center(LevelInfo.HUB)
	session.match_state.update(0.1)
	check(session.is_running(), "двоих в шлюзе мало")
	TestWorld.hide(session, Types.Role.BLIND)
	session.match_state.update(0.1)
	check_equal(int(session.match_state.phase), int(Types.Phase.CHOICE), "втроём — выбор у разлома")
	session.match_state.update(601.0)
	check(session.is_running(), "пока думают, часы стоят")
	for role: Types.Role in Types.PLAYABLE_ROLES:
		session.request_ending(role, Types.Ending.SAVE)
	check(session.match_state.victory, "выбрали — победа")
	TestWorld.destroy(session)


func test_defeats() -> void:
	var session: Session = TestWorld.create()
	session.match_state.damage_team(9)
	check(not session.is_running() and not session.match_state.victory, "здоровье 0")
	check_equal(session.match_state.end_reason, &"health", "причина")
	check(not session.request_attack(Types.Role.BLIND), "после конца действий нет")
	TestWorld.destroy(session)
	session = TestWorld.create()
	session.match_state.update(601.0)
	check_equal(session.match_state.end_reason, &"time", "время вышло")
	TestWorld.destroy(session)


func test_restart_is_clean() -> void:
	var session: Session = TestWorld.create()
	_finish_hunt(session)
	session.match_state.damage_team(3)
	TestWorld.destroy(session)
	session = TestWorld.create()
	check_equal(session.match_state.team_health, 9, "здоровье")
	check_equal(session.match_state.kills, 0, "убийства")
	check_equal(session.stats.get_level(Types.Role.BLIND), 0, "улучшения")
	check(session.markers.positions.is_empty(), "метки")
	check(session.notes.visible_to(Types.Role.DEAF).is_empty(), "записки")
	check(not session.has_loot(), "добыча")
	TestWorld.destroy(session)


func test_bot_directions() -> void:
	var session: Session = TestWorld.create()
	var blind: Player = session.players[Types.Role.BLIND]
	blind.yaw = 0.7
	var spot: Vector3 = blind.global_position
	check_equal(BotBrain.relative_name(blind, spot + blind.forward()), "прямо", "прямо")
	check_equal(BotBrain.relative_name(blind, spot + blind.right()), "направо", "направо")
	check_equal(BotBrain.relative_name(blind, spot - blind.right()), "налево", "налево")
	check_equal(BotBrain.relative_name(blind, spot - blind.forward()), "назад", "назад")
	TestWorld.destroy(session)
