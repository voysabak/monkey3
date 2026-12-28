class_name GameSettings
extends RefCounted
## Настройки игрока между запусками.

const PATH: String = "user://settings.cfg"

static var mouse_sensitivity: float = 1.0
static var volume: float = 0.8
## Выключите на слабой видеокарте: меньше меха, нет лучей и отражений.
static var high_graphics: bool = true
## Роли, для которых подсказка уже показана в этом запуске.
static var briefed: Array[Types.Role] = []


static func load_file() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) == OK:
		mouse_sensitivity = file.get_value("input", "mouse", 1.0)
		volume = file.get_value("audio", "volume", 0.8)


static func save_file() -> void:
	var file := ConfigFile.new()
	file.set_value("input", "mouse", mouse_sensitivity)
	file.set_value("audio", "volume", volume)
	file.save(PATH)
