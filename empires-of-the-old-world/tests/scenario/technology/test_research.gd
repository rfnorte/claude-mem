extends GutTest
## Research and ages (F6, CIVILIZATIONS.md §3): costs paid when queued and
## refunded on cancel, research times, the age and building requirements,
## prerequisites, unit upgrades, gaps of a civilization's tree and content
## of other civilizations.

const MILL: StringName = &"building.mill"
const MINING_CAMP: StringName = &"building.mining_camp"
const LUMBER_CAMP: StringName = &"building.lumber_camp"
const TOWN_CENTER: StringName = &"building.town_center"

var _sim: MatchSimulation


func before_each() -> void:
	_sim = CombatFixture.simulation(Vector2i(48, 48), PlayerState.FIRST_AGE)
	CombatFixture.building(_sim, CombatFixture.HOUSE, 1, Vector2i(40, 40))
	EconomyFixture.set_stock(_sim, {&"food": 5000, &"wood": 5000, &"stone": 5000, &"gold": 5000})


func _research(building: Building, tech_id: StringName) -> CommandResult:
	return _sim.processor.execute(_sim.world, ResearchCommand.new(1, building.id, tech_id))


func _train(building: Building, unit_id: StringName) -> CommandResult:
	return _sim.processor.execute(_sim.world, TrainUnitCommand.new(1, building.id, unit_id))


func _player() -> PlayerState:
	return _sim.world.get_player(1)


func _finish(building: Building, tech_id: StringName) -> void:
	_sim.step(ResearchSystem.ticks_to_research(_sim.world, building, tech_id))


func test_advancing_an_age_needs_two_buildings_of_the_current_age() -> void:
	var centre: Building = CombatFixture.building(_sim, TOWN_CENTER, 1, Vector2i(4, 4))
	var barracks: Building = CombatFixture.building(_sim, CombatFixture.BARRACKS, 1, Vector2i(12, 4))
	assert_eq(_train(barracks, CombatFixture.SPEARMAN).reason, TechTree.AGE, "spearmen are of the second age")
	CombatFixture.building(_sim, CombatFixture.HOUSE, 1, Vector2i(30, 30))
	assert_eq(_research(centre, &"age.expansion").reason, TechTree.BUILDINGS, "houses do not count; one kind so far")
	CombatFixture.building(_sim, MILL, 1, Vector2i(20, 4), false)
	assert_eq(_research(centre, &"age.expansion").reason, TechTree.BUILDINGS, "a foundation does not count")
	CombatFixture.building(_sim, MILL, 1, Vector2i(20, 10))
	var food: int = _player().stock.amount(&"food")
	assert_true(_research(centre, &"age.expansion").ok)
	assert_eq(_player().stock.amount(&"food"), food - 450, "paid when queued")
	assert_eq(_research(centre, &"age.expansion").reason, TechTree.QUEUED)
	_sim.world.drain_events()
	_sim.step(ResearchSystem.ticks_to_research(_sim.world, centre, &"age.expansion") - 1)
	assert_eq(_player().age, 1, "not before its time")
	_sim.step()
	assert_eq(_player().age, 2)
	var events: Array[Dictionary] = _sim.world.drain_events()
	assert_eq(EconomyFixture.events_of(events, &"age_reached").size(), 1)
	assert_eq(_research(centre, &"age.expansion").reason, TechTree.RESEARCHED)
	assert_true(_train(barracks, CombatFixture.SPEARMAN).ok, "the second age opens its units")
	assert_eq(_research(centre, &"age.hegemony").reason, TechTree.AGE, "one age at a time")


func test_age_research_time_is_sixty_seconds() -> void:
	var centre: Building = CombatFixture.building(_sim, TOWN_CENTER, 1, Vector2i(4, 4))
	assert_eq(ResearchSystem.ticks_to_research(_sim.world, centre, &"age.expansion"), 1200, "60 s at 20 Hz")


