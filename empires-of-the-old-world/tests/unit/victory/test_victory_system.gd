extends GutTest
## VictorySystem (F7): a player with no unit and no relevant building is
## defeated; the last one standing wins. Derived from the world (no saved state).

var _sim: MatchSimulation
var _start: MatchStart


func before_each() -> void:
	var request: MapRequest = MapRequest.new(MapRequest.Template.FLAT, Vector2i(64, 64), 2)
	_sim = MatchSimulation.create(MapGenerator.new().generate(request), World.load_unit_defs())
	_start = MatchStart.two_players(_sim, 1, 2, 2)
	assert_not_null(_start)


func _wipe(player_id: int, keep_farms: bool) -> void:
	for entity: Entity in _sim.world.get_entities().duplicate():
		if entity.owner == player_id:
			_sim.world.remove_entity(entity.id)
	for building: Building in _sim.world.get_buildings().duplicate():
		if building.owner == player_id and not (keep_farms and building.def.id == &"building.farm"):
			_sim.world.remove_building(building.id)


func test_nobody_is_defeated_while_both_hold_assets() -> void:
	_sim.step(VictorySystem.CHECK_INTERVAL * 3)
	assert_false(_sim.victory.has_ended())
	assert_false(_sim.victory.is_defeated(1))
	assert_false(_sim.victory.is_defeated(2))


func test_losing_everything_defeats_and_ends_the_match() -> void:
	_sim.step(VictorySystem.CHECK_INTERVAL)
	_sim.world.drain_events()
	_wipe(2, false)
	_sim.step(VictorySystem.CHECK_INTERVAL)
	assert_true(_sim.victory.is_defeated(2))
	assert_true(_sim.victory.has_ended())
	var ended: Array[Dictionary] = []
	for event: Dictionary in _sim.world.drain_events():
		if event.get("type", &"") == &"match_ended":
			ended.append(event)
	assert_eq(ended.size(), 1)
	if not ended.is_empty():
		var winner: int = ended[0].get("winner", -1)
		assert_eq(winner, 1)


func test_resource_buildings_and_empty_foundations_do_not_count() -> void:
	var farm: BuildingDef = _sim.world.building_def_for(2, &"building.farm")
	var house: BuildingDef = _sim.world.building_def_for(2, &"building.house")
	var origin: Vector2i = _start.cells[1] + Vector2i(6, 6)
	var foundation: Building = _sim.world.add_building(house, 2, origin, false)
	assert_false(VictorySystem.is_relevant(foundation), "a foundation nobody worked on")
	foundation.progress = 0.1
	assert_true(VictorySystem.is_relevant(foundation))
	var field: Building = _sim.world.add_building(farm, 2, origin + Vector2i(0, 4), true)
	assert_false(VictorySystem.is_relevant(field), "a farm is a resource")
	_sim.world.remove_building(foundation.id)
	_sim.step(VictorySystem.CHECK_INTERVAL)
	_wipe(2, true)
	_sim.step(VictorySystem.CHECK_INTERVAL)
	assert_true(_sim.victory.is_defeated(2), "farms alone do not keep a player alive")
