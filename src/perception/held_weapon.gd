class_name HeldWeapon
extends Node3D
## Оружие в лапе и сами модели оружия. Ручка в начале координат, предмет тянется вверх.

var _player: Player
var _shown: int = -1
var _own_view: bool = false


## Вешает оружие в кулак: kind — monkey_arm у тела, view_arm у камеры.
static func attach(joint: Node3D, player: Player, kind: String) -> HeldWeapon:
	var weapon := HeldWeapon.new()
	weapon._player = player
	weapon.position = Paws.grip_point(kind, 1.0)
	if kind == "monkey_arm":
		weapon.rotation.x = -PI * 0.5
	else:
		weapon._own_view = true
		weapon.scale = Vector3.ONE * 0.55
		weapon.rotation = Vector3(-0.35, 0, 0.12)
	joint.add_child(weapon)
	return weapon


func _process(_delta: float) -> void:
	var held: Armory.Item = _player.session.armory.held.get(_player.role)
	var id: int = held.id if held != null else -1
	if id == _shown:
		return
	_shown = id
	for child: Node in get_children():
		child.queue_free()
	if held != null:
		var model: Node3D = build(held.kind)
		add_child(model)
		if _own_view and held.kind == &"pan":
			# Хозяйка любуется яичницей.
			model.rotation.y = PI


static func build(kind: StringName) -> Node3D:
	var root := Node3D.new()
	var steel: Material = Furniture.paint(Color(0.72, 0.74, 0.78), 0.25, 0.0, 0.8)
	var wood: Material = Surfaces.of("crate", 0.7, Color(0.85, 0.6, 0.38))
	match kind:
		&"chair":
			# Держат за переднюю ножку.
			for x: float in [0.0, 0.36]:
				for z: float in [0.0, 0.36]:
					Furniture.tube(root, 0.02, 0.026, 0.5, Vector3(x, 0.17, z), wood)
			Furniture.box(root, Vector3(0.46, 0.05, 0.46), Vector3(0.18, 0.44, 0.18), Furniture.paint(Color(0.85, 0.2, 0.12), 0.45))
			for x: float in [0.0, 0.18, 0.36]:
				Furniture.tube(root, 0.018, 0.018, 0.46, Vector3(x, 0.7, 0.38), wood)
			Furniture.box(root, Vector3(0.46, 0.13, 0.04), Vector3(0.18, 0.9, 0.38), wood)
		&"leg":
			Furniture.tube(root, 0.022, 0.03, 0.55, Vector3(0, 0.17, 0), wood)
			Furniture.box(root, Vector3(0.12, 0.04, 0.09), Vector3(0.02, 0.45, 0), Furniture.paint(Color(0.85, 0.2, 0.12), 0.45)).rotation.z = 0.3
			var nail: MeshInstance3D = Furniture.tube(root, 0.006, 0.006, 0.14, Vector3(0, 0.38, -0.05), steel)
			nail.rotation.x = PI * 0.5
		&"flask":
			Furniture.flask(root, Vector3(0, -0.45, 0), 1, Color(0.4, 1.0, 0.25), 2.0)
		&"extinguisher":
			Furniture.tube(root, 0.1, 0.1, 0.42, Vector3(0, -0.24, 0), Furniture.paint(Color(0.85, 0.06, 0.04), 0.25))
			Furniture.ball(root, Vector3(0.2, 0.14, 0.2), Vector3(0, -0.03, 0), Furniture.paint(Color(0.85, 0.06, 0.04), 0.25))
			Furniture.box(root, Vector3(0.14, 0.12, 0.012), Vector3(0, -0.24, -0.098), Furniture.paint(Color(0.95, 0.93, 0.85), 0.7))
			Furniture.tube(root, 0.03, 0.03, 0.09, Vector3(0, 0.06, 0), steel)
			Furniture.box(root, Vector3(0.03, 0.02, 0.16), Vector3(0, 0.11, 0.03), Furniture.paint(Color(0.08, 0.08, 0.09), 0.5))
			var hose: MeshInstance3D = Furniture.tube(root, 0.05, 0.02, 0.26, Vector3(0, 0.08, -0.18), Furniture.paint(Color(0.08, 0.08, 0.09), 0.5))
			hose.rotation.x = -PI * 0.5
		&"pan":
			Furniture.tube(root, 0.02, 0.026, 0.4, Vector3(0, 0.12, 0), Furniture.paint(Color(0.1, 0.09, 0.09), 0.5))
			var iron: Material = Furniture.paint(Color(0.16, 0.16, 0.18), 0.35, 0.0, 0.7)
			var plate: MeshInstance3D = Furniture.tube(root, 0.21, 0.18, 0.07, Vector3(0, 0.5, 0), iron)
			plate.rotation.x = PI * 0.5
			# Яичница прилипла навсегда.
			Furniture.ball(root, Vector3(0.24, 0.22, 0.025), Vector3(0.01, 0.5, -0.045), Furniture.paint(Color(0.97, 0.96, 0.9), 0.5))
			Furniture.ball(root, Vector3(0.09, 0.09, 0.06), Vector3(0.03, 0.51, -0.055), Furniture.paint(Color(1.0, 0.7, 0.05), 0.3))
		&"badge":
			Furniture.box(root, Vector3(0.24, 0.32, 0.02), Vector3(0, 0.2, 0), Furniture.paint(Color(0.96, 0.95, 0.88), 0.5, 0.25))
			Furniture.box(root, Vector3(0.24, 0.07, 0.024), Vector3(0, 0.33, 0), Furniture.paint(Color(0.9, 0.45, 0.05), 0.4, 0.4))
			for side: float in [-1.0, 1.0]:
				var strap: MeshInstance3D = Furniture.box(root, Vector3(0.02, 0.3, 0.01), Vector3(side * 0.05, 0.5, 0), Furniture.paint(Color(0.1, 0.3, 0.7), 0.7))
				strap.rotation.z = side * 0.3
			for side: float in [-1.0, 1.0]:
				var words := Label3D.new()
				words.text = "ЗАВХОЗ\nбез меня —\nникак"
				words.font_size = 40
				words.outline_size = 0
				words.pixel_size = 0.0011
				words.modulate = Color(0.1, 0.1, 0.12)
				words.position = Vector3(0, 0.17, side * 0.013)
				words.rotation.y = 0.0 if side > 0.0 else PI
				words.double_sided = false
				root.add_child(words)
		&"plunger":
			Furniture.tube(root, 0.02, 0.02, 0.7, Vector3(0, 0.2, 0), wood)
			var rubber: Material = Furniture.paint(Color(0.75, 0.12, 0.1), 0.45)
			Furniture.tube(root, 0.14, 0.05, 0.13, Vector3(0, 0.6, 0), rubber)
			Furniture.tube(root, 0.15, 0.15, 0.03, Vector3(0, 0.67, 0), rubber)
	Shapes.set_layer(root, Types.LAYER_ACTORS)
	return root


## Поворот лежащего предмета и высота, чтобы он не тонул в полу.
static func rest_pose(kind: StringName) -> Transform3D:
	match kind:
		&"chair":
			return Transform3D(Basis.IDENTITY, Vector3(-0.18, 0.08, -0.18))
		&"flask":
			return Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0))
		&"extinguisher":
			return Transform3D(Basis.IDENTITY, Vector3(0, 0.46, 0))
		&"pan":
			return Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.06, 0))
	return Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.1, 0))
