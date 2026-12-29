class_name Hud
extends Control
## Ролевой HUD: здоровье, цель, перезарядки, метки, реплики напарницы.

signal announced

const CONTROLS: Dictionary[Types.Role, String] = {
	Types.Role.MUTE: "ЛКМ удар · ПКМ игрушка · Пробел додж · Q зелёная метка · M карта · E взять / украсть · T бросить · N записки",
	Types.Role.DEAF: "ЛКМ удар · Пробел додж · Q красная метка на монстра · E взять / читать · T бросить · N записки",
	Types.Role.BLIND: "ЛКМ удар · ПКМ эхо · Пробел додж · E взять / понюхать · T бросить · N записки",
}
const COMMANDS: String = "1 бей!   2 додж!   3 заходи слева   4 заходи справа   5 заходи сзади   6 ко мне   7 следы ведут туда"
const SHOUTS: String = "1 сейчас ударит!   2 слышу его!   3 ко мне!   4 куда идти?"
const SHOUT_WORDS: Dictionary[Types.Shout, String] = {
	Types.Shout.DANGER: "СЕЙЧАС УДАРИТ!", Types.Shout.HEAR: "Слышу его!", Types.Shout.COME: "Ко мне!", Types.Shout.WHERE: "Куда идти?",
}
const COMMAND_WORDS: Dictionary[Types.Command, String] = {
	Types.Command.ATTACK: "Бей!", Types.Command.DODGE: "Додж!", Types.Command.LEFT: "Заходи слева!",
	Types.Command.RIGHT: "Заходи справа!", Types.Command.BEHIND: "Заходи сзади!", Types.Command.COME: "Ко мне!",
}
const SWARM_TEXT: Dictionary[Types.Role, String] = {
	Types.Role.MUTE: "Перебейте мелких. Они вас не слышат",
	Types.Role.DEAF: "Перебейте мелких. Невидимых видите только вы",
	Types.Role.BLIND: "Перебейте мелких. Слушайте топот",
}
const HUNT_TEXT: Dictionary[Types.Role, String] = {
	Types.Role.MUTE: "Глухая видит следы. Ведите отряд по карте",
	Types.Role.DEAF: "Ищите светящиеся следы и ведите голосом",
	Types.Role.BLIND: "Слушайте монстра и кричите, когда он вдохнёт",
}
const GESTURES: String = "1 вперёд   2 влево   3 вправо   4 назад   5 стоп   6 за мной   7 БЕРЕГИСЬ!"
const STUN_TEXT: Dictionary[StringName, String] = {
	&"dance": "Монстр танцует! Бейте!", &"slip": "Поскользнулся! Бейте!",
	&"ears": "Уши попали! Монстр оглушён", &"scream": "Монстра снесло криком!",
	&"foam": "Монстр в пене!", &"bonk": "БОНК! Прямо в лоб", &"plunger": "Вантуз на морде! Он ничего не видит",
	&"crash": "Врезался в стену! Бейте, пока оглушён",
}
const ROBBED: Dictionary[StringName, String] = {
	&"banana": "Пластина сорвана, и банан из кармана наш: +1 здоровье!",
	&"teeth": "Немая стащила вставную челюсть! Чихун больше не кусается",
	&"badge": "Немая сорвала бейдж! T — бросьте его, и Завхоз пойдёт искать",
}
const ARMOR_TEXT: Dictionary[Types.Role, String] = {
	Types.Role.MUTE: "Броня! Зайдите ему за спину и сорвите пластину — E",
	Types.Role.DEAF: "Броня! Отвлеките его, пусть немая сорвёт пластину со спины",
	Types.Role.BLIND: "Звенит, как броня! Отвлеките его, пусть немая подкрадётся",
}
const TORN_TEXT: Dictionary[Types.Role, String] = {
	Types.Role.MUTE: "Пластина сорвана! Где трещина — видит глухая",
	Types.Role.DEAF: "Пластина сорвана! Найдите трещину и скажите слепой: 3 слева, 4 справа, 5 сзади",
	Types.Role.BLIND: "Броня треснула! Слушайте глухую, она видит, куда бить",
}
const BRUTE_TEXT: Dictionary[Types.Role, String] = {
	Types.Role.MUTE: "Завхоза не победить силой. Сорвите бейдж со спины и бросьте в полосатый круг",
	Types.Role.DEAF: "Завхоза не победить силой. Следите за шагами и дёргайте рычаг, когда он в круге",
	Types.Role.BLIND: "Завхоза не победить силой. Слушайте ключи, заманивайте криком",
}
const REASONS: Dictionary[StringName, String] = {
	&"health": "Отряд повержен", &"time": "Время вышло", &"restored": "Чувства вернулись", &"saved": "Вселенные спасены",
}

