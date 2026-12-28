class_name RoleStats
extends RefCounted
## Числа ролей с учётом улучшений текущего забега.

const FILES: Dictionary[Types.Role, String] = {
	Types.Role.MUTE: "res://data/roles/mute.tres",
	Types.Role.DEAF: "res://data/roles/deaf.tres",
	Types.Role.BLIND: "res://data/roles/blind.tres",
}

var _base: Dictionary[Types.Role, RoleBalance] = {}
var _levels: Dictionary[Types.Role, int] = {}


func _init() -> void:
	for role: Types.Role in FILES:
		_base[role] = load(FILES[role]) as RoleBalance
		_levels[role] = 0


func get_value(role: Types.Role, stat: StringName) -> float:
	return _value_at(role, stat, _levels[role])


func get_level(role: Types.Role) -> int:
	return _levels[role]


func apply_upgrade(role: Types.Role) -> void:
	_levels[role] += 1
	EventBus.upgrade_applied.emit(role)


func describe_upgrade(role: Types.Role) -> String:
	var stat: StringName = _base[role].upgrade_stat
	var before: float = get_value(role, stat)
	var after: float = _value_at(role, stat, _levels[role] + 1)
	if is_equal_approx(before, after):
		return "Уже на пределе"
	match stat:
		&"marker_cooldown":
			return "Перезарядка зелёной метки\n%d с → %d с" % [before, after]
		&"marker_duration":
			return "Красная метка держится\n%d с → %d с" % [before, after]
		_:
			return "Урон удара\n%d → %d" % [before, after]


func _value_at(role: Types.Role, stat: StringName, level: int) -> float:
	var data: RoleBalance = _base[role]
	var value: float = data.get(stat)
	if stat != data.upgrade_stat:
		return value
	value += data.upgrade_step * level
	if data.upgrade_limit > 0.0:
		value = maxf(value, data.upgrade_limit) if data.upgrade_step < 0.0 else minf(value, data.upgrade_limit)
	return value
