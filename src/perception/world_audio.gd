class_name WorldAudio
extends Node3D
## Озвучивает события матча. Глухая не слышит ничего: общий звук выключен целиком.

const STEP_LENGTH: float = 2.1
const WINDUP_SOUNDS: Dictionary[StringName, StringName] = {
	&"sneeze": &"inhale", &"leap": &"crouch", &"tongue": &"tongue", &"darkness": &"darkness",
	&"charge": &"charge", &"roar": &"roar", &"stomp": &"crouch",
}
const HIT_SOUNDS: Dictionary[StringName, StringName] = {&"sneeze": &"sneeze", &"tongue": &"hit", &"swipe": &"boomerang", &"throw": &"barrel", &"charge": &"heavy_hit", &"roar": &"roar"}

var _session: Session
var _human: Types.Role
var _steps: Dictionary[Node3D, float] = {}
var _growl: AudioStreamPlayer3D
var _loot: AudioStreamPlayer3D
var _next_growl: float = 0.0
var _next_cymbal: float = 0.0
var _next_heart: float = 0.0
var _next_loot: float = 0.0
var _next_tick: float = 0.0
var _was_fighting: bool = false
var _next_beep: Dictionary[Types.MarkerKind, float] = {}


func setup(session: Session, human: Types.Role) -> void:
	_session = session
	_human = human
	_growl = _loop(&"growl", 24.0)
	_loot = _loop(&"loot", 16.0)
	var ambience := AudioStreamPlayer.new()
	ambience.stream = SoundBank.sound(&"ambience")
	ambience.volume_db = -14.0
	add_child(ambience)
	ambience.play()
	_connect_events()
	apply_volume(human)


static func apply_volume(human: Types.Role) -> void:
	AudioServer.set_bus_mute(0, human == Types.Role.DEAF)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, GameSettings.volume)))


