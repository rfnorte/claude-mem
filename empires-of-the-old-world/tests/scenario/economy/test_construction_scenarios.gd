extends GutTest
## Construction and population flows (ECONOMY.md §7, §9) driven by commands:
## payment at placement, staged progress, builder-count timing, cancel refunds,
## eviction of own units, farmer hand-over and the population cap.

const PLAYER: int = EconomyFixture.PLAYER

var _sim: MatchSimulation


func before_each() -> void:
	_sim = EconomyFixture.simulation()
	EconomyFixture.place(_sim, EconomyFixture.TOWN_CENTER, Vector2i(10, 10))


func _place(def_id: StringName, origin: Vector2i, builders: PackedInt32Array, player: int = PLAYER) -> Array[Dictionary]:
	_sim.submit(PlaceBuildingCommand.new(player, builders, def_id, origin))
	return EconomyFixture.run(_sim, 1)


func _building_at(cell: Vector2i) -> Building:
	var obstacle: MapObstacle = _sim.world.map.get_obstacle_at(cell)
	return _sim.world.get_building(obstacle.id) if obstacle != null else null


func test_build_time_follows_the_builder_formula() -> void:
	var def: BuildingDef = EconomyFixture.building_def(_sim, EconomyFixture.HOUSE)
	for builders: int in range(1, 5):
		var building: Building = Building.new(99, def, PLAYER, Vector2i.ZERO)
		var ticks: int = 0
		while not building.complete and ticks < 100000:
			ConstructionSystem.advance(_sim.world, building, builders)
			ticks += 1
		var expected: float = def.build_time * 3.0 / (builders + 2.0) / SimClock.TICK_SECONDS
		assert_almost_eq(float(ticks), expected, 1.0, "%d builders" % builders)
	_sim.world.drain_events()


func test_placement_pays_the_cost_and_builders_finish_the_house() -> void:
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(4, 3)])
	var stock: ResourceStock = EconomyFixture.stock(_sim)
	var wood: int = stock.amount(&"wood")
	var cap: int = _sim.world.get_player(PLAYER).population_cap
	var events: Array[Dictionary] = _place(EconomyFixture.HOUSE, Vector2i(4, 4), ids)
	assert_eq(EconomyFixture.events_of(events, &"building_placed").size(), 1)
	var house: Building = _building_at(Vector2i(4, 4))
	assert_not_null(house)
	assert_eq(stock.amount(&"wood"), wood - house.def.cost[&"wood"], "paid on placement")
	assert_eq(_sim.world.get_player(PLAYER).population_cap, cap, "foundations give no population")
	var stages: Array[Building.Stage] = []
	_sim.world.building_changed.connect(func(changed: Building) -> void: stages.append(changed.stage()))
	var budget: int = ceili(house.def.build_time * 1.2 / SimClock.TICK_SECONDS)
	events = EconomyFixture.run(_sim, budget)
	assert_true(house.complete, "finished within build time + walking")
	assert_eq(stages, [Building.Stage.FRAME, Building.Stage.WALLS, Building.Stage.COMPLETE] as Array[Building.Stage])
	assert_eq(EconomyFixture.events_of(events, &"building_completed").size(), 1)
	assert_eq(_sim.world.get_player(PLAYER).population_cap, cap + house.def.population)
	assert_false(_sim.world.get_entity(ids[0]).work.is_active(), "builder idles afterwards")


func test_placement_without_resources_changes_nothing() -> void:
	EconomyFixture.set_stock(_sim, {&"wood": 10})
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(4, 3)])
	var buildings: int = _sim.world.get_buildings().size()
	var events: Array[Dictionary] = _place(EconomyFixture.HOUSE, Vector2i(4, 4), ids)
	assert_eq(EconomyFixture.last_rejection(events), "not_enough_resources")
	assert_null(_building_at(Vector2i(4, 4)))
	assert_eq(EconomyFixture.stock(_sim).amount(&"wood"), 10)
	assert_false(_sim.world.get_entity(ids[0]).work.is_active())
	assert_eq(_sim.world.get_buildings().size(), buildings)


