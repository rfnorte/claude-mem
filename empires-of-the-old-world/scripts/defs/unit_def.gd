class_name UnitDef
extends Resource
## Static data of a unit type (villager, soldiers, archers, cavalry...).
## Behaviour is generic: a new unit type is a new .tres, not new code.

@export var id: StringName = &""
@export var name_key: String = ""
## Classification used by rules, selection and (later) modifiers: &"villager", &"infantry", &"cavalry"...
@export var tags: Array[StringName] = []
@export var max_hp: int = 25
## Movement speed in cells per second on terrain with move_cost 1.0.
@export_range(0.1, 6.0, 0.05) var speed: float = 1.8
## Movement class for pathfinding rules (T-05: larger units may need clearance later).
@export var movement_class: StringName = &"foot"
## Key of the visual set used by the presentation layer.
@export var visual_id: StringName = &""

@export_group("Work")
## Resources carried per trip (0 = cannot gather).
@export var carry_capacity: int = 0
## Multiplier on the source's gather rate.
@export var gather_multiplier: float = 1.0
@export var can_build: bool = false
## Population used by one unit (0 for animals).
@export var population_cost: int = 1
## Hunting: map object left where the animal is taken (empty = not huntable).
@export var harvest_obstacle: StringName = &""
