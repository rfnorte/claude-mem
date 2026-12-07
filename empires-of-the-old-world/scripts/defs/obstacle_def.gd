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

@export_group("Resource")
## Resource gatherers take from this object (empty = not a resource source).
@export var resource_type: StringName = &""
## Amount available when the object is placed.
@export var resource_amount: int = 0
## Units per second per gatherer, before unit modifiers (GAME_BALANCE §2.1).
@export var gather_rate: float = 0.0
## Simultaneous gatherers when assigned automatically (0 = limited by free adjacent cells).
@export var max_gatherers: int = 0
## Gatherers stand inside the footprint (farms) instead of next to it.
@export var gather_inside: bool = false


func is_resource() -> bool:
	return not resource_type.is_empty() and resource_amount > 0
