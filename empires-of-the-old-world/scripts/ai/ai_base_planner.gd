class_name AIBasePlanner
extends RefCounted
## Where an AI puts a building (AI.md §5): the nearest valid origin in rings
## around an anchor, between a minimum and a maximum distance, that passes
## PlacementRules (the same check as the player's) and keeps a free walkable
## corridor around a footprint that blocks movement, so the base never walls
## its own villagers in.
## Bounded: every other cell of each ring is a candidate (a footprint is at
## least 2 wide, so nothing that fits is skipped for long) and at most
## MAX_CANDIDATES of them reach PlacementRules per call. The cheap filters
## (planned footprints, corridor) do not count: a full inner base must not use
## up the budget before the outer rings are reached (seen in the soak: a Hard
## base with ~35 buildings found "no room" for its archery range for 6 minutes).

const MAX_CANDIDATES: int = 360
## Free ring (cells) kept around a planned building.
const CORRIDOR: int = 1


## Origin for `def_id` around `anchor` (NO_CELL when nothing fits).
static func find_origin(world: World, player_id: int, def_id: StringName, anchor: Vector2i,
		min_distance: int, max_distance: int, planned: Array[Rect2i] = []) -> Vector2i:
	var def: BuildingDef = world.building_def_for(player_id, def_id)
	if def == null:
		return Locomotion.NO_CELL
	var tested: int = 0
	var centre: Vector2i = anchor - def.footprint / 2
	for ring: int in range(min_distance, max_distance + 1):
		for origin: Vector2i in _ring(centre, ring):
			if _overlaps(Rect2i(origin, def.footprint).grow(CORRIDOR), planned) \
					or not _corridor_free(world, Rect2i(origin, def.footprint).grow(CORRIDOR if def.blocks_movement else 0)):
				continue
			tested += 1
			if tested > MAX_CANDIDATES:
				return Locomotion.NO_CELL
			if PlacementRules.check(world, player_id, def, origin) == PlacementRules.OK:
				return origin
	return Locomotion.NO_CELL


## True when `area` meets a footprint placed earlier in the same decision.
static func _overlaps(area: Rect2i, planned: Array[Rect2i]) -> bool:
	for rect: Rect2i in planned:
		if area.intersects(rect):
			return true
	return false


## Every cell of `area` is on the map and walkable (fields do not block).
static func _corridor_free(world: World, area: Rect2i) -> bool:
	if not world.map.in_bounds(area.position) or not world.map.in_bounds(area.end - Vector2i.ONE):
		return false
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			if not world.map.is_walkable(Vector2i(x, y)):
				return false
	return true


## Cells at Chebyshev distance `ring` from `centre`, sides interleaved so the
## first candidates spread around the anchor instead of filling one side.
static func _ring(centre: Vector2i, ring: int) -> Array[Vector2i]:
	if ring == 0:
		return [centre]
	var cells: Array[Vector2i] = []
	for offset: int in range(-ring, ring, 2):
		cells.append(centre + Vector2i(offset, -ring))
		cells.append(centre + Vector2i(ring, offset))
		cells.append(centre + Vector2i(-offset, ring))
		cells.append(centre + Vector2i(-ring, -offset))
	return cells
