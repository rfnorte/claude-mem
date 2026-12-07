class_name CancelTrainCommand
extends Command
## Removes one entry of a production queue and refunds its whole cost.

const TYPE: StringName = &"cancel_train"

var building_id: int = 0
## Position in the queue (0 = the unit in production).
var slot: int = 0


func _init(owner_player: int = 0, building: int = 0, queue_slot: int = 0) -> void:
	type = TYPE
	player = owner_player
	building_id = building
	slot = queue_slot


func to_dict() -> Dictionary:
	var data: Dictionary = super.to_dict()
	data["building"] = building_id
	data["slot"] = slot
	return data


func load_dict(data: Dictionary) -> bool:
	if not super.load_dict(data):
		return false
	building_id = data.get("building", 0)
	slot = data.get("slot", -1)
	return building_id > 0 and slot >= 0
