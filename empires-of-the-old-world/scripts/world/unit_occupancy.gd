class_name UnitOccupancy
extends RefCounted
## Cell reservations of units (ADR-019): each cell holds at most one unit
## (`occupant`: the unit standing on it or stepping into it) and at most one
## destination owner (`destination`: the unit that will stop there). Static
## obstacles live in WorldMap; this is the dynamic layer. Derived state: it is
## rebuilt from the entities after loading a save.

const NONE: int = 0

var size: Vector2i
var _occupant: PackedInt32Array = PackedInt32Array()
var _destination: PackedInt32Array = PackedInt32Array()


func _init(map_size: Vector2i) -> void:
	size = map_size
	_occupant.resize(size.x * size.y)
	_occupant.fill(NONE)
	_destination.resize(size.x * size.y)
	_destination.fill(NONE)


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


func occupant(cell: Vector2i) -> int:
	return _occupant[cell.y * size.x + cell.x] if in_bounds(cell) else NONE


func destination_owner(cell: Vector2i) -> int:
	return _destination[cell.y * size.x + cell.x] if in_bounds(cell) else NONE


func is_free(cell: Vector2i) -> bool:
	return occupant(cell) == NONE


func set_occupant(cell: Vector2i, unit_id: int) -> void:
	_occupant[cell.y * size.x + cell.x] = unit_id


## Clears the cell only if `unit_id` holds it (another unit may already have it).
func release_occupant(cell: Vector2i, unit_id: int) -> void:
	if in_bounds(cell) and occupant(cell) == unit_id:
		set_occupant(cell, NONE)


func set_destination(cell: Vector2i, unit_id: int) -> void:
	_destination[cell.y * size.x + cell.x] = unit_id


func release_destination(cell: Vector2i, unit_id: int) -> void:
	if in_bounds(cell) and destination_owner(cell) == unit_id:
		set_destination(cell, NONE)


func occupied_count() -> int:
	return _occupant.size() - _occupant.count(NONE)


func clear() -> void:
	_occupant.fill(NONE)
	_destination.fill(NONE)
