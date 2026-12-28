class_name FlickerLight
extends OmniLight3D
## Лампа, которая иногда мигает.

## Где монстр: рядом с ним лампы дрожат.
static var threat: Vector3 = Vector3.INF
## 1 — свет погашен монстром.
static var blackout: float = 0.0

var base_energy: float = 1.0
var flicker: bool = false
var beam: SpotLight3D
var glass: StandardMaterial3D
var _beam_energy: float = 0.0
var _dark_until: float = 0.0
var _time: float = 0.0
var _tint: Color


func _ready() -> void:
	light_energy = base_energy
	_tint = light_color
	_beam_energy = beam.light_energy


func _process(delta: float) -> void:
	_time += delta
	var nervous: bool = global_position.distance_to(threat) < 7.5
	if (flicker or nervous) and _time > _dark_until + 0.25 and randf() < delta * (4.0 if nervous else 0.5):
		_dark_until = _time + randf_range(0.04, 0.22)
	# Вой гасит лампы: остаётся красная аварийная пульсация.
	var alarm: float = 0.10 + 0.09 * sin(_time * 5.0)
	var power: float = lerpf(0.12 if _time < _dark_until else 1.0, alarm, blackout)
	light_color = _tint.lerp(Color(1.0, 0.06, 0.03), blackout)
	beam.light_color = light_color
	glass.emission = light_color
	light_energy = base_energy * power
	beam.light_energy = _beam_energy * power
	glass.emission_energy_multiplier = 6.0 * power
