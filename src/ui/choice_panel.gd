class_name ChoicePanel
extends Control
## Кусок правды и тайный выбор финала. Каждой обезьяне разлом обещает своё.

const WHISPER: Dictionary[Types.Role, String] = {
	Types.Role.MUTE: "Разлом шепчет вам: «Ты столько всего не сказала. Открой меня — и скажешь».",
	Types.Role.DEAF: "Свет разлома складывается в буквы: «Они смеются над твоими шутками. Открой меня — и услышишь».",
	Types.Role.BLIND: "Разлом шепчет вам: «Помнишь, какого цвета бананы? Открой меня — и увидишь».",
}

var _session: Session
var _role: Types.Role
var _buttons: Array[Button] = []
var _status: Label


func setup(session: Session, role: Types.Role) -> void:
	_session = session
	_role = role
	visible = false
	var content: VBoxContainer = UiKit.centered_panel(self, false)
	content.custom_minimum_size.x = 860
	UiKit.label(content, "Кусок правды · 1 из %d" % Lore.TRUTHS_TOTAL, 32, Color(0.85, 0.6, 1.0)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wrapped(content, Lore.TRUTH, 21, UiKit.INK)
	_wrapped(content, WHISPER[role], 23, Types.ROLE_COLORS[role])
	var line: HBoxContainer = UiKit.row(content, 18)
	_option(line, "Вернуть чувства", "Разлом откроется настежь. Вы снова станете обычными обезьянками. Зло выйдет во все вселенные.", Types.Ending.RESTORE)
	_option(line, "Спасти вселенные", "Разлом закроется навсегда. Зрение, слух и голос останутся внутри.", Types.Ending.SAVE)
	_status = UiKit.label(content, "", 18, UiKit.DIM)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _wrapped(parent: Node, text: String, size_px: int, color: Color) -> void:
	var item: Label = UiKit.label(parent, text, size_px, color)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _option(parent: Node, title: String, about: String, ending: Types.Ending) -> void:
	var card: VBoxContainer = UiKit.column(parent, 10)
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	_buttons.append(UiKit.button(card, title, func() -> void: _session.request_ending(_role, ending)))
	_wrapped(card, about, 18, UiKit.DIM)


func _process(_delta: float) -> void:
	if not visible:
		return
	var voted: bool = _session.final_vote.has_voted(_role)
	for item: Button in _buttons:
		item.disabled = voted
	var parts: PackedStringArray = PackedStringArray()
	for role: Types.Role in Types.PLAYABLE_ROLES:
		parts.append("%s: %s" % [Types.ROLE_NAMES[role], "решила" if _session.final_vote.has_voted(role) else "думает"])
	_status.text = "     ".join(parts) + "\nГолоса тайные. Решают два из трёх"
