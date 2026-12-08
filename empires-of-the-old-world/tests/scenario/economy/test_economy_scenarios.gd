extends GutTest
## End-to-end economy flows (ECONOMY.md §3–7) driven by commands through the
## real tick: gathering cycle and rate, depletion, hunting, farming, deposit
## orders, gatherer limits, conservation and ownership checks, save/load.
## Layout: town centre at (10,10)-(13,13); the player's stock starts at 0.

const PLAYER: int = EconomyFixture.PLAYER
const TC_ORIGIN: Vector2i = Vector2i(10, 10)

var _sim: MatchSimulation


func before_each() -> void:
	_sim = EconomyFixture.simulation()
	EconomyFixture.set_stock(_sim, {})
	EconomyFixture.place(_sim, EconomyFixture.TOWN_CENTER, TC_ORIGIN)


func _tree(cell: Vector2i) -> int:
	return _sim.world.map.place_obstacle(EconomyFixture.TREE, cell)


func _wood() -> int:
	return EconomyFixture.stock(_sim).amount(&"wood")


func test_gathering_cycle_matches_the_theoretical_rate() -> void:
	# Tree 3 cells east of the town centre's work ring: cycle = load/rate + 2 * 3 cells / speed.
	var tree: int = _tree(Vector2i(18, 11))
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(17, 11)])
	var villager: UnitDef = _sim.world.get_entity(ids[0]).def
	var source: ObstacleDef = _sim.world.map.get_obstacle(tree).def
	_sim.submit(GatherCommand.new(PLAYER, ids, tree))
	var deposits: PackedInt32Array = PackedInt32Array()
	var last: int = 0
	for tick: int in 2000:
		_sim.step()
		if _wood() != last:
			deposits.append(tick)
			last = _wood()
		if deposits.size() == 3:
			break
	assert_eq(deposits.size(), 3, "three loads delivered")
	assert_eq(_wood(), 3 * villager.carry_capacity)
	var cycle_ticks: float = (deposits[2] - deposits[0]) / 2.0
	var theory_ticks: float = (villager.carry_capacity / source.gather_rate + 2.0 * 3.0 / villager.speed) / SimClock.TICK_SECONDS
	assert_almost_eq(cycle_ticks / theory_ticks, 1.0, 0.02, "cycle %.1f ticks vs theory %.1f" % [cycle_ticks, theory_ticks])


func test_depleted_source_moves_the_worker_to_the_next_one() -> void:
	var first: int = _tree(Vector2i(18, 11))
	var second: int = _tree(Vector2i(19, 13))
	_sim.world.take_resource(first, 97)
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(17, 11)])
	_sim.submit(GatherCommand.new(PLAYER, ids, first))
	var events: Array[Dictionary] = EconomyFixture.run(_sim, 1200)
	assert_null(_sim.world.map.get_obstacle(first), "first tree cut down")
	assert_eq(EconomyFixture.events_of(events, &"resource_depleted").size(), 1)
	var work: Work = _sim.world.get_entity(ids[0]).work
	assert_eq(work.task, Work.Task.GATHER)
	assert_eq(work.target_id, second, "retargeted to the nearest tree")
	assert_gt(_wood(), 3, "kept delivering from the second tree")


func test_worker_without_sources_delivers_its_load_and_idles() -> void:
	var tree: int = _tree(Vector2i(18, 11))
	_sim.world.take_resource(tree, 96)
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(17, 11)])
	_sim.submit(GatherCommand.new(PLAYER, ids, tree))
	var events: Array[Dictionary] = EconomyFixture.run(_sim, 600)
	assert_eq(_wood(), 4, "partial load delivered")
	var entity: Entity = _sim.world.get_entity(ids[0])
	assert_false(entity.work.is_active())
	assert_eq(entity.work.carry_amount, 0)
	assert_eq(entity.state, Entity.State.IDLE)
	assert_eq(EconomyFixture.events_of(events, &"worker_idle").size(), 1)


