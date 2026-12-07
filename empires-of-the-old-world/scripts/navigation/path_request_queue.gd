class_name PathRequestQueue
extends RefCounted
## FIFO of units waiting for a path (NAVIGATION.md §5). The budget is a number
## of requests per tick, not milliseconds (ADR-021): a time budget would make
## the result depend on the machine's speed and break determinism.

var _queue: Array[int] = []
var _queued: Dictionary[int, bool] = {}


func push(entity_id: int) -> void:
	if not _queued.has(entity_id):
		_queued[entity_id] = true
		_queue.append(entity_id)


## Removes and returns up to `count` ids, oldest first.
func pop_batch(count: int) -> Array[int]:
	var taken: int = mini(count, _queue.size())
	var batch: Array[int] = _queue.slice(0, taken)
	_queue = _queue.slice(taken)
	for entity_id: int in batch:
		_queued.erase(entity_id)
	return batch


func has(entity_id: int) -> bool:
	return _queued.has(entity_id)


func size() -> int:
	return _queue.size()


## Pending ids in service order (saved with the match).
func ids() -> Array[int]:
	return _queue.duplicate()


func clear() -> void:
	_queue.clear()
	_queued.clear()
