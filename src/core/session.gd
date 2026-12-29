class_name Session
extends Node3D
## Мир одного матча. Все действия игроков идут через request_*:
## когда появится сеть, именно эти функции станут просьбами к хосту.

const PICKUP_DISTANCE: float = 2.2
const GESTURE_SECONDS: float = 1.8
## На сколько метров монстры слышат обезьян. Немую не слышат никогда.
const STEP_NOISE: float = 7.0
const HIT_NOISE: float = 9.0
const VOICE_NOISE: float = 14.0

var clock: float = 0.0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var level: LevelInfo = LevelInfo.new()
var stats: RoleStats = RoleStats.new()
var votes: VoteService = VoteService.new(rng)
var final_vote: FinalVote = FinalVote.new()
var notes: NoteService = NoteService.new()
var markers: MarkerService
var lure: Lure
var match_state: MatchState
var players: Dictionary[Types.Role, Player] = {}
var hunter: Hunter
## Все монстры, кроме Охотника. Убитые остаются, пока не растает их вид.
var others: Array[Monster] = []
var _next_id: int = 100
## Где монстр наследил в последний раз. INF — следов ещё нет.
var last_track: Vector3 = Vector3.INF
var loot_id: int = 0
var loot_position: Vector3
var abilities: AbilityService
var armory: Armory
var traps: TrapService
## До этого времени свет погашен монстром.
var lights_out_until: float = -1.0
## Сколько попаданий слепой осталось, чтобы вернуть свет.
var dark_hits_left: int = 0
var _echo_ready_at: float = 0.0
var _steal_ready_at: float = 0.0


func setup() -> void:
	markers = MarkerService.new(self)
	lure = Lure.new(self)
	abilities = AbilityService.new(self)
	armory = Armory.new(self)
	traps = TrapService.new(self)
	match_state = MatchState.new(self)
	EventBus.track_left.connect(func(point: Vector3, _direction: Vector3, _age: float) -> void: last_track = point)
	EventBus.critter_died.connect(_on_critter_died)
	add_child(LevelBuilder.build(level))
	var spawn: Vector3 = level.room_center(LevelInfo.AIRLOCK)
	for index: int in Types.PLAYABLE_ROLES.size():
		var player := Player.new()
		player.setup(self, Types.PLAYABLE_ROLES[index])
		player.position = spawn + Vector3((index - 1) * 1.6, 0.0, 1.5)
		players[player.role] = player
		add_child(player)


func is_running() -> bool:
	return match_state.is_running()


func has_loot() -> bool:
	return match_state.phase == Types.Phase.LOOT


func is_dark() -> bool:
	return clock < lights_out_until


## Вой гасит свет: удары монстра больнее, слабого места не видно. Слепой темнота не мешает.
func start_darkness(seconds: float, hits: int) -> void:
	lights_out_until = clock + seconds
	dark_hits_left = hits
	EventBus.lights_out.emit(seconds)


func strike_in_dark() -> void:
	if not is_dark():
		return
	dark_hits_left -= 1
	if dark_hits_left <= 0:
		lights_out_until = clock
		EventBus.lights_restored.emit()


func nearest_teammate_distance(role: Types.Role) -> float:
	var best: float = INF
	for other: Types.Role in players:
		if other != role:
			best = minf(best, players[role].global_position.distance_to(players[other].global_position))
	return best


func monsters() -> Array[Monster]:
	var living: Array[Monster] = []
	if hunter != null and hunter.is_alive():
		living.append(hunter)
	for other: Monster in others:
		if other.is_alive():
			living.append(other)
	return living


func nearest_monster(point: Vector3) -> Monster:
	var best: Monster = null
	for monster: Monster in monsters():
		if best == null or point.distance_to(monster.global_position) < point.distance_to(best.global_position):
			best = monster
	return best


func critters_left() -> int:
	return others.filter(func(monster: Monster) -> bool: return monster is Critter and monster.is_alive()).size()


## Видит ли монстр обезьяну из этой точки. Кто наверху или в трубе, того не видно.
func sees(from: Vector3, player: Player, radius: float = 0.0) -> bool:
	return not player.climber.is_safe() and level.has_line(from, player.global_position, radius)