const BOSS_NAMES: Array[String] = ["ВИКТОР ПАЛЫЧ", "ВТОРОЙ ВИКТОР ПАЛЫЧ", "ПОСЛЕДНИЙ ВИКТОР ПАЛЫЧ"]

var session: Session
var human: HumanControl
var _role: Types.Role
var _font: Font = ThemeDB.fallback_font
var _speech: String = ""
var _speech_until: float = 0.0
var _speaker: Types.Role = Types.Role.DEAF
var _notice: String = ""
var _notice_until: float = 0.0
var _slime: float = 0.0
var _slime_seconds: float = 1.0
var _announce: String = ""
var _announce_until: float = -1.0
var _announce_at: float = 14.0
var _announce_index: int = randi() % 7
var _hurt: float = 0.0
var _swing: float = 0.0
var _hit: float = 0.0
var _shrug_at: float = 0.0
var _hit_enemy: bool = false
var _lot: String = ""
var _lot_winner: Types.Role = Types.Role.NONE


func setup(new_session: Session, new_human: HumanControl) -> void:
	session = new_session
	human = new_human
	_role = human.player.role
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	EventBus.bot_spoke.connect(_on_speech)
	EventBus.player_attacked.connect(_on_attack)
	EventBus.enemy_attack_resolved.connect(_on_enemy_attack)
	EventBus.command_given.connect(func(command: Types.Command) -> void:
		if command == Types.Command.TRACK:
			_hear(Types.Role.DEAF, "Следы ведут: %s!" % session.level.place_name(session.last_track).to_lower() if session.last_track != Vector3.INF else "Следов нет", 3.0)
		else:
			_hear(Types.Role.DEAF, COMMAND_WORDS[command], 1.2))
	EventBus.shout_given.connect(func(shout: Types.Shout) -> void:
		if _role != Types.Role.DEAF:
			_hear(Types.Role.BLIND, SHOUT_WORDS[shout], 1.8))
	EventBus.monster_robbed.connect(func(_id: int, what: StringName) -> void:
		notice(ROBBED[what], 2.8))
	EventBus.critter_bit.connect(_on_bite)
	EventBus.brute_shrugged.connect(func(_id: int) -> void:
		if session.clock > _shrug_at and (session.brute() != null or not session.hunter.is_open()):
			_shrug_at = session.clock + 6.0
			notice("Ему щекотно! Заманите его в полосатый круг и дёрните рычаг" if session.brute() != null else ARMOR_TEXT[_role], 2.8))
	EventBus.armor_torn.connect(func(_id: int) -> void: notice(TORN_TEXT[_role], 3.0))
	EventBus.armor_grown.connect(func(_id: int) -> void: notice("Пластина наросла снова", 1.8))
	EventBus.trap_fired.connect(_on_trap)
	EventBus.critter_died.connect(func(_id: int, kind: StringName, _point: Vector3) -> void:
		if kind == &"caretaker":
			notice("Завхоз повержен! Обхитрили!", 2.5)
		elif kind != &"fled":
			notice("%s лопнул%s!" % [Critter.balance(kind).title, "а" if kind == &"whisper" else ""], 1.2))
	EventBus.enemy_critical.connect(func(_id: int, _by: Types.Role) -> void: notice("Прямо в трещину! Урон ×2", 1.4))
	EventBus.enemy_enraged.connect(func(_id: int) -> void: notice("Монстр в ярости!", 2.0))
	EventBus.enemy_stunned.connect(func(_id: int, kind: StringName, _seconds: float) -> void:
		notice(STUN_TEXT.get(kind, ""), 1.6))
	EventBus.lights_restored.connect(func() -> void: notice("Свет вернулся! Слепая заткнула монстра", 2.5))
	EventBus.enemy_phase.connect(func(_id: int, phase: int) -> void:
		if phase == 2:
			notice("Монстр ранен и злится: новые атаки!", 2.5))
	EventBus.player_slimed.connect(func(role: Types.Role, seconds: float) -> void:
		if role == _role:
			_slime = 1.0
			_slime_seconds = seconds)
	EventBus.phase_changed.connect(_on_phase)
	EventBus.note_updated.connect(_on_note)
	EventBus.upgrade_applied.connect(_on_upgrade)
	EventBus.vote_finished.connect(_on_vote)


