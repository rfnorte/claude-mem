class_name SpawnUnitsCommand
extends Command
## Scenario command (F9, campaign): `count` units of `unit_id` for `owner`
## on the free cells nearest to `cell`, given `tag` (optional). Issued by the
## mission (player 0, the scenario's authority), never by a player.

const TYPE: StringName = &"spawn_units"

var owner: int = 0
var unit_id: StringName = &""
var cell: Vector2i = Vector2i.ZERO
var count: int = 1
var tag: StringName = &""


func _init(owner_player: int = 0, unit: StringName = &"", near: Vector2i = Vector2i.ZERO, amount: int = 1,
		unit_tag: StringName = &"") -> void:
	type = TYPE
	owner = owner_player
	unit_id = unit
	cell = near
	count = amount
	tag = unit_tag


func to_dict() -> Dictionary:
	var data: Dictionary = super.to_dict()
	data.merge({"owner": owner, "unit": String(unit_id), "cell": [cell.x, cell.y], "count": count, "tag": String(tag)})
	return data


func load_dict(data: Dictionary) -> bool:
	if not super.load_dict(data):
		return false
	owner = data.get("owner", -1)
	unit_id = StringName(str(data.get("unit", "")))
	var at: Array = data.get("cell", [])
	if at.size() != 2:
		return false
	var x: int = at[0]
	var y: int = at[1]
	cell = Vector2i(x, y)
	count = data.get("count", 0)
	tag = StringName(str(data.get("tag", "")))
	return owner >= 0 and count > 0 and not unit_id.is_empty()