func test_invalid_placements_are_rejected_without_payment() -> void:
	var wood: int = EconomyFixture.stock(_sim).amount(&"wood")
	_sim.world.map.place_obstacle(EconomyFixture.TREE, Vector2i(5, 5))
	assert_eq(EconomyFixture.last_rejection(_place(EconomyFixture.HOUSE, Vector2i(4, 4), PackedInt32Array())), "blocked")
	assert_eq(EconomyFixture.last_rejection(_place(EconomyFixture.HOUSE, Vector2i(31, 4), PackedInt32Array())), "out_of_bounds")
	assert_eq(EconomyFixture.last_rejection(_place(&"building.castle", Vector2i(4, 4), PackedInt32Array())), "unknown_building")
	assert_eq(EconomyFixture.last_rejection(_place(EconomyFixture.HOUSE, Vector2i(11, 11), PackedInt32Array())), "blocked")
	assert_eq(EconomyFixture.stock(_sim).amount(&"wood"), wood)


func test_cancel_refunds_the_unused_part_rounded_down_once() -> void:
	var house: Building = EconomyFixture.place(_sim, EconomyFixture.HOUSE, Vector2i(4, 4), PLAYER, false)
	var cost: int = house.def.cost[&"wood"]
	house.progress = 0.34
	var stock: ResourceStock = EconomyFixture.stock(_sim)
	var wood: int = stock.amount(&"wood")
	_sim.submit(CancelBuildingCommand.new(PLAYER, house.id))
	var events: Array[Dictionary] = EconomyFixture.run(_sim, 1)
	assert_eq(EconomyFixture.events_of(events, &"building_cancelled").size(), 1)
	assert_eq(stock.amount(&"wood"), wood + floori(cost * 0.66), "floor(cost * (1 - progress))")
	assert_null(_sim.world.map.get_obstacle_at(Vector2i(4, 4)), "foundation removed")
	_sim.submit(CancelBuildingCommand.new(PLAYER, house.id))
	assert_eq(EconomyFixture.last_rejection(EconomyFixture.run(_sim, 1)), "invalid_target", "second cancel")
	assert_eq(stock.amount(&"wood"), wood + floori(cost * 0.66), "no double refund")


func test_refund_never_exceeds_the_cost() -> void:
	var def: BuildingDef = EconomyFixture.building_def(_sim, EconomyFixture.TOWN_CENTER)
	var building: Building = Building.new(1, def, PLAYER, Vector2i.ZERO)
	for step: int in 101:
		building.progress = step / 100.0
		var refund: Dictionary[StringName, int] = ConstructionOrderHandler.refund_of(building)
		for resource_type: StringName in def.cost:
			assert_between(refund[resource_type], 0, def.cost[resource_type])
	building.progress = 0.0
	assert_eq(ConstructionOrderHandler.refund_of(building), def.cost, "full refund before any work")


func test_finished_or_foreign_buildings_cannot_be_cancelled_or_built() -> void:
	var town_centre: Building = _sim.world.get_buildings()[0]
	_sim.submit(CancelBuildingCommand.new(PLAYER, town_centre.id))
	assert_eq(EconomyFixture.last_rejection(EconomyFixture.run(_sim, 1)), "already_complete")
	var theirs: Building = EconomyFixture.place(_sim, EconomyFixture.HOUSE, Vector2i(4, 4), EconomyFixture.OTHER, false)
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(4, 3)])
	_sim.submit(CancelBuildingCommand.new(PLAYER, theirs.id))
	assert_eq(EconomyFixture.last_rejection(EconomyFixture.run(_sim, 1)), "invalid_target", "cancel theirs")
	_sim.submit(BuildCommand.new(PLAYER, ids, theirs.id))
	assert_eq(EconomyFixture.last_rejection(EconomyFixture.run(_sim, 1)), "invalid_target", "build theirs")
	_sim.submit(BuildCommand.new(PLAYER, ids, town_centre.id))
	assert_eq(EconomyFixture.last_rejection(EconomyFixture.run(_sim, 1)), "already_complete")


