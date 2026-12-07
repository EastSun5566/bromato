class_name RunProgression
extends RefCounted

const UPGRADES := {
	"rapid_fire": {"name": "Rapid Fire", "limit": 6},
	"split_shot": {"name": "Split Shot", "limit": 2},
	"fleet_feet": {"name": "Fleet Feet", "limit": 5},
	"vitality": {"name": "Vitality", "limit": 5},
	"magnet": {"name": "Magnet", "limit": 5},
}
var level: int = 1
var xp: int = 0
var stacks: Dictionary = {}
var offers: Array[String] = []

func count(id: String) -> int:
	return stacks.get(id, 0)

func eligible() -> Array[String]:
	var result: Array[String] = []
	for id: String in UPGRADES:
		if count(id) < UPGRADES[id].limit:
			result.append(id)
	return result

func is_maxed() -> bool:
	return eligible().is_empty()

func required_xp() -> int:
	return 5 + 3 * (level - 1)

func add_xp(amount: int) -> void:
	if not is_maxed():
		xp += maxi(0, amount)

# Only one pending selection; overflow stays until this selection is committed.
func begin_level_up(rng: RandomNumberGenerator) -> bool:
	if not offers.is_empty() or is_maxed() or xp < required_xp():
		return false
	xp -= required_xp()
	level += 1
	var candidates := eligible()
	while offers.size() < 3 and not candidates.is_empty():
		var index := rng.randi_range(0, candidates.size() - 1)
		offers.append(candidates[index])
		candidates.remove_at(index)
	return true

func choose(id: String) -> bool:
	if not offers.has(id) or not add_stack(id):
		return false
	offers.clear()
	return true

func add_stack(id: String) -> bool:
	if not UPGRADES.has(id) or count(id) >= UPGRADES[id].limit:
		return false
	stacks[id] = count(id) + 1
	return true

func firing_interval(base: float) -> float:
	return base * pow(0.85, count("rapid_fire"))

func projectile_count() -> int:
	return 1 + count("split_shot")

func movement_speed(base: float) -> float:
	return base * (1.0 + 0.1 * count("fleet_feet"))

func pickup_radius() -> float:
	return 80.0 + 30.0 * count("magnet")
