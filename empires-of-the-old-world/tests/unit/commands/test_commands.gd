extends GutTest
## Commands: serialisation round trip, queue order, processor dispatch.


func test_move_command_round_trip() -> void:
	var move: MoveCommand = MoveCommand.new(2, PackedInt32Array([3, 1, 2]), Vector2i(7, 9), true)
	var data: Dictionary = JSON.parse_string(JSON.stringify(move.to_dict()))
	var restored: MoveCommand = CommandCodec.from_dict(data) as MoveCommand
	assert_not_null(restored)
	assert_eq(restored.player, 2)
	assert_eq(restored.unit_ids, PackedInt32Array([3, 1, 2]))
	assert_eq(restored.target, Vector2i(7, 9))
	assert_true(restored.queued)


func test_stop_command_round_trip_and_invalid() -> void:
	var stop: StopCommand = StopCommand.new(1, PackedInt32Array([4]))
	var restored: StopCommand = CommandCodec.from_dict(stop.to_dict()) as StopCommand
	assert_eq(restored.unit_ids, PackedInt32Array([4]))
	assert_null(CommandCodec.from_dict({"type": "teleport", "player": 1}))
	assert_null(CommandCodec.from_dict({"type": "move", "player": 1}), "target missing")
	assert_null(CommandCodec.from_dict({"type": "stop", "player": -1}))


func test_queue_keeps_order() -> void:
	var queue: CommandQueue = CommandQueue.new()
	queue.submit(StopCommand.new(1))
	queue.submit(MoveCommand.new(1))
	assert_eq(queue.size(), 2)
	var drained: Array[Command] = queue.drain()
	assert_eq(drained[0].type, StopCommand.TYPE)
	assert_eq(drained[1].type, MoveCommand.TYPE)
	assert_eq(queue.size(), 0)


func test_processor_dispatch_and_unknown() -> void:
	var processor: CommandProcessor = CommandProcessor.new()
	var world: World = World.new(WorldMap.create_default(Vector2i(16, 16)), World.load_unit_defs())
	processor.register(StopCommand.TYPE, func(_w: World, _c: Command) -> CommandResult: return CommandResult.success(3))
	assert_true(processor.has_handler(StopCommand.TYPE))
	var result: CommandResult = processor.execute(world, StopCommand.new(1))
	assert_true(result.ok)
	assert_eq(result.affected, 3)
	var unknown: CommandResult = processor.execute(world, MoveCommand.new(1))
	assert_false(unknown.ok)
	assert_eq(unknown.reason, &"unknown_command")


func test_command_system_logs_and_reports_rejections() -> void:
	var world: World = World.new(WorldMap.create_default(Vector2i(16, 16)), World.load_unit_defs())
	var queue: CommandQueue = CommandQueue.new()
	var system: CommandSystem = CommandSystem.new(queue, CommandProcessor.new())
	queue.submit(MoveCommand.new(1, PackedInt32Array([1]), Vector2i(2, 2)))
	world.tick_count = 5
	system.tick(world)
	assert_eq(system.history.size(), 1)
	var entry: Dictionary = system.history[0]
	var entry_tick: int = entry["tick"]
	var entry_ok: bool = entry["ok"]
	assert_eq(entry_tick, 5)
	assert_false(entry_ok)
	var rejected: float = world.stats.get(&"commands_rejected", 0.0)
	assert_eq(rejected, 1.0)
	var event: Dictionary = world.drain_events()[0]
	var event_type: StringName = event["type"]
	assert_eq(event_type, &"command_rejected")
