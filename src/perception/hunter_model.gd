class_name HunterModel
extends Node3D
## Охотник: сутулая туша с длинными руками, лишними глазами и слишком широкой улыбкой.

var _hunter: Hunter
## Торчит из заднего кармана, пока не украли.
var _banana: Node3D = Node3D.new()
var _plate: Node3D = Node3D.new()
var _root: Node3D = Node3D.new()
var _body: Node3D = Node3D.new()
var _lean: Vector3 = Vector3.ZERO
var _last_velocity: Vector3 = Vector3.ZERO
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _eyes: Array[MeshInstance3D] = []
var _head: Node3D = Node3D.new()
var _jaw: Node3D = Node3D.new()
var _belly: Array[Node3D] = []
var _small_arms: Array[Node3D] = []
var _twitch: Vector3 = Vector3.ZERO
var _next_twitch: float = 0.0
var _time: float = 0.0
## Трещины по сторонам; видна одна и только глухой.
var _cracks: Dictionary[Types.Side, Node3D] = {}
var _glow: OmniLight3D = OmniLight3D.new()
var _walk: float = 0.0
var _flinch: float = 0.0
var _slam: float = 0.0
var _death: float = 0.0


static func create(hunter: Hunter) -> HunterModel:
	var model := HunterModel.new()
	model._hunter = hunter
	model._build()
	Shapes.set_layer(model, Types.LAYER_ACTORS)
	model._build_cracks()
	EventBus.enemy_damaged.connect(model._on_damaged)
	EventBus.monster_robbed.connect(model._on_robbed)
	EventBus.enemy_attack_resolved.connect(model._on_attack)
	return model


## Костяной панцирь на спине: по нему видно, цела ли броня.
func _build_plate() -> void:
	_body.add_child(_plate)
	var bone: Material = Surfaces.of("rust", 0.9, Color(0.75, 0.72, 0.68))
	for row: int in 4:
		for side: float in [-1.0, 1.0]:
			var scale_part: MeshInstance3D = Shapes.ball(_plate, Vector3(0.52 - row * 0.05, 0.34, 0.14), Vector3(side * 0.2, 1.98 - row * 0.22, 0.6 - absf(row - 1.0) * 0.05), Color.WHITE)
			scale_part.material_override = bone
			scale_part.rotation = Vector3(-0.35, side * 0.4, side * 0.12)
	for index: int in 6:
		var rivet: MeshInstance3D = Shapes.ball(_plate, Vector3.ONE * 0.06, Vector3((index % 2 - 0.5) * 0.66, 1.95 - floori(index / 2.0) * 0.24, 0.62), Color(0.9, 0.7, 0.3))
		rivet.rotation.z = index


func _on_robbed(id: int, _what: StringName) -> void:
	if id == _hunter.id:
		_banana.visible = false


func _on_damaged(id: int, _by: Types.Role, _amount: int) -> void:
	if id == _hunter.id:
		_flinch = 1.0


func _on_attack(id: int, _target: Types.Role, _avoided: bool) -> void:
	if id == _hunter.id:
		_slam = 1.0


