class_name Climber
extends RefCounted
## Лазание немой: наверх на отмеченную мебель и по трубам вентиляции под потолком.
## Наверху монстры её не достают и теряют из виду.

enum Place { FLOOR, HOP, PERCH, VENT, BOX }

const EYE_HEIGHT: float = 0.8
const BOX_REACH: float = 1.7

var place: Place = Place.FLOOR
var balance: TrickBalance = load("res://data/tricks.tres") as TrickBalance
var cell: Vector2i
## Труба и метры от её начала.
var vent: int = -1
var crawled: float = 0.0
## Точка на полу, откуда залезла или куда слезет.
var footing: Vector3
## Монстр видел, как она пряталась.
var exposed: bool = false
var _player: Player
var _next: Place
var _from: Vector3
var _to: Vector3
var _hop_started: float
var _shaken: bool = false


func _init(player: Player) -> void:
	_player = player
	EventBus.impact.connect(_on_impact)


func is_up() -> bool:
	return place != Place.FLOOR


## Спрятана ли от глаз и когтей.
func is_safe() -> bool:
	return is_up() and not exposed


func is_boxed() -> bool:
	return place == Place.BOX or place == Place.HOP and _next == Place.BOX


## Монстр вытряхнул её из коробки.
func eject() -> void:
	place = Place.FLOOR
	exposed = false
	_player.global_position = _landing()


## Что рядом: &"perch", &"vent", &"box" или пусто. В коробку помещается любая.
func offer() -> StringName:
	if is_up() or _player.is_down():
		return &""
	if _nearest_box() != Vector2i(-1, -1):
		return &"box"
	if _player.role != Types.Role.MUTE:
		return &""
	if _nearest_vent().x >= 0:
		return &"vent"
	return &"perch" if _nearest_perch() != Vector2i(-1, -1) else &""


func climb() -> bool:
	match offer():
		&"box":
			cell = _nearest_box()
			footing = LevelInfo.to_world(cell)
			# Залезла на глазах у монстра — не считается.
			exposed = _player.session.monsters().any(func(monster: Monster) -> bool:
				return monster.is_hunting(_player.role) and _player.session.sees(monster.global_position, _player))
			_hop(footing, Place.BOX)
			return true
		&"vent":
			var mouth: Vector2i = _nearest_vent()
			vent = mouth.x
			crawled = 0.0 if mouth.y == 0 else LevelInfo.vent_length(vent)
			footing = LevelInfo.to_world(LevelInfo.VENTS[vent][mouth.y])
			_player.look_toward(LevelInfo.to_world(LevelInfo.VENTS[vent][1 - mouth.y]))
			_hop(LevelInfo.vent_point(vent, crawled), Place.VENT)
			return true
		&"perch":
			cell = _nearest_perch()
			footing = _player.global_position
			_hop(LevelInfo.to_world(cell) + Vector3.UP * LevelInfo.PERCHES[cell], Place.PERCH)
			return true
	return false


## Слезает в ту сторону, куда смотрит.
func climb_down() -> bool:
	if place == Place.BOX:
		exposed = false
		_hop(_landing(), Place.FLOOR)
		return true
	if place != Place.PERCH:
		return false
	_hop(_landing(), Place.FLOOR)
	return true


func update(delta: float) -> void:
	_player.velocity = Vector3.ZERO
	match place:
		Place.HOP:
			var part: float = clampf((_player.session.clock - _hop_started) / balance.hop_seconds, 0.0, 1.0)
			_player.global_position = _from.lerp(_to, part) + Vector3.UP * sin(part * PI) * (0.6 if _next != Place.VENT else 0.0)
			if part >= 1.0:
				_arrive()
		Place.VENT:
			_crawl(delta)
	_player.rotation.y = _player.yaw


func _crawl(delta: float) -> void:
	var along: Vector3 = LevelInfo.vent_direction(vent)
	var wish: Vector3 = _player.right() * _player.wish.x + _player.forward() * _player.wish.y
	var step: float = clampf(wish.dot(along), -1.0, 1.0) * balance.crawl_speed
	crawled += step * delta
	_player.velocity = along * step
	var length: float = LevelInfo.vent_length(vent)
	if crawled < 0.0 or crawled > length:
		var end: int = 0 if crawled < 0.0 else 1
		footing = LevelInfo.to_world(LevelInfo.VENTS[vent][end])
		_hop(footing, Place.FLOOR)
		return
	_player.global_position = LevelInfo.vent_point(vent, crawled)


func _hop(to: Vector3, next: Place) -> void:
	_from = _player.global_position
	_to = to
	_next = next
	_hop_started = _player.session.clock
	place = Place.HOP
	EventBus.player_climbed.emit(_player.role, next != Place.FLOOR)


func _arrive() -> void:
	place = _next
	if place != Place.FLOOR:
		return
	_player.global_position = Vector3(_to.x, 0.0, _to.z)
	if _shaken:
		_shaken = false
		_player.down_until = _player.session.clock + Player.STAND_UP_SECONDS
		_player.safe_until = _player.down_until + Player.SAFE_SECONDS
		return
	for monster: Monster in _player.session.monsters():
		if _from.y > 1.5 and monster is Critter and monster.global_position.distance_to(_to) < balance.squash_radius:
			monster.receive_hit(_player.role, balance.squash_damage)


func _landing() -> Vector3:
	var best: Vector3 = footing
	var best_dot: float = -INF
	for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if not _player.session.level.is_cell_walkable(cell + side):
			continue
		var along: float = _player.forward().dot(Vector3(side.x, 0, side.y))
		if along > best_dot:
			best_dot = along
			best = LevelInfo.to_world(cell + side)
	return best


## Топот и броски монстра стряхивают с мебели.
func _on_impact(point: Vector3, power: float) -> void:
	if place != Place.PERCH or power < 0.5 or Vector2(point.x, point.z).distance_to(Vector2(_player.global_position.x, _player.global_position.z)) > balance.shake_radius:
		return
	_shaken = true
	climb_down()


func _nearest_perch() -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_distance: float = balance.climb_reach
	for spot: Vector2i in LevelInfo.PERCHES:
		var distance: float = _player.global_position.distance_to(LevelInfo.to_world(spot))
		if distance < best_distance:
			best_distance = distance
			best = spot
	return best


func _nearest_box() -> Vector2i:
	for spot: Vector2i in LevelInfo.BOXES:
		var middle: Vector3 = LevelInfo.to_world(spot)
		if _player.global_position.distance_to(middle) >= BOX_REACH:
			continue
		var busy: bool = _player.session.players.values().any(func(other: Player) -> bool:
			return other != _player and other.climber.is_boxed() and other.climber.cell == spot)
		if not busy:
			return spot
	return Vector2i(-1, -1)


## x — труба, y — её конец.
func _nearest_vent() -> Vector2i:
	for index: int in LevelInfo.VENTS.size():
		for end: int in 2:
			if _player.global_position.distance_to(LevelInfo.to_world(LevelInfo.VENTS[index][end])) < balance.climb_reach * 0.7:
				return Vector2i(index, end)
	return Vector2i(-1, -1)
