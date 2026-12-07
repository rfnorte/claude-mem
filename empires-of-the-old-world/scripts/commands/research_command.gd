class_name ResearchCommand
extends Command
## Queues a technology (or an age) in an own building that researches it; the
## cost is paid now and refunded in full if cancelled (CancelTrainCommand slot).

const TYPE: StringName = &"research"

var building_id: int = 0
var tech_id: StringName = &""


func _init(owner_player: int = 0, building: int = 0, tech_def_id: StringName = &"") -> void:
	type = TYPE
	player = owner_player
	building_id = building
	tech_id = tech_def_id


func to_dict() -> Dictionary:
	var data: Dictionary = super.to_dict()
	data["building"] = building_id
	data["tech"] = String(tech_id)
	return data


func load_dict(data: Dictionary) -> bool:
	if not super.load_dict(data):
		return false
	building_id = data.get("building", 0)
	tech_id = StringName(str(data.get("tech", "")))
	return building_id > 0 and not tech_id.is_empty()