func test_hunting_turns_the_animal_into_food() -> void:
	var deer: int = EconomyFixture.deer(_sim, Vector2i(20, 16))
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(16, 16)])
	_sim.submit(GatherCommand.new(PLAYER, ids, 0, deer))
	var events: Array[Dictionary] = EconomyFixture.run(_sim, 1200)
	assert_false(_sim.world.has_entity(deer), "animal taken")
	assert_eq(EconomyFixture.events_of(events, &"animal_harvested").size(), 1)
	var carcass: MapObstacle = _sim.world.map.get_obstacle_at(Vector2i(20, 16))
	assert_not_null(carcass)
	assert_eq(carcass.def.resource_type, &"food")
	assert_gt(EconomyFixture.stock(_sim).amount(&"food"), 0)
	var food: int = EconomyFixture.stock(_sim).amount(&"food") + _sim.world.get_entity(ids[0]).work.carry_amount
	assert_eq(food + _sim.world.resource_left(carcass.id), carcass.def.resource_amount, "carcass food conserved")


func test_farm_takes_one_farmer_who_works_inside_it() -> void:
	var farm: Building = EconomyFixture.place(_sim, EconomyFixture.FARM, Vector2i(15, 10))
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(20, 20), Vector2i(21, 20)])
	_sim.submit(GatherCommand.new(PLAYER, ids, farm.id))
	var events: Array[Dictionary] = EconomyFixture.run(_sim, 1400)
	var farmer: Entity = _sim.world.get_entity(ids[0])
	var other: Entity = _sim.world.get_entity(ids[1])
	assert_eq(farmer.work.target_id, farm.id)
	assert_gt(EconomyFixture.stock(_sim).amount(&"food"), 0, "food delivered")
	assert_false(other.work.is_active(), "second worker finds no room and no other food")
	assert_eq(EconomyFixture.events_of(events, &"worker_idle").size(), 1)
	assert_lt(_sim.world.resource_left(farm.id), farm.def.resource_amount)


func test_tree_limit_spreads_workers_over_nearby_trees() -> void:
	var near: int = _tree(Vector2i(18, 11))
	_tree(Vector2i(18, 14))
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(16, 16), Vector2i(17, 16), Vector2i(18, 16)])
	_sim.submit(GatherCommand.new(PLAYER, ids, near))
	EconomyFixture.run(_sim, 300)
	var on_near: int = 0
	for unit_id: int in ids:
		var work: Work = _sim.world.get_entity(unit_id).work
		assert_eq(work.task, Work.Task.GATHER)
		if work.target_id == near:
			on_near += 1
	assert_eq(on_near, _sim.world.map.get_obstacle(near).def.max_gatherers, "max_gatherers respected")


func test_deposit_order_delivers_the_load_and_idles() -> void:
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(20, 20)])
	var work: Work = _sim.world.get_entity(ids[0]).work
	work.carry_type = &"stone"
	work.carry_amount = 7
	_sim.submit(DepositCommand.new(PLAYER, ids, _sim.world.get_buildings()[0].id))
	var events: Array[Dictionary] = EconomyFixture.run(_sim, 300)
	assert_eq(EconomyFixture.stock(_sim).amount(&"stone"), 7)
	assert_eq(work.carry_amount, 0)
	assert_false(work.is_active())
	assert_eq(EconomyFixture.events_of(events, &"worker_idle").size(), 1)
	var deposits: Array[Dictionary] = EconomyFixture.events_of(events, &"resources_deposited")
	assert_eq(deposits.size(), 1, "the delivery is announced (floating +N)")
	var deposit: Dictionary = deposits[0]
	assert_eq(deposit["amount"] as int, 7)
	assert_eq(deposit["resource"] as String, "stone")
	assert_eq(deposit["player"] as int, PLAYER)


func test_deposit_is_refused_where_the_load_is_not_accepted() -> void:
	var camp: Building = EconomyFixture.place(_sim, EconomyFixture.LUMBER_CAMP, Vector2i(20, 4))
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(20, 20)])
	_sim.world.get_entity(ids[0]).work.carry_type = &"gold"
	_sim.world.get_entity(ids[0]).work.carry_amount = 5
	_sim.submit(DepositCommand.new(PLAYER, ids, camp.id))
	var events: Array[Dictionary] = EconomyFixture.run(_sim, 2)
	assert_eq(EconomyFixture.last_rejection(events), "nothing_to_deposit")
	assert_eq(_sim.world.get_entity(ids[0]).work.carry_amount, 5, "load kept")


