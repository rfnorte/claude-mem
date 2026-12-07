class_name ObstacleDef
extends Resource
## Static map object that occupies one or more cells (tree, rock, outcrop…).
## Gameplay rules only; sprites are mapped by the presentation layer (ObjectVisuals).

@export var id: StringName = &""
@export var name_key: String = ""
## Size in cells (x, y). Multi-cell objects are depth-sorted in vertical slices.
@export var footprint: Vector2i = Vector2i.ONE
@export var blocks_movement: bool = true
@export var blocks_building: bool = true
## Terrain ids the object may be placed on (empty = any walkable terrain).
@export var allowed_terrains: Array[StringName] = []
@export var map_color: Color = Color.MAGENTA
