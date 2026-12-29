class_name AbilityService
extends RefCounted
## Способности ролей. Первое улучшение открывает первую, второе — вторую, третье ускоряет обе.

const SLOTS: Dictionary[Types.Role, Array] = {
	Types.Role.MUTE: [&"scream", &"peel"],
	Types.Role.DEAF: [&"ears", &"disco"],
	Types.Role.BLIND: [&"laser", &"boomerang"],
}
const LASER_TICK: float = 0.2
const LASER_ARC: float = 14.0
const EAR_SPEED: float = 9.0
const BAT_SPEED: float = 12.0


## Летящий предмет: ухо или бита.
class Flyer:
	extends RefCounted
	var id: StringName
	var position: Vector3
	var direction: Vector3
	var origin: Vector3
	var expires: float
	var returning: bool = false
	var struck: bool = false
	var side: float = 1.0
	var path_at: float = 0.0


var flyers: Array[Flyer] = []
var peels: Array[Vector3] = []
var disco_point: Vector3
var disco_until: float = -1.0
var _laser_until: float = -1.0
var _laser_tick_at: float = 0.0
var _ready_at: Dictionary[StringName, float] = {}
var _session: Session


func _init(session: Session) -> void:
	_session = session


static func info(role: Types.Role, slot: int) -> AbilityBalance:
	return load("res://data/abilities/%s.tres" % SLOTS[role][slot]) as AbilityBalance


## Что откроет следующее улучшение роли, у которой уже level улучшений.
static func describe(role: Types.Role, level: int) -> String:
	if level >= 2:
		return "Обе способности заряжаются быстрее"
	var data: AbilityBalance = info(role, level)
	return "%s\n%s" % [data.title.to_upper(), data.about]


func is_unlocked(role: Types.Role, slot: int) -> bool:
	return _session.stats.get_level(role) > slot


func cooldown_of(role: Types.Role, slot: int) -> float:
	var data: AbilityBalance = info(role, slot)
	return data.boosted_cooldown if _session.stats.get_level(role) >= 3 else data.cooldown


func cooldown_left(id: StringName) -> float:
	return maxf(0.0, _ready_at.get(id, 0.0) - _session.clock)


func is_laser_on() -> bool:
	return _session.clock < _laser_until


func is_disco_on() -> bool:
	return _session.clock < disco_until


func use(role: Types.Role, slot: int) -> bool:
	if slot < 0 or slot > 1 or not is_unlocked(role, slot):
		return false
	var data: AbilityBalance = info(role, slot)
	if cooldown_left(data.id) > 0.0:
		return false
	var player: Player = _session.players[role]
	var point: Vector3 = player.global_position
	match data.id:
		&"laser":
			_laser_until = _session.clock + data.duration
			_laser_tick_at = _session.clock
		&"boomerang":
			_launch(data, player.forward(), 1.0)
		&"ears":
			if not _has_enemy():
				return false
			for index: int in data.count:
				var side: float = -1.0 if index % 2 == 0 else 1.0
				_launch(data, player.right() * side, side)
		&"disco":
			disco_point = _ahead(player, 1.6)
			disco_until = _session.clock + data.duration
		&"scream":
			_scream(data, point)
		&"peel":
			peels.append(_ahead(player, 1.8))
			if peels.size() > data.count:
				peels.pop_front()
	_ready_at[data.id] = _session.clock + cooldown_of(role, slot)
	EventBus.ability_used.emit(data.id, role, point)
	return true


func update(delta: float) -> void:
	if is_laser_on() and _session.clock >= _laser_tick_at:
		_laser_tick_at += LASER_TICK
		_burn(info(Types.Role.BLIND, 0))
	for flyer: Flyer in flyers.duplicate():
		if _session.clock >= flyer.expires or not (_fly_ear(flyer, delta) if flyer.id == &"ears" else _fly_bat(flyer, delta)):
			flyers.erase(flyer)
	for monster: Monster in _session.monsters():
		_trap(monster)