func notice(text: String, seconds: float = 3.0) -> void:
	_notice = text
	_notice_until = session.clock + seconds


func _on_speech(speaker: Types.Role, text: String) -> void:
	if _role != Types.Role.DEAF:
		_hear(speaker, text, 1.8)


func _hear(speaker: Types.Role, text: String, seconds: float) -> void:
	# Крик об атаке важнее обычных реплик: полсекунды его не перебить.
	if _speaker == Types.Role.BLIND and speaker != Types.Role.BLIND and session.clock < _speech_until - 1.0:
		return
	_speaker = speaker
	_speech = text
	_speech_until = session.clock + seconds


func _on_attack(role: Types.Role, hit: bool) -> void:
	if role == _role:
		_swing = 1.0
		if hit:
			_hit = 1.0


func _on_enemy_attack(_id: int, target: Types.Role, avoided: bool) -> void:
	if not avoided:
		_hurt = 1.0 if target == _role else 0.4
		if target == _role:
			_explain_hit()
	elif target == _role:
		notice("Уклонение!", 1.0)


func _on_bite(id: int, target: Types.Role, avoided: bool) -> void:
	if avoided:
		return
	_hurt = 1.0 if target == _role else 0.4
	for monster: Monster in session.others:
		if monster.id == id and monster.unseen and target == _role and _role != Types.Role.DEAF:
			notice("Кусает невидимка! Её видит только глухая", 2.0)


func _on_trap(index: int) -> void:
	var brute: Brute = session.brute()
	if brute != null and session.traps.holds(index, brute.global_position):
		notice("Заморожен! Бейте все, пока не оттаял!" if LevelInfo.TRAPS[index][0] == &"frost" else "Попался!", 2.2)
	elif brute != null:
		notice("Мимо! Ждите, пока он встанет в круг", 1.8)


## Почему удар прошёл: без этого тайминг доджа не выучить.
func _explain_hit() -> void:
	if human.player.session.hunter.attack_id == &"charge":
		notice("Таран! От него прыгают вбок", 2.0)
		return
	var ago: float = human.player.seconds_since_dodge()
	if ago < 1.2 and ago > session.stats.get_value(_role, &"dodge_window"):
		notice("Слишком рано! Уклоняйтесь в последний миг", 2.0)
	elif ago <= 1.2:
		notice("Рывок был прямо на монстра", 2.0)
	elif _role == Types.Role.BLIND:
		notice("Удар! Пробел — когда кольцо зелёное", 2.0)
	else:
		notice("Удар! Немая машет лапами — готовьтесь прыгать" if _role == Types.Role.DEAF else "Удар! Слепая кричит — готовьтесь прыгать", 2.0)


