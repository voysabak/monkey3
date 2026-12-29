class_name WeaponBalance
extends Resource
## Числа одного смешного оружия. Значения лежат в data/weapons/.

@export var id: StringName
@export var title: String
## «Взять: стул».
@export var title_whom: String
## Прибавка к урону роли.
@export var damage: int
## Сколько ударов выдержит.
@export var uses: int
## Сметает всех перед собой, а не одного.
@export var sweeps: bool
@export var throw_damage: int
@export var throw_stun: float
## Больше нуля — разбивается и задевает всех вокруг.
@export var splash: float
## Чем становится, когда сломается.
@export var remains: StringName
## Сколько струй пены в запасе.
@export var foam: int
@export var foam_reach: float
@export var foam_stun: float
## На сколько секунд пена делает невидимку видимой.
@export var foam_reveal: float
