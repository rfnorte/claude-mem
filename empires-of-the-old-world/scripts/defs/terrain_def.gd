class_name TerrainDef
extends Resource
## Ground type of a map cell: gameplay rules only (no visuals).
## Visual mapping lives in the presentation layer (TerrainVisuals).

@export var id: StringName = &""
@export var name_key: String = ""
## Ground units may enter the cell (objects on it may still block it).
@export var walkable: bool = true
## Buildings may be placed on the cell (objects on it may still block it).
@export var buildable: bool = true
## Relative movement cost for pathfinding (1.0 = normal). Ignored if not walkable.
@export_range(1.0, 4.0, 0.05) var move_cost: float = 1.0
## Colour used by debug views and, later, the minimap.
@export var map_color: Color = Color.MAGENTA
