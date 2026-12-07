class_name World
extends RefCounted
## Root of the simulation state of a match (TECHNICAL_ARCHITECTURE §7): the map,
## the entities in id order, the dynamic cell reservations, the players'
## economies, the buildings and the resources left in each source, and the
## systems run by tick(). Pure: no nodes, no autoloads, no global RNG, no wall-clock time
## in state. Views read it; only Commands (through systems) change it.

signal entity_added(entity: Entity)
signal entity_removed(entity: Entity)
## A building was placed, changed stage or completed (views refresh it).
signal building_changed(building: Building)

## v2 (F4): players, buildings, resources left and unit work orders.
## v3 (F5): unit hit points and combat orders, building damage and production
## queues, projectiles in flight. v1 and v2 still load (missing parts get defaults).
const SAVE_VERSION: int = 3
const UNIT_DIR: String = "res://data/units"
const RULES_PATH: String = "res://data/balance/game_rules.tres"

var map: WorldMap
var unit_defs: DefCatalog
var rules: GameRules
var players: Dictionary[int, PlayerState] = {}
var occupancy: UnitOccupancy
var regions: RegionMap
var projectiles: ProjectileList = ProjectileList.new()
var tick_count: int = 0
## Run in order by tick(); assembled by the app (MatchSimulation).
var systems: Array[SimSystem] = []
## Counters for diagnostics (not part of the saved state).
var stats: Dictionary[StringName, float] = {}

var _entities: Dictionary[int, Entity] = {}
## Same entities as _entities, ascending id (ids only grow, so append keeps the order).
var _ordered: Array[Entity] = []
var _next_entity_id: int = 1
var _events: Array[Dictionary] = []
var _buildings: Dictionary[int, Building] = {}
## Same buildings as _buildings, ascending id (queried every tick: kept, not rebuilt).
var _ordered_buildings: Array[Building] = []
## Remaining amount of each resource source that has been harvested (others hold their def amount).
var _resource_left: Dictionary[int, int] = {}


func _init(world_map: WorldMap, unit_catalog: DefCatalog, match_rules: GameRules = null) -> void:
	map = world_map
	unit_defs = unit_catalog
	rules = match_rules if match_rules != null else load_rules()
	occupancy = UnitOccupancy.new(map.get_size())
	regions = RegionMap.new(map)


static func load_unit_defs() -> DefCatalog:
	return DefCatalog.load_directory(UNIT_DIR)


static func load_rules() -> GameRules:
	return load(RULES_PATH) as GameRules


## Runs one fixed tick: snapshots positions for interpolation, then every system.
func tick() -> void:
	tick_count += 1
	for entity: Entity in _ordered:
		entity.previous_position = entity.position
	for system: SimSystem in systems:
		system.tick(self)


# --- Entities --------------------------------------------------------------------------

## Adds a unit standing on `cell` and claims the cell. The caller (UnitFactory)
## checks that the cell is walkable and free.
func add_unit(def: UnitDef, owner: int, cell: Vector2i) -> Entity:
	var entity: Entity = Entity.new(_next_entity_id, def, owner, cell)
	_next_entity_id += 1
	_register(entity)
	occupancy.set_occupant(cell, entity.id)
	return entity


func remove_entity(entity_id: int) -> bool:
	var entity: Entity = _entities.get(entity_id)
	if entity == null:
		return false
	var loco: Locomotion = entity.locomotion
	occupancy.release_occupant(entity.get_cell(), entity_id)
	if loco.stepping:
		occupancy.release_occupant(loco.step_from, entity_id)
		occupancy.release_occupant(loco.step_to, entity_id)
	occupancy.release_destination(loco.destination, entity_id)
	_entities.erase(entity_id)
	_ordered.erase(entity)
	entity_removed.emit(entity)
	return true


func get_entity(entity_id: int) -> Entity:
	return _entities.get(entity_id)


func has_entity(entity_id: int) -> bool:
	return _entities.has(entity_id)


## Entities in ascending id order. Read-only view: do not modify the array.
func get_entities() -> Array[Entity]:
	return _ordered


func entity_count() -> int:
	return _ordered.size()


## Existing, distinct units of `player` among `unit_ids`, in ascending id order.
func owned_units(player: int, unit_ids: PackedInt32Array) -> Array[Entity]:
	var units: Array[Entity] = []
	var sorted_ids: PackedInt32Array = unit_ids.duplicate()
	sorted_ids.sort()
	var last_id: int = 0
	for unit_id: int in sorted_ids:
		var entity: Entity = _entities.get(unit_id)
		if unit_id != last_id and entity != null and entity.owner == player:
			units.append(entity)
		last_id = unit_id
	return units


