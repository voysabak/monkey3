class_name CritterModel
extends Node3D
## Мелкий монстр: скачет, раздувается перед укусом, лопается.

var _critter: Critter
var _body: Node3D = Node3D.new()
## Обычный вид и контур, который видит только глухая.
var _solid: Node3D = Node3D.new()
var _ghost: Node3D = Node3D.new()
var _teeth: Array[MeshInstance3D] = []
var _walk: float = 0.0
var _hurt: float = 0.0
var _gone: float = 0.0


static func create(critter: Critter) -> CritterModel:
	var model := CritterModel.new()
	model._critter = critter
	model._build()
	EventBus.critter_hurt.connect(func(id: int, _by: Types.Role) -> void:
		if id == critter.id:
			model._hurt = 1.0)
	return model


func _build() -> void:
	add_child(_body)
	_body.add_child(_solid)
	_body.add_child(_ghost)
	var id: String = String(_critter.data.id)
	Surfaces.model(_solid, id, Surfaces.skin(0.5, 0.4, 0.3))
	if _critter.unseen:
		for side: float in [-1.0, 1.0]:
			Shapes.glow(Shapes.ball(_solid, Vector3.ONE * 0.022, Vector3(side * 0.065, 1.0, -0.13), Color.WHITE), Color(0.6, 0.95, 1.0), 4.0)
		var haze := ShaderMaterial.new()
		haze.shader = load("res://src/perception/ghost.gdshader") as Shader
		Surfaces.model(_ghost, id, haze)
	else:
		Surfaces.fur(_solid, id, 0.07, 120.0)
		for side: float in [-1.0, 1.0]:
			# Глаза разного размера смотрят в разные стороны.
			var size: float = 0.15 if side < 0.0 else 0.11
			var spot := Vector3(side * 0.1, 0.5, -0.17)
			Shapes.ball(_solid, Vector3.ONE * size, spot, Color(0.98, 0.97, 0.85))
			Shapes.ball(_solid, Vector3.ONE * size * 0.45, spot + Vector3(side * 0.025, 0.01 * side, -size * 0.36), Color(0.03, 0.02, 0.02))
		for index: int in 7:
			var tooth: MeshInstance3D = Shapes.cone(_solid, 0.017, 0.055, Vector3((index - 3) * 0.042, 0.255, -0.245 + absf(index - 3) * 0.018), Color(0.95, 0.92, 0.75))
			tooth.rotation.x = PI
			_teeth.append(tooth)
	Shapes.set_layer(_solid, Types.LAYER_ACTORS)
	Shapes.set_layer(_ghost, Types.LAYER_TRACKS)


func _process(delta: float) -> void:
	_hurt = maxf(0.0, _hurt - delta * 4.0)
	_solid.visible = _critter.is_revealed() or not _critter.is_alive()
	_ghost.visible = _critter.is_alive()
	if not _critter.is_alive():
		_gone += delta * 3.0
		_body.scale = Vector3(1.0 + _gone * 0.9, maxf(0.02, 1.0 - _gone), 1.0 + _gone * 0.9)
		visible = _gone < 1.0
		return
	for tooth: MeshInstance3D in _teeth:
		tooth.visible = not _critter.toothless
	var speed: float = _critter.velocity.length()
	_walk += speed * delta * 3.4
	var rage: float = _critter.windup_progress
	var hop: float = absf(sin(_walk)) * clampf(speed / 3.0, 0.0, 1.0)
	if _critter.unseen:
		_body.position.y = 0.08 + sin(_critter.session.clock * 2.1 + _critter.id) * 0.06
		_body.rotation = Vector3(-0.12 * speed * 0.3 - rage * 0.5, 0, sin(_critter.session.clock * 1.7) * 0.06)
	else:
		_body.position.y = hop * 0.28
		_body.rotation = Vector3(-0.15 * clampf(speed / 4.0, 0.0, 1.0) + rage * 0.45, 0, sin(_walk) * 0.18)
	_body.scale = Vector3(1.0 + rage * 0.35 + _hurt * 0.3, 1.0 + rage * 0.2 - _hurt * 0.35 - (1.0 - hop) * 0.06, 1.0 + rage * 0.35 + _hurt * 0.3)
	if _critter.state == Critter.State.STUN:
		_body.rotation = Vector3(PI * 0.5, _critter.session.clock * 6.0, 0)
