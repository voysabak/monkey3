class_name WeaponEffects
extends Node3D
## Лежащее и летящее оружие, осколки, брызги и пена.

const DEBRIS: Dictionary[StringName, Color] = {
	&"chair": Color(0.6, 0.38, 0.2), &"leg": Color(0.6, 0.38, 0.2), &"flask": Color(0.4, 1.0, 0.25),
	&"extinguisher": Color(0.95, 0.96, 1.0), &"pan": Color(0.3, 0.3, 0.32), &"plunger": Color(0.75, 0.12, 0.1), &"badge": Color(0.95, 0.95, 0.9),
}

var _session: Session
var _nodes: Dictionary[int, Node3D] = {}


static func create(session: Session) -> WeaponEffects:
	var effects := WeaponEffects.new()
	effects._session = session
	EventBus.weapon_broken.connect(func(kind: StringName, point: Vector3) -> void:
		effects._burst(point + Vector3.UP * 0.7, DEBRIS[kind], 70 if kind == &"flask" else 34, 5.5, 180.0, Vector3.UP, 0.055))
	EventBus.weapon_struck.connect(func(kind: StringName, point: Vector3) -> void:
		if kind != &"floor":
			effects._burst(point + Vector3.UP * 1.1, Color(1.0, 0.85, 0.3), 12, 4.0, 180.0, Vector3.UP, 0.035))
	EventBus.foam_sprayed.connect(func(role: Types.Role) -> void:
		var player: Player = session.players[role]
		effects._burst(player.global_position + Vector3.UP * 1.1 + player.forward() * 0.6, Color(0.96, 0.98, 1.0), 170, 10.0, 22.0, player.forward(), 0.11))
	return effects


func _process(delta: float) -> void:
	var seen: Array[int] = []
	for item: Armory.Item in _session.armory.items:
		seen.append(item.id)
		if not _nodes.has(item.id):
			var holder := Node3D.new()
			add_child(holder)
			holder.rotation.y = item.id * 2.4
			var body: Node3D = HeldWeapon.build(item.kind)
			body.transform = HeldWeapon.rest_pose(item.kind)
			holder.add_child(body)
			_nodes[item.id] = holder
		var node: Node3D = _nodes[item.id]
		node.global_position = item.position
		if item.flying:
			node.rotation += Vector3(delta * 13.0, 0, delta * 3.0)
		else:
			node.rotation = Vector3(0, item.id * 2.4, 0)
	for id: int in _nodes.keys():
		if id not in seen:
			_nodes[id].queue_free()
			_nodes.erase(id)


func _burst(point: Vector3, color: Color, amount: int, speed: float, spread: float, direction: Vector3, size: float) -> void:
	AttackEffects.burst(self, point, color, amount, speed, spread, direction, size)