## Кого немая может обокрасть прямо сейчас: рядом, с карманами и не смотрит на неё.
func steal_target(role: Types.Role) -> Monster:
	if role != Types.Role.MUTE or clock < _steal_ready_at or players[role].climber.is_up() or players[role].is_down():
		return null
	var tricks: TrickBalance = players[role].climber.balance
	var best: Monster = null
	for monster: Monster in monsters():
		var distance: float = players[role].global_position.distance_to(monster.global_position)
		if distance <= tricks.steal_reach and monster.can_be_robbed() and not monster.watches(players[role], tricks.caught_arc) \
				and (best == null or distance < players[role].global_position.distance_to(best.global_position)):
			best = monster
	return best


func request_steal(role: Types.Role) -> bool:
	var victim: Monster = steal_target(role) if _can_act() else null
	if victim == null:
		return false
	_steal_ready_at = clock + players[role].climber.balance.steal_cooldown
	victim.rob()
	return true


## Залезть или слезть.
func request_climb(role: Types.Role) -> bool:
	if not _can_act():
		return false
	return players[role].climber.climb_down() if players[role].climber.is_up() else players[role].climber.climb()


## Шум обезьяны слышат все монстры в радиусе.
func make_noise(role: Types.Role, reach: float) -> void:
	if role == Types.Role.MUTE:
		return
	var point: Vector3 = players[role].global_position
	for monster: Monster in monsters():
		if monster.global_position.distance_to(point) <= reach:
			monster.hear(role, point)


## Грохот упавшей вещи: монстры идут проверить место, а не обезьяну.
func make_noise_at(point: Vector3, reach: float) -> void:
	for monster: Monster in monsters():
		if monster.global_position.distance_to(point) <= reach:
			monster.hear(Types.Role.NONE, point)


## Гнездо мелких в изоляторе.
func spawn_swarm(kinds: Array[StringName]) -> void:
	var nest: Vector3 = level.room_center(LevelInfo.ISOLATOR)
	for index: int in kinds.size():
		var angle: float = TAU * index / kinds.size()
		_spawn_critter(kinds[index], nest + Vector3(cos(angle), 0, sin(angle)) * 4.0)
	_old_tracks(nest)


## Тихони приходят вместе с монстром и держатся неподалёку от него.
func spawn_escort(count: int) -> void:
	for index: int in count:
		_spawn_critter(&"whisper", (hunter.global_position if hunter != null else level.room_center(LevelInfo.HUB)) + Vector3(3.0 - index * 6.0, 0, 2.0))


## Завхоз начинает обход с дальней от обезьян комнаты.
func spawn_brute() -> void:
	var brute := Brute.new()
	_next_id += 1
	var room: StringName = LevelInfo.REACTOR if level.room_at(players[Types.Role.MUTE].global_position) != LevelInfo.REACTOR else LevelInfo.STORAGE
	brute.setup(self, _next_id, level.room_center(room))
	others.append(brute)
	add_child(brute)
	EventBus.monster_spawned.emit(brute)
	_old_tracks(brute.global_position)


func brute() -> Brute:
	for monster: Monster in others:
		if monster is Brute and monster.is_alive():
			return monster as Brute
	return null


func _spawn_critter(kind: StringName, point: Vector3) -> void:
	var critter := Critter.new()
	_next_id += 1
	critter.setup(self, _next_id, kind, level.nearest_walkable(point))
	others.append(critter)
	add_child(critter)
	EventBus.monster_spawned.emit(critter)


## Охота кончилась: уцелевшие мелкие разбегаются.
func scatter() -> void:
	for monster: Monster in others:
		if monster.is_alive():
			monster.health = 0
			EventBus.critter_died.emit(monster.id, &"fled", monster.global_position)


func _on_critter_died(_id: int, kind: StringName, point: Vector3) -> void:
	if kind != &"fled" and match_state.phase == Types.Phase.HUNT and (kind == &"caretaker" or match_state.stage() == &"swarm" and critters_left() == 0):
		EventBus.swarm_cleared.emit(point)


## Первый — в изоляторе, следующие — на складе. Если там стоят игроки, то в реакторе.
func spawn_hunter(number: int) -> void:
	var room: StringName = LevelInfo.ISOLATOR if number == 1 else LevelInfo.STORAGE
	for player: Player in players.values():
		if number > 1 and level.room_at(player.global_position) == LevelInfo.STORAGE:
			room = LevelInfo.REACTOR
	if hunter != null:
		hunter.queue_free()
	hunter = Hunter.new()
	hunter.setup(self, number, level.room_center(room))
	hunter.name = "Hunter%d" % number
	add_child(hunter)
	EventBus.monster_spawned.emit(hunter)
	_old_tracks(hunter.global_position)


