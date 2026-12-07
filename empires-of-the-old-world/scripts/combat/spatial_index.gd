class_name SpatialIndex
extends RefCounted
## Units bucketed by square blocks of cells, rebuilt once per tick by the
## CombatSystem (performance.md: neighbour queries never scan every unit).
## Derived data: not saved. Within a bucket units keep ascending id order.

const BLOCK: int = 4

var _columns: int
var _rows: int
var _buckets: Array[Array] = []
## Buckets filled by the last rebuild (only those are cleared next time).
var _used: PackedInt32Array = PackedInt32Array()


func _init(map_size: Vector2i) -> void:
	_columns = maxi(1, ceili(map_size.x / float(BLOCK)))
	_rows = maxi(1, ceili(map_size.y / float(BLOCK)))
	_buckets.resize(_columns * _rows)
	for i: int in _buckets.size():
		var bucket: Array[Entity] = []
		_buckets[i] = bucket


func rebuild(entities: Array[Entity]) -> void:
	for index: int in _used:
		_buckets[index].clear()
	_used.clear()
	for entity: Entity in entities:
		var index: int = _index_of(entity.position)
		var bucket: Array = _buckets[index]
		if bucket.is_empty():
			_used.append(index)
		bucket.append(entity)


## Buckets that may hold units within `radius` of `centre`, row by row (the
## caller filters by distance; reading them never copies the units).
func buckets_near(centre: Vector2, radius: float) -> Array[Array]:
	var found: Array[Array] = []
	var low: Vector2i = _block_of(centre - Vector2(radius, radius))
	var high: Vector2i = _block_of(centre + Vector2(radius, radius))
	for by: int in range(low.y, high.y + 1):
		for bx: int in range(low.x, high.x + 1):
			var bucket: Array = _buckets[by * _columns + bx]
			if not bucket.is_empty():
				found.append(bucket)
	return found


func _block_of(point: Vector2) -> Vector2i:
	return Vector2i(clampi(floori(point.x / BLOCK), 0, _columns - 1), clampi(floori(point.y / BLOCK), 0, _rows - 1))


func _index_of(point: Vector2) -> int:
	var block: Vector2i = _block_of(point)
	return block.y * _columns + block.x
