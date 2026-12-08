extends GutTest
## MissionStart (F9, CAMPAIGN.md §3): the mission's map, sides (civilization,
## age, exact stock, AI) and placements (tagged) are set up before the first
## tick, with the MissionRunner as the last system; bad data is reported.

const F = preload("res://tests/fixtures/mission_fixture.gd")


func _placement(def_id: StringName, side: int, cell: Vector2i, count: int = 1, tag: StringName = &"") -> MissionPlacementDef:
	var def: MissionPlacementDef = MissionPlacementDef.new()
	def.def_id = def_id
	def.owner = side
	def.cell = cell
	def.count = count
	def.tag = tag
	return def


func _mission() -> MissionDef:
	var mission: MissionDef = F.mission()
	mission.players[0].age = 2
	mission.players[0].food = 300
	mission.players[0].gold = 50
	mission.players[1].ai = MissionPlayerDef.AI_FOLLOW
	mission.placements = [
		_placement(&"building.town_center", F.PLAYER, Vector2i(3, 3), 1, &"capital"),
		_placement(&"unit.villager", F.PLAYER, Vector2i(9, 4), 3, &"workers"),
		_placement(&"building.town_center", F.ENEMY, Vector2i(22, 22)),
		_placement(&"unit.militia", F.ENEMY, Vector2i(18, 18), 2, &"raiders"),
	]
	return mission


func test_sides_get_civilization_age_and_exact_stock() -> void:
	var start: MissionStart = MissionStart.begin(_mission(), 1, World.load_unit_defs())
	assert_eq(start.problems, PackedStringArray())
	var world: World = start.simulation.world
	var player: PlayerState = world.get_player(F.PLAYER)
	assert_eq(player.civ, &"civ.byzantine")
	assert_eq(player.age, 2)
	assert_eq(player.stock.amount(&"food"), 300)
	assert_eq(player.stock.amount(&"wood"), 0)
	assert_eq(player.stock.amount(&"gold"), 50)
	assert_eq(world.get_player(F.ENEMY).age, PlayerState.LAST_AGE)
	var ages: int = 0
	for index: int in world.tech_defs.size():
		var age: AgeDef = world.tech_defs.get_at(index) as AgeDef
		if age != null and player.researched.has(age.id):
			assert_true(age.age_reached <= 2, "%s fits the age" % age.id)
			ages += 1
	assert_eq(ages, 1, "the age of the mission is researched, not later ones")


func test_placements_are_tagged_and_counted() -> void:
	var start: MissionStart = MissionStart.begin(_mission(), 1, World.load_unit_defs())
	var world: World = start.simulation.world
	assert_eq(world.tags.units(world, &"workers").size(), 3)
	assert_eq(world.tags.units(world, &"raiders").size(), 2)
	assert_eq(world.tags.buildings(world, &"capital").size(), 1)
	assert_eq(world.tags.buildings(world, &"capital")[0].owner, F.PLAYER)
	assert_true(world.get_player(F.PLAYER).population_used > 0, "population recounted")
	assert_eq(start.focus_cell, Vector2i(5, 5), "camera starts on the start area")


func test_follow_ai_uses_the_mission_difficulty() -> void:
	var start: MissionStart = MissionStart.begin(_mission(), 2, World.load_unit_defs())
	assert_eq(start.simulation.ais.size(), 1)
	assert_eq(start.simulation.ais[0].player_id, F.ENEMY)
	assert_eq(start.simulation.ais[0].difficulty, &"hard")
	assert_not_null(start.simulation.mission)
	assert_eq(start.simulation.mission.difficulty, 2)
	var last: SimSystem = start.simulation.world.systems[start.simulation.world.systems.size() - 1]
	assert_true(last == start.simulation.mission, "the mission is the last step")


func test_bad_data_is_reported_not_fatal() -> void:
	var mission: MissionDef = _mission()
	mission.players[1].civ = &"civ.unknown"
	mission.placements.append(_placement(&"building.town_center", F.PLAYER, Vector2i(30, 30)))
	var start: MissionStart = MissionStart.begin(mission, 1, World.load_unit_defs())
	assert_not_null(start.simulation)
	assert_eq(start.problems.size(), 2, str(start.problems))


func test_mission_runs_and_round_trips() -> void:
	var mission: MissionDef = _mission()
	var start: MissionStart = MissionStart.begin(mission, 1, World.load_unit_defs())
	start.simulation.step(40)
	var data: Dictionary = JSON.parse_string(JSON.stringify(start.simulation.to_dict()))
	var restored: MatchSimulation = MatchSimulation.from_dict(data, DefCatalog.load_directory(WorldMap.TERRAIN_DIR),
		WorldMap.load_object_defs(), World.load_unit_defs(), mission)
	assert_not_null(restored)
	assert_eq(restored.world.tags.to_dict(), start.simulation.world.tags.to_dict())
	assert_eq(restored.mission.state.to_dict(), start.simulation.mission.state.to_dict())


func test_a_finished_mission_releases_its_world() -> void:  # regression: runner <-> world reference cycle
	var start: MissionStart = MissionStart.begin(_mission(), 1, World.load_unit_defs())
	start.simulation.step(10)
	var world_ref: WeakRef = weakref(start.simulation.world)
	assert_not_null(start.simulation.mission.world)
	start = null
	var freed: bool = world_ref.get_ref() == null
	assert_true(freed, "the world is freed with its simulation")