func _on_phase(_from: Types.Phase, to: Types.Phase) -> void:
	_speech_until = 0.0
	_notice_until = 0.0
	match to:
		Types.Phase.LOOT:
			notice("Готово! Подберите добычу", 4.0)
		Types.Phase.EVACUATION:
			notice("В шлюзе открылся разлом! Все туда", 5.0)
		Types.Phase.RESULT:
			if session.match_state.ending != Types.Ending.NONE:
				notice("Разлом открывается настежь!" if session.match_state.ending == Types.Ending.RESTORE else "Разлом закрывается!", 3.0)


func _on_note(id: int) -> void:
	for note: NoteService.Note in session.notes.visible_to(_role):
		if note.id != id:
			continue
		if _role == Types.Role.DEAF and note.answered:
			notice("%s вернула записку — N" % Types.ROLE_NAMES[note.recipient], 4.0)
		elif _role != Types.Role.DEAF and not note.answered:
			notice("Глухая передала записку — N", 4.0)


func _on_upgrade(role: Types.Role) -> void:
	var level: int = session.stats.get_level(role)
	var lot: String = _lot if role == _lot_winner else ""
	if role == _role and level <= 2:
		notice(lot + "Новая способность: %s — клавиша %s" % [AbilityService.info(role, level - 1).title, "FG"[level - 1]], 6.0)
	else:
		notice(lot + "Улучшение получает %s" % Types.ROLE_NAMES[role].to_lower(), 4.0)


func _on_vote(winner: Types.Role) -> void:
	# Объявление об улучшении выходит сразу следом, поэтому жребий пишем вместе с ним.
	_lot = "Ничья! Жребий: " if session.votes.by_lot else ""
	_lot_winner = winner


func _process(delta: float) -> void:
	_hurt = maxf(0.0, _hurt - delta * 1.3)
	_slime = maxf(0.0, _slime - delta / _slime_seconds)
	_swing = maxf(0.0, _swing - delta * 4.0)
	_hit = maxf(0.0, _hit - delta * 3.0)
	if session != null and session.clock >= _announce_at:
		_announce_at = session.clock + randf_range(32.0, 48.0)
		_announce_index += 1
		_announce = Lore.ANNOUNCEMENTS[_announce_index % Lore.ANNOUNCEMENTS.size()]
		_announce_until = session.clock + 6.0
		announced.emit()
	queue_redraw()