func _connect_events() -> void:
	EventBus.player_attacked.connect(func(role: Types.Role, hit: bool) -> void:
		var id: StringName = (&"heavy_hit" if role == Types.Role.BLIND else &"hit") if hit else &"swing"
		_at_player(id, role))
	EventBus.player_dodged.connect(func(role: Types.Role) -> void: _at_player(&"dodge", role))
	EventBus.enemy_inhaled.connect(func(_id: int, _seconds: float) -> void:
		if _human == Types.Role.BLIND:
			_play(&"breath", _session.hunter.global_position, 8.0))
	EventBus.enemy_windup_started.connect(func(_id: int, _target: Types.Role, _time: float) -> void:
		# Момент атаки слышит только слепая.
		if _human == Types.Role.BLIND:
			_play(WINDUP_SOUNDS.get(_session.hunter.attack_id, &"windup"), _session.hunter.global_position, 6.0))
	EventBus.enemy_attack_resolved.connect(func(_id: int, target: Types.Role, avoided: bool) -> void:
		if target == _session.hunter.target:
			_play(HIT_SOUNDS.get(_session.hunter.attack_id, &"slam"), _session.hunter.global_position, 5.0)
		if not avoided:
			_at_player(&"hurt", target))
	EventBus.ability_used.connect(func(id: StringName, _role: Types.Role, point: Vector3) -> void: _play(id, point, 3.0))
	EventBus.enemy_stunned.connect(func(_id: int, kind: StringName, _seconds: float) -> void:
		if kind == &"crash":
			_play(&"crash", _session.hunter.global_position, 8.0)
		if kind == &"slip":
			_play(&"slam", _session.hunter.global_position, 4.0))
	EventBus.lights_restored.connect(func() -> void: _at_player(&"light", Types.Role.BLIND))
	EventBus.player_knocked.connect(func(role: Types.Role, _push: Vector3) -> void: _at_player(&"dodge", role))
	EventBus.enemy_critical.connect(func(_id: int, _by: Types.Role) -> void:
		_play(&"critical", _session.hunter.global_position, 5.0))
	EventBus.enemy_enraged.connect(func(_id: int) -> void:
		_play(&"death", _session.hunter.global_position, 8.0))
	EventBus.weapon_struck.connect(func(kind: StringName, point: Vector3) -> void:
		_play(&"bonk" if kind == &"pan" else &"crack", point, 2.0)
		EventBus.noise_made.emit(&"thing", point, 0.8))
	EventBus.weapon_broken.connect(func(kind: StringName, point: Vector3) -> void: _play(&"shatter" if kind == &"flask" else &"crack", point, 4.0))
	EventBus.foam_sprayed.connect(func(role: Types.Role) -> void: _at_player(&"foam", role))
	EventBus.weapon_thrown.connect(func(role: Types.Role, _kind: StringName) -> void: _at_player(&"swing", role))
	EventBus.armor_torn.connect(func(_id: int) -> void: _play(&"crash", _session.hunter.global_position, 5.0))
	EventBus.armor_grown.connect(func(_id: int) -> void: _play(&"crack", _session.hunter.global_position, 3.0))
	EventBus.noise_made.connect(func(source: StringName, point: Vector3, _loudness: float) -> void:
		if source == &"rift":
			_play(&"rift", point, 2.0))
	EventBus.match_ended.connect(func(_won: bool, reason: StringName) -> void:
		if reason in [&"restored", &"saved"]:
			_play(&"roar" if reason == &"restored" else &"light", _session.rift_point(), 6.0))
	EventBus.trap_fired.connect(func(index: int) -> void:
		var kind: StringName = LevelInfo.TRAPS[index][0]
		_play({&"crane": &"crash", &"current": &"zap", &"frost": &"foam"}[kind] as StringName, TrapService.center(index), 7.0)
		EventBus.noise_made.emit(&"thing", TrapService.center(index), 2.0))
	EventBus.monster_robbed.connect(func(id: int, _what: StringName) -> void: _at_critter(&"squeak", id, 2.0))
	EventBus.critter_noticed.connect(func(id: int) -> void: _at_critter(&"squeak", id, 0.0))
	EventBus.critter_windup.connect(func(id: int, _target: Types.Role, _seconds: float) -> void: _at_critter(&"sniff", id, 2.0))
	EventBus.critter_bit.connect(func(id: int, target: Types.Role, avoided: bool) -> void:
		_at_critter(&"bite", id, 2.0)
		if not avoided:
			_at_player(&"hurt", target))
	EventBus.critter_died.connect(func(_id: int, _kind: StringName, point: Vector3) -> void: _play(&"pop", point, 3.0))
	EventBus.enemy_died.connect(func(_id: int, point: Vector3) -> void: _play(&"death", point, 6.0))
	EventBus.upgrade_applied.connect(func(role: Types.Role) -> void: _at_player(&"upgrade", role))
	EventBus.bot_spoke.connect(func(role: Types.Role, _text: String) -> void: _voice(role))
	EventBus.shout_given.connect(func(_shout: Types.Shout) -> void: _voice(Types.Role.BLIND))
	EventBus.command_given.connect(func(_command: Types.Command) -> void: _voice(Types.Role.DEAF))
	EventBus.note_updated.connect(func(_id: int) -> void: _at_player(&"note", _human))
	EventBus.echo_pulsed.connect(func(origin: Vector3) -> void:
		if _human == Types.Role.BLIND:
			_play(&"echo", origin, -4.0))


func _physics_process(_delta: float) -> void:
	for player: Player in _session.players.values():
		_track_steps(player, player.velocity, &"step", -4.0, StringName(str(player.role)))
	var hunter: Hunter = _session.hunter
	var alive: bool = hunter != null and hunter.is_alive() and _session.is_running()
	if alive:
		_track_steps(hunter, hunter.velocity, &"stomp", 5.0, &"hunter")
		if _session.clock >= _next_growl:
			_next_growl = _session.clock + 1.6
			EventBus.noise_made.emit(&"hunter", hunter.global_position, 0.6)
		# Сердце стучит чаще, чем ближе монстр; заметил — кричит.
		if _human != Types.Role.NONE:
			var gap: float = _session.players[_human].global_position.distance_to(hunter.global_position)
			if gap < 13.0 and _session.clock >= _next_heart:
				_next_heart = _session.clock + lerpf(0.5, 1.3, gap / 13.0)
				_play(&"heart", _session.players[_human].global_position, lerpf(4.0, -14.0, gap / 13.0))
		if hunter.is_fighting() and not _was_fighting:
			_play(&"shriek", hunter.global_position, 5.0)
		_was_fighting = hunter.is_fighting()
		_growl.global_position = hunter.global_position + Vector3.UP * 1.8
	_toggle(_growl, alive)
	for monster: Monster in _session.monsters():
		if monster is Critter:
			_patter(monster as Critter)
		elif monster is Brute:
			_trudge(monster as Brute)
	_tick_levers()
	_loot.global_position = _session.loot_position + Vector3.UP * 0.5
	_toggle(_loot, _session.has_loot())
	if _session.has_loot() and _session.clock >= _next_loot:
		_next_loot = _session.clock + 1.0
		EventBus.noise_made.emit(&"loot", _session.loot_position, 0.5)
	if _session.lure.is_active() and _session.clock >= _next_cymbal:
		_next_cymbal = _session.clock + 0.225
		_play(&"cymbal", _session.lure.position, 0.0)
		EventBus.noise_made.emit(&"lure", _session.lure.position, 0.8)
	for kind: Types.MarkerKind in Types.MarkerKind.values():
		if _session.markers.is_active(kind) and _session.clock >= _next_beep.get(kind, 0.0):
			_next_beep[kind] = _session.clock + (0.9 if kind == Types.MarkerKind.ROUTE else 0.5)
			_play(&"route" if kind == Types.MarkerKind.ROUTE else &"combat", _session.markers.positions[kind], 2.0)


