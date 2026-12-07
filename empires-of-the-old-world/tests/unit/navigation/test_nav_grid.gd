extends GutTest
## NavGrid (A*): open terrain, walls, maze, unreachable cells, weights, avoid cell, map sync.


func _walled_map() -> WorldMap:
	var rows: PackedStringArray = []
	for y: int in 16:
		rows.append("......#........." if y < 12 else "................")
	return NavFixture.map_from_rows(rows)


func test_open_terrain_is_octile_shortest() -> void:
	var grid: NavGrid = NavGrid.new(WorldMap.create_default(Vector2i(20, 20)))
	var path: Array[Vector2i] = grid.find_path(Vector2i(1, 1), Vector2i(11, 5))
	assert_eq(path[0], Vector2i(1, 1))
	assert_eq(path[path.size() - 1], Vector2i(11, 5))
	assert_eq(path.size(), 11, "10 steps: 4 diagonal + 6 straight")
	_assert_adjacent(path)


func test_routes_around_wall() -> void:
	var world_map: WorldMap = _walled_map()
	var grid: NavGrid = NavGrid.new(world_map)
	var path: Array[Vector2i] = grid.find_path(Vector2i(2, 2), Vector2i(10, 2))
	assert_false(path.is_empty())
	for cell: Vector2i in path:
		assert_true(world_map.is_walkable(cell), "%s walkable" % cell)
	assert_true(path.has(Vector2i(6, 12)) or path.any(func(c: Vector2i) -> bool: return c.y >= 12))
	_assert_adjacent(path)


func test_no_corner_cutting() -> void:
	var world_map: WorldMap = WorldMap.create_default(Vector2i(16, 16))
	world_map.set_terrain(Vector2i(3, 2), &"terrain.mountain")
	var grid: NavGrid = NavGrid.new(world_map)
	var path: Array[Vector2i] = grid.find_path(Vector2i(2, 2), Vector2i(3, 3))
	assert_eq(path.size(), 3, "must go through (2,3) instead of cutting the corner")


func test_maze() -> void:
	var rows: PackedStringArray = [
		"................",
		".##############.",
		".#............#.",
		".#.##########.#.",
		".#.#........#.#.",
		".#.#.######.#.#.",
		".#.#.#....#.#.#.",
		".#.#.#.##.#.#.#.",
		".#.#.#..#.#.#.#.",
		".#.#.####.#.#.#.",
		".#.#......#.#.#.",
		".#.########.#.#.",
		".#..........#.#.",
		".############.#.",
		"..............#.",
		"###############.",
	]
	var world_map: WorldMap = NavFixture.map_from_rows(rows)
	var grid: NavGrid = NavGrid.new(world_map)
	var path: Array[Vector2i] = grid.find_path(Vector2i(0, 0), Vector2i(7, 8))
	assert_false(path.is_empty(), "the maze centre is reachable")
	_assert_adjacent(path)
	for cell: Vector2i in path:
		assert_true(world_map.is_walkable(cell))
	assert_gt(path.size(), 60, "long winding path")


func test_unreachable_and_blocked_targets() -> void:
	var rows: PackedStringArray = []
	for y: int in 16:
		rows.append("......#.........")
	var grid: NavGrid = NavGrid.new(NavFixture.map_from_rows(rows))
	assert_true(grid.find_path(Vector2i(1, 1), Vector2i(10, 1)).is_empty(), "other side of a full wall")
	assert_true(grid.find_path(Vector2i(1, 1), Vector2i(6, 1)).is_empty(), "target is a wall")
	assert_true(grid.find_path(Vector2i(1, 1), Vector2i(40, 1)).is_empty(), "out of bounds")


func test_weights_prefer_cheaper_terrain() -> void:
	var rows: PackedStringArray = []
	for y: int in 16:
		rows.append("................")
	rows[5] = ".sssssssss......"
	var grid: NavGrid = NavGrid.new(NavFixture.map_from_rows(rows))
	var path: Array[Vector2i] = grid.find_path(Vector2i(0, 5), Vector2i(10, 5))
	var sand_cells: int = 0
	for cell: Vector2i in path:
		if cell.y == 5 and cell.x >= 1 and cell.x <= 9:
			sand_cells += 1
	assert_lt(sand_cells, 9, "detours partially around the sand strip")


func test_avoid_cell_and_sync_with_map() -> void:
	var world_map: WorldMap = WorldMap.create_default(Vector2i(16, 16))
	var grid: NavGrid = NavGrid.new(world_map)
	var direct: Array[Vector2i] = grid.find_path(Vector2i(1, 1), Vector2i(5, 1))
	assert_true(direct.has(Vector2i(3, 1)))
	var detour: Array[Vector2i] = grid.find_path(Vector2i(1, 1), Vector2i(5, 1), Vector2i(3, 1))
	assert_false(detour.has(Vector2i(3, 1)))
	assert_false(grid.is_solid(Vector2i(3, 1)), "avoid is restored after the query")
	var tree_id: int = world_map.place_obstacle(&"obstacle.tree", Vector2i(3, 1))
	assert_gt(tree_id, 0)
	assert_true(grid.is_solid(Vector2i(3, 1)), "obstacle_added syncs the grid")
	world_map.remove_obstacle(tree_id)
	assert_false(grid.is_solid(Vector2i(3, 1)))
	world_map.set_terrain(Vector2i(4, 4), &"terrain.water")
	assert_true(grid.is_solid(Vector2i(4, 4)), "terrain_changed syncs the grid")


func test_start_on_solid_cell_still_finds_path() -> void:
	var world_map: WorldMap = WorldMap.create_default(Vector2i(16, 16))
	world_map.set_terrain(Vector2i(2, 2), &"terrain.water")
	var grid: NavGrid = NavGrid.new(world_map)
	var path: Array[Vector2i] = grid.find_path(Vector2i(2, 2), Vector2i(6, 2))
	assert_false(path.is_empty())
	assert_true(grid.is_solid(Vector2i(2, 2)))


func _assert_adjacent(path: Array[Vector2i]) -> void:
	for i: int in range(1, path.size()):
		var delta: Vector2i = (path[i] - path[i - 1]).abs()
		assert_true(delta.x <= 1 and delta.y <= 1 and delta != Vector2i.ZERO, "step %d adjacent" % i)
