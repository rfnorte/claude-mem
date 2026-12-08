class_name MissionPlacementDef
extends Resource
## Something on the map when the mission starts: `count` units of a UnitDef
## around `cell`, or a building (BuildingDef) with its origin at `cell`.
## Owner 0 = nature (animals). An optional tag lets triggers refer to it.

@export var def_id: StringName = &""
@export var owner: int = 1
@export var cell: Vector2i = Vector2i.ZERO
@export var count: int = 1
@export var tag: StringName = &""
## Buildings: finished (true) or a foundation.
@export var complete: bool = true
