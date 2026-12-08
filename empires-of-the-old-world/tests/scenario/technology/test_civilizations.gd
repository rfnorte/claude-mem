extends GutTest
## The four civilizations (F6, CIVILIZATIONS.md §2): every bonus reaches the
## owner's effective defs, and only the owner's; the bonuses that act in play
## (gathering, training, plunder, fury, work rate) change the result of the
## simulation as designed. Exact values per civilization are also locked by
## the balance snapshot (tests/balance).

const BYZANTINE: StringName = &"civ.byzantine"
const VIKING: StringName = &"civ.viking"
const MONGOL: StringName = &"civ.mongol"
const CHINESE: StringName = &"civ.chinese"

var _sim: MatchSimulation


func before_each() -> void:
	_sim = CombatFixture.simulation(Vector2i(40, 40))


func _unit(player_id: int, unit_id: StringName) -> UnitDef:
	return _sim.world.unit_def_for(player_id, unit_id)


func _building(player_id: int, building_id: StringName) -> BuildingDef:
	return _sim.world.building_def_for(player_id, building_id)


func test_every_civilization_is_complete_data() -> void:
	var civs: DefCatalog = _sim.world.civ_defs
	assert_eq(civs.ids().size(), 4)
	for civ_id: StringName in [BYZANTINE, VIKING, MONGOL, CHINESE]:
		var civ: CivilizationDef = civs.get_by_id(civ_id) as CivilizationDef
		assert_not_null(civ, "%s exists" % civ_id)
		assert_eq(civ.unique_units.size(), 2, "%s: a unique unit and a special unit (F10)" % civ_id)
		assert_eq(civ.unique_buildings.size(), 1, "%s: one characteristic building" % civ_id)
		assert_eq(civ.unique_techs.size(), 2, "%s: two unique technologies" % civ_id)
		assert_eq(civ.disabled_techs.size(), 2, "%s: two gaps in the tree" % civ_id)
		assert_eq(civ.bonus_keys.size(), civ.modifiers.size() + civ.effects.size(), "%s: one text per bonus" % civ_id)
		assert_false(civ.architecture.is_empty(), "%s has its own architecture" % civ_id)


func test_byzantine_bonuses() -> void:
	assert_true(_sim.world.set_civilization(1, BYZANTINE))
	assert_almost_eq(_unit(1, CombatFixture.VILLAGER).gather_factor(&"gold"), 1.1, 0.0001, "gold gathered +10%")
	assert_almost_eq(_unit(1, CombatFixture.VILLAGER).gather_factor(&"wood"), 1.0, 0.0001)
	assert_eq(_building(1, CombatFixture.TOWN_CENTER).max_hp, 2880, "fortifications +20% hit points")
	assert_eq(_building(1, CombatFixture.HOUSE).max_hp, 550, "houses are not fortifications")
	assert_eq(_sim.world.tech_def_for(1, &"tech.forging").cost, {&"food": 128} as Dictionary[StringName, int], "smithing -15%")
	assert_eq(_sim.world.tech_def_for(1, &"age.expansion").cost[&"food"], 450, "ages are not smithing")
	_assert_neutral(2)


func test_viking_bonuses() -> void:
	assert_true(_sim.world.set_civilization(1, VIKING))
	assert_almost_eq(_unit(1, CombatFixture.VILLAGER).gather_factor(&"wood"), 1.1, 0.0001, "wood gathered +10%")
	assert_almost_eq(_unit(1, CombatFixture.MILITIA).speed, 1.6 * 1.1, 0.0001, "infantry +10% speed")
	assert_almost_eq(_unit(1, &"unit.ulfhednar").speed, 1.9 * 1.1, 0.0001, "the unique unit is infantry too")
	assert_almost_eq(_unit(1, CombatFixture.VILLAGER).speed, 1.8, 0.0001, "villagers are not infantry")
	assert_almost_eq(_sim.world.stats_of(1).effect(EffectDef.Type.PLUNDER), 0.1, 0.0001)
	_assert_neutral(2)


