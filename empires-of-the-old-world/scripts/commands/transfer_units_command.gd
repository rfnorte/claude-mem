class_name TransferUnitsCommand
extends Command
## Scenario command (F9, campaign): the living units and standing buildings
## with `tag` change sides to `new_owner` (survivors joining the player, a
## town changing hands). Their orders are dropped. Issued by the mission (player 0).

const TYPE: StringName = &"transfer_units"

var tag: StringName = &""
var new_owner: int = 0


func _init(units_tag: StringName = &"", owner_player: int = 0) -> void:
	type = TYPE
	tag = units_tag
	new_owner = owner_player


func to_dict() -> Dictionary:
	var data: Dictionary = super.to_dict()
	data.merge({"tag": String(tag), "new_owner": new_owner})
	return data


func load_dict(data: Dictionary) -> bool:
	if not super.load_dict(data):
		return false
	tag = StringName(str(data.get("tag", "")))
	new_owner = data.get("new_owner", -1)
	return not tag.is_empty() and new_owner >= 0
