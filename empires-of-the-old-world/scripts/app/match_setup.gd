class_name MatchSetup
extends RefCounted
## Start position of a player (ECONOMY.md §10): a finished town centre on open
## buildable ground near the requested cell, the starting villagers of
## GameRules in front of it and, within reach, the minimum resources an
## economy needs (gold and stone sources, huntable animals, trees). Runs once
## before the first tick (setup, not a Command). Deterministic for a given map,
## position and seed: candidate cells are visited in a fixed order and the
## scatter uses its own seeded RNG.

const TOWN_CENTER: StringName = &"building.town_center"
const VILLAGER: StringName = &"unit.villager"
const DEER: StringName = &"unit.deer"
const TREE: StringName = &"obstacle.tree"
const GOLD_MINE: StringName = &"obstacle.gold_mine"
const STONE_MINE: StringName = &"obstacle.stone_mine"
## Free ring kept around the town centre (cells) so villagers can work around it.
const MARGIN: int = 2
## Resources are guaranteed between these distances (cells) from the town centre.
const NEAR: int = 6
const FAR: int = 13
const ANIMALS: int = 3
const MIN_TREES: int = 8
const GROVE_SIZE: int = 10
## Start positions of a two-player match (fractions of the map size), tried in
## order until both fit a town centre and are joined by land: the diagonal
## first (longest distance), then the other diagonal, then the axes. Pairs:
## entries 2k and 2k + 1 are one layout.
const START_LAYOUTS: PackedVector2Array = [
	Vector2(0.25, 0.25), Vector2(0.75, 0.75),
	Vector2(0.75, 0.25), Vector2(0.25, 0.75),
	Vector2(0.2, 0.5), Vector2(0.8, 0.5),
	Vector2(0.5, 0.2), Vector2(0.5, 0.8),
]
## Two starts closer than this share of the map diagonal are refused.
const MIN_START_SPREAD: float = 0.3

## Result of the last setup.
var town_center: Building = null
var villagers: Array[Entity] = []
var animals: Array[Entity] = []
var placed_sources: Array[int] = []

var _world: World
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(world: World, rng_seed: int) -> void:
	_world = world
	_rng.seed = rng_seed


## Sets up `player` around `near`; false when no site fits a town centre.
func set_up_player(player: int, near: Vector2i) -> bool:
	_world.add_player(player)
	var def: BuildingDef = _world.map.obstacle_defs.get_by_id(TOWN_CENTER) as BuildingDef
	var origin: Vector2i = find_site(_world, def.footprint, near)
	if origin == Locomotion.NO_CELL:
		return false
	town_center = _world.add_building(def, player, origin, true)
	var front: Vector2i = origin + Vector2i(def.footprint.x / 2, def.footprint.y + 1)
	var villager_def: UnitDef = _world.unit_defs.get_by_id(VILLAGER) as UnitDef
	villagers = UnitFactory.spawn_group(_world, villager_def, player, front, _world.rules.start_villagers)
	var centre: Vector2 = town_center.centre()
	_ensure_source(GOLD_MINE, centre)
	_ensure_source(STONE_MINE, centre)
	_ensure_trees(centre)
	_add_animals(centre)
	PopulationSystem.recount(_world)
	return true


## Sets up `player` as the mirror image (180° about the map centre) of
## `model`'s start: town centre, villagers, guaranteed resources and animals
## (F10, point-symmetric map types: both starts are then identical). False
## when the mirrored town centre does not fit.
func mirror_of(player: int, model: MatchSetup) -> bool:
	_world.add_player(player)
	var size: Vector2i = _world.map.get_size()
	var def: BuildingDef = model.town_center.def
	var origin: Vector2i = size - model.town_center.origin - def.footprint
	if not _site_is_free(_world, Rect2i(origin, def.footprint).grow(MARGIN)):
		return false
	town_center = _world.add_building(def, player, origin, true)
	for villager: Entity in model.villagers:
		villagers.append(_world.add_unit(villager.def, player, size - Vector2i.ONE - villager.get_cell()))
	for source_id: int in model.placed_sources:
		var source: MapObstacle = _world.map.get_obstacle(source_id)
		var placed: int = _world.map.place_obstacle(source.def.id, size - source.origin - source.def.footprint)
		if placed != 0:
			placed_sources.append(placed)
	for animal: Entity in model.animals:
		animals.append(_world.add_unit(animal.def, 0, size - Vector2i.ONE - animal.get_cell()))
	PopulationSystem.recount(_world)
	return true


## Cells to set up two opponents around (see START_LAYOUTS): each is the
## centre of a free town-centre site, both in the same land region. Empty when
## no layout fits (tiny or broken maps).
static func start_cells(world: World) -> Array[Vector2i]:
	var def: BuildingDef = world.map.obstacle_defs.get_by_id(TOWN_CENTER) as BuildingDef
	var size: Vector2 = Vector2(world.map.get_size())
	for pair: int in range(0, START_LAYOUTS.size(), 2):
		var cells: Array[Vector2i] = []
		for fraction: Vector2 in [START_LAYOUTS[pair], START_LAYOUTS[pair + 1]]:
			var origin: Vector2i = find_site(world, def.footprint, Vector2i((size * fraction).floor()))
			if origin == Locomotion.NO_CELL:
				break
			cells.append(origin + def.footprint / 2)
		if cells.size() == 2 and Vector2(cells[0]).distance_to(Vector2(cells[1])) >= size.length() * MIN_START_SPREAD \
				and world.regions.same_region(cells[0], cells[1]):
			return cells
	return []


