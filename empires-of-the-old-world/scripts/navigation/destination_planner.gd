class_name DestinationPlanner
extends RefCounted
## Gives every unit of a move order its own destination cell around the target
## (the "Compact" arrangement of NAVIGATION.md §6), so a group never fights over
## one cell. Units are grouped by region: when the target is unreachable from a
## unit's region, the group gets the reachable cells nearest to the target.
## Assignment keeps the group's shape: the slots and the units are both ordered
## along the direction of travel (leading units take the far side of the
## target), so arriving units do not have to cross the ones already there.
## Deterministic: candidates are chosen by (distance², y, x); ties in the
## ordering are broken by the perpendicular coordinate, then id / cell.

## Radius of the precomputed candidate table; farther cells use a ring scan.
const TABLE_RADIUS: int = 24

static var _offsets: Array[Vector2i] = []


## Returns entity id -> destination cell. Units without any reachable free cell are omitted.
static func plan(world: World, entities: Array[Entity], target: Vector2i) -> Dictionary[int, Vector2i]:
	var result: Dictionary[int, Vector2i] = {}
	var members: Dictionary[int, bool] = {}
	var groups: Dictionary[int, Array] = {}
	for entity: Entity in entities:
		members[entity.id] = true
		var region: int = world.regions.region_of(entity.locomotion.planning_cell(entity.get_cell()))
		if not groups.has(region):
			groups[region] = []
		groups[region].append(entity)
	var region_keys: Array[int] = []
	region_keys.assign(groups.keys())
	region_keys.sort()
	for region: int in region_keys:
		var group: Array[Entity] = []
		group.assign(groups[region])
		_assign_group(world, group, region, target, members, result)
	return result


static func _assign_group(world: World, group: Array[Entity], region: int, target: Vector2i,
		members: Dictionary[int, bool], result: Dictionary[int, Vector2i]) -> void:
	if region == RegionMap.NO_REGION:
		return
	var slots: Array[Vector2i] = find_slots(world, region, target, group.size(), members)
	var direction: Vector2i = target - _centroid(group)
	if direction == Vector2i.ZERO:
		direction = Vector2i(1, 0)
	var normal: Vector2i = Vector2i(-direction.y, direction.x)
	if slots.size() < group.size():
		# Not enough room: the units nearest to the target get the slots.
		group.sort_custom(func(a: Entity, b: Entity) -> bool:
			var da: int = _distance_squared(a.get_cell(), target)
			var db: int = _distance_squared(b.get_cell(), target)
			return da < db if da != db else a.id < b.id)
		group = group.slice(0, slots.size())
	group.sort_custom(func(a: Entity, b: Entity) -> bool:
		return _ahead(a.get_cell(), b.get_cell(), direction, normal, a.id < b.id))
	slots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return _ahead(a, b, direction, normal, a.y < b.y if a.y != b.y else a.x < b.x))
	for index: int in group.size():
		result[group[index].id] = slots[index]


## Up to `count` free cells of `region`, nearest to `target` first.
static func find_slots(world: World, region: int, target: Vector2i, count: int,
		members: Dictionary[int, bool]) -> Array[Vector2i]:
	var slots: Array[Vector2i] = []
	for offset: Vector2i in _get_offsets():
		if _consider(world, region, target + offset, members, slots) and slots.size() >= count:
			return slots
	var size: Vector2i = world.map.get_size()
	var max_ring: int = maxi(size.x, size.y)
	for ring: int in range(TABLE_RADIUS + 1, max_ring + 1):
		for cell: Vector2i in _ring_cells(target, ring):
			if _consider(world, region, cell, members, slots) and slots.size() >= count:
				return slots
	return slots


static func _consider(world: World, region: int, cell: Vector2i, members: Dictionary[int, bool],
		slots: Array[Vector2i]) -> bool:
	if not world.map.in_bounds(cell) or world.regions.region_of(cell) != region:
		return false
	var owner: int = world.occupancy.destination_owner(cell)
	if owner != UnitOccupancy.NONE and not members.has(owner):
		return false
	var occupant_id: int = world.occupancy.occupant(cell)
	if occupant_id != UnitOccupancy.NONE and not members.has(occupant_id):
		var occupant: Entity = world.get_entity(occupant_id)
		if occupant == null or not occupant.locomotion.is_active():
			return false
	slots.append(cell)
	return true


## Cells at Chebyshev distance `ring`, ordered by (distance², y, x).
static func _ring_cells(centre: Vector2i, ring: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for i: int in range(-ring, ring + 1):
		cells.append(centre + Vector2i(i, -ring))
		cells.append(centre + Vector2i(i, ring))
		if absi(i) != ring:
			cells.append(centre + Vector2i(-ring, i))
			cells.append(centre + Vector2i(ring, i))
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _cell_less(a - centre, b - centre))
	return cells


static func _get_offsets() -> Array[Vector2i]:
	if _offsets.is_empty():
		for y: int in range(-TABLE_RADIUS, TABLE_RADIUS + 1):
			for x: int in range(-TABLE_RADIUS, TABLE_RADIUS + 1):
				_offsets.append(Vector2i(x, y))
		_offsets.sort_custom(_cell_less)
	return _offsets


static func _cell_less(a: Vector2i, b: Vector2i) -> bool:
	var da: int = a.x * a.x + a.y * a.y
	var db: int = b.x * b.x + b.y * b.y
	if da != db:
		return da < db
	return a.y < b.y if a.y != b.y else a.x < b.x


## Ordering along `direction` (farthest ahead first), then along `normal`.
static func _ahead(a: Vector2i, b: Vector2i, direction: Vector2i, normal: Vector2i, tie: bool) -> bool:
	var along_a: int = a.x * direction.x + a.y * direction.y
	var along_b: int = b.x * direction.x + b.y * direction.y
	if along_a != along_b:
		return along_a > along_b
	var side_a: int = a.x * normal.x + a.y * normal.y
	var side_b: int = b.x * normal.x + b.y * normal.y
	return side_a < side_b if side_a != side_b else tie


static func _centroid(group: Array[Entity]) -> Vector2i:
	var total: Vector2i = Vector2i.ZERO
	for entity: Entity in group:
		total += entity.get_cell()
	return total / maxi(group.size(), 1)


static func _distance_squared(a: Vector2i, b: Vector2i) -> int:
	var d: Vector2i = a - b
	return d.x * d.x + d.y * d.y
