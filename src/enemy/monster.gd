class_name Monster
extends CharacterBody3D
## Общее у всех монстров: здоровье, слух, оглушение. Решает хост.

var id: int
var health: int
var session: Session
## Не шумит: слепая его не слышит.
var quiet: bool = false
## Не виден никому, кроме глухой, пока не проявится.
var unseen: bool = false
var revealed_until: float = -1.0


func is_alive() -> bool:
	return health > 0


func is_revealed() -> bool:
	return not unseen or session.clock < revealed_until


## Кто из обезьян знает, где монстр, без подсказок подруг.
func is_sensed_by(role: Types.Role) -> bool:
	match role:
		Types.Role.DEAF:
			return true
		Types.Role.BLIND:
			return not quiet or session.clock < revealed_until
	return is_revealed()


## Гонится ли за этой обезьяной.
func is_hunting(_role: Types.Role) -> bool:
	return false


## Имя источника звука на шине.
func noise_name() -> StringName:
	return StringName("m%d" % id)


func take_attack(role: Types.Role, damage: int, _from: Vector3) -> void:
	receive_hit(role, damage)


func receive_hit(_role: Types.Role, _damage: int) -> void:
	pass


## Попался в ловушку лаборатории.
func trapped(kind: StringName, damage: int, seconds: float, by: Types.Role) -> void:
	receive_hit(by, damage)
	stun(kind, seconds)


func stun(_kind: StringName, _seconds: float, _push: Vector3 = Vector3.ZERO) -> bool:
	return false


## Услышал шум обезьяны.
func hear(_role: Types.Role, _point: Vector3) -> void:
	pass


## Есть ли что украсть.
func can_be_robbed() -> bool:
	return false


func rob() -> void:
	pass


func facing() -> Vector3:
	return Vector3.FORWARD


## Смотрит ли на обезьяну: перед глазами вора поймает.
func watches(player: Player, arc: float) -> bool:
	return Player.is_in_cone(global_position, facing(), player.global_position, INF, arc)


func escape_direction(player: Player) -> Vector3:
	var away: Vector3 = player.global_position - global_position
	away.y = 0.0
	return away.normalized() if away.length() > 0.1 else player.right()
