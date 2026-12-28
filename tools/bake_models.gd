extends Node
## Лепит все модели и сохраняет в assets/models. Запуск: tools/bake.sh [имя модели]

const FUR: Color = Color(0.47, 0.28, 0.155, 1.0)
const DARK: Color = Color(0.36, 0.2, 0.11, 1.0)
const SKIN: Color = Color(0.95, 0.74, 0.56, 0.0)
const PINK: Color = Color(0.83, 0.5, 0.4, 0.0)
const HIDE: Color = Color(0.5, 0.45, 0.43, 0.0)
const HAIR: Color = Color(0.13, 0.1, 0.09, 1.0)
const PUS: Color = Color(0.72, 0.66, 0.24, 0.0)
const PALE: Color = Color(0.72, 0.64, 0.58, 0.0)
const RAW: Color = Color(0.42, 0.07, 0.08, 0.0)
const BONE: Color = Color(0.8, 0.74, 0.58, 0.0)


func _ready() -> void:
	var recipes: Dictionary[String, Callable] = {
		"monkey_body": _monkey_body, "monkey_head": _monkey_head,
		"monkey_arm_l": _monkey_arm.bind(-1.0), "monkey_arm_r": _monkey_arm.bind(1.0), "monkey_leg": _monkey_leg,
		"view_arm_l": _view_arm.bind(-1.0), "view_arm_r": _view_arm.bind(1.0),
		"hunter_body": _hunter_body, "hunter_head": _hunter_head, "hunter_jaw": _hunter_jaw,
		"hunter_arm_l": _hunter_arm.bind(-1.0), "hunter_arm_r": _hunter_arm.bind(1.0), "hunter_leg": _hunter_leg,
		"banana": _banana,
	}
	var steps: Dictionary[String, float] = {
		"monkey_body": 0.024, "monkey_head": 0.018, "view_arm_l": 0.009, "view_arm_r": 0.009,
		"hunter_body": 0.03, "hunter_head": 0.018, "hunter_jaw": 0.018, "hunter_leg": 0.03, "hunter_arm_l": 0.028, "hunter_arm_r": 0.028,
	}
	for title: String in recipes:
		if not OS.get_cmdline_user_args().is_empty() and title not in OS.get_cmdline_user_args():
			continue
		var sculptor := Sculptor.new()
		recipes[title].call(sculptor)
		var mesh: ArrayMesh = sculptor.build(steps.get(title, 0.014))
		var error: Error = ResourceSaver.save(mesh, "res://assets/models/%s.res" % title, ResourceSaver.FLAG_COMPRESS)
		print("%s: %d вершин, %s" % [title, mesh.surface_get_array_len(0), error_string(error)])
	get_tree().quit()


func _monkey_body(s: Sculptor) -> void:
	s.ball(Vector3(0, 0.7, 0.02), Vector3(0.28, 0.27, 0.25), FUR)
	s.ball(Vector3(0, 0.94, 0.02), Vector3(0.21, 0.19, 0.18), FUR, 0.14)
	s.ball(Vector3(0, 0.52, 0.03), Vector3(0.23, 0.13, 0.21), FUR, 0.1)
	s.ball(Vector3(0, 0.72, -0.12), Vector3(0.19, 0.2, 0.16), SKIN, 0.04)
	for side: float in [-1.0, 1.0]:
		s.ball(Vector3(side * 0.2, 1.03, 0.02), Vector3(0.1, 0.09, 0.09), FUR, 0.08)
	var last := Vector3(0, 0.52, 0.2)
	for index: int in range(1, 15):
		# Хвост закручен в завиток.
		var curl: float = maxf(0.0, index - 6.0) * 0.62
		var next: Vector3 = last + Vector3(sin(index * 0.5) * 0.02, sin(0.5 + index * 0.13 + curl) * 0.075, cos(0.5 + index * 0.13 + curl) * 0.075)
		s.limb(last, next, 0.044 - index * 0.0012, 0.043 - index * 0.0012, FUR if index < 12 else SKIN, 0.02)
		last = next