# --- Players ---------------------------------------------------------------------------

## Adds a player with the starting resources of the rules (or returns the existing one).
func add_player(player_id: int) -> PlayerState:
	if players.has(player_id):
		return players[player_id]
	var player: PlayerState = PlayerState.new(player_id)
	player.stock.limit = rules.stock_limit
	player.stock.add_all(rules.starting_resources)
	players[player_id] = player
	return player


func get_player(player_id: int) -> PlayerState:
	return players.get(player_id)


# --- Buildings -------------------------------------------------------------------------

## Places a building's map object and its state; null when the map refuses the footprint.
func add_building(def: BuildingDef, owner: int, origin: Vector2i, complete: bool = false) -> Building:
	var building_id: int = map.place_obstacle(def.id, origin)
	if building_id == 0:
		return null
	var building: Building = Building.new(building_id, def, owner, origin)
	building.complete = complete
	building.progress = 1.0 if complete else 0.0
	_store_building(building)
	building_changed.emit(building)
	return building


func remove_building(building_id: int) -> bool:
	if not _buildings.has(building_id):
		return false
	_ordered_buildings.erase(_buildings[building_id])
	_buildings.erase(building_id)
	_resource_left.erase(building_id)
	map.remove_obstacle(building_id)
	return true


func get_building(building_id: int) -> Building:
	return _buildings.get(building_id)


## Buildings in ascending id order. The array is the world's own: read it, do
## not modify it, and do not add or remove buildings while iterating it.
func get_buildings() -> Array[Building]:
	return _ordered_buildings


func _store_building(building: Building) -> void:
	_buildings[building.id] = building
	var at: int = _ordered_buildings.size()
	while at > 0 and _ordered_buildings[at - 1].id > building.id:
		at -= 1  # ids normally grow, so this is O(1); loading may arrive in any order
	_ordered_buildings.insert(at, building)


func notify_building_changed(building: Building) -> void:
	building_changed.emit(building)


# --- Resources -------------------------------------------------------------------------

## Amount still available in the resource source `obstacle_id` (0 when it is not one).
func resource_left(obstacle_id: int) -> int:
	var obstacle: MapObstacle = map.get_obstacle(obstacle_id)
	if obstacle == null or not obstacle.def.is_resource():
		return 0
	return _resource_left.get(obstacle_id, obstacle.def.resource_amount)


## Removes up to `amount` from a source and returns what was taken. A source
## that reaches 0 disappears from the map (event resource_depleted).
func take_resource(obstacle_id: int, amount: int) -> int:
	var left: int = resource_left(obstacle_id)
	var taken: int = mini(left, maxi(amount, 0))
	if taken <= 0:
		return 0
	left -= taken
	if left > 0:
		_resource_left[obstacle_id] = left
		return taken
	var obstacle: MapObstacle = map.get_obstacle(obstacle_id)
	push_event(&"resource_depleted", {"object": obstacle_id, "def": String(obstacle.def.id),
		"cell": [obstacle.origin.x, obstacle.origin.y]})
	_resource_left.erase(obstacle_id)
	if not remove_building(obstacle_id):
		map.remove_obstacle(obstacle_id)
	return taken


# --- Events ----------------------------------------------------------------------------

## Queues a simulation event (flushed by the app at the end of the frame).
func push_event(type: StringName, data: Dictionary = {}) -> void:
	var event: Dictionary = data.duplicate()
	event["type"] = type
	event["tick"] = tick_count
	_events.append(event)


func drain_events() -> Array[Dictionary]:
	var drained: Array[Dictionary] = _events
	_events = []
	return drained


func add_stat(key: StringName, amount: float = 1.0) -> void:
	stats[key] = stats.get(key, 0.0) + amount


# --- Persistence -----------------------------------------------------------------------

func to_dict() -> Dictionary:
	var entity_list: Array[Dictionary] = []
	for entity: Entity in _ordered:
		entity_list.append(entity.to_dict())
	var data: Dictionary = {
		"version": SAVE_VERSION, "tick": tick_count, "next_entity_id": _next_entity_id,
		"map": map.to_dict(), "entities": entity_list,
	}
	data.merge(_economy_dict())
	data["projectiles"] = projectiles.to_dict()
	return data


