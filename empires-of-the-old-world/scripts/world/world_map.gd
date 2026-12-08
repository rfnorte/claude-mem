class_name WorldMap
extends RefCounted
## Logical map of a match: terrain, static obstacles and cell occupancy, plus the
## passability rules that combine them. Pure simulation state (no rendering);
## serialisable with to_dict()/from_dict().
##
## Rules (docs/systems/ISOMETRIC.md §9 and TECHNICAL_ARCHITECTURE §6):
## - walkable  = terrain.walkable and no movement-blocking occupant;
## - buildable = terrain.buildable and no occupant at all;
## - units never occupy map cells here (they have their own UnitOccupancy, ADR-019);
## - buildings (BuildingDef) are map objects too; their state lives in World.

signal obstacle_added(obstacle: MapObstacle)
signal obstacle_removed(obstacle: MapObstacle)
signal terrain_changed(cell: Vector2i)

const SAVE_VERSION: int = 1
const MIN_SIZE: int = 16
const MAX_SIZE: int = 256
const TERRAIN_DIR: String = "res://data/terrain"
const OBSTACLE_DIR: String = "res://data/obstacles"
const BUILDING_DIR: String = "res://data/buildings"

var grid: MapGrid
var terrains: DefCatalog
var obstacle_defs: DefCatalog

var _obstacles: Dictionary[int, MapObstacle] = {}
var _next_obstacle_id: int = 1


func _init(map_size: Vector2i, terrain_catalog: DefCatalog, obstacle_catalog: DefCatalog,
		default_terrain: StringName = &"terrain.grass") -> void:
	assert(is_valid_size(map_size), "map size out of range: %s" % map_size)
	terrains = terrain_catalog
	obstacle_defs = obstacle_catalog
	grid = MapGrid.new(map_size, maxi(terrains.index_of(default_terrain), 0))


static func is_valid_size(map_size: Vector2i) -> bool:
	return map_size.x >= MIN_SIZE and map_size.y >= MIN_SIZE and map_size.x <= MAX_SIZE and map_size.y <= MAX_SIZE


## Convenience constructor with the catalogs loaded from res://data.
static func create_default(map_size: Vector2i) -> WorldMap:
	return WorldMap.new(map_size, DefCatalog.load_directory(TERRAIN_DIR), load_object_defs())


## Every map object type: natural obstacles/resources and buildings (one id space).
static func load_object_defs() -> DefCatalog:
	return DefCatalog.load_directories([OBSTACLE_DIR, BUILDING_DIR])


# --- Queries ------------------------------------------------------------------------

func get_size() -> Vector2i:
	return grid.size


func in_bounds(cell: Vector2i) -> bool:
	return grid.in_bounds(cell)


func get_terrain(cell: Vector2i) -> TerrainDef:
	return terrains.get_at(grid.get_terrain(cell)) as TerrainDef


func get_terrain_id(cell: Vector2i) -> StringName:
	return get_terrain(cell).id


func is_walkable(cell: Vector2i) -> bool:
	if not grid.in_bounds(cell) or not get_terrain(cell).walkable:
		return false
	var obstacle: MapObstacle = get_obstacle_at(cell)
	return obstacle == null or not obstacle.def.blocks_movement


func is_buildable(cell: Vector2i) -> bool:
	return grid.in_bounds(cell) and get_terrain(cell).buildable and not grid.is_occupied(cell)


## Movement cost for pathfinding; INF when the cell cannot be entered.
func move_cost(cell: Vector2i) -> float:
	return get_terrain(cell).move_cost if is_walkable(cell) else INF


func is_occupied(cell: Vector2i) -> bool:
	return grid.in_bounds(cell) and grid.is_occupied(cell)


## True when every cell of the footprint is inside the map and buildable.
func can_place_footprint(origin: Vector2i, footprint: Vector2i) -> bool:
	for cell: Vector2i in MapObstacle.footprint_cells(origin, footprint):
		if not is_buildable(cell):
			return false
	return true


func can_place_obstacle(def_id: StringName, origin: Vector2i) -> bool:
	var def: ObstacleDef = obstacle_defs.get_by_id(def_id) as ObstacleDef
	if def == null:
		return false
	for cell: Vector2i in MapObstacle.footprint_cells(origin, def.footprint):
		if not grid.in_bounds(cell) or grid.is_occupied(cell):
			return false
		var terrain: TerrainDef = get_terrain(cell)
		if not terrain.walkable:
			return false
		if not def.allowed_terrains.is_empty() and not def.allowed_terrains.has(terrain.id):
			return false
	return true


func get_obstacle(obstacle_id: int) -> MapObstacle:
	return _obstacles.get(obstacle_id, null)


## Id the next placed obstacle will get (ids only grow, so `[old, next)` are the new ones).
func next_obstacle_id() -> int:
	return _next_obstacle_id


func get_obstacle_at(cell: Vector2i) -> MapObstacle:
	if not grid.in_bounds(cell):
		return null
	return _obstacles.get(grid.get_occupant(cell), null)


## Obstacles ordered by id (stable across runs).
func get_obstacles() -> Array[MapObstacle]:
	var ids: Array[int] = _obstacles.keys()
	ids.sort()
	var result: Array[MapObstacle] = []
	for obstacle_id: int in ids:
		result.append(_obstacles[obstacle_id])
	return result


func obstacle_count() -> int:
	return _obstacles.size()


