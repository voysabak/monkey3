class_name LorePanel
extends PanelContainer
## Лист с документом. Матч не останавливает: читать у монстра на глазах — ваш выбор.

var _player: Player
var _doc: Dictionary = {}
var _title: Label
var _text: Label


func setup(human: HumanControl) -> void:
	_player = human.player
	theme = UiKit.theme()
	visible = false
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiKit.box(Color(0.93, 0.9, 0.8, 0.97), Color(0.45, 0.35, 0.2), 26))
	var content: VBoxContainer = UiKit.column(self, 10)
	content.custom_minimum_size.x = 560
	_title = UiKit.label(content, "", 27, Color(0.55, 0.1, 0.08))
	_text = UiKit.label(content, "", 21, Color(0.13, 0.12, 0.1))
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	human.use_requested.connect(toggle)


func toggle() -> void:
	var doc: Dictionary = Lore.nearest(_player.global_position)
	if visible or doc.is_empty():
		visible = false
		return
	_doc = doc
	var blind: bool = _player.role == Types.Role.BLIND
	_title.text = "Вы понюхали бумагу" if blind else doc["title"] as String
	_text.text = doc["smell" if blind else "text"] as String
	visible = true


func _process(_delta: float) -> void:
	if not visible:
		return
	reset_size()
	position = Vector2((get_viewport_rect().size.x - size.x) * 0.5, get_viewport_rect().size.y * 0.3)
	if _player.global_position.distance_to(Lore.point_of(_doc)) > 2.6 or not _player.session.is_running():
		visible = false
