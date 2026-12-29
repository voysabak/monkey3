class_name MapView
extends Control
## Карта немой: комнаты, проходы, товарищи. Монстров на ней нет никогда.

signal closed

var session: Session


func setup(new_session: Session) -> void:
	session = new_session
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _scale() -> float:
	return minf(size.x * 0.75 / LevelInfo.SIZE.x, size.y * 0.78 / LevelInfo.SIZE.y)


func _origin() -> Vector2:
	return (size - Vector2(LevelInfo.SIZE) * _scale()) * 0.5


func _to_map(point: Vector3) -> Vector2:
	return _origin() + Vector2(point.x, point.z) / LevelInfo.CELL * _scale()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed() \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var cell: Vector2 = ((event as InputEventMouseButton).position - _origin()) / _scale()
		var point := Vector3(cell.x * LevelInfo.CELL, 0, cell.y * LevelInfo.CELL)
		if session.request_route_marker(Types.Role.MUTE, point):
			closed.emit()
		accept_event()


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var unit: float = _scale()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.05, 0.93))
	for area: Rect2i in LevelInfo.CORRIDORS:
		draw_rect(Rect2(_origin() + Vector2(area.position) * unit, Vector2(area.size) * unit), Color(0.2, 0.24, 0.25))
	for id: StringName in LevelInfo.ROOMS:
		var area: Rect2i = LevelInfo.ROOMS[id]
		var rect := Rect2(_origin() + Vector2(area.position) * unit, Vector2(area.size) * unit)
		draw_rect(rect, LevelInfo.ROOM_COLORS[id].darkened(0.68))
		draw_rect(rect, LevelInfo.ROOM_COLORS[id], false, 2.0)
	for cell: Vector2i in LevelInfo.PROPS:
		draw_rect(Rect2(_origin() + (Vector2(cell) + Vector2.ONE * 0.12) * unit, Vector2.ONE * unit * 0.76), Color(0, 0, 0, 0.45))
	for vent: Array in LevelInfo.VENTS:
		draw_dashed_line(_to_map(LevelInfo.to_world(vent[0] as Vector2i)), _to_map(LevelInfo.to_world(vent[1] as Vector2i)), Color(UiKit.ROUTE, 0.5), 3.0, 9.0)
	for index: int in LevelInfo.TRAPS.size():
		draw_arc(_to_map(TrapService.center(index)), unit * 1.2, 0, TAU, 24, Color(1.0, 0.78, 0.1), 3.0, true)
		draw_line(_to_map(TrapService.center(index)), _to_map(TrapService.lever(index)), Color(1.0, 0.78, 0.1, 0.5), 2.0)
		draw_circle(_to_map(TrapService.lever(index)), unit * 0.25, Color(1.0, 0.3, 0.15))
	for cell: Vector2i in LevelInfo.BOXES:
		draw_rect(Rect2(_to_map(LevelInfo.to_world(cell)) - Vector2.ONE * unit * 0.3, Vector2.ONE * unit * 0.6), Color(0.8, 0.6, 0.35))
	for cell: Vector2i in LevelInfo.PERCHES:
		draw_circle(_to_map(LevelInfo.to_world(cell)), unit * 0.22, UiKit.ROUTE)
	for id: StringName in LevelInfo.ROOMS:
		var area: Rect2i = LevelInfo.ROOMS[id]
		var title: String = LevelInfo.ROOM_NAMES[id]
		var middle: Vector2 = _origin() + (Vector2(area.position) + Vector2(area.size) * 0.5) * unit
		var width: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		draw_string(font, middle - Vector2(width * 0.5, -6), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, LevelInfo.ROOM_COLORS[id])
	if session.markers.is_active(Types.MarkerKind.ROUTE):
		draw_arc(_to_map(session.markers.positions[Types.MarkerKind.ROUTE]), 11, 0, TAU, 24, UiKit.ROUTE, 4.0, true)
	for player: Player in session.players.values():
		var spot: Vector2 = _to_map(player.global_position)
		var ahead := Vector2(player.forward().x, player.forward().z)
		var side: Vector2 = ahead.orthogonal()
		draw_colored_polygon(PackedVector2Array([spot + ahead * 14, spot - ahead * 9 + side * 9, spot - ahead * 9 - side * 9]),
				Types.ROLE_COLORS[player.role])
	draw_string(font, Vector2(40, size.y - 28), "Клик — поставить зелёную метку     M — закрыть     Точки — куда залезть, пунктир — вентиляция, круги — ловушки, квадраты — коробки", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiKit.DIM)