func _draw() -> void:
	if session == null or not session.is_running():
		return
	var middle: Vector2 = size * 0.5
	if _hurt > 0.0:
		for index: int in 6:
			var inset: float = index * 14.0
			draw_rect(Rect2(Vector2.ONE * inset, size - Vector2.ONE * inset * 2.0),
					Color(0.8, 0.02, 0.02, _hurt * (0.5 - index * 0.08)), false, 14.0)
	if session.is_dark() and _role != Types.Role.BLIND:
		for index: int in 8:
			draw_rect(Rect2(Vector2.ONE * index * 16.0, size - Vector2.ONE * index * 32.0), Color(0.25, 0.0, 0.0, 0.4 - index * 0.045), false, 16.0)
	if _slime > 0.0:
		_draw_slime()
	if _role == Types.Role.BLIND and session.abilities.is_laser_on():
		_draw_laser(middle)
	if human.player.climber.place == Climber.Place.BOX:
		# Смотрит из коробки через щель.
		draw_rect(Rect2(0, 0, size.x, size.y * 0.27), Color(0.1, 0.065, 0.03, 0.97))
		draw_rect(Rect2(0, size.y * 0.66, size.x, size.y * 0.34), Color(0.1, 0.065, 0.03, 0.97))
	_draw_team()
	_draw_objective()
	_draw_markers()
	_draw_boss()
	if session.is_dark():
		_draw_darkness(middle)
	_draw_crosshair(middle)
	_draw_cooldowns()
	if session.clock < _speech_until:
		_text(Vector2(middle.x, size.y * 0.7), _speech, 34, Types.ROLE_COLORS[_speaker])
		_text(Vector2(middle.x, size.y * 0.7 + 26), Types.ROLE_NAMES[_speaker].to_lower(), 16, UiKit.DIM)
	if session.clock < _notice_until:
		_text(Vector2(middle.x, size.y * 0.24), _notice, 28, UiKit.INK)
	var bottom: float = size.y - 18.0
	_text(Vector2(middle.x, bottom), CONTROLS[_role], 16, UiKit.DIM)
	if _role == Types.Role.MUTE:
		_text(Vector2(middle.x, bottom - 26), "Жесты:  " + GESTURES, 17, Types.ROLE_COLORS[_role])
	elif _role == Types.Role.DEAF:
		_text(Vector2(middle.x, bottom - 26), "Голос:  " + COMMANDS, 17, Types.ROLE_COLORS[_role])
	else:
		_text(Vector2(middle.x, bottom - 26), "Крик:  " + SHOUTS, 17, Types.ROLE_COLORS[_role])
	if session.has_loot() and human.player.global_position.distance_to(session.loot_position) < Session.PICKUP_DISTANCE:
		_text(middle + Vector2(0, 90), "E — подобрать добычу", 24, Color(1, 0.85, 0.3))
	elif session.steal_target(_role) == null and session.traps.nearest(_role) >= 0 and not human.player.climber.is_up():
		var index: int = session.traps.nearest(_role)
		var wait: float = session.traps.cooldown_left(index)
		_text(middle + Vector2(0, 90), "E — %s" % TrapService.info(index).title if wait <= 0.0 else "Заряжается: %d с" % ceili(wait), 24, Color(1, 0.78, 0.1))
	elif session.steal_target(_role) == null and not human.player.climber.is_up() and session.armory.nearest(_role) != null:
		_text(middle + Vector2(0, 90), "E — взять %s" % Armory.info(session.armory.nearest(_role).kind).title_whom, 22, Color(1, 0.85, 0.3))
	elif _trick_hint() != "":
		_text(middle + Vector2(0, 90), _trick_hint(), 22, Types.ROLE_COLORS[_role])
	elif not Lore.nearest(human.player.global_position).is_empty():
		_text(middle + Vector2(0, 90), "E — понюхать бумагу" if _role == Types.Role.BLIND else "E — прочитать", 20, UiKit.INK)
	if session.clock < _announce_until and _role != Types.Role.DEAF:
		_text(Vector2(middle.x, 158), "Громкоговоритель: «%s»" % _announce, 19, Color(0.75, 0.9, 0.8))


## Что немая может сделать прямо здесь.
func _trick_hint() -> String:
	var climber: Climber = human.player.climber
	match climber.place:
		Climber.Place.BOX:
			return "E — вылезти. Он видел, как вы прятались!" if climber.exposed else "Вас не видно. E — вылезти"
		Climber.Place.PERCH:
			return "E — спрыгнуть (мелких раздавит)"
		Climber.Place.VENT:
			return "W — ползти по трубе"
		Climber.Place.HOP:
			return ""
	var victim: Monster = session.steal_target(_role)
	if victim != null:
		return "E — сорвать пластину" if victim is Hunter else ("E — сорвать бейдж" if victim is Brute else "E — стащить челюсть")
	return {&"box": "E — спрятаться в коробку", &"perch": "E — залезть", &"vent": "E — в вентиляцию"}.get(climber.offer(), "")


