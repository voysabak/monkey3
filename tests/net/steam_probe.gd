extends Node
## Разведка T-004: что GodotSteam умеет под этой версией Godot.
## Без аргументов не обращается к Steam. С --online нужен запущенный клиент Steam:
## создаёт приватное лобби от имени тестового приложения Valve (480, Spacewar).

const TEST_APP_ID: int = 480
const REQUIRED: Array[String] = [
	"steamInitEx", "run_callbacks", "createLobby", "joinLobby", "setLobbyData",
	"getLobbyData", "leaveLobby", "activateGameOverlayInviteDialog",
]


func _ready() -> void:
	var ok: bool = Engine.has_singleton(&"Steam") and ClassDB.class_exists(&"SteamMultiplayerPeer")
	if not ok:
		_finish(false, "аддон не загружен")
		return
	var steam: Object = Engine.get_singleton(&"Steam")
	for method: String in REQUIRED:
		if not steam.has_method(method):
			_finish(false, "нет функции " + method)
			return
	for method: String in ["host_with_lobby", "connect_to_lobby"]:
		if not ClassDB.class_has_method(&"SteamMultiplayerPeer", method):
			_finish(false, "нет функции " + method)
			return
	if not ClassDB.is_parent_class(&"SteamMultiplayerPeer", &"MultiplayerPeer"):
		_finish(false, "SteamMultiplayerPeer несовместим с сетью Godot")
		return
	print("api ok, GodotSteam ", steam.call("get_godotsteam_version"))
	if not "--online" in OS.get_cmdline_user_args():
		_finish(true, "только проверка функций, без Steam")
		return
	var init: Dictionary = steam.call("steamInitEx", TEST_APP_ID, false)
	print("init ", init)
	if int(init.get("status", -1)) != 0:
		_finish(false, "Steam не ответил: запущен ли клиент?")
		return
	var result: Array = []
	steam.connect("lobby_created", func(status: int, id: int) -> void: result.assign([status, id]))
	steam.call("createLobby", 0, 3)  # 0 — приватное лобби
	var deadline: int = Time.get_ticks_msec() + 15000
	while result.is_empty() and Time.get_ticks_msec() < deadline:
		steam.call("run_callbacks")
		await get_tree().process_frame
	if result.is_empty() or int(result[0]) != 1:
		_finish(false, "лобби не создано: %s" % [result])
		return
	var peer: MultiplayerPeer = ClassDB.instantiate(&"SteamMultiplayerPeer") as MultiplayerPeer
	var error: int = peer.call("host_with_lobby", result[1])
	steam.call("leaveLobby", result[1])
	_finish(error == OK, "лобби создано, хост: %s" % error_string(error))


func _finish(ok: bool, message: String) -> void:
	print("STEAM %s: %s" % ["ok" if ok else "FAIL", message])
	get_tree().quit(0 if ok else 1)
