extends GutTest
## AI profiles and build orders (AI.md §3–5): the data is valid, names only
## content that exists, and the difficulties differ in planning and
## efficiency in the right order (no resource bonus exists to differ in).

const LEVELS: Array[StringName] = [&"easy", &"normal", &"hard"]

var _profiles: Array[AIProfileDef] = []


func before_all() -> void:
	for level: StringName in LEVELS:
		_profiles.append(AIPlayer.load_profile(level))


func test_every_profile_loads_and_validates() -> void:
	for index: int in LEVELS.size():
		var profile: AIProfileDef = _profiles[index]
		assert_not_null(profile, String(LEVELS[index]))
		assert_eq(profile.validate(), PackedStringArray(), String(LEVELS[index]))
		assert_not_null(profile.build_order, "%s has an opening" % LEVELS[index])


func test_unknown_difficulty_has_no_profile() -> void:
	assert_null(AIPlayer.load_profile(&"impossible"))


func test_profiles_name_existing_units_buildings_and_techs() -> void:
	var units: DefCatalog = World.load_unit_defs()
	var buildings: DefCatalog = WorldMap.load_object_defs()
	var techs: DefCatalog = World.load_tech_defs()
	for profile: AIProfileDef in _profiles:
		for unit_id: StringName in profile.army_units:
			assert_not_null(units.get_by_id(unit_id), "%s: %s" % [profile.id, unit_id])
		for building_id: StringName in profile.production_buildings:
			assert_true(buildings.has_id(building_id), "%s: %s" % [profile.id, building_id])
		for tech_id: StringName in profile.eco_techs + profile.military_techs:
			assert_not_null(techs.get_by_id(tech_id), "%s: %s" % [profile.id, tech_id])
		for step: BuildOrderStep in profile.build_order.steps:
			var catalog: DefCatalog = units
			if step.kind == BuildOrderStep.Kind.RESEARCH:
				catalog = techs
			elif step.kind == BuildOrderStep.Kind.BUILD:
				catalog = buildings
			assert_true(catalog.has_id(step.item), "%s opening: %s" % [profile.id, step.item])


## Regression (soak): the age-4 requirement (an age-3 building) was not in the
## AI's list, so Hard waited for that age for good.
func test_the_ai_knows_enough_buildings_for_every_age_requirement() -> void:
	var buildings: DefCatalog = WorldMap.load_object_defs()
	var techs: DefCatalog = World.load_tech_defs()
	for tech_id: StringName in techs.ids():
		var age_def: AgeDef = techs.get_by_id(tech_id) as AgeDef
		if age_def == null or age_def.required_buildings <= 0:
			continue
		var known: int = 0
		for building_id: StringName in AIBuilder.AGE_BUILDINGS:
			var def: BuildingDef = buildings.get_by_id(building_id) as BuildingDef
			assert_not_null(def, String(building_id))
			if def != null and def.age == age_def.age:
				known += 1
		assert_gte(known, age_def.required_buildings, "%s needs %d buildings of age %d" % [
			tech_id, age_def.required_buildings, age_def.age])


func test_harder_profiles_think_faster_and_plan_deeper() -> void:
	for index: int in range(1, _profiles.size()):
		var easier: AIProfileDef = _profiles[index - 1]
		var harder: AIProfileDef = _profiles[index]
		var label: String = "%s vs %s" % [easier.id, harder.id]
		assert_true(harder.think_interval <= easier.think_interval, label)
		assert_true(harder.think_interval >= 0.5, "decisions stay at or below 2 Hz")
		assert_gt(harder.actions_per_minute, easier.actions_per_minute, label)
		assert_gt(harder.planning_depth, easier.planning_depth, label)
		assert_true(harder.max_production_buildings >= easier.max_production_buildings, label)
		assert_true(harder.villager_target(2) >= easier.villager_target(2), label)
		assert_true(harder.max_age >= easier.max_age, label)
		assert_true(harder.attack_strength_ratio <= easier.attack_strength_ratio, label)
		assert_true(harder.state_min_seconds <= easier.state_min_seconds, label)
		assert_true(harder.army_units.size() >= easier.army_units.size(), label)


func test_easy_is_simpler_not_handicapped_by_resources() -> void:
	var easy: AIProfileDef = _profiles[0]
	assert_false(easy.saves_for_priority)
	assert_false(easy.uses_counters)
	assert_false(easy.adapts)
	assert_lt(easy.scout_delay, 0.0, "easy does not scout")
	# Every profile gathers with the same rules: only the weights differ.
	for profile: AIProfileDef in _profiles:
		var total: float = 0.0
		for share: float in profile.gather_weights.values():
			total += share
		assert_almost_eq(total, 1.0, 0.01, "%s gather weights" % profile.id)


func test_age_thresholds_and_targets_follow_the_age() -> void:
	var normal: AIProfileDef = _profiles[1]
	assert_eq(normal.age_up_threshold(1), normal.age_up_villagers[0])
	assert_eq(normal.age_up_threshold(normal.max_age), -1, "no age after the last one")
	assert_eq(normal.villager_target(1), normal.villager_targets[0])
	assert_eq(normal.villager_target(9), normal.villager_targets[-1], "clamped to the last age")
	assert_eq(normal.think_ticks(SimClock.TICK_SECONDS), roundi(normal.think_interval / SimClock.TICK_SECONDS))


func test_invalid_profile_reports_its_issues() -> void:
	var broken: AIProfileDef = AIProfileDef.new()
	broken.id = &"ai.broken"
	broken.think_interval = 0.1
	broken.actions_per_minute = 0
	broken.army_units = []
	assert_eq(broken.validate().size(), 3)
	var order: BuildOrderDef = BuildOrderDef.new()
	assert_eq(order.validate().size(), 1, "an opening without steps")
