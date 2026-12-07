class_name UnitFactory
extends RefCounted
## Creates units on free walkable cells near a requested cell. Generic: the
## same code spawns villagers, soldiers, archers or cavalry (the UnitDef differs).

const DEFAULT_SEARCH_RADIUS: int = 24


## Spawns one unit on the free cell nearest to `near`; null when none is found.
static func spawn(world: World, def: UnitDef, owner: int, near: Vector2i) -> Entity:
	var units: Array[Entity] = spawn_group(world, def, owner, near, 1)
	return units[0] if not units.is_empty() else null


## Spawns up to `count` units on the free cells nearest to `near`, ring by ring.
static func spawn_group(world: World, def: UnitDef, owner: int, near: Vector2i, count: int,
		max_radius: int = DEFAULT_SEARCH_RADIUS) -> Array[Entity]:
	var spawned: Array[Entity] = []
	for cell: Vector2i in free_cells_near(world, near, count, max_radius):
		spawned.append(world.add_unit(def, owner, cell))
	return spawned


## Up to `count` walkable cells without units, in rings of growing distance
## around `near`, restricted to the region of `near` when it is walkable.
static func free_cells_near(world: World, near: Vector2i, count: int, max_radius: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var region: int = world.regions.region_of(near)
	for ring: int in max_radius + 1:
		for cell: Vector2i in _ring(near, ring):
			if cells.size() >= count:
				return cells
			if _is_spawnable(world, cell, region):
				cells.append(cell)
	return cells


static func _is_spawnable(world: World, cell: Vector2i, region: int) -> bool:
	if not world.map.is_walkable(cell) or not world.occupancy.is_free(cell):
		return false
	return region == RegionMap.NO_REGION or world.regions.region_of(cell) == region


static func _ring(centre: Vector2i, ring: int) -> Array[Vector2i]:
	if ring == 0:
		return [centre]
	var cells: Array[Vector2i] = []
	for x: int in range(-ring, ring + 1):
		cells.append(centre + Vector2i(x, -ring))
	for y: int in range(-ring + 1, ring):
		cells.append(centre + Vector2i(-ring, y))
		cells.append(centre + Vector2i(ring, y))
	for x: int in range(-ring, ring + 1):
		cells.append(centre + Vector2i(x, ring))
	return cells