## Имя и здоровье босса с засечками фаз.
func _draw_boss() -> void:
	var brute: Brute = session.brute()
	if brute != null and (brute.target != Types.Role.NONE or brute.health < brute.data.health):
		var frame := Rect2(size.x * 0.5 - 200, 108, 400, 13)
		_text(Vector2(size.x * 0.5, 101), "ЗАВХОЗ", 19, Color(1.0, 0.6, 0.2))
		draw_rect(frame.grow(3), Color(0, 0, 0, 0.65))
		draw_rect(Rect2(frame.position, Vector2(frame.size.x * brute.health / brute.data.health, frame.size.y)), Color(0.55, 0.85, 1.0) if brute.is_frozen() else Color(0.95, 0.5, 0.1))
	var hunter: Hunter = session.hunter
	if hunter == null or not hunter.is_alive() or not (hunter.is_fighting() or hunter.health < hunter.data.max_health):
		return
	var bar := Rect2(size.x * 0.5 - 270, 108, 540, 13)
	var part: float = float(hunter.health) / hunter.data.max_health
	_text(Vector2(size.x * 0.5, 101), BOSS_NAMES[mini(hunter.id, 3) - 1] + (" · БРОНЯ" if not hunter.is_open() else " · ТРЕЩИНА ОТКРЫТА"), 19, Color(1.0, 0.45, 0.35))
	draw_rect(bar.grow(3), Color(0, 0, 0, 0.65))
	var color: Color = [Color(0.75, 0.12, 0.1), Color(0.9, 0.35, 0.05), Color(1.0, 0.1, 0.25)][hunter.phase - 1]
	if hunter.phase == 3:
		color = color.lightened(0.25 + 0.25 * sin(session.clock * 9.0))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * part, bar.size.y)), color)
	for mark: float in [hunter.data.phase_two_health, hunter.data.rage_health]:
		draw_rect(Rect2(bar.position + Vector2(bar.size.x * mark - 1, -3), Vector2(3, bar.size.y + 6)), UiKit.INK)


## Что делает темнота и как из неё выйти.
func _draw_darkness(middle: Vector2) -> void:
	var left: float = session.lights_out_until - session.clock
	var hits: String = "ещё 1 попадание" if session.dark_hits_left == 1 else "%d попадания" % session.dark_hits_left
	_text(Vector2(middle.x, size.y * 0.30), "ТЕМНОТА  %d с" % ceili(left), 34, Color(1.0, 0.25, 0.2))
	_text(Vector2(middle.x, size.y * 0.30 + 30), "Его удары вдвое больнее", 21, UiKit.INK)
	var text: String = "Вам темнота не мешает! %s — и свет вернётся" % hits.capitalize().replace(" Попад", " попад")
	if _role == Types.Role.DEAF:
		text = "Трещины не видно. Наводите слепую: %s — и свет вернётся" % hits
	elif _role == Types.Role.MUTE:
		text = "Держитесь слепой, отвлекайте монстра: %s слепой — и свет вернётся" % hits
	_text(Vector2(middle.x, size.y * 0.30 + 58), text, 21, Types.ROLE_COLORS[Types.Role.BLIND].lightened(0.3))


## Сопли монстра стекают по экрану.
func _draw_slime() -> void:
	for index: int in 16:
		var x: float = size.x * fposmod(index * 0.381, 1.0)
		var drop: float = (1.0 - _slime) * size.y * 0.35
		var y: float = size.y * fposmod(index * 0.617, 1.0) + drop
		var radius: float = 34.0 + fposmod(index * 37.0, 70.0)
		var color := Color(0.45, 0.75, 0.15, 0.55 * minf(1.0, _slime * 2.0))
		draw_circle(Vector2(x, y), radius, color)
		draw_line(Vector2(x, y - drop - radius), Vector2(x, y), color, radius * 0.5)
		draw_circle(Vector2(x - radius * 0.3, y - radius * 0.3), radius * 0.18, Color(0.9, 1.0, 0.7, color.a * 0.7))


func _draw_laser(middle: Vector2) -> void:
	var flicker: float = randf_range(0.7, 1.0)
	for side: float in [-1.0, 1.0]:
		var from := Vector2(middle.x + side * size.x * 0.16, size.y)
		draw_line(from, middle, Color(1, 0.05, 0.05, 0.35 * flicker), 34.0, true)
		draw_line(from, middle, Color(1, 0.75, 0.7, flicker), 9.0, true)
	draw_circle(middle, 16.0 * flicker, Color(1, 0.6, 0.5, 0.8))


