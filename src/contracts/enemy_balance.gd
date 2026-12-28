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
@export var critical_multiplier: float
@export var weak_spot_seconds: float
## Промах монстра открывает его дольше обычного: награда за додж.
@export var miss_stagger: float
## Ниже этой доли здоровья монстр в ярости.
@export var rage_health: float
@export var rage_attack_pause: float
@export var rage_speed: float
@export var specials: Array[EnemyAttack] = []
## Пауза между любыми двумя особыми атаками.
@export var special_pause: float
## После оглушения монстр столько секунд не оглушается снова.
@export var stun_immunity: float
