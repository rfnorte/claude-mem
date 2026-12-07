extends GutTest
## WorldMap rules: passability, occupancy, obstacle placement and persistence.

var _map: WorldMap


func before_each() -> void:
	_map = WorldMap.create_default(Vector2i(32, 24))


func test_defaults() -> void:
	assert_eq(_map.get_size(), Vector2i(32, 24))
	assert_eq(_map.get_terrain_id(Vector2i(5, 5)), &"terrain.grass")
	assert_false(_map.in_bounds(Vector2i(32, 0)))
	assert_false(_map.in_bounds(Vector2i(-1, 3)))
	assert_eq(_map.obstacle_count(), 0)
	assert_true(WorldMap.is_valid_size(Vector2i(16, 256)))
	assert_false(WorldMap.is_valid_size(Vector2i(15, 64)))
	assert_false(WorldMap.is_valid_size(Vector2i(64, 257)))


func test_terrain_rules() -> void:
	var cases: Dictionary[StringName, Array] = {
		&"terrain.grass": [true, true, 1.0], &"terrain.dirt": [true, true, 1.0],
		&"terrain.sand": [true, true, 1.25], &"terrain.forest": [true, true, 1.0],
		&"terrain.water": [false, false, INF], &"terrain.mountain": [false, false, INF],
	}
	var cell: Vector2i = Vector2i(3, 3)
	for terrain_id: StringName in cases:
		assert_true(_map.set_terrain(cell, terrain_id))
		var expected: Array = cases[terrain_id]
		var walkable: bool = expected[0]
		var buildable: bool = expected[1]
		var cost: float = expected[2]
		assert_eq(_map.is_walkable(cell), walkable, "%s walkable" % terrain_id)
		assert_eq(_map.is_buildable(cell), buildable, "%s buildable" % terrain_id)
		assert_eq(_map.move_cost(cell), cost, "%s cost" % terrain_id)
	assert_false(_map.set_terrain(cell, &"terrain.lava"), "unknown terrain rejected")
	assert_false(_map.set_terrain(Vector2i(99, 0), &"terrain.grass"), "out of bounds rejected")
	assert_false(_map.is_walkable(Vector2i(-1, 0)))
	assert_false(_map.is_buildable(Vector2i(0, 99)))


func test_obstacle_occupies_footprint_and_blocks() -> void:
	watch_signals(_map)
	var obstacle_id: int = _map.place_obstacle(&"obstacle.outcrop", Vector2i(4, 5))
	assert_gt(obstacle_id, 0)
	assert_signal_emitted(_map, "obstacle_added")
	for cell: Vector2i in MapObstacle.footprint_cells(Vector2i(4, 5), Vector2i(3, 3)):
		assert_true(_map.is_occupied(cell))
		assert_false(_map.is_walkable(cell))
		assert_false(_map.is_buildable(cell))
		assert_eq(_map.get_obstacle_at(cell).id, obstacle_id)
	assert_true(_map.is_walkable(Vector2i(7, 5)), "neighbour free")
	assert_eq(_map.place_obstacle(&"obstacle.rock", Vector2i(6, 7)), 0, "overlap rejected")
	assert_eq(_map.place_obstacle(&"obstacle.boulder", Vector2i(31, 23)), 0, "outside the map rejected")
	assert_true(_map.remove_obstacle(obstacle_id))
	assert_signal_emitted(_map, "obstacle_removed")
	assert_false(_map.is_occupied(Vector2i(5, 6)))
	assert_true(_map.is_buildable(Vector2i(5, 6)))
	assert_false(_map.remove_obstacle(obstacle_id), "second removal fails")


func test_obstacle_terrain_restrictions() -> void:
	_map.set_terrain(Vector2i(1, 1), &"terrain.water")
	_map.set_terrain(Vector2i(2, 1), &"terrain.sand")
	_map.set_terrain(Vector2i(3, 1), &"terrain.forest")
	assert_eq(_map.place_obstacle(&"obstacle.rock", Vector2i(1, 1)), 0, "nothing on water")
	assert_eq(_map.place_obstacle(&"obstacle.tree", Vector2i(2, 1)), 0, "trees not on sand")
	assert_gt(_map.place_obstacle(&"obstacle.tree", Vector2i(3, 1)), 0, "trees on forest")
	assert_gt(_map.place_obstacle(&"obstacle.rock", Vector2i(2, 1)), 0, "rocks on sand")
	assert_false(_map.can_place_obstacle(&"obstacle.unknown", Vector2i(8, 8)))


