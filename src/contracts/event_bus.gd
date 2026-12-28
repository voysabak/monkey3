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
## NONE означает повторное голосование.
signal vote_finished(winner: Types.Role)
signal upgrade_applied(role: Types.Role)
signal match_ended(victory: bool, reason: StringName)
