class_name RetreatCommand
extends UnitsCommand
## Pulls units out of combat: each walks to the nearest own building and
## ignores enemies until it gets there (COMBAT.md §4, "recuo").

const TYPE: StringName = &"retreat"


func _init(owner_player: int = 0, ids: PackedInt32Array = PackedInt32Array()) -> void:
	type = TYPE
	player = owner_player
	unit_ids = ids
