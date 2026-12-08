class_name BuildingDef
extends ObstacleDef
## Static data of a building type. A building is a map object (footprint,
## blocking rules and depth sorting come from ObstacleDef) owned by a player,
## built in stages by workers. A farm is a building that is also a resource.

## Cost paid when the foundation is placed (resource id -> amount).
@export var cost: Dictionary[StringName, int] = {}
## Seconds for one worker; n workers take build_time * 3 / (n + 2) (GAME_BALANCE §1).
@export var build_time: float = 10.0
@export var max_hp: int = 100
## Population capacity provided once complete.
@export var population: int = 0
## Resources workers can deposit here once complete.
@export var dropoff_types: Array[StringName] = []
## Position in the build menu (ascending).
@export var menu_order: int = 0
## What the building is for, as an interface icon (assets/ui/icons.json, F8): a
## badge on its command slot, where portraits of similar buildings look alike.
@export var icon: StringName = &""
## False for buildings the player cannot place (scenario-only).
@export var player_buildable: bool = true
@export var armor_melee: int = 0
@export var armor_pierce: int = 0
## Classification for attack bonuses (e.g. rams have a bonus against &"building").
@export var tags: Array[StringName] = [&"building"]
## Units this building produces once complete (unit def ids), in menu order.
@export var trains: Array[StringName] = []
## Technologies researched here (tech def ids), in menu order.
@export var researches: Array[StringName] = []
## Speed of training and research here (1.2 = 20% faster).
@export var work_rate: float = 1.0
## Age the player must have reached to place it (1 = Foundation).
@export var age: int = 1
## Empty = every civilization; otherwise only this one (characteristic building).
@export var civ: StringName = &""
## Counts towards the distinct buildings an age advance requires (not houses, farms, town centres).
@export var counts_for_age: bool = true
