class_name CancelBuildingCommand
extends Command
## Cancels an own unfinished building: removes it and refunds the part of the
## cost not yet used (ECONOMY.md §5).

const TYPE: StringName = &"cancel_building"

var building_id: int = 0


func _init(owner_player: int = 0, target_building: int = 0) -> void:
	type = TYPE
	player = owner_player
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
