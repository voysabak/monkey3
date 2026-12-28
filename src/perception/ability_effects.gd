class_name AbilityEffects
extends Node3D
## Как выглядят способности обезьян.

var _session: Session
var _beams: Array[MeshInstance3D] = []
var _beam_light: OmniLight3D = OmniLight3D.new()
var _flyers: Dictionary[AbilityService.Flyer, Node3D] = {}
var _peels: Array[Node3D] = []
var _disco: Node3D = Node3D.new()
var _disco_lights: Array[SpotLight3D] = []
var _rings: Array[MeshInstance3D] = []
var _scream_at: float = -10.0
var _shout: Label3D = Label3D.new()


static func create(session: Session) -> AbilityEffects:
	var effects := AbilityEffects.new()
	effects._session = session
	effects._build()
	return effects


func _build() -> void:
	for side: int in 2:
		_beams.append(Furniture.tube(self, 0.035, 0.035, 1.0, Vector3.ZERO, Furniture.paint(Color(1.0, 0.12, 0.08), 0.4, 9.0)))
	_beam_light.light_color = Color(1, 0.15, 0.1)
	_beam_light.omni_range = 5.0
	_beam_light.light_energy = 4.0
	add_child(_beam_light)
	add_child(_disco)
	var sphere := SphereMesh.new()
	sphere.radius = 0.38
	sphere.height = 0.76
	sphere.radial_segments = 12
	sphere.rings = 7
	var globe: MeshInstance3D = Shapes.add(_disco, sphere, Vector3(0, 2.3, 0), Color.WHITE)
	globe.material_override = Furniture.paint(Color(0.5, 0.52, 0.6), 0.12, 0.0, 0.9)
	# Зеркальные плитки.
	for row: int in 7:
		var tilt: float = (row - 3) * 0.42
		var count: int = maxi(4, int(14 * cos(tilt)))
		for column: int in count:
			var angle: float = column * TAU / count + row * 0.3
			var out := Vector3(cos(angle) * cos(tilt), sin(tilt), sin(angle) * cos(tilt))
			var hue: Color = Color.from_hsv(fposmod(row * 0.17 + column * 0.29, 1.0), 0.55, 1.0)
			var tile: MeshInstance3D = Furniture.box(_disco, Vector3(0.1, 0.1, 0.03), Vector3(0, 2.3, 0) + out * 0.37, Furniture.paint(hue, 0.1, [0.2, 1.6, 0.6][(row + column) % 3] as float))
			tile.basis = Basis.looking_at(out, Vector3.RIGHT if absf(out.y) > 0.9 else Vector3.UP)
	for index: int in 5:
		var light := SpotLight3D.new()
		light.light_color = Color.from_hsv(index / 5.0, 0.9, 1.0)
		light.light_energy = 14.0
		light.spot_range = 10.0
		light.spot_angle = 17.0
		light.light_volumetric_fog_energy = 5.0
		light.position.y = 2.3
		light.rotation = Vector3(-0.65, index * TAU / 5.0, 0)
		_disco.add_child(light)
		_disco_lights.append(light)
	Shapes.set_layer(_disco, Types.LAYER_ACTORS)
	for index: int in 4:
		var torus := TorusMesh.new()
		torus.inner_radius = 0.9
		torus.outer_radius = 1.0
		var ring: MeshInstance3D = Shapes.add(self, torus, Vector3.ZERO, Color.WHITE)
		ring.material_override = Furniture.paint(Color(1.0, 0.75, 0.2, 0.55), 0.3, 2.0)
		ring.layers = Types.LAYER_ACTORS
		_rings.append(ring)
	_shout.text = "АААААА!"
	_shout.font_size = 160
	_shout.outline_size = 40
	_shout.modulate = Color(1, 0.75, 0.2)
	_shout.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_shout.layers = Types.LAYER_ACTORS
	add_child(_shout)
	EventBus.ability_used.connect(func(id: StringName, _role: Types.Role, _point: Vector3) -> void:
		if id == &"scream":
			_scream_at = _session.clock)


func _process(_delta: float) -> void:
	_update_laser()
	_update_flyers()
	_update_peels()
	_disco.visible = _session.abilities.is_disco_on()
	_disco.position = _session.abilities.disco_point
	_disco.rotation.y = _session.clock * 2.6
	_disco.position.y = absf(sin(_session.clock * 7.0)) * 0.08
	_update_scream()


