class_name CommandSystem
extends SimSystem
## First system of the tick: executes the queued commands and keeps a log of
## the executed ones (tick + serialised command) for replays and debugging.

const LOG_LIMIT: int = 2000

var queue: CommandQueue
var processor: CommandProcessor
## Most recent executed commands: {"tick": int, "command": Dictionary, "ok": bool}.
var history: Array[Dictionary] = []


func _init(command_queue: CommandQueue, command_processor: CommandProcessor) -> void:
	queue = command_queue
	processor = command_processor


func tick(world: World) -> void:
	for command: Command in queue.drain():
		var result: CommandResult = processor.execute(world, command)
		world.add_stat(&"commands")
		world.add_stat(player_stat(&"commands", command.player))
		if not result.ok:
			world.add_stat(&"commands_rejected")
			world.add_stat(player_stat(&"commands_rejected", command.player))
			world.push_event(&"command_rejected", {"command": String(command.type), "reason": String(result.reason),
				"player": command.player})
		history.append({"tick": world.tick_count, "command": command.to_dict(), "ok": result.ok})
		if history.size() > LOG_LIMIT:
			history.pop_front()


## Per-player key of a command stat: (&"commands", 2) -> &"commands_p2".
static func player_stat(stat: StringName, player_id: int) -> StringName:
	return StringName("%s_p%d" % [stat, player_id])
