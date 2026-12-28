class_name Shapes
extends RefCounted
## Простые цветные формы, из которых собраны уровень, обезьяны и монстр.


static func add(parent: Node3D, mesh: Mesh, point: Vector3, color: Color, size: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = point
	part.scale = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.6
	part.material_override = material
	parent.add_child(part)
	return part


static func box(parent: Node3D, size: Vector3, point: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add(parent, mesh, point, color)


static func ball(parent: Node3D, size: Vector3, point: Vector3, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 20
	mesh.rings = 10
	return add(parent, mesh, point, color, size)


static func cylinder(parent: Node3D, radius: float, height: float, point: Vector3, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	return add(parent, mesh, point, color)


static func cone(parent: Node3D, radius: float, height: float, point: Vector3, color: Color) -> MeshInstance3D:
	var part: MeshInstance3D = cylinder(parent, radius, height, point, color)
	(part.mesh as CylinderMesh).top_radius = 0.0
	return part


static func glow(part: MeshInstance3D, color: Color, energy: float) -> void:
	var material: StandardMaterial3D = part.material_override
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy


static func set_layer(node: Node, layer: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = layer
	for child: Node in node.get_children():
		set_layer(child, layer)
