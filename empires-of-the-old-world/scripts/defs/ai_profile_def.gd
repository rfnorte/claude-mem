class_name AIProfileDef
extends Resource
## Difficulty of the AI as data (AI.md §6, GDD §11). The same code plays every
## profile: difficulty changes how fast it reacts, how far it plans, how well
## it spends and fights — never its resources, vision or rules. No field gives
## the AI anything a player could not have (no bonuses, no map knowledge).

@export var id: StringName = &""
@export var name_key: String = ""

@export_group("Reaction")
## Seconds between two strategic/economic decisions (≤ 2 Hz: ≥ 0.5 s).
@export var think_interval: float = 1.0
## Seconds between two army-control passes (target choice, regrouping).
@export var tactical_interval: float = 1.0
## Command budget (token bucket): commands the AI may issue per minute.
@export var actions_per_minute: int = 45

@export_group("Planning")
## True: reserves resources for the most important purchase instead of
## spending them on whatever is affordable now (saves for the next age).
@export var saves_for_priority: bool = true
## Purchases considered per decision (the wish list is cut there).
@export var planning_depth: int = 3
## A house is ordered when free population drops to this or below.
@export var house_margin: int = 3
## Villagers sent to build one foundation.
@export var builders_per_building: int = 2
## Production buildings that train at the same time (idle ones are skipped).
@export var max_production_buildings: int = 3

@export_group("Economy")
@export var build_order: BuildOrderDef
## Villagers wanted in each age (index 0 = first age).
@export var villager_targets: Array[int] = [20, 30, 40, 45]
## Villagers needed before researching the next age (index 0 = to age 2).
@export var age_up_villagers: Array[int] = [18, 28, 38]
## Highest age the AI researches.
@export var max_age: int = 4
## Share of gatherers per resource while developing (normalised).
@export var gather_weights: Dictionary[StringName, float] = {&"food": 0.5, &"wood": 0.35, &"gold": 0.15, &"stone": 0.0}
## Share of gatherers per resource while preparing or waging war.
@export var war_gather_weights: Dictionary[StringName, float] = {&"food": 0.45, &"wood": 0.25, &"gold": 0.3, &"stone": 0.0}
## True: shifts gatherers towards what the next wanted purchase lacks.
@export var adaptive_gathering: bool = true
## Gatherers moved from a surplus to a deficit resource per decision.
@export var rebalance_per_think: int = 2
## A drop-off is built near a resource whose nearest own drop-off is further.
@export var dropoff_distance: int = 9
## Economy technologies the AI researches when it can, in order.
@export var eco_techs: Array[StringName] = []
## Military technologies (smithing, unit upgrades), in order.
@export var military_techs: Array[StringName] = []

@export_group("Military")
## Earliest time (s) the AI starts training an army (not counting defence).
@export var military_start_seconds: float = 360.0
## Earliest time (s) of the first attack.
@export var first_attack_seconds: float = 600.0
## Unit lines the AI likes, in order (used as is without counters).
@export var army_units: Array[StringName] = [&"unit.militia", &"unit.spearman", &"unit.archer"]
## True: weights the army mix against the enemy units it has seen.
@export var uses_counters: bool = true
## Production buildings it raises for the army, in order (repeats allowed).
@export var production_buildings: Array[StringName] = [&"building.barracks", &"building.archery_range"]
## Share of the population kept as army while developing (defence).
@export var standing_army_share: float = 0.1
## Army size before an attack may start.
@export var min_attack_size: int = 10
## Own army strength / known enemy strength needed to attack.
@export var attack_strength_ratio: float = 1.4
## Share of the attacking army lost before it retreats (0 = never retreats).
@export var retreat_loss_ratio: float = 0.6
## Attack groups (2+ = attacks on several fronts).
@export var attack_groups: int = 1
## True: the army focuses the weakest enemy in reach (basic micro).
@export var focus_fire: bool = false
## True: badly wounded units leave the fight (basic micro).
@export var pull_back_wounded: bool = false
## True: villagers under attack run to a building.
@export var villagers_flee: bool = true
## True: with no army at home able to stop a small raid, the villagers near
## the raiders fight it (AIMilitary).
@export var villagers_defend: bool = false
## Enemies this close (cells) to an own building are a threat to the base.
@export var defend_radius: float = 14.0

@export_group("Scouting")
## Time (s) of the first scouting trip (< 0 = never scouts).
@export var scout_delay: float = 60.0
## Seconds between two scouting trips.
@export var rescout_interval: float = 180.0

@export_group("Strategy")
## Minimum time (s) in a state before a voluntary change (DEFENSE preempts).
@export var state_min_seconds: float = 20.0
## Time (s) spent rebuilding after a lost fight before attacking again.
@export var recovery_seconds: float = 90.0
## True: after a failed attack it raises attack_strength_ratio and favours counters.
@export var adapts: bool = true
## Increase of the attack ratio after each failed attack (with adapts).
@export var adapt_ratio_step: float = 0.2


func villager_target(age: int) -> int:
	return _for_age(villager_targets, age)


## Villagers needed to research the age after `age`; -1 when it never does.
func age_up_threshold(age: int) -> int:
	if age >= max_age or age_up_villagers.is_empty():
		return -1
	return _for_age(age_up_villagers, age)


func think_ticks(tick_seconds: float) -> int:
	return maxi(10, roundi(think_interval / tick_seconds))


func tactical_ticks(tick_seconds: float) -> int:
	return maxi(10, roundi(tactical_interval / tick_seconds))


## Reasons the data is unusable (empty = valid).
func validate() -> PackedStringArray:
	var issues: PackedStringArray = []
	if think_interval < 0.5 or tactical_interval < 0.5:
		issues.append("%s decides faster than 2 Hz" % id)
	if actions_per_minute <= 0 or planning_depth <= 0:
		issues.append("%s has no action budget or planning" % id)
	if villager_targets.is_empty() or army_units.is_empty() or production_buildings.is_empty():
		issues.append("%s lacks villager targets, army units or production buildings" % id)
	if build_order != null:
		issues.append_array(build_order.validate())
	return issues


static func _for_age(values: Array[int], age: int) -> int:
	return values[clampi(age - 1, 0, values.size() - 1)]
