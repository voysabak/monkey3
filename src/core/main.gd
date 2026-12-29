extends Node
## Точка входа: меню ↔ матч.
## Аргументы после --: smoke — проверка запуска; autoplay [seed=N] — матч без человека.

var _menu: MainMenu
var _game: Game


func _ready() -> void:
	print("THREE MONKEYS %s: started" % ProjectSettings.get_setting("application/config/version"))
	GameSettings.load_file()
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if "--smoke" in arguments:
		var voice: bool = ClassDB.class_exists(&"TwovoipOpusEncoder")
		var steam: bool = Engine.has_singleton(&"Steam")
		print("smoke: voice=%s steam=%s" % [voice, steam])
		get_tree().quit(0 if voice and steam else 1)
		return
	if "--autoplay" in arguments:
		_autoplay(arguments)
		return
	_open_menu()


func _open_menu() -> void:
	_close_all()
	_menu = MainMenu.new()
	_menu.role_chosen.connect(_play)
	add_child(_menu)
	WorldAudio.apply_volume(Types.Role.NONE)


func _play(role: Types.Role) -> void:
	_close_all()
	_game = Game.new()
	add_child(_game)
	_game.retry.connect(func() -> void: _play(role))
	_game.finished_to_menu.connect(_open_menu)
	_game.start(role)


func _close_all() -> void:
	for screen: Node in [_menu, _game]:
		if is_instance_valid(screen):
			remove_child(screen)
			screen.queue_free()
	_menu = null
	_game = null


func _autoplay(arguments: PackedStringArray) -> void:
	var random_seed: int = 1
	for argument: String in arguments:
		if argument.begins_with("--seed="):
			random_seed = int(argument.trim_prefix("--seed="))
	_game = Game.new()
	add_child(_game)
	_game.start(Types.Role.NONE, random_seed)
	var tally: Dictionary[String, int] = {"attacks": 0, "dodged": 0, "crits": 0}
	EventBus.enemy_attack_resolved.connect(func(_id: int, _target: Types.Role, avoided: bool) -> void:
		tally["attacks"] += 1
		tally["dodged"] += int(avoided))
	EventBus.enemy_windup_started.connect(func(_id: int, _target: Types.Role, _time: float) -> void:
		var used: String = "#" + _game.session.hunter.attack_id
		tally[used] = tally.get(used, 0) + 1)
	EventBus.critter_bit.connect(func(_id: int, _target: Types.Role, avoided: bool) -> void:
		tally["bites"] = tally.get("bites", 0) + int(not avoided))
	EventBus.enemy_critical.connect(func(_id: int, _by: Types.Role) -> void: tally["crits"] += 1)
	EventBus.match_ended.connect(func(victory: bool, reason: StringName) -> void:
		var state: MatchState = _game.session.match_state
		print("MATCH seed=%d victory=%s reason=%s kills=%d health=%d clock=%.0f %s" % [
			random_seed, victory, reason, state.kills, state.team_health, _game.session.clock, tally])
		get_tree().quit(0))
