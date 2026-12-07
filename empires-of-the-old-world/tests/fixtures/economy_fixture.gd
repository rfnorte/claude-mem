class_name EconomyFixture
extends RefCounted
## Small deterministic economies for the F4 tests: an open grass map, players
## 1 and 2 with the starting stock of GameRules, and helpers to place buildings
## and sources, count resources and run the simulation.

const PLAYER: int = 1
const OTHER: int = 2
const VILLAGER: StringName = &"unit.villager"
const DEER: StringName = &"unit.deer"
const TREE: StringName = &"obstacle.tree"
const GOLD_MINE: StringName = &"obstacle.gold_mine"
const STONE_MINE: StringName = &"obstacle.stone_mine"
const TOWN_CENTER: StringName = &"building.town_center"
const HOUSE: StringName = &"building.house"
const FARM: StringName = &"building.farm"
const MILL: StringName = &"building.mill"
const LUMBER_CAMP: StringName = &"building.lumber_camp"


static func simulation(size: Vector2i = Vector2i(32, 32)) -> MatchSimulation:
	var sim: MatchSimulation = MatchSimulation.create(WorldMap.create_default(size), World.load_unit_defs())
	sim.add_player(PLAYER)
	sim.add_player(OTHER)
	return sim


static func building_def(sim: MatchSimulation, def_id: StringName) -> BuildingDef:
	return sim.world.map.obstacle_defs.get_by_id(def_id) as BuildingDef


## A building placed directly (setup, not a command); complete by default.
static func place(sim: MatchSimulation, def_id: StringName, origin: Vector2i, owner: int = PLAYER, complete: bool = true) -> Building:
	var building: Building = sim.world.add_building(building_def(sim, def_id), owner, origin, complete)
	PopulationSystem.recount(sim.world)
	return building


static func villagers(sim: MatchSimulation, cells: Array[Vector2i], owner: int = PLAYER) -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	var def: UnitDef = sim.world.unit_defs.get_by_id(VILLAGER) as UnitDef
	for cell: Vector2i in cells:
		ids.append(sim.world.add_unit(def, owner, cell).id)
	PopulationSystem.recount(sim.world)
	return ids


static func deer(sim: MatchSimulation, cell: Vector2i) -> int:
	var def: UnitDef = sim.world.unit_defs.get_by_id(DEER) as UnitDef
	return sim.world.add_unit(def, 0, cell).id


static func stock(sim: MatchSimulation, player: int = PLAYER) -> ResourceStock:
	return sim.world.get_player(player).stock


## Sets the stock of `player` to exactly `amounts` (other types 0).
static func set_stock(sim: MatchSimulation, amounts: Dictionary[StringName, int], player: int = PLAYER) -> void:
	var fresh: ResourceStock = ResourceStock.new()
	fresh.limit = sim.world.rules.stock_limit
	fresh.add_all(amounts)
	sim.world.get_player(player).stock = fresh


## Resources of one type that exist anywhere: stocks + loads + what is left in sources.
static func total_of(world: World, resource_type: StringName) -> int:
	var total: int = 0
	for player: PlayerState in world.players.values():
		total += player.stock.amount(resource_type)
	for entity: Entity in world.get_entities():
		if entity.work.carry_type == resource_type:
			total += entity.work.carry_amount
	for obstacle: MapObstacle in world.map.get_obstacles():
		if obstacle.def.resource_type == resource_type:
			total += world.resource_left(obstacle.id)
	return total


## Negative amounts anywhere (stock, loads, sources); "" when none.
static func negative_values(world: World) -> String:
	for player: PlayerState in world.players.values():
		for resource_type: StringName in ResourceStock.TYPES:
			if player.stock.amount(resource_type) < 0:
				return "player %d has %d %s" % [player.id, player.stock.amount(resource_type), resource_type]
	for entity: Entity in world.get_entities():
		if entity.work.carry_amount < 0 or entity.work.carry_amount > entity.def.carry_capacity:
			return "unit %d carries %d" % [entity.id, entity.work.carry_amount]
	for obstacle: MapObstacle in world.map.get_obstacles():
		if obstacle.def.is_resource() and world.resource_left(obstacle.id) < 0:
			return "source %d has %d" % [obstacle.id, world.resource_left(obstacle.id)]
	return ""


## Runs `ticks` ticks; returns the events of the whole run.
static func run(sim: MatchSimulation, ticks: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for _i: int in ticks:
		sim.step()
		events.append_array(sim.world.drain_events())
	return events


## JSON round trip (as a save file would do it).
static func json(data: Dictionary) -> Dictionary:
	return json_text(JSON.stringify(data))


## Parses JSON text as a save file would be read (numbers come back as floats).
static func json_text(text: String) -> Dictionary:
	var parsed: Dictionary = JSON.parse_string(text)
	return parsed


static func events_of(events: Array[Dictionary], type: StringName) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for event: Dictionary in events:
		if StringName(str(event.get("type", ""))) == type:
			found.append(event)
	return found


## Reason of the last rejected command in `events`, or "".
static func last_rejection(events: Array[Dictionary]) -> String:
	var rejected: Array[Dictionary] = events_of(events, &"command_rejected")
	if rejected.is_empty():
		return ""
	var last: Dictionary = rejected.back()
	return str(last.get("reason", ""))
