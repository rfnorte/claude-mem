class_name ConditionCatalog
extends RefCounted
## The closed catalogue of mission conditions (CAMPAIGN.md §2.1). A new kind
## is added here, with its fields in FIELDS (checked by MissionValidator) and
## a unit test. Fields: player, target, area, compare, value (ConditionDef).

## kind -> fields that must reference something ("target" means by kind: tag,
## def, resource, tech, objective, variable, timer or trigger).
const FIELDS: Dictionary[StringName, PackedStringArray] = {
	&"time_elapsed": [],
	&"timer_expired": ["timer"],
	&"units_in_area": ["area"],
	&"tag_in_area": ["tag", "area"],
	&"tag_alive": ["tag"],
	&"tag_destroyed": ["tag"],
	&"count": ["def"],
	&"resource_amount": ["resource"],
	&"gathered": ["resource"],
	&"tech_researched": ["tech"],
	&"age_reached": [],
	&"objective_completed": ["objective"],
	&"objective_failed": ["objective"],
	&"variable_compare": ["variable"],
	&"player_eliminated": [],
	&"hero_hp_below": ["tag"],
	&"trigger_fired": ["trigger"],
}
const COMPARISONS: Array[StringName] = [&">=", &">", &"<=", &"<", &"==", &"!="]


static func is_known(kind: StringName) -> bool:
	return FIELDS.has(kind)


static func compare(left: float, comparison: StringName, right: float) -> bool:
	match comparison:
		&">=":
			return left >= right
		&">":
			return left > right
		&"<=":
			return left <= right
		&"<":
			return left < right
		&"==":
			return is_equal_approx(left, right)
		&"!=":
			return not is_equal_approx(left, right)
	return false


## Whether `condition` holds now. Unknown kinds never hold (the validator reports them).
static func evaluate(runner: MissionRunner, condition: ConditionDef) -> bool:
	var world: World = runner.world
	var state: MissionState = runner.state
	match condition.kind:
		&"time_elapsed":
			return compare(runner.elapsed_seconds(), condition.compare, condition.value)
		&"timer_expired":
			return state.timers.has(condition.target) and world.tick_count >= state.timer_end(condition.target)
		&"units_in_area":
			return compare(units_in_area(runner, condition), condition.compare, condition.value)
		&"tag_in_area":
			return _tag_in_area(runner, condition)
		&"tag_alive":
			return compare(world.tags.alive_count(world, condition.target), condition.compare, condition.value)
		&"tag_destroyed":
			return world.tags.has_tag(condition.target) and world.tags.alive_count(world, condition.target) == 0
		&"count":
			return compare(count_of(world, condition.player, condition.target), condition.compare, condition.value)
		&"objective_completed":
			return state.objective(condition.target) == MissionState.Objective.COMPLETED
		&"objective_failed":
			return state.objective(condition.target) == MissionState.Objective.FAILED
		&"variable_compare":
			var current: float = state.variables.get(condition.target, 0.0)
			return compare(current, condition.compare, condition.value)
		&"hero_hp_below":
			return _hero_hp_below(world, condition)
		&"trigger_fired":
			return state.times_fired(condition.target) > 0
	return _evaluate_player(runner, condition)


## The kinds about a player's economy and survival.
static func _evaluate_player(runner: MissionRunner, condition: ConditionDef) -> bool:
	var world: World = runner.world
	var player: PlayerState = world.get_player(condition.player)
	if player == null:
		return false
	match condition.kind:
		&"resource_amount":
			return compare(player.stock.amount(condition.target), condition.compare, condition.value)
		&"gathered":
			var key: String = "gathered_" + String(condition.target)
			return compare(world.match_stats.value(condition.player, key), condition.compare, condition.value)
		&"tech_researched":
			return player.has_researched(condition.target)
		&"age_reached":
			return compare(player.age, condition.compare, condition.value)
		&"player_eliminated":
			return not VictorySystem.assets_by_player(world).has(condition.player)
	return false


## Living units of `condition.player` (0: any player but nature) of def
## `condition.target` (empty: any) standing in the area.
static func units_in_area(runner: MissionRunner, condition: ConditionDef) -> int:
	var area: MissionAreaDef = runner.mission.get_area(condition.area)
	if area == null:
		return 0
	var found: int = 0
	for entity: Entity in runner.world.get_entities():
		if entity.hp <= 0 or not area.rect.has_point(entity.get_cell()):
			continue
		if (condition.player == 0 and entity.owner <= 0) or (condition.player != 0 and entity.owner != condition.player):
			continue
		if condition.target.is_empty() or entity.def.id == condition.target or entity.def.line_id() == condition.target:
			found += 1
	return found


## Living units of `player` of the def or line `def_id`, plus its finished buildings of that def.
static func count_of(world: World, player: int, def_id: StringName) -> int:
	var found: int = 0
	for entity: Entity in world.get_entities():
		if entity.owner == player and entity.hp > 0 and (entity.def.id == def_id or entity.def.line_id() == def_id):
			found += 1
	for building: Building in world.get_buildings():
		if building.owner == player and building.complete and building.def.id == def_id:
			found += 1
	return found


## value <= 0: every living tagged unit is in the area (and there is one);
## otherwise the number of tagged units in it, compared with value.
static func _tag_in_area(runner: MissionRunner, condition: ConditionDef) -> bool:
	var area: MissionAreaDef = runner.mission.get_area(condition.area)
	var units: Array[Entity] = runner.world.tags.units(runner.world, condition.target)
	if area == null or units.is_empty():
		return false
	var inside: int = 0
	for entity: Entity in units:
		if area.rect.has_point(entity.get_cell()):
			inside += 1
	if condition.value <= 0.0:
		return inside == units.size()
	return compare(inside, condition.compare, condition.value)


## A tagged unit is below `value` of its hit points, or none is left alive.
static func _hero_hp_below(world: World, condition: ConditionDef) -> bool:
	var units: Array[Entity] = world.tags.units(world, condition.target)
	if units.is_empty():
		return world.tags.has_tag(condition.target)
	for entity: Entity in units:
		if float(entity.hp) < float(entity.def.max_hp) * condition.value:
			return true
	return false
