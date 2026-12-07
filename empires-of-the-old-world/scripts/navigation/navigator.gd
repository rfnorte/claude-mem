class_name Navigator
extends RefCounted
## Navigation services of a match: the A* grid, the path request queue and the
## order lifecycle of a unit's movement (new destination, arrival, queued
## targets, giving up). Used by the movement systems and the order handlers.

const NO_CELL: Vector2i = Locomotion.NO_CELL
const DEFAULT_BUDGET: int = 16
const MAX_QUEUED_TARGETS: int = 16
## A detour around a blocking unit is accepted when not longer than this factor
## of the remaining path (plus DETOUR_SLACK cells); otherwise the unit keeps waiting.
const DETOUR_FACTOR: int = 2
const DETOUR_SLACK: int = 8

var grid: NavGrid
var requests: PathRequestQueue = PathRequestQueue.new()
## Path requests served per tick (count-based for determinism, ADR-021).
var budget_per_tick: int = DEFAULT_BUDGET

# Diagnostics (not simulation state).
var paths_computed: int = 0
var paths_failed: int = 0
var path_usec_total: int = 0
var path_usec_max: int = 0
var last_tick_paths: int = 0
var last_tick_usec: int = 0


func _init(world: World) -> void:
	grid = NavGrid.new(world.map)


## Gives `entity` a new destination (replacing its current order) and queues its path.
func order_move(world: World, entity: Entity, destination: Vector2i, queued: Array[Vector2i] = []) -> void:
	var loco: Locomotion = entity.locomotion
	world.occupancy.release_destination(loco.destination, entity.id)
	loco.clear_order()
	loco.queued_targets = queued
	loco.destination = destination
	world.occupancy.set_destination(destination, entity.id)
	request_path(entity)


## Walks `entity` to a work position of the object covering `rect` (Approach).
## True when it is already there or a path was requested; false when no
## position is free or reachable now.
func order_approach(world: World, entity: Entity, rect: Rect2i, inside: bool) -> bool:
	var cell: Vector2i = Approach.work_cell(world, entity, rect, inside)
	if cell == NO_CELL:
		return false
	if cell == entity.get_cell() and not entity.locomotion.stepping:
		stop(world, entity)
		return true
	order_move(world, entity, cell)
	return true


## Appends a target executed after the current order (Shift-queue).
func queue_target(entity: Entity, target: Vector2i) -> bool:
	var loco: Locomotion = entity.locomotion
	if loco.queued_targets.size() >= MAX_QUEUED_TARGETS:
		return false
	loco.queued_targets.append(target)
	return true


func request_path(entity: Entity) -> void:
	entity.locomotion.status = Locomotion.Status.PATH_PENDING
	requests.push(entity.id)


## Cancels every order; a step in progress is still finished by the MovementSystem.
func stop(world: World, entity: Entity) -> void:
	world.occupancy.release_destination(entity.locomotion.destination, entity.id)
	entity.locomotion.clear_order()


## Called when the path is exhausted: next queued target, or idle.
func arrive(world: World, entity: Entity) -> void:
	var loco: Locomotion = entity.locomotion
	while not loco.queued_targets.is_empty():
		var target: Vector2i = loco.queued_targets.pop_front()
		var plan: Dictionary[int, Vector2i] = DestinationPlanner.plan(world, [entity], target)
		if plan.has(entity.id):
			order_move(world, entity, plan[entity.id], loco.queued_targets.duplicate())
			return
	stop(world, entity)
	world.add_stat(&"arrivals")
	world.push_event(&"unit_arrived", {"unit": entity.id})


## No progress for too long: the unit stops where it is (NAVIGATION.md §5, "UnitStuck").
func give_up(world: World, entity: Entity) -> void:
	stop(world, entity)
	world.add_stat(&"give_ups")
	world.push_event(&"unit_stuck", {"unit": entity.id, "cell": [entity.get_cell().x, entity.get_cell().y]})


## Serves up to budget_per_tick queued requests, oldest first.
func process_requests(world: World) -> void:
	var started: int = Time.get_ticks_usec()
	last_tick_paths = 0
	for entity_id: int in requests.pop_batch(budget_per_tick):
		var entity: Entity = world.get_entity(entity_id)
		if entity == null or entity.locomotion.status != Locomotion.Status.PATH_PENDING:
			continue
		var path_started: int = Time.get_ticks_usec()
		_compute_path(world, entity)
		var elapsed: int = Time.get_ticks_usec() - path_started
		path_usec_total += elapsed
		path_usec_max = maxi(path_usec_max, elapsed)
		last_tick_paths += 1
	last_tick_usec = Time.get_ticks_usec() - started


func _compute_path(world: World, entity: Entity) -> void:
	var loco: Locomotion = entity.locomotion
	if not world.map.is_walkable(loco.destination) and not _replan_destination(world, entity):
		return
	var from: Vector2i = loco.planning_cell(entity.get_cell())
	var avoid: Vector2i = loco.avoid_cell
	loco.avoid_cell = NO_CELL
	var path: Array[Vector2i] = grid.find_path(from, loco.destination, avoid)
	paths_computed += 1
	if avoid != NO_CELL and not loco.path.is_empty() \
			and (path.is_empty() or path.size() > (loco.path.size() + 1) * DETOUR_FACTOR + DETOUR_SLACK):
		world.add_stat(&"detours_rejected")
		loco.status = Locomotion.Status.WAITING
		return
	if path.is_empty():
		paths_failed += 1
		world.add_stat(&"paths_failed")
		give_up(world, entity)
		return
	path.pop_front()
	loco.path = path
	loco.status = Locomotion.Status.FOLLOWING
	loco.wait_ticks = 0


## The destination became unwalkable (obstacle placed): pick the nearest valid cell.
func _replan_destination(world: World, entity: Entity) -> bool:
	var loco: Locomotion = entity.locomotion
	world.occupancy.release_destination(loco.destination, entity.id)
	var plan: Dictionary[int, Vector2i] = DestinationPlanner.plan(world, [entity], loco.destination)
	if not plan.has(entity.id):
		give_up(world, entity)
		return false
	loco.destination = plan[entity.id]
	world.occupancy.set_destination(loco.destination, entity.id)
	world.add_stat(&"destinations_replanned")
	return true
