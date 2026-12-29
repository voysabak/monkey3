class_name Surfaces
extends RefCounted
## Материалы с настоящими текстурами. Накладываются по мировым координатам, развёртка не нужна.

## Слепой рельеф не нужен: на контурах эха он превращается в рябь.
static var detailed: bool = true
static var _cache: Dictionary[String, Material] = {}


static func of(id: String, meters: float = 2.0, tint: Color = Color.WHITE) -> Material:
	var key: String = "%s %s %s %s" % [id, meters, tint, detailed]
	if _cache.has(key):
		return _cache[key]
	var material := ORMMaterial3D.new()
	material.albedo_color = tint
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE / meters
	if detailed:
		material.albedo_texture = load("res://assets/textures/%s_color.jpg" % id) as Texture2D
		material.orm_texture = load("res://assets/textures/%s_orm.jpg" % id) as Texture2D
		material.normal_enabled = true
		material.normal_texture = load("res://assets/textures/%s_normal.jpg" % id) as Texture2D
	_cache[key] = material
	return material


## Кожа моделей: цвет записан в вершинах, поры — из текстуры.
static func skin(roughness: float, wet: float, meters: float, blotches: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = roughness
	material.normal_enabled = true
	material.normal_texture = load("res://assets/textures/skin_normal.jpg") as Texture2D
	material.normal_scale = 1.4
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE / meters
	if blotches:
		material.albedo_texture = load("res://assets/textures/concrete_color.jpg") as Texture2D
		material.albedo_color = Color(1.5, 1.45, 1.4)
		material.roughness_texture = load("res://assets/textures/panel_orm.jpg") as Texture2D
		material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		material.normal_scale = 3.0
	material.rim_enabled = true
	material.rim = 0.35
	material.clearcoat_enabled = wet > 0.0
	material.clearcoat = wet
	material.clearcoat_roughness = 0.25
	return material


## Готовая вылепленная модель из assets/models.
static func model(parent: Node3D, id: String, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = load("res://assets/models/%s.res" % id) as Mesh
	part.material_override = material
	parent.add_child(part)
	return part


## Мех: несколько прозрачных слоёв поверх модели.
static func fur(parent: Node3D, id: String, length: float, density: float = 210.0) -> void:
	var shells: int = 16 if GameSettings.high_graphics else 7
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = load("res://assets/models/%s.res" % id) as Mesh
	multi.instance_count = shells
	for index: int in shells:
		multi.set_instance_transform(index, Transform3D.IDENTITY)
	var material := ShaderMaterial.new()
	material.shader = load("res://src/perception/fur.gdshader") as Shader
	material.set_shader_parameter("shells", float(shells))
	material.set_shader_parameter("fur_length", length)
	material.set_shader_parameter("density", density)
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
