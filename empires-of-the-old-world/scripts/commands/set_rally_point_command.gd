class_name SetRallyPointCommand
extends Command
## Sets where the units produced by an own building walk to (NO_CELL clears it).

const TYPE: StringName = &"set_rally_point"

var building_id: int = 0
var cell: Vector2i = Locomotion.NO_CELL


func _init(owner_player: int = 0, building: int = 0, rally_cell: Vector2i = Locomotion.NO_CELL) -> void:
	type = TYPE
	player = owner_player
	building_id = building
	cell = rally_cell


func to_dict() -> Dictionary:
	var data: Dictionary = super.to_dict()
	data["building"] = building_id
	data["cell"] = [cell.x, cell.y]
	return data


func load_dict(data: Dictionary) -> bool:
	if not super.load_dict(data):
		return false
	building_id = data.get("building", 0)
	cell = Locomotion.cell_from(data.get("cell", []))
	return building_id > 0
