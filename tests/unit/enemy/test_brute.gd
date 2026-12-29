extends TestCase
## Завхоз: силой не взять, хитростью — можно.

const M := Types.Role.MUTE
const D := Types.Role.DEAF
const B := Types.Role.BLIND


func _world() -> Session:
	var session: Session = TestWorld.create()
	session.match_state.stages.assign([&"brute", &"boss", &"boss"])
	session.hunter.health = 0
	session.hunter.state = Hunter.State.DEAD
	for role: Types.Role in Types.PLAYABLE_ROLES:
		TestWorld.hide(session, role)
	session.spawn_brute()
	return session


func test_places_are_free() -> void:
	var level := LevelInfo.new()
	for trap: Array in LevelInfo.TRAPS:
		check(level.is_cell_walkable(trap[1] as Vector2i), "круг свободен: %s" % trap[1])
		check(level.is_cell_walkable(trap[2] as Vector2i), "рычаг доступен: %s" % trap[2])
		check(level.has_line(LevelInfo.to_world(trap[2] as Vector2i), LevelInfo.to_world(trap[1] as Vector2i)), "от рычага виден круг: %s" % trap[2])
	for cell: Vector2i in LevelInfo.BOXES:
		check(level.is_cell_walkable(cell), "к коробке можно подойти: %s" % cell)


func test_fists_are_nearly_useless() -> void:
	var session: Session = _world()
	var brute: Brute = session.brute()
	for index: int in 10:
		brute.receive_hit(B, 100)
	check(brute.is_alive() and brute.health >= 350, "десять ударов битой — царапина")
	TestWorld.destroy(session)


func test_every_trap_beats_him() -> void:
	for index: int in LevelInfo.TRAPS.size():
		var session: Session = _world()
		var brute: Brute = session.brute()
		for times: int in 2:
			brute.global_position = TrapService.center(index)
			session.players[D].global_position = TrapService.lever(index)
			check(session.request_trap(D), "рычаг сработал")
			check(not session.request_trap(D), "перезарядка")
			for frame: int in 60:
				brute.global_position = TrapService.center(index)
				await TestWorld.step(0.02)
				if session.clock >= session.traps._fires_at[index] or session.traps._fires_at[index] == INF:
					break
			if brute.is_frozen():
				for hit: int in 4:
					brute.receive_hit(B, 100)
			session.clock += 30.0
		check(not brute.is_alive(), "побеждён: %s" % LevelInfo.TRAPS[index][0])
		check(session.has_loot(), "добыча есть")
		TestWorld.destroy(session)


func test_trap_misses_outside_circle() -> void:
	var session: Session = _world()
	var brute: Brute = session.brute()
	brute.global_position = TrapService.center(0) + Vector3(6, 0, 0)
	session.players[M].global_position = TrapService.lever(0)
	session.request_trap(M)
	await TestWorld.step(0.8)
	check_equal(brute.health, brute.data.health, "мимо круга не бьёт")
	TestWorld.destroy(session)


func test_box_hides_unless_he_saw() -> void:
	for seen: bool in [false, true]:
		var session: Session = _world()
		var brute: Brute = session.brute()
		var box: Vector3 = LevelInfo.to_world(LevelInfo.BOXES[0])
		brute.global_position = box + Vector3(4, 0, -2)
		session.players[D].global_position = box
		if seen:
			brute._notice(D)
		check(session.request_climb(D), "в коробку помещается любая")
		check_equal(session.sees(brute.global_position, session.players[D]), seen, "видит в коробке: %s" % seen)
		if seen:
			for index: int in 80:
				await TestWorld.step(0.1)
				if session.match_state.team_health < 9:
					break
			check(session.match_state.team_health < 9, "вытряхнул и ударил")
			check(not session.players[D].climber.is_up(), "коробка больше не прячет")
		TestWorld.destroy(session)


func test_badge_makes_him_leave_the_chase() -> void:
	var session: Session = _world()
	var brute: Brute = session.brute()
	session.players[M].global_position = brute.global_position - brute.facing() * 1.8
	check(not session.request_steal(D), "только немая")
	check(session.request_steal(M), "бейдж сорван")
	check_equal(session.armory.held[M].kind, &"badge", "бейдж в лапе")
	brute._notice(M)
	session.armory.held.erase(M)
	check(session.level.is_walkable(brute.global_position), "стоит на полу")
	var spot: Vector3 = session.level.nearest_walkable(brute.global_position + Vector3(5, 0, 0))
	session.armory.spawn(&"badge", spot)
	TestWorld.hide(session, M)
	for index: int in 60:
		await TestWorld.step(0.1)
		if brute.state == Brute.State.FETCH:
			break
	check_equal(brute.state, Brute.State.FETCH, "дошёл и поднимает")
	check(brute.global_position.distance_to(spot) < 2.0, "там, куда бросили")
	check(not brute.badge_lost, "бейдж снова на нём")
	TestWorld.destroy(session)
