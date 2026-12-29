extends TestCase
## Числа из data/ совпадают с GDD.md, раздел 5 и ответом Q-01.


func _role(file: String) -> RoleBalance:
	return load("res://data/roles/%s.tres" % file) as RoleBalance


func test_combat_numbers() -> void:
	check_equal(_role("blind").attack_damage, 100, "урон слепой")
	for file: String in ["mute", "deaf"]:
		check_equal(_role(file).attack_damage, 20, "урон " + file)
		check_equal(_role(file).dodge_window, 0.2, "додж " + file)
	check_equal(_role("blind").dodge_window, 0.4, "додж слепой")
	for file: String in ["mute", "deaf", "blind"]:
		check_equal(_role(file).dodge_cooldown, 3.0, "КД доджа " + file)
		check_equal(_role(file).attack_range, 2.9, "дистанция " + file)
		check_equal(_role(file).attack_cooldown, 1.0, "КД удара " + file)


func test_role_ids() -> void:
	check_equal(int(_role("mute").role), int(Types.Role.MUTE), "немая")
	check_equal(int(_role("deaf").role), int(Types.Role.DEAF), "глухая")
	check_equal(int(_role("blind").role), int(Types.Role.BLIND), "слепая")


func test_markers_and_echo() -> void:
	check_equal(_role("mute").marker_duration, 4.0, "зелёная метка")
	check_equal(_role("mute").marker_cooldown, 15.0, "КД зелёной")
	check_equal(_role("deaf").marker_duration, 3.0, "красная метка")
	check_equal(_role("deaf").marker_cooldown, 12.0, "КД красной")
	check_equal(_role("blind").marker_duration, 0.0, "слепая без метки")
	check_equal(_role("blind").echo_cooldown, 4.0, "КД эха")
	check_equal(_role("blind").echo_duration, 1.6, "длительность эха")
	check_equal(_role("blind").echo_radius, 12.0, "радиус эха")


func test_upgrades() -> void:
	var expected: Dictionary[String, Array] = {
		"mute": [&"marker_cooldown", -2.0, 9.0],
		"deaf": [&"marker_duration", 1.0, 6.0],
		"blind": [&"attack_damage", 20.0, 0.0],
	}
	for file: String in expected:
		var data: RoleBalance = _role(file)
		check(data.upgrade_stat in data, "существует параметр улучшения " + file)
		check_equal(data.upgrade_stat, expected[file][0], "параметр " + file)
		check_equal(data.upgrade_step, expected[file][1], "шаг " + file)
		check_equal(data.upgrade_limit, expected[file][2], "предел " + file)


func test_enemy_and_match() -> void:
	var hunter: EnemyBalance = load("res://data/enemies/hunter.tres") as EnemyBalance
	check_equal(hunter.max_health, 1600, "HP охотника")
	check_equal(hunter.attack_damage, 1, "урон охотника")
	check_equal(hunter.windup_duration, 1.2, "замах")
	check_equal(hunter.attack_pause, 0.4, "пауза атак")
	check_equal(hunter.tell_seconds, 2.0, "вдох перед атакой")
	var rules: MatchBalance = load("res://data/match.tres") as MatchBalance
	check_equal(rules.team_health, 9, "здоровье отряда")
	check_equal(rules.time_limit, 600.0, "лимит матча")
	check_equal(rules.stages.size(), 3, "число охот")
	check_equal(rules.stages[0], &"swarm", "сначала гнездо")
	check(rules.swarm.has(&"whisper"), "в гнезде есть невидимка")
	for kind: StringName in [&"sneezer", &"whisper"]:
		check_equal(Critter.balance(kind).health, 40, "две лапы или одна бита: %s" % kind)
	check_equal(rules.reconnect_timeout, 120.0, "ожидание игрока")
	check_equal(rules.max_dodge_latency_grace, 0.15, "поправка на задержку")