func test_mongol_bonuses() -> void:
	assert_true(_sim.world.set_civilization(1, MONGOL))
	assert_eq(_building(1, CombatFixture.HOUSE).cost, {&"wood": 15} as Dictionary[StringName, int], "houses half price")
	assert_almost_eq(_unit(1, CombatFixture.KNIGHT).speed, 2.3 * 1.1, 0.0001, "cavalry +10% speed")
	assert_almost_eq(_unit(1, &"unit.steppe_rider").speed, 2.7 * 1.1, 0.0001)
	assert_almost_eq(_building(1, CombatFixture.BARRACKS).build_time, 37.5, 0.0001, "military buildings 25% faster")
	assert_almost_eq(_building(1, CombatFixture.HOUSE).build_time, 25.0, 0.0001)
	assert_eq(_building(1, &"building.farm").resource_amount, 225, "farms hold 10% less (the trade-off)")
	_assert_neutral(2)


func test_chinese_bonuses() -> void:
	assert_true(_sim.world.set_civilization(1, CHINESE))
	assert_almost_eq(_unit(1, CombatFixture.VILLAGER).train_time, 17.4, 0.0001, "villagers 13% faster")
	assert_eq(_building(1, &"building.farm").resource_amount, 288, "farms +15%")
	assert_eq(_unit(1, CombatFixture.RAM).max_hp, 201, "siege +15% hit points")
	assert_eq(_unit(1, CombatFixture.CATAPULT).max_hp, 69)
	_assert_neutral(2)


func _assert_neutral(player_id: int) -> void:
	assert_almost_eq(_unit(player_id, CombatFixture.VILLAGER).gather_factor(&"gold"), 1.0, 0.0001, "the other player: no bonus")
	assert_almost_eq(_unit(player_id, CombatFixture.MILITIA).speed, 1.6, 0.0001)
	assert_eq(_building(player_id, CombatFixture.TOWN_CENTER).max_hp, 2400)
	assert_eq(_building(player_id, CombatFixture.HOUSE).cost, {&"wood": 30} as Dictionary[StringName, int])
	assert_eq(_building(player_id, &"building.farm").resource_amount, 250)
	assert_almost_eq(_unit(player_id, CombatFixture.VILLAGER).train_time, 20.0, 0.0001)


func test_choosing_a_civilization_moves_existing_units_onto_it() -> void:
	var militia: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(5, 5))
	var centre: Building = CombatFixture.building(_sim, CombatFixture.TOWN_CENTER, 1, Vector2i(10, 10))
	assert_true(_sim.world.set_civilization(1, VIKING))
	assert_almost_eq(militia.def.speed, 1.76, 0.0001)
	assert_true(_sim.world.set_civilization(1, BYZANTINE))
	assert_almost_eq(militia.def.speed, 1.6, 0.0001, "bonuses of the previous civilization are gone")
	assert_eq(centre.def.max_hp, 2880)
	assert_false(_sim.world.set_civilization(1, &"civ.atlantis"))
	assert_eq(_sim.world.get_player(1).civ, BYZANTINE)


func test_byzantine_villagers_bring_more_gold() -> void:
	var neutral: int = _gold_after(&"")
	var byzantine: int = _gold_after(BYZANTINE)
	assert_gt(byzantine, neutral)
	assert_almost_eq(float(byzantine) / neutral, 1.1, 0.06, "about +10% over the same time")


func _gold_after(civ_id: StringName) -> int:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32))
	sim.world.set_civilization(1, civ_id)
	CombatFixture.building(sim, CombatFixture.TOWN_CENTER, 1, Vector2i(4, 4))
	var mine: int = sim.world.map.place_obstacle(EconomyFixture.GOLD_MINE, Vector2i(9, 5))
	var ids: PackedInt32Array = EconomyFixture.villagers(sim, [Vector2i(8, 4), Vector2i(8, 7), Vector2i(10, 7)])
	sim.submit(GatherCommand.new(1, ids, mine))
	sim.step(2400)
	var gathered: float = sim.world.stats.get(&"gathered_gold", 0.0)  # taken from the mine, carried or delivered
	return roundi(gathered)


