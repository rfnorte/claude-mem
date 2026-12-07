class_name PlaceBuildingCommand
extends UnitsCommand
## Places the foundation of a building at `origin` (footprint corner with the
## smallest x and y), paying its cost, and sends `unit_ids` (may be empty) to
## build it. Rejected without side effects when the placement or the cost fails.

const TYPE: StringName = &"place_building"

var building_def: StringName = &""
var origin: Vector2i = Vector2i.ZERO


func _init(owner_player: int = 0, ids: PackedInt32Array = PackedInt32Array(), def_id: StringName = &"",
		origin_cell: Vector2i = Vector2i.ZERO) -> void:
	type = TYPE
	player = owner_player
	unit_ids = ids
	building_def = def_id
	origin = origin_cell


func to_dict() -> Dictionary:
	var data: Dictionary = super.to_dict()
	data["def"] = String(building_def)
	data["origin"] = [origin.x, origin.y]
	return data


func load_dict(data: Dictionary) -> bool:
	var origin_list: Array = data.get("origin", [])
	if not super.load_dict(data) or origin_list.size() != 2:
		return false
	building_def = StringName(str(data.get("def", "")))
	var x: int = origin_list[0]
	var y: int = origin_list[1]
	origin = Vector2i(x, y)
	return not building_def.is_empty()
