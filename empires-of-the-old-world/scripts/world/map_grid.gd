class_name MapGrid
extends RefCounted
## Dense per-cell storage of the logical (cartesian) map: terrain index and
## occupant id. Knows nothing about rules or rendering (see WorldMap, IsoMath).
## Cell (x, y): x grows to the lower-right and y to the lower-left on screen.

const NO_OCCUPANT: int = 0

var size: Vector2i
var _terrain: PackedByteArray = PackedByteArray()
var _occupant: PackedInt32Array = PackedInt32Array()


func _init(map_size: Vector2i, default_terrain: int = 0) -> void:
	assert(map_size.x > 0 and map_size.y > 0, "map size must be positive")
	assert(default_terrain >= 0 and default_terrain < 256, "terrain index must fit in a byte")
	size = map_size
	_terrain.resize(size.x * size.y)
	_terrain.fill(default_terrain)
	_occupant.resize(size.x * size.y)
	_occupant.fill(NO_OCCUPANT)


func cell_count() -> int:
	return size.x * size.y


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


func index_of(cell: Vector2i) -> int:
	return cell.y * size.x + cell.x


func cell_of(index: int) -> Vector2i:
	return Vector2i(index % size.x, index / size.x)


func get_terrain(cell: Vector2i) -> int:
	return _terrain[index_of(cell)]


func set_terrain(cell: Vector2i, terrain_index: int) -> void:
	_terrain[index_of(cell)] = terrain_index


func get_occupant(cell: Vector2i) -> int:
	return _occupant[index_of(cell)]


func set_occupant(cell: Vector2i, occupant_id: int) -> void:
	_occupant[index_of(cell)] = occupant_id


func is_occupied(cell: Vector2i) -> bool:
	return _occupant[index_of(cell)] != NO_OCCUPANT


func terrain_bytes() -> PackedByteArray:
	return _terrain.duplicate()


func occupant_ids() -> PackedInt32Array:
	return _occupant.duplicate()


func load_terrain_bytes(bytes: PackedByteArray) -> bool:
	if bytes.size() != _terrain.size():
		return false
	_terrain = bytes.duplicate()
	return true
