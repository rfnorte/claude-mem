class_name TrainUnitCommand
extends Command
## Queues a unit in an own production building; the cost is paid now and
## refunded in full if the unit is cancelled before it is ready.

const TYPE: StringName = &"train_unit"

var building_id: int = 0
var unit_id: StringName = &""


func _init(owner_player: int = 0, building: int = 0, unit_def_id: StringName = &"") -> void:
	type = TYPE
	player = owner_player
	building_id = building
	unit_id = unit_def_id


func to_dict() -> Dictionary:
	var data: Dictionary = super.to_dict()
	data["building"] = building_id
	data["unit"] = String(unit_id)
	return data


func load_dict(data: Dictionary) -> bool:
	if not super.load_dict(data):
		return false
	building_id = data.get("building", 0)
	unit_id = StringName(str(data.get("unit", "")))
	return building_id > 0 and not unit_id.is_empty()
