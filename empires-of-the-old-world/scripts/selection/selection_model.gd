class_name SelectionModel
extends RefCounted
## The player's selected units or building and control groups 1-9
## (TECHNICAL_ARCHITECTURE §8). Units and a building are never selected
## together. Presentation state: not part of the simulation and not saved.

signal changed

const MAX_SELECTED: int = 60
const GROUP_COUNT: int = 9

var _ids: PackedInt32Array = PackedInt32Array()
var _groups: Dictionary[int, PackedInt32Array] = {}
var _building: int = 0


func get_ids() -> PackedInt32Array:
	return _ids.duplicate()


func count() -> int:
	return _ids.size()


func is_empty() -> bool:
	return _ids.is_empty()


func has(unit_id: int) -> bool:
	return _ids.has(unit_id)


## Selected building (0 = none).
func get_building() -> int:
	return _building


## Selects one building (any owner, for inspection); clears the units.
func select_building(building_id: int) -> void:
	if building_id == _building and _ids.is_empty():
		return
	_ids = PackedInt32Array()
	_building = maxi(building_id, 0)
	changed.emit()


## Replaces the selection (duplicates removed, at most MAX_SELECTED, input order kept).
func set_ids(unit_ids: PackedInt32Array) -> void:
	var result: PackedInt32Array = PackedInt32Array()
	for unit_id: int in unit_ids:
		if result.size() >= MAX_SELECTED:
			break
		if unit_id > 0 and not result.has(unit_id):
			result.append(unit_id)
	if result == _ids and (_building == 0 or result.is_empty()):
		return
	_ids = result
	if not result.is_empty():
		_building = 0
	changed.emit()


func add_ids(unit_ids: PackedInt32Array) -> void:
	var merged: PackedInt32Array = _ids.duplicate()
	merged.append_array(unit_ids)
	set_ids(merged)


## Adds the unit, or removes it when already selected (Shift+click).
func toggle(unit_id: int) -> void:
	var updated: PackedInt32Array = _ids.duplicate()
	if updated.has(unit_id):
		updated.remove_at(updated.find(unit_id))
	else:
		updated.append(unit_id)
	set_ids(updated)


func clear() -> void:
	if _building != 0:
		_building = 0
		if _ids.is_empty():
			changed.emit()
	set_ids(PackedInt32Array())


func assign_group(group: int) -> void:
	if group >= 1 and group <= GROUP_COUNT:
		_groups[group] = _ids.duplicate()


func get_group(group: int) -> PackedInt32Array:
	var members: PackedInt32Array = _groups.get(group, PackedInt32Array())
	return members.duplicate()


## Copy of the non-empty control groups (F10: saved with the match).
func get_groups() -> Dictionary[int, PackedInt32Array]:
	var result: Dictionary[int, PackedInt32Array] = {}
	for group: int in _groups:
		if not _groups[group].is_empty():
			result[group] = _groups[group].duplicate()
	return result


## Replaces the control groups (F10: a loaded match); groups outside 1..GROUP_COUNT are dropped.
func set_groups(groups: Dictionary[int, PackedInt32Array]) -> void:
	_groups.clear()
	for group: int in groups:
		if group >= 1 and group <= GROUP_COUNT:
			_groups[group] = groups[group].duplicate()


## Selects the group; false when it is empty.
func recall_group(group: int) -> bool:
	var members: PackedInt32Array = get_group(group)
	if members.is_empty():
		return false
	set_ids(members)
	return true


## Drops units that no longer exist (or belong to someone else) from the selection and groups.
func prune(world: World, player: int) -> void:
	for group: int in _groups.keys():
		_groups[group] = _alive(world, player, _groups[group])
	if _building != 0 and world.get_building(_building) == null:
		clear()
	set_ids(_alive(world, player, _ids))


static func _alive(world: World, player: int, unit_ids: PackedInt32Array) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	for unit_id: int in unit_ids:
		var entity: Entity = world.get_entity(unit_id)
		if entity != null and entity.owner == player:
			result.append(unit_id)
	return result
