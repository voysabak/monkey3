class_name EnemyAttack
extends Resource
## Особая атака монстра. Значения лежат в data/enemies/attacks/.

@export var id: StringName
@export var windup: float
@export var min_range: float
@export var max_range: float
## Кого задевает: радиус и половина угла.
@export var reach: float
@export var arc: float
@export var damage: int
@export var cooldown: float
## С какого по счёту монстра матча атака доступна.
@export var first_monster: int = 1
@export var rage_only: bool = false
@export var effect_seconds: float
@export var effect_power: float
