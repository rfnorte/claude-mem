class_name AgeDef
extends TechDef
## Advancing to an age is a technology of the town centre (GDD §7) with an
## extra requirement: distinct finished buildings of the previous age.

## Age reached when the research ends (2 = Expansion ... 4 = Hegemony).
@export var age_reached: int = 2
## Distinct finished buildings of age `age` (counts_for_age) the player needs.
@export var required_buildings: int = 2


func is_age() -> bool:
	return true
