class_name MissionMapDef
extends Resource
## A hand-drawn mission map (CAMPAIGN.md §2): one string per row of cells,
## one character per cell, read with `legend`. Editable in any text editor.

@export var id: StringName = &""
@export var legend: MapLegendDef
@export var rows: PackedStringArray = []


func get_size() -> Vector2i:
	return Vector2i(rows[0].length() if not rows.is_empty() else 0, rows.size())
