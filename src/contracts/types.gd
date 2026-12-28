class_name Types
extends RefCounted
## Общие типы. Менять только через Lead (ARCHITECTURE.md, раздел 6).

enum Role { NONE, MUTE, DEAF, BLIND }
enum Phase { LOBBY, HUNT, LOOT, VOTING, EVACUATION, RESULT }
enum Gesture { LEFT, RIGHT, FORWARD, BACK, STOP, FOLLOW }
enum MarkerKind { ROUTE, COMBAT }

const PLAYABLE_ROLES: Array[Role] = [Role.MUTE, Role.DEAF, Role.BLIND]
