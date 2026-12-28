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
	check_equal(session.hunter.health, 1000, "HP нового монстра прежние")
	TestWorld.destroy(session)


func test_split_vote_repeats() -> void:
	var session: Session = _voting()
	session.request_pickup(M)
	session.request_vote(M, M)
	session.request_vote(D, D)
	session.request_vote(B, B)
	check_equal(int(session.match_state.phase), int(Types.Phase.VOTING), "голосуем дальше")
	check_equal(session.votes.round_number, 2, "второй раунд")
	for role: Types.Role in Types.PLAYABLE_ROLES:
		check_equal(session.stats.get_level(role), 0, "никто не получил")
		check(not session.votes.has_voted(role), "голос сброшен")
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
