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
## Бьёт звуком: глухой не вредит.
@export var scream: bool = false
@export var cooldown: float
## С какой фазы боя доступна: 1 — сразу, 2 — ранен, 3 — в ярости.
@export var phase: int = 1
## Сколько ударов в серии.
@export var hits: int = 1
## Насколько сильно отбрасывает: вдаль и вверх, м/с.
@export var knock: float
@export var lift: float
@export var effect_seconds: float
@export var effect_power: float