func test_chinese_town_centre_trains_villagers_faster() -> void:
	var neutral: int = Building.ticks_to_train(_unit(2, CombatFixture.VILLAGER))
	_sim.world.set_civilization(1, CHINESE)
	var chinese: int = Building.ticks_to_train(_unit(1, CombatFixture.VILLAGER))
	assert_eq(neutral, 400)
	assert_eq(chinese, 348, "17.4 s at 20 Hz")


func test_viking_plunder_on_a_destroyed_building() -> void:
	_sim.world.set_civilization(1, VIKING)
	var loot: Dictionary = _destroy_house_as(1)
	assert_eq(loot, {"wood": 3}, "10% of the house's 30 wood")
	var none: Dictionary = _destroy_house_as(2)
	assert_true(none.is_empty(), "other civilizations take nothing")


func _destroy_house_as(attacker: int) -> Dictionary:
	var victim: int = 2 if attacker == 1 else 1
	var row: int = 5 if attacker == 1 else 20
	var house: Building = CombatFixture.building(_sim, CombatFixture.HOUSE, victim, Vector2i(10, row))
	house.damage = house.built_hp() - 1
	var soldier: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, attacker, Vector2i(13, row))
	_sim.world.drain_events()
	_sim.submit(AttackCommand.new(attacker, PackedInt32Array([soldier.id]), 0, house.id))
	var plundered: Array[Dictionary] = []
	for i: int in 200:
		_sim.step()
		plundered.append_array(CombatFixture.events_of(_sim.world.drain_events(), &"plundered"))
		if _sim.world.get_building(house.id) == null:
			break
	assert_null(_sim.world.get_building(house.id), "the house falls")
	return plundered[0]["loot"] if not plundered.is_empty() else {}


func test_ulfhednar_fury_below_half_health() -> void:
	_sim.world.set_civilization(1, VIKING)
	var berserker: Entity = CombatFixture.unit(_sim, &"unit.ulfhednar", 1, Vector2i(5, 5))
	var target: Entity = CombatFixture.unit(_sim, CombatFixture.SPEARMAN, 2, Vector2i(6, 5))
	assert_almost_eq(DamageCalculator.fury_factor(berserker), 1.0, 0.0001, "healthy")
	berserker.hp = berserker.def.max_hp / 2 - 1
	assert_almost_eq(DamageCalculator.fury_factor(berserker), 1.25, 0.0001, "wounded: +25%")
	var normal: int = DamageCalculator.against_unit(berserker.def, target.def, 1.0)
	var furious: int = DamageCalculator.against_unit(berserker.def, target.def, DamageCalculator.fury_factor(berserker))
	assert_gt(furious, normal)
	var militia: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(5, 8))
	militia.hp = 1
	assert_almost_eq(DamageCalculator.fury_factor(militia), 1.0, 0.0001, "only units with the trait")


func test_work_rate_of_characteristic_buildings() -> void:
	_sim.world.set_civilization(1, BYZANTINE)
	var hippodrome: Building = CombatFixture.building(_sim, &"building.hippodrome", 1, Vector2i(10, 10))
	var stable: Building = CombatFixture.building(_sim, &"building.stable", 1, Vector2i(20, 10))
	var knight: UnitDef = _unit(1, CombatFixture.KNIGHT)
	assert_eq(ProductionSystem.train_ticks_of(knight, stable), 600, "30 s")
	assert_eq(ProductionSystem.train_ticks_of(knight, hippodrome), 500, "20% faster")
	_sim.world.set_civilization(2, CHINESE)
	var academy: Building = CombatFixture.building(_sim, &"building.imperial_academy", 2, Vector2i(10, 25))
	var smith: Building = CombatFixture.building(_sim, &"building.blacksmith", 2, Vector2i(20, 25))
	assert_eq(ResearchSystem.ticks_to_research(_sim.world, smith, &"tech.forging"), 800)
	assert_eq(ResearchSystem.ticks_to_research(_sim.world, academy, &"tech.forging"), 696, "15% faster")
