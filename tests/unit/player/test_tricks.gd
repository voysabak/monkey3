extends TestCase
## Немая ворует и лазает.

const M := Types.Role.MUTE
const D := Types.Role.DEAF
const B := Types.Role.BLIND


func _behind(session: Session, role: Types.Role) -> void:
	session.players[role].global_position = session.hunter.global_position - session.hunter.facing() * 1.8


func test_places_are_reachable() -> void:
	var level := LevelInfo.new()
	for cell: Vector2i in LevelInfo.PERCHES:
		check(LevelInfo.PROPS.has(cell), "мебель есть: %s" % cell)
		var free: int = 0
		for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			free += int(level.is_cell_walkable(cell + side))
		check(free > 0, "есть подход: %s" % cell)
	for vent: Array in LevelInfo.VENTS:
		for cell: Vector2i in vent:
			check(level.is_cell_walkable(cell), "под люком свободно: %s" % cell)


func test_only_mute_climbs() -> void:
	for role: Types.Role in Types.PLAYABLE_ROLES:
		var session: Session = TestWorld.create()
		session.players[role].global_position = LevelInfo.to_world(Vector2i(3, 4))
		check_equal(session.request_climb(role), role == M, "залезла: " + Types.ROLE_NAMES[role])
		TestWorld.destroy(session)


func test_perch_hides_from_hunter() -> void:
	var session: Session = TestWorld.create()
	for role: Types.Role in [D, B]:
		TestWorld.hide(session, role)
	session.hunter.global_position = LevelInfo.to_world(Vector2i(5, 6))
	session.players[M].global_position = LevelInfo.to_world(Vector2i(3, 4))
	check_equal(session.hunter._pick_target(), M, "на полу видит")
	session.request_climb(M)
	await TestWorld.step(0.6)
	check_equal(session.players[M].climber.place, Climber.Place.PERCH, "сидит наверху")
	check(session.players[M].global_position.y > 2.0, "высоко")
	check_equal(session.hunter._pick_target(), Types.Role.NONE, "наверху не видит")
	check(session.players[M].resolve_incoming(session.hunter.global_position), "и не достаёт")
	check(not session.request_attack(M), "сверху не бьёт")
	EventBus.impact.emit(session.players[M].global_position, 1.0)
	await TestWorld.step(0.6)
	check(not session.players[M].climber.is_up(), "топот стряхнул")
	check(session.level.is_walkable(session.players[M].global_position), "стоит на полу")
	TestWorld.destroy(session)


func test_jump_squashes_small_ones() -> void:
	var session: Session = TestWorld.create()
	TestWorld.kill_hunter(session)
	session.match_state.phase = Types.Phase.HUNT
	var mute: Player = session.players[M]
	mute.global_position = LevelInfo.to_world(Vector2i(3, 4))
	mute.yaw = PI
	session.request_climb(M)
	await TestWorld.step(0.6)
	session._spawn_critter(&"sneezer", LevelInfo.to_world(Vector2i(3, 4)))
	session._spawn_critter(&"sneezer", LevelInfo.to_world(Vector2i(8, 7)))
	session.request_climb(M)
	await TestWorld.step(0.55)
	check(not session.others[0].is_alive(), "раздавлен")
	check(session.others[1].is_alive(), "дальний цел")
	TestWorld.destroy(session)


func test_vent_leads_to_other_end() -> void:
	for index: int in LevelInfo.VENTS.size():
		var session: Session = TestWorld.create()
		var mute: Player = session.players[M]
		mute.global_position = LevelInfo.to_world(LevelInfo.VENTS[index][0] as Vector2i)
		check(session.request_climb(M), "залезла в трубу")
		mute.wish = Vector2(0, 1)
		for step: int in 80:
			await TestWorld.step(0.1)
			if not mute.climber.is_up():
				break
		check(mute.global_position.distance_to(LevelInfo.to_world(LevelInfo.VENTS[index][1] as Vector2i)) < 1.5, "вылезла с другой стороны")
		TestWorld.destroy(session)


func test_only_mute_steals_and_only_from_behind() -> void:
	for role: Types.Role in Types.PLAYABLE_ROLES:
		var session: Session = TestWorld.create()
		session.match_state.damage_team(3)
		_behind(session, role)
		check_equal(session.request_steal(role), role == M, "украла: " + Types.ROLE_NAMES[role])
		check_equal(session.match_state.team_health, 7 if role == M else 6, "банан лечит")
		session.clock += 5.0
		check(not session.request_steal(role), "второго банана нет")
		TestWorld.destroy(session)
	var watched: Session = TestWorld.create()
	watched.players[M].global_position = watched.hunter.global_position + watched.hunter.facing() * 1.8
	check(not watched.request_steal(M), "перед глазами не выйдет")
	TestWorld.destroy(watched)


func test_toothless_sneezer_never_bites() -> void:
	var session: Session = TestWorld.create()
	TestWorld.kill_hunter(session)
	session.match_state.phase = Types.Phase.HUNT
	for role: Types.Role in [M, D]:
		TestWorld.hide(session, role)
	session._spawn_critter(&"sneezer", session.level.room_center(LevelInfo.ISOLATOR))
	var critter: Critter = session.others[0] as Critter
	session.players[M].global_position = critter.global_position - critter.facing() * 1.5
	check(session.request_steal(M), "челюсть украдена")
	TestWorld.hide(session, M)
	for index: int in 30:
		session.players[B].global_position = critter.global_position + Vector3(0, 0, 1.0)
		await TestWorld.step(0.1)
	check_equal(session.match_state.team_health, 9, "не укусил")
	TestWorld.destroy(session)
