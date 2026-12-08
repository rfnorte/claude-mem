class_name MissionStart
extends RefCounted
## How a campaign mission begins (F9, CAMPAIGN.md §3): the hand-drawn map, the
## sides of the mission (civilization, age, stock, AI), what stands on the map
## at the start (tagged when the mission names it) and the MissionRunner as
## tick step 11. Setup, not Commands: runs once before the first tick, like
## MatchStart for free battles. Problems in the data are collected, never fatal:
## the validator and the mission tests keep them at zero.

## Seed offset of the AI players of a mission (one per side, reproducible).
const AI_SEED: int = 4001

var simulation: MatchSimulation = null
var problems: PackedStringArray = []
## Cell the camera starts on (the mission's start area).
var focus_cell: Vector2i = Vector2i.ZERO


## `difficulty`: 0 easy, 1 normal, 2 hard. Null simulation when the map cannot be built.
static func begin(mission: MissionDef, difficulty: int, unit_defs: DefCatalog) -> MissionStart:
	var start: MissionStart = MissionStart.new()
	var builder: MissionMapBuilder = MissionMapBuilder.new()
	var world_map: WorldMap = builder.build(mission.map, DefCatalog.load_directory(WorldMap.TERRAIN_DIR),
		WorldMap.load_object_defs())
	start.problems.append_array(builder.problems)
	if world_map == null:
		return start
	start.simulation = MatchSimulation.create(world_map, unit_defs)
	for player: MissionPlayerDef in mission.players:
		start._set_up_player(player)
	for placement: MissionPlacementDef in mission.placements:
		start._place(placement)
	PopulationSystem.recount(start.simulation.world)
	start._add_ais(mission, difficulty)
	start.simulation.set_mission(MissionRunner.new(mission, difficulty, start.simulation.submit))
	var area: MissionAreaDef = mission.get_area(mission.start_area)
	start.focus_cell = area.centre_cell() if area != null else world_map.get_size() / 2
	return start


func _set_up_player(def: MissionPlayerDef) -> void:
	var world: World = simulation.world
	var player: PlayerState = simulation.add_player(def.id)
	var amounts: Dictionary[StringName, int] = {&"food": def.food, &"wood": def.wood, &"stone": def.stone, &"gold": def.gold}
	player.stock.spend(_current(player.stock))
	player.stock.add_all(amounts)
	player.civ = def.civ if world.civ_defs.has_id(def.civ) else &""
	if player.civ != def.civ:
		problems.append("player %d: unknown civilization %s" % [def.id, def.civ])
	player.age = clampi(def.age, PlayerState.FIRST_AGE, PlayerState.LAST_AGE)
	for index: int in world.tech_defs.size():
		var age: AgeDef = world.tech_defs.get_at(index) as AgeDef
		if age != null and age.age_reached <= player.age and not player.researched.has(age.id):
			player.researched.append(age.id)
	world.refresh_player(def.id)


func _place(placement: MissionPlacementDef) -> void:
	var world: World = simulation.world
	var unit_def: UnitDef = world.unit_defs.get_by_id(placement.def_id) as UnitDef
	if unit_def != null:
		var units: Array[Entity] = UnitFactory.spawn_group(world, unit_def, placement.owner, placement.cell, placement.count)
		if units.size() < placement.count:
			problems.append("%s at %s: %d of %d placed" % [placement.def_id, placement.cell, units.size(), placement.count])
		for entity: Entity in units:
			if not placement.tag.is_empty():
				world.tags.tag_unit(placement.tag, entity.id)
		return
	var building_def: BuildingDef = world.map.obstacle_defs.get_by_id(placement.def_id) as BuildingDef
	var building: Building = world.add_building(building_def, placement.owner, placement.cell, placement.complete) \
		if building_def != null else null
	if building == null:
		problems.append("%s does not fit at %s" % [placement.def_id, placement.cell])
	elif not placement.tag.is_empty():
		world.tags.tag_building(placement.tag, building.id)


func _add_ais(mission: MissionDef, difficulty: int) -> void:
	for player: MissionPlayerDef in mission.players:
		if player.ai == MissionPlayerDef.AI_NONE:
			continue
		var level: StringName = player.ai
		if level == MissionPlayerDef.AI_FOLLOW:
			level = StringName(MissionRunner.DIFFICULTIES[difficulty])
		if simulation.add_ai(player.id, level, AI_SEED + player.id) == null:
			problems.append("player %d: unknown AI %s" % [player.id, level])


static func _current(stock: ResourceStock) -> Dictionary[StringName, int]:
	var amounts: Dictionary[StringName, int] = {}
	for resource_type: StringName in ResourceStock.TYPES:
		amounts[resource_type] = stock.amount(resource_type)
	return amounts
