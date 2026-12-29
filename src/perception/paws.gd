class_name Paws
extends RefCounted
## Лапы обезьян в трёх положениях: раскрыта, держит, указывает.
## Модели лепит tools/bake_models.gd, здесь их имена, размеры и переключение.

const POSES: Array[StringName] = [&"open", &"grip", &"point"]
const ARM_SIZE: float = 1.3
const VIEW_SIZE: float = 1.15


static func file(kind: String, side: float, pose: StringName) -> String:
	return "%s_%s%s" % [kind, "l" if side < 0.0 else "r", "" if pose == &"open" else "_" + pose]


## Вешает на сустав лапу во всех положениях; видно только одно.
static func attach(joint: Node3D, kind: String, side: float, fur: float, roughness: float, rim: float) -> void:
	for pose: StringName in POSES:
		var paw := Node3D.new()
		paw.name = String(pose)
		joint.add_child(paw)
		Surfaces.model(paw, file(kind, side, pose), Surfaces.skin(roughness, 0.0, rim))
		Surfaces.fur(paw, file(kind, side, pose), fur)
	pose_to(joint, &"open")


static func pose_to(joint: Node3D, pose: StringName) -> void:
	for id: StringName in POSES:
		(joint.get_node(NodePath(String(id))) as Node3D).visible = id == pose


## Середина кулака, куда вставляется предмет. Он тянется вдоль -Z сустава у тела и вверх у камеры.
static func grip_point(kind: String, side: float) -> Vector3:
	if kind == "view_arm":
		return Vector3(-side * 0.036, 0.0, -0.088) * VIEW_SIZE
	return Vector3(side * 0.02, -0.5, -0.03) + Vector3(-side * 0.036, -0.088, 0.0) * ARM_SIZE
