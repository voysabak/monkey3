class_name FlickerLight
extends OmniLight3D
## Лампа, которая иногда мигает.

var base_energy: float = 1.0
var flicker: bool = false
var _dark_until: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	light_energy = base_energy


func _process(delta: float) -> void:
	if not flicker:
		return
	_time += delta
	if _time > _dark_until + 0.4 and randf() < delta * 0.5:
		_dark_until = _time + randf_range(0.05, 0.3)
	light_energy = base_energy * (0.15 if _time < _dark_until else 1.0)
