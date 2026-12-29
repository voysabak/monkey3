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
	for x: int in range(15, 29):
		for y: int in range(16, 26):
			level._grid.set_point_solid(Vector2i(x, y), true)
	check(not level.find_path(level.room_center(LevelInfo.AIRLOCK), level.room_center(LevelInfo.REACTOR)).is_empty(), "восточный обход")
	check(not level.find_path(level.room_center(LevelInfo.STORAGE), level.room_center(LevelInfo.ISOLATOR)).is_empty(), "западный обход")


func test_walls_block_sight() -> void:
	var level := LevelInfo.new()
	check(not level.has_line(level.room_center(LevelInfo.STORAGE), level.room_center(LevelInfo.ISOLATOR)), "стена закрывает обзор")
	var hub: Vector3 = level.room_center(LevelInfo.HUB)
	check(level.has_line(hub, hub + Vector3(0, 0, 3)), "внутри комнаты видно")


func test_documents_can_be_reached() -> void:
	var level := LevelInfo.new()
	check_equal(Lore.placed().size(), Lore.DOCS.size(), "все документы развешаны")
	for doc: Dictionary in Lore.placed():
		var cell: Vector2i = doc["cell"]
		check(level.is_cell_walkable(cell), "к документу «%s» можно подойти" % doc["title"])
		check(not level.is_floor(cell + (doc["step"] as Vector2i)), "документ «%s» висит на стене" % doc["title"])
		check(Lore.nearest(LevelInfo.to_world(cell)) == doc, "рядом читается именно «%s»" % doc["title"])


func test_furniture_stands_on_blocked_cells() -> void:
	for cell: Vector2i in LevelInfo.FURNITURE:
		check(LevelInfo.PROPS.has(cell), "мебель в %s занимает клетку" % cell)


func test_rooms_leave_space_to_fight() -> void:
	# Середина каждой комнаты с монстром свободна: есть где разбежаться и увернуться от тарана.
	var level := LevelInfo.new()
	for id: StringName in LevelInfo.ROOMS:
		var free: int = 0
		var area: Rect2i = LevelInfo.ROOMS[id]
		for x: int in range(area.position.x, area.end.x):
			for y: int in range(area.position.y, area.end.y):
				free += int(level.is_cell_walkable(Vector2i(x, y)))
		check(free >= 60, "%s: свободно %d клеток" % [id, free])
	for corridor: Rect2i in LevelInfo.CORRIDORS:
		check(mini(corridor.size.x, corridor.size.y) >= 3, "проход не уже 6 метров")
