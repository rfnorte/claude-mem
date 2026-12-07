class_name UnitsCommand
extends Command
## Base of the commands addressed to a set of the player's units (economy and
## construction orders): serialises `unit_ids`.

var unit_ids: PackedInt32Array = PackedInt32Array()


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
