class_name CommandProcessor
extends RefCounted
## Dispatches commands to the handler registered for their type. Handlers are
## registered by the gameplay modules (ADR-020) with the signature
## func(world: World, command: Command) -> CommandResult.

var _handlers: Dictionary[StringName, Callable] = {}


func register(type: StringName, handler: Callable) -> void:
	assert(not _handlers.has(type), "handler already registered for %s" % type)
	_handlers[type] = handler


func has_handler(type: StringName) -> bool:
	return _handlers.has(type)


func execute(world: World, command: Command) -> CommandResult:
	var handler: Callable = _handlers.get(command.type, Callable())
	if not handler.is_valid():
		return CommandResult.failure(&"unknown_command")
	var result: CommandResult = handler.call(world, command)
	return result
