class_name TestWorld
extends RefCounted
## Настоящий матч без ботов и экрана для проверки правил.


static func create() -> Session:
	EventBus.reset()
	var session := Session.new()
	session.rng.seed = 1
	(Engine.get_main_loop() as SceneTree).root.add_child(session)
	session.setup()
	# Правила боя проверяются на Охотнике; гнездо и Тихони — в test_swarm.gd.
	session.match_state.stages.assign([&"boss", &"boss", &"boss"])
	session.match_state.escorts.assign([0, 0, 0])
	session.match_state.start()
	# face() ставит игрока за спину монстру; слабое место держим сбоку, чтобы урон был обычным.
	session.hunter.weak_side = Types.Side.LEFT
	session.hunter._weak_until = INF
	# Правила считаются от 1200 здоровья, какой бы баланс ни стоял в data/.
	session.hunter.data = session.hunter.data.duplicate() as EnemyBalance
	session.hunter.data.max_health = 1200
	session.hunter.health = 1200
	# Броню проверяет test_boss.gd, остальным нужен простой урон.
	session.hunter.armored = false
	# Особые атаки проверяются отдельно, чтобы не вмешивались случайно.
	session.hunter._special_ready_at = INF
	# Первый вдох уже сделан: сам вдох проверяет test_chain.gd.
	session.hunter._tell_until = 0.0
	return session


## Настоящий матч начинается с гнезда; для снимков сразу ставит Охотника.
static func skip_to_hunter(session: Session) -> void:
	session.match_state.stages.assign([&"boss", &"boss", &"boss"])
	session.scatter()
	session.spawn_hunter(1)


static func destroy(session: Session) -> void:
	EventBus.reset()
	session.free()


## Ставит игрока на расстоянии distance к югу от монстра, лицом к нему.
static func face(session: Session, role: Types.Role, distance: float) -> Player:
	var player: Player = session.players[role]
	player.global_position = session.hunter.global_position + Vector3(0, 0, distance)
	player.look_toward(session.hunter.global_position)
	return player


## Убирает игрока туда, где монстр его не видит.
static func hide(session: Session, role: Types.Role) -> void:
	session.players[role].global_position = session.level.room_center(LevelInfo.AIRLOCK) + Vector3(role, 0, 0)


static func kill_hunter(session: Session) -> void:
	session.hunter.armored = false
	session.hunter.receive_hit(Types.Role.BLIND, session.hunter.health)


static func step(seconds: float) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for index: int in ceili(seconds * Engine.physics_ticks_per_second):
		await tree.physics_frame