func _update_laser() -> void:
	var on: bool = _session.abilities.is_laser_on()
	var blind: Player = _session.players[Types.Role.BLIND]
	_beam_light.visible = on
	var reach: float = 14.0
	if on:
		for step: int in range(1, 57):
			if not _session.level.is_walkable(blind.global_position + blind.forward() * step * 0.25):
				reach = step * 0.25
				break
		var hunter: Hunter = _session.hunter
		if hunter != null and hunter.is_alive() and blind.can_see(hunter.global_position, reach, AbilityService.LASER_ARC):
			reach = blind.global_position.distance_to(hunter.global_position) - 0.4
	for index: int in 2:
		_beams[index].visible = on
		if not on:
			continue
		var from: Vector3 = blind.global_position + Vector3.UP * 1.38 + blind.right() * (index * 0.24 - 0.12) + blind.forward() * 0.3
		var to: Vector3 = blind.global_position + blind.forward() * reach + Vector3.UP * 1.5
		_beams[index].global_position = (from + to) * 0.5
		_beams[index].quaternion = Quaternion(Vector3.UP, (to - from).normalized())
		_beams[index].scale = Vector3(randf_range(0.6, 1.4), from.distance_to(to), randf_range(0.6, 1.4))
		_beam_light.global_position = to


func _update_flyers() -> void:
	for flyer: AbilityService.Flyer in _flyers.keys():
		if flyer not in _session.abilities.flyers:
			_flyers[flyer].queue_free()
			_flyers.erase(flyer)
	for flyer: AbilityService.Flyer in _session.abilities.flyers:
		if not _flyers.has(flyer):
			_flyers[flyer] = _make_ear() if flyer.id == &"ears" else _make_bat()
		var node: Node3D = _flyers[flyer]
		node.global_position = flyer.position + Vector3.UP * (1.4 + sin(_session.clock * 9.0 + flyer.side) * 0.12)
		if flyer.id == &"ears":
			node.rotation.y = atan2(-flyer.direction.x, -flyer.direction.z)
			# Ухо машет собой, как крылом.
			node.rotation.z = flyer.side * (0.5 + sin(_session.clock * 38.0) * 0.7)
		else:
			node.rotation.y = _session.clock * 24.0


func _make_ear() -> Node3D:
	var ear := Node3D.new()
	add_child(ear)
	Furniture.ball(ear, Vector3(0.44, 0.52, 0.14), Vector3.ZERO, Furniture.paint(MonkeyModel.FUR, 0.8))
	Furniture.ball(ear, Vector3(0.3, 0.37, 0.1), Vector3(0, 0, -0.045), Furniture.paint(Color(0.95, 0.6, 0.55), 0.5))
	var cup: MeshInstance3D = Furniture.tube(ear, 0.15, 0.15, 0.1, Vector3(0, 0, 0.09), Furniture.paint(Types.ROLE_COLORS[Types.Role.DEAF], 0.4, 0.3))
	cup.rotation.x = PI * 0.5
	return ear


func _make_bat() -> Node3D:
	var bat := Node3D.new()
	add_child(bat)
	var wood: MeshInstance3D = Furniture.tube(bat, 0.045, 0.11, 1.3, Vector3.ZERO, Furniture.paint(Color(0.85, 0.5, 0.22), 0.5, 0.4))
	wood.rotation.x = PI * 0.5
	return bat


func _update_peels() -> void:
	while _peels.size() > _session.abilities.peels.size():
		(_peels.pop_back() as Node3D).queue_free()
	while _peels.size() < _session.abilities.peels.size():
		var peel := Node3D.new()
		add_child(peel)
		var skin: Material = Furniture.paint(Color(1.0, 0.82, 0.12), 0.45, 0.25)
		for index: int in 4:
			var strip: MeshInstance3D = Furniture.ball(peel, Vector3(0.13, 0.04, 0.42), Vector3(sin(index * PI * 0.5) * 0.17, 0.05, cos(index * PI * 0.5) * 0.17), skin)
			strip.rotation.y = index * PI * 0.5
			strip.rotation.x = 0.25
		Furniture.ball(peel, Vector3(0.1, 0.16, 0.1), Vector3(0, 0.1, 0), skin)
		_peels.append(peel)
	for index: int in _peels.size():
		_peels[index].global_position = _session.abilities.peels[index]


func _update_scream() -> void:
	var age: float = _session.clock - _scream_at
	var mute: Player = _session.players[Types.Role.MUTE]
	_shout.visible = age < 1.0
	_shout.global_position = mute.global_position + Vector3.UP * (2.1 + age * 0.5) + mute.forward() * 1.5
	_shout.pixel_size = 0.002 + minf(age, 0.3) * 0.012
	for index: int in _rings.size():
		var part: float = age * 1.8 - index * 0.22
		_rings[index].visible = part > 0.0 and part < 1.0
		_rings[index].global_position = mute.global_position + Vector3.UP * (0.5 + index * 0.35)
		_rings[index].scale = Vector3(1, 0.5, 1) * maxf(0.05, part * 7.0)
