class_name FlickerLight
extends OmniLight3D
## Лампа, которая иногда мигает.

var base_energy: float = 1.0
var flicker: bool = false
var beam: SpotLight3D
var glass: StandardMaterial3D
var _beam_energy: float = 0.0
var _dark_until: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	light_energy = base_energy
	_beam_energy = beam.light_energy


func _process(delta: float) -> void:
	if not flicker:
		return
	_time += delta
	if _time > _dark_until + 0.4 and randf() < delta * 0.5:
		_dark_until = _time + randf_range(0.05, 0.3)
	var power: float = 0.12 if _time < _dark_until else 1.0
	light_energy = base_energy * power
	beam.light_energy = _beam_energy * power
	glass.emission_energy_multiplier = 6.0 * power
