class_name ObjectiveDef
extends Resource
## A goal shown to the player (CAMPAIGN.md §2). Completed when every condition
## of `complete` holds; failed when any condition of `fail` holds. Primary
## objectives decide the mission; secondary ones only add to the result.

@export var id: StringName = &""
@export var primary: bool = true
@export var text_key: String = ""
## Shown from the start; otherwise a reveal_objective action shows it.
@export var visible: bool = true
@export var complete: Array[ConditionDef] = []
@export var fail: Array[ConditionDef] = []
