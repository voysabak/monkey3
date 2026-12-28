class_name Shapes
extends RefCounted
## Простые цветные формы, из которых собраны уровень, обезьяны и монстр.

static var _noise: NoiseTexture2D


static func add(parent: Node3D, mesh: Mesh, point: Vector3, color: Color, size: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = point
	part.scale = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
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


## Поверхность с пятнами, наложенная по мировым координатам.
static func rough(color: Color, roughness: float) -> StandardMaterial3D:
	if _noise == null:
		_noise = NoiseTexture2D.new()
		_noise.seamless = true
		_noise.noise = FastNoiseLite.new()
		(_noise.noise as FastNoiseLite).frequency = 0.02
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.55, 0.55, 0.55))
		ramp.set_color(1, Color.WHITE)
		_noise.color_ramp = ramp
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = _noise
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.25
	material.roughness = roughness
	return material


static func set_layer(node: Node, layer: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = layer
	for child: Node in node.get_children():
		set_layer(child, layer)
