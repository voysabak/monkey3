extends Node
## Шина событий: сообщает о том, что уже произошло. Команд не отдаёт.
@warning_ignore_start("unused_signal")

signal phase_changed(from: Types.Phase, to: Types.Phase)
signal team_health_changed(current: int, maximum: int)
signal player_attacked(role: Types.Role, hit: bool)
signal player_dodged(role: Types.Role)
signal enemy_windup_started(enemy_id: int, target: Types.Role, duration: float)
signal enemy_attack_resolved(enemy_id: int, target: Types.Role, dodged: bool)
signal enemy_damaged(enemy_id: int, by: Types.Role, amount: int)
signal enemy_died(enemy_id: int, position: Vector3)
signal marker_placed(kind: Types.MarkerKind, position: Vector3, duration: float, cooldown: float)
signal marker_removed(kind: Types.MarkerKind)
signal gesture_shown(gesture: Types.Gesture)
## Приходит только двум участникам записки.
signal note_updated(note_id: int)
signal loot_spawned(loot_id: int, position: Vector3)
## Кто уже проголосовал, без самого выбора.
signal vote_updated(voted: Array[Types.Role])
signal vote_finished(winner: Types.Role)
signal upgrade_applied(role: Types.Role)
signal match_ended(victory: bool, reason: StringName)
signal enemy_critical(enemy_id: int, by: Types.Role)
signal enemy_enraged(enemy_id: int)
signal track_left(point: Vector3, direction: Vector3, age: float)
signal lure_thrown(point: Vector3, duration: float)
signal command_given(command: Types.Command)
## Появился монстр: пора создать ему вид и голос.
signal monster_spawned(monster: Monster)
signal critter_noticed(id: int)
signal critter_windup(id: int, target: Types.Role, seconds: float)
signal critter_bit(id: int, target: Types.Role, avoided: bool)
signal critter_hurt(id: int, by: Types.Role)
signal critter_died(id: int, kind: StringName, point: Vector3)
## Мелкие закончились, можно брать добычу.
signal swarm_cleared(point: Vector3)
## Немая залезла (up) или спрыгнула.
signal player_climbed(role: Types.Role, up: bool)
## Немая обокрала монстра: teeth — челюсть Чихуна, banana — банан Охотника.
signal monster_robbed(id: int, what: StringName)
signal trap_pulled(index: int, by: Types.Role)
signal trap_fired(index: int)
## Немая сорвала пластину с босса: трещина открыта. Потом пластина нарастает снова.
signal armor_torn(enemy_id: int)
signal armor_grown(enemy_id: int)
## Большому монстру обычный удар нипочём.
signal brute_shrugged(id: int)
signal weapon_taken(role: Types.Role, kind: StringName)
signal weapon_thrown(role: Types.Role, kind: StringName)
## Попадание или удар об пол (kind = floor).
signal weapon_struck(kind: StringName, point: Vector3)
signal weapon_broken(kind: StringName, point: Vector3)
signal foam_sprayed(role: Types.Role)
signal shout_given(shout: Types.Shout)
## Монстр набирает воздух перед атакой. Этот звук слышит только слепая.
signal enemy_inhaled(enemy_id: int, seconds: float)
## Звук, который слепая ощущает как направление. source: роль, «hunter», «lure».
signal noise_made(source: StringName, point: Vector3, loudness: float)
## Глухая-напарница указывает слепой точку вместе с репликой.
signal bot_pointed(point: Vector3)
signal ability_used(id: StringName, role: Types.Role, point: Vector3)
signal enemy_stunned(enemy_id: int, kind: StringName, seconds: float)
## Монстр погасил свет в лаборатории.
signal lights_out(seconds: float)
## Слепая вернула свет раньше срока.
signal lights_restored()
signal enemy_phase(enemy_id: int, phase: int)
## Тяжёлый удар об пол или стену: трясёт экран и раскидывает вещи.
signal impact(point: Vector3, power: float)
signal player_knocked(role: Types.Role, push: Vector3)
signal player_slimed(role: Types.Role, seconds: float)
signal echo_pulsed(origin: Vector3)
## Реплика глухой-напарницы: замена голосового чата в игре с ботами.
signal bot_spoke(role: Types.Role, text: String)


## Отключает слушателей прошлого матча. Вызывается перед созданием нового.
func reset() -> void:
	for item: Dictionary in (get_script() as GDScript).get_script_signal_list():
		var event := Signal(self, StringName(item["name"]))
		for connection: Dictionary in event.get_connections():
			event.disconnect(connection["callable"] as Callable)
