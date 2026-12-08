class_name BuildOrderDef
extends Resource
## Opening of an AI profile (AI.md §5): ordered steps the economy follows
## until they are all done; afterwards the generic rules (villagers, houses,
## drop sites, army) take over. Data, so difficulties differ in planning
## without code branches (.claude/rules/ai.md).

@export var id: StringName = &""
@export var steps: Array[BuildOrderStep] = []


## Reasons the data is unusable (empty = valid).
func validate() -> PackedStringArray:
	var issues: PackedStringArray = []
	if steps.is_empty():
		issues.append("%s has no steps" % id)
	for index: int in steps.size():
		var step: BuildOrderStep = steps[index]
		if step == null or step.item == &"" or step.count < 1:
			issues.append("%s step %d is incomplete" % [id, index])
	return issues
