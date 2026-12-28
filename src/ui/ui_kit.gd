class_name UiKit
extends RefCounted
## Общий вид кнопок, панелей и текста.

const INK: Color = Color(0.93, 0.94, 0.9)
const DIM: Color = Color(0.93, 0.94, 0.9, 0.6)
const PANEL: Color = Color(0.06, 0.075, 0.085, 0.95)
const ROUTE: Color = Color(0.3, 1.0, 0.45)
const COMBAT: Color = Color(1.0, 0.25, 0.2)

static var _theme: Theme


static func theme() -> Theme:
	if _theme != null:
		return _theme
	_theme = Theme.new()
	_theme.default_font_size = 20
	_theme.set_color("font_color", "Label", INK)
	_theme.set_stylebox("panel", "PanelContainer", box(PANEL, Color(1, 1, 1, 0.12), 28))
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var fill: Color = {"normal": Color(0.15, 0.18, 0.2), "hover": Color(0.24, 0.28, 0.31),
			"pressed": Color(0.1, 0.12, 0.13), "disabled": Color(0.1, 0.11, 0.12), "focus": Color.TRANSPARENT}[state]
		var line: Color = Color(1, 1, 1, 0.5) if state == "focus" else Color(1, 1, 1, 0.12)
		_theme.set_stylebox(state, "Button", box(fill, line, 14))
	_theme.set_stylebox("normal", "TextEdit", box(Color(0.94, 0.9, 0.78), Color.TRANSPARENT, 12))
	_theme.set_stylebox("focus", "TextEdit", box(Color.TRANSPARENT, Color(0.4, 0.3, 0.1), 12))
	_theme.set_color("font_color", "TextEdit", Color(0.15, 0.12, 0.08))
	_theme.set_color("caret_color", "TextEdit", Color(0.15, 0.12, 0.08))
	_theme.set_color("font_placeholder_color", "TextEdit", Color(0.15, 0.12, 0.08, 0.5))
	return _theme


static func box(fill: Color, line: Color, margin: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = line
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(margin)
	return style


static func label(parent: Node, text: String, size: int = 20, color: Color = INK) -> Label:
	var item := Label.new()
	item.text = text
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", color)
	parent.add_child(item)
	return item


static func button(parent: Node, text: String, action: Callable) -> Button:
	var item := Button.new()
	item.text = text
	item.pressed.connect(action)
	parent.add_child(item)
	return item


static func column(parent: Node, gap: int = 14) -> VBoxContainer:
	var item := VBoxContainer.new()
	item.add_theme_constant_override("separation", gap)
	parent.add_child(item)
	return item


static func row(parent: Node, gap: int = 14) -> HBoxContainer:
	var item := HBoxContainer.new()
	item.add_theme_constant_override("separation", gap)
	parent.add_child(item)
	return item


## Панель по центру экрана; возвращает колонку для содержимого.
static func centered_panel(parent: Control, dim: bool = true) -> VBoxContainer:
	parent.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.theme = theme()
	if dim:
		var shade := ColorRect.new()
		shade.color = Color(0, 0, 0, 0.55)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		parent.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	return column(panel)


static func slider(parent: Node, text: String, value: float, low: float, high: float, changed: Callable) -> void:
	var line: HBoxContainer = row(parent)
	label(line, text, 18).custom_minimum_size.x = 210
	var item := HSlider.new()
	item.min_value = low
	item.max_value = high
	item.step = 0.05
	item.value = value
	item.custom_minimum_size = Vector2(260, 28)
	item.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	item.value_changed.connect(changed)
	line.add_child(item)


static func settings(parent: Node, human: Types.Role) -> void:
	slider(parent, "Чувствительность мыши", GameSettings.mouse_sensitivity, 0.2, 3.0, func(value: float) -> void:
		GameSettings.mouse_sensitivity = value
		GameSettings.save_file())
	slider(parent, "Громкость", GameSettings.volume, 0.0, 1.0, func(value: float) -> void:
		GameSettings.volume = value
		WorldAudio.apply_volume(human)
		GameSettings.save_file())
