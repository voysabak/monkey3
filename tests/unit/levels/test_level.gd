extends TestCase


func test_every_room_reaches_airlock() -> void:
	var level := LevelInfo.new()
	var exit: Vector3 = level.room_center(LevelInfo.AIRLOCK)
	for id: StringName in LevelInfo.ROOMS:
		check(not level.find_path(level.room_center(id), exit).is_empty(), "путь из %s в шлюз" % id)


func test_no_isolated_cells() -> void:
	var level := LevelInfo.new()
	var start: Vector3 = level.room_center(LevelInfo.AIRLOCK)
	for x: int in LevelInfo.SIZE.x:
		for y: int in LevelInfo.SIZE.y:
			var cell := Vector2i(x, y)
			if level.is_cell_walkable(cell):
				check(not level.find_path(start, LevelInfo.to_world(cell)).is_empty(), "клетка %s достижима" % cell)


func test_loops_give_a_detour() -> void:
	# Если перекрыть узел, шлюз и изолятор теряют прямую связь, но реактор остаётся доступен в обход.
	var level := LevelInfo.new()
	for x: int in range(11, 19):
		for y: int in range(11, 17):
			level._grid.set_point_solid(Vector2i(x, y), true)
	check(not level.find_path(level.room_center(LevelInfo.AIRLOCK), level.room_center(LevelInfo.REACTOR)).is_empty(), "восточный обход")
	check(not level.find_path(level.room_center(LevelInfo.STORAGE), level.room_center(LevelInfo.ISOLATOR)).is_empty(), "западный обход")


func test_walls_block_sight() -> void:
	var level := LevelInfo.new()
	check(not level.has_line(level.room_center(LevelInfo.STORAGE), level.room_center(LevelInfo.ISOLATOR)), "стена закрывает обзор")
	var hub: Vector3 = level.room_center(LevelInfo.HUB)
	check(level.has_line(hub, hub + Vector3(0, 0, 3)), "внутри комнаты видно")
