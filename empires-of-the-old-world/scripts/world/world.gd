class_name World
extends RefCounted
## Root of the simulation state of a match (TECHNICAL_ARCHITECTURE §7): the map,
## the entities in id order, the dynamic cell reservations and the systems run
## by tick(). Pure: no nodes, no autoloads, no global RNG, no wall-clock time
## in state. Views read it; only Commands (through systems) change it.

signal entity_added(entity: Entity)
signal entity_removed(entity: Entity)

const SAVE_VERSION: int = 1
const UNIT_DIR: String = "res://data/units"

var map: WorldMap
var unit_defs: DefCatalog
var occupancy: UnitOccupancy
var regions: RegionMap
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


func _init(world_map: WorldMap, unit_catalog: DefCatalog) -> void:
	map = world_map
	unit_defs = unit_catalog
	occupancy = UnitOccupancy.new(map.get_size())
	regions = RegionMap.new(map)


static func load_unit_defs() -> DefCatalog:
	return DefCatalog.load_directory(UNIT_DIR)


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
	return {
		"version": SAVE_VERSION, "tick": tick_count, "next_entity_id": _next_entity_id,
		"map": map.to_dict(), "entities": entity_list,
	}


## Rebuilds a world saved with to_dict(); reservations are derived from the
## entities. Systems are not saved (the app re-assembles them). Null when invalid.
static func from_dict(data: Dictionary, terrains: DefCatalog, obstacles: DefCatalog, unit_catalog: DefCatalog) -> World:
	var version: int = data.get("version", 0)
	var map_data: Dictionary = data.get("map", {})
	var world_map: WorldMap = WorldMap.from_dict(map_data, terrains, obstacles)
	if version != SAVE_VERSION or world_map == null:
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
	context.update(JSON.stringify([tick_count, _next_entity_id, entity_list]).to_utf8_buffer())
	return context.finish().hex_encode()


func _register(entity: Entity) -> void:
	_entities[entity.id] = entity
	_ordered.append(entity)
	entity_added.emit(entity)
