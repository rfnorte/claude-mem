extends GutTest
## AIKnowledge (AI.md §2): what the AI knows comes from its own sight only;
## remembered buildings, exploration, threats, the hunt and the round trip.

const AI_ID: int = 1
const ENEMY_ID: int = 2
const RADIUS: float = 14.0

var _sim: MatchSimulation
var _start: MatchStart
var _knowledge: AIKnowledge


func before_each() -> void:
	var request: MapRequest = MapRequest.new(MapRequest.Template.FLAT, Vector2i(96, 96), 5)
	_sim = MatchSimulation.create(MapGenerator.new().generate(request), World.load_unit_defs())
	_start = MatchStart.two_players(_sim, AI_ID, ENEMY_ID, 5)
	assert_not_null(_start, "two starts on a flat map")
	_knowledge = AIKnowledge.new(AI_ID, _sim.world.map.get_size())


func _unit(owner_id: int, def_id: StringName, cell: Vector2i) -> Entity:
	return _sim.world.add_unit(_sim.world.unit_defs.get_by_id(def_id) as UnitDef, owner_id, cell)


func test_only_what_the_ai_sees_is_known() -> void:
	_knowledge.refresh(_sim.world, RADIUS)
	var home: Vector2i = _start.cells[0]
	var enemy_home: Vector2i = _start.cells[1]
	assert_true(_knowledge.is_explored(home))
	assert_false(_knowledge.is_explored(enemy_home), "the enemy base starts in the fog")
	assert_true(_knowledge.known_buildings.is_empty(), "no batota: the enemy town centre is unknown")
	assert_true(_knowledge.visible_enemies.is_empty())
	assert_gt(_knowledge.explored_share(), 0.0)
	assert_lt(_knowledge.explored_share(), 0.5)


func test_armed_enemies_near_the_base_are_threats() -> void:
	var raider: Entity = _unit(ENEMY_ID, &"unit.militia", _start.cells[0] + Vector2i(4, 0))
	var far: Entity = _unit(ENEMY_ID, &"unit.militia", _start.cells[1] + Vector2i(4, 0))
	_knowledge.refresh(_sim.world, RADIUS)
	assert_true(raider.id in _knowledge.visible_enemies)
	assert_false(far.id in _knowledge.visible_enemies, "out of sight")
	assert_eq(_knowledge.threats, PackedInt32Array([raider.id]))
	assert_gt(_knowledge.threat_strength, 0.0)
	assert_eq(_knowledge.last_enemy_cell, Vector2i(raider.position.floor()))
	var militia: float = _knowledge.enemy_mix.get(&"unit.militia", 0.0)
	assert_eq(militia, 1.0)


func test_seen_buildings_are_remembered_until_seen_gone() -> void:
	var enemy_tc: Building = _start.setups[1].town_center
	var scout: Entity = _unit(AI_ID, &"unit.scout", Vector2i(enemy_tc.centre()) + Vector2i(0, 5))
	_knowledge.refresh(_sim.world, RADIUS)
	assert_true(_knowledge.known_buildings.has(enemy_tc.id))
	_sim.world.remove_entity(scout.id)
	_knowledge.refresh(_sim.world, RADIUS)
	assert_true(_knowledge.known_buildings.has(enemy_tc.id), "remembered out of sight")
	_sim.world.remove_building(enemy_tc.id)
	_knowledge.refresh(_sim.world, RADIUS)
	assert_true(_knowledge.known_buildings.has(enemy_tc.id), "its loss is not seen either")
	_unit(AI_ID, &"unit.scout", enemy_tc.origin + Vector2i(0, 5))
	_knowledge.refresh(_sim.world, RADIUS)
	assert_false(_knowledge.known_buildings.has(enemy_tc.id), "seen gone: forgotten")
	assert_eq(_knowledge.nearest_known_building(Vector2.ZERO), 0)


func test_resource_sites_come_from_explored_sectors_only() -> void:
	_knowledge.refresh(_sim.world, RADIUS)
	var total: int = 0
	for resource_type: StringName in _knowledge.resource_sites:
		for site_id: int in _knowledge.resource_sites[resource_type]:
			var obstacle: MapObstacle = _sim.world.map.get_obstacle(site_id)
			assert_true(_knowledge.is_explored(obstacle.origin), "site %d" % site_id)
			total += 1
	assert_gt(total, 0, "the start's resources in sight are catalogued")


func test_hunt_goes_to_the_sector_out_of_sight_for_longest() -> void:
	_knowledge.refresh(_sim.world, RADIUS)
	var stalest: Vector2i = _knowledge.stalest_sector(_start.cells[0])
	assert_ne(stalest, Locomotion.NO_CELL)
	assert_false(_knowledge.sees(Vector2(stalest), 0.0), "never a sector in sight")
	var unexplored: Vector2i = _knowledge.nearest_unexplored(_start.cells[0])
	assert_false(_knowledge.is_explored(unexplored))


func test_round_trip_keeps_memory() -> void:
	_unit(ENEMY_ID, &"unit.militia", _start.cells[0] + Vector2i(4, 0))
	_unit(AI_ID, &"unit.scout", Vector2i(_start.setups[1].town_center.centre()) + Vector2i(0, 5))
	_sim.world.tick_count = 77
	_knowledge.refresh(_sim.world, RADIUS)
	var data: Dictionary = _knowledge.to_dict()
	var restored: AIKnowledge = AIKnowledge.new(AI_ID, _sim.world.map.get_size())
	restored.load_dict(data)
	assert_eq(restored.to_dict(), data)
	assert_eq(restored.known_buildings, _knowledge.known_buildings)
	assert_eq(restored.last_enemy_cell, _knowledge.last_enemy_cell)
	assert_eq(restored.stalest_sector(Vector2i.ZERO), _knowledge.stalest_sector(Vector2i.ZERO))
	var legacy: AIKnowledge = AIKnowledge.new(AI_ID, _sim.world.map.get_size())
	legacy.load_dict({})
	assert_eq(legacy.last_enemy_cell, Locomotion.NO_CELL, "data without the hunt fields loads")


## Regression (F10): the resource catalogue was rebuilt in sector order on load,
## so a loaded AI picked other sources among equals and found forgotten sites again.
func test_round_trip_keeps_the_resource_catalogue_order_and_forgotten_sites() -> void:
	_knowledge.refresh(_sim.world, RADIUS)
	var wood: PackedInt32Array = _knowledge.resource_sites.get(&"wood", PackedInt32Array())
	assert_gt(wood.size(), 2, "wood found around the base")
	var forgotten: int = wood[0]
	_knowledge.forget_site(&"wood", forgotten)
	var reordered: PackedInt32Array = _knowledge.resource_sites[&"wood"]
	reordered.reverse()  # any order other than the sector order a rebuild would give
	_knowledge.resource_sites[&"wood"] = reordered
	var restored: AIKnowledge = AIKnowledge.new(AI_ID, _sim.world.map.get_size())
	restored.load_dict(_knowledge.to_dict())
	restored.refresh(_sim.world, RADIUS)
	assert_eq(restored.resource_sites[&"wood"], reordered, "same order after loading")
	assert_false(restored.resource_sites[&"wood"].has(forgotten), "a forgotten site stays forgotten")
