extends GutTest
## AIBasePlanner (AI.md §5): places buildings around the town centre on valid
## ground, never on top of each other and leaving a walkable corridor.

const AI_ID: int = 1

var _sim: MatchSimulation
var _start: MatchStart


func before_each() -> void:
	var request: MapRequest = MapRequest.new(MapRequest.Template.CONTINENTAL, Vector2i(96, 96), 3)
	_sim = MatchSimulation.create(MapGenerator.new().generate(request), World.load_unit_defs())
	_start = MatchStart.two_players(_sim, AI_ID, 2, 3)
	assert_not_null(_start)


func test_successive_placements_are_valid_and_never_overlap() -> void:
	var anchor: Vector2i = _start.cells[0]
	var planned: Array[Rect2i] = []
	for def_id: StringName in [&"building.house", &"building.house", &"building.barracks", &"building.lumber_camp",
			&"building.house", &"building.barracks", &"building.farm", &"building.farm"]:
		var origin: Vector2i = AIBasePlanner.find_origin(_sim.world, AI_ID, def_id, anchor, 3, 14, planned)
		assert_ne(origin, Locomotion.NO_CELL, "room for %s" % def_id)
		var def: BuildingDef = _sim.world.building_def_for(AI_ID, def_id)
		assert_eq(PlacementRules.check(_sim.world, AI_ID, def, origin), PlacementRules.OK, String(def_id))
		var area: Rect2i = Rect2i(origin, def.footprint)
		for other: Rect2i in planned:
			assert_false(area.intersects(other), "%s overlaps a planned building" % def_id)
		planned.append(area)
		_sim.world.add_building(def, AI_ID, origin, true)


func test_no_site_when_the_ring_is_too_small() -> void:
	var origin: Vector2i = AIBasePlanner.find_origin(_sim.world, AI_ID, &"building.barracks", _start.cells[0], 0, 0)
	assert_eq(origin, Locomotion.NO_CELL, "the town centre itself is in the way")
	assert_eq(AIBasePlanner.find_origin(_sim.world, AI_ID, &"building.unknown", _start.cells[0], 3, 10), Locomotion.NO_CELL)