## Дискотека и кожура ловят любого, кто подошёл.
func _trap(monster: Monster) -> void:
	if is_disco_on():
		var disco: AbilityBalance = info(Types.Role.DEAF, 1)
		if monster.global_position.distance_to(disco_point) < disco.reach and _session.level.has_line(disco_point, monster.global_position):
			# Танец кончается вместе с музыкой.
			monster.stun(&"dance", minf(disco.stun, disco_until - _session.clock + 0.3))
	var trap: AbilityBalance = info(Types.Role.MUTE, 1)
	for peel: Vector3 in peels.duplicate():
		if (monster is Hunter and (monster as Hunter).leap_progress > 0.0) or monster.global_position.distance_to(peel) >= trap.reach:
			continue
		if monster.stun(&"slip", trap.stun, monster.velocity.normalized() * 5.0):
			peels.erase(peel)
			monster.receive_hit(Types.Role.MUTE, trap.damage)


func _has_enemy() -> bool:
	return not _session.monsters().is_empty()


func _ahead(player: Player, distance: float) -> Vector3:
	var point: Vector3 = player.global_position + player.forward() * distance
	return point if _session.level.has_line(player.global_position, point) else player.global_position


func _launch(data: AbilityBalance, direction: Vector3, side: float) -> void:
	var owner: Types.Role = Types.Role.DEAF if data.id == &"ears" else Types.Role.BLIND
	var flyer := Flyer.new()
	flyer.id = data.id
	flyer.origin = _session.players[owner].global_position
	flyer.position = flyer.origin
	flyer.direction = direction
	flyer.side = side
	flyer.expires = _session.clock + data.duration
	flyers.append(flyer)


func _scream(data: AbilityBalance, point: Vector3) -> void:
	for monster: Monster in _session.monsters():
		var offset: Vector3 = monster.global_position - point
		if offset.length() > data.reach or not _session.level.has_line(point, monster.global_position):
			continue
		monster.stun(&"scream", data.stun, offset.normalized() * 15.0)
		monster.receive_hit(Types.Role.MUTE, data.damage)


func _burn(data: AbilityBalance) -> void:
	var blind: Player = _session.players[Types.Role.BLIND]
	for monster: Monster in _session.monsters():
		if blind.can_see(monster.global_position, data.reach, LASER_ARC):
			monster.receive_hit(Types.Role.BLIND, data.damage)


## Уши летят по проходам, поэтому находят монстра и за углом. false — пора убрать.
func _fly_ear(ear: Flyer, delta: float) -> bool:
	var prey: Monster = _session.nearest_monster(ear.position)
	if prey == null:
		return false
	var data: AbilityBalance = info(Types.Role.DEAF, 0)
	var goal: Vector3 = prey.global_position
	if ear.position.distance_to(goal) < data.reach:
		prey.stun(&"ears", data.stun)
		prey.receive_hit(Types.Role.DEAF, data.damage)
		return false
	var next: Vector3 = goal
	if not _session.level.has_line(ear.position, goal):
		var path: Array[Vector3] = _session.level.find_path(ear.position, goal)
		for point: Vector3 in path:
			if not _session.level.has_line(ear.position, point):
				break
			next = point
	var wanted: Vector3 = (next - ear.position).normalized()
	ear.direction = ear.direction.lerp(wanted, minf(1.0, delta * 7.0)).normalized()
	var step: Vector3 = ear.position + ear.direction * EAR_SPEED * delta
	# У самой стены поворот становится резким, чтобы ухо не застряло.
	ear.position = step if _session.level.is_walkable(step) else ear.position + wanted * EAR_SPEED * delta
	return true


func _fly_bat(bat: Flyer, delta: float) -> bool:
	var data: AbilityBalance = info(Types.Role.BLIND, 1)
	var home: Vector3 = _session.players[Types.Role.BLIND].global_position
	if bat.returning:
		bat.direction = (home - bat.position).normalized()
		if bat.position.distance_to(home) < 0.6:
			return false
	var step: Vector3 = bat.position + bat.direction * BAT_SPEED * delta
	if not bat.returning and (step.distance_to(bat.origin) > data.reach or not _session.level.is_walkable(step)):
		bat.returning = true
		bat.struck = false
	else:
		bat.position = step
	var prey: Monster = _session.nearest_monster(bat.position)
	if not bat.struck and prey != null and bat.position.distance_to(prey.global_position) < 1.2:
		bat.struck = true
		prey.take_attack(Types.Role.BLIND, data.damage, home)
	return true
