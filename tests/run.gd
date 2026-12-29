extends Node
## Запускает все tests/unit/**/test_*.gd. Код выхода 1 при любой ошибке.
## --selftest запускает заведомо сломанный тест; --part=2/4 — только вторую четверть методов.


func _ready() -> void:
	# Дерево ещё занято созданием этой сцены; миры тестов добавляются со следующего кадра.
	await get_tree().process_frame
	var root: String = "res://tests/unit"
	if "--selftest" in OS.get_cmdline_user_args():
		root = "res://tests/selftest"
	var files: Array[String] = _find(root)
	var failed: int = 0
	var total: int = 0
	var part: int = 0
	var parts: int = 1
	var order: int = 0
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			part = int(argument.trim_prefix("--part=").get_slice("/", 0)) - 1
			parts = int(argument.get_slice("/", 1))
	for path: String in files:
		var script: GDScript = load(path) as GDScript
		if script == null or not script.can_instantiate():
			printerr("FAIL %s: скрипт не загружается" % path)
			failed += 1
			continue
		for method: Dictionary in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_"):
				continue
			order += 1
			if (order - 1) % parts != part:
				continue
			total += 1
			var case: TestCase = script.new() as TestCase
			await case.call(method_name)
			if case.checks == 0:
				case.failures.append("нет ни одной проверки (или тест прервался)")
			if case.failures.is_empty():
				print("ok   %s:%s" % [path.get_file(), method_name])
			else:
				failed += 1
				for message: String in case.failures:
					printerr("FAIL %s:%s — %s" % [path.get_file(), method_name, message])
	print("RESULT total=%d failed=%d" % [total, failed])
	get_tree().quit(1 if failed > 0 or total == 0 else 0)


func _find(dir_path: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(dir_path):
		if file.begins_with("test_") and file.ends_with(".gd"):
			found.append(dir_path.path_join(file))
	for dir: String in DirAccess.get_directories_at(dir_path):
		found.append_array(_find(dir_path.path_join(dir)))
	return found
