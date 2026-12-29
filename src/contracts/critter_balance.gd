class_name CritterBalance
extends Resource
## Числа мелкого монстра. Значения лежат в data/enemies/critters/.

@export var id: StringName
@export var title: String
@export var health: int
@export var damage: int
@export var speed: float
@export var acceleration: float
@export var windup: float
@export var bite_range: float
## Пауза после укуса: отбегает.
@export var pause: float
@export var sight: float
## Половина угла зрения, градусы.
@export var sight_arc: float
@export var forget_after: float
@export var unseen: bool
@export var quiet: bool
## На сколько секунд проявляется, когда его ударили или он укусил.
@export var reveal: float
