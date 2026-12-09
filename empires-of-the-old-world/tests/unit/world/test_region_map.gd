extends GutTest
## RegionMap: 4-connected walkable components, lazy rebuild on map change.


func test_wall_splits_regions_and_corner_does_not_connect() -> void:
	var rows: PackedStringArray = []
	for y: int in 16:
		rows.append("........#.......")
	var world_map: WorldMap = NavFixture.map_from_rows(rows)
	var regions: RegionMap = RegionMap.new(world_map)
	assert_eq(regions.region_count(), 2)
	assert_true(regions.same_region(Vector2i(0, 0), Vector2i(7, 15)))
	assert_false(regions.same_region(Vector2i(0, 0), Vector2i(9, 0)))
	assert_eq(regions.region_of(Vector2i(8, 3)), RegionMap.NO_REGION)
	assert_eq(regions.region_of(Vector2i(-1, 3)), RegionMap.NO_REGION)


func test_diagonal_gap_is_not_a_connection() -> void:
	var rows: PackedStringArray = ["..#", ".#.", "#.."]
	var world_map: WorldMap = NavFixture.map_from_rows(rows)
	for y: int in range(3, 16):
		world_map.set_terrain(Vector2i(0, y), &"terrain.water")
	for x: int in range(3, 16):
		world_map.set_terrain(Vector2i(x, 0), &"terrain.water")
	var regions: RegionMap = RegionMap.new(world_map)
	assert_false(regions.same_region(Vector2i(0, 0), Vector2i(2, 2)), "touching corners only")


func test_rebuilds_lazily_after_changes() -> void:
	var world_map: WorldMap = WorldMap.create_default(Vector2i(16, 16))
	var regions: RegionMap = RegionMap.new(world_map)
	assert_eq(regions.region_count(), 1)
	assert_eq(regions.rebuilds, 1)
	regions.region_of(Vector2i(1, 1))
	assert_eq(regions.rebuilds, 1, "cached")
	for y: int in 16:
		world_map.set_terrain(Vector2i(5, y), &"terrain.water")
	assert_eq(regions.region_count(), 2)
	assert_eq(regions.rebuilds, 2)


func test_felling_a_tree_in_open_land_updates_locally() -> void:
	var world_map: WorldMap = WorldMap.create_default(Vector2i(32, 32))
	var tree: int = world_map.place_obstacle(&"obstacle.tree", Vector2i(10, 10))
	var regions: RegionMap = RegionMap.new(world_map)
	assert_eq(regions.region_count(), 1)
	world_map.remove_obstacle(tree)
	world_map.place_obstacle(&"obstacle.outcrop", Vector2i(20, 20))
	assert_eq(regions.region_of(Vector2i(10, 10)), regions.region_of(Vector2i(0, 0)), "the freed cell joins its region")
	assert_eq(regions.region_of(Vector2i(21, 21)), RegionMap.NO_REGION)
	assert_eq(regions.rebuilds, 1, "no full recomputation")
	assert_eq(regions.local_updates, 2)


func test_closing_and_opening_a_gap_recomputes() -> void:
	var rows: PackedStringArray = []
	for y: int in 16:
		rows.append("........#......." if y != 8 else "................")
	var world_map: WorldMap = NavFixture.map_from_rows(rows)
	var regions: RegionMap = RegionMap.new(world_map)
	assert_eq(regions.region_count(), 1)
	var rock: int = world_map.place_obstacle(&"obstacle.rock", Vector2i(8, 8))
	assert_eq(regions.region_count(), 2, "the wall is closed: split")
	assert_false(regions.same_region(Vector2i(0, 0), Vector2i(15, 0)))
	world_map.remove_obstacle(rock)
	assert_eq(regions.region_count(), 1, "the gap reopens: merge")
	assert_true(regions.same_region(Vector2i(0, 0), Vector2i(15, 0)))
	assert_eq(regions.rebuilds, 3)


## Random edits keep the incremental labels equal (up to renaming) to a fresh recomputation.
func test_random_edits_match_a_full_recomputation() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var world_map: WorldMap = WorldMap.create_default(Vector2i(24, 24))
	var regions: RegionMap = RegionMap.new(world_map)
	var defs: Array[StringName] = [&"obstacle.tree", &"obstacle.tree", &"obstacle.rock", &"obstacle.boulder", &"obstacle.outcrop"]
	var placed: Array[int] = []
	for step: int in 600:
		if placed.is_empty() or rng.randf() < 0.55:
			var id: int = world_map.place_obstacle(defs[rng.randi_range(0, defs.size() - 1)], Vector2i(rng.randi_range(0, 23), rng.randi_range(0, 23)))
			if id != 0:
				placed.append(id)
		else:
			var removed: int = placed.pop_at(rng.randi_range(0, placed.size() - 1))
			world_map.remove_obstacle(removed)
		if step % 3 == 0:
			_assert_same_partition(regions, RegionMap.new(world_map), world_map.get_size())
	assert_gt(regions.local_updates, 100, "most edits are absorbed locally")


func _assert_same_partition(incremental: RegionMap, fresh: RegionMap, size: Vector2i) -> void:
	assert_eq(incremental.region_count(), fresh.region_count())
	var mapping: Dictionary[int, int] = {}
	for y: int in size.y:
		for x: int in size.x:
			var a: int = incremental.region_of(Vector2i(x, y))
			var b: int = fresh.region_of(Vector2i(x, y))
			if (a == RegionMap.NO_REGION) != (b == RegionMap.NO_REGION):
				fail_test("walkability differs at %s" % Vector2i(x, y))
				return
			if mapping.get(a, b) != b:
				fail_test("regions differ at %s" % Vector2i(x, y))
				return
			mapping[a] = b
