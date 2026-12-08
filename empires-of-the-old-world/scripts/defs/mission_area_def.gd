class_name MissionAreaDef
extends Resource
## A named rectangle of cells on a mission map (areas of conditions and actions).

@export var id: StringName = &""
@export var rect: Rect2i = Rect2i(0, 0, 1, 1)


func centre_cell() -> Vector2i:
	return rect.position + rect.size / 2