func test_more_builders_finish_sooner() -> void:
	var one: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(3, 3)])
	var three: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(3, 20), Vector2i(4, 20), Vector2i(5, 20)])
	_place(EconomyFixture.HOUSE, Vector2i(4, 4), one)
	_place(EconomyFixture.HOUSE, Vector2i(4, 21), three)
	var slow: Building = _building_at(Vector2i(4, 4))
	var fast: Building = _building_at(Vector2i(4, 21))
	var finished: Dictionary[int, int] = {}
	for tick: int in 1200:
		_sim.step()
		for building: Building in [slow, fast]:
			if building.complete and not finished.has(building.id):
				finished[building.id] = tick
	assert_eq(finished.size(), 2)
	assert_lt(finished[fast.id], finished[slow.id])


func test_own_units_leave_the_new_foundation() -> void:
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(5, 5), Vector2i(4, 4)])
	_place(EconomyFixture.HOUSE, Vector2i(4, 4), PackedInt32Array([ids[0]]))
	var house: Building = _building_at(Vector2i(4, 4))
	assert_not_null(house, "own units do not block placement")
	EconomyFixture.run(_sim, 200)
	for unit_id: int in ids:
		assert_false(house.rect().has_point(_sim.world.get_entity(unit_id).get_cell()), "unit %d left the footprint" % unit_id)
	assert_eq(NavFixture.check_invariants(_sim.world), "")


func test_farm_builder_becomes_its_farmer() -> void:
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(16, 9)])
	_place(EconomyFixture.FARM, Vector2i(15, 10), ids)
	var farm: Building = _building_at(Vector2i(15, 10))
	EconomyFixture.run(_sim, ceili(farm.def.build_time * 1.5 / SimClock.TICK_SECONDS))
	assert_true(farm.complete)
	var work: Work = _sim.world.get_entity(ids[0]).work
	assert_eq(work.task, Work.Task.GATHER, "now farming")
	assert_eq(work.target_id, farm.id)


func test_population_cap_counts_finished_buildings_up_to_the_rule() -> void:
	var player: PlayerState = _sim.world.get_player(PLAYER)
	var town_centre: Building = _sim.world.get_buildings()[0]
	assert_eq(player.population_cap, town_centre.def.population)
	EconomyFixture.place(_sim, EconomyFixture.HOUSE, Vector2i(4, 4))
	EconomyFixture.place(_sim, EconomyFixture.HOUSE, Vector2i(4, 8), PLAYER, false)
	EconomyFixture.villagers(_sim, [Vector2i(20, 20), Vector2i(21, 20)])
	_sim.step()
	assert_eq(player.population_cap, town_centre.def.population * 2, "foundation not counted")
	assert_eq(player.population_used, 2)
	var rules: GameRules = _sim.world.rules.duplicate() as GameRules
	rules.population_max = 7
	_sim.world.rules = rules
	_sim.step()
	assert_eq(player.population_cap, 7, "limited by GameRules.population_max")


func test_spawning_can_respect_the_population_room() -> void:
	var player: PlayerState = _sim.world.get_player(PLAYER)
	EconomyFixture.villagers(_sim, [Vector2i(20, 20), Vector2i(21, 20), Vector2i(22, 20)])
	var spawned: Array[Entity] = _sim.spawn_units(EconomyFixture.VILLAGER, PLAYER, Vector2i(20, 24), 10, true)
	assert_eq(spawned.size(), 2, "cap 5 with 3 used")
	assert_eq(player.population_room(), 0)
	assert_eq(_sim.spawn_units(EconomyFixture.VILLAGER, PLAYER, Vector2i(20, 24), 2, true).size(), 0)
	assert_eq(_sim.spawn_units(EconomyFixture.VILLAGER, PLAYER, Vector2i(20, 24), 2).size(), 2, "debug spawning may exceed it")


func test_construction_save_round_trip_keeps_progress() -> void:
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(4, 3)])
	_place(EconomyFixture.HOUSE, Vector2i(4, 4), ids)
	EconomyFixture.run(_sim, 200)
	var world: World = _sim.world
	var restored: MatchSimulation = MatchSimulation.from_dict(EconomyFixture.json(_sim.to_dict()),
		world.map.terrains, world.map.obstacle_defs, world.unit_defs)
	assert_eq(restored.world.state_hash(), world.state_hash())
	_sim.step(400)
	restored.step(400)
	assert_eq(restored.world.state_hash(), world.state_hash())
	assert_true(_building_at(Vector2i(4, 4)).complete)
