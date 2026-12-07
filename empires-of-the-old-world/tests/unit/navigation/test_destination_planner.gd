extends GutTest
## DestinationPlanner: distinct cells, nearest first, regions, reservations.

var _world: World
var _villager: UnitDef


func before_each() -> void:
	_world = World.new(WorldMap.create_default(Vector2i(24, 24)), World.load_unit_defs())
	_villager = _world.unit_defs.get_by_id(&"unit.villager") as UnitDef


func _spawn(cells: Array[Vector2i]) -> Array[Entity]:
	var units: Array[Entity] = []
	for cell: Vector2i in cells:
		units.append(_world.add_unit(_villager, 1, cell))
	return units


func test_distinct_slots_around_target() -> void:
	var units: Array[Entity] = _spawn(NavFixture.line(Vector2i(0, 0), 9))
	var plan: Dictionary[int, Vector2i] = DestinationPlanner.plan(_world, units, Vector2i(12, 12))
	assert_eq(plan.size(), 9)
	var seen: Dictionary[Vector2i, bool] = {}
	for unit_id: int in plan:
		var cell: Vector2i = plan[unit_id]
		assert_false(seen.has(cell), "slot %s used once" % cell)
		seen[cell] = true
		assert_lte((cell - Vector2i(12, 12)).length_squared(), 2, "compact 3x3")
	assert_eq(seen.size(), 9, "the full 3x3 block around the target")
	assert_eq(plan[units[8].id], Vector2i(13, 13), "the leading unit takes the far corner")
	assert_eq(plan[units[0].id], Vector2i(11, 11), "the last unit takes the near corner")


func test_skips_reserved_and_idle_occupied_cells() -> void:
	var others: Array[Entity] = _spawn([Vector2i(12, 12)])
	_world.occupancy.set_destination(Vector2i(11, 12), 99)
	var units: Array[Entity] = _spawn([Vector2i(1, 1)])
	var plan: Dictionary[int, Vector2i] = DestinationPlanner.plan(_world, units, Vector2i(12, 12))
	assert_ne(plan[units[0].id], Vector2i(12, 12), "idle unit of another order stays")
	assert_ne(plan[units[0].id], Vector2i(11, 12), "destination reserved by another unit")
	var own: Dictionary[int, Vector2i] = DestinationPlanner.plan(_world, others, Vector2i(12, 12))
	assert_eq(own[others[0].id], Vector2i(12, 12), "a unit may keep its own cell")


func test_unreachable_target_uses_nearest_cells_of_region() -> void:
	for y: int in 24:
		_world.map.set_terrain(Vector2i(10, y), &"terrain.water")
	var units: Array[Entity] = _spawn([Vector2i(2, 2), Vector2i(3, 2)])
	var plan: Dictionary[int, Vector2i] = DestinationPlanner.plan(_world, units, Vector2i(15, 5))
	assert_eq(plan.size(), 2)
	for unit_id: int in plan:
		assert_eq(plan[unit_id].x, 9, "nearest reachable column")
		assert_true(_world.regions.same_region(plan[unit_id], Vector2i(2, 2)))


func test_far_target_beyond_table_radius() -> void:
	for y: int in 24:
		for x: int in range(4, 24):
			_world.map.set_terrain(Vector2i(x, y), &"terrain.water")
	var units: Array[Entity] = _spawn([Vector2i(0, 0)])
	var plan: Dictionary[int, Vector2i] = DestinationPlanner.plan(_world, units, Vector2i(23, 23))
	assert_true(plan.has(units[0].id))
	assert_eq(plan[units[0].id].x, 3)


func test_deterministic() -> void:
	var units: Array[Entity] = _spawn(NavFixture.line(Vector2i(0, 5), 12))
	var first: Dictionary[int, Vector2i] = DestinationPlanner.plan(_world, units, Vector2i(18, 18))
	var reversed: Array[Entity] = units.duplicate()
	reversed.reverse()
	var second: Dictionary[int, Vector2i] = DestinationPlanner.plan(_world, reversed, Vector2i(18, 18))
	assert_eq(first, second, "input order does not matter")
