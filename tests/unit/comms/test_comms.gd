extends TestCase
## C-01…C-05, Q-05.

const M := Types.Role.MUTE
const D := Types.Role.DEAF
const B := Types.Role.BLIND
const COMBAT := Types.MarkerKind.COMBAT
const ROUTE := Types.MarkerKind.ROUTE


func test_combat_marker_author_and_sight() -> void:
	var session: Session = TestWorld.create()
	for role: Types.Role in Types.PLAYABLE_ROLES:
		TestWorld.face(session, role, 5.0)
	check(not session.request_combat_marker(M), "немая не ставит")
	check(not session.request_combat_marker(B), "слепая не ставит")
	session.players[D].yaw += PI
	check(not session.request_combat_marker(D), "спиной не ставит")
	session.players[D].global_position = session.level.room_center(LevelInfo.STORAGE)
	session.players[D].look_toward(session.hunter.global_position)
	check(not session.request_combat_marker(D), "через стену не ставит")
	TestWorld.face(session, D, 5.0)
	check(session.request_combat_marker(D), "глухая ставит на видимого")
	TestWorld.destroy(session)


func test_marker_time_and_cooldown() -> void:
	var session: Session = TestWorld.create()
	TestWorld.face(session, D, 5.0)
	session.request_combat_marker(D)
	session.clock += 2.9
	session.markers.update()
	check(session.markers.is_active(COMBAT), "2,9 с — держится")
	session.clock += 0.2
	session.markers.update()
	check(not session.markers.is_active(COMBAT), "3,1 с — исчезла")
	TestWorld.face(session, D, 5.0)
	session.clock += 8.8
	check(not session.request_combat_marker(D), "11,9 с — ещё КД")
	session.clock += 0.2
	check(session.request_combat_marker(D), "12,1 с от установки — можно")
	TestWorld.kill_hunter(session)
	session.markers.update()
	check(not session.markers.is_active(COMBAT), "исчезает при смерти")
	TestWorld.destroy(session)


func test_marker_freezes_behind_corner() -> void:
	var session: Session = TestWorld.create()
	TestWorld.face(session, D, 5.0)
	session.request_combat_marker(D)
	session.hunter.global_position += Vector3(1, 0, 0)
	session.markers.update()
	var seen: Vector3 = session.hunter.global_position
	check(session.markers.positions[COMBAT].is_equal_approx(seen), "следует за видимым")
	session.hunter.global_position = session.level.room_center(LevelInfo.STORAGE)
	session.markers.update()
	check(session.markers.positions[COMBAT].is_equal_approx(seen), "за углом замерла")
	TestWorld.destroy(session)


func test_route_marker() -> void:
	var session: Session = TestWorld.create()
	var point: Vector3 = session.level.room_center(LevelInfo.HUB)
	check(not session.request_route_marker(D, point), "глухая не ставит")
	check(not session.request_route_marker(M, Vector3(1, 0, 1)), "в стену нельзя")
	check(session.request_route_marker(M, point), "немая ставит")
	check(not session.request_route_marker(M, point), "КД")
	session.clock += 4.1
	session.markers.update()
	check(not session.markers.is_active(ROUTE), "4 с прошли")
	TestWorld.destroy(session)


func test_gestures_only_mute() -> void:
	var session: Session = TestWorld.create()
	check(session.request_gesture(M, Types.Gesture.STOP), "немая показывает")
	check(not session.request_gesture(D, Types.Gesture.STOP), "глухая нет")
	check(not session.request_gesture(B, Types.Gesture.STOP), "слепая нет")
	TestWorld.destroy(session)


func test_notes() -> void:
	EventBus.reset()
	var notes := NoteService.new()
	check(not notes.create(M, B, "привет"), "немая не создаёт")
	check(not notes.create(D, D, "себе"), "себе нельзя")
	check(notes.create(D, M, ""), "пустую можно")
	check_equal(notes.visible_to(B).size(), 0, "слепая чужую не видит")
	check(not notes.reply(B, 1, "ответ"), "чужую не вернуть")
	check(notes.reply(M, 1, "слева монстр"), "немая отвечает")
	check(not notes.reply(M, 1, "ещё"), "второй ответ нельзя")
	check_equal(notes.visible_to(D)[0].answer, "слева монстр", "глухая читает")
	check_equal(notes.visible_to(D).size(), 1, "без дублей")


func test_commands_only_deaf() -> void:
	var session: Session = TestWorld.create()
	check(session.request_command(D, Types.Command.ATTACK), "глухая командует")
	check(not session.request_command(M, Types.Command.ATTACK), "немая нет")
	check(not session.request_command(B, Types.Command.ATTACK), "слепая нет")
	TestWorld.destroy(session)


func test_secret_layers() -> void:
	check(Types.CAMERA_MASKS[D] & Types.LAYER_TRACKS != 0, "глухая видит следы и вибрации")
	check(Types.CAMERA_MASKS[M] & Types.LAYER_TRACKS == 0, "немая не видит следов")
	check(Types.CAMERA_MASKS[D] & Types.LAYER_WEAK_SPOT != 0, "глухая видит слабое место")
	check(Types.CAMERA_MASKS[M] & Types.LAYER_WEAK_SPOT == 0, "немая не видит слабого места")
	check_equal(Types.CAMERA_MASKS[B], Types.LAYER_WORLD | Types.LAYER_ECHO, "слепая видит стены и силуэты звуков")
	for role: Types.Role in [M, D]:
		check(Types.CAMERA_MASKS[role] & Types.LAYER_ECHO == 0, "силуэты звуков видит только слепая")
