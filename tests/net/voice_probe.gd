extends Node
## Разведка T-003: голос между двумя копиями игры. Микрофон не используется:
## отправитель раз в секунду выдаёт короткий тон, получатель ищет его в звуке.
## Аргументы после --: role=send|recv codec=opus|pcm port=N [bad]
## bad — 50 мс в одну сторону и 2% потерь.
## Задержка измеряется от начала звука до выхода микшера: без микрофона и звуковой карты.

const CHUNK_SECONDS: float = 0.02
const OPUS_RATE: int = 48000
const PCM_RATE: int = 16000
const JITTER_SECONDS: float = 0.06
const RUN_SECONDS: float = 20.0
const TONE_SECONDS: float = 0.2
const THRESHOLD: float = 0.08

var _options: Dictionary[String, String] = {}
var _peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
var _started: float = -1.0
var _sequence: int = 0
var _payload_bytes: int = 0
var _delayed: Array[Array] = []
var _encoder: Object
var _phase: float = 0.0

var _player: AudioStreamPlayer
var _playback: AudioStreamPlayback
var _capture: AudioEffectCapture
var _playing: bool = false
var _next_sequence: int = 0
var _onsets: Array[float] = []
var _last_loud: float = 0.0
var _latencies: Array[float] = []
var _received: int = 0


func _ready() -> void:
	Engine.max_fps = 240
	for argument: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.split("=")
		_options[parts[0]] = parts[1] if parts.size() > 1 else ""
	var port: int = int(_options["port"])
	if _options["role"] == "recv":
		_check(_peer.create_server(port, 2))
		_setup_playback()
	else:
		_check(_peer.create_client("127.0.0.1", port))
		if _options["codec"] == "opus":
			_encoder = ClassDB.instantiate(&"TwovoipOpusEncoder")
			_encoder.call("create_sampler", OPUS_RATE, OPUS_RATE, 1, false)
			_encoder.call("create_opus_encoder", 24000, 5, true)
	get_tree().create_timer(RUN_SECONDS + 15.0).timeout.connect(func() -> void: _fail("таймаут"))


func _process(_delta: float) -> void:
	_peer.poll()
	if _options["role"] == "send":
		_process_sender()
	else:
		_process_receiver()


func _process_sender() -> void:
	if _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		if _started > 0.0:
			_fail("связь потеряна")
		return
	var now: float = Time.get_unix_time_from_system()
	if _started < 0.0:
		_started = now
	# Кусок отправляется, когда его 20 мс уже «записаны», как у настоящего микрофона.
	while _started + (_sequence + 1) * CHUNK_SECONDS <= now and _sequence * CHUNK_SECONDS < RUN_SECONDS:
		var packet: PackedByteArray = PackedByteArray()
		packet.resize(10)
		packet.encode_u16(0, _sequence)
		packet.encode_double(2, _started)
		packet.append_array(_encode(_sequence * CHUNK_SECONDS))
		_payload_bytes += packet.size()
		if not _options.has("bad"):
			_send(packet)
		elif randf() >= 0.02:
			_delayed.append([now + 0.05, packet])
		_sequence += 1
	while not _delayed.is_empty() and float(_delayed[0][0]) <= now:
		_send(_delayed.pop_front()[1])
	if now - _started > RUN_SECONDS + 1.0:
		var wire: float = _peer.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)
		print("SEND codec=%s payload=%.1f kbit/s wire=%.1f kbit/s" % [
			_options["codec"], _payload_bytes * 8.0 / RUN_SECONDS / 1000.0, wire * 8.0 / RUN_SECONDS / 1000.0])
		_peer.close()
		get_tree().quit(0)


func _send(packet: PackedByteArray) -> void:
	_peer.set_target_peer(MultiplayerPeer.TARGET_PEER_SERVER)
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	_check(_peer.put_packet(packet))


func _encode(time: float) -> PackedByteArray:
	var rate: int = OPUS_RATE if _options["codec"] == "opus" else PCM_RATE
	var count: int = roundi(rate * CHUNK_SECONDS)
	var loud: bool = fmod(time + 0.0001, 1.0) < TONE_SECONDS
	var frames: PackedVector2Array = PackedVector2Array()
	var raw: PackedByteArray = PackedByteArray()
	raw.resize(count * 2)
	for index: int in count:
		_phase = fmod(_phase + TAU * 440.0 / rate, TAU)
		var sample: float = sin(_phase) * 0.5 if loud else 0.0
		frames.append(Vector2(sample, sample))
		raw.encode_s16(index * 2, int(sample * 32767.0))
	if _options["codec"] == "pcm":
		return raw
	_encoder.call("process_pre_encoded_chunk", frames, count, false, false)
	return _encoder.call("encode_chunk", PackedByteArray())


