class_name MapLegendDef
extends Resource
## Meaning of the characters of a hand-drawn map (MissionMapDef): the terrain
## of the cell and, optionally, the map object whose origin is that cell.
## Parallel arrays: symbols[i] -> terrains[i], objects[i] (empty = none).

@export var id: StringName = &""
@export var symbols: PackedStringArray = []
@export var terrains: Array[StringName] = []
@export var objects: Array[StringName] = []


## Index of `symbol`, or -1.
func index_of(symbol: String) -> int:
	return symbols.find(symbol)
