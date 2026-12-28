extends TestCase
## Намеренно падает: доказывает, что раннер замечает ошибки.


func test_must_fail() -> void:
	check(false, "ожидаемое падение")
