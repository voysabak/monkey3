class_name MatchBalance
extends Resource
## Правила матча. Значения лежат в data/match.tres.

@export var team_health: int
@export var time_limit: float
## Чем заняты охоты по порядку: swarm — гнездо мелких, boss — Охотник.
@export var stages: Array[StringName] = []
## Кто живёт в гнезде.
@export var swarm: Array[StringName] = []
## Сколько Тихонь приходит вместе с монстром каждой охоты.
@export var escorts: Array[int] = []
@export var reconnect_timeout: float
## Наибольшая поправка на задержку сети при проверке доджа.
@export var max_dodge_latency_grace: float
