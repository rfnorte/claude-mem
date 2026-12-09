extends GutTest
## F10 free-battle map types (GDD §10): one MapTypeDef per type, built
## point-symmetric and deterministic, each with its own character.

const SIZE: Vector2i = Vector2i(96, 96)


func _map(template: MapRequest.Template, rng_seed: int = 3, size: Vector2i = SIZE) -> WorldMap:
	return MapGenerator.new().generate(MapRequest.new(template, size, rng_seed))


func _share(world_map: WorldMap, terrain_id: StringName) -> float:
	var histogram: Dictionary[StringName, int] = MapAnalysis.terrain_histogram(world_map)
	var size: Vector2i = world_map.get_size()
	return histogram.get(terrain_id, 0) / float(size.x * size.y)


func _count(world_map: WorldMap, obstacle_id: StringName) -> int:
	var count: int = 0
	for obstacle: MapObstacle in world_map.get_obstacles():
		if obstacle.def.id == obstacle_id:
			count += 1
	return count


func test_every_map_type_is_complete_data() -> void:
	var civs: DefCatalog = World.load_civ_defs()
	var favoured: Array[StringName] = []
	assert_eq(MapRequest.MAP_TYPES.size(), 5, "the five GDD §10 types")
	for template: MapRequest.Template in MapRequest.MAP_TYPES:
		var def: MapTypeDef = MapGenerator.map_type(template)
		var map_name: String = MapRequest.template_name(template)
		assert_not_null(def, "%s has a MapTypeDef" % map_name)
		if def == null:
			continue
		assert_eq(def.id, StringName("map." + map_name))
		assert_eq(def.name_key, "MAP_" + map_name.to_upper())
		assert_eq(def.description_key, "MAP_%s_DESC" % map_name.to_upper())
		assert_true(def.favoured_civ.is_empty() or civs.get_by_id(def.favoured_civ) != null, "%s favours a known civ" % map_name)
		assert_lt(def.start_clearing, def.start_ring_radius if def.has_start_ring() else 1 << 20, "%s: ring outside the clearing" % map_name)
		if not def.favoured_civ.is_empty():
			favoured.append(def.favoured_civ)
	assert_eq(favoured.size(), 4, "each civilization has one map of its own (the arena is neutral)")
	for civ: StringName in favoured:
		assert_eq(favoured.count(civ), 1)
	assert_null(MapGenerator.map_type(MapRequest.Template.CONTINENTAL), "technical templates have no def")


func test_maps_are_point_symmetric() -> void:
	for template: MapRequest.Template in MapRequest.MAP_TYPES:
		var world_map: WorldMap = _map(template)
		var map_name: String = MapRequest.template_name(template)
		var mismatches: int = 0
		for y: int in SIZE.y:
			for x: int in SIZE.x:
				var cell: Vector2i = Vector2i(x, y)
				if world_map.get_terrain_id(cell) != world_map.get_terrain_id(SIZE - Vector2i.ONE - cell):
					mismatches += 1
		assert_eq(mismatches, 0, "%s: terrain mirrored" % map_name)
		var unmatched: int = 0
		for obstacle: MapObstacle in world_map.get_obstacles():
			var twin: MapObstacle = world_map.get_obstacle_at(SIZE - obstacle.origin - obstacle.def.footprint)
			if twin == null or twin.def.id != obstacle.def.id or twin.origin != SIZE - obstacle.origin - obstacle.def.footprint:
				unmatched += 1
		assert_eq(unmatched, 0, "%s: every object has its mirrored twin" % map_name)


func test_maps_are_deterministic_and_seeded() -> void:
	for template: MapRequest.Template in MapRequest.MAP_TYPES:
		var map_name: String = MapRequest.template_name(template)
		assert_eq(_map(template, 5).state_hash(), _map(template, 5).state_hash(), "%s: same seed, same map" % map_name)
		assert_ne(_map(template, 5).state_hash(), _map(template, 6).state_hash(), "%s: another seed, another map" % map_name)


