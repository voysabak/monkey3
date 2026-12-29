extends Node
## Путь живого игрока: настоящие события клавиатуры и нажатия кнопок, все три роли или одна: --role=1..3.

const SCREEN_WAIT: float = 0.1

var _main: Node
var _failed: int = 0
var _checks: int = 0


func _ready() -> void:
	await get_tree().process_frame
	_main = (load("res://src/core/main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_main)
	for role: Types.Role in Types.PLAYABLE_ROLES:
		if not OS.get_cmdline_user_args().has("--role=%d" % role) and not OS.get_cmdline_user_args().is_empty():
			continue
		await _play(role)
	print("FLOW checks=%d failed=%d" % [_checks, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _play(role: Types.Role) -> void:
	var title: String = Types.ROLE_NAMES[role]
	await _press_button("Играть", role - 1)
	var game: Game = _main.get("_game")
	_check(game != null and game.human_role == role, title + ": матч начался")
	_check(get_tree().paused and game.message.visible, title + ": подсказка перед матчем")
	await _press_button("Понятно, начинаем")
	_check(not get_tree().paused, title + ": матч пошёл")
	var me: Player = game.session.players[role]
	var before: Vector3 = me.global_position
	_hold(KEY_W, true)
	await _wait(0.6)
	_hold(KEY_W, false)
	_check(me.global_position.distance_to(before) > 1.0, title + ": W двигает")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	await _wait(SCREEN_WAIT)
	_check(me.attack_cooldown_left() > 0.0, title + ": ЛКМ бьёт")
	await _tap(KEY_SPACE)
	_check(me.dodge_cooldown_left() > 0.0, title + ": пробел уклоняется")
	await _tap(KEY_M)
	_check(game.map.visible == (role == Types.Role.MUTE), title + ": карта только у немой")
	if role == Types.Role.MUTE:
		await _tap(KEY_ESCAPE)
		_check(not game.map.visible and not get_tree().paused, "Esc закрывает карту")
		await _tap(KEY_5)
		_check(me.gesture == Types.Gesture.STOP and me.gesture_until > game.session.clock, "жест «стоп»")
		me.pitch = -0.3
		await _tap(KEY_Q)
		_check(game.session.markers.is_active(Types.MarkerKind.ROUTE), "Q ставит зелёную метку")
		await _tap(KEY_7)
		_check(me.gesture == Types.Gesture.DANGER, "жест «берегись»")
	game.session.armory.spawn(&"pan", me.global_position)
	await _tap(KEY_E)
	_check(game.session.armory.held.has(role), title + ": E берёт оружие")
	await _tap(KEY_T)
	# Все виды шума рисуются без ошибок.
	for source: StringName in [&"thing", &"lever", &"m101", &"hunter", &"lure", &"loot", &"rift"]:
		EventBus.noise_made.emit(source, me.global_position + Vector3(2, 0, 0), 1.0)
	await _wait(SCREEN_WAIT)
	_check(not game.session.armory.held.has(role), title + ": T бросает")
	if role == Types.Role.MUTE:
		var stood: Vector3 = me.global_position
		me.global_position = LevelInfo.to_world(Vector2i(3, 4))
		await _tap(KEY_E)
		await _wait(0.6)
		_check(me.climber.place == Climber.Place.PERCH, "E — залезла на шкаф")
		await _tap(KEY_E)
		await _wait(0.6)
		_check(not me.climber.is_up(), "E — спрыгнула")
		me.global_position = stood
		await _tap(KEY_R)
		_check(game.session.lure.is_active(), "R бросает игрушку")
	elif role == Types.Role.DEAF:
		await _tap(KEY_2)
		_check(game.session.players[Types.Role.BLIND].dodge_cooldown_left() > 0.0, "команда 2: слепая уклоняется")
		await _tap(KEY_7)
		_check(game.hud._speech.begins_with("Следы ведут"), "7 говорит, куда ведут следы")
	else:
		await _tap(KEY_Q)
		_check(game.session.echo_cooldown_left() > 0.0, "Q включает эхо")
		await _tap(KEY_1)
		_check(game.hud._speech == "СЕЙЧАС УДАРИТ!", "1 кричит об атаке")
	await _read(game, role, title)
	await _notes(game, role)
	await _pause(game, title)
	await _win(game, role, title)


func _read(game: Game, role: Types.Role, title: String) -> void:
	var me: Player = game.session.players[role]
	var before: Vector3 = me.global_position
	me.global_position = Lore.point_of(Lore.placed()[0])
	var panel: LorePanel = _find(game, func(node: Node) -> bool: return node is LorePanel) as LorePanel
	await _tap(KEY_E)
	_check(panel.visible, title + ": E открывает документ")
	_check(panel._text.text == Lore.DOCS[0]["smell" if role == Types.Role.BLIND else "text"], title + ": слепая нюхает, остальные читают")
	await _tap(KEY_E)
	_check(not panel.visible, title + ": второй E закрывает документ")
	me.global_position = before


func _notes(game: Game, role: Types.Role) -> void:
	if role != Types.Role.DEAF:
		game.session.request_note(Types.Role.DEAF, role, "Где ты?")
	await _tap(KEY_N)
	_check(game.notes.visible, "N открывает записки")
	var field: TextEdit = _find(game.notes, func(node: Node) -> bool: return node is TextEdit) as TextEdit
	field.text = "тут"
	await _press_button("Отдать: слепая" if role == Types.Role.DEAF else "Вернуть глухой")
	_check(not game.notes.visible, "записка отправлена, экран закрыт")
	var note: NoteService.Note = game.session.notes.visible_to(Types.Role.DEAF)[-1]
	_check(note.question == "тут" if role == Types.Role.DEAF else note.answer == "тут", "текст дошёл")
	await _tap(KEY_N)
	await _tap(KEY_ESCAPE)
	_check(not game.notes.visible, "Esc закрывает записки")


func _pause(game: Game, title: String) -> void:
	await _tap(KEY_ESCAPE)
	_check(get_tree().paused and game.message.visible, title + ": Esc ставит паузу")
	var clock: float = game.session.clock
	await _wait(0.3)
	_check(is_equal_approx(clock, game.session.clock), title + ": время стоит")
	await _tap(KEY_ESCAPE)
	_check(not get_tree().paused and not game.message.visible, title + ": Esc снимает паузу")


func _win(game: Game, role: Types.Role, title: String) -> void:
	var session: Session = game.session
	var me: Player = session.players[role]
	for number: int in 3:
		for monster: Monster in session.monsters():
			monster.receive_hit(Types.Role.BLIND, 50000)
		_check(session.has_loot(), "%s: охота %d закончена" % [title, number + 1])
		me.global_position = session.loot_position
		await _tap(KEY_E)
		_check(game.vote.visible, title + ": голосование открылось")
		await _press_button("Голосовать", role - 1)
		for attempt: int in 60:
			if session.match_state.phase != Types.Phase.VOTING:
				break
			if not session.votes.has_voted(role):
				await _press_button("Голосовать", role - 1)
			await _wait(0.5)
		_check(session.stats.get_level(role) == number + 1, title + ": боты согласились с выбором")
		if number < 2:
			await _tap(KEY_F if number == 0 else KEY_G)
			var ability: StringName = AbilityService.info(role, number).id
			_check(session.abilities.cooldown_left(ability) > 0.0, "%s: способность %s работает" % [title, ability])
	_check(session.match_state.phase == Types.Phase.EVACUATION, title + ": эвакуация")
	me.global_position = session.level.room_center(LevelInfo.AIRLOCK)
	for attempt: int in 120:
		if session.match_state.phase != Types.Phase.EVACUATION:
			break
		await _wait(0.5)
	_check(game.choice.visible, title + ": боты сами дошли до шлюза, выбор у разлома")
	var restore: bool = role == Types.Role.DEAF
	await _press_button("Вернуть чувства" if restore else "Спасти вселенные")
	for attempt: int in 40:
		if game.message.visible:
			break
		await _wait(0.25)
	_check(session.match_state.ending == (Types.Ending.RESTORE if restore else Types.Ending.SAVE), title + ": финал тот, что выбрал игрок")
	_check(game.message.visible, title + ": экран итога")
	await _press_button("Ещё раз")
	var again: Game = _main.get("_game")
	_check(again != game and again.human_role == role and again.session.match_state.kills == 0, title + ": новый матч чист")
	again.session.match_state.damage_team(9)
	await _wait(SCREEN_WAIT)
	await _press_button("Выбрать другую роль")
	_check(_main.get("_menu") != null and _main.get("_game") == null, title + ": вернулись в меню")


func _press_button(text: String, index: int = 0) -> void:
	var found: Array[Button] = []
	_collect(_main, text, found)
	if index >= found.size():
		_check(false, "кнопка «%s» найдена" % text)
		return
	if not found[index].disabled:
		found[index].pressed.emit()
	await _wait(SCREEN_WAIT)


func _collect(node: Node, text: String, found: Array[Button]) -> void:
	if node is Button and (node as Button).text == text and (node as Button).is_visible_in_tree():
		found.append(node as Button)
	for child: Node in node.get_children():
		_collect(child, text, found)


func _find(node: Node, test: Callable) -> Node:
	if test.call(node):
		return node
	for child: Node in node.get_children():
		var result: Node = _find(child, test)
		if result != null:
			return result
	return null


func _tap(key: Key) -> void:
	_hold(key, true)
	await _wait(SCREEN_WAIT)
	_hold(key, false)
	await _wait(SCREEN_WAIT)


func _hold(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failed += 1
		printerr("FAIL ", message)
