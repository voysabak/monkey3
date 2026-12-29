class_name Armory
extends RefCounted
## Смешное оружие: лежит по комнатам, берётся в лапу, бьёт, летит и ломается. Решает хост.

const TAKE_DISTANCE: float = 2.0
const THROW_SPEED: float = 13.0
const GRAVITY: float = 17.0
const FOAM_ARC: float = 32.0
const CLATTER_NOISE: float = 12.0
## Предмет выше этого перелетает мебель.
const OVER_FURNITURE: float = 2.4


class Item:
	var id: int
	var kind: StringName
	var position: Vector3
	var velocity: Vector3 = Vector3.ZERO
	var flying: bool = false
	var by: Types.Role = Types.Role.NONE
	var uses: int
	var foam: int
	## Место, где предмет появляется снова. -1 — обломок.
	var spot: int = -1


var items: Array[Item] = []
var held: Dictionary[Types.Role, Item] = {}
var _session: Session
var _next_id: int = 0


func _init(session: Session) -> void:
	_session = session
	EventBus.player_knocked.connect(func(role: Types.Role, _push: Vector3) -> void: drop(role))


static func info(kind: StringName) -> WeaponBalance:
	return load("res://data/weapons/%s.tres" % kind) as WeaponBalance


## Перед каждой охотой сломанное появляется на своих местах.
func restock() -> void:
	# Бейдж без хозяина никому не нужен.
	items = items.filter(func(item: Item) -> bool: return item.kind != &"badge")
	for role: Types.Role in held.keys():
		if held[role].kind == &"badge":
			held.erase(role)
	for index: int in LevelInfo.WEAPONS.size():
		var taken: bool = items.any(func(item: Item) -> bool: return item.spot == index) \
				or held.values().any(func(item: Item) -> bool: return item.spot == index)
		if not taken:
			var place: Array = LevelInfo.WEAPONS[index]
			spawn(place[0] as StringName, LevelInfo.to_world(place[1] as Vector2i)).spot = index


func spawn(kind: StringName, point: Vector3) -> Item:
	var item := Item.new()
	_next_id += 1
	item.id = _next_id
	item.kind = kind
	item.position = Vector3(point.x, 0.0, point.z)
	item.uses = info(kind).uses
	item.foam = info(kind).foam
	items.append(item)
	return item


func nearest(role: Types.Role, reach: float = TAKE_DISTANCE) -> Item:
	var best: Item = null
	for item: Item in items:
		var distance: float = _session.players[role].global_position.distance_to(item.position)
		if not item.flying and distance < reach and (best == null or distance < _session.players[role].global_position.distance_to(best.position)):
			best = item
	return best


func take(role: Types.Role) -> bool:
	var item: Item = nearest(role)
	if item == null or _session.players[role].is_down() or _session.players[role].climber.is_up():
		return false
	drop(role)
	items.erase(item)
	held[role] = item
	item.by = role
	EventBus.weapon_taken.emit(role, item.kind)
	return true


## Кладёт предмет прямо в лапу.
func give(role: Types.Role, kind: StringName) -> void:
	drop(role)
	var item: Item = spawn(kind, _session.players[role].global_position)
	items.erase(item)
	item.by = role
	held[role] = item


func drop(role: Types.Role) -> void:
	if not held.has(role):
		return
	var item: Item = held[role]
	held.erase(role)
	item.position = _session.level.nearest_walkable(_session.players[role].global_position)
	items.append(item)


func throw(role: Types.Role) -> bool:
	if not held.has(role) or _session.players[role].is_down():
		return false
	var player: Player = _session.players[role]
	var item: Item = held[role]
	held.erase(role)
	item.position = player.global_position + Vector3.UP * 1.2
	item.velocity = player.forward() * THROW_SPEED * cos(player.pitch) + Vector3.UP * (THROW_SPEED * sin(player.pitch) + 3.0)
	item.flying = true
	item.by = role
	items.append(item)
	EventBus.weapon_thrown.emit(role, item.kind)
	return true


## Прибавка к удару того, что в лапе.
func bonus(role: Types.Role) -> int:
	return info(held[role].kind).damage if held.has(role) else 0


