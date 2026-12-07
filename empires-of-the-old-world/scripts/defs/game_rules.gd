class_name GameRules
extends Resource
## Global match rules (GAME_BALANCE §1). One instance per match, loaded from
## data/balance; never changed during a match.

@export var id: StringName = &""
## Resources each player starts with (resource id -> amount).
@export var starting_resources: Dictionary[StringName, int] = {}
@export var population_max: int = 200
@export var start_villagers: int = 3
## Cells searched around a depleted source for another of the same type.
@export var resource_search_radius: int = 8
## Upper bound of a stockpile per resource (overflow guard).
@export var stock_limit: int = 999999
