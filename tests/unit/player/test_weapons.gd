extends TestCase
## Смешное оружие: взять, ударить, бросить, сломать.

const M := Types.Role.MUTE
const D := Types.Role.DEAF
const B := Types.Role.BLIND


## Глухая с предметом в лапе в distance метрах от Охотника.
func _armed(kind: StringName, distance: float, role: Types.Role = D) -> Session:
	var session: Session = TestWorld.create()
	for other: Types.Role in Types.PLAYABLE_ROLES:
		TestWorld.hide(session, other)
	session.armory.items.clear()
	TestWorld.face(session, role, distance)
	session.armory.spawn(kind, session.players[role].global_position)
	session.request_take(role)
	return session


func test_spots_are_free() -> void:
	var level := LevelInfo.new()
	for place: Array in LevelInfo.WEAPONS:
		check(level.is_cell_walkable(place[1] as Vector2i), "место свободно: %s" % place[1])


func test_everyone_takes_and_drops() -> void:
	for role: Types.Role in Types.PLAYABLE_ROLES:
		var session: Session = _armed(&"pan", 6.0, role)
		check(session.armory.held.has(role), "взяла: " + Types.ROLE_NAMES[role])
		check(session.armory.items.is_empty(), "с пола исчезло")
		session.players[role].knock(Vector3(1, 0, 0), 2.0)
		check(not session.armory.held.has(role), "от удара монстра выронила")
		check_equal(session.armory.items.size(), 1, "лежит на полу")
		TestWorld.destroy(session)


func test_chair_hits_harder_and_becomes_leg() -> void:
	var session: Session = _armed(&"chair", 2.0)
	session.request_attack(D)
	check_equal(session.hunter.health, 1200 - 50, "удар стулом")
	for index: int in 2:
		session.clock += 1.1
		TestWorld.face(session, D, 2.0)
		session.request_attack(D)
	check_equal(session.armory.held[D].kind, &"leg", "осталась ножка")
	for index: int in 4:
		session.clock += 1.1
		TestWorld.face(session, D, 2.0)
		session.request_attack(D)
	check(not session.armory.held.has(D), "и ножка сломалась")
	TestWorld.destroy(session)


func test_throw_hits_and_stuns() -> void:
	for kind: StringName in [&"chair", &"flask", &"extinguisher", &"pan", &"plunger"]:
		var session: Session = _armed(kind, 5.0)
		check(session.request_throw(D), "бросила %s" % kind)
		for index: int in 60:
			if session.hunter.health < 1200:
				break
			await TestWorld.step(0.02)
		check(session.hunter.health < 1200, "попала: %s" % kind)
		check(session.hunter.stun_kind != &"", "оглушила: %s" % kind)
		check(session.armory.items.all(func(item: Armory.Item) -> bool: return not item.flying), "упало: %s" % kind)
		TestWorld.destroy(session)


func test_throw_stays_inside() -> void:
	var session: Session = _armed(&"pan", 6.0, M)
	var mute: Player = session.players[M]
	for index: int in 12:
		mute.global_position = session.level.room_center(LevelInfo.ARCHIVE)
		mute.yaw = index * TAU / 12.0
		session.request_throw(M)
		await TestWorld.step(1.2)
		var item: Armory.Item = session.armory.items[0]
		check(not item.flying and session.level.is_walkable(item.position), "до предмета можно дойти")
		mute.global_position = item.position
		session.request_take(M)
	TestWorld.destroy(session)


func test_foam_reveals_whisper() -> void:
	var session: Session = _armed(&"extinguisher", 6.0, M)
	var spot: Vector3 = session.level.room_center(LevelInfo.ARCHIVE)
	session._spawn_critter(&"whisper", spot)
	var mute: Player = session.players[M]
	mute.global_position = spot + Vector3(0, 0, 3.0)
	mute.look_toward(spot)
	check(not session.others[0].is_sensed_by(M), "не видит")
	session.request_attack(M)
	check(session.others[0].is_sensed_by(M) and session.others[0].is_sensed_by(B), "в пене видят все")
	check_equal(session.armory.held[M].foam, 3, "пена тратится")
	TestWorld.destroy(session)


func test_clatter_lures_monsters() -> void:
	var session: Session = TestWorld.create()
	for role: Types.Role in Types.PLAYABLE_ROLES:
		TestWorld.hide(session, role)
	var point: Vector3 = session.hunter.global_position + Vector3(4, 0, 4)
	session.make_noise_at(point, Armory.CLATTER_NOISE)
	check(session.hunter._patrol_point.distance_to(session.level.nearest_walkable(point)) < 0.1, "пошёл на грохот")
	TestWorld.destroy(session)


func test_restock() -> void:
	var session: Session = TestWorld.create()
	var full: int = session.armory.items.size()
	check_equal(full, LevelInfo.WEAPONS.size(), "всё на местах")
	session.armory.items.remove_at(0)
	session.armory.restock()
	check_equal(session.armory.items.size(), full, "сломанное вернулось")
	session.armory.restock()
	check_equal(session.armory.items.size(), full, "лишнего нет")
	TestWorld.destroy(session)
