extends TestCase
## Набор сигналов совпадает с ARCHITECTURE.md, раздел 6.

const EXPECTED: Array[String] = [
	"phase_changed", "team_health_changed", "player_attacked", "player_dodged",
	"enemy_windup_started", "enemy_attack_resolved", "enemy_damaged", "enemy_died",
	"marker_placed", "marker_removed", "gesture_shown", "note_updated",
	"loot_spawned", "vote_updated", "vote_finished", "upgrade_applied", "match_ended",
	"enemy_critical", "enemy_enraged", "track_left", "lure_thrown", "command_given", "noise_made", "bot_pointed",
	"monster_spawned", "critter_noticed", "critter_windup", "critter_bit", "critter_hurt", "critter_died", "swarm_cleared", "player_climbed", "monster_robbed",
	"trap_pulled", "trap_fired", "brute_shrugged", "armor_torn", "armor_grown",
	"weapon_taken", "weapon_thrown", "weapon_struck", "weapon_broken", "foam_sprayed",
	"echo_pulsed", "shout_given", "enemy_inhaled", "ability_used", "enemy_stunned", "lights_out", "lights_restored", "enemy_phase", "impact", "player_knocked", "player_slimed", "bot_spoke",
]


func test_signals() -> void:
	var names: Array[String] = []
	var script: GDScript = load("res://src/contracts/event_bus.gd") as GDScript
	for item: Dictionary in script.get_script_signal_list():
		names.append(item["name"])
	names.sort()
	var expected: Array[String] = EXPECTED.duplicate()
	expected.sort()
	check_equal(names, expected, "сигналы шины")