## Начало координат — основание черепа. Большие глаза, щёки и маленький нос.
func _monkey_head(s: Sculptor) -> void:
	s.ball(Vector3(0, 0.19, 0.02), Vector3(0.29, 0.26, 0.26), FUR)
	for tuft: int in 4:
		s.limb(Vector3(tuft * 0.03 - 0.045, 0.42, -0.02), Vector3(tuft * 0.055 - 0.07, 0.53 - absf(tuft - 1.4) * 0.02, -0.07), 0.035, 0.012, FUR, 0.04)
	for side: float in [-1.0, 1.0]:
		s.ball(Vector3(side * 0.105, 0.2, -0.165), Vector3(0.135, 0.135, 0.09), SKIN, 0.05)
		s.ball(Vector3(side * 0.34, 0.21, 0.03), Vector3(0.12, 0.13, 0.05), FUR * Color(1, 1, 1, 0.4), 0.03)
		s.ball(Vector3(side * 0.345, 0.21, -0.005), Vector3(0.085, 0.095, 0.035), PINK, 0.015)
		s.ball(Vector3(side * 0.17, 0.095, -0.205), Vector3(0.055, 0.042, 0.04), Color(0.95, 0.5, 0.45, 0), 0.04)
	s.ball(Vector3(0, 0.075, -0.2), Vector3(0.145, 0.095, 0.115), SKIN, 0.06)
	s.ball(Vector3(0, 0.125, -0.305), Vector3(0.034, 0.024, 0.024), Color(0.62, 0.28, 0.22, 0), 0.012)
	# Улыбка.
	for side: float in [-1.0, 1.0]:
		s.limb(Vector3(0, 0.042, -0.312), Vector3(side * 0.05, 0.05, -0.302), 0.009, 0.009, PINK.darkened(0.45), 0.01)
		s.limb(Vector3(side * 0.05, 0.05, -0.302), Vector3(side * 0.08, 0.078, -0.282), 0.009, 0.007, PINK.darkened(0.45), 0.01)


func _hand(s: Sculptor, wrist: Vector3, side: float, down: Vector3, front: Vector3, size: float, curl: float) -> void:
	var across: Vector3 = down.cross(front) * side
	s.ball(wrist + down * 0.05 * size, Vector3(0.042, 0.055, 0.042) * size, SKIN, 0.03 * size)
	for finger: int in 4:
		var root: Vector3 = wrist + down * 0.075 * size + across * (finger - 1.5) * 0.024 * size
		var length: float = (0.05 - absf(finger - 1.3) * 0.006) * size
		var knuckle: Vector3 = root + (down + front * curl * 0.4).normalized() * length
		var tip: Vector3 = knuckle + (down * 0.6 + front * curl).normalized() * length * 0.8
		s.limb(root, knuckle, 0.0145 * size, 0.0135 * size, SKIN, 0.01 * size)
		s.limb(knuckle, tip, 0.0135 * size, 0.0115 * size, PINK, 0.006 * size)
	var thumb: Vector3 = wrist + down * 0.03 * size - across * 0.035 * size
	var bend: Vector3 = thumb + (down * 0.7 - across * 0.8 + front * 0.5).normalized() * 0.04 * size
	s.limb(thumb, bend, 0.017 * size, 0.0145 * size, SKIN, 0.015 * size)
	s.limb(bend, bend + (down + front * 0.6).normalized() * 0.035 * size, 0.0145 * size, 0.012 * size, PINK, 0.006 * size)


func _monkey_arm(s: Sculptor, side: float) -> void:
	var elbow := Vector3(side * 0.03, -0.27, 0.03)
	var wrist := Vector3(side * 0.02, -0.5, -0.03)
	s.limb(Vector3.ZERO, elbow, 0.085, 0.062, FUR, 0.04)
	s.limb(elbow, wrist, 0.066, 0.047, FUR, 0.04)
	_hand(s, wrist, side, Vector3.DOWN, Vector3.FORWARD, 1.45, 0.5)


