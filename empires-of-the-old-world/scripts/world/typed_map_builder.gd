class_name TypedMapBuilder
extends RefCounted
## Builds a free-battle map from a MapTypeDef (GDD §10, F10). Fairness by
## construction: the map is point-symmetric (rotated 180° about its centre),
## so both diagonal starts — where MatchSetup puts two players first — see the
## same terrain and objects. Steps, all symmetric:
##  1. terrain from noise sampled on one half and mirrored;
##  2. features: river with fords between the starts, forest rings around them;
##  3. reserved ground: a clearing at each start and a walkable passage joining
##     them, so every map is playable whatever the noise did;
##  4. objects: forest trees, then mines, boulders, outcrops, rocks and lone
##     trees placed in mirrored pairs (a pair is skipped if either half fails).
## Deterministic for a given def, size and seed.

## Start cells as fractions of the map size (the first layout of MatchSetup).
const START_FRACTION: Vector2 = Vector2(0.25, 0.25)
## Placement attempts per scattered pair.
const ATTEMPTS: int = 20

var _map: WorldMap
var _def: MapTypeDef
var _size: Vector2i
## 1 where nothing may be placed (clearings and the passage).
var _reserved: PackedByteArray = PackedByteArray()
var _starts: Array[Vector2i] = []


func _init(world_map: WorldMap, def: MapTypeDef) -> void:
	_map = world_map
	_def = def
	_size = world_map.get_size()
	_reserved.resize(_size.x * _size.y)
	var first: Vector2i = Vector2i((Vector2(_size) * START_FRACTION).floor())
	_starts = [first, mirror(first)]


## Mirror of `cell` through the map centre.
func mirror(cell: Vector2i) -> Vector2i:
	return _size - Vector2i.ONE - cell


## Origin of the mirror of an object at `origin` with `footprint`.
func mirror_origin(origin: Vector2i, footprint: Vector2i) -> Vector2i:
	return _size - origin - footprint


func get_starts() -> Array[Vector2i]:
	return _starts


func build(rng_seed: int) -> void:
	_paint_terrain(rng_seed)
	if _def.has_river():
		_paint_river()
	if _def.has_start_ring():
		_paint_rings()
	_reserve_ground()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = rng_seed
	_plant_forests()
	var cells: int = _size.x * _size.y
	for entry: Array in [[MapGenerator.OUTCROP, _def.cells_per_outcrop], [MapGenerator.BOULDER, _def.cells_per_boulder],
			[MapGenerator.GOLD_MINE, _def.cells_per_gold_mine], [MapGenerator.STONE_MINE, _def.cells_per_stone_mine]]:
		var obstacle_id: StringName = entry[0]
		var per: int = entry[1]
		if per > 0:
			_scatter_pairs(rng, obstacle_id, cells / per / 2)
	_sprinkle(rng, MapGenerator.ROCK, _def.rock_chance)
	_sprinkle(rng, MapGenerator.TREE, _def.tree_chance)


# --- Terrain ---------------------------------------------------------------------------

func _paint_terrain(rng_seed: int) -> void:
	var elevation: FastNoiseLite = MapGenerator._make_noise(rng_seed, _def.elevation_frequency, 4)
	var moisture: FastNoiseLite = MapGenerator._make_noise(rng_seed + 7919, _def.moisture_frequency, 3)
	for y: int in _size.y:
		for x: int in _size.x:
			var cell: Vector2i = Vector2i(x, y)
			if _is_mirror_half(cell):
				continue
			var terrain: StringName = _classify(elevation.get_noise_2d(x, y), moisture.get_noise_2d(x, y))
			_map.set_terrain(cell, terrain)
			_map.set_terrain(mirror(cell), terrain)


## True for the cells that copy their mirror (the second half in row order).
func _is_mirror_half(cell: Vector2i) -> bool:
	var other: Vector2i = mirror(cell)
	return other.y < cell.y or other.y == cell.y and other.x < cell.x


func _classify(elevation: float, moisture: float) -> StringName:
	if elevation < _def.water_below:
		return MapGenerator.WATER
	if elevation < _def.shore_below:
		return MapGenerator.SAND
	if elevation > _def.mountain_above:
		return MapGenerator.MOUNTAIN
	if elevation > _def.foothill_above:
		return MapGenerator.DIRT
	if moisture > _def.forest_above:
		return MapGenerator.FOREST
	if moisture < _def.dry_below:
		return MapGenerator.DIRT
	return MapGenerator.GRASS


## River along the anti-diagonal (between the starts), bending as an odd
## function of the distance from the centre so the mirror of a river cell is
## a river cell; fords cross it at the centre and in mirrored pairs.
func _paint_river() -> void:
	var centre: Vector2 = (Vector2(_size) - Vector2.ONE) * 0.5
	var along: Vector2 = Vector2(1, -1).normalized()
	var across: Vector2 = Vector2(1, 1).normalized()
	var half: float = _def.river_width * 0.5
	for y: int in _size.y:
		for x: int in _size.x:
			var offset: Vector2 = Vector2(x, y) - centre
			var s: float = offset.dot(along)
			var bend: float = _def.river_meander * sin(s * TAU / maxf(_def.river_wavelength, 1.0))
			var distance: float = absf(offset.dot(across) - bend)
			if distance > half + 1.0:
				continue
			var cell: Vector2i = Vector2i(x, y)
			if distance > half or _is_ford(s):
				_map.set_terrain(cell, MapGenerator.SAND)
			else:
				_map.set_terrain(cell, MapGenerator.WATER)