func _draw_team() -> void:
	var state: MatchState = session.match_state
	_text(Vector2(28, 40), "Здоровье отряда", 16, UiKit.DIM, false)
	for index: int in state.rules.team_health:
		var full: bool = index < state.team_health
		var rect := Rect2(28 + index * 26, 50, 21, 21)
		draw_rect(rect, Color(0.9, 0.2, 0.2) if full else Color(1, 1, 1, 0.1))
	var seconds: int = ceili(state.time_left)
	_text(Vector2(28, 104), "%d:%02d" % [floori(seconds / 60.0), seconds % 60], 26,
			UiKit.COMBAT if seconds < 60 else UiKit.INK, false)


func _draw_objective() -> void:
	var state: MatchState = session.match_state
	var text: String = ""
	match state.phase:
		Types.Phase.HUNT:
			if state.stage() == &"brute":
				text = BRUTE_TEXT[_role]
			elif state.stage() == &"swarm":
				text = "%s · осталось %d" % [SWARM_TEXT[_role], session.critters_left()]
			else:
				text = "%s  %d / %d" % [HUNT_TEXT[_role], state.kills + 1, state.stages.size()]
		Types.Phase.LOOT:
			text = "Подберите добычу"
		Types.Phase.VOTING:
			text = "Решите, кому отдать улучшение"
		Types.Phase.EVACUATION:
			text = "К разлому в шлюзе, втроём  %d / 3" % state.players_in_airlock()
		Types.Phase.CHOICE:
			text = "Решите, что делать с разломом"
	_text(Vector2(size.x * 0.5, 44), text, 22, UiKit.INK)
	_text(Vector2(size.x * 0.5, 70), Types.ROLE_NAMES[_role], 18, Types.ROLE_COLORS[_role])


func _draw_crosshair(middle: Vector2) -> void:
	var color: Color = Color(1, 0.35, 0.25) if _hit > 0.0 else Color(1, 1, 1, 0.7)
	draw_circle(middle, 2.5 + _hit * 4.0, color)
	if _hit > 0.0:
		for angle: int in 4:
			var direction: Vector2 = Vector2.from_angle(PI * 0.25 + angle * PI * 0.5)
			draw_line(middle + direction * 12, middle + direction * (20 + _hit * 8), Color(1, 0.35, 0.25, _hit), 4.0)
	if _role == Types.Role.BLIND and _swing > 0.0:
		var from: float = lerpf(PI * 0.9, -PI * 0.1, 1.0 - _swing)
		draw_arc(middle + Vector2(0, 160), 230, from + PI - 0.5, from + PI + 0.5, 20, Color(1, 0.4, 0.35, _swing), 12.0)


func _draw_cooldowns() -> void:
	var player: Player = human.player
	var spot := Vector2(size.x - 60, size.y - 70)
	_dial(spot, "Удар", player.attack_cooldown_left(), session.stats.get_value(_role, &"attack_cooldown"), UiKit.INK)
	_dial(spot - Vector2(92, 0), "Додж", player.dodge_cooldown_left(), session.stats.get_value(_role, &"dodge_cooldown"), Color(0.5, 0.8, 1))
	_draw_abilities(spot - Vector2(0, 118))
	_draw_weapon(spot - Vector2(-20, 198))
	if _role == Types.Role.BLIND:
		_dial(spot - Vector2(184, 0), "Эхо", session.echo_cooldown_left(), session.stats.get_value(_role, &"echo_cooldown"), Color(0.45, 0.85, 1))
		return
	var kind: Types.MarkerKind = Types.MarkerKind.ROUTE if _role == Types.Role.MUTE else Types.MarkerKind.COMBAT
	_dial(spot - Vector2(184, 0), "Метка", session.markers.cooldown_left(kind), session.stats.get_value(_role, &"marker_cooldown"),
			UiKit.ROUTE if _role == Types.Role.MUTE else UiKit.COMBAT)
	if _role == Types.Role.MUTE:
		_dial(spot - Vector2(276, 0), "Игрушка", session.lure.cooldown_left(), session.stats.get_value(_role, &"lure_cooldown"), Color(1, 0.8, 0.3))


