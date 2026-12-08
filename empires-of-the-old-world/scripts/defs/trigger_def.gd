class_name TriggerDef
extends Resource
## When the conditions hold (all, or any), run the actions once (or every
## time with `repeatable`), `delay` seconds later (CAMPAIGN.md §2).

@export var id: StringName = &""
## Off until an enable_trigger action turns it on.
@export var enabled: bool = true
@export var match_all: bool = true
@export var conditions: Array[ConditionDef] = []
@export var actions: Array[ActionDef] = []
@export var repeatable: bool = false
## Seconds between the conditions holding and the actions running.
@export var delay: float = 0.0
## A repeatable trigger waits at least this many seconds before firing again.
@export var cooldown: float = 1.0