func _build() -> void:
	add_child(_root)
	_root.scale = Vector3.ONE * 1.22
	_root.add_child(_body)
	var hide: StandardMaterial3D = Surfaces.skin(0.95, 0.12, 0.6, true)
	Surfaces.model(_body, "hunter_body", hide)
	Surfaces.fur(_body, "hunter_body", 0.13, 90.0)
	_head.position = Vector3(0, 2.08, -0.3)
	_body.add_child(_head)
	Surfaces.model(_head, "hunter_head", hide)
	Surfaces.fur(_head, "hunter_head", 0.1, 90.0)
	_jaw.position = Vector3(0, -0.1, 0.0)
	_head.add_child(_jaw)
	Surfaces.model(_jaw, "hunter_jaw", hide)
	for index: int in 21:
		var along: float = (index - 10) / 10.0
		var size: float = 0.05 + 0.1 * absf(sin(index * 2.3))
		var depth: float = lerpf(-0.345, -0.08, along * along)
		var width: float = 0.19 * signf(along) * sqrt(absf(along))
		_tooth(_head, Vector3(width, -0.05 - size * 0.42, depth), size, PI + sin(index * 5.1) * 0.25)
		_tooth(_jaw, Vector3(width * 0.88, -0.09 + size * 0.35, depth + 0.05), size * 0.85, sin(index * 3.7) * 0.25)
	# Глаза — крошечные огни в глубине пустых глазниц.
	for spot: Array in [[Vector3(-0.115, 0.215, -0.2), 0.034], [Vector3(0.115, 0.215, -0.2), 0.04], [Vector3(0.03, 0.41, -0.215), 0.022],
			[Vector3(0.2, 0.43, -0.09), 0.02], [Vector3(-0.2, 0.4, -0.08), 0.018]]:
		var eye: MeshInstance3D = Shapes.ball(_head, Vector3.ONE * (spot[1] as float), spot[0] as Vector3, Color(1, 0.85, 0.7))
		Shapes.glow(eye, Color(1.0, 0.3, 0.08), 1.0)
		_eyes.append(eye)
	_build_belly()
	_build_remains(hide)
	for side: float in [-1.0, 1.0]:
		var letter: String = "l" if side < 0.0 else "r"
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.66, 1.98, 0.04)
		_body.add_child(arm)
		Surfaces.model(arm, "hunter_arm_" + letter, hide).scale = Vector3.ONE * 0.92
		_arms.append(arm)
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.24, 0.95, 0.12)
		_body.add_child(leg)
		Surfaces.model(leg, "hunter_leg", hide)
		_legs.append(leg)
	_build_plate()
	_banana.position = Vector3(0.2, 1.15, 0.5)
	_body.add_child(_banana)
	Furniture.banana(_banana, Vector3.ZERO, 0.75, 0.4)
	_glow.position = Vector3(0, 2.2, -1.1)
	_glow.omni_range = 5.0
	_glow.light_color = Color(1.0, 0.25, 0.08)
	add_child(_glow)


## Вторая пасть: два ряда зубов на животе расходятся во время замаха.
func _build_belly() -> void:
	for side: float in [-1.0, 1.0]:
		var row := Node3D.new()
		row.position = Vector3(side * 0.075, 1.17, -0.27)
		_body.add_child(row)
		_belly.append(row)
		for index: int in 9:
			var height: float = (index - 4) * 0.055
			var tooth: MeshInstance3D = Shapes.cone(row, 0.018, 0.1, Vector3(-side * 0.03 + side * absf(height) * -0.12, height, 0), Color(0.85, 0.78, 0.58))
			tooth.rotation.z = side * PI * 0.5


## От человека остались халат, бейдж и две маленькие лапы, которые всё ещё шевелятся.
func _build_remains(hide: StandardMaterial3D) -> void:
	var cloth: StandardMaterial3D = Furniture.paint(Color(0.62, 0.6, 0.54), 0.95)
	for index: int in 13:
		var angle: float = index * TAU / 13.0
		var strip: MeshInstance3D = Shapes.box(_body, Vector3(0.15, 0.4 + (index * 7 % 5) * 0.08, 0.012), Vector3(sin(angle) * 0.31, 0.92 - (index * 7 % 5) * 0.035, 0.12 + cos(angle) * 0.26), Color.WHITE)
		strip.material_override = cloth
		strip.rotation = Vector3(-0.12, angle, sin(index * 2.0) * 0.12)
	# Только на плече: рёбра открыты, там бывает трещина.
	for index: int in 2:
		var scrap: MeshInstance3D = Shapes.box(_body, Vector3(0.2, 0.42 - index * 0.04, 0.012), Vector3(-0.5 + index * 0.05, 1.9 - index * 0.12, -0.19 + index * 0.015), Color.WHITE)
		scrap.material_override = cloth
		scrap.rotation = Vector3(0.25, 0.7 - index * 0.12, 0.35)
	Shapes.box(_body, Vector3(0.2, 0.13, 0.012), Vector3(-0.27, 1.66, -0.315), Color(0.9, 0.92, 0.9)).rotation.z = -0.25
	var badge := Label3D.new()
	badge.text = "ВИКТОР\nПАЛЫЧ"
	badge.font_size = 40
	badge.outline_size = 0
	badge.pixel_size = 0.0011
	badge.modulate = Color(0.5, 0.05, 0.05)
	badge.position = Vector3(-0.27, 1.66, -0.324)
	badge.rotation = Vector3(0, PI, 0.25)
	badge.double_sided = false
	_body.add_child(badge)
	for side: float in [-1.0, 1.0]:
		var small := Node3D.new()
		small.position = Vector3(side * 0.27, 1.5, -0.2)
		_body.add_child(small)
		Surfaces.model(small, "monkey_arm_l" if side < 0.0 else "monkey_arm_r", hide).scale = Vector3.ONE * 0.8
		_small_arms.append(small)
	for index: int in 4:
		var syringe: MeshInstance3D = Shapes.cylinder(_body, 0.025, 0.24, Vector3(0.22 - index * 0.15, 1.75 + (index % 2) * 0.2, 0.62), Color(0.7, 1.0, 0.8))
		syringe.rotation = Vector3(1.2, 0, index * 0.5 - 0.8)
		Shapes.glow(syringe, Color(0.3, 1.0, 0.4), 0.7)


