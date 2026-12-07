extends GutTest
## Map generation: determinism, sizes, template content and playability.

var _generator: MapGenerator = MapGenerator.new()


func test_same_request_same_map() -> void:
	var request: MapRequest = MapRequest.new(MapRequest.Template.CONTINENTAL, Vector2i(96, 96), 4242)
	assert_eq(_generator.generate(request).state_hash(), _generator.generate(request).state_hash())


func test_different_seeds_differ() -> void:
	var a: WorldMap = _generator.generate(MapRequest.new(MapRequest.Template.CONTINENTAL, Vector2i(64, 64), 1))
	var b: WorldMap = _generator.generate(MapRequest.new(MapRequest.Template.CONTINENTAL, Vector2i(64, 64), 2))
	assert_ne(a.state_hash(), b.state_hash())


func test_supported_sizes() -> void:
	for map_size: Vector2i in [Vector2i(16, 16), Vector2i(48, 48), Vector2i(64, 128), Vector2i(256, 256)]:
		var flat: WorldMap = _generator.generate(MapRequest.new(MapRequest.Template.FLAT, map_size, 1))
		assert_eq(flat.get_size(), map_size)
		assert_eq(flat.obstacle_count(), 0, "flat has no obstacles")
	var large: WorldMap = _generator.generate(MapRequest.new(MapRequest.Template.CONTINENTAL, Vector2i(256, 256), 3))
	assert_eq(large.get_size(), Vector2i(256, 256))
	assert_gt(large.obstacle_count(), 0)


func test_test_pattern_contains_every_terrain_and_obstacle() -> void:
	var world_map: WorldMap = _generator.generate(MapRequest.new(MapRequest.Template.TEST_PATTERN, Vector2i(48, 48), 1))
	var histogram: Dictionary[StringName, int] = MapAnalysis.terrain_histogram(world_map)
	for terrain_id: StringName in world_map.terrains.ids():
		assert_gt(histogram[terrain_id], 0, "%s present" % terrain_id)
	var found: Dictionary[StringName, bool] = {}
	for obstacle: MapObstacle in world_map.get_obstacles():
		found[obstacle.def.id] = true
	for obstacle_id: StringName in world_map.obstacle_defs.ids():
		if world_map.obstacle_defs.get_by_id(obstacle_id) is BuildingDef:
			continue  # buildings are placed by players, not by the generator
		assert_true(found.has(obstacle_id), "%s present" % obstacle_id)
	assert_eq(world_map.get_terrain_id(Vector2i(10, 0)), &"terrain.dirt", "+X axis marker")
	assert_eq(world_map.get_terrain_id(Vector2i(0, 10)), &"terrain.sand", "+Y axis marker")
	assert_eq(world_map.get_obstacle_at(Vector2i(47, 47)).def.id, &"obstacle.rock", "corner marker")


func test_test_pattern_works_on_the_smallest_map() -> void:
	var world_map: WorldMap = _generator.generate(MapRequest.new(MapRequest.Template.TEST_PATTERN, Vector2i(16, 16), 1))
	assert_eq(world_map.get_size(), Vector2i(16, 16))


func test_continental_forest_cells_have_trees() -> void:
	var world_map: WorldMap = _generator.generate(MapRequest.new(MapRequest.Template.CONTINENTAL, Vector2i(96, 96), 9))
	var size: Vector2i = world_map.get_size()
	var bare: int = 0
	for y: int in size.y:
		for x: int in size.x:
			var cell: Vector2i = Vector2i(x, y)
			if world_map.get_terrain_id(cell) == &"terrain.forest":
				var obstacle: MapObstacle = world_map.get_obstacle_at(cell)
				if obstacle == null or obstacle.def.id != &"obstacle.tree":
					bare += 1
	assert_eq(bare, 0)


func test_continental_is_playable_and_balanced() -> void:
	for map_seed: int in [1, 7, 99, 2024]:
		var world_map: WorldMap = _generator.generate(MapRequest.new(MapRequest.Template.CONTINENTAL, Vector2i(128, 128), map_seed))
		var cells: float = 128.0 * 128.0
		var regions: Dictionary[String, int] = MapAnalysis.walkable_regions(world_map)
		var largest_share: float = float(regions["largest"]) / maxf(regions["walkable"], 1.0)
		assert_gt(largest_share, 0.7, "seed %d: largest walkable region %.2f" % [map_seed, largest_share])
		var histogram: Dictionary[StringName, int] = MapAnalysis.terrain_histogram(world_map)
		var blocked: float = (histogram[&"terrain.water"] + histogram[&"terrain.mountain"]) / cells
		assert_between(blocked, 0.05, 0.35, "seed %d: water+mountain share %.2f" % [map_seed, blocked])
		assert_gt(histogram[&"terrain.grass"] / cells, 0.25, "seed %d: open grassland" % map_seed)