## Что в лапе и сколько ещё выдержит.
func _draw_weapon(spot: Vector2) -> void:
	var item: Armory.Item = session.armory.held.get(_role)
	if item == null:
		return
	var data: WeaponBalance = Armory.info(item.kind)
	var foamy: bool = item.foam > 0
	var total: int = data.foam if foamy else data.uses
	for index: int in total:
		draw_circle(spot + Vector2(-index * 20.0, 0), 7, Color(0.9, 0.97, 1.0) if foamy else Color(1, 0.8, 0.3))
		if index >= (item.foam if foamy else item.uses):
			draw_circle(spot + Vector2(-index * 20.0, 0), 5, Color(0.1, 0.1, 0.1))
	var words: String = "%s · ЛКМ %s · T бросить" % [data.title, "пена" if foamy else "удар"]
	var width: float = _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	_text(spot + Vector2(10 - width, -18), words, 18, UiKit.INK, false)


func _draw_abilities(spot: Vector2) -> void:
	for slot: int in [1, 0]:
		if not session.abilities.is_unlocked(_role, slot):
			continue
		var data: AbilityBalance = AbilityService.info(_role, slot)
		_dial(spot, "FG"[slot] + "  " + data.title.get_slice(" ", 0).trim_suffix(","), session.abilities.cooldown_left(data.id),
				session.abilities.cooldown_of(_role, slot), Color(0.95, 0.45, 1.0))
		spot.x -= 150.0


func _dial(center: Vector2, title: String, left: float, total: float, color: Color) -> void:
	draw_circle(center, 30, Color(0, 0, 0, 0.5))
	var ready_part: float = 1.0 - clampf(left / total, 0.0, 1.0)
	draw_arc(center, 28, -PI * 0.5, -PI * 0.5 + TAU * ready_part, 40, color if left <= 0.0 else color.darkened(0.45), 5.0, true)
	if left > 0.0:
		_text(center + Vector2(0, 7), "%.1f" % left if left < 3.0 else "%d" % ceili(left), 19, UiKit.INK)
	else:
		draw_circle(center, 7, color)
	_text(center + Vector2(0, 50), title, 15, UiKit.DIM)


func _draw_markers() -> void:
	for kind: Types.MarkerKind in session.markers.positions:
		var point: Vector3 = session.markers.positions[kind]
		var route: bool = kind == Types.MarkerKind.ROUTE
		var color: Color = UiKit.ROUTE if route else UiKit.COMBAT
		var spot: Vector2 = _project(point + Vector3.UP * (0.8 if route else 1.6))
		# Форма отличается, чтобы метки не путались и без цвета.
		var shape: PackedVector2Array = PackedVector2Array([Vector2(0, 20), Vector2(-18, -12), Vector2(18, -12)]) if route \
				else PackedVector2Array([Vector2(0, -22), Vector2(20, 0), Vector2(0, 22), Vector2(-20, 0)])
		var outline := PackedVector2Array()
		for corner: Vector2 in shape:
			outline.append(spot + corner)
		draw_colored_polygon(outline, Color(color, 0.35))
		outline.append(outline[0])
		draw_polyline(outline, color, 4.0, true)
		_text(spot + Vector2(0, 46), "~%d м" % roundi(human.player.global_position.distance_to(point)), 20, color)


## Точка на экране; если она сбоку или сзади — на краю экрана с нужной стороны.
func _project(point: Vector3) -> Vector2:
	var margin := Vector2(80, 130)
	var local: Vector3 = human.camera.global_transform.affine_inverse() * point
	if local.z < -0.1:
		var spot: Vector2 = human.camera.unproject_position(point)
		if Rect2(margin, size - margin * 2.0).has_point(spot):
			return spot
		return spot.clamp(margin, size - margin)
	return Vector2(size.x - margin.x if local.x >= 0.0 else margin.x, size.y * 0.5)


func _text(point: Vector2, text: String, font_size: int, color: Color, center: bool = true) -> void:
	if center:
		point.x -= _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5
	draw_string_outline(_font, point, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0, 0, 0, 0.75 * color.a))
	draw_string(_font, point, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