func _monkey_leg(s: Sculptor) -> void:
	s.limb(Vector3.ZERO, Vector3(0, -0.22, -0.03), 0.105, 0.078, FUR, 0.04)
	s.limb(Vector3(0, -0.22, -0.03), Vector3(0, -0.42, 0.02), 0.074, 0.052, DARK, 0.04)
	s.ball(Vector3(0, -0.455, -0.05), Vector3(0.062, 0.038, 0.12), SKIN, 0.03)
	for toe: int in 4:
		s.limb(Vector3((toe - 1.5) * 0.029, -0.462, -0.13), Vector3((toe - 1.5) * 0.034, -0.468, -0.195), 0.019, 0.016, PINK, 0.01)


## Рука перед камерой: предплечье уходит назад, ладонь вперёд.
func _view_arm(s: Sculptor, side: float) -> void:
	s.limb(Vector3(side * 0.02, -0.03, 0.42), Vector3(0, 0, 0.06), 0.068, 0.043, FUR, 0.03)
	s.limb(Vector3(0, 0, 0.06), Vector3(0, 0, 0.0), 0.04, 0.034, SKIN, 0.03)
	_hand(s, Vector3(0, 0, 0.0), side, Vector3.FORWARD, Vector3.DOWN, 1.15, 0.45)


func _hunter_body(s: Sculptor) -> void:
	s.ball(Vector3(0, 1.02, 0.12), Vector3(0.3, 0.27, 0.24), HIDE)
	s.ball(Vector3(0, 1.6, 0.12), Vector3(0.52, 0.45, 0.37), HIDE, 0.22)
	s.ball(Vector3(0, 1.98, 0.26), Vector3(0.44, 0.27, 0.34), HAIR, 0.2)
	s.ball(Vector3(0, 1.62, 0.36), Vector3(0.3, 0.42, 0.18), HAIR, 0.15)
	s.ball(Vector3(0, 1.2, -0.08), Vector3(0.24, 0.32, 0.17), PALE, 0.1)
	for side: float in [-1.0, 1.0]:
		s.ball(Vector3(side * 0.58, 1.95, 0.06), Vector3(0.23, 0.21, 0.23), HAIR if side > 0.0 else HIDE, 0.13)
		s.limb(Vector3(side * 0.05, 1.86, -0.22), Vector3(side * 0.5, 2.0, -0.08), 0.04, 0.035, PALE, 0.03)
		for rib: int in 6:
			var height: float = 1.76 - rib * 0.1
			var reach: float = 0.44 - rib * 0.025
			s.limb(Vector3(side * 0.05, height - 0.05, -0.255 + rib * 0.012), Vector3(side * reach * 0.7, height, -0.235 + rib * 0.012), 0.028, 0.03, PALE, 0.022)
			s.limb(Vector3(side * reach * 0.7, height, -0.235 + rib * 0.012), Vector3(side * reach, height + 0.05, -0.06), 0.03, 0.022, PALE, 0.022)
	for index: int in 9:
		var up: float = 0.98 + index * 0.135
		var back: float = 0.38 + sin(index * 0.42) * 0.19
		s.limb(Vector3(0, up, back - 0.08), Vector3(0, up + 0.09, back + 0.17), 0.07, 0.014, BONE, 0.035)
	# Гнойники.
	for index: int in 16:
		var angle: float = index * 2.4
		var spot := Vector3(cos(angle) * 0.47, 1.35 + fposmod(index * 0.137, 0.6), 0.1 + sin(angle) * 0.3)
		s.ball(spot, Vector3.ONE * (0.035 + fposmod(index * 0.017, 0.04)), PUS, 0.025)
	# Рваный бок и вторая пасть на животе.
	s.carve(Vector3(0.34, 1.52, -0.24), Vector3(0.12, 0.17, 0.11), RAW, 0.03)
	s.carve(Vector3(0, 1.17, -0.27), Vector3(0.085, 0.27, 0.13), RAW.darkened(0.5), 0.03)


