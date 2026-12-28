class_name Sculptor
extends RefCounted
## Лепит цельную модель из плавно слитых форм (поле расстояний → сетка).
## Нужен только при подготовке моделей: игра загружает готовые файлы.


class Blob:
	extends RefCounted
	var a: Vector3
	var b: Vector3
	var radius_a: float
	var radius_b: float
	## Для эллипсоида — полуоси, для капсулы — ноль.
	var radii: Vector3
	var color: Color
	var blend: float
	## Форма вырезается, а не добавляется.
	var hollow: bool = false


var _blobs: Array[Blob] = []
var _low: Vector3 = Vector3.INF
var _high: Vector3 = -Vector3.INF


## Альфа цвета — длина меха: 0 — голая кожа.
func ball(center: Vector3, radii: Vector3, color: Color, blend: float = 0.05) -> void:
	var blob := Blob.new()
	blob.a = center
	blob.radii = radii
	_add(blob, color, blend, center - radii, center + radii)


func limb(from: Vector3, to: Vector3, radius_a: float, radius_b: float, color: Color, blend: float = 0.03) -> void:
	var blob := Blob.new()
	blob.a = from
	blob.b = to
	blob.radius_a = radius_a
	blob.radius_b = radius_b
	var reach := Vector3.ONE * maxf(radius_a, radius_b)
	_add(blob, color, blend, from.min(to) - reach, from.max(to) + reach)


## Вырезает углубление: глазницы, ноздри, рваные раны. Вызывать после добавления форм.
func carve(center: Vector3, radii: Vector3, color: Color, blend: float = 0.03) -> void:
	ball(center, radii, color, blend)
	_blobs[-1].hollow = true


func _add(blob: Blob, color: Color, blend: float, low: Vector3, high: Vector3) -> void:
	blob.color = color
	blob.blend = blend
	_blobs.append(blob)
	_low = _low.min(low)
	_high = _high.max(high)


func _single(blob: Blob, p: Vector3) -> float:
	if blob.radii != Vector3.ZERO:
		var q: Vector3 = (p - blob.a) / blob.radii
		var k: float = q.length()
		var g: float = (q / blob.radii).length()
		return -minf(blob.radii.x, minf(blob.radii.y, blob.radii.z)) if g < 0.0001 else k * (k - 1.0) / g
	var axis: Vector3 = blob.b - blob.a
	var t: float = clampf((p - blob.a).dot(axis) / axis.length_squared(), 0.0, 1.0)
	return p.distance_to(blob.a + axis * t) - lerpf(blob.radius_a, blob.radius_b, t)


func _distance(p: Vector3) -> float:
	var total: float = 1.0
	for blob: Blob in _blobs:
		var d: float = _single(blob, p)
		if blob.hollow:
			var cut: float = maxf(blob.blend - absf(total + d), 0.0) / blob.blend
			total = maxf(total, -d) + cut * cut * blob.blend * 0.25
			continue
		var h: float = maxf(blob.blend - absf(total - d), 0.0) / blob.blend
		total = minf(total, d) - h * h * blob.blend * 0.25
	return total


func _color(p: Vector3) -> Color:
	var sum := Color(0, 0, 0, 0)
	var weights: float = 0.0
	for blob: Blob in _blobs:
		var weight: float = exp(-maxf(_single(blob, p), -0.02) * 90.0) * (6.0 if blob.hollow else 1.0)
		sum += blob.color * weight
		weights += weight
	return sum / weights


func build(step: float) -> ArrayMesh:
	var low: Vector3 = _low - Vector3.ONE * step * 3.0
	var size := Vector3i(((_high - low) / step).ceil()) + Vector3i.ONE * 3
	var values := PackedFloat32Array()
	values.resize(size.x * size.y * size.z)
	for z: int in size.z:
		for y: int in size.y:
			for x: int in size.x:
				values[x + size.x * (y + size.y * z)] = _distance(low + Vector3(x, y, z) * step)
	var strides: Array[int] = [1, size.x, size.x * size.y]
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var vertex_of: Dictionary[int, int] = {}
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for z: int in size.z - 1:
		for y: int in size.y - 1:
			for x: int in size.x - 1:
				var index: int = x + size.x * (y + size.y * z)
				var sum := Vector3.ZERO
				var crossings: int = 0
				for axis: int in 3:
					var u: int = (axis + 1) % 3
					var v: int = (axis + 2) % 3
					for corner: int in 4:
						var shift: int = (corner & 1) * strides[u] + (corner >> 1) * strides[v]
						var first: float = values[index + shift]
						var second: float = values[index + shift + strides[axis]]
						if (first < 0.0) != (second < 0.0):
							sum += axes[u] * (corner & 1) + axes[v] * (corner >> 1) + axes[axis] * (first / (first - second))
							crossings += 1
				if crossings == 0:
					continue
				var p: Vector3 = low + (Vector3(x, y, z) + sum / crossings) * step
				p -= _gradient(p, step) * _distance(p)
				vertex_of[index] = vertices.size()
				vertices.append(p)
				normals.append(_gradient(p, step * 0.7))
				colors.append(_color(p))
	for index: int in vertex_of:
		for axis: int in 3:
			var inside: bool = values[index] < 0.0
			if inside == (values[index + strides[axis]] < 0.0):
				continue
			var u: int = strides[(axis + 1) % 3]
			var v: int = strides[(axis + 2) % 3]
			var quad: Array[int] = [index, index - u, index - u - v, index - v]
			if not quad.all(func(cell: int) -> bool: return vertex_of.has(cell)):
				continue
			var order: Array[int] = [0, 1, 2, 0, 2, 3]
			if inside:
				order = [0, 2, 1, 0, 3, 2]
			for corner: int in order:
				indices.append(vertex_of[quad[corner]])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _gradient(p: Vector3, step: float) -> Vector3:
	return Vector3(
		_distance(p + Vector3(step, 0, 0)) - _distance(p - Vector3(step, 0, 0)),
		_distance(p + Vector3(0, step, 0)) - _distance(p - Vector3(0, step, 0)),
		_distance(p + Vector3(0, 0, step)) - _distance(p - Vector3(0, 0, step))).normalized()
