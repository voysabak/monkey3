class_name MessagePanel
extends Control
## Пауза и итог матча.

signal retry_requested
signal menu_requested
signal resume_requested


const BRIEFING: Dictionary[Types.Role, Array] = {
	Types.Role.MUTE: ["Вы — глаза и тень отряда",
		"Мелких монстров бейте, вас они не слышат. Карта есть только у вас — M. Глухая видит следы и говорит, куда они ведут: ведите туда.",
		"Напарники идут за вами. Остановить их — 5, позвать — 6.",
		"Слепая кричит «Сейчас ударит!» — сразу жмите 7. Глухая крика не слышит, она ждёт вашего жеста.",
		"Подкрадитесь к монстру со спины и жмите E: у Чихуна вставная челюсть, у Завхоза бейдж, у босса пластина брони. Без вас босса не пробить. Жёлтые лапки на полу — туда можно залезть, и монстры вас потеряют.",
		"Игрушка (ПКМ) за спину монстру — он отвернётся, и слепая ударит в трещину.",
		"Таран — прыгайте вбок: монстр врежется в стену. Погас свет — держитесь слепой.",
		"Завхоза удары не берут: прячьтесь в коробки (E) или заманите его в полосатый круг и дёрните рычаг.",
		"Стулья, колбы, сковородки, огнетушители: E — взять, T — бросить. Пена показывает невидимок. Добыча даёт способности: F и G."],
	Types.Role.DEAF: ["Вы — командир боя",
		"Звука нет. Зато светящиеся следы монстра видите только вы. Нажмите 7 — скажете, куда они ведут.",
		"Голубые круги на полу — шаги монстров. Их видно и сквозь стены. Невидимых Тихонь видите только вы: ставьте на них метку — Q.",
		"Босс в броне. Немая срывает пластину, и на рёбрах или спине открывается трещина. Видите её только вы — скажите слепой, с какой стороны.",
		"Слепая слушается вас: 3, 4, 5 — с какой стороны зайти, 1 — бей.",
		"Вы не слышите, что монстр готовит удар. Немая машет обеими лапами — прыгайте! Его крик вам не вредит.",
		"Таран — прыгайте вбок: монстр врежется в стену. В темноте трещины не видно: наводите слепую.",
		"Завхоза удары не берут: прячьтесь в коробки (E) или заманите его в полосатый круг и дёрните рычаг.",
		"Стулья, колбы, сковородки, огнетушители: E — взять, T — бросить. Пена показывает невидимок. Добыча даёт способности: F и G."],
	Types.Role.BLIND: ["Вы — боец",
		"Глаза не видят. Щёлкните языком (ПКМ) — эхо на миг нарисует стены.",
		"Голубая стрелка — куда зовёт глухая. Идите по ней: вверх — вперёд, вниз — назад.",
		"Кто шумит, того вы видите силуэтом даже сквозь стены. Дуги показывают, откуда звук. Красное — монстр, рыжее — мелочь. Бита сметает всех перед вами.",
		"Перед ударом он вдыхает, и слышите это только вы. Кричите — 1! Немая передаст глухой.",
		"Замах — это кольцо. Оно сжимается: ждите, пока станет зелёным, и жмите пробел.",
		"Когда гаснет свет, вы — главная: два ваших попадания его вернут.",
		"Завхоза удары не берут: прячьтесь в коробки (E) или заманите его в полосатый круг и дёрните рычаг.",
		"Стулья, колбы, сковородки, огнетушители: E — взять, T — бросить. Пена показывает невидимок. Добыча даёт способности: F и G."],
}


func show_briefing(role: Types.Role) -> void:
	var content: VBoxContainer = _reset()
	content.custom_minimum_size.x = 760
	var lines: Array = BRIEFING[role]
	UiKit.label(content, lines[0] as String, 34, Types.ROLE_COLORS[role])
	for index: int in range(1, lines.size()):
		UiKit.label(content, "%d.  %s" % [index, lines[index]], 21).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiKit.button(content, "Понятно, начинаем", func() -> void: resume_requested.emit())


func show_pause(role: Types.Role) -> void:
	var content: VBoxContainer = _reset()
	UiKit.label(content, "Пауза", 34).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.settings(content, role)
	UiKit.button(content, "Продолжить", func() -> void: resume_requested.emit())
	UiKit.button(content, "Как играть", func() -> void: show_briefing(role))
	UiKit.button(content, "Начать заново", func() -> void: retry_requested.emit())
	UiKit.button(content, "В меню", func() -> void: menu_requested.emit())


func show_result(session: Session, role: Types.Role) -> void:
	var state: MatchState = session.match_state
	if state.ending != Types.Ending.NONE:
		_show_ending(session, role)
		return
	var content: VBoxContainer = _reset()
	UiKit.label(content, "Победа" if state.victory else "Поражение", 46,
			UiKit.ROUTE if state.victory else UiKit.COMBAT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(content, Hud.REASONS[state.end_reason], 22).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(content, "Пройдено охот: %d из %d\nЗдоровье отряда: %d из %d\nОсталось времени: %d с" % [
		state.kills, state.stages.size(), state.team_health, state.rules.team_health, int(state.time_left)], 20)
	UiKit.button(content, "Ещё раз", func() -> void: retry_requested.emit())
	UiKit.button(content, "Выбрать другую роль", func() -> void: menu_requested.emit())


func _show_ending(session: Session, role: Types.Role) -> void:
	var ending: Types.Ending = session.match_state.ending
	var content: VBoxContainer = _reset()
	content.custom_minimum_size.x = 760
	UiKit.label(content, Lore.ENDING_TITLES[ending], 44, Color(0.85, 0.6, 1.0) if ending == Types.Ending.RESTORE else UiKit.ROUTE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for text: String in [Lore.ENDING_OWN[ending][role] as String, Lore.ENDING_TEXTS[ending]]:
		var item: Label = UiKit.label(content, text, 22, Types.ROLE_COLORS[role] if text != Lore.ENDING_TEXTS[ending] else UiKit.INK)
		item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var count: String = "Все три голоса совпали." if session.final_vote.unanimous else "Голоса: 2 против 1. Кто был против — выясняйте сами."
	UiKit.label(content, "%s\nЗдоровье отряда: %d из %d" % [count, session.match_state.team_health, session.match_state.rules.team_health], 18, UiKit.DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.button(content, "Ещё раз", func() -> void: retry_requested.emit())
	UiKit.button(content, "Выбрать другую роль", func() -> void: menu_requested.emit())


func _reset() -> VBoxContainer:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	visible = true
	return UiKit.centered_panel(self)
