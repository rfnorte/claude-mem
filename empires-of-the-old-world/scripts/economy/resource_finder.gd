class_name ResourceFinder
extends RefCounted
## Queries of the economy (ECONOMY.md §3): which sources a player may gather
## from, the nearest source of a type around a cell and the nearest drop-off.
## Deterministic: candidates are compared by distance, then by id.


## True when `player` may gather from the map object `object_id` now: a natural
## source with something left, or an own finished farm.
static func source_usable(world: World, player: int, object_id: int) -> bool:
	var obstacle: MapObstacle = world.map.get_obstacle(object_id)
	if obstacle == null or not obstacle.def.is_resource() or world.resource_left(object_id) <= 0:
		return false
	var building: Building = world.get_building(object_id)
	return building == null or (building.owner == player and building.complete)


## Nearest usable source of `resource_type` whose origin lies within `radius`
## cells (Chebyshev) of `around` (other than `exclude_id`), skipping sources whose gatherer count
## (`gatherers`: object id -> workers) reached their max_gatherers. 0 when none.
static func nearest_source(world: World, player: int, resource_type: StringName, around: Vector2i, radius: int,
		gatherers: Dictionary[int, int], exclude_id: int = 0) -> int:
	var best_id: int = 0
	var best_distance: float = INF
	var seen: Dictionary[int, bool] = {}
	for y: int in range(around.y - radius, around.y + radius + 1):
		for x: int in range(around.x - radius, around.x + radius + 1):
			var obstacle: MapObstacle = world.map.get_obstacle_at(Vector2i(x, y))
			if obstacle == null or obstacle.id == exclude_id or seen.has(obstacle.id):
				continue
			seen[obstacle.id] = true
			if obstacle.def.resource_type != resource_type or not source_usable(world, player, obstacle.id):
				continue
			if obstacle.def.max_gatherers > 0 and gatherers.get(obstacle.id, 0) >= obstacle.def.max_gatherers:
				continue
			var distance: float = _centre(obstacle.origin, obstacle.def.footprint).distance_squared_to(Vector2(around) + Vector2(0.5, 0.5))
			if distance < best_distance or (distance == best_distance and obstacle.id < best_id):
				best_id = obstacle.id
				best_distance = distance
	return best_id


## Nearest finished own building accepting `resource_type`; null when none.
static func nearest_dropoff(world: World, player: int, resource_type: StringName, from: Vector2) -> Building:
	var best: Building = null
	var best_distance: float = INF
	for building: Building in world.get_buildings():
		if building.owner != player or not building.accepts(resource_type):
			continue
		var distance: float = building.centre().distance_squared_to(from)
		if distance < best_distance:
			best = building
			best_distance = distance
	return best


## Workers currently assigned to each map object (object id -> count).
static func gatherer_counts(world: World) -> Dictionary[int, int]:
	var counts: Dictionary[int, int] = {}
	for entity: Entity in world.get_entities():
		var work: Work = entity.work
		if work.task == Work.Task.GATHER and work.target_id > 0:
			counts[work.target_id] = counts.get(work.target_id, 0) + 1
	return counts


static func _centre(origin: Vector2i, footprint: Vector2i) -> Vector2:
	return Vector2(origin) + Vector2(footprint) * 0.5
