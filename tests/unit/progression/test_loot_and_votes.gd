extends TestCase
## L-01…L-04.

const M := Types.Role.MUTE
const D := Types.Role.DEAF
const B := Types.Role.BLIND


func _voting() -> Session:
	var session: Session = TestWorld.create()
	TestWorld.kill_hunter(session)
	for player: Player in session.players.values():
		player.global_position = session.loot_position
	return session


func test_single_pickup() -> void:
	var session: Session = _voting()
	check(session.request_pickup(M), "первый подобрал")
	check(not session.request_pickup(D), "второй раз нельзя")
	check_equal(int(session.match_state.phase), int(Types.Phase.VOTING), "началось голосование")
	TestWorld.destroy(session)


func test_pickup_needs_distance() -> void:
	var session: Session = _voting()
	TestWorld.hide(session, M)
	check(not session.request_pickup(M), "издалека нельзя")
	TestWorld.destroy(session)


## Три бота толкаются у добычи и всё равно её берут.
func test_crowd_of_bots_picks_up() -> void:
	var session: Session = _voting()
	for role: Types.Role in Types.PLAYABLE_ROLES:
		var bot := BotBrain.new()
		session.add_child(bot)
		bot.setup(session.players[role], Types.Role.NONE)
		session.players[role].global_position = session.loot_position + Vector3((role - 2) * 1.15, 0, 1.5 + (role % 2) * 0.2)
	await TestWorld.step(5.0)
	check(session.match_state.phase != Types.Phase.LOOT, "добыча подобрана за 5 с")
	TestWorld.destroy(session)


func test_three_votes_required() -> void:
	var session: Session = _voting()
	session.request_pickup(M)
	session.request_vote(M, B)
	session.request_vote(D, B)
	check(not session.request_vote(D, M), "второй голос той же роли отклонён")
	check_equal(session.stats.get_level(B), 0, "после двух голосов ничего")
	session.request_vote(B, M)
	check_equal(session.stats.get_level(B), 1, "после третьего выдано")
	check_equal(session.stats.get_level(M), 0, "остальным нет")
	check_equal(session.stats.get_value(B, &"attack_damage"), 120.0, "урон вырос")
	check_equal(session.stats.get_value(M, &"attack_damage"), 20.0, "урон немой прежний")
	check_equal(session.hunter.health, session.hunter.data.max_health, "HP нового монстра прежние")
	TestWorld.destroy(session)


## Каждая за себя: награда выдаётся сразу и ровно одной.
func test_tie_is_decided_by_lot() -> void:
	var session: Session = _voting()
	session.request_pickup(M)
	check(session.request_vote(M, M), "за себя можно")
	session.request_vote(D, D)
	session.request_vote(B, B)
	check(session.votes.by_lot, "решил жребий")
	check_equal(int(session.match_state.phase), int(Types.Phase.HUNT), "второго круга нет")
	var given: int = 0
	for role: Types.Role in Types.PLAYABLE_ROLES:
		given += session.stats.get_level(role)
	check_equal(given, 1, "награда одна")
	TestWorld.destroy(session)


func test_lot_is_fair() -> void:
	EventBus.reset()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var votes := VoteService.new(rng)
	var wins: Dictionary[Types.Role, int] = {M: 0, D: 0, B: 0}
	votes.decided.connect(func(winner: Types.Role) -> void: wins[winner] += 1)
	for index: int in 3000:
		votes.start()
		for role: Types.Role in Types.PLAYABLE_ROLES:
			votes.cast(role, role)
	for role: Types.Role in wins:
		check(absi(wins[role] - 1000) < 120, "%s выигрывает треть ничьих: %d" % [Types.ROLE_NAMES[role], wins[role]])


func test_majority_beats_lot() -> void:
	var session: Session = _voting()
	session.request_pickup(M)
	session.request_vote(M, D)
	session.request_vote(D, D)
	session.request_vote(B, B)
	check(not session.votes.by_lot, "жребий не нужен")
	check_equal(session.stats.get_level(D), 1, "победило большинство")
	TestWorld.destroy(session)


func test_upgrade_limits() -> void:
	EventBus.reset()
	var stats := RoleStats.new()
	for index: int in 10:
		stats.apply_upgrade(M)
		stats.apply_upgrade(D)
	check_equal(stats.get_value(M, &"marker_cooldown"), 9.0, "КД немой не ниже 9")
	check_equal(stats.get_value(D, &"marker_duration"), 6.0, "метка глухой не дольше 6")
	check(stats.get_value(D, &"marker_duration") < stats.get_value(D, &"marker_cooldown"), "метка не постоянна")
