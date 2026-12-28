class_name SoundBank
extends RefCounted
## Все звуки создаются программно при запуске: файлов со звуком в проекте нет.

const RATE: int = 22050

static var _cache: Dictionary[StringName, AudioStreamWAV] = {}


static func sound(id: StringName) -> AudioStreamWAV:
	if not _cache.has(id):
		_cache[id] = _make(id)
	return _cache[id]


static func _make(id: StringName) -> AudioStreamWAV:
	match id:
		&"step":
			return _render(0.09, func(t: float, n: float) -> float: return (sin(TAU * 95.0 * t) * 0.7 + n * 0.25) * exp(-t * 55.0))
		&"stomp":
			return _render(0.28, func(t: float, n: float) -> float: return (sin(TAU * (62.0 - t * 90.0) * t) + n * 0.25) * exp(-t * 16.0))
		&"growl":
			return _render(2.0, func(t: float, n: float) -> float: return _voice(t, 48.0 + sin(TAU * t) * 6.0, n) * (0.55 + 0.45 * sin(TAU * 2.0 * t)) * 0.7, true)
		&"windup":
			return _render(1.2, func(t: float, n: float) -> float: return _voice(t, 70.0 + 95.0 * t * t, n) * minf(1.0, t * 2.0 + 0.2))
		&"slam":
			return _render(0.5, func(t: float, n: float) -> float: return (sin(TAU * 50.0 * t) * 1.2 + n * 0.8) * exp(-t * 11.0))
		&"swing":
			return _render(0.22, func(t: float, n: float) -> float: return n * sin(PI * t / 0.22) * 0.45)
		&"dodge":
			return _render(0.3, func(t: float, n: float) -> float: return (n * 0.3 + sin(TAU * (260.0 + 900.0 * t) * t) * 0.35) * sin(PI * t / 0.3))
		&"hit":
			return _render(0.25, func(t: float, n: float) -> float: return (sin(TAU * 150.0 * t) + n * 0.9) * exp(-t * 20.0))
		&"heavy_hit":
			return _render(0.45, func(t: float, n: float) -> float: return (sin(TAU * (120.0 - 110.0 * t) * t) * 1.3 + n) * exp(-t * 11.0))
		&"hurt":
			return _render(0.45, func(t: float, n: float) -> float: return _voice(t, 620.0 - 500.0 * t + sin(t * 70.0) * 60.0, n) * exp(-t * 5.0) * 0.8)
		&"death":
			return _render(1.8, func(t: float, n: float) -> float: return _voice(t, maxf(24.0, 130.0 - 62.0 * t), n) * (1.0 - t / 1.8))
		&"echo":
			return _render(0.8, func(t: float, _n: float) -> float: return sin(TAU * 1250.0 * t) * exp(-t * 7.0) * 0.4 + sin(TAU * 1250.0 * t) * exp(-absf(t - 0.28) * 14.0) * 0.1)
		&"route":
			return _render(0.35, func(t: float, _n: float) -> float: return sin(TAU * (660.0 if t < 0.12 else 880.0) * t) * exp(-fmod(t, 0.12) * 9.0) * 0.45)
		&"combat":
			return _render(0.2, func(t: float, _n: float) -> float: return signf(sin(TAU * 330.0 * t)) * exp(-t * 16.0) * 0.35)
		&"loot":
			return _render(1.5, func(t: float, _n: float) -> float: return (sin(TAU * 523.0 * t) + sin(TAU * 784.0 * t)) * (0.5 + 0.5 * sin(TAU * 2.0 * t / 1.5 * 3.0)) * 0.16, true)
		&"upgrade":
			return _render(0.9, func(t: float, _n: float) -> float: return sin(TAU * [523.0, 659.0, 784.0, 1047.0][mini(3, int(t / 0.13))] * t) * exp(-maxf(0.0, t - 0.4) * 6.0) * 0.4)
		&"chatter":
			return _render(0.28, func(t: float, n: float) -> float: return _voice(t, 340.0 + 170.0 * signf(sin(TAU * 7.0 * t)), n * 0.3) * sin(PI * t / 0.28) * 0.5)
		&"cymbal":
			return _render(0.22, func(t: float, n: float) -> float: return (n + sin(TAU * 1870.0 * t) * 0.3 + sin(TAU * 2630.0 * t) * 0.25) * exp(-t * 17.0) * 0.8)
		&"critical":
			return _render(0.5, func(t: float, n: float) -> float: return (signf(sin(TAU * (240.0 - 260.0 * t) * t)) * 0.5 + n) * exp(-t * 8.0))
		&"note":
			return _render(0.3, func(t: float, n: float) -> float: return n * (0.3 + 0.7 * absf(sin(t * 60.0))) * exp(-t * 9.0) * 0.4)
		&"ambience":
			return _render(6.0, func(t: float, n: float) -> float: return (sin(TAU * 41.0 * t) * 0.3 + sin(TAU * 61.5 * t) * 0.18) * (0.7 + 0.3 * sin(TAU * t / 6.0)) + n * 0.015, true)
	push_error("Нет звука %s" % id)
	return AudioStreamWAV.new()


## Хриплый голос: несколько гармоник и шум.
static func _voice(t: float, pitch: float, noise: float) -> float:
	var phase: float = TAU * pitch * t
	return sin(phase) * 0.45 + sin(phase * 2.03) * 0.3 + sin(phase * 3.1) * 0.18 + noise * 0.2


static func _render(seconds: float, formula: Callable, loop: bool = false) -> AudioStreamWAV:
	var count: int = int(seconds * RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var smooth: float = 0.0
	for index: int in count:
		smooth = lerpf(smooth, random.randf_range(-1.0, 1.0), 0.45)
		var value: float = formula.call(float(index) / RATE, smooth)
		bytes.encode_s16(index * 2, int(clampf(value * 0.8, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count
	return stream
