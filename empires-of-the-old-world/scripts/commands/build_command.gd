class_name BuildCommand
extends UnitsCommand
## Orders workers to build (or keep building) an own unfinished building.

const TYPE: StringName = &"build"

var building_id: int = 0


func _init(owner_player: int = 0, ids: PackedInt32Array = PackedInt32Array(), target_building: int = 0) -> void:
	type = TYPE
	player = owner_player
	unit_ids = ids
	building_id = target_building


func to_dict() -> Dictionary:
	var data: Dictionary = super.to_dict()
	data["building"] = building_id
	return data


func load_dict(data: Dictionary) -> bool:
	if not super.load_dict(data):
		return false
	building_id = data.get("building", 0)
	return building_id > 0
