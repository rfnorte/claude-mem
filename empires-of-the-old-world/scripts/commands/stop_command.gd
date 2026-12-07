class_name StopCommand
extends Command
## Cancels the current and queued orders of units (they finish the step in progress).

const TYPE: StringName = &"stop"

var unit_ids: PackedInt32Array = PackedInt32Array()


func _init(owner_player: int = 0, ids: PackedInt32Array = PackedInt32Array()) -> void:
	type = TYPE
	player = owner_player
	unit_ids = ids


func to_dict() -> Dictionary:
	var data: Dictionary = super.to_dict()
	data["units"] = Array(unit_ids)
	return data


func load_dict(data: Dictionary) -> bool:
	if not super.load_dict(data):
		return false
	var id_list: Array = data.get("units", [])
	unit_ids = PackedInt32Array(id_list)
	return true
