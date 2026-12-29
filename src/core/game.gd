class_name Game
extends Node3D
## Собирает матч: мир, напарников, управление, звук и экраны.

signal finished_to_menu
signal retry

## Сколько секунд смотреть, что стало с разломом, до экрана финала.
const ENDING_SECONDS: float = 2.4

var session: Session = Session.new()
var human_role: Types.Role
var bots: Array[BotBrain] = []
var human: HumanControl
var hud: Hud
var map: MapView
var hearing: HearingView
var notes: NotesPanel
var vote: VotePanel
var message: MessagePanel
var choice: ChoicePanel
var _settings: Environment
var _ambient: float = 0.2
var _film: ShaderMaterial
var _fear: float = 0.0
var _audio: WorldAudio


## NONE — матч без человека, для автоматической проверки.
func start(role: Types.Role, random_seed: int = -1) -> void:
	Surfaces.detailed = role != Types.Role.BLIND
	human_role = role
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.reset()
	if random_seed >= 0:
		session.rng.seed = random_seed
	else:
		session.rng.randomize()
	session.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(session)
	session.setup()
	_environment()
	for player: Player in session.players.values():
		if player.role == role:
			continue
		var model: MonkeyModel = MonkeyModel.create(player)
		player.add_child(model)
		if role == Types.Role.BLIND:
			Silhouette.attach(session, model, StringName(str(player.role)), Types.ROLE_COLORS[player.role])
		player.yields = role != Types.Role.NONE
		var bot := BotBrain.new()
		session.add_child(bot)
		bot.setup(player, role)
		bots.append(bot)
	var loot: LootModel = LootModel.create(session)
	var toy: LureModel = LureModel.create(session)
	session.add_child(loot)
	session.add_child(toy)
	if role == Types.Role.BLIND:
		Silhouette.attach(session, loot, &"loot", Color(1.0, 0.8, 0.25))
		Silhouette.attach(session, toy, &"lure", Color(1.0, 0.85, 0.3))
	session.add_child(Vibrations.create(session))
	session.add_child(TrackTrail.create(session))
	session.add_child(AttackEffects.create(session))
	session.add_child(AbilityEffects.create(session))
	session.add_child(LooseProps.create(session))
	session.add_child(WeaponEffects.create(session))
	session.add_child(TrapEffects.create(session))
	session.add_child(RiftModel.create(session, role == Types.Role.BLIND))
	var audio := WorldAudio.new()
	session.add_child(audio)
	audio.setup(session, role)
	_audio = audio
	if role != Types.Role.NONE:
		_setup_human()
	EventBus.monster_spawned.connect(_show_monster)
	EventBus.phase_changed.connect(_on_phase)
	session.match_state.start()
	if human != null and role not in GameSettings.briefed:
		GameSettings.briefed.append(role)
		get_tree().paused = true
		message.show_briefing(role)
		_refresh_mouse()


func _setup_human() -> void:
	human = HumanControl.new()
	session.add_child(human)
	human.setup(session.players[human_role])
	if human_role == Types.Role.BLIND:
		human.camera.add_child(BlindVision.create(session))
	var layer := CanvasLayer.new()
	add_child(layer)
	if human_role != Types.Role.BLIND:
		var film := ColorRect.new()
		film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		film.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var film_material := ShaderMaterial.new()
		film_material.shader = load("res://src/perception/film.gdshader") as Shader
		film.material = film_material
		_film = film_material
		layer.add_child(film)
	hud = Hud.new()
	hud.process_mode = Node.PROCESS_MODE_PAUSABLE
	map = MapView.new()
	notes = NotesPanel.new()
	vote = VotePanel.new()
	choice = ChoicePanel.new()
	message = MessagePanel.new()
	message.visible = false
	hearing = HearingView.new()
	hearing.process_mode = Node.PROCESS_MODE_PAUSABLE
	for screen: Control in [hearing, hud, map, vote, choice, notes, message]:
		layer.add_child(screen)
	hud.setup(session, human)
	var lore := LorePanel.new()
	lore.process_mode = Node.PROCESS_MODE_PAUSABLE
	layer.add_child(lore)
	lore.setup(human)
	hearing.setup(session, human.player)
	hud.announced.connect(func() -> void: _audio.chime())
	map.setup(session)
	notes.setup(session, human_role)
	vote.setup(session, human_role)
	choice.setup(session, human_role)
	map.closed.connect(_close_screens)
	notes.closed.connect(_close_screens)
	message.resume_requested.connect(_resume)
	message.retry_requested.connect(func() -> void: retry.emit())
	message.menu_requested.connect(func() -> void: finished_to_menu.emit())
	human.map_requested.connect(_toggle_map)
	human.notes_requested.connect(func() -> void:
		notes.open()
		_refresh_mouse())
	human.pause_requested.connect(_on_escape)
	_refresh_mouse()


func _toggle_map() -> void:
	if human_role != Types.Role.MUTE or notes.visible or vote.visible or choice.visible:
		return
	map.visible = not map.visible
	_refresh_mouse()


