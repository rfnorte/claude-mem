extends GutTest
## F10 AuraSystem (COMBAT.md §8): support auras of the skald and the Yam
## courier, the wall toxotes' range near fortifications, non-stacking, refresh
## when the source leaves or dies, and the boosts in the world save (v7).

const SKALD: StringName = &"unit.skald"
const COURIER: StringName = &"unit.yam_courier"
const TOXOTES: StringName = &"unit.toxotes"
const BOMB: StringName = &"unit.thunderclap_bomb"
const V6_SAVE: String = "res://tests/fixtures/saves/world_v6.json"


func _refresh(sim: MatchSimulation) -> void:
	sim.step(AuraSystem.PERIOD)


func test_skald_gives_nearby_allied_infantry_one_attack() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32))
	CombatFixture.unit(sim, SKALD, 1, Vector2i(10, 10))
	var near: Entity = CombatFixture.unit(sim, CombatFixture.MILITIA, 1, Vector2i(12, 10))
	var far: Entity = CombatFixture.unit(sim, CombatFixture.MILITIA, 1, Vector2i(20, 10))
	var rider: Entity = CombatFixture.unit(sim, CombatFixture.KNIGHT, 1, Vector2i(10, 12))
	var enemy: Entity = CombatFixture.unit(sim, CombatFixture.MILITIA, 2, Vector2i(10, 8))
	_refresh(sim)
	assert_eq(near.combat.boost_attack, 1, "infantry in the aura")
	assert_eq(far.combat.boost_attack, 0, "outside the radius")
	assert_eq(rider.combat.boost_attack, 0, "cavalry is not infantry")
	assert_eq(enemy.combat.boost_attack, 0, "enemies never benefit")
	var militia: UnitDef = near.def
	var plain: int = DamageCalculator.against_unit(militia, enemy.def)
	assert_eq(DamageCalculator.against_unit(militia, enemy.def, 1.0, near.combat.boost_attack), plain + 1)


func test_auras_of_the_same_kind_do_not_stack() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32))
	CombatFixture.unit(sim, SKALD, 1, Vector2i(10, 10))
	CombatFixture.unit(sim, SKALD, 1, Vector2i(11, 11))
	var militia: Entity = CombatFixture.unit(sim, CombatFixture.MILITIA, 1, Vector2i(12, 10))
	_refresh(sim)
	assert_eq(militia.combat.boost_attack, 1, "the strongest aura counts, not the sum")


func test_extra_melee_never_adds_to_ranged_attacks() -> void:
	var archer: UnitDef = CombatFixture.unit_def(CombatFixture.simulation(Vector2i(16, 16)), CombatFixture.ARCHER)
	var target: UnitDef = CombatFixture.unit_def(CombatFixture.simulation(Vector2i(16, 16)), CombatFixture.MILITIA)
	assert_eq(DamageCalculator.against_unit(archer, target, 1.0, 1), DamageCalculator.against_unit(archer, target))


func test_courier_speeds_up_allies_until_it_leaves() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(40, 40))
	var courier: Entity = CombatFixture.unit(sim, COURIER, 1, Vector2i(10, 10))
	var walker: Entity = CombatFixture.unit(sim, CombatFixture.SPEARMAN, 1, Vector2i(10, 12))
	var alone: Entity = CombatFixture.unit(sim, CombatFixture.SPEARMAN, 1, Vector2i(10, 30))
	_refresh(sim)
	assert_almost_eq(walker.combat.boost_speed, 0.1, 0.0001, "+10% speed in the aura")
	assert_almost_eq(courier.combat.boost_speed, 0.1, 0.0001, "the courier is inside its own aura")
	assert_eq(alone.combat.boost_speed, 0.0)
	sim.submit(MoveCommand.new(1, PackedInt32Array([walker.id]), Vector2i(30, 12)))
	sim.submit(MoveCommand.new(1, PackedInt32Array([alone.id]), Vector2i(30, 30)))
	sim.step(40)
	assert_gt(walker.position.x - 10.0, alone.position.x - 10.0, "the escorted spearman walks further")
	sim.world.remove_entity(courier.id)
	_refresh(sim)
	assert_eq(walker.combat.boost_speed, 0.0, "the bonus ends with its source")


