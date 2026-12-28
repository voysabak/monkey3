class_name MainMenu
extends Control
## Выбор роли. Двух остальных обезьян ведут напарники.

signal role_chosen(role: Types.Role)

const ABOUT: Dictionary[Types.Role, String] = {
	Types.Role.MUTE: "Навигатор\n\nВидит и слышит, но молчит. Только у неё есть карта. Ведёт отряд жестами и зелёной меткой.\n\nУрон слабый.",
	Types.Role.DEAF: "Координатор боя\n\nВидит, но не слышит ничего. Ставит красную метку на монстра и пишет записки.\n\nУрон слабый.",
	Types.Role.BLIND: "Боец\n\nНе видит. Слушает мир и подсказки глухой, а эхо на миг показывает стены.\n\nУрон огромный, уклоняться проще.",
}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = UiKit.theme()
	var back := ColorRect.new()
	back.color = Color(0.035, 0.045, 0.05)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var content: VBoxContainer = UiKit.column(center, 20)
	var title: Label = UiKit.label(content, "THREE MONKEYS", 68)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(content, "Убейте трёх монстров, поделите добычу и вернитесь в шлюз втроём", 21, UiKit.DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var line: HBoxContainer = UiKit.row(content, 20)
	for role: Types.Role in Types.PLAYABLE_ROLES:
		_card(line, role)
	var bottom := CenterContainer.new()
	content.add_child(bottom)
	var options: VBoxContainer = UiKit.column(bottom)
	UiKit.settings(options, Types.Role.NONE)
	UiKit.button(options, "Выйти из игры", func() -> void: get_tree().quit())


func _card(parent: Node, role: Types.Role) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL, Types.ROLE_COLORS[role], 22))
	parent.add_child(panel)
	var content: VBoxContainer = UiKit.column(panel)
	content.custom_minimum_size = Vector2(300, 330)
	UiKit.label(content, Types.ROLE_NAMES[role], 32, Types.ROLE_COLORS[role])
	var about: Label = UiKit.label(content, ABOUT[role], 18)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.size_flags_vertical = SIZE_EXPAND_FILL
	UiKit.button(content, "Играть", func() -> void: role_chosen.emit(role))
