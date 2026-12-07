extends GutTest
## Group fights, deaths and building destruction (COMBAT.md §5–7): occupancy
## stays exclusive, the dead leave in the tick they fall, loads are lost,
## area hits hurt friends, buildings fall and free their cells, and a battle
## is deterministic and survives a save/load mid-fight.

var _sim: MatchSimulation


func before_each() -> void:
	_sim = CombatFixture.simulation()


func test_group_battle_keeps_cells_exclusive_and_ends_clean() -> void:
	CombatFixture.army(_sim, CombatFixture.MILITIA, 1, Vector2i(8, 10), 15)
	CombatFixture.army(_sim, CombatFixture.ARCHER, 1, Vector2i(8, 14), 5)
	CombatFixture.army(_sim, CombatFixture.SPEARMAN, 2, Vector2i(16, 10), 15, 5, true)
	CombatFixture.army(_sim, CombatFixture.SKIRMISHER, 2, Vector2i(16, 14), 5, 5, true)
	var overlaps: int = 0
	var died: int = 0
	for tick: int in 3000:
		_sim.step()
		died += CombatFixture.events_of(_sim.world.drain_events(), &"unit_died").size()
		overlaps += 0 if CombatFixture.cells_exclusive(_sim.world) else 1
		if CombatFixture.alive(_sim, 1) == 0 or CombatFixture.alive(_sim, 2) == 0:
			break
		if tick % 60 == 59:
			CombatFixture.engage(_sim)
	assert_eq(overlaps, 0, "never two units on one cell")
	assert_eq(died, 40 - _sim.world.entity_count(), "one unit_died per removed unit")
	for entity: Entity in _sim.world.get_entities():
		assert_gt(entity.hp, 0, "no dead unit left in the world")
	assert_eq(_sim.world.projectiles.size(), 0, "all arrows landed")


func test_dead_units_leave_in_the_same_tick_and_free_their_cell() -> void:
	var villager: Entity = CombatFixture.unit(_sim, CombatFixture.VILLAGER, 2, Vector2i(11, 10))
	villager.work.carry_type = &"wood"
	villager.work.carry_amount = 8
	villager.hp = 5
	var militia: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(10, 10))
	var wood_before: int = _sim.world.get_player(2).stock.amount(&"wood")
	_sim.submit(AttackCommand.new(1, PackedInt32Array([militia.id]), villager.id))
	var events: Array[Dictionary] = CombatFixture.fight(_sim, 100)
	var damaged: Dictionary = CombatFixture.events_of(events, &"unit_damaged")[0]
	var died: Dictionary = CombatFixture.events_of(events, &"unit_died")[0]
	var died_tick: int = died["tick"]
	var damaged_tick: int = damaged["tick"]
	var killer: int = died["killer"]
	assert_eq(died_tick, damaged_tick, "removed in the tick of the killing blow")
	assert_eq(killer, militia.id)
	assert_false(_sim.world.has_entity(villager.id))
	assert_true(_sim.world.occupancy.is_free(Vector2i(11, 10)), "cell released")
	assert_eq(_sim.world.get_player(2).stock.amount(&"wood"), wood_before, "the load is lost, not deposited")
	PopulationSystem.recount(_sim.world)
	assert_eq(_sim.world.get_player(2).population_used, 0, "population freed")


func test_area_hits_hurt_everyone_around_including_friends() -> void:
	var catapult: Entity = CombatFixture.unit(_sim, CombatFixture.CATAPULT, 1, Vector2i(5, 10))
	var target: Entity = CombatFixture.unit(_sim, CombatFixture.SPEARMAN, 2, Vector2i(11, 10))
	var neighbour: Entity = CombatFixture.unit(_sim, CombatFixture.SPEARMAN, 2, Vector2i(11, 11))
	var friend: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(12, 10))
	var far: Entity = CombatFixture.unit(_sim, CombatFixture.SPEARMAN, 2, Vector2i(11, 13))
	for entity: Entity in [target, neighbour, friend, far]:
		entity.def = entity.def.duplicate() as UnitDef
		entity.def.auto_attack = false  # stand still under fire
	_sim.submit(AttackCommand.new(1, PackedInt32Array([catapult.id]), target.id))
	for tick: int in 120:
		_sim.step()
		if target.hp < target.def.max_hp:
			break
	assert_eq(target.hp, 45 - 35, "full damage at the centre")
	assert_eq(neighbour.hp, 45 - 18, "half damage at the edge (1 cell)")
	assert_eq(friend.hp, 45 - 18, "friendly fire")
	assert_eq(far.hp, 45, "outside the area")