func test_prerequisites_and_cancel_refund() -> void:
	_player().age = 3
	var camp: Building = CombatFixture.building(_sim, LUMBER_CAMP, 1, Vector2i(4, 4))
	assert_eq(_research(camp, &"tech.two_man_saw").reason, TechTree.PREREQUISITE)
	assert_true(_research(camp, &"tech.iron_axes").ok)
	assert_eq(_research(camp, &"tech.two_man_saw").reason, TechTree.PREREQUISITE, "queued is not researched")
	var food: int = _player().stock.amount(&"food")
	var wood: int = _player().stock.amount(&"wood")
	_sim.step(50)
	assert_true(_sim.processor.execute(_sim.world, CancelTrainCommand.new(1, camp.id, 0)).ok)
	assert_eq(_player().stock.amount(&"food"), food + 100, "full refund")
	assert_eq(_player().stock.amount(&"wood"), wood + 50)
	assert_eq(camp.train_ticks, 0)
	assert_true(_research(camp, &"tech.iron_axes").ok)
	_finish(camp, &"tech.iron_axes")
	assert_true(_player().has_researched(&"tech.iron_axes"))
	assert_almost_eq(_sim.world.unit_def_for(1, CombatFixture.VILLAGER).gather_factor(&"wood"), 1.15, 0.0001)
	assert_true(_research(camp, &"tech.two_man_saw").ok)


func test_research_and_training_share_the_queue_in_order() -> void:
	_player().age = 3
	var barracks: Building = CombatFixture.building(_sim, CombatFixture.BARRACKS, 1, Vector2i(10, 10))
	assert_true(_research(barracks, &"tech.line_soldier").ok)
	assert_true(_train(barracks, CombatFixture.MILITIA).ok)
	var research_ticks: int = ResearchSystem.ticks_to_research(_sim.world, barracks, &"tech.line_soldier")
	_sim.step(research_ticks)
	assert_true(_player().has_researched(&"tech.line_soldier"))
	assert_eq(barracks.queue, [&"unit.line_soldier"] as Array[StringName], "the queued militia is upgraded too")
	_sim.world.drain_events()
	_sim.step(ProductionSystem.train_ticks_of(_sim.world.unit_def_for(1, &"unit.line_soldier"), barracks))
	var trained: Array[Dictionary] = EconomyFixture.events_of(_sim.world.drain_events(), &"unit_trained")
	assert_eq(trained.size(), 1)
	var unit_id: int = trained[0]["unit"]
	assert_eq(_sim.world.get_entity(unit_id).def.id, &"unit.line_soldier")


func test_upgrades_change_existing_units_and_keep_their_wounds() -> void:
	_player().age = 4
	var militia: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(20, 20))
	var enemy: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 2, Vector2i(30, 20))
	militia.hp = militia.def.max_hp - 10
	ResearchSystem.complete(_sim.world, 1, &"tech.line_soldier")
	assert_eq(militia.def.id, &"unit.line_soldier")
	assert_eq(militia.hp, militia.def.max_hp - 10, "the same wound on the new max")
	assert_eq(enemy.def.id, CombatFixture.MILITIA, "other players are not upgraded")
	ResearchSystem.complete(_sim.world, 1, &"tech.veteran_guard")
	assert_eq(militia.def.id, &"unit.veteran_guard")
	assert_eq(_sim.world.stats_of(1).current_unit(CombatFixture.MILITIA), &"unit.veteran_guard")
	var barracks: Building = CombatFixture.building(_sim, CombatFixture.BARRACKS, 1, Vector2i(10, 10))
	assert_eq(TechTree.trainable_at(_sim.world, barracks)[0], &"unit.veteran_guard", "the barracks offers the latest")


