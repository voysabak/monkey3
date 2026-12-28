class_name MatchBalance
extends Resource
## Правила матча. Значения лежат в data/match.tres.

@export var team_health: int
@export var time_limit: float
@export var enemy_count: int
@export var reconnect_timeout: float
## Наибольшая поправка на задержку сети при проверке доджа.
@export var max_dodge_latency_grace: float
