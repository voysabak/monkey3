extends TestCase
## Цепочка: слепая слышит и кричит → немая машет → глухая уклоняется (Q-06).

const M := Types.Role.MUTE
const D := Types.Role.DEAF
const B := Types.Role.BLIND


## Все стоят рядом с монстром; bots — кто из них действует.
func _with_bots(roles: Array[Types.Role]) -> Dictionary[Types.Role, BotBrain]:
	var session: Session = TestWorld.create()
	var bots: Dictionary[Types.Role, BotBrain] = {}
	for role: Types.Role in Types.PLAYABLE_ROLES:
		TestWorld.face(session, role, 6.0).global_position.x += (role - 2) * 1.5
	for role: Types.Role in roles:
		var bot := BotBrain.new()
		session.add_child(bot)
		bot.setup(session.players[role], Types.Role.NONE)
		bots[role] = bot
	session.hunter._attack_ready_at = INF
	return bots


func _deaf_is_warned(roles: Array[Types.Role]) -> bool:
	var bots: Dictionary[Types.Role, BotBrain] = _with_bots(roles)
	var session: Session = bots[D].session
	EventBus.enemy_inhaled.emit(session.hunter.id, 2.0)
	await TestWorld.step(1.6)
	var warned: bool = bots[D]._warned_until > session.clock
	TestWorld.destroy(session)
	return warned


func test_warning_reaches_deaf_through_everyone() -> void:
	check(await _deaf_is_warned([M, D, B]), "за 1,6 с из 2 предупреждение дошло")


func test_chain_breaks_without_any_link() -> void:
	check(not await _deaf_is_warned([M, D]), "без слепой никто не слышит вдох")
	check(not await _deaf_is_warned([D, B]), "без немой крик не доходит до глухой")


func test_only_blind_shouts() -> void:
	var session: Session = TestWorld.create()
	check(session.request_shout(B, Types.Shout.DANGER), "слепая кричит")
	check(not session.request_shout(M, Types.Shout.DANGER), "немая нет")
	check(not session.request_shout(D, Types.Shout.DANGER), "глухая говорит командами")
	TestWorld.destroy(session)


func test_inhale_comes_two_seconds_before_windup() -> void:
	var session: Session = TestWorld.create()
	session.hunter._tell_until = -1.0
	TestWorld.hide(session, M)
	TestWorld.hide(session, D)
	TestWorld.face(session, B, 2.4)
	var times: Array[float] = []
	EventBus.enemy_inhaled.connect(func(_id: int, _seconds: float) -> void: times.append(session.clock))
	EventBus.enemy_windup_started.connect(func(_id: int, _target: Types.Role, _seconds: float) -> void: times.append(session.clock))
	await TestWorld.step(2.6)
	check_equal(times.size(), 2, "один вдох и один замах")
	check(times.size() == 2 and absf(times[1] - times[0] - 2.0) < 0.1, "между ними 2 с")
	TestWorld.destroy(session)


func test_scream_does_not_hurt_deaf() -> void:
	for role: Types.Role in [D, M]:
		var session: Session = TestWorld.create()
		for other: Types.Role in Types.PLAYABLE_ROLES:
			TestWorld.hide(session, other)
		TestWorld.face(session, role, 3.0)
		session.hunter.target = role
		session.hunter._start_attack(session.hunter.data.roar)
		await TestWorld.step(1.3)
		check_equal(session.match_state.team_health, 9 if role == D else 8, "рёв рядом: " + Types.ROLE_NAMES[role])
		check_equal(session.players[role].airborne, role != D, "сносит только слышащих")
		TestWorld.destroy(session)


func test_tracks_are_told_to_mute() -> void:
	var bots: Dictionary[Types.Role, BotBrain] = _with_bots([M])
	var session: Session = bots[M].session
	session.request_command(D, Types.Command.TRACK)
	check_equal(bots[M]._known, session.last_track, "немая узнала, куда вести")
	TestWorld.destroy(session)
