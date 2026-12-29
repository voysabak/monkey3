class_name MainMenu
extends Control
## Выбор роли. Двух остальных обезьян ведут напарники.

signal role_chosen(role: Types.Role)

const ABOUT: Dictionary[Types.Role, String] = {
	Types.Role.MUTE: "Тень\n\nСлышит крик слепой и передаёт глухой жестами. Одна видит карту. Отвлекает монстра игрушкой.\n\nНе говорит. Урон слабый.",
	Types.Role.DEAF: "Глаз-алмаз\n\nОдна видит следы, вибрации и трещину на монстре. Командует голосом. Крик монстра ей не вредит.\n\nНичего не слышит. Урон слабый.",
	Types.Role.BLIND: "Ухо и кулак\n\nВидит звуки силуэтами сквозь стены. Одна слышит, что монстр готовит удар, и кричит об этом.\n\nУрон огромный, уклоняться проще.",
}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = UiKit.theme()
	var back := TextureRect.new()
	back.texture = load("res://assets/ui/menu.jpg") as Texture2D
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.modulate = Color(0.55, 0.55, 0.6)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var content: VBoxContainer = UiKit.column(center, 12)
	var title: Label = UiKit.label(content, "THREE MONKEYS", 54)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(content, "Разлом забрал у вас зрение, слух и голос. Пройдите лабораторию втроём и решите, что с ним делать", 21, UiKit.DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var line: HBoxContainer = UiKit.row(content, 20)
	for role: Types.Role in Types.PLAYABLE_ROLES:
		_card(line, role)
	var bottom := CenterContainer.new()
	content.add_child(bottom)
	var options: VBoxContainer = UiKit.column(bottom)
	UiKit.settings(options, Types.Role.NONE)
	options.custom_minimum_size.x = 460
	var buttons: HBoxContainer = UiKit.row(options, 12)
	var graphics: Button = UiKit.button(buttons, _graphics_text(), func() -> void: pass)
	graphics.pressed.connect(func() -> void:
		GameSettings.high_graphics = not GameSettings.high_graphics
		graphics.text = _graphics_text())
	UiKit.button(buttons, "Выйти из игры", func() -> void: get_tree().quit())


func _card(parent: Node, role: Types.Role) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL, Types.ROLE_COLORS[role], 22))
	parent.add_child(panel)
	var content: VBoxContainer = UiKit.column(panel)
	var portrait := TextureRect.new()
	portrait.texture = load("res://assets/ui/portrait_%d.jpg" % role) as Texture2D
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.custom_minimum_size = Vector2(0, 160)
	content.add_child(portrait)
	content.custom_minimum_size = Vector2(390, 330)
	UiKit.label(content, Types.ROLE_NAMES[role], 32, Types.ROLE_COLORS[role])
	var about: Label = UiKit.label(content, ABOUT[role], 18)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.size_flags_vertical = SIZE_EXPAND_FILL
	UiKit.button(content, "Играть", func() -> void: role_chosen.emit(role))


func _graphics_text() -> String:
	return "Графика: красивая" if GameSettings.high_graphics else "Графика: быстрая"