func _setup_playback() -> void:
	AudioServer.add_bus()
	AudioServer.set_bus_name(1, "Voice")
	_capture = AudioEffectCapture.new()
	AudioServer.add_bus_effect(1, _capture)
	_player = AudioStreamPlayer.new()
	_player.bus = &"Voice"
	if _options["codec"] == "opus":
		var stream: AudioStream = ClassDB.instantiate(&"AudioStreamOpus") as AudioStream
		stream.set("opus_sample_rate", OPUS_RATE)
		stream.set("opus_channels", 1)
		_player.stream = stream
	else:
		var generator: AudioStreamGenerator = AudioStreamGenerator.new()
		generator.mix_rate = PCM_RATE
		generator.buffer_length = 0.5
		_player.stream = generator
	add_child(_player)


func _process_receiver() -> void:
	while _peer.get_available_packet_count() > 0:
		_receive(_peer.get_packet())
	_detect_tone()
	if _started > 0.0 and Time.get_unix_time_from_system() - _started > RUN_SECONDS + 2.0:
		_report()


var _waiting: Array[PackedByteArray] = []


func _receive(packet: PackedByteArray) -> void:
	_received += 1
	_started = packet.decode_double(2)
	var sequence: int = packet.decode_u16(0)
	if not _playing:
		_waiting.append(packet)
		if _waiting.size() * CHUNK_SECONDS >= JITTER_SECONDS:
			_playing = true
			_player.play()
			_playback = _player.get_stream_playback()
			_next_sequence = _waiting[0].decode_u16(0)
			for item: PackedByteArray in _waiting:
				_play_packet(item, item.decode_u16(0))
			if _options["codec"] == "opus":
				# AudioStreamOpus создаётся на паузе; true снимает её.
				_playback.call("mark_end_opus_stream", true)
		return
	_play_packet(packet, sequence)


func _play_packet(packet: PackedByteArray, sequence: int) -> void:
	if sequence < _next_sequence:
		return
	while _next_sequence < sequence:
		_push(packet, true)
		_next_sequence += 1
	_push(packet, false)
	_next_sequence += 1


func _push(packet: PackedByteArray, lost: bool) -> void:
	if _options["codec"] == "opus":
		_playback.call("push_opus_packet", packet, 10, 1 if lost else 0)
		return
	var frames: PackedVector2Array = PackedVector2Array()
	for offset: int in range(10, packet.size(), 2):
		var sample: float = 0.0 if lost else packet.decode_s16(offset) / 32767.0
		frames.append(Vector2(sample, sample))
	(_playback as AudioStreamGeneratorPlayback).push_buffer(frames)


func _detect_tone() -> void:
	var count: int = _capture.get_frames_available()
	if count == 0:
		return
	var now: float = Time.get_unix_time_from_system()
	var frames: PackedVector2Array = _capture.get_buffer(count)
	var rate: float = AudioServer.get_mix_rate()
	for index: int in count:
		if absf(frames[index].x) < THRESHOLD:
			continue
		var heard: float = now - (count - index) / rate
		if heard - _last_loud > 0.4:
			_onsets.append(heard)
		_last_loud = heard


func _report() -> void:
	for onset: float in _onsets:
		_latencies.append(fposmod(onset - _started, 1.0) * 1000.0)
	_latencies.sort()
	var expected: int = int(RUN_SECONDS)
	if _latencies.is_empty():
		_fail("тон не услышан")
		return
	print("RECV codec=%s bad=%s tones=%d/%d latency_ms median=%.0f max=%.0f packets=%d" % [
		_options["codec"], _options.has("bad"), _latencies.size(), expected,
		_latencies[_latencies.size() / 2], _latencies[-1], _received])
	get_tree().quit(0 if _latencies.size() == expected else 1)


func _check(error: Error) -> void:
	if error != OK:
		_fail(error_string(error))


func _fail(message: String) -> void:
	printerr("FAIL ", message)
	get_tree().quit(1)