func _on_escape() -> void:
	if map.visible or notes.visible:
		_close_screens()
	elif session.is_running() and not get_tree().paused:
		get_tree().paused = true
		message.show_pause(human_role)
		_refresh_mouse()


func _unhandled_key_input(event: InputEvent) -> void:
	# На паузе и в поле записки обезьяна клавиш не получает, поэтому Esc ловим здесь.
	if get_tree().paused and event.is_pressed() and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_resume()


func _resume() -> void:
	get_tree().paused = false
	message.visible = false
	_refresh_mouse()


func _close_screens() -> void:
	map.visible = false
	notes.visible = false
	_refresh_mouse()


func _refresh_mouse() -> void:
	var open: bool = map.visible or notes.visible or vote.visible or choice.visible or message.visible
	human.ui_open = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED


func _on_phase(_from: Types.Phase, to: Types.Phase) -> void:
	if human == null:
		return
	vote.visible = false
	choice.visible = false
	if to == Types.Phase.VOTING:
		map.visible = false
		notes.visible = false
		vote.open()
	elif to == Types.Phase.CHOICE:
		map.visible = false
		notes.visible = false
		human.player.look_toward(session.rift_point())
		human.player.pitch = 0.0
		choice.visible = true
	elif to == Types.Phase.RESULT:
		map.visible = false
		notes.visible = false
		if session.match_state.ending == Types.Ending.NONE:
			_show_result()
		else:
			get_tree().create_timer(ENDING_SECONDS, false).timeout.connect(_show_result)
	_refresh_mouse()


func _show_result() -> void:
	message.show_result(session, human_role)
	_refresh_mouse()


## Рядом с монстром дрожит свет и темнеет взгляд; вой гасит лампы совсем.
func _update_dread(delta: float) -> void:
	var hunter: Hunter = session.hunter
	var alive: bool = hunter != null and hunter.is_alive() and session.is_running()
	var dark: bool = alive and session.clock < session.lights_out_until
	FlickerLight.threat = hunter.global_position if alive else Vector3.INF
	FlickerLight.blackout = move_toward(FlickerLight.blackout, 1.0 if dark else 0.0, delta * 3.0)
	Furniture.lamp_paint().emission_energy_multiplier = 2.0 * (1.0 - FlickerLight.blackout)
	_settings.ambient_light_energy = _ambient * (1.0 - FlickerLight.blackout * 0.78)
	if _film == null or human == null:
		return
	var closeness: float = 0.0
	if alive and hunter.is_seen_by(human_role):
		closeness = 1.0 - clampf((human.player.global_position.distance_to(hunter.global_position) - 2.5) / 8.0, 0.0, 1.0)
	_fear = move_toward(_fear, closeness, delta * 0.8)
	_film.set_shader_parameter("fear", _fear)


func _show_monster(monster: Monster) -> void:
	var model: Node3D
	if monster is Hunter:
		model = HunterModel.create(monster as Hunter)
	elif monster is Brute:
		model = BruteModel.create(monster as Brute)
	else:
		model = CritterModel.create(monster as Critter)
	monster.add_child(model)
	if human_role == Types.Role.BLIND and not monster.quiet:
		Silhouette.attach(session, model, monster.noise_name(), Color(1.0, 0.22, 0.12) if not monster is Critter else Color(1.0, 0.55, 0.15))


func _process(delta: float) -> void:
	_update_dread(delta)



func _exit_tree() -> void:
	EventBus.reset()
	FlickerLight.blackout = 0.0
	FlickerLight.threat = Vector3.INF
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioServer.set_bus_mute(0, false)


func _environment() -> void:
	var world := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color(0.01, 0.012, 0.015)
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color(0.45, 0.55, 0.65)
	settings.ambient_light_energy = 0.22
	settings.tonemap_mode = Environment.TONE_MAPPER_AGX
	settings.tonemap_exposure = 1.4
	settings.ssao_enabled = true
	if human_role != Types.Role.BLIND:
		settings.ambient_light_energy = 0.75
		settings.ssao_intensity = 3.0
		settings.glow_enabled = true
		settings.glow_intensity = 0.7
		settings.glow_bloom = 0.04
		settings.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		settings.adjustment_enabled = true
		settings.adjustment_contrast = 1.08
		settings.adjustment_saturation = 1.18
		if GameSettings.high_graphics:
			settings.ssr_enabled = true
			settings.ssr_max_steps = 48
			settings.ssil_enabled = true
			settings.volumetric_fog_enabled = true
			settings.volumetric_fog_density = 0.028
			settings.volumetric_fog_albedo = Color(0.75, 0.82, 0.85)
			settings.volumetric_fog_length = 36.0
			settings.volumetric_fog_ambient_inject = 0.15
		else:
			settings.fog_enabled = true
			settings.fog_light_color = Color(0.05, 0.07, 0.08)
			settings.fog_density = 0.03
	get_viewport().msaa_3d = Viewport.MSAA_2X if GameSettings.high_graphics else Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale = 1.0 if GameSettings.high_graphics else 0.8
	world.environment = settings
	_settings = settings
	_ambient = settings.ambient_light_energy
	add_child(world)