func _tooth(parent: Node3D, point: Vector3, size: float, turn: float) -> void:
	var tooth: MeshInstance3D = Shapes.cone(parent, 0.026, size, point, Color(0.86, 0.78, 0.55))
	tooth.rotation.x = turn
	(tooth.material_override as StandardMaterial3D).roughness = 0.25


## Трещины на рёбрах и спине. Не светятся и не мигают: глухая должна их разглядеть.
func _build_cracks() -> void:
	var skin: TriangleMesh = (load("res://assets/models/hunter_body.res") as Mesh).generate_triangle_mesh()
	for side: Types.Side in Types.Side.values():
		var crack := Node3D.new()
		_body.add_child(crack)
		_cracks[side] = crack
		# Точки: вбок и вверх. Главный разлом и три ответвления.
		for line: Array in [
				[Vector2(0.02, 0.36), Vector2(-0.05, 0.25), Vector2(0.06, 0.17), Vector2(-0.02, 0.06), Vector2(0.08, -0.04), Vector2(-0.01, -0.15), Vector2(0.05, -0.28)],
				[Vector2(0.06, 0.17), Vector2(0.14, 0.2), Vector2(0.17, 0.3)],
				[Vector2(-0.02, 0.06), Vector2(-0.12, 0.03), Vector2(-0.16, -0.07), Vector2(-0.23, -0.09)],
				[Vector2(0.08, -0.04), Vector2(0.17, -0.07), Vector2(0.21, -0.17)]]:
			_crack_line(crack, skin, side, line, 0.034, 0.0, Color(0.02, 0.0, 0.0))
			_crack_line(crack, skin, side, line, 0.012, 0.006, Color(0.36, 0.06, 0.04))
	for side: Types.Side in _cracks:
		Shapes.set_layer(_cracks[side], Types.LAYER_WEAK_SPOT)


## Кладёт ломаную на поверхность туши, сужая её к концам.
func _crack_line(parent: Node3D, skin: TriangleMesh, side: Types.Side, line: Array, width: float, lift: float, color: Color) -> void:
	var from: Vector3 = {Types.Side.LEFT: Vector3(-1.4, 1.5, -0.75), Types.Side.RIGHT: Vector3(1.4, 1.5, -0.75), Types.Side.BACK: Vector3(0.2, 1.5, 1.6)}[side]
	var aim: Vector3 = {Types.Side.LEFT: Vector3(0, 1.5, 0.05), Types.Side.RIGHT: Vector3(0, 1.5, 0.05), Types.Side.BACK: Vector3(0.2, 1.5, 0)}[side]
	var inward: Vector3 = (aim - from).normalized()
	var across: Vector3 = inward.cross(Vector3.UP)
	# Спина лохматая: трещина лежит поверх меха.
	var height: float = (0.1 if side == Types.Side.BACK else 0.012) + lift
	var points: Array[Vector3] = []
	var normals: Array[Vector3] = []
	for index: int in line.size() * 3 - 2:
		var step: int = mini(floori(index / 3.0), line.size() - 2)
		var spot: Vector2 = (line[step] as Vector2).lerp(line[step + 1] as Vector2, index / 3.0 - step)
		var hit: Dictionary = skin.intersect_ray(from + across * spot.x + Vector3.UP * spot.y, inward)
		if hit.is_empty():
			continue
		var normal: Vector3 = hit["normal"]
		if normal.dot(inward) > 0.0:
			normal = -normal
		points.append((hit["position"] as Vector3) + normal * height)
		normals.append(normal)
	if points.size() < 2:
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index: int in points.size():
		var along: Vector3 = points[mini(index + 1, points.size() - 1)] - points[maxi(index - 1, 0)]
		var half: Vector3 = along.cross(normals[index]).normalized() * width * (1.0 - 0.8 * absf(index * 2.0 / (points.size() - 1) - 1.0))
		for sign_of: float in [-1.0, 1.0]:
			tool.set_normal(normals[index])
			tool.add_vertex(points[index] + half * sign_of)
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)


