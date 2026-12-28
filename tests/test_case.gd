class_name TestCase
extends RefCounted
## Основа модульных тестов: методы test_* запускает tests/run.gd.

var failures: Array[String] = []
var checks: int = 0


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func check_equal(actual: Variant, expected: Variant, message: String) -> void:
	checks += 1
	var same: bool = false
	if actual is float and expected is float:
		same = is_equal_approx(actual as float, expected as float)
	else:
		same = typeof(actual) == typeof(expected) and actual == expected
	if not same:
		failures.append("%s: ожидалось %s, получено %s" % [message, expected, actual])
