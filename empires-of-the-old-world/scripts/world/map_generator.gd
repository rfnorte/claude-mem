class_name MapGenerator
extends RefCounted
## Builds WorldMaps from a MapRequest. Deterministic: the same request always
## produces the same map (own seeded RNG and noise; no global randomness).
##
## Templates:
## - FLAT: grass only, no obstacles (camera/perf baseline);
## - TEST_PATTERN: fixed layout with every terrain, every obstacle size ringed by
##   trees (depth-sort check), axis markers and corner rocks (orientation check);
## - CONTINENTAL: noise-based terrain (lakes, shores, forests, mountains) with
##   scattered rocks, boulders, outcrops and gold/stone mines;
## - the GDD §10 map types (F10): a MapTypeDef from data/maps/templates built
##   point-symmetric by TypedMapBuilder (fair starts by construction).
## Player start positions (town centre, villagers, nearby resources) are added
## by the match setup, not here.

const GRASS: StringName = &"terrain.grass"
const DIRT: StringName = &"terrain.dirt"
const SAND: StringName = &"terrain.sand"
const FOREST: StringName = &"terrain.forest"
const WATER: StringName = &"terrain.water"
const MOUNTAIN: StringName = &"terrain.mountain"
const TREE: StringName = &"obstacle.tree"
const ROCK: StringName = &"obstacle.rock"
const BOULDER: StringName = &"obstacle.boulder"
const OUTCROP: StringName = &"obstacle.outcrop"
const GOLD_MINE: StringName = &"obstacle.gold_mine"
const STONE_MINE: StringName = &"obstacle.stone_mine"
const CARCASS: StringName = &"obstacle.carcass"

## Continental thresholds on noise in [-1, 1] (tuned for ~15% water+mountain, ~20% forest).
const WATER_BELOW: float = -0.30
const SHORE_BELOW: float = -0.22
const MOUNTAIN_ABOVE: float = 0.40
const FOOTHILL_ABOVE: float = 0.32
const FOREST_MOISTURE_ABOVE: float = 0.20
const DRY_MOISTURE_BELOW: float = -0.35
const ROCK_CHANCE: float = 0.006
const CELLS_PER_BOULDER: int = 1400
const CELLS_PER_OUTCROP: int = 3500
const CELLS_PER_GOLD_MINE: int = 1800
const CELLS_PER_STONE_MINE: int = 2400
const MAP_TYPE_DIR: String = "res://data/maps/templates"

var _terrain_dir: String


func _init(terrain_dir: String = WorldMap.TERRAIN_DIR) -> void:
	_terrain_dir = terrain_dir


func generate(request: MapRequest) -> WorldMap:
	assert(WorldMap.is_valid_size(request.size), "invalid map size %s" % request.size)
	var world_map: WorldMap = WorldMap.new(request.size,
		DefCatalog.load_directory(_terrain_dir), WorldMap.load_object_defs())
	match request.template:
		MapRequest.Template.FLAT:
			pass
		MapRequest.Template.TEST_PATTERN:
			_build_test_pattern(world_map)
		MapRequest.Template.CONTINENTAL:
			_build_continental(world_map, request.rng_seed)
		_:
			var def: MapTypeDef = map_type(request.template)
			assert(def != null, "no map type for %s" % MapRequest.template_name(request.template))
			if def != null:
				TypedMapBuilder.new(world_map, def).build(request.rng_seed)
	return world_map


## True for the point-symmetric map types (the starts can be set up mirrored).
static func is_symmetric(template: MapRequest.Template) -> bool:
	return map_type(template) != null


## The MapTypeDef of a GDD §10 template; null for the technical templates.
static func map_type(template: MapRequest.Template) -> MapTypeDef:
	var path: String = "%s/%s.tres" % [MAP_TYPE_DIR, MapRequest.template_name(template)]
	return load(path) as MapTypeDef if ResourceLoader.exists(path) else null


# --- Test pattern ------------------------------------------------------------------

