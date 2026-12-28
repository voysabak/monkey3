class_name EnemyBalance
extends Resource
## Стартовые числа одного типа монстра. Значения лежат в data/enemies/.

@export var id: StringName
@export var max_health: int
@export var attack_damage: int
@export var windup_duration: float
@export var attack_pause: float
@export var patrol_speed: float
@export var chase_speed: float
## Во время замаха монстр продолжает напирать, иначе удар можно просто обойти шагом.
@export var windup_speed: float
@export var turn_speed: float
@export var detect_range: float
@export var windup_range: float
@export var strike_range: float
@export var strike_arc: float
@export var stagger_duration: float
@export var forget_after: float
