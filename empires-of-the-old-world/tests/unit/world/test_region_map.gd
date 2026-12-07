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
