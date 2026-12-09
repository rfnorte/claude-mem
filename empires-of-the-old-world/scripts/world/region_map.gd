class_name RegionMap
extends RefCounted
## Connected components of walkable cells (4-neighbourhood, which matches the
## pathfinder's "no corner cutting" diagonals). Lets navigation reject
## unreachable destinations without running A* (NAVIGATION.md §4).
## Kept up to date incrementally (F11): an obstacle that disappears joins its
## cells to the one region around it, and one that appears only clears its
## cells when a local search proves the cells around it still connect. Only a
## real split or merge (or a terrain change) pays the full recomputation on the
## next query: a full flood fill of a 128² map cost ~46 ms per felled tree.

const NO_REGION: int = 0
## Cells around a new obstacle searched for a detour before a full recompute.
const LOCAL_MARGIN: int = 2
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var _map: WorldMap
var _labels: PackedInt32Array = PackedInt32Array()
## 1 per walkable cell; kept in step with the map's change signals once built.
var _walkable: PackedByteArray = PackedByteArray()
var _region_count: int = 0
var _dirty: bool = true
## Number of full recomputations (diagnostics / tests).
var rebuilds: int = 0
## Map changes absorbed without a full recomputation (diagnostics / tests).
var local_updates: int = 0


func _init(world_map: WorldMap) -> void:
	_map = world_map
	_map.obstacle_added.connect(_on_obstacle_added)
	_map.obstacle_removed.connect(_on_obstacle_removed)
	_map.terrain_changed.connect(_on_terrain_changed)


func region_of(cell: Vector2i) -> int:
	_ensure()
	return _labels[_index(cell)] if _map.in_bounds(cell) else NO_REGION


func region_count() -> int:
	_ensure()
	return _region_count


func same_region(a: Vector2i, b: Vector2i) -> bool:
	var region: int = region_of(a)
	return region != NO_REGION and region == region_of(b)


func _on_terrain_changed(cell: Vector2i) -> void:
	_sync_walkable([cell])
	_dirty = true


# --- Incremental updates ---------------------------------------------------------------

## The obstacle's cells left the walkable area: fine unless that cut a region.
func _on_obstacle_added(obstacle: MapObstacle) -> void:
	if not obstacle.def.blocks_movement:
		return
	var cells: Array[Vector2i] = obstacle.get_cells()
	_sync_walkable(cells)
	if _dirty:
		return
	for cell: Vector2i in cells:
		_labels[_index(cell)] = NO_REGION
	var rim: Array[Vector2i] = _rim(cells)
	if rim.is_empty() or not _connected_nearby(rim, Rect2i(obstacle.origin, obstacle.def.footprint).grow(LOCAL_MARGIN)):
		_dirty = true  # a region vanished or may have split: recompute on the next query
		return
	local_updates += 1


## The obstacle's cells became walkable: they join the single region around them.
func _on_obstacle_removed(obstacle: MapObstacle) -> void:
	if not obstacle.def.blocks_movement:
		return
	_sync_walkable(obstacle.get_cells())
	if _dirty:
		return
	var cells: Array[Vector2i] = []
	for cell: Vector2i in obstacle.get_cells():
		if _map.is_walkable(cell):
			cells.append(cell)
	if cells.is_empty():
		return
	var around: Dictionary[int, bool] = {}
	for cell: Vector2i in _rim(cells):
		around[_labels[_index(cell)]] = true
	if around.size() != 1:
		_dirty = true  # an enclosed pocket (new region) or a merge of regions
		return
	var region: int = around.keys()[0]
	var pending: Array[Vector2i] = cells.duplicate()
	var progress: bool = true
	while progress and not pending.is_empty():
		progress = false
		for cell: Vector2i in pending.duplicate():
			if _touches(cell, region):
				_labels[_index(cell)] = region
				pending.erase(cell)
				progress = true
	if not pending.is_empty():
		_dirty = true  # a freed cell not connected to the region around it
		return
	local_updates += 1


## Walkable 4-neighbours of `cells` that are not in `cells`, with their labels set.
func _rim(cells: Array[Vector2i]) -> Array[Vector2i]:
	var inside: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in cells:
		inside[cell] = true
	var rim: Array[Vector2i] = []
	for cell: Vector2i in cells:
		for side: Vector2i in SIDES:
			var next: Vector2i = cell + side
			if not inside.has(next) and _map.in_bounds(next) and _labels[_index(next)] != NO_REGION and not rim.has(next):
				rim.append(next)
	return rim


## True when every rim cell reaches the first one through walkable cells inside `box`.
func _connected_nearby(rim: Array[Vector2i], box: Rect2i) -> bool:
	var seen: Dictionary[Vector2i, bool] = {rim[0]: true}
	var queue: Array[Vector2i] = [rim[0]]
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for side: Vector2i in SIDES:
			var next: Vector2i = cell + side
			if not seen.has(next) and box.has_point(next) and _map.in_bounds(next) and _labels[_index(next)] != NO_REGION:
				seen[next] = true
				queue.append(next)
	for cell: Vector2i in rim:
		if not seen.has(cell):
			return false
	return true


func _touches(cell: Vector2i, region: int) -> bool:
	for side: Vector2i in SIDES:
		var next: Vector2i = cell + side
		if _map.in_bounds(next) and _labels[_index(next)] == region:
			return true
	return false


## Copies the map's walkability of `cells` (once the cache exists).
func _sync_walkable(cells: Array[Vector2i]) -> void:
	if _walkable.is_empty():
		return
	for cell: Vector2i in cells:
		if _map.in_bounds(cell):
			_walkable[_index(cell)] = 1 if _map.is_walkable(cell) else 0


func _index(cell: Vector2i) -> int:
	return cell.y * _map.get_size().x + cell.x


# --- Full recomputation ----------------------------------------------------------------

func _ensure() -> void:
	if not _dirty:
		return
	_dirty = false
	rebuilds += 1
	var size: Vector2i = _map.get_size()
	if _walkable.size() != size.x * size.y:
		_walkable.resize(size.x * size.y)
		for y: int in size.y:
			for x: int in size.x:
				_walkable[y * size.x + x] = 1 if _map.is_walkable(Vector2i(x, y)) else 0
	# Walkable cells start unlabelled (-1); the rest are NO_REGION for good.
	_labels.resize(size.x * size.y)
	for index: int in _labels.size():
		_labels[index] = -_walkable[index]
	_region_count = 0
	var queue: PackedInt32Array = PackedInt32Array()
	queue.resize(_labels.size())
	for start: int in _labels.size():
		if _labels[start] == -1:
			_region_count += 1
			_flood(start, size.x, queue)


## Labels the component of `start` with the current region number. `queue` is
## a scratch buffer as large as the map (a cell enters it once).
func _flood(start: int, width: int, queue: PackedInt32Array) -> void:
	var total: int = _labels.size()
	var region: int = _region_count
	_labels[start] = region
	queue[0] = start
	var head: int = 0
	var tail: int = 1
	while head < tail:
		var index: int = queue[head]
		head += 1
		var x: int = index % width
		if x > 0 and _labels[index - 1] == -1:
			_labels[index - 1] = region
			queue[tail] = index - 1
			tail += 1
		if x < width - 1 and _labels[index + 1] == -1:
			_labels[index + 1] = region
			queue[tail] = index + 1
			tail += 1
		if index >= width and _labels[index - width] == -1:
			_labels[index - width] = region
			queue[tail] = index - width
			tail += 1
		if index + width < total and _labels[index + width] == -1:
			_labels[index + width] = region
			queue[tail] = index + width
			tail += 1