func _build_test_pattern(world_map: WorldMap) -> void:
	var size: Vector2i = world_map.get_size()
	# Axis markers: +X row in dirt, +Y column in sand (orientation check).
	_fill_rect(world_map, Rect2i(0, 0, size.x, 1), DIRT)
	_fill_rect(world_map, Rect2i(0, 0, 1, size.y), SAND)
	# One 6x6 swatch per terrain.
	var swatches: Array[StringName] = [GRASS, DIRT, SAND, FOREST, WATER, MOUNTAIN]
	for i: int in swatches.size():
		_fill_rect(world_map, Rect2i(3 + i * 7, 3, 6, 6), swatches[i])
	_fill_forest(world_map, Rect2i(3 + 3 * 7, 3, 6, 6))
	# Every obstacle size surrounded by a ring of trees (depth-sort check).
	var showcase_x: int = 3
	for obstacle_id: StringName in [ROCK, BOULDER, OUTCROP]:
		var footprint: Vector2i = (world_map.obstacle_defs.get_by_id(obstacle_id) as ObstacleDef).footprint
		var origin: Vector2i = Vector2i(showcase_x + 1, 13)
		world_map.place_obstacle(obstacle_id, origin)
		_ring_of_trees(world_map, origin, footprint)
		showcase_x += footprint.x + 4
	# Lake with a sand shore and a mountain range with dirt foothills.
	_fill_rect(world_map, Rect2i(3, 22, 12, 9), SAND)
	_fill_rect(world_map, Rect2i(4, 23, 10, 7), WATER)
	_fill_rect(world_map, Rect2i(19, 22, 10, 8), DIRT)
	_fill_rect(world_map, Rect2i(20, 23, 8, 6), MOUNTAIN)
	# A loose grove: isolated trees with free cells between them.
	for y: int in range(22, 31, 2):
		for x: int in range(33, 43, 2):
			world_map.place_obstacle(TREE, Vector2i(x, y))
	# One of each natural resource source (economy checks and captures).
	for entry: Array in [[GOLD_MINE, Vector2i(4, 36)], [STONE_MINE, Vector2i(9, 36)], [CARCASS, Vector2i(13, 36)]]:
		var resource_id: StringName = entry[0]
		var resource_origin: Vector2i = entry[1]
		world_map.place_obstacle(resource_id, resource_origin)
	# Corner rocks mark the map extent.
	for corner: Vector2i in [Vector2i(1, 1), Vector2i(size.x - 1, 1), Vector2i(1, size.y - 1), size - Vector2i.ONE]:
		world_map.place_obstacle(ROCK, corner)


func _ring_of_trees(world_map: WorldMap, origin: Vector2i, footprint: Vector2i) -> void:
	for y: int in range(origin.y - 1, origin.y + footprint.y + 1):
		for x: int in range(origin.x - 1, origin.x + footprint.x + 1):
			world_map.place_obstacle(TREE, Vector2i(x, y))


# --- Continental -------------------------------------------------------------------

func _build_continental(world_map: WorldMap, rng_seed: int) -> void:
	var size: Vector2i = world_map.get_size()
	var elevation: FastNoiseLite = _make_noise(rng_seed, 0.035, 4)
	var moisture: FastNoiseLite = _make_noise(rng_seed + 7919, 0.05, 3)
	for y: int in size.y:
		for x: int in size.x:
			var cell: Vector2i = Vector2i(x, y)
			world_map.set_terrain(cell, _classify(elevation.get_noise_2d(x, y), moisture.get_noise_2d(x, y)))
	_fill_forest(world_map, Rect2i(Vector2i.ZERO, size))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = rng_seed
	var cells: int = size.x * size.y
	_scatter(world_map, rng, OUTCROP, cells / CELLS_PER_OUTCROP)
	_scatter(world_map, rng, BOULDER, cells / CELLS_PER_BOULDER)
	_scatter(world_map, rng, GOLD_MINE, cells / CELLS_PER_GOLD_MINE)
	_scatter(world_map, rng, STONE_MINE, cells / CELLS_PER_STONE_MINE)
	for y: int in size.y:
		for x: int in size.x:
			if rng.randf() < ROCK_CHANCE:
				world_map.place_obstacle(ROCK, Vector2i(x, y))


static func _classify(elevation: float, moisture: float) -> StringName:
	if elevation < WATER_BELOW:
		return WATER
	if elevation < SHORE_BELOW:
		return SAND
	if elevation > MOUNTAIN_ABOVE:
		return MOUNTAIN
	if elevation > FOOTHILL_ABOVE:
		return DIRT
	if moisture > FOREST_MOISTURE_ABOVE:
		return FOREST
	if moisture < DRY_MOISTURE_BELOW:
		return DIRT
	return GRASS


static func _make_noise(noise_seed: int, frequency: float, octaves: int) -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = noise_seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	return noise


## Tries `count` random placements (up to 20 attempts each) on open ground.
func _scatter(world_map: WorldMap, rng: RandomNumberGenerator, obstacle_id: StringName, count: int) -> void:
	var size: Vector2i = world_map.get_size()
	for _i: int in count:
		for _attempt: int in 20:
			var origin: Vector2i = Vector2i(rng.randi_range(0, size.x - 1), rng.randi_range(0, size.y - 1))
			if world_map.get_terrain_id(origin) != FOREST and world_map.place_obstacle(obstacle_id, origin) != 0:
				break


# --- Helpers -------------------------------------------------------------------------

func _fill_rect(world_map: WorldMap, rect: Rect2i, terrain_id: StringName) -> void:
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			world_map.set_terrain(Vector2i(x, y), terrain_id)


## Forest floor always carries trees (cut trees free the cell later — economy).
func _fill_forest(world_map: WorldMap, rect: Rect2i) -> void:
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var cell: Vector2i = Vector2i(x, y)
			if world_map.in_bounds(cell) and world_map.get_terrain_id(cell) == FOREST:
				world_map.place_obstacle(TREE, cell)
