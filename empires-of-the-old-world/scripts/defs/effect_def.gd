class_name EffectDef
extends Resource
## Non-stat effect from a closed catalogue (TECHNICAL_ARCHITECTURE §6.3), each
## implemented once by the module that owns the behaviour; new types need a
## technical review and an update of docs/systems/CIVILIZATIONS.md §4.

enum Type {
	## Destroying an enemy building gives back `value` of its cost (combat).
	PLUNDER,
	## Every unit of `from_id` becomes `to_id`, and so does its production (technology).
	UPGRADE_UNIT,
}

@export var type: Type = Type.PLUNDER
@export var value: float = 0.0
@export var from_id: StringName = &""
@export var to_id: StringName = &""
