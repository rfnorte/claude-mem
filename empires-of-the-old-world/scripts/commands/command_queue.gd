class_name CommandQueue
extends RefCounted
## Commands submitted between ticks; the CommandSystem drains them at the
## start of the next tick, in submission order.

var _pending: Array[Command] = []


func submit(command: Command) -> void:
	_pending.append(command)


func drain() -> Array[Command]:
	var drained: Array[Command] = _pending
	_pending = []
	return drained


func size() -> int:
	return _pending.size()


## Pending commands, serialised (saved with the match).
func to_list() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for command: Command in _pending:
		result.append(command.to_dict())
	return result
