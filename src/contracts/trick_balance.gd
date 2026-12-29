class_name TrickBalance
extends Resource
## Числа воровства и лазания немой. Значения лежат в data/tricks.tres.

@export var hop_seconds: float
@export var climb_reach: float
@export var crawl_speed: float
## Урон мелким, на которых немая спрыгнула.
@export var squash_damage: int
@export var squash_radius: float
## Удар монстра по полу ближе этого стряхивает её вниз.
@export var shake_radius: float
@export var steal_reach: float
## Половина угла, в котором монстр замечает вора, градусы.
@export var caught_arc: float
@export var steal_cooldown: float
## Сколько здоровья отряду даёт банан из кармана большого монстра.
@export var banana_health: int
