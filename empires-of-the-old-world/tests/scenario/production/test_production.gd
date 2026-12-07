extends GutTest
## Production (F5): queues, costs paid on queueing, train times, full refund
## on cancel, population block, spawn next to the building, rally point, and
## queues lost with the building.

var _sim: MatchSimulation
var _barracks: Building


func before_each() -> void:
	_sim = CombatFixture.simulation()
	CombatFixture.building(_sim, CombatFixture.HOUSE, 1, Vector2i(30, 30))
	_barracks = CombatFixture.building(_sim, CombatFixture.BARRACKS, 1, Vector2i(10, 10))
	EconomyFixture.set_stock(_sim, {&"food": 1000, &"wood": 1000, &"stone": 0, &"gold": 1000})


func _train(unit_id: StringName, building: Building = _barracks) -> CommandResult:
	return _sim.processor.execute(_sim.world, TrainUnitCommand.new(1, building.id, unit_id))


func _trained(events: Array[Dictionary]) -> Array[Dictionary]:
	return CombatFixture.events_of(events, &"unit_trained")


func _unit_of(event: Dictionary) -> Entity:
	var unit_id: int = event["unit"]
	return _sim.world.get_entity(unit_id)


func test_training_pays_on_queue_and_takes_the_def_time() -> void:
	assert_true(_train(CombatFixture.MILITIA).ok)
	assert_eq(EconomyFixture.stock(_sim).amount(&"food"), 950, "50 food paid now")
	assert_eq(EconomyFixture.stock(_sim).amount(&"gold"), 980, "20 gold paid now")
	var ticks: int = ProductionSystem.train_ticks_of(CombatFixture.unit_def(_sim, CombatFixture.MILITIA))
	assert_eq(ticks, 360, "18 s at 20 Hz")
	_sim.step(ticks - 1)
	assert_true(_trained(_sim.world.drain_events()).is_empty(), "not before its time")
	_sim.step()
	var trained: Array[Dictionary] = _trained(_sim.world.drain_events())
	assert_eq(trained.size(), 1)
	var unit: Entity = _unit_of(trained[0])
	assert_eq(unit.def.id, CombatFixture.MILITIA)
	assert_eq(unit.owner, 1)
	assert_true(Approach.is_at(_barracks.rect(), unit.get_cell(), false), "appears next to the barracks")
	assert_true(_barracks.queue.is_empty())


func test_queue_is_sequential_and_limited() -> void:
	for i: int in 5:
		assert_true(_train(CombatFixture.SPEARMAN).ok, "slot %d" % i)
	var refused: CommandResult = _train(CombatFixture.SPEARMAN)
	assert_false(refused.ok)
	assert_eq(refused.reason, &"queue_full")
	_sim.step(ProductionSystem.train_ticks_of(CombatFixture.unit_def(_sim, CombatFixture.SPEARMAN)) * 2)
	assert_eq(_trained(_sim.world.drain_events()).size(), 2, "one at a time")
	assert_eq(_barracks.queue.size(), 3)


func test_only_own_complete_buildings_train_their_own_units() -> void:
	assert_eq(_train(CombatFixture.KNIGHT).reason, &"invalid_building", "barracks do not train knights")
	var foundation: Building = CombatFixture.building(_sim, CombatFixture.BARRACKS, 1, Vector2i(20, 10), false)
	assert_eq(_train(CombatFixture.MILITIA, foundation).reason, &"invalid_building", "not finished")
	var enemy: Building = CombatFixture.building(_sim, CombatFixture.BARRACKS, 2, Vector2i(20, 20))
	assert_eq(_train(CombatFixture.MILITIA, enemy).reason, &"invalid_building", "not ours")
	EconomyFixture.set_stock(_sim, {&"food": 10})
	assert_eq(_train(CombatFixture.MILITIA).reason, &"cannot_afford")
	assert_true(_barracks.queue.is_empty())


