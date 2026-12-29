extends TestCase
## Финал: тайный выбор, решают два голоса из трёх (Q-08).

const R := Types.Ending.RESTORE
const S := Types.Ending.SAVE


func _at_rift() -> Session:
	var session: Session = TestWorld.create()
	session.match_state.phase = Types.Phase.EVACUATION
	for role: Types.Role in Types.PLAYABLE_ROLES:
		TestWorld.hide(session, role)
	session.match_state.update(0.1)
	return session


func test_two_votes_decide() -> void:
	for case: Array in [[R, R, S, R], [S, R, S, S], [R, S, R, R], [S, S, S, S], [R, R, R, R]]:
		var session: Session = _at_rift()
		for index: int in 3:
			check(session.request_ending(Types.PLAYABLE_ROLES[index], case[index] as Types.Ending), "голос принят")
		check_equal(session.match_state.ending, case[3], "финал %s" % [case])
		check_equal(session.match_state.end_reason, &"restored" if case[3] == R else &"saved", "причина")
		check_equal(session.final_vote.unanimous, case[0] == case[1] and case[1] == case[2], "единогласно")
		TestWorld.destroy(session)


func test_vote_only_once_and_only_at_rift() -> void:
	var session: Session = TestWorld.create()
	check(not session.request_ending(Types.Role.MUTE, R), "до разлома нельзя")
	TestWorld.destroy(session)
	session = _at_rift()
	check(session.request_ending(Types.Role.MUTE, R), "первый голос")
	check(not session.request_ending(Types.Role.MUTE, S), "передумать нельзя")
	check(not session.request_attack(Types.Role.BLIND), "у разлома не дерутся")
	TestWorld.destroy(session)


func test_human_decides_with_bots() -> void:
	for ending: Types.Ending in [R, S]:
		for human: Types.Role in Types.PLAYABLE_ROLES:
			var session: Session = _at_rift()
			for role: Types.Role in Types.PLAYABLE_ROLES:
				if role != human:
					var bot := BotBrain.new()
					session.add_child(bot)
					bot.setup(session.players[role], human)
			await TestWorld.step(0.5)
			check(session.is_running(), "боты ждут человека")
			session.request_ending(human, ending)
			await TestWorld.step(3.0)
			check_equal(session.match_state.ending, ending, "решил человек")
			TestWorld.destroy(session)


func test_every_role_has_ending() -> void:
	for ending: Types.Ending in [R, S]:
		for role: Types.Role in Types.PLAYABLE_ROLES:
			check(not (Lore.ENDING_OWN[ending][role] as String).is_empty(), "свой текст")