## Начало координат — основание шеи, морда смотрит в -Z. Вытянутый череп с пустыми глазницами.
func _hunter_head(s: Sculptor) -> void:
	# Голый череп, обтянутый кожей: высокий лоб, впалые виски и щёки, короткая морда.
	s.ball(Vector3(0, 0.3, 0.04), Vector3(0.25, 0.29, 0.29), PALE)
	s.ball(Vector3(0.09, 0.47, 0.08), Vector3(0.17, 0.15, 0.2), PALE, 0.08)
	s.ball(Vector3(0, 0.05, 0.16), Vector3(0.2, 0.24, 0.22), HIDE, 0.12)
	s.ball(Vector3(-0.05, 0.42, 0.22), Vector3(0.2, 0.16, 0.18), HAIR, 0.08)
	s.ball(Vector3(0, 0.06, -0.2), Vector3(0.15, 0.13, 0.15), PALE, 0.07)
	for side: float in [-1.0, 1.0]:
		s.limb(Vector3(side * 0.25, 0.14, -0.02), Vector3(side * 0.13, 0.1, -0.27), 0.04, 0.036, PALE, 0.035)
		s.limb(Vector3(side * 0.23, 0.36, -0.14), Vector3(side * 0.02, 0.27, -0.27), 0.034, 0.04, PALE, 0.03)
		s.limb(Vector3(side * 0.22, -0.02, -0.02), Vector3(side * 0.14, -0.035, -0.25), 0.03, 0.03, RAW, 0.025)
		s.limb(Vector3(side * 0.14, -0.035, -0.25), Vector3(0, -0.035, -0.34), 0.03, 0.03, RAW, 0.025)
		s.ball(Vector3(side * 0.27, 0.22, 0.09), Vector3(0.07, 0.12, 0.03), HIDE.darkened(0.2), 0.03)
		# Вздутые жилы на лбу.
		s.limb(Vector3(side * 0.05, 0.36, -0.235), Vector3(side * 0.13, 0.54, -0.1), 0.012, 0.016, RAW, 0.02)
	var hole := Color(0.03, 0.01, 0.012, 0)
	for side: float in [-1.0, 1.0]:
		s.carve(Vector3(side * 0.115, 0.215, -0.27), Vector3(0.088, 0.085, 0.13), hole, 0.025)
		s.carve(Vector3(side * 0.028, 0.115, -0.35), Vector3(0.022, 0.05, 0.07), hole, 0.012)
		s.carve(Vector3(side * 0.22, 0.05, -0.17), Vector3(0.05, 0.055, 0.09), RAW.darkened(0.4), 0.03)
	s.carve(Vector3(0.03, 0.41, -0.26), Vector3(0.05, 0.036, 0.08), hole, 0.018)
	s.carve(Vector3(0.2, 0.43, -0.14), Vector3(0.042, 0.042, 0.08), hole, 0.018)
	s.carve(Vector3(-0.2, 0.4, -0.13), Vector3(0.04, 0.04, 0.08), hole, 0.018)


