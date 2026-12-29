class_name Types
extends RefCounted
## Общие типы. Менять только через Lead (ARCHITECTURE.md, раздел 6).

enum Role { NONE, MUTE, DEAF, BLIND }
enum Phase { LOBBY, HUNT, LOOT, VOTING, EVACUATION, CHOICE, RESULT }
## Финал: вернуть себе чувства или закрыть разлом (Q-08).
enum Ending { NONE, RESTORE, SAVE }
## DANGER — «Берегись!»: так немая передаёт глухой крик слепой.
enum Gesture { LEFT, RIGHT, FORWARD, BACK, STOP, FOLLOW, DANGER }
## Голосовые команды глухой слепой. Стороны — как их видит сама глухая.
enum Command { ATTACK, DODGE, LEFT, RIGHT, BEHIND, COME, TRACK }
## Крики слепой. Их слышит немая; глухая — никогда.
enum Shout { DANGER, HEAR, COME, WHERE }
## Бок монстра, где открыто слабое место.
enum Side { LEFT, RIGHT, BACK }
enum MarkerKind { ROUTE, COMBAT }

const PLAYABLE_ROLES: Array[Role] = [Role.MUTE, Role.DEAF, Role.BLIND]
const ROLE_NAMES: Dictionary[Role, String] = {
	Role.NONE: "—", Role.MUTE: "Немая", Role.DEAF: "Глухая", Role.BLIND: "Слепая",
}
const ROLE_COLORS: Dictionary[Role, Color] = {
	Role.NONE: Color.GRAY,
	Role.MUTE: Color(1.0, 0.66, 0.16),
	Role.DEAF: Color(0.16, 0.76, 0.85),
	Role.BLIND: Color(0.92, 0.24, 0.24),
}
## Слои видимости: слепая рисует стены и силуэты услышанного.
const LAYER_WORLD: int = 1
const LAYER_ACTORS: int = 2
## Следы, вибрации и трещину видит только глухая.
const LAYER_TRACKS: int = 4
const LAYER_WEAK_SPOT: int = 8
const LAYER_ECHO: int = 16
const CAMERA_MASKS: Dictionary[Role, int] = {
	Role.MUTE: LAYER_WORLD | LAYER_ACTORS,
	Role.DEAF: LAYER_WORLD | LAYER_ACTORS | LAYER_TRACKS | LAYER_WEAK_SPOT,
	Role.BLIND: LAYER_WORLD | LAYER_ECHO,
}
