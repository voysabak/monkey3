class_name VotePanel
extends Control
## Голосование: эффект для каждой роли и кто уже решил.

var _session: Session
var _role: Types.Role
var _buttons: Array[Button] = []
var _status: Label
var _effects: Dictionary[Types.Role, Label] = {}


func setup(session: Session, role: Types.Role) -> void:
	_session = session
	_role = role
	visible = false
	var content: VBoxContainer = UiKit.centered_panel(self)
	UiKit.label(content, "Вирус в добыче даёт силу. Кому?", 32).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var line: HBoxContainer = UiKit.row(content, 18)
	for choice: Types.Role in Types.PLAYABLE_ROLES:
		var card: VBoxContainer = UiKit.column(line, 10)
		card.custom_minimum_size.x = 320
		UiKit.label(card, Types.ROLE_NAMES[choice], 26, Types.ROLE_COLORS[choice]).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_effects[choice] = UiKit.label(card, "", 18)
		_effects[choice].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_effects[choice].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_effects[choice].custom_minimum_size.y = 170
		_buttons.append(UiKit.button(card, "Голосовать", func() -> void:
			_session.request_vote(_role, choice)))
	_status = UiKit.label(content, "", 18, UiKit.DIM)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func open() -> void:
	visible = true
	for choice: Types.Role in _effects:
		_effects[choice].text = _session.stats.describe_upgrade(choice)


func _process(_delta: float) -> void:
	if not visible:
		return
	var voted: bool = _session.votes.has_voted(_role)
	for item: Button in _buttons:
		item.disabled = voted
	var parts: PackedStringArray = PackedStringArray()
	for role: Types.Role in Types.PLAYABLE_ROLES:
		parts.append("%s: %s" % [Types.ROLE_NAMES[role], "решила" if _session.votes.has_voted(role) else "думает"])
	_status.text = "     ".join(parts) + "\nМожно и за себя. Все за разных — решит жребий"
