class_name EnemyBalance
extends Resource
## Стартовые числа одного типа монстра. Значения лежат в data/enemies/.

@export var id: StringName
@export var max_health: int
@export var attack_damage: int
@export var windup_duration: float
## За сколько секунд до замаха слепая слышит вдох (Q-06).
@export var tell_seconds: float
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
## Доля урона, которая проходит сквозь броню и мимо трещины (Q-07).
@export var armor_factor: float
## Сколько секунд открыта трещина под сорванной пластиной и сколько ударов она выдержит.
@export var crack_seconds: float
@export var crack_hits: int
## Промах монстра открывает его дольше обычного: награда за додж.
@export var miss_stagger: float
## Ниже этой доли здоровья монстр в ярости.
@export var rage_health: float
@export var rage_attack_pause: float
@export var rage_speed: float
@export var specials: Array[EnemyAttack] = []
## Рёв при смене фазы: раскидывает и ранит всех, кто его слышит.
@export var roar: EnemyAttack
## Ниже этой доли здоровья начинается вторая фаза.
@export var phase_two_health: float
## Разгон и торможение туши, м/с².
@export var acceleration: float
@export var brake: float
## Как часто после ближней атаки отскакивает для тарана или броска, и сколько секунд пятится.
@export var retreat_chance: float
@export var retreat_seconds: float
## Отбрасывание обычным ударом: вдаль и вверх.
@export var strike_knock: float
@export var strike_lift: float
## Сколько секунд оглушён, если на таране врезался в стену.
@export var crash_stagger: float
## Во сколько раз больнее удары в темноте.
@export var dark_damage: int
## После оглушения монстр столько секунд не оглушается снова.
@export var stun_immunity: float
