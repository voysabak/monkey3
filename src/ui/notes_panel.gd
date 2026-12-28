class_name NotesPanel
extends Control
## Записки. Глухая пишет и читает ответы, остальные отвечают.

signal closed

var _session: Session
var _role: Types.Role
var _content: VBoxContainer


func setup(session: Session, role: Types.Role) -> void:
	_session = session
	_role = role
	visible = false
	_content = UiKit.centered_panel(self)
	_content.custom_minimum_size.x = 620


func open() -> void:
	visible = true
	for child: Node in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	UiKit.label(_content, "Записки", 30)
	if _role == Types.Role.DEAF:
		_build_author()
	else:
		_build_recipient()
	var history: Array[NoteService.Note] = _session.notes.visible_to(_role)
	history.reverse()
	for note: NoteService.Note in history.slice(0, 3):
		var text: String = "%s: «%s»\n→ %s" % [Types.ROLE_NAMES[note.recipient],
				note.question if note.question != "" else "пустая записка",
				"«%s»" % note.answer if note.answered else "ждём ответа"]
		UiKit.label(_content, text, 18, UiKit.DIM).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiKit.button(_content, "Закрыть", func() -> void: closed.emit())


func _build_author() -> void:
	var field: TextEdit = _field("Вопрос. Можно оставить пустым.")
	var line: HBoxContainer = UiKit.row(_content)
	for recipient: Types.Role in [Types.Role.MUTE, Types.Role.BLIND]:
		var item: Button = UiKit.button(line, "Отдать: %s" % Types.ROLE_NAMES[recipient].to_lower(), func() -> void:
			if _session.request_note(_role, recipient, field.text):
				closed.emit())
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.disabled = _session.notes.pending_for(recipient) != null


func _build_recipient() -> void:
	var note: NoteService.Note = _session.notes.pending_for(_role)
	if note == null:
		UiKit.label(_content, "Новых записок нет. Их выдаёт глухая.", 20)
		return
	var question: String = note.question if note.question != "" else "(пустая записка)"
	UiKit.label(_content, "Глухая: %s" % question, 22, Types.ROLE_COLORS[Types.Role.DEAF]).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var field: TextEdit = _field("Ваш ответ")
	UiKit.button(_content, "Вернуть глухой", func() -> void:
		if _session.request_reply(_role, note.id, field.text):
			closed.emit())


func _field(placeholder: String) -> TextEdit:
	var field := TextEdit.new()
	field.placeholder_text = placeholder
	field.custom_minimum_size.y = 110
	field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_content.add_child(field)
	field.grab_focus.call_deferred()
	return field
