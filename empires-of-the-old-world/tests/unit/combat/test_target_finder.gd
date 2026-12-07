extends GutTest
## SpatialIndex and TargetFinder: reach rules, enemy filter, nearest-target
## queries equal to a brute-force scan, building distances.

var _sim: MatchSimulation


func before_each() -> void:
	_sim = CombatFixture.simulation(Vector2i(40, 40))


func test_melee_reach_covers_the_eight_neighbours_only() -> void:
	var militia: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(10, 10))
	var diagonal: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 2, Vector2i(11, 11))
	var far: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 2, Vector2i(12, 10))
	assert_true(TargetFinder.can_reach_unit(militia, diagonal))
	assert_false(TargetFinder.can_reach_unit(militia, far), "two cells away")


func test_ranged_reach_and_building_distance() -> void:
	var archer: Entity = CombatFixture.unit(_sim, CombatFixture.ARCHER, 1, Vector2i(10, 10))
	var in_range: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 2, Vector2i(14, 10))
	var out_of_range: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 2, Vector2i(15, 10))
	assert_true(TargetFinder.can_reach_unit(archer, in_range), "4 cells")
	assert_false(TargetFinder.can_reach_unit(archer, out_of_range), "5 cells")
	var barracks: Building = CombatFixture.building(_sim, CombatFixture.BARRACKS, 2, Vector2i(20, 20))
	assert_almost_eq(TargetFinder.distance_to_building(Vector2(19.5, 21.5), barracks), 0.5, 0.0001, "west side")
	assert_almost_eq(TargetFinder.distance_to_building(Vector2(21.5, 21.5), barracks), 0.0, 0.0001, "inside")
	var militia: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(19, 19))
	assert_true(TargetFinder.can_reach_building(militia, barracks), "diagonal corner")


func test_enemies_exclude_own_units_and_wild_animals() -> void:
	assert_true(TargetFinder.is_enemy(1, 2))
	assert_false(TargetFinder.is_enemy(1, 1))
	assert_false(TargetFinder.is_enemy(1, 0), "animals are not attacked automatically")


func test_nearest_enemy_matches_a_brute_force_scan() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in 120:
		var cell: Vector2i = Vector2i(rng.randi_range(0, 39), rng.randi_range(0, 39))
		if _sim.world.occupancy.is_free(cell):
			CombatFixture.unit(_sim, CombatFixture.MILITIA, 1 + i % 3, cell)
	var index: SpatialIndex = SpatialIndex.new(_sim.world.map.get_size())
	index.rebuild(_sim.world.get_entities())
	for entity: Entity in _sim.world.get_entities():
		var expected: Entity = _brute_force(entity, 6.0)
		var found: Entity = TargetFinder.nearest_enemy_unit(index, entity, 6.0)
		assert_eq(found.id if found != null else 0, expected.id if expected != null else 0, "unit %d" % entity.id)


func test_nearest_enemy_building_within_sight() -> void:
	var scout: Entity = CombatFixture.unit(_sim, CombatFixture.SCOUT, 1, Vector2i(5, 5))
	CombatFixture.building(_sim, CombatFixture.HOUSE, 1, Vector2i(7, 5))
	var enemy_house: Building = CombatFixture.building(_sim, CombatFixture.HOUSE, 2, Vector2i(5, 9))
	CombatFixture.building(_sim, CombatFixture.HOUSE, 2, Vector2i(30, 30))
	assert_eq(TargetFinder.nearest_enemy_building(_sim.world, scout, 8.0), enemy_house)
	assert_null(TargetFinder.nearest_enemy_building(_sim.world, scout, 2.0), "out of sight")


func _brute_force(entity: Entity, radius: float) -> Entity:
	var best: Entity = null
	for other: Entity in _sim.world.get_entities():
		if not TargetFinder.is_enemy(entity.owner, other.owner):
			continue
		var distance: float = entity.position.distance_squared_to(other.position)
		if distance > radius * radius:
			continue
		if best == null or distance < entity.position.distance_squared_to(best.position):
			best = other
	return best