func _update_cracks() -> void:
	for side: Types.Side in _cracks:
		_cracks[side].visible = _hunter.is_alive() and side == _hunter.weak_side and _hunter.is_open() and not _hunter.session.is_dark()


func _process(delta: float) -> void:
	_update_cracks()
	var bare: bool = _hunter.armored and _hunter.is_open()
	_plate.visible = _hunter.armored and not bare
	_flinch = maxf(0.0, _flinch - delta * 4.0)
	_slam = maxf(0.0, _slam - delta * (3.2 if _hunter.attack_id == &"swipe" else 2.0))
	if not _hunter.is_alive():
		_death = minf(1.0, _death + delta * 1.4)
		_body.rotation.x = -_death * PI * 0.48
		_body.position.y = -_death * 0.1
		_glow.light_energy = 0.0
		for eye: MeshInstance3D in _eyes:
			(eye.material_override as StandardMaterial3D).emission_energy_multiplier = 0.0
		return
	_time += delta
	var speed: float = _hunter.velocity.length()
	_walk += speed * delta * 1.7
	# Зрячим замах заметен лишь в последний миг: раньше его слышит только слепая.
	var rage: float = smoothstep(0.45, 1.0, _hunter.windup_progress)
	var attack: StringName = _hunter.attack_id if rage > 0.0 else &""
	var stride: float = clampf(speed / 4.0, 0.0, 1.0)
	var breath: float = sin(_time * 2.3)
	_body.scale = Vector3(1.0 + breath * 0.012, 1.0, 1.0 + breath * 0.03)
	_body.position = Vector3(randf_range(-1, 1) * rage * 0.05, absf(sin(_walk)) * 0.12 * stride, _flinch * 0.25)
	_body.rotation = Vector3(-0.1 - 0.3 * stride - _slam * 0.25 + _flinch * 0.25, 0, sin(_walk) * 0.1 * stride)
	# Голова дёргается рывками, как в плохо смонтированной плёнке.
	if _time >= _next_twitch:
		_next_twitch = _time + (randf_range(0.05, 0.3) if randf() < 0.45 else randf_range(0.8, 2.4))
		_twitch = Vector3(randf_range(-0.2, 0.25), randf_range(-0.55, 0.55), randf_range(-0.7, 0.7)) * (0.4 if rage > 0.0 else 1.0)
	_head.rotation = _head.rotation.lerp(_twitch + Vector3(0.15 * stride, 0, 0), minf(1.0, delta * 26.0))
	_jaw.rotation.x = -0.28 - rage * 0.55 - absf(sin(_time * 1.7)) * 0.1
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		_legs[index].rotation = Vector3(sin(_walk) * 0.8 * side * stride, 0, 0)
		# Бежит, вытянув лапы вперёд.
		_arms[index].rotation = Vector3(0.12 + 0.75 * stride + sin(_walk) * 0.35 * -side * stride, 0, side * 0.1)
		_small_arms[index].rotation = Vector3(0.9 + sin(_time * 5.0 + index * 2.0) * 0.35, 0, side * (0.3 + sin(_time * 7.3 + index) * 0.2))
		_belly[index].position.x = side * (0.06 + rage * 0.1 + absf(breath) * 0.012)
	# Туша наклоняется при разгоне и оседает назад при торможении.
	var push: Vector3 = (_hunter.velocity - _last_velocity) / maxf(delta, 0.001)
	_last_velocity = _hunter.velocity
	_lean = _lean.lerp((_hunter.global_basis.inverse() * push).limit_length(20.0) * 0.018, minf(1.0, delta * 6.0))
	_body.rotation += Vector3(_lean.z, 0, -_lean.x)
	_pose_attack(attack, rage)
	if _hunter.state == Hunter.State.CHARGE:
		_pose_charge()
	if _hunter.state == Hunter.State.STAGGER:
		_pose_stun(_hunter.stun_kind)
	_glow.light_energy = (0.8 if _hunter.enraged else 0.15) + rage * 1.5
	for eye: MeshInstance3D in _eyes:
		(eye.material_override as StandardMaterial3D).emission_energy_multiplier = (5.0 if _hunter.enraged else 2.5) + rage * 5.0


