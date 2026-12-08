extends GutTest
## F10 fairness of the free-battle maps (GDD §10: "simetria/equidade validada
## por testes"): on every map type, size and several seeds both starts are
## mirrored town centres joined by land, with the same distance to gold,
## stone, wood and food and the same resources around them. An AI vs AI
## match then plays on each type.

const SIZES: Array[int] = [96, 128, 160]
const SEEDS: Array[int] = [1, 2]
## Largest difference allowed between the two players (cells): the starts are
## mirror images, so only float rounding.
const DISTANCE_SLACK: float = 0.01


func _start(template: MapRequest.Template, size: int, rng_seed: int) -> Array:
	var request: MapRequest = MapRequest.new(template, Vector2i(size, size), rng_seed)
	var sim: MatchSimulation = MatchSimulation.create(MapGenerator.new().generate(request), World.load_unit_defs())
	return [sim, MatchStart.two_players(sim, 1, 2, rng_seed, MapGenerator.is_symmetric(template))]


func _nearest_object(world: World, centre: Vector2, obstacle_id: StringName) -> float:
	var best: float = INF
	for obstacle: MapObstacle in world.map.get_obstacles():
		if obstacle.def.id == obstacle_id:
			best = minf(best, centre.distance_to(Vector2(obstacle.origin) + Vector2(obstacle.def.footprint) * 0.5))
	return best


func _objects_within(world: World, centre: Vector2, obstacle_id: StringName, radius: float) -> int:
	var count: int = 0
	for obstacle: MapObstacle in world.map.get_obstacles():
		var middle: Vector2 = Vector2(obstacle.origin) + Vector2(obstacle.def.footprint) * 0.5
		if obstacle.def.id == obstacle_id and centre.distance_to(middle) <= radius:
			count += 1
	return count


func _nearest_animal(world: World, centre: Vector2) -> float:
	var best: float = INF
	for entity: Entity in world.get_entities():
		if entity.owner == 0:
			best = minf(best, centre.distance_to(entity.position))
	return best


func test_starts_are_mirrored_and_equally_supplied() -> void:
	for template: MapRequest.Template in MapRequest.MAP_TYPES:
		for size: int in SIZES:
			for rng_seed: int in SEEDS:
				_check_start(template, size, rng_seed)


func _check_start(template: MapRequest.Template, size: int, rng_seed: int) -> void:
	var label: String = "%s %d seed %d" % [MapRequest.template_name(template), size, rng_seed]
	var result: Array = _start(template, size, rng_seed)
	var sim: MatchSimulation = result[0]
	var start: MatchStart = result[1]
	assert_not_null(start, "%s: two starts" % label)
	if start == null:
		return
	var first: Building = start.setups[0].town_center
	var second: Building = start.setups[1].town_center
	assert_eq(second.origin, Vector2i(size, size) - first.origin - first.def.footprint, "%s: mirrored town centres" % label)
	var home_a: Vector2i = start.setups[0].villagers[0].get_cell()
	var home_b: Vector2i = start.setups[1].villagers[0].get_cell()
	assert_true(sim.world.regions.same_region(home_a, home_b), "%s: joined by land" % label)
	var world: World = sim.world
	var a: Vector2 = first.centre()
	var b: Vector2 = second.centre()
	for obstacle_id: StringName in [MapGenerator.GOLD_MINE, MapGenerator.STONE_MINE, MapGenerator.TREE]:
		var near_a: float = _nearest_object(world, a, obstacle_id)
		var near_b: float = _nearest_object(world, b, obstacle_id)
		assert_lte(maxf(near_a, near_b), MatchSetup.FAR + 3.0, "%s: %s within reach" % [label, obstacle_id])
		assert_lte(absf(near_a - near_b), DISTANCE_SLACK, "%s: %s as close for both (%.1f / %.1f)" % [label, obstacle_id, near_a, near_b])
	assert_almost_eq(_nearest_animal(world, a), _nearest_animal(world, b), DISTANCE_SLACK, "%s: food as close for both" % label)
	var gold_a: int = _objects_within(world, a, MapGenerator.GOLD_MINE, 30.0)
	var gold_b: int = _objects_within(world, b, MapGenerator.GOLD_MINE, 30.0)
	assert_eq(gold_a, gold_b, "%s: same gold around" % label)
	var trees_a: int = _objects_within(world, a, MapGenerator.TREE, 20.0)
	var trees_b: int = _objects_within(world, b, MapGenerator.TREE, 20.0)
	assert_eq(trees_a, trees_b, "%s: same wood around" % label)


func test_ai_plays_on_every_map_type() -> void:
	for template: MapRequest.Template in MapRequest.MAP_TYPES:
		var request: MapRequest = MapRequest.new(template, Vector2i(96, 96), 4)
		var levels: Array[StringName] = [&"normal", &"normal"]
		var civs: Array[StringName] = [&"civ.mongol", &"civ.chinese"]
		var sim: MatchSimulation = MatchStart.ai_match(request, levels, civs)
		assert_not_null(sim, "%s: AI match starts" % MapRequest.template_name(template))
		if sim == null:
			continue
		for _minute: int in 3:
			sim.step(1200)
			sim.world.drain_events()
		for player: int in [1, 2]:
			# Continental reference at 3 min with the same set-up: ~230 per player.
			assert_gt(sim.world.match_stats.gathered(player), 150,
				"%s: player %d builds an economy" % [MapRequest.template_name(template), player])