func _hunter_jaw(s: Sculptor) -> void:
	for side: float in [-1.0, 1.0]:
		s.limb(Vector3(side * 0.21, 0.06, 0.08), Vector3(side * 0.16, -0.12, -0.17), 0.045, 0.042, PALE, 0.04)
		s.limb(Vector3(side * 0.16, -0.12, -0.17), Vector3(0, -0.14, -0.31), 0.042, 0.05, PALE, 0.04)
		s.limb(Vector3(side * 0.15, -0.075, -0.17), Vector3(0, -0.085, -0.28), 0.026, 0.026, RAW, 0.02)
		# Щёки порваны и держатся на жилах.
		for strand: int in 3:
			s.limb(Vector3(side * 0.21, 0.13, 0.0 - strand * 0.05), Vector3(side * 0.18, -0.08, -0.04 - strand * 0.05), 0.012, 0.014, RAW, 0.02)
	s.ball(Vector3(0, -0.13, -0.08), Vector3(0.14, 0.035, 0.18), RAW.darkened(0.6), 0.03)
	s.limb(Vector3(0, -0.09, 0.02), Vector3(0.03, -0.07, -0.22), 0.045, 0.025, Color(0.4, 0.08, 0.12, 0), 0.02)


func _hunter_arm(s: Sculptor, side: float) -> void:
	var elbow := Vector3(side * 0.16, -0.72, 0.12)
	var wrist := Vector3(side * 0.12, -1.38, -0.12)
	s.limb(Vector3.ZERO, elbow, 0.17, 0.09, HIDE, 0.08)
	s.ball(Vector3(side * 0.1, -0.36, 0.0), Vector3(0.14, 0.24, 0.13), HIDE, 0.1)
	s.ball(elbow, Vector3(0.1, 0.1, 0.1), PALE.lerp(HIDE, 0.5), 0.06)
	s.limb(elbow, wrist, 0.115, 0.065, HIDE.darkened(0.1), 0.07)
	s.ball(wrist + Vector3(0, -0.09, -0.02), Vector3(0.1, 0.12, 0.075), PALE.lerp(HIDE, 0.4), 0.06)
	for finger: int in 4:
		var root: Vector3 = wrist + Vector3((finger - 1.5) * 0.06, -0.15, -0.03)
		var knuckle: Vector3 = root + Vector3((finger - 1.5) * 0.035, -0.16, -0.05)
		var tip: Vector3 = knuckle + Vector3(0, -0.13, -0.07)
		s.limb(root, knuckle, 0.036, 0.032, PALE.lerp(HIDE, 0.5), 0.02)
		s.limb(knuckle, tip, 0.034, 0.028, PALE.lerp(RAW, 0.3), 0.01)
		s.limb(tip, tip + Vector3(0, -0.12, -0.11), 0.028, 0.012, BONE, 0.008)


func _hunter_leg(s: Sculptor) -> void:
	s.limb(Vector3.ZERO, Vector3(0, -0.4, -0.16), 0.2, 0.12, HIDE, 0.08)
	s.limb(Vector3(0, -0.4, -0.16), Vector3(0, -0.76, 0.06), 0.115, 0.075, HIDE.darkened(0.1), 0.08)
	s.ball(Vector3(0, -0.88, -0.03), Vector3(0.13, 0.065, 0.2), PALE.lerp(HIDE, 0.5), 0.08)
	for toe: int in 3:
		s.limb(Vector3((toe - 1) * 0.09, -0.89, -0.18), Vector3((toe - 1) * 0.12, -0.92, -0.34), 0.045, 0.015, BONE, 0.03)


func _banana(s: Sculptor) -> void:
	var yellow := Color(1.0, 0.8, 0.12, 0)
	var last := Vector3(-0.1, -0.32, 0)
	for index: int in range(1, 9):
		var angle: float = lerpf(-1.05, 1.05, index / 8.0)
		var next := Vector3(cos(angle) * 0.38 - 0.28, sin(angle) * 0.38, 0)
		var thick: float = 0.085 * sin(PI * (0.18 + 0.64 * index / 8.0))
		s.limb(last, next, thick, thick, yellow, 0.03)
		last = next
	s.limb(last, last + Vector3(-0.05, 0.1, 0), 0.032, 0.026, Color(0.45, 0.35, 0.08, 0), 0.03)
	s.ball(Vector3(-0.11, -0.34, 0), Vector3(0.035, 0.035, 0.035), Color(0.2, 0.13, 0.05, 0), 0.02)