func test_orders_for_other_players_units_or_buildings_are_rejected() -> void:
	var tree: int = _tree(Vector2i(18, 11))
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(17, 11)])
	_sim.submit(GatherCommand.new(EconomyFixture.OTHER, ids, tree))
	var events: Array[Dictionary] = EconomyFixture.run(_sim, 1)
	assert_eq(EconomyFixture.last_rejection(events), "no_workers")
	assert_false(_sim.world.get_entity(ids[0]).work.is_active())
	var theirs: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(3, 3)], EconomyFixture.OTHER)
	_sim.world.get_entity(theirs[0]).work.carry_type = &"wood"
	_sim.world.get_entity(theirs[0]).work.carry_amount = 3
	_sim.submit(DepositCommand.new(EconomyFixture.OTHER, theirs, _sim.world.get_buildings()[0].id))
	assert_eq(EconomyFixture.last_rejection(EconomyFixture.run(_sim, 1)), "invalid_target", "not their town centre")
	assert_eq(_sim.world.get_entity(theirs[0]).work.carry_amount, 3, "their load kept")


func test_gather_targets_must_be_sources() -> void:
	var rock: int = _sim.world.map.place_obstacle(&"obstacle.rock", Vector2i(18, 11))
	var foundation: Building = EconomyFixture.place(_sim, EconomyFixture.FARM, Vector2i(15, 15), PLAYER, false)
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(17, 11)])
	_sim.submit(GatherCommand.new(PLAYER, ids, rock))
	assert_eq(EconomyFixture.last_rejection(EconomyFixture.run(_sim, 1)), "invalid_target", "rock")
	_sim.submit(GatherCommand.new(PLAYER, ids, foundation.id))
	assert_eq(EconomyFixture.last_rejection(EconomyFixture.run(_sim, 1)), "invalid_target", "unfinished farm")
	_sim.submit(GatherCommand.new(PLAYER, ids, 0, ids[0]))
	assert_eq(EconomyFixture.last_rejection(EconomyFixture.run(_sim, 1)), "invalid_target", "villagers are not game")


func test_resources_are_conserved_and_never_negative() -> void:
	var sources: Array[int] = [_tree(Vector2i(18, 11)), _tree(Vector2i(18, 13)), _tree(Vector2i(6, 8))]
	sources.append(_sim.world.map.place_obstacle(EconomyFixture.GOLD_MINE, Vector2i(5, 13)))
	sources.append(_sim.world.map.place_obstacle(EconomyFixture.STONE_MINE, Vector2i(11, 17)))
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, NavFixture.line(Vector2i(8, 20), 8))
	for i: int in ids.size():
		_sim.submit(GatherCommand.new(PLAYER, PackedInt32Array([ids[i]]), sources[i % sources.size()]))
	var totals: Dictionary[StringName, int] = {}
	for resource_type: StringName in ResourceStock.TYPES:
		totals[resource_type] = EconomyFixture.total_of(_sim.world, resource_type)
	for tick: int in 3000:
		_sim.step()
		var negative: String = EconomyFixture.negative_values(_sim.world)
		if not negative.is_empty():
			fail_test("tick %d: %s" % [tick, negative])
			return
		for resource_type: StringName in ResourceStock.TYPES:
			if EconomyFixture.total_of(_sim.world, resource_type) != totals[resource_type]:
				fail_test("tick %d: %s created or destroyed" % [tick, resource_type])
				return
	for resource_type: StringName in [&"wood", &"gold", &"stone"]:
		assert_gt(EconomyFixture.stock(_sim).amount(resource_type), 0, "%s delivered" % resource_type)


func test_save_and_load_mid_gathering_continues_identically() -> void:
	var tree: int = _tree(Vector2i(18, 11))
	var mine: int = _sim.world.map.place_obstacle(EconomyFixture.GOLD_MINE, Vector2i(5, 13))
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(17, 11), Vector2i(8, 16)])
	_sim.submit(GatherCommand.new(PLAYER, PackedInt32Array([ids[0]]), tree))
	_sim.submit(GatherCommand.new(PLAYER, PackedInt32Array([ids[1]]), mine))
	EconomyFixture.run(_sim, 450)
	var world: World = _sim.world
	var restored: MatchSimulation = MatchSimulation.from_dict(EconomyFixture.json(_sim.to_dict()),
		world.map.terrains, world.map.obstacle_defs, world.unit_defs)
	assert_not_null(restored)
	assert_eq(restored.world.state_hash(), world.state_hash())
	_sim.step(900)
	restored.step(900)
	assert_eq(restored.world.state_hash(), _sim.world.state_hash(), "same future after loading")
	assert_gt(EconomyFixture.stock(_sim).amount(&"gold"), 0)