func test_toxotes_gain_range_only_near_their_own_fortification() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(48, 48))
	CombatFixture.building(sim, CombatFixture.TOWN_CENTER, 1, Vector2i(4, 4))
	CombatFixture.building(sim, CombatFixture.TOWN_CENTER, 2, Vector2i(36, 36))
	var home: Entity = CombatFixture.unit(sim, TOXOTES, 1, Vector2i(9, 5))
	var abroad: Entity = CombatFixture.unit(sim, TOXOTES, 1, Vector2i(34, 37))
	var house: Building = CombatFixture.building(sim, CombatFixture.HOUSE, 1, Vector2i(20, 20))
	var by_house: Entity = CombatFixture.unit(sim, TOXOTES, 1, Vector2i(22, 20))
	_refresh(sim)
	assert_eq(home.combat.boost_range, 1.0, "next to its own town centre")
	assert_eq(abroad.combat.boost_range, 0.0, "an enemy fortification does not count")
	assert_eq(by_house.combat.boost_range, 0.0, "a house is not a fortification (%s)" % house.def.id)
	var def: UnitDef = home.def
	assert_eq(TargetFinder.unit_reach(def, home.combat.boost_range), TargetFinder.unit_reach(def) + 1.0)
	var enemy: Entity = CombatFixture.unit(sim, CombatFixture.MILITIA, 2, Vector2i(9, 11))
	assert_true(TargetFinder.can_reach_unit(home, enemy), "6 cells away: in reach thanks to the walls")
	home.combat.boost_range = 0.0
	assert_false(TargetFinder.can_reach_unit(home, enemy), "out of the 5-cell range without them")


func test_thunderclap_bomb_hits_a_crowd() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32))
	CombatFixture.unit(sim, BOMB, 1, Vector2i(4, 10))
	CombatFixture.army(sim, CombatFixture.MILITIA, 2, Vector2i(9, 9), 9, 3)
	CombatFixture.engage(sim)
	var hit: Dictionary[int, bool] = {}
	for _i: int in 400:
		sim.step()
		for event: Dictionary in CombatFixture.events_of(sim.world.drain_events(), &"unit_damaged"):
			var unit_id: int = event["unit"]
			hit[unit_id] = true
		if hit.size() >= 3:
			break
	assert_gte(hit.size(), 3, "one bomb damages several soldiers")


func test_boosts_are_saved_with_the_unit() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(24, 24))
	CombatFixture.unit(sim, SKALD, 1, Vector2i(5, 5))
	CombatFixture.unit(sim, CombatFixture.MILITIA, 1, Vector2i(6, 5))
	_refresh(sim)
	var saved: Dictionary = EconomyFixture.json(sim.world.to_dict())
	var catalogs: World = sim.world
	var restored: World = World.from_dict(saved, catalogs.map.terrains, catalogs.map.obstacle_defs, catalogs.unit_defs)
	assert_not_null(restored)
	var militia: Entity = restored.get_entity(2)
	assert_eq(militia.combat.boost_attack, 1)
	assert_eq(EconomyFixture.json(restored.to_dict()), saved)


func test_a_v6_save_loads_without_boosts_and_fights_on() -> void:
	var data: Dictionary = EconomyFixture.json_text(FileAccess.get_file_as_string(V6_SAVE))
	var version: int = data["version"]
	assert_eq(version, 6)
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(24, 24))
	var catalogs: World = sim.world
	var restored: World = World.from_dict(data, catalogs.map.terrains, catalogs.map.obstacle_defs, catalogs.unit_defs)
	assert_not_null(restored)
	assert_eq(restored.tick_count, 30)
	assert_eq(restored.tags.units(restored, &"hero").size(), 1, "v6 tags kept")
	var knight: Entity = restored.get_entity(1)
	assert_eq(knight.combat.target_unit, 2, "the fight in progress is kept")
	assert_eq(knight.combat.boost_attack, 0)
	var saved_again: Dictionary = EconomyFixture.json(restored.to_dict())
	var saved_version: int = saved_again["version"]
	assert_eq(saved_version, World.SAVE_VERSION)