func _is_ford(s: float) -> bool:
	var half_width: float = _def.ford_width * 0.5
	for index: int in _def.ford_count:
		# 0, +spacing, -spacing, +2 spacing, ... (mirrored pairs around the centre).
		var step: int = (index + 1) / 2
		var position: float = _def.ford_spacing * step * (1.0 if index % 2 == 1 else -1.0)
		if absf(s - position) <= half_width:
			return true
	return false


func _paint_rings() -> void:
	var inner: float = _def.start_ring_radius
	var outer: float = inner + _def.start_ring_thickness
	for start: Vector2i in _starts:
		for y: int in range(start.y - ceili(outer), start.y + ceili(outer) + 1):
			for x: int in range(start.x - ceili(outer), start.x + ceili(outer) + 1):
				var cell: Vector2i = Vector2i(x, y)
				var distance: float = Vector2(cell - start).length()
				if _map.in_bounds(cell) and distance >= inner and distance < outer:
					_map.set_terrain(cell, MapGenerator.FOREST)


## Clearings at the starts (open grass) and the passage between them (any
## blocking ground made walkable: water → sand, mountain → dirt, forest → grass).
func _reserve_ground() -> void:
	var clearing: int = _def.start_clearing
	for start: Vector2i in _starts:
		for y: int in range(start.y - clearing, start.y + clearing + 1):
			for x: int in range(start.x - clearing, start.x + clearing + 1):
				var cell: Vector2i = Vector2i(x, y)
				if _map.in_bounds(cell) and Vector2(cell - start).length() <= clearing:
					_map.set_terrain(cell, MapGenerator.GRASS)
					_reserve(cell)
	var from: Vector2 = Vector2(_starts[0])
	var to: Vector2 = Vector2(_starts[1])
	var half: float = _def.passage_width * 0.5
	for y: int in _size.y:
		for x: int in _size.x:
			var point: Vector2 = Vector2(x, y)
			if point.distance_to(Geometry2D.get_closest_point_to_segment(point, from, to)) > half:
				continue
			var cell: Vector2i = Vector2i(x, y)
			_reserve(cell)
			_open(cell)


func _open(cell: Vector2i) -> void:
	match _map.get_terrain_id(cell):
		MapGenerator.WATER:
			_map.set_terrain(cell, MapGenerator.SAND)
		MapGenerator.MOUNTAIN:
			_map.set_terrain(cell, MapGenerator.DIRT)
		MapGenerator.FOREST:
			_map.set_terrain(cell, MapGenerator.GRASS)


func _reserve(cell: Vector2i) -> void:
	_reserved[cell.y * _size.x + cell.x] = 1


func is_reserved(cell: Vector2i) -> bool:
	return _map.in_bounds(cell) and _reserved[cell.y * _size.x + cell.x] == 1


# --- Objects ---------------------------------------------------------------------------

func _plant_forests() -> void:
	for y: int in _size.y:
		for x: int in _size.x:
			var cell: Vector2i = Vector2i(x, y)
			if _map.get_terrain_id(cell) == MapGenerator.FOREST and not is_reserved(cell):
				_map.place_obstacle(MapGenerator.TREE, cell)


## `pairs` mirrored placements of `obstacle_id` (up to ATTEMPTS tries each).
func _scatter_pairs(rng: RandomNumberGenerator, obstacle_id: StringName, pairs: int) -> void:
	var footprint: Vector2i = (_map.obstacle_defs.get_by_id(obstacle_id) as ObstacleDef).footprint
	for _i: int in pairs:
		for _attempt: int in ATTEMPTS:
			var origin: Vector2i = Vector2i(rng.randi_range(0, _size.x - 1), rng.randi_range(0, _size.y - 1))
			if _place_pair(obstacle_id, origin, footprint):
				break


## One object per cell of the first half with probability `chance`, mirrored.
func _sprinkle(rng: RandomNumberGenerator, obstacle_id: StringName, chance: float) -> void:
	if chance <= 0.0:
		return
	for y: int in _size.y:
		for x: int in _size.x:
			var cell: Vector2i = Vector2i(x, y)
			if not _is_mirror_half(cell) and cell != mirror(cell) and rng.randf() < chance:
				_place_pair(obstacle_id, cell, Vector2i.ONE)


func _place_pair(obstacle_id: StringName, origin: Vector2i, footprint: Vector2i) -> bool:
	var twin: Vector2i = mirror_origin(origin, footprint)
	if Rect2i(origin, footprint).intersects(Rect2i(twin, footprint)):
		return false
	for corner: Vector2i in [origin, twin]:
		if not _area_open(corner, footprint) or not _map.can_place_obstacle(obstacle_id, corner):
			return false
	_map.place_obstacle(obstacle_id, origin)
	_map.place_obstacle(obstacle_id, twin)
	return true


func _area_open(origin: Vector2i, footprint: Vector2i) -> bool:
	for y: int in range(origin.y, origin.y + footprint.y):
		for x: int in range(origin.x, origin.x + footprint.x):
			var cell: Vector2i = Vector2i(x, y)
			if not _map.in_bounds(cell) or is_reserved(cell) or _map.get_terrain_id(cell) == MapGenerator.FOREST:
				return false
	return true
