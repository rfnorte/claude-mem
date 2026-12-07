class_name MoveCommand
extends Command
## Orders units to move to a target cell. `queued` (Shift) appends the target
## to the units' order queue instead of replacing the current order.

const TYPE: StringName = &"move"

var unit_ids: PackedInt32Array = PackedInt32Array()
var target: Vector2i = Vector2i.ZERO
var queued: bool = false


func _init(owner_player: int = 0, ids: PackedInt32Array = PackedInt32Array(), target_cell: Vector2i = Vector2i.ZERO,
		append: bool = false) -> void:
	type = TYPE
	player = owner_player
	unit_ids = ids
	target = target_cell
	queued = append


func to_dict() -> Dictionary:
	var data: Dictionary = super.to_dict()
	data["units"] = Array(unit_ids)
	data["target"] = [target.x, target.y]
	data["queued"] = queued
	return data


func load_dict(data: Dictionary) -> bool:
	var target_list: Array = data.get("target", [])
	if not super.load_dict(data) or target_list.size() != 2:
		return false
	var id_list: Array = data.get("units", [])
	unit_ids = PackedInt32Array(id_list)
	var x: int = target_list[0]
	var y: int = target_list[1]
	target = Vector2i(x, y)
	queued = data.get("queued", false)
	return true