func sweeps(role: Types.Role) -> bool:
	return held.has(role) and info(held[role].kind).sweeps


## Пока в огнетушителе есть пена, вместо удара — струя.
func spray(role: Types.Role) -> bool:
	if not held.has(role) or held[role].foam <= 0:
		return false
	var item: Item = held[role]
	var data: WeaponBalance = info(item.kind)
	item.foam -= 1
	for monster: Monster in _session.monsters():
		if _session.players[role].can_see(monster.global_position, data.foam_reach, FOAM_ARC):
			monster.revealed_until = maxf(monster.revealed_until, _session.clock + data.foam_reveal)
			monster.stun(&"foam", data.foam_stun)
	EventBus.foam_sprayed.emit(role)
	return true


## Удар попал: оружие изнашивается.
func wear(role: Types.Role, point: Vector3) -> void:
	if not held.has(role):
		return
	var item: Item = held[role]
	item.uses -= 1
	EventBus.weapon_struck.emit(item.kind, point)
	if item.uses > 0:
		return
	held.erase(role)
	item.position = point
	var remains: Item = _break(item)
	if remains != null:
		items.erase(remains)
		held[role] = remains
		remains.by = role


func update(delta: float) -> void:
	for item: Item in items.duplicate():
		if item.flying:
			_fly(item, delta)


func _fly(item: Item, delta: float) -> void:
	item.velocity.y -= GRAVITY * delta
	var next: Vector3 = item.position + item.velocity * delta
	for monster: Monster in _session.monsters():
		var big: bool = not monster is Critter
		var flat := Vector2(next.x - monster.global_position.x, next.z - monster.global_position.z)
		if item.kind != &"badge" and flat.length() < (1.2 if big else 0.8) and next.y < (2.9 if big else 1.4):
			_hit(item, monster)
			return
	if _blocked(next):
		item.velocity = Vector3(-item.velocity.x * 0.25, item.velocity.y, -item.velocity.z * 0.25)
		if _blocked(item.position + item.velocity * delta):
			item.velocity = Vector3(0.0, item.velocity.y, 0.0)
		next = item.position
		if info(item.kind).splash > 0.0:
			_land(item)
			return
	item.position = next
	if next.y <= 0.0:
		_land(item)


func _blocked(point: Vector3) -> bool:
	var cell: Vector2i = LevelInfo.to_cell(point)
	return not _session.level.is_floor(cell) or point.y < OVER_FURNITURE and not _session.level.is_cell_walkable(cell)


func _hit(item: Item, monster: Monster) -> void:
	var data: WeaponBalance = info(item.kind)
	EventBus.weapon_struck.emit(item.kind, item.position)
	if data.splash > 0.0:
		_land(item)
		return
	if data.throw_stun > 0.0:
		monster.stun(&"plunger" if item.kind == &"plunger" else &"bonk", data.throw_stun, item.velocity.normalized() * 4.0)
	monster.receive_hit(item.by, data.throw_damage)
	item.uses -= 1
	_settle(item)


## Упал: гремит, и монстры идут посмотреть.
func _land(item: Item) -> void:
	var data: WeaponBalance = info(item.kind)
	if data.splash > 0.0:
		for monster: Monster in _session.monsters():
			if monster.global_position.distance_to(Vector3(item.position.x, 0, item.position.z)) < data.splash:
				monster.stun(&"foam", data.throw_stun)
				monster.receive_hit(item.by, data.throw_damage)
		item.uses = 0
	else:
		EventBus.weapon_struck.emit(&"floor", item.position)
	_session.make_noise_at(item.position, CLATTER_NOISE)
	_settle(item)


func _settle(item: Item) -> void:
	item.flying = false
	item.velocity = Vector3.ZERO
	item.position = _session.level.nearest_walkable(item.position)
	if item.uses <= 0:
		items.erase(item)
		_break(item)


func _break(item: Item) -> Item:
	EventBus.weapon_broken.emit(item.kind, item.position)
	var remains: StringName = info(item.kind).remains
	return spawn(remains, _session.level.nearest_walkable(item.position)) if remains != &"" else null