func test_catapults_do_not_fire_inside_their_minimum_range() -> void:
	var catapult: Entity = CombatFixture.unit(_sim, CombatFixture.CATAPULT, 1, Vector2i(10, 10))
	var close: Entity = CombatFixture.unit(_sim, CombatFixture.VILLAGER, 2, Vector2i(11, 10))
	_sim.step(20)
	assert_false(catapult.combat.has_target(), "too close to shoot")
	_sim.submit(AttackCommand.new(1, PackedInt32Array([catapult.id]), close.id))
	_sim.step(60)
	assert_eq(close.hp, close.def.max_hp)
	assert_eq(_sim.world.projectiles.size(), 0)


func test_area_missiles_miss_units_that_moved_away() -> void:
	var catapult: Entity = CombatFixture.unit(_sim, CombatFixture.CATAPULT, 1, Vector2i(5, 10))
	var target: Entity = CombatFixture.unit(_sim, CombatFixture.SCOUT, 2, Vector2i(11, 10))
	target.def = target.def.duplicate() as UnitDef
	target.def.auto_attack = false
	_sim.submit(AttackCommand.new(1, PackedInt32Array([catapult.id]), target.id))
	for tick: int in 60:
		_sim.step()
		if _sim.world.projectiles.size() > 0:
			break
	_sim.submit(MoveCommand.new(2, PackedInt32Array([target.id]), Vector2i(11, 20)))
	_sim.step(60)
	assert_eq(target.hp, target.def.max_hp, "the stone lands where the scout was")


func test_buildings_fall_and_free_their_footprint() -> void:
	var house: Building = CombatFixture.building(_sim, CombatFixture.HOUSE, 2, Vector2i(14, 10))
	var rams: Array[Entity] = CombatFixture.army(_sim, CombatFixture.RAM, 1, Vector2i(10, 10), 2)
	_sim.submit(AttackCommand.new(1, CombatFixture.ids(rams), 0, house.id))
	var events: Array[Dictionary] = []
	for tick: int in 600:
		_sim.step()
		events.append_array(_sim.world.drain_events())
		if _sim.world.get_building(house.id) == null:
			break
	var destroyed: Array[Dictionary] = CombatFixture.events_of(events, &"building_destroyed")
	assert_eq(destroyed.size(), 1)
	assert_eq(CombatFixture.events_of(events, &"building_damaged").size(), 5, "550 HP / 127 per ram hit")
	assert_null(_sim.world.map.get_obstacle_at(Vector2i(14, 10)), "map object removed")
	assert_true(_sim.world.map.is_walkable(Vector2i(15, 11)), "footprint walkable again")
	_sim.step()
	for ram: Entity in rams:
		assert_false(ram.combat.has_target(), "rams stop once the target is gone")
	PopulationSystem.recount(_sim.world)
	assert_eq(_sim.world.get_player(2).population_cap, 0, "the house no longer houses anyone")


func test_soldiers_attack_enemy_buildings_when_no_unit_is_around() -> void:
	var barracks: Building = CombatFixture.building(_sim, CombatFixture.BARRACKS, 2, Vector2i(14, 10))
	var militia: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(10, 11))
	_sim.step(8)
	assert_eq(militia.combat.target_building, barracks.id)
	_sim.step(200)
	assert_lt(barracks.hp(), barracks.def.max_hp, "8 damage per hit (5 + 3 vs buildings)")


func test_battle_is_deterministic_and_survives_save_load() -> void:
	var first: MatchSimulation = _battle_setup()
	var second: MatchSimulation = _battle_setup()
	first.step(150)
	second.step(150)
	assert_eq(first.world.state_hash(), second.world.state_hash(), "same setup, same fight")
	var data: Dictionary = EconomyFixture.json(first.to_dict())
	var world: World = first.world
	var restored: MatchSimulation = MatchSimulation.from_dict(data, world.map.terrains, world.map.obstacle_defs, world.unit_defs)
	assert_eq(restored.world.state_hash(), first.world.state_hash())
	first.step(200)
	restored.step(200)
	assert_eq(restored.world.state_hash(), first.world.state_hash(), "a loaded battle goes on identically")


func _battle_setup() -> MatchSimulation:
	var sim: MatchSimulation = CombatFixture.simulation()
	CombatFixture.army(sim, CombatFixture.ARCHER, 1, Vector2i(8, 10), 6)
	CombatFixture.army(sim, CombatFixture.CATAPULT, 1, Vector2i(4, 12), 2)
	CombatFixture.army(sim, CombatFixture.KNIGHT, 2, Vector2i(16, 10), 6)
	CombatFixture.building(sim, CombatFixture.BARRACKS, 2, Vector2i(22, 10))
	return sim
