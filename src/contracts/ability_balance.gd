class_name AbilityBalance
extends Resource
## Числа одной способности. Значения лежат в data/abilities/.

@export var id: StringName
@export var title: String
@export var about: String
@export var cooldown: float
## Перезарядка после третьего улучшения роли.
@export var boosted_cooldown: float
@export var damage: int
@export var duration: float
@export var reach: float
@export var stun: float
@export var count: int = 1