func test_gaps_of_a_civilization_tree() -> void:
	_sim.world.set_civilization(1, &"civ.byzantine")
	_player().age = 4
	var stable: Building = CombatFixture.building(_sim, &"building.stable", 1, Vector2i(10, 10))
	assert_eq(_research(stable, &"tech.light_cavalry").reason, TechTree.DISABLED)
	var range_building: Building = CombatFixture.building(_sim, &"building.archery_range", 1, Vector2i(20, 10))
	assert_true(_research(range_building, &"tech.crossbowman").ok)
	_finish(range_building, &"tech.crossbowman")
	assert_eq(_research(range_building, &"tech.heavy_crossbowman").reason, TechTree.DISABLED)
	assert_false(TechTree.researchable_at(_sim.world, stable).has(&"tech.light_cavalry"), "not offered")
	assert_true(TechTree.researchable_at(_sim.world, stable).has(&"tech.elite_knight"))


func test_mongol_lamellar_gap_hides_what_depends_on_it() -> void:
	_sim.world.set_civilization(1, &"civ.mongol")
	_player().age = 4
	assert_eq(TechTree.tech_status(_sim.world, 1, &"tech.lamellar"), TechTree.DISABLED)
	assert_eq(TechTree.tech_status(_sim.world, 1, &"tech.veteran_guard"), TechTree.DISABLED)
	assert_eq(TechTree.tech_status(_sim.world, 1, &"tech.mail"), TechTree.OK)


func test_content_of_other_civilizations_is_refused() -> void:
	_sim.world.set_civilization(1, &"civ.viking")
	_player().age = 4
	var barracks: Building = CombatFixture.building(_sim, CombatFixture.BARRACKS, 1, Vector2i(10, 10))
	assert_eq(_train(barracks, &"unit.skutatos").reason, TechTree.OTHER_CIV)
	assert_true(_train(barracks, &"unit.ulfhednar").ok, "the civilization's own unique unit")
	assert_eq(TechTree.trainable_at(_sim.world, barracks), [&"unit.militia", &"unit.spearman", &"unit.ulfhednar", &"unit.skald"] as Array[StringName],
		"F10: the special unit too")
	var hippodrome: BuildingDef = EconomyFixture.building_def(_sim, &"building.hippodrome")
	assert_eq(PlacementRules.check(_sim.world, 1, hippodrome, Vector2i(30, 10)), TechTree.OTHER_CIV)
	var longhall: BuildingDef = EconomyFixture.building_def(_sim, &"building.longhall")
	assert_eq(PlacementRules.check(_sim.world, 1, longhall, Vector2i(30, 10)), &"")
	assert_eq(TechTree.tech_status(_sim.world, 1, &"tech.greek_fire"), TechTree.OTHER_CIV)
	assert_eq(TechTree.tech_status(_sim.world, 1, &"tech.blood_oath"), TechTree.OK)


func test_no_civilization_sees_no_unique_content() -> void:
	_player().age = 4
	var barracks: Building = CombatFixture.building(_sim, CombatFixture.BARRACKS, 1, Vector2i(10, 10))
	assert_eq(TechTree.trainable_at(_sim.world, barracks), [&"unit.militia", &"unit.spearman"] as Array[StringName])
	assert_eq(_train(barracks, &"unit.ji_halberdier").reason, TechTree.OTHER_CIV)


func test_research_survives_a_save_mid_way() -> void:
	_player().age = 2
	var smith: Building = CombatFixture.building(_sim, &"building.blacksmith", 1, Vector2i(10, 10))
	assert_true(_research(smith, &"tech.forging").ok)
	_sim.step(300)
	var world: World = _sim.world
	var restored: World = World.from_dict(EconomyFixture.json(world.to_dict()), world.map.terrains,
		world.map.obstacle_defs, world.unit_defs)
	var other: MatchSimulation = MatchSimulation.new(restored)
	var left: int = ResearchSystem.ticks_to_research(world, smith, &"tech.forging") - 300
	_sim.step(left)
	other.step(left)
	assert_true(other.world.get_player(1).has_researched(&"tech.forging"))
	assert_eq(other.world.state_hash(), _sim.world.state_hash(), "same result as without the save")