func test_each_type_has_its_own_character() -> void:
	var danube: WorldMap = _map(MapRequest.Template.DANUBE_PLAINS, 3, Vector2i(128, 128))
	var fjords: WorldMap = _map(MapRequest.Template.FJORDS, 3, Vector2i(128, 128))
	var river: WorldMap = _map(MapRequest.Template.YELLOW_RIVER, 3, Vector2i(128, 128))
	var hills: WorldMap = _map(MapRequest.Template.ANATOLIAN_HILLS, 3, Vector2i(128, 128))
	assert_lt(_share(danube, MapGenerator.FOREST), 0.15, "Danube: open plain")
	assert_lt(_share(danube, MapGenerator.WATER), 0.03, "Danube: hardly any water")
	assert_gt(_share(fjords, MapGenerator.FOREST), 0.3, "fjords: dense forests")
	assert_gt(_share(fjords, MapGenerator.WATER), 0.05, "fjords: lakes")
	assert_gt(_share(river, MapGenerator.WATER), 0.03, "Yellow River: a river")
	assert_gt(_share(hills, MapGenerator.MOUNTAIN), 0.12, "Anatolia: rocky hills")
	assert_lt(_count(hills, MapGenerator.GOLD_MINE), _count(danube, MapGenerator.GOLD_MINE), "Anatolia: scarce gold")


func test_river_is_crossed_only_at_fords() -> void:
	var world_map: WorldMap = _map(MapRequest.Template.YELLOW_RIVER, 3, Vector2i(128, 128))
	# Walking along the anti-diagonal side of the river, crossings are runs of
	# sand cells between the water; the passage adds none of its own (it uses the centre ford).
	var def: MapTypeDef = MapGenerator.map_type(MapRequest.Template.YELLOW_RIVER)
	var crossings: int = 0
	var in_ford: bool = false
	for step: int in 128:
		var cell: Vector2i = Vector2i(step, 127 - step)
		var walkable_line: bool = true
		for across: int in range(-4, 5):
			var probe: Vector2i = cell + Vector2i(across, across)
			if world_map.in_bounds(probe) and world_map.get_terrain_id(probe) == MapGenerator.WATER:
				walkable_line = false
		if walkable_line and not in_ford:
			crossings += 1
		in_ford = walkable_line
	assert_gte(crossings, 2, "fords cross the river")
	assert_lte(crossings, def.ford_count + 2, "no other crossings (ends of the map included)")


func test_arena_bases_are_ringed_by_forest() -> void:
	var world_map: WorldMap = _map(MapRequest.Template.ARENA, 3, Vector2i(128, 128))
	var def: MapTypeDef = MapGenerator.map_type(MapRequest.Template.ARENA)
	var start: Vector2 = Vector2(32, 32)
	var radius: float = def.start_ring_radius + def.start_ring_thickness * 0.5
	var forest: int = 0
	var samples: int = 72
	for i: int in samples:
		var cell: Vector2i = Vector2i((start + Vector2.from_angle(TAU * i / samples) * radius).round())
		if world_map.get_terrain_id(cell) == MapGenerator.FOREST:
			forest += 1
	assert_gt(float(forest), samples * 0.85, "a closed ring except for the passage")
	assert_lt(forest, samples, "the passage opens it")


func test_new_templates_round_trip_in_requests() -> void:
	var request: MapRequest = MapRequest.new()
	assert_eq(request.apply_args(PackedStringArray(["--map-template=fjords"])).size(), 0)
	assert_eq(request.template, MapRequest.Template.FJORDS)
	assert_eq(MapRequest.from_dict(request.to_dict()).template, MapRequest.Template.FJORDS)
	for template: MapRequest.Template in MapRequest.MAP_TYPES:
		assert_eq(MapRequest.parse_template(MapRequest.template_name(template), MapRequest.Template.FLAT), template)
