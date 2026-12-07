class_name ProjectileList
extends RefCounted
## The missiles in flight of a match, in id order, with their id sequence
## (part of the saved state since F5).

signal projectile_added(projectile: Projectile)
signal projectile_removed(projectile: Projectile)

var _items: Array[Projectile] = []
var _next_id: int = 1


func add(def: UnitDef, owner: int, from: Vector2, to: Vector2) -> Projectile:
	var projectile: Projectile = Projectile.new(_next_id, def, owner, from, to)
	_next_id += 1
	_items.append(projectile)
	projectile_added.emit(projectile)
	return projectile


## Removes every projectile in `done` (a subset of the list), keeping the order.
func remove_all(done: Array[Projectile]) -> void:
	if done.is_empty():
		return
	var kept: Array[Projectile] = []
	for projectile: Projectile in _items:
		if not done.has(projectile):
			kept.append(projectile)
	_items = kept
	for projectile: Projectile in done:
		projectile_removed.emit(projectile)


## In id order. Read-only view: do not modify the array.
func get_all() -> Array[Projectile]:
	return _items


func size() -> int:
	return _items.size()


func to_dict() -> Dictionary:
	var list: Array[Dictionary] = []
	for projectile: Projectile in _items:
		list.append(projectile.to_dict())
	return {"next_id": _next_id, "list": list}


## Restores the saved list (absent before v3). False when an entry is invalid.
func load_dict(data: Dictionary, unit_defs: DefCatalog) -> bool:
	_items.clear()
	for entry: Variant in data.get("list", []):
		var projectile_data: Dictionary = entry
		var projectile: Projectile = Projectile.from_dict(projectile_data, unit_defs)
		if projectile == null:
			return false
		_items.append(projectile)
	_items.sort_custom(func(a: Projectile, b: Projectile) -> bool: return a.id < b.id)
	var next_value: int = data.get("next_id", 1)
	var after_last: int = _items[_items.size() - 1].id + 1 if not _items.is_empty() else 1
	_next_id = maxi(next_value, after_last)
	return true