## Origin of the nearest site for `footprint` (plus MARGIN on every side) that
## is in bounds, walkable, buildable and free; NO_CELL when there is none.
static func find_site(world: World, footprint: Vector2i, near: Vector2i) -> Vector2i:
	var size: Vector2i = world.map.get_size()
	var limit: int = maxi(size.x, size.y)
	for ring: int in limit:
		for cell: Vector2i in _ring(near - footprint / 2, ring):
			if _site_is_free(world, Rect2i(cell, footprint).grow(MARGIN)):
				return cell
	return Locomotion.NO_CELL


static func _site_is_free(world: World, area: Rect2i) -> bool:
	if not world.map.in_bounds(area.position) or not world.map.in_bounds(area.end - Vector2i.ONE):
		return false
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var cell: Vector2i = Vector2i(x, y)
			if not world.map.is_buildable(cell) or not world.map.is_walkable(cell) or world.map.is_occupied(cell):
				return false
			if world.occupancy.occupant(cell) != UnitOccupancy.NONE:
				return false
	return true


## Cells at Chebyshev distance `ring` from `centre`, row by row.
static func _ring(centre: Vector2i, ring: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in range(centre.y - ring, centre.y + ring + 1):
		for x: int in range(centre.x - ring, centre.x + ring + 1):
			if maxi(absi(x - centre.x), absi(y - centre.y)) == ring:
				cells.append(Vector2i(x, y))
	return cells


# --- Resources --------------------------------------------------------------------------

func _ensure_source(obstacle_id: StringName, centre: Vector2) -> void:
	if _count_within(obstacle_id, centre, FAR) > 0:
		return
	var placed: int = _place_around(obstacle_id, centre)
	if placed != 0:
		placed_sources.append(placed)


func _ensure_trees(centre: Vector2) -> void:
	if _count_within(TREE, centre, FAR) >= MIN_TREES:
		return
	var anchor: int = _place_around(TREE, centre)
	if anchor == 0:
		return
	placed_sources.append(anchor)
	var origin: Vector2i = _world.map.get_obstacle(anchor).origin
	var grown: int = 1
	for cell: Vector2i in UnitFactory.free_cells_near(_world, origin, GROVE_SIZE * 2, 3):
		if grown >= GROVE_SIZE:
			return
		if _rng.randf() < 0.25 or not _keeps_clear(cell, Vector2i.ONE):
			continue
		var tree: int = _world.map.place_obstacle(TREE, cell)
		if tree != 0:
			placed_sources.append(tree)
			grown += 1


func _add_animals(centre: Vector2) -> void:
	var def: UnitDef = _world.unit_defs.get_by_id(DEER) as UnitDef
	if def == null:
		return
	for _i: int in ANIMALS:
		for _attempt: int in 30:
			var cell: Vector2i = _random_cell(centre)
			if _world.map.in_bounds(cell) and _world.map.is_walkable(cell) and _world.occupancy.is_free(cell) \
					and _keeps_clear(cell, Vector2i.ONE):
				animals.append(_world.add_unit(def, 0, cell))
				break


## Places one object at a random spot NEAR..FAR from `centre`; its id, or 0.
func _place_around(obstacle_id: StringName, centre: Vector2) -> int:
	var def: ObstacleDef = _world.map.obstacle_defs.get_by_id(obstacle_id) as ObstacleDef
	for _attempt: int in 60:
		var origin: Vector2i = _random_cell(centre)
		if not _keeps_clear(origin, def.footprint) or not _area_walkable(Rect2i(origin, def.footprint)):
			continue
		var placed: int = _world.map.place_obstacle(obstacle_id, origin)
		if placed != 0:
			return placed
	return 0


func _random_cell(centre: Vector2) -> Vector2i:
	var angle: float = _rng.randf() * TAU
	var distance: float = _rng.randf_range(NEAR, FAR)
	return Vector2i((centre + Vector2.from_angle(angle) * distance).floor())


## The object must not touch the town centre's free margin nor stand on units.
func _keeps_clear(origin: Vector2i, footprint: Vector2i) -> bool:
	var area: Rect2i = Rect2i(origin, footprint)
	if town_center != null and area.intersects(town_center.rect().grow(MARGIN + 1)):
		return false
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			if _world.occupancy.occupant(Vector2i(x, y)) != UnitOccupancy.NONE:
				return false
	return true


func _area_walkable(area: Rect2i) -> bool:
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			if not _world.map.is_walkable(Vector2i(x, y)):
				return false
	return true


func _count_within(obstacle_id: StringName, centre: Vector2, radius: int) -> int:
	var seen: Dictionary[int, bool] = {}
	var middle: Vector2i = Vector2i(centre.floor())
	for y: int in range(middle.y - radius, middle.y + radius + 1):
		for x: int in range(middle.x - radius, middle.x + radius + 1):
			var obstacle: MapObstacle = _world.map.get_obstacle_at(Vector2i(x, y))
			if obstacle != null and obstacle.def.id == obstacle_id:
				seen[obstacle.id] = true
	return seen.size()
