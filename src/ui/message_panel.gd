class_name MessagePanel
extends Control
## Пауза и итог матча.

signal retry_requested
signal menu_requested
signal resume_requested


func show_pause(role: Types.Role) -> void:
	var content: VBoxContainer = _reset()
	UiKit.label(content, "Пауза", 34).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.settings(content, role)
	UiKit.button(content, "Продолжить", func() -> void: resume_requested.emit())
	UiKit.button(content, "Начать заново", func() -> void: retry_requested.emit())
	UiKit.button(content, "В меню", func() -> void: menu_requested.emit())


func show_result(session: Session) -> void:
	var state: MatchState = session.match_state
	var content: VBoxContainer = _reset()
	UiKit.label(content, "Победа" if state.victory else "Поражение", 46,
			UiKit.ROUTE if state.victory else UiKit.COMBAT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(content, Hud.REASONS[state.end_reason], 22).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(content, "Убито монстров: %d из %d\nЗдоровье отряда: %d из %d\nОсталось времени: %d с" % [
		state.kills, state.rules.enemy_count, state.team_health, state.rules.team_health, int(state.time_left)], 20)
	UiKit.button(content, "Ещё раз", func() -> void: retry_requested.emit())
	UiKit.button(content, "Выбрать другую роль", func() -> void: menu_requested.emit())


func _reset() -> VBoxContainer:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	visible = true
	return UiKit.centered_panel(self)
