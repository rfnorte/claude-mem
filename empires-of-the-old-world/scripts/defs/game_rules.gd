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
## Units a building can have queued for production (GAME_BALANCE §1).
@export var production_queue_max: int = 5
## Distance in cells an automatic engagement may drag a unit from where it
## started before it gives up and walks back (COMBAT.md §4, "recuo").
@export var combat_leash: float = 8.0
## Sight (cells) of a finished building: what its owner sees around it (F7,
## AI perception; the player's fog of war will use the same value).
@export var building_sight: float = 7.0