## Монстр уже ходил здесь: старый след ведёт от узла к месту появления.
func _old_tracks(spawn: Vector3) -> void:
	var path: Array[Vector3] = level.find_path(level.room_center(LevelInfo.HUB) + Vector3(0, 0, 4.0), spawn)
	for index: int in range(1, path.size()):
		EventBus.track_left.emit(path[index], path[index] - path[index - 1], (path.size() - index) * 0.8)


func spawn_loot(id: int, point: Vector3) -> void:
	loot_id = id
	loot_position = level.nearest_walkable(point)
	EventBus.loot_spawned.emit(id, loot_position)


func request_attack(role: Types.Role) -> bool:
	if not _can_act() or not players[role].attack():
		return false
	make_noise(role, HIT_NOISE)
	return true


func request_take(role: Types.Role) -> bool:
	return _can_act() and armory.take(role)


func request_trap(role: Types.Role) -> bool:
	return _can_act() and traps.pull(role)


func request_throw(role: Types.Role) -> bool:
	return _can_act() and armory.throw(role)


func request_dodge(role: Types.Role, direction: Vector3) -> bool:
	return _can_act() and players[role].dodge(direction)


func request_route_marker(role: Types.Role, point: Vector3) -> bool:
	return _can_act() and markers.place_route(role, point)


func request_combat_marker(role: Types.Role) -> bool:
	return _can_act() and markers.place_combat(role)


func request_gesture(role: Types.Role, gesture: Types.Gesture) -> bool:
	if not _can_act() or role != Types.Role.MUTE:
		return false
	players[role].gesture = gesture
	players[role].gesture_until = clock + GESTURE_SECONDS
	EventBus.gesture_shown.emit(gesture)
	return true


func request_lure(role: Types.Role, point: Vector3) -> bool:
	return _can_act() and lure.throw(role, point)


## slot 0 — первая способность роли, 1 — вторая.
func request_ability(role: Types.Role, slot: int) -> bool:
	return _can_act() and not players[role].climber.is_up() and abilities.use(role, slot)


## Эхо слепая включает сама.
func request_echo(role: Types.Role) -> bool:
	if not _can_act() or role != Types.Role.BLIND or echo_cooldown_left() > 0.0:
		return false
	_echo_ready_at = clock + stats.get_value(role, &"echo_cooldown")
	EventBus.echo_pulsed.emit(players[role].global_position)
	return true


func echo_cooldown_left() -> float:
	return maxf(0.0, _echo_ready_at - clock)


func request_command(role: Types.Role, command: Types.Command) -> bool:
	if not _can_act() or role != Types.Role.DEAF:
		return false
	EventBus.command_given.emit(command)
	make_noise(role, VOICE_NOISE)
	return true


## Голос слепой: его слышит немая и передаёт жестом глухой.
func request_shout(role: Types.Role, shout: Types.Shout) -> bool:
	if not _can_act() or role != Types.Role.BLIND:
		return false
	EventBus.shout_given.emit(shout)
	make_noise(role, VOICE_NOISE)
	return true


func request_note(role: Types.Role, recipient: Types.Role, text: String) -> bool:
	return is_running() and notes.create(role, recipient, text)


func request_reply(role: Types.Role, id: int, text: String) -> bool:
	return is_running() and notes.reply(role, id, text)


func request_pickup(role: Types.Role) -> bool:
	if not has_loot() or players[role].global_position.distance_to(loot_position) > PICKUP_DISTANCE:
		return false
	match_state.loot_taken()
	return true


func request_vote(role: Types.Role, choice: Types.Role) -> bool:
	return match_state.phase == Types.Phase.VOTING and votes.cast(role, choice)


func request_ending(role: Types.Role, ending: Types.Ending) -> bool:
	return match_state.phase == Types.Phase.CHOICE and final_vote.cast(role, ending)


## Разлом висит в шлюзе и загораживает выход.
func rift_point() -> Vector3:
	return level.room_center(LevelInfo.AIRLOCK) + Vector3(0, 1.7, 5.0)


func _can_act() -> bool:
	return is_running() and match_state.phase not in [Types.Phase.VOTING, Types.Phase.CHOICE]


func _physics_process(delta: float) -> void:
	if not is_running():
		return
	clock += delta
	markers.update()
	abilities.update(delta)
	armory.update(delta)
	traps.update()
	match_state.update(delta)
