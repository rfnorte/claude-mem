class_name GatherCommand
extends UnitsCommand
## Orders workers to gather from a resource source: a map object (tree, mine,
## carcass, own farm) by `target_id`, or an animal to hunt by `target_unit`.

const TYPE: StringName = &"gather"

var target_id: int = 0
var target_unit: int = 0


func _init(owner_player: int = 0, ids: PackedInt32Array = PackedInt32Array(), object_id: int = 0, animal_id: int = 0) -> void:
	type = TYPE
	player = owner_player
	unit_ids = ids
	target_id = object_id
	target_unit = animal_id


func to_dict() -> Dictionary:
	var data: Dictionary = super.to_dict()
	data["target_id"] = target_id
	data["target_unit"] = target_unit
	return data


func load_dict(data: Dictionary) -> bool:
	if not super.load_dict(data):
		return false
	target_id = data.get("target_id", 0)
	target_unit = data.get("target_unit", 0)
	return (target_id > 0) != (target_unit > 0)
