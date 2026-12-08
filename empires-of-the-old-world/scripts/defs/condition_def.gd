class_name ConditionDef
extends Resource
## One test of the closed condition catalogue (CAMPAIGN.md §2.1), evaluated by
## the Campaign module. The fields mean what the kind says (see the catalogue
## table); unused ones stay at their defaults.

@export var kind: StringName = &""
## Player concerned (0 = any player except nature, where the kind allows it).
@export var player: int = 1
## Object of the test: a tag, a def id, a resource, a tech, an objective, a variable or a timer.
@export var target: StringName = &""
## Area of the mission (MissionAreaDef id) for the area kinds.
@export var area: StringName = &""
## Comparison against `value`: &">=", &">", &"<=", &"<", &"==", &"!=".
@export var compare: StringName = &">="
@export var value: float = 1.0
