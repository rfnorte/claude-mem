class_name EntityTags
extends RefCounted
## Names given by a mission to groups of units and buildings (F9, save v6):
## "rebel_camp", "hero.harald"... so conditions and actions can refer to what
## the mission placed or spawned. Ids are kept after death (a tag remembers it
## had members); queries return only what still exists. Units and buildings
## have separate id spaces, so they are listed apart.

## tag -> ids of units / buildings ever given the tag, in the order tagged.
var _units: Dictionary[StringName, PackedInt32Array] = {}
var _buildings: Dictionary[StringName, PackedInt32Array] = {}


func tag_unit(tag: StringName, unit_id: int) -> void:
	_append(_units, tag, unit_id)


func tag_building(tag: StringName, building_id: int) -> void:
	_append(_buildings, tag, building_id)


## The tag was given to something at some point (even if it is all gone now).
func has_tag(tag: StringName) -> bool:
	return _units.has(tag) or _buildings.has(tag)


func get_tags() -> Array[StringName]:
	var names: Array[StringName] = []
	for tag: StringName in _units:
		names.append(tag)
	for tag: StringName in _buildings:
		if not names.has(tag):
			names.append(tag)
	names.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return names


## Living units with the tag, in the order they were tagged.
func units(world: World, tag: StringName) -> Array[Entity]:
	var found: Array[Entity] = []
	for unit_id: int in _units.get(tag, PackedInt32Array()):
		var entity: Entity = world.get_entity(unit_id)
		if entity != null and entity.hp > 0:
			found.append(entity)
	return found


## Standing buildings with the tag, in the order they were tagged.
func buildings(world: World, tag: StringName) -> Array[Building]:
	var found: Array[Building] = []
	for building_id: int in _buildings.get(tag, PackedInt32Array()):
		var building: Building = world.get_building(building_id)
		if building != null:
			found.append(building)
	return found


## Units and buildings with the tag that still exist.
func alive_count(world: World, tag: StringName) -> int:
	return units(world, tag).size() + buildings(world, tag).size()


## Saved as sorted [tag, [ids]] pairs so the same state always writes the same data.
func to_dict() -> Dictionary:
	return {"units": _pairs(_units), "buildings": _pairs(_buildings)}


## Null when the data is malformed.
static func from_dict(data: Dictionary) -> EntityTags:
	var tags: EntityTags = EntityTags.new()
	if not _load_pairs(data.get("units", []), tags._units) or not _load_pairs(data.get("buildings", []), tags._buildings):
		return null
	return tags


static func _append(lists: Dictionary[StringName, PackedInt32Array], tag: StringName, id: int) -> void:
	assert(not tag.is_empty(), "empty tag")
	var ids: PackedInt32Array = lists.get(tag, PackedInt32Array())
	if not ids.has(id):
		ids.append(id)
	lists[tag] = ids


static func _pairs(lists: Dictionary[StringName, PackedInt32Array]) -> Array:
	var names: Array[StringName] = lists.keys()
	names.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	var pairs: Array = []
	for tag: StringName in names:
		pairs.append([String(tag), Array(lists[tag])])
	return pairs


static func _load_pairs(raw: Variant, into: Dictionary[StringName, PackedInt32Array]) -> bool:
	if not raw is Array:
		return false
	var pairs: Array = raw
	for entry: Variant in pairs:
		if not entry is Array or (entry as Array).size() != 2:
			return false
		var pair: Array = entry
		if not pair[0] is String or not pair[1] is Array or (pair[0] as String).is_empty():
			return false
		var ids: PackedInt32Array = PackedInt32Array()
		for raw_id: Variant in pair[1]:
			if not (raw_id is int or raw_id is float):
				return false
			var id: int = raw_id
			if id <= 0:
				return false
			ids.append(id)
		into[StringName(pair[0] as String)] = ids
	return true
