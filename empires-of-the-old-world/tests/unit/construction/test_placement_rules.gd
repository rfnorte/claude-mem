extends GutTest
## PlacementRules (ECONOMY.md §9): one test per refusal reason, plus the own-unit rule.

var _sim: MatchSimulation
var _house: BuildingDef


func before_each() -> void:
	_sim = EconomyFixture.simulation(Vector2i(24, 24))
	_house = EconomyFixture.building_def(_sim, EconomyFixture.HOUSE)


func _check(origin: Vector2i, player: int = EconomyFixture.PLAYER, def: BuildingDef = _house) -> StringName:
	return PlacementRules.check(_sim.world, player, def, origin)


func test_free_grass_is_valid() -> void:
	assert_eq(_check(Vector2i(5, 5)), PlacementRules.OK)


func test_unknown_building_and_player() -> void:
	assert_eq(_check(Vector2i(5, 5), EconomyFixture.PLAYER, null), &"unknown_building")
	var hidden: BuildingDef = _house.duplicate() as BuildingDef
	hidden.player_buildable = false
	assert_eq(_check(Vector2i(5, 5), EconomyFixture.PLAYER, hidden), &"unknown_building")
	assert_eq(_check(Vector2i(5, 5), 9), &"unknown_player")


func test_out_of_bounds() -> void:
	assert_eq(_check(Vector2i(23, 5)), &"out_of_bounds", "footprint crosses the edge")
	assert_eq(_check(Vector2i(-1, 5)), &"out_of_bounds")


func test_bad_terrain() -> void:
	_sim.world.map.set_terrain(Vector2i(6, 6), &"terrain.water")
	assert_eq(_check(Vector2i(5, 5)), &"bad_terrain")
	_sim.world.map.set_terrain(Vector2i(6, 6), &"terrain.mountain")
	assert_eq(_check(Vector2i(5, 5)), &"bad_terrain")


func test_blocked_by_map_objects_and_buildings() -> void:
	_sim.world.map.place_obstacle(EconomyFixture.TREE, Vector2i(6, 5))
	assert_eq(_check(Vector2i(5, 5)), &"blocked", "tree")
	EconomyFixture.place(_sim, EconomyFixture.HOUSE, Vector2i(10, 10), EconomyFixture.PLAYER, false)
	assert_eq(_check(Vector2i(11, 11)), &"blocked", "overlapping foundation")
	assert_eq(_check(Vector2i(12, 10)), PlacementRules.OK, "touching is allowed")


func test_units_of_other_players_and_animals_are_in_the_way() -> void:
	EconomyFixture.villagers(_sim, [Vector2i(5, 5)], EconomyFixture.OTHER)
	assert_eq(_check(Vector2i(5, 5)), &"units_in_the_way")
	EconomyFixture.deer(_sim, Vector2i(10, 10))
	assert_eq(_check(Vector2i(9, 9)), &"units_in_the_way")
	EconomyFixture.villagers(_sim, [Vector2i(15, 15)])
	assert_eq(_check(Vector2i(15, 15)), PlacementRules.OK, "own units step aside")


func test_not_enough_resources() -> void:
	EconomyFixture.set_stock(_sim, {&"wood": _house.cost[&"wood"] - 1})
	assert_eq(_check(Vector2i(5, 5)), &"not_enough_resources")
	EconomyFixture.set_stock(_sim, {&"wood": _house.cost[&"wood"]})
	assert_eq(_check(Vector2i(5, 5)), PlacementRules.OK)


func test_check_cell_reports_each_cell() -> void:
	_sim.world.map.set_terrain(Vector2i(6, 5), &"terrain.water")
	var world: World = _sim.world
	assert_eq(PlacementRules.check_cell(world, EconomyFixture.PLAYER, _house, Vector2i(5, 5)), PlacementRules.OK)
	assert_eq(PlacementRules.check_cell(world, EconomyFixture.PLAYER, _house, Vector2i(6, 5)), &"bad_terrain")
	assert_eq(PlacementRules.check_cell(world, EconomyFixture.PLAYER, _house, Vector2i(30, 5)), &"out_of_bounds")
