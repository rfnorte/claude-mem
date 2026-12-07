extends GutTest
## MatchSetup (ECONOMY.md §10): every start has a finished town centre with a
## free margin, the starting villagers and the minimum resources within reach.

const PLAYER: int = 1

var _world: World


func _setup(template: MapRequest.Template, size: int, rng_seed: int) -> MatchSetup:
	var world_map: WorldMap = MapGenerator.new().generate(MapRequest.new(template, Vector2i(size, size), rng_seed))
	_world = MatchSimulation.create(world_map, World.load_unit_defs()).world
	var setup: MatchSetup = MatchSetup.new(_world, rng_seed)
	assert_true(setup.set_up_player(PLAYER, world_map.get_size() / 2), "a site was found")
	return setup


## Map objects of `obstacle_id` whose origin is within `radius` cells of the town centre.
func _count_near(setup: MatchSetup, obstacle_id: StringName, radius: float) -> int:
	var count: int = 0
	for obstacle: MapObstacle in _world.map.get_obstacles():
		if obstacle.def.id == obstacle_id and Vector2(obstacle.origin).distance_to(setup.town_center.centre()) <= radius:
			count += 1
	return count


func test_continental_starts_are_complete_on_several_seeds() -> void:
	var rules: GameRules = World.load_rules()
	for rng_seed: int in [1, 2, 3, 7, 42]:
		var setup: MatchSetup = _setup(MapRequest.Template.CONTINENTAL, 128, rng_seed)
		if setup.town_center == null:
			continue
		var label: String = "seed %d" % rng_seed
		assert_true(setup.town_center.complete, label)
		assert_eq(setup.town_center.owner, PLAYER)
		assert_eq(setup.villagers.size(), rules.start_villagers, label)
		assert_eq(setup.animals.size(), MatchSetup.ANIMALS, label)
		var reach: float = MatchSetup.FAR + 3.0
		assert_gt(_count_near(setup, MatchSetup.GOLD_MINE, reach), 0, "%s gold" % label)
		assert_gt(_count_near(setup, MatchSetup.STONE_MINE, reach), 0, "%s stone" % label)
		assert_gte(_count_near(setup, MatchSetup.TREE, reach), MatchSetup.MIN_TREES, "%s trees" % label)
		var player: PlayerState = _world.get_player(PLAYER)
		assert_eq(player.population_used, rules.start_villagers)
		assert_eq(player.population_cap, setup.town_center.def.population)
		assert_eq(NavFixture.check_invariants(_world), "", label)


func test_town_centre_keeps_a_free_margin_for_workers() -> void:
	var setup: MatchSetup = _setup(MapRequest.Template.CONTINENTAL, 96, 5)
	var ring: Rect2i = setup.town_center.rect().grow(MatchSetup.MARGIN)
	for y: int in range(ring.position.y, ring.end.y):
		for x: int in range(ring.position.x, ring.end.x):
			var cell: Vector2i = Vector2i(x, y)
			if setup.town_center.rect().has_point(cell):
				continue
			assert_true(_world.map.is_walkable(cell), "%s walkable" % cell)
			assert_false(_world.map.is_occupied(cell), "%s free of objects" % cell)


func test_flat_map_gets_every_resource_placed() -> void:
	var setup: MatchSetup = _setup(MapRequest.Template.FLAT, 64, 9)
	assert_eq(setup.town_center.origin, Vector2i(30, 30), "centred on open ground")
	assert_eq(_count_near(setup, MatchSetup.GOLD_MINE, 20.0), 1)
	assert_eq(_count_near(setup, MatchSetup.STONE_MINE, 20.0), 1)
	assert_gte(_count_near(setup, MatchSetup.TREE, 20.0), MatchSetup.MIN_TREES)


func test_setup_is_deterministic() -> void:
	_setup(MapRequest.Template.CONTINENTAL, 96, 11)
	var first: String = _world.state_hash()
	_setup(MapRequest.Template.CONTINENTAL, 96, 11)
	assert_eq(_world.state_hash(), first)


func test_no_site_on_a_map_without_buildable_ground() -> void:
	var world_map: WorldMap = WorldMap.create_default(Vector2i(16, 16))
	for y: int in 16:
		for x: int in 16:
			world_map.set_terrain(Vector2i(x, y), &"terrain.water")
	var world: World = MatchSimulation.create(world_map, World.load_unit_defs()).world
	var setup: MatchSetup = MatchSetup.new(world, 1)
	assert_false(setup.set_up_player(PLAYER, Vector2i(8, 8)))
	assert_null(setup.town_center)
	assert_eq(world.entity_count(), 0)