func test_footprint_placement_check() -> void:
	assert_true(_map.can_place_footprint(Vector2i(10, 10), Vector2i(4, 4)))
	_map.place_obstacle(&"obstacle.rock", Vector2i(13, 13))
	assert_false(_map.can_place_footprint(Vector2i(10, 10), Vector2i(4, 4)))
	assert_false(_map.can_place_footprint(Vector2i(30, 0), Vector2i(4, 4)), "partly outside")


func test_ids_are_stable_and_sorted() -> void:
	var first: int = _map.place_obstacle(&"obstacle.rock", Vector2i(1, 1))
	var second: int = _map.place_obstacle(&"obstacle.rock", Vector2i(3, 1))
	_map.remove_obstacle(first)
	var third: int = _map.place_obstacle(&"obstacle.rock", Vector2i(5, 1))
	assert_eq(second, first + 1)
	assert_eq(third, second + 1, "ids are never reused")
	var ids: Array[int] = []
	for obstacle: MapObstacle in _map.get_obstacles():
		ids.append(obstacle.id)
	assert_eq(ids, [second, third])


func test_round_trip_through_json() -> void:
	_map.set_terrain(Vector2i(2, 2), &"terrain.water")
	_map.set_terrain(Vector2i(3, 2), &"terrain.forest")
	_map.place_obstacle(&"obstacle.tree", Vector2i(3, 2))
	_map.place_obstacle(&"obstacle.boulder", Vector2i(10, 10))
	var removed: int = _map.place_obstacle(&"obstacle.rock", Vector2i(20, 3))
	_map.remove_obstacle(removed)
	var text: String = JSON.stringify(_map.to_dict())
	var parsed: Dictionary = JSON.parse_string(text)
	var restored: WorldMap = WorldMap.from_dict(parsed, _map.terrains, _map.obstacle_defs)
	assert_not_null(restored)
	if restored == null:
		return
	assert_eq(restored.state_hash(), _map.state_hash())
	assert_eq(restored.to_dict(), _map.to_dict())
	assert_eq(restored.place_obstacle(&"obstacle.rock", Vector2i(0, 0)), removed + 1, "next id preserved")


func test_from_dict_remaps_palette() -> void:
	_map.set_terrain(Vector2i(4, 4), &"terrain.sand")
	var data: Dictionary = _map.to_dict()
	var reversed: Array[Resource] = []
	for terrain_id: StringName in _map.terrains.ids():
		reversed.append(_map.terrains.get_by_id(terrain_id))
	reversed.reverse()
	var restored: WorldMap = WorldMap.from_dict(data, DefCatalog.from_defs(reversed), _map.obstacle_defs)
	assert_eq(restored.get_terrain_id(Vector2i(4, 4)), &"terrain.sand")
	assert_eq(restored.get_terrain_id(Vector2i(0, 0)), &"terrain.grass")


func test_from_dict_rejects_invalid_data() -> void:
	var valid: Dictionary = _map.to_dict()
	var cases: Array[Dictionary] = []
	for key: String in ["version", "size", "terrain", "terrain_palette"]:
		var broken: Dictionary = valid.duplicate(true)
		broken.erase(key)
		cases.append(broken)
	var bad_palette: Dictionary = valid.duplicate(true)
	bad_palette["terrain_palette"] = ["terrain.unknown"]
	cases.append(bad_palette)
	var bad_obstacle: Dictionary = valid.duplicate(true)
	bad_obstacle["obstacles"] = [{"id": 1, "def": "obstacle.rock", "origin": [99, 0]}]
	cases.append(bad_obstacle)
	var bad_size: Dictionary = valid.duplicate(true)
	bad_size["size"] = [8, 8]
	cases.append(bad_size)
	for data: Dictionary in cases:
		assert_null(WorldMap.from_dict(data, _map.terrains, _map.obstacle_defs))