func _pose_attack(attack: StringName, rage: float) -> void:
	if _slam > 0.0 and _hunter.attack_id == &"slam":
		_arms[0].rotation.x = maxf(_arms[0].rotation.x, _slam * 0.9)
		_arms[1].rotation.x = maxf(_arms[1].rotation.x, _slam * 0.9)
	if _slam > 0.0 and _hunter.attack_id == &"swipe":
		_swing_arm(_hunter.combo_index % 2, 1.0 - _slam)
	match attack:
		&"swipe":
			# Отводит одну лапу далеко в сторону, потом сносит ею всё перед собой.
			var arm: int = _hunter.combo_index % 2
			var side: float = arm * 2.0 - 1.0
			_arms[arm].rotation = Vector3(1.3 * rage, 0, side * 1.7 * smoothstep(0.0, 0.6, rage))
			_body.rotation.y = -side * 0.7 * smoothstep(0.0, 0.7, rage)
		&"stomp":
			# Встаёт на дыбы и обрушивается всем весом.
			var rise: float = smoothstep(0.0, 0.7, rage) * (1.0 - smoothstep(0.9, 1.0, rage))
			_body.position.y = rise * 0.45
			_body.rotation.x = rise * 0.45
			for index: int in 2:
				_arms[index].rotation = Vector3(2.7 * rise + 0.2, 0, (index * 2 - 1) * 0.9 * rise)
			_legs[1].rotation.x = rise * 1.2
		&"charge":
			# Роет пол лапой, голова опущена.
			_body.rotation.x = -0.65 * smoothstep(0.0, 0.4, rage)
			_body.position.y = -0.2 * rage
			_head.rotation.x = -0.2
			_legs[1].rotation.x = sin(_time * 13.0) * 0.7
			for index: int in 2:
				_arms[index].rotation = Vector3(0.9 + sin(_time * 13.0 + index * PI) * 0.3, 0, (index * 2 - 1) * 0.35)
		&"throw":
			var thrown: float = _hunter.leap_progress
			for index: int in 2:
				_arms[index].rotation = Vector3(lerpf(3.0, 1.0, smoothstep(0.0, 0.25, thrown)) * smoothstep(0.0, 0.2, rage), 0, (index * 2 - 1) * 0.1)
			_body.rotation.x = 0.3 - smoothstep(0.0, 0.25, thrown) * 0.7
		&"roar":
			_body.scale *= Vector3(1.0 + rage * 0.15, 1.0 + rage * 0.1, 1.0 + rage * 0.15)
			_head.rotation = Vector3(0.7, sin(_time * 50.0) * 0.1, 0)
			_jaw.rotation.x = -1.3
			for index: int in 2:
				_arms[index].rotation = Vector3(0.5, 0, (index * 2 - 1) * 1.8 * smoothstep(0.0, 0.4, rage))
		&"slam":
			for index: int in 2:
				_arms[index].rotation = Vector3(2.9 * smoothstep(0.0, 0.45, rage), 0, (index * 2 - 1) * (0.12 + rage * 0.35))
			_body.rotation.x += rage * 0.3
		&"sneeze":
			# Набирает воздух: грудь раздувается, голова уходит назад.
			_body.scale *= Vector3(1.0 + rage * 0.3, 1.0 + rage * 0.05, 1.0 + rage * 0.35)
			_body.rotation.x += rage * 0.4
			_head.rotation.x = rage * 0.9 + sin(_time * 34.0) * 0.08 * rage
		&"leap":
			var air: float = _hunter.leap_progress
			if air > 0.0:
				_body.position.y = sin(air * PI) * 1.5
				_body.rotation.x = -0.7
				for index: int in 2:
					_arms[index].rotation = Vector3(2.3, 0, (index * 2 - 1) * 0.6)
					_legs[index].rotation.x = -0.9
			else:
				_body.position.y = -0.45 * smoothstep(0.0, 0.5, rage)
				_body.rotation.x = -0.75 * smoothstep(0.0, 0.5, rage)
				for index: int in 2:
					_arms[index].rotation = Vector3(1.0, 0, (index * 2 - 1) * 0.5)
					_legs[index].rotation = Vector3(0.7, 0, (index * 2 - 1) * 0.5)
		&"tongue":
			_jaw.rotation.x = -0.3 - rage * 0.9
			_head.rotation = Vector3(0.1, 0, sin(_time * 40.0) * 0.07 * rage)
		&"darkness":
			_head.rotation.x = 0.8
			_jaw.rotation.x = -1.2
			for index: int in 2:
				_arms[index].rotation = Vector3(0.6, 0, (index * 2 - 1) * 1.5 * smoothstep(0.0, 0.4, rage))


