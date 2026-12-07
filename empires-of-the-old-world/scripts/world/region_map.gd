class_name RegionMap
extends RefCounted
## Connected components of walkable cells (4-neighbourhood, which matches the
## pathfinder's "no corner cutting" diagonals). Lets navigation reject
## unreachable destinations without running A* (NAVIGATION.md §4).
## Recomputed lazily after the static map changes.

const NO_REGION: int = 0

var _map: WorldMap
var _labels: PackedInt32Array = PackedInt32Array()
var _region_count: int = 0
var _dirty: bool = true
## Number of full recomputations (diagnostics / tests).
var rebuilds: int = 0


func _init(world_map: WorldMap) -> void:
	_map = world_map
	_map.obstacle_added.connect(_mark_dirty.unbind(1))
	_map.obstacle_removed.connect(_mark_dirty.unbind(1))
	_map.terrain_changed.connect(_mark_dirty.unbind(1))


func region_of(cell: Vector2i) -> int:
	_ensure()
	return _labels[cell.y * _map.get_size().x + cell.x] if _map.in_bounds(cell) else NO_REGION


func region_count() -> int:
	_ensure()
	return _region_count


func same_region(a: Vector2i, b: Vector2i) -> bool:
	var region: int = region_of(a)
	return region != NO_REGION and region == region_of(b)


func _mark_dirty() -> void:
	_dirty = true


func _ensure() -> void:
	if not _dirty:
		return
	_dirty = false
	rebuilds += 1
	var size: Vector2i = _map.get_size()
	_labels.resize(size.x * size.y)
	_labels.fill(NO_REGION)
	_region_count = 0
	var queue: PackedInt32Array = PackedInt32Array()
	for start: int in _labels.size():
		if _labels[start] != NO_REGION or not _map.is_walkable(Vector2i(start % size.x, start / size.x)):
			continue
		_region_count += 1
		_labels[start] = _region_count
		queue.clear()
		queue.append(start)
		var head: int = 0
		while head < queue.size():
			var index: int = queue[head]
			head += 1
			var x: int = index % size.x
			var y: int = index / size.x
			_visit(x - 1, y, size, queue)
			_visit(x + 1, y, size, queue)
			_visit(x, y - 1, size, queue)
			_visit(x, y + 1, size, queue)


func _visit(x: int, y: int, size: Vector2i, queue: PackedInt32Array) -> void:
	if x < 0 or y < 0 or x >= size.x or y >= size.y:
		return
	var index: int = y * size.x + x
	if _labels[index] == NO_REGION and _map.is_walkable(Vector2i(x, y)):
		_labels[index] = _region_count
		queue.append(index)