## Rebuilds a world saved with to_dict(); reservations are derived from the
## entities. Systems are not saved (the app re-assembles them). Null when invalid.
static func from_dict(data: Dictionary, terrains: DefCatalog, obstacles: DefCatalog, unit_catalog: DefCatalog) -> World:
	var version: int = data.get("version", 0)
	var map_data: Dictionary = data.get("map", {})
	var world_map: WorldMap = WorldMap.from_dict(map_data, terrains, obstacles)
	if version < 1 or version > SAVE_VERSION or world_map == null:
		return null
	var world: World = World.new(world_map, unit_catalog)
	world.tick_count = data.get("tick", 0)
	for entry: Variant in data.get("entities", []):
		var entity_data: Dictionary = entry
		var entity: Entity = Entity.from_dict(entity_data, unit_catalog)
		if entity == null or world.has_entity(entity.id):
			return null
		world._register(entity)
	world._ordered.sort_custom(func(a: Entity, b: Entity) -> bool: return a.id < b.id)
	var next_id: int = data.get("next_entity_id", 1)
	world._next_entity_id = maxi(next_id, world._next_entity_id)
	var projectile_data: Dictionary = data.get("projectiles", {})
	if not world._load_economy(data) or not world.projectiles.load_dict(projectile_data, unit_catalog):
		return null
	world.rebuild_occupancy()
	return world


## Recomputes the cell reservations from the entities' movement state. Claimed
## cells (current cell or step target) win over a from-cell still held before
## the midpoint, which matters for two units swapping places.
func rebuild_occupancy() -> void:
	occupancy.clear()
	for entity: Entity in _ordered:
		var loco: Locomotion = entity.locomotion
		occupancy.set_occupant(loco.step_to if loco.stepping else entity.get_cell(), entity.id)
		if loco.is_active() and loco.destination != Locomotion.NO_CELL:
			occupancy.set_destination(loco.destination, entity.id)
	for entity: Entity in _ordered:
		var loco: Locomotion = entity.locomotion
		if not loco.stepping or not occupancy.is_free(loco.step_from):
			continue
		var step_length: float = Entity.cell_centre(loco.step_from).distance_to(Entity.cell_centre(loco.step_to))
		if entity.position.distance_to(Entity.cell_centre(loco.step_to)) > step_length * 0.5:
			occupancy.set_occupant(loco.step_from, entity.id)


## Content hash of the whole simulation state (determinism checks).
func state_hash() -> String:
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(map.state_hash().to_utf8_buffer())
	var entity_list: Array[Dictionary] = []
	for entity: Entity in _ordered:
		entity_list.append(entity.to_dict())
	context.update(JSON.stringify([tick_count, _next_entity_id, entity_list, _economy_dict(),
		projectiles.to_dict()]).to_utf8_buffer())
	return context.finish().hex_encode()


## Players, buildings and harvested sources (v2 part of to_dict), in id order.
func _economy_dict() -> Dictionary:
	var player_ids: Array[int] = players.keys()
	player_ids.sort()
	var player_list: Array[Dictionary] = []
	for player_id: int in player_ids:
		player_list.append(players[player_id].to_dict())
	var building_list: Array[Dictionary] = []
	for building: Building in get_buildings():
		building_list.append(building.to_dict())
	var source_ids: Array[int] = _resource_left.keys()
	source_ids.sort()
	var resources: Array = []
	for source_id: int in source_ids:
		resources.append([source_id, _resource_left[source_id]])
	return {"players": player_list, "buildings": building_list, "resources": resources}


## Restores the v2 economy part (absent in v1 data). False when inconsistent:
## a building without its map object, or a source holding more than its def.
func _load_economy(data: Dictionary) -> bool:
	for entry: Variant in data.get("players", []):
		var player_data: Dictionary = entry
		var player: PlayerState = PlayerState.from_dict(player_data)
		if player == null or players.has(player.id):
			return false
		player.stock.limit = rules.stock_limit
		players[player.id] = player
	for entry: Variant in data.get("buildings", []):
		var building_data: Dictionary = entry
		var building: Building = Building.from_dict(building_data, map.obstacle_defs)
		var obstacle: MapObstacle = map.get_obstacle(building.id) if building != null else null
		if obstacle == null or obstacle.def != building.def or obstacle.origin != building.origin:
			return false
		_store_building(building)
	for entry: Variant in data.get("resources", []):
		var pair: Array = entry
		var source_id: int = pair[0] if pair.size() == 2 else 0
		var left: int = pair[1] if pair.size() == 2 else 0
		var source: MapObstacle = map.get_obstacle(source_id)
		if source == null or not source.def.is_resource() or left <= 0 or left > source.def.resource_amount:
			return false
		_resource_left[source_id] = left
	return true


func _register(entity: Entity) -> void:
	_entities[entity.id] = entity
	_ordered.append(entity)
	entity_added.emit(entity)
