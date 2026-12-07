class_name DepositCommand
extends UnitsCommand
## Orders workers to bring what they carry to a drop-off building and stop.

const TYPE: StringName = &"deposit"

var building_id: int = 0


func _init(owner_player: int = 0, ids: PackedInt32Array = PackedInt32Array(), dropoff_id: int = 0) -> void:
	type = TYPE
	player = owner_player
	unit_ids = ids
	building_id = dropoff_id


func to_dict() -> Dictionary:
	var data: Dictionary = super.to_dict()
	data["building"] = building_id
	return data


func load_dict(data: Dictionary) -> bool:
	if not super.load_dict(data):
		return false
	building_id = data.get("building", 0)
	return building_id > 0