func test_cancel_refunds_the_whole_cost_and_restarts_the_timer() -> void:
	_train(CombatFixture.MILITIA)
	_train(CombatFixture.SPEARMAN)
	_sim.step(100)
	assert_eq(_barracks.train_ticks, 100)
	var before: int = EconomyFixture.stock(_sim).amount(&"food")
	assert_true(_sim.processor.execute(_sim.world, CancelTrainCommand.new(1, _barracks.id, 0)).ok)
	assert_eq(EconomyFixture.stock(_sim).amount(&"food"), before + 50, "full refund")
	assert_eq(_barracks.queue, [CombatFixture.SPEARMAN] as Array[StringName])
	assert_eq(_barracks.train_ticks, 0, "the next unit starts from zero")
	assert_false(_sim.processor.execute(_sim.world, CancelTrainCommand.new(1, _barracks.id, 4)).ok, "no such slot")


func test_population_cap_holds_the_finished_unit_until_there_is_room() -> void:
	var villagers: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(2, 2), Vector2i(2, 3), Vector2i(2, 4),
		Vector2i(2, 5), Vector2i(2, 6)])
	assert_eq(_sim.world.get_player(1).population_room(), 0, "house full")
	_train(CombatFixture.MILITIA)
	_sim.step(400)
	var events: Array[Dictionary] = _sim.world.drain_events()
	assert_true(_trained(events).is_empty())
	assert_eq(CombatFixture.events_of(events, &"production_blocked").size(), 1, "reported once")
	_sim.world.remove_entity(villagers[0])
	_sim.step(2)
	assert_eq(_trained(_sim.world.drain_events()).size(), 1, "trained as soon as there is room")


func test_rally_point_sends_new_units_there() -> void:
	assert_true(_sim.processor.execute(_sim.world, SetRallyPointCommand.new(1, _barracks.id, Vector2i(25, 12))).ok)
	assert_false(_sim.processor.execute(_sim.world, SetRallyPointCommand.new(1, _barracks.id, Vector2i(99, 99))).ok)
	_train(CombatFixture.MILITIA)
	_sim.step(ProductionSystem.train_ticks_of(CombatFixture.unit_def(_sim, CombatFixture.MILITIA)))
	var unit: Entity = _unit_of(_trained(_sim.world.drain_events())[0])
	_sim.step(200)
	assert_eq(unit.get_cell(), Vector2i(25, 12))


func test_village_hall_trains_villagers() -> void:
	var hall: Building = CombatFixture.building(_sim, CombatFixture.TOWN_CENTER, 1, Vector2i(20, 20))
	assert_true(_train(CombatFixture.VILLAGER, hall).ok)
	_sim.step(ProductionSystem.train_ticks_of(CombatFixture.unit_def(_sim, CombatFixture.VILLAGER)))
	assert_eq(_trained(_sim.world.drain_events()).size(), 1)


func test_destroyed_building_loses_its_queue() -> void:
	_train(CombatFixture.MILITIA)
	var before: Dictionary = EconomyFixture.stock(_sim).to_dict()
	_barracks.damage = _barracks.built_hp() - 1
	var enemy: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 2, Vector2i(9, 9))
	_sim.submit(AttackCommand.new(2, PackedInt32Array([enemy.id]), 0, _barracks.id))
	_sim.step(40)
	assert_null(_sim.world.get_building(_barracks.id))
	assert_eq(EconomyFixture.stock(_sim).to_dict(), before, "no refund for a lost queue")
	assert_true(_trained(_sim.world.drain_events()).is_empty())


func test_production_round_trip_mid_queue() -> void:
	_train(CombatFixture.ARCHER)
	_sim.step(37)
	var data: Dictionary = EconomyFixture.json(_sim.to_dict())
	var world: World = _sim.world
	var restored: MatchSimulation = MatchSimulation.from_dict(data, world.map.terrains, world.map.obstacle_defs, world.unit_defs)
	_sim.step(500)
	restored.step(500)
	assert_eq(restored.world.state_hash(), _sim.world.state_hash())
