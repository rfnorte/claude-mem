extends GutTest
## Contextual orders, placement preview state and building selection (ECONOMY.md §11).

const PLAYER: int = EconomyFixture.PLAYER

var _sim: MatchSimulation
var _ids: PackedInt32Array


func before_each() -> void:
	_sim = EconomyFixture.simulation()
	EconomyFixture.place(_sim, EconomyFixture.TOWN_CENTER, Vector2i(10, 10))
	_ids = EconomyFixture.villagers(_sim, [Vector2i(20, 20), Vector2i(21, 20)])


func _resolve(cell: Vector2i, unit_under: int = 0) -> Command:
	return OrderResolver.resolve(_sim.world, PLAYER, _ids, cell, unit_under)


func test_ground_means_move_and_nothing_without_selection() -> void:
	assert_true(_resolve(Vector2i(5, 5)) is MoveCommand)
	assert_null(OrderResolver.resolve(_sim.world, PLAYER, PackedInt32Array(), Vector2i(5, 5), 0))
	assert_null(_resolve(Vector2i(-1, 5)), "outside the map")


func test_resources_animals_and_fields_mean_gather() -> void:
	var tree: int = _sim.world.map.place_obstacle(EconomyFixture.TREE, Vector2i(5, 5))
	var gather: GatherCommand = _resolve(Vector2i(5, 5)) as GatherCommand
	assert_not_null(gather)
	assert_eq(gather.target_id, tree)
	var deer: int = EconomyFixture.deer(_sim, Vector2i(25, 25))
	var hunt: GatherCommand = _resolve(Vector2i(25, 25), deer) as GatherCommand
	assert_eq(hunt.target_unit, deer, "hunt")
	var field: Building = EconomyFixture.place(_sim, EconomyFixture.FARM, Vector2i(2, 20))
	assert_eq((_resolve(Vector2i(3, 21)) as GatherCommand).target_id, field.id)
	var theirs: Building = EconomyFixture.place(_sim, EconomyFixture.FARM, Vector2i(2, 26), EconomyFixture.OTHER)
	var attack: AttackCommand = _resolve(Vector2i(3, 27)) as AttackCommand
	assert_not_null(attack, "not their field: villagers attack an enemy building (F5)")
	assert_eq(attack.target_building, theirs.id)
	assert_ne(theirs.id, 0)


func test_own_foundations_mean_build_and_drop_offs_mean_deposit_when_carrying() -> void:
	var house: Building = EconomyFixture.place(_sim, EconomyFixture.HOUSE, Vector2i(4, 4), PLAYER, false)
	var build: BuildCommand = _resolve(Vector2i(5, 5)) as BuildCommand
	assert_eq(build.building_id, house.id)
	var town_centre: Building = _sim.world.get_buildings()[0]
	assert_true(_resolve(Vector2i(11, 11)) is MoveCommand, "nothing to deliver")
	_sim.world.get_entity(_ids[1]).work.carry_type = &"wood"
	_sim.world.get_entity(_ids[1]).work.carry_amount = 4
	var deposit: DepositCommand = _resolve(Vector2i(11, 11)) as DepositCommand
	assert_eq(deposit.building_id, town_centre.id)


func test_animals_cannot_be_ordered_to_work() -> void:
	var deer: int = EconomyFixture.deer(_sim, Vector2i(25, 25))
	var tree: int = _sim.world.map.place_obstacle(EconomyFixture.TREE, Vector2i(5, 5))
	var command: Command = OrderResolver.resolve(_sim.world, 0, PackedInt32Array([deer]), Vector2i(5, 5), 0)
	assert_true(command is MoveCommand, "no workers: plain move")
	assert_ne(tree, 0)


func test_placement_mode_validates_cells_and_resources() -> void:
	var mode: PlacementMode = PlacementMode.new()
	assert_false(mode.begin(_sim.world, &"obstacle.tree"), "not a building")
	assert_true(mode.begin(_sim.world, EconomyFixture.HOUSE))
	var verdicts: Array[bool] = mode.update(_sim.world, PLAYER, Vector2i(4, 4))
	assert_eq(verdicts, [true, true, true, true] as Array[bool])
	assert_true(mode.is_valid())
	verdicts = mode.update(_sim.world, PLAYER, Vector2i(9, 9))
	assert_eq(verdicts.count(false), 1, "one cell on the town centre")
	assert_eq(mode.reason, &"blocked")
	EconomyFixture.set_stock(_sim, {})
	mode.update(_sim.world, PLAYER, Vector2i(4, 4))
	assert_eq(mode.reason, &"not_enough_resources")
	var command: PlaceBuildingCommand = mode.command(PLAYER, _ids)
	assert_eq(command.origin, Vector2i(4, 4))
	assert_eq(command.building_def, EconomyFixture.HOUSE)
	mode.cancel()
	assert_false(mode.is_active())


func test_placement_centres_odd_and_even_footprints_on_the_cursor() -> void:
	var mode: PlacementMode = PlacementMode.new()
	mode.begin(_sim.world, EconomyFixture.FARM)
	assert_eq(mode.origin_for(Vector2i(10, 10)), Vector2i(9, 9), "3x3 centred")
	mode.begin(_sim.world, EconomyFixture.TOWN_CENTER)
	assert_eq(mode.origin_for(Vector2i(10, 10)), Vector2i(9, 9), "4x4: cursor on the upper-middle cell")


func test_selection_model_holds_units_or_one_building() -> void:
	var model: SelectionModel = SelectionModel.new()
	var changes: Array[int] = [0]
	model.changed.connect(func() -> void: changes[0] += 1)
	model.set_ids(_ids)
	model.select_building(7)
	assert_true(model.is_empty(), "units dropped")
	assert_eq(model.get_building(), 7)
	model.set_ids(_ids)
	assert_eq(model.get_building(), 0, "building dropped")
	model.select_building(7)
	model.clear()
	assert_eq(model.get_building(), 0)
	assert_eq(changes[0], 5)
	model.select_building(99)
	model.prune(_sim.world, PLAYER)
	assert_eq(model.get_building(), 0, "pruned: no such building")
