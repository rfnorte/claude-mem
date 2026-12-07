class_name AttackCommand
extends UnitsCommand
## Orders units to attack one target: an enemy unit or an enemy (or animal)
## building - exactly one of target_unit / target_building (COMBAT.md §3).

const TYPE: StringName = &"attack"

var target_unit: int = 0
var target_building: int = 0


func _init(owner_player: int = 0, ids: PackedInt32Array = PackedInt32Array(), unit_id: int = 0,
		building_id: int = 0) -> void:
	type = TYPE
	player = owner_player
	unit_ids = ids
	target_unit = unit_id
	target_building = building_id


func to_dict() -> Dictionary:
	var data: Dictionary = super.to_dict()
	data["target_unit"] = target_unit
	data["target_building"] = target_building
	return data


func load_dict(data: Dictionary) -> bool:
	if not super.load_dict(data):
		return false
	target_unit = data.get("target_unit", 0)
	target_building = data.get("target_building", 0)
	return (target_unit > 0) != (target_building > 0)
