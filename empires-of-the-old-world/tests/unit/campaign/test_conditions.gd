extends GutTest
## F9 ConditionCatalog (CAMPAIGN.md §2.1): every kind of the closed catalogue
## evaluated against a small match, and the comparisons.

const F = preload("res://tests/fixtures/mission_fixture.gd")

var _sim: MatchSimulation


func before_each() -> void:
	_sim = F.run(F.mission())
	_sim.step(1)


func _holds(condition: ConditionDef) -> bool:
	return ConditionCatalog.evaluate(_sim.mission, condition)


func test_comparisons() -> void:
	assert_true(ConditionCatalog.compare(2.0, &">=", 2.0))
	assert_false(ConditionCatalog.compare(2.0, &">", 2.0))
	assert_true(ConditionCatalog.compare(1.0, &"<", 2.0))
	assert_true(ConditionCatalog.compare(2.0, &"<=", 2.0))
	assert_true(ConditionCatalog.compare(2.0, &"==", 2.0))
	assert_true(ConditionCatalog.compare(1.0, &"!=", 2.0))
	assert_false(ConditionCatalog.compare(1.0, &"??", 2.0), "unknown comparison never holds")


func test_every_kind_has_a_field_list_and_unknown_kinds_never_hold() -> void:
	for kind: StringName in ConditionCatalog.FIELDS:
		assert_true(ConditionCatalog.is_known(kind))
	assert_false(_holds(F.cond(&"no_such_kind")))


func test_time_and_timers() -> void:
	assert_false(_holds(F.cond(&"time_elapsed", &"", 2.0)))
	_sim.step(40)
	assert_true(_holds(F.cond(&"time_elapsed", &"", 2.0)))
	assert_false(_holds(F.cond(&"timer_expired", &"wait")), "never started")
	_sim.mission.state.timers[&"wait"] = [_sim.world.tick_count + 10, "L"]
	assert_false(_holds(F.cond(&"timer_expired", &"wait")))
	_sim.step(10)
	assert_true(_holds(F.cond(&"timer_expired", &"wait")))


func test_areas_tags_and_heroes() -> void:
	var hero: Entity = CombatFixture.unit(_sim, &"unit.knight", 1, Vector2i(21, 21))
	_sim.world.tags.tag_unit(&"hero", hero.id)
	assert_true(_holds(F.cond(&"units_in_area", &"", 1.0, 1, &"gate")))
	assert_true(_holds(F.cond(&"units_in_area", &"unit.knight", 1.0, 1, &"gate")))
	assert_false(_holds(F.cond(&"units_in_area", &"unit.villager", 1.0, 1, &"gate")))
	assert_true(_holds(F.cond(&"units_in_area", &"", 1.0, 0, &"home")), "player 0 = any player")
	assert_true(_holds(F.cond(&"tag_in_area", &"hero", 0.0, 1, &"gate")), "value 0 = all of them")
	assert_false(_holds(F.cond(&"tag_in_area", &"hero", 0.0, 1, &"home")))
	assert_true(_holds(F.cond(&"tag_alive", &"hero", 1.0)))
	assert_false(_holds(F.cond(&"tag_destroyed", &"hero")))
	assert_false(_holds(F.cond(&"hero_hp_below", &"hero", 0.5)))
	hero.hp = hero.def.max_hp / 4
	assert_true(_holds(F.cond(&"hero_hp_below", &"hero", 0.5)))
	_sim.world.remove_entity(hero.id)
	assert_true(_holds(F.cond(&"tag_destroyed", &"hero")))
	assert_true(_holds(F.cond(&"hero_hp_below", &"hero", 0.5)), "a dead hero is below any share")
	assert_false(_holds(F.cond(&"tag_destroyed", &"nobody")), "a tag that never had members is not destroyed")


func test_counts_economy_and_ages() -> void:
	assert_true(_holds(F.cond(&"count", &"unit.villager", 1.0)))
	assert_false(_holds(F.cond(&"count", &"building.barracks", 1.0)))
	CombatFixture.building(_sim, &"building.barracks", 1, Vector2i(10, 10))
	assert_true(_holds(F.cond(&"count", &"building.barracks", 1.0)))
	CombatFixture.building(_sim, &"building.house", 1, Vector2i(14, 14), false)
	assert_false(_holds(F.cond(&"count", &"building.house", 1.0)), "foundations do not count")
	var stock: ResourceStock = _sim.world.get_player(1).stock
	assert_true(_holds(F.cond(&"resource_amount", &"wood", stock.amount(&"wood"))))
	assert_false(_holds(F.cond(&"resource_amount", &"wood", stock.amount(&"wood") + 1)))
	_sim.world.match_stats.add(1, "gathered_food", 300)
	assert_true(_holds(F.cond(&"gathered", &"food", 300.0)))
	assert_true(_holds(F.cond(&"age_reached", &"", 4.0)))
	assert_false(_holds(F.cond(&"tech_researched", &"tech.forging")))
	_sim.world.get_player(1).researched.append(&"tech.forging")
	assert_true(_holds(F.cond(&"tech_researched", &"tech.forging")))
	assert_false(_holds(F.cond(&"resource_amount", &"wood", 0.0, 7)), "unknown players never hold")


func test_mission_state_kinds() -> void:
	var state: MissionState = _sim.mission.state
	state.objectives[&"a"] = MissionState.Objective.COMPLETED
	state.objectives[&"b"] = MissionState.Objective.FAILED
	assert_true(_holds(F.cond(&"objective_completed", &"a")))
	assert_false(_holds(F.cond(&"objective_completed", &"b")))
	assert_true(_holds(F.cond(&"objective_failed", &"b")))
	state.variables[&"honour"] = 3.0
	assert_true(_holds(F.cond(&"variable_compare", &"honour", 3.0, 1, &"", &"==")))
	assert_true(_holds(F.cond(&"variable_compare", &"missing", 0.0, 1, &"", &"==")), "unset variables are 0")
	assert_false(_holds(F.cond(&"trigger_fired", &"t")))
	state.fired[&"t"] = 1
	assert_true(_holds(F.cond(&"trigger_fired", &"t")))


func test_player_eliminated() -> void:
	assert_true(_holds(F.cond(&"player_eliminated", &"", 1.0, 2)), "the enemy has nothing")
	assert_false(_holds(F.cond(&"player_eliminated", &"", 1.0, 1)))
