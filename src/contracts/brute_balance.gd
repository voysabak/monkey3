class_name BruteBalance
extends Resource
## Числа большого монстра. Значения лежат в data/enemies/caretaker.tres.

@export var title: String
@export var health: int
@export var damage: int
## Доля обычного удара, которая до него доходит.
@export var hide_factor: float
## Во столько раз больнее бить замороженного.
@export var frozen_factor: float
@export var patrol_speed: float
@export var chase_speed: float
@export var acceleration: float
@export var sight: float
## Половина угла зрения, градусы.
@export var sight_arc: float
@export var windup: float
@export var strike_range: float
@export var knock: float
@export var lift: float
@export var pause: float
@export var forget_after: float
## Сколько осматривается, потеряв цель.
@export var search_seconds: float
## Сколько надевает найденный бейдж.
@export var badge_seconds: float
@export var stun_immunity: float
