extends Node
## Важны ли команды глухой: слепая-бот ждёт приказов, а скрипт отдаёт их или молчит.
## Аргументы: --seed=N [--silent]

const REACTION: float = 0.25

var _session: Session
var _silent: bool = false
var _next: float = 0.0


func _ready() -> void:
	await get_tree().process_frame
	var random_seed: int = 1
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			random_seed = int(argument.trim_prefix("--seed="))
		elif argument == "--silent":
			_silent = true
	var game := Game.new()
	add_child(game)
	game.start(Types.Role.NONE, random_seed)
	_session = game.session
	for bot: BotBrain in game.bots:
		if bot.player.role == Types.Role.BLIND:
			bot.human = Types.Role.DEAF
	EventBus.match_ended.connect(func(victory: bool, _reason: StringName) -> void:
		print("COMMANDS silent=%s victory=%s kills=%d health=%d clock=%.0f" % [_silent, victory,
			_session.match_state.kills, _session.match_state.team_health, _session.clock])
		get_tree().quit())


func _physics_process(_delta: float) -> void:
	if _session == null or _silent or not _session.is_running():
		return
	var hunter: Hunter = _session.hunter
	if hunter == null or not hunter.is_alive() or not hunter.is_seen_by(Types.Role.DEAF):
		return
	if hunter.state == Hunter.State.WINDUP and hunter.target == Types.Role.BLIND:
		# Человек видит зелёное кольцо за 0,4 с и нажимает с задержкой.
		if hunter.windup_left() < 0.4 - REACTION:
			_session.request_command(Types.Role.DEAF, Types.Command.DODGE)
		return
	if _session.clock < _next:
		return
	_next = _session.clock + 0.7
	var blind: Player = _session.players[Types.Role.BLIND]
	if hunter.is_weak_from(blind.global_position) or hunter.target == Types.Role.BLIND and hunter.state == Hunter.State.CHASE:
		_session.request_command(Types.Role.DEAF, Types.Command.ATTACK)
		return
	var view: Vector3 = (hunter.global_position - _session.players[Types.Role.DEAF].global_position).normalized()
	var weak: Vector3 = hunter.weak_direction()
	var side: float = weak.dot(view.cross(Vector3.UP))
	var command: Types.Command = Types.Command.BEHIND
	if absf(side) > 0.6:
		command = Types.Command.RIGHT if side > 0.0 else Types.Command.LEFT
	_session.request_command(Types.Role.DEAF, command)
