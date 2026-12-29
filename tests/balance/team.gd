extends Node
## Нужна ли боссу вся тройка: бой ботов полным составом или без одной роли.
## Аргументы: --seed=N [--without=1..3]. Без роли — её обезьяна стоит в шлюзе и ничего не делает.

const LIMIT: float = 150.0

var _session: Session
var _missing: Types.Role = Types.Role.NONE
var _start_health: int = 0
var _done: bool = false


func _ready() -> void:
	await get_tree().process_frame
	var random_seed: int = 1
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			random_seed = int(argument.trim_prefix("--seed="))
		elif argument.begins_with("--without="):
			_missing = int(argument.trim_prefix("--without=")) as Types.Role
	var game := Game.new()
	add_child(game)
	game.start(Types.Role.NONE, random_seed)
	_session = game.session
	TestWorld.skip_to_hunter(_session)
	# К боссу отряд приходит с двумя улучшениями.
	for index: int in 2:
		_session.stats.apply_upgrade(Types.PLAYABLE_ROLES[(random_seed + index) % 3])
	for bot: BotBrain in game.bots:
		if bot.player.role == _missing:
			bot.queue_free()
		else:
			bot.player.global_position = _session.hunter.global_position + Vector3((bot.player.role - 2) * 2.0, 0, 7.0)
	_start_health = _session.match_state.team_health


func _physics_process(_delta: float) -> void:
	if _session == null or _done:
		return
	var hunter: Hunter = _session.hunter
	if hunter.is_alive() and _session.is_running() and _session.clock < LIMIT:
		if hunter.state == Hunter.State.PATROL:
			hunter._notice(Types.Role.BLIND if _missing != Types.Role.BLIND else Types.Role.DEAF)
		return
	_done = true
	print("TEAM without=%d win=%s boss=%d team=%d clock=%.0f" % [_missing, not hunter.is_alive(), hunter.health, _session.match_state.team_health, _session.clock])
	get_tree().quit()
