class_name CommandResult
extends RefCounted
## Outcome of executing a command: accepted, or rejected with a reason key.

var ok: bool = true
var reason: StringName = &""
## Number of entities the command acted on.
var affected: int = 0


static func success(affected_count: int = 0) -> CommandResult:
	var result: CommandResult = CommandResult.new()
	result.affected = affected_count
	return result


static func failure(reason_key: StringName) -> CommandResult:
	var result: CommandResult = CommandResult.new()
	result.ok = false
	result.reason = reason_key
	return result
