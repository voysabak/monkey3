class_name RoleBalance
extends Resource
## Стартовые числа одной роли. Значения лежат в data/roles/.

@export var role: Types.Role = Types.Role.NONE
@export var attack_damage: int
@export var attack_cooldown: float
@export var attack_range: float
@export var attack_arc: float = 50.0
@export var move_speed: float = 4.5
@export var back_speed_factor: float = 0.7
@export var dodge_speed: float = 10.0
@export var dodge_duration: float = 0.25
@export var dodge_window: float
@export var dodge_cooldown: float
## Метка роли; у слепой нули.
@export var marker_duration: float
@export var marker_cooldown: float
## Приманка немой; у остальных нули.
@export var lure_duration: float
@export var lure_cooldown: float
@export var lure_hearing: float
## Эхо по кнопке; у зрячих нули.
@export var echo_cooldown: float
@export var echo_duration: float
@export var echo_radius: float
@export_group("Улучшение (Q-01)")
@export var upgrade_stat: StringName
@export var upgrade_step: float
## Предел значения: нижний, если шаг отрицательный. 0 — предела нет.
@export var upgrade_limit: float
