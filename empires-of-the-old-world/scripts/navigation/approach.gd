class_name Approach
extends RefCounted
## Work positions around map objects (ECONOMY.md §3): the cell a unit stands on
## to gather from, build or deposit at an object whose footprint is `rect`.
## Next to the footprint (8-neighbourhood) by default, inside it for objects
## worked from within (farms). Deterministic: nearest to the unit, ties by y, x.

const NO_CELL: Vector2i = Locomotion.NO_CELL


## True when a unit on `cell` can work on the object covering `rect`.
static func is_at(rect: Rect2i, cell: Vector2i, inside: bool) -> bool:
	if inside:
		return rect.has_point(cell)
	return not rect.has_point(cell) and rect.grow(1).has_point(cell)


## Best free work cell for `entity`, or NO_CELL. The unit's own cell wins when it
## is already a work position.
static func work_cell(world: World, entity: Entity, rect: Rect2i, inside: bool) -> Vector2i:
	var from: Vector2i = entity.locomotion.planning_cell(entity.get_cell())
	if is_at(rect, from, inside) and _usable(world, entity, from, -1):
		return from
	var region: int = world.regions.region_of(from)
	var best: Vector2i = NO_CELL
	var best_distance: int = 0
	for cell: Vector2i in candidates(rect, inside):
		if not _usable(world, entity, cell, region):
			continue
		var distance: int = (cell - from).length_squared()
		if best == NO_CELL or distance < best_distance:
			best = cell
			best_distance = distance
	return best


## Work cells of `rect` in row order (inside: the footprint; otherwise its border ring).
static func candidates(rect: Rect2i, inside: bool) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var area: Rect2i = rect if inside else rect.grow(1)
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var cell: Vector2i = Vector2i(x, y)
			if inside or not rect.has_point(cell):
				cells.append(cell)
	return cells


## Walkable, not held or reserved by another unit and (region >= 0) in the unit's region.
static func _usable(world: World, entity: Entity, cell: Vector2i, region: int) -> bool:
	if not world.map.is_walkable(cell):
		return false
	var occupant: int = world.occupancy.occupant(cell)
	var reserved: int = world.occupancy.destination_owner(cell)
	if (occupant != UnitOccupancy.NONE and occupant != entity.id) or (reserved != UnitOccupancy.NONE and reserved != entity.id):
		return false
	return region < 0 or region == RegionMap.NO_REGION or world.regions.region_of(cell) == region
