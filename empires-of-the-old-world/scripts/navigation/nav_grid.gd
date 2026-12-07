class_name NavGrid
extends RefCounted
## A* over the map's cells (NAVIGATION.md §2), backed by AStarGrid2D.
## Solid = not walkable (terrain or blocking obstacle); weight = terrain move_cost.
## Diagonals only when both orthogonal neighbours are free (no corner cutting),
## so reachability matches the 4-connected RegionMap. Kept in sync with the
## map's change signals. Units are not solid here: they are handled by the
## dynamic reservations (UnitOccupancy) and the MovementSystem.

const NO_CELL: Vector2i = Vector2i(-1, -1)

var _map: WorldMap
var _astar: AStarGrid2D = AStarGrid2D.new()


func _init(world_map: WorldMap) -> void:
	_map = world_map
	_astar.region = Rect2i(Vector2i.ZERO, _map.get_size())
	_astar.cell_size = Vector2.ONE
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.jumping_enabled = false
	_astar.update()
	var size: Vector2i = _map.get_size()
	for y: int in size.y:
		for x: int in size.x:
			refresh_cell(Vector2i(x, y))
	_map.obstacle_added.connect(_on_obstacle_changed)
	_map.obstacle_removed.connect(_on_obstacle_changed)
	_map.terrain_changed.connect(refresh_cell)


func refresh_cell(cell: Vector2i) -> void:
	var walkable: bool = _map.is_walkable(cell)
	_astar.set_point_solid(cell, not walkable)
	if walkable:
		_astar.set_point_weight_scale(cell, _map.move_cost(cell))


func is_solid(cell: Vector2i) -> bool:
	return not _astar.is_in_boundsv(cell) or _astar.is_point_solid(cell)


## Cells from `from` (included) to `to` (included); empty when unreachable.
## `avoid` is treated as solid for this query only (dynamic detour around a
## blocking unit). A start cell that became solid is still a valid start.
func find_path(from: Vector2i, to: Vector2i, avoid: Vector2i = NO_CELL) -> Array[Vector2i]:
	if not _astar.is_in_boundsv(from) or not _astar.is_in_boundsv(to) or _astar.is_point_solid(to):
		return []
	var start_solid: bool = _astar.is_point_solid(from)
	var use_avoid: bool = avoid != NO_CELL and avoid != to and avoid != from and _astar.is_in_boundsv(avoid) \
			and not _astar.is_point_solid(avoid)
	if start_solid:
		_astar.set_point_solid(from, false)
	if use_avoid:
		_astar.set_point_solid(avoid, true)
	var path: Array[Vector2i] = _astar.get_id_path(from, to)
	if use_avoid:
		_astar.set_point_solid(avoid, false)
	if start_solid:
		_astar.set_point_solid(from, true)
	return path


func _on_obstacle_changed(obstacle: MapObstacle) -> void:
	for cell: Vector2i in obstacle.get_cells():
		refresh_cell(cell)