## Тяжёлые шаги и звон ключей.
func _trudge(brute: Brute) -> void:
	_steps[brute] = _steps.get(brute, 0.0) + brute.velocity.length() * get_physics_process_delta_time()
	if _steps[brute] < 1.9:
		return
	_steps[brute] = 0.0
	_play(&"stomp", brute.global_position, 2.0)
	_play(&"keys", brute.global_position, -4.0)
	EventBus.noise_made.emit(brute.noise_name(), brute.global_position, 1.0)


## Рычаг тихо щёлкает: по щелчкам его находит слепая.
func _tick_levers() -> void:
	if _session.clock < _next_tick or _human != Types.Role.BLIND:
		return
	_next_tick = _session.clock + 1.6
	for index: int in LevelInfo.TRAPS.size():
		var spot: Vector3 = TrapService.lever(index)
		if _session.traps.is_ready(index) and spot.distance_to(_session.players[_human].global_position) < 14.0:
			_play(&"route", spot, -6.0)
			EventBus.noise_made.emit(&"lever", spot, 0.4)


## Топот мелких. Тихоня беззвучна: её шаг выдаёт только дрожь пола.
func _patter(critter: Critter) -> void:
	_steps[critter] = _steps.get(critter, 0.0) + critter.velocity.length() * get_physics_process_delta_time()
	if _steps[critter] < 1.0:
		return
	_steps[critter] = 0.0
	if not critter.quiet:
		_play(&"patter", critter.global_position, -3.0)
	EventBus.noise_made.emit(critter.noise_name(), critter.global_position, 0.0 if critter.quiet else 0.5)


func _at_critter(id: StringName, critter_id: int, volume: float) -> void:
	for monster: Monster in _session.others:
		if monster.id == critter_id and not monster.quiet:
			_play(id, monster.global_position, volume)
			EventBus.noise_made.emit(monster.noise_name(), monster.global_position, 0.8)


func _track_steps(body: Node3D, velocity: Vector3, id: StringName, volume: float, source: StringName) -> void:
	_steps[body] = _steps.get(body, 0.0) + velocity.length() * get_physics_process_delta_time()
	if _steps[body] >= STEP_LENGTH:
		_steps[body] = 0.0
		_play(id, body.global_position, volume)
		EventBus.noise_made.emit(source, body.global_position, 1.0)


func _voice(role: Types.Role) -> void:
	_at_player(&"chatter", role)
	EventBus.noise_made.emit(StringName(str(role)), _session.players[role].global_position, 0.8)


func _toggle(player: AudioStreamPlayer3D, on: bool) -> void:
	if player.playing != on:
		player.playing = on


func _loop(id: StringName, reach: float) -> AudioStreamPlayer3D:
	var player: AudioStreamPlayer3D = _speaker(id, reach)
	add_child(player)
	return player


func _at_player(id: StringName, role: Types.Role) -> void:
	_play(id, _session.players[role].global_position + _session.players[role].forward() * 0.3, 0.0)


func _play(id: StringName, point: Vector3, volume: float) -> void:
	if not is_inside_tree():
		return
	var player: AudioStreamPlayer3D = _speaker(id, 32.0)
	player.volume_db = volume
	player.pitch_scale = randf_range(0.94, 1.06)
	add_child(player)
	player.global_position = point + Vector3.UP * 0.8
	player.finished.connect(player.queue_free)
	player.play()


func _speaker(id: StringName, reach: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = SoundBank.sound(id)
	player.max_distance = reach
	player.unit_size = 5.0
	return player


func chime() -> void:
	_play(&"chime", _session.players[_human].global_position, -4.0)
