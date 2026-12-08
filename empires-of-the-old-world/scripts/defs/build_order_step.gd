class_name BuildOrderStep
extends Resource
## One step of an opening (AI.md §5): "own `count` of `item` once the AI has
## `at_villagers` villagers". A step is done when the AI owns (or has queued)
## enough of the item; steps run in order, one at a time.

enum Kind { TRAIN, BUILD, RESEARCH }

@export var kind: Kind = Kind.BUILD
## Unit, building or technology id (the age techs too, e.g. age.expansion).
@export var item: StringName = &""
## Total owned the step asks for (units/buildings incl. foundations); 1 for research.
@export var count: int = 1
## Villagers the AI must have before the step starts.
@export var at_villagers: int = 0


func describe() -> String:
	return "%s %s x%d @%d" % [Kind.keys()[kind], item, count, at_villagers]