# --- Mutation (map setup now; Commands from F0.3 onwards) --------------------------------

func set_terrain(cell: Vector2i, terrain_id: StringName) -> bool:
	var index: int = terrains.index_of(terrain_id)
	if index < 0 or not grid.in_bounds(cell):
		return false
	grid.set_terrain(cell, index)
	terrain_changed.emit(cell)
	return true


## Places an obstacle; returns its id, or 0 when the placement is invalid.
func place_obstacle(def_id: StringName, origin: Vector2i) -> int:
	if not can_place_obstacle(def_id, origin):
		return 0
	var obstacle: MapObstacle = MapObstacle.new(_next_obstacle_id, obstacle_defs.get_by_id(def_id) as ObstacleDef, origin)
	_next_obstacle_id += 1
	_register(obstacle)
	return obstacle.id


func remove_obstacle(obstacle_id: int) -> bool:
	var obstacle: MapObstacle = get_obstacle(obstacle_id)
	if obstacle == null:
		return false
	for cell: Vector2i in obstacle.get_cells():
		grid.set_occupant(cell, MapGrid.NO_OCCUPANT)
	_obstacles.erase(obstacle_id)
	obstacle_removed.emit(obstacle)
	return true


# --- Persistence -----------------------------------------------------------------------

func to_dict() -> Dictionary:
	var obstacles: Array[Dictionary] = []
	for obstacle: MapObstacle in get_obstacles():
		obstacles.append(obstacle.to_dict())
	var palette: Array[String] = []
	for terrain_id: StringName in terrains.ids():
		palette.append(String(terrain_id))
	return {
		"version": SAVE_VERSION,
		"size": [grid.size.x, grid.size.y],
		"terrain_palette": palette,
		"terrain": Marshalls.raw_to_base64(grid.terrain_bytes()),
		"obstacles": obstacles,
		"next_obstacle_id": _next_obstacle_id,
	}


## Rebuilds a map saved with to_dict(). Terrain indices are remapped through the
## saved palette, so the data set may gain terrains between versions.
## Returns null when the data is invalid.
static func from_dict(data: Dictionary, terrain_catalog: DefCatalog, obstacle_catalog: DefCatalog) -> WorldMap:
	var version: int = data.get("version", 0)
	var size_list: Array = data.get("size", [])
	if version != SAVE_VERSION or size_list.size() != 2:
		return null
	var width: int = size_list[0]
	var height: int = size_list[1]
	if not is_valid_size(Vector2i(width, height)):
		return null
	var world_map: WorldMap = WorldMap.new(Vector2i(width, height), terrain_catalog, obstacle_catalog)
	var encoded: String = data.get("terrain", "")
	var saved_bytes: PackedByteArray = Marshalls.base64_to_raw(encoded)
	var palette: Array = data.get("terrain_palette", [])
	if not world_map._load_terrain(saved_bytes, palette):
		return null
	var obstacles: Array = data.get("obstacles", [])
	for entry: Variant in obstacles:
		var obstacle_data: Dictionary = entry
		if not world_map._restore_obstacle(obstacle_data):
			return null
	var next_id: int = data.get("next_obstacle_id", 1)
	world_map._next_obstacle_id = maxi(next_id, world_map._next_obstacle_id)
	return world_map


## Content hash of terrain, occupancy and obstacles (determinism checks, tests).
func state_hash() -> String:
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(grid.terrain_bytes())
	context.update(grid.occupant_ids().to_byte_array())
	context.update(JSON.stringify(to_dict()["obstacles"]).to_utf8_buffer())
	return context.finish().hex_encode()


# --- Internals -------------------------------------------------------------------------

func _register(obstacle: MapObstacle) -> void:
	_obstacles[obstacle.id] = obstacle
	for cell: Vector2i in obstacle.get_cells():
		grid.set_occupant(cell, obstacle.id)
	obstacle_added.emit(obstacle)


func _load_terrain(saved_bytes: PackedByteArray, palette: Array) -> bool:
	if saved_bytes.size() != grid.cell_count():
		return false
	var remap: PackedInt32Array = PackedInt32Array()
	for entry: Variant in palette:
		var terrain_id: StringName = StringName(str(entry))
		remap.append(terrains.index_of(terrain_id))
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(saved_bytes.size())
	for i: int in saved_bytes.size():
		var saved_index: int = saved_bytes[i]
		if saved_index >= remap.size() or remap[saved_index] < 0:
			return false
		bytes[i] = remap[saved_index]
	return grid.load_terrain_bytes(bytes)


func _restore_obstacle(entry: Dictionary) -> bool:
	var obstacle_id: int = entry.get("id", 0)
	var def: ObstacleDef = obstacle_defs.get_by_id(StringName(str(entry.get("def", "")))) as ObstacleDef
	var origin_list: Array = entry.get("origin", [])
	if obstacle_id <= 0 or def == null or _obstacles.has(obstacle_id) or origin_list.size() != 2:
		return false
	var origin_x: int = origin_list[0]
	var origin_y: int = origin_list[1]
	var origin: Vector2i = Vector2i(origin_x, origin_y)
	for cell: Vector2i in MapObstacle.footprint_cells(origin, def.footprint):
		if not grid.in_bounds(cell) or grid.is_occupied(cell):
			return false
	_register(MapObstacle.new(obstacle_id, def, origin))
	_next_obstacle_id = maxi(_next_obstacle_id, obstacle_id + 1)
	return true
