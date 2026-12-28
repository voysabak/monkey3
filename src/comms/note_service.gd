class_name NoteService
extends RefCounted
## Записки: глухая → получатель → ответ возвращается глухой. Третий игрок их не видит.

const MAX_LENGTH: int = 160


class Note:
	extends RefCounted
	var id: int
	var recipient: Types.Role
	var question: String
	var answer: String
	var answered: bool = false


var _notes: Array[Note] = []


func create(author: Types.Role, recipient: Types.Role, question: String) -> bool:
	if author != Types.Role.DEAF or recipient not in [Types.Role.MUTE, Types.Role.BLIND]:
		return false
	if pending_for(recipient) != null:
		return false
	var note := Note.new()
	note.id = _notes.size() + 1
	note.recipient = recipient
	note.question = question.strip_edges().left(MAX_LENGTH)
	_notes.append(note)
	EventBus.note_updated.emit(note.id)
	return true


func reply(author: Types.Role, id: int, answer: String) -> bool:
	for note: Note in _notes:
		if note.id == id and note.recipient == author and not note.answered:
			note.answer = answer.strip_edges().left(MAX_LENGTH)
			note.answered = true
			EventBus.note_updated.emit(id)
			return true
	return false


func pending_for(recipient: Types.Role) -> Note:
	for note: Note in _notes:
		if note.recipient == recipient and not note.answered:
			return note
	return null


## Записки, которые вправе прочитать эта роль.
func visible_to(role: Types.Role) -> Array[Note]:
	return _notes.filter(func(note: Note) -> bool: return role == Types.Role.DEAF or note.recipient == role)
