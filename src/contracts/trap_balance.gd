class_name TrapBalance
extends Resource
## Числа одной ловушки. Значения лежат в data/traps/.

@export var id: StringName
@export var title: String
@export var damage: int
@export var radius: float
## От рычага до срабатывания.
@export var delay: float
@export var stun: float
@export var recharge: float
## Отбрасывает обезьяну, попавшую под свою же ловушку.
@export var knock: float