func _swing_arm(arm: int, part: float) -> void:
	var side: float = arm * 2.0 - 1.0
	var fast: float = smoothstep(0.0, 0.35, part)
	_arms[arm].rotation = Vector3(1.4, 0, side * lerpf(1.7, -0.9, fast) * (1.0 - smoothstep(0.6, 1.0, part)))
	_body.rotation.y = side * lerpf(-0.7, 0.6, fast) * (1.0 - smoothstep(0.6, 1.0, part))


## Таран на четырёх лапах.
func _pose_charge() -> void:
	var gallop: float = _time * 17.0
	_body.rotation = Vector3(-0.95 + sin(gallop) * 0.12, 0, 0)
	_body.position.y = -0.15 + absf(sin(gallop)) * 0.25
	_head.rotation = Vector3(0.75, 0, sin(gallop * 0.5) * 0.1)
	_jaw.rotation.x = -1.0
	for index: int in 2:
		_arms[index].rotation = Vector3(1.0 + sin(gallop) * 0.9, 0, (index * 2 - 1) * 0.2)
		_legs[index].rotation.x = -sin(gallop) * 0.9


func _pose_stun(kind: StringName) -> void:
	match kind:
		&"crash":
			# Сидит у стены и трясёт головой.
			_body.position = Vector3(0, -0.55, 0.2)
			_body.rotation = Vector3(0.35, 0, sin(_time * 3.0) * 0.12)
			_head.rotation = Vector3(-0.2, sin(_time * 11.0) * 0.5, sin(_time * 5.0) * 0.4)
			for index: int in 2:
				_legs[index].rotation.x = 1.3
				_arms[index].rotation = Vector3(0.4, 0, (index * 2 - 1) * 0.8)
		&"dance":
			var beat: float = _time * TAU
			_body.position = Vector3(sin(beat) * 0.25, absf(sin(beat * 2.0)) * 0.15, 0)
			_body.rotation = Vector3(0, sin(beat) * 0.6, sin(beat) * 0.2)
			_arms[0].rotation = Vector3(2.6 if sin(beat) > 0.0 else 0.4, 0, -0.4)
			_arms[1].rotation = Vector3(0.4 if sin(beat) > 0.0 else 2.6, 0, 0.4)
			_head.rotation = Vector3(sin(beat * 2.0) * 0.3, 0, 0)
		&"slip":
			_body.rotation.x = PI * 0.47
			_body.position = Vector3(0, 0.25, -0.6)
			for index: int in 2:
				_legs[index].rotation.x = 1.3 + sin(_time * 19.0 + index * PI) * 0.5
				_arms[index].rotation = Vector3(2.0 + sin(_time * 17.0 + index * PI) * 0.6, 0, (index * 2 - 1) * 0.9)
		&"ears", &"scream":
			_head.rotation = Vector3(0.3, sin(_time * 9.0) * 0.7, cos(_time * 9.0) * 0.4)
			_body.rotation.z = sin(_time * 6.0) * 0.15
