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


func test_economy_commands_round_trip() -> void:
	var units: PackedInt32Array = PackedInt32Array([5, 6])
	var commands: Array[Command] = [
		GatherCommand.new(1, units, 12), GatherCommand.new(1, units, 0, 9), DepositCommand.new(2, units, 4),
		BuildCommand.new(1, units, 8), PlaceBuildingCommand.new(1, units, &"building.house", Vector2i(3, 7)),
		CancelBuildingCommand.new(2, 8),
	]
	for command: Command in commands:
		var data: Dictionary = JSON.parse_string(JSON.stringify(command.to_dict()))
		var restored: Command = CommandCodec.from_dict(data)
		assert_not_null(restored, String(command.type))
		if restored != null:
			assert_eq(restored.to_dict(), command.to_dict(), String(command.type))


func test_economy_commands_reject_malformed_data() -> void:
	assert_null(CommandCodec.from_dict({"type": "gather", "player": 1, "units": [1]}), "no target")
	assert_null(CommandCodec.from_dict({"type": "gather", "player": 1, "units": [1], "target_id": 3, "target_unit": 4}), "two targets")
	assert_null(CommandCodec.from_dict({"type": "deposit", "player": 1, "units": [1]}))
	assert_null(CommandCodec.from_dict({"type": "build", "player": 1, "units": [1]}))
	assert_null(CommandCodec.from_dict({"type": "place_building", "player": 1, "units": [], "origin": [1, 1]}), "no def")
	assert_null(CommandCodec.from_dict({"type": "cancel_building", "player": 1}))


func test_military_commands_round_trip() -> void:
	var units: PackedInt32Array = PackedInt32Array([3, 4])
	var commands: Array[Command] = [
		AttackCommand.new(1, units, 9), AttackCommand.new(2, units, 0, 14), RetreatCommand.new(1, units),
		TrainUnitCommand.new(1, 6, &"unit.archer"), CancelTrainCommand.new(1, 6, 2),
		SetRallyPointCommand.new(1, 6, Vector2i(20, 3)), SetRallyPointCommand.new(1, 6),
	]
	for command: Command in commands:
		var data: Dictionary = JSON.parse_string(JSON.stringify(command.to_dict()))
		var restored: Command = CommandCodec.from_dict(data)
		assert_not_null(restored, String(command.type))
		if restored != null:
			assert_eq(restored.to_dict(), command.to_dict(), String(command.type))


func test_military_commands_reject_malformed_data() -> void:
	assert_null(CommandCodec.from_dict({"type": "attack", "player": 1, "units": [1]}), "no target")
	assert_null(CommandCodec.from_dict({"type": "attack", "player": 1, "units": [1], "target_unit": 2, "target_building": 3}),
		"two targets")
	assert_null(CommandCodec.from_dict({"type": "train_unit", "player": 1, "building": 4}), "no unit")
	assert_null(CommandCodec.from_dict({"type": "cancel_train", "player": 1, "building": 4, "slot": -1}))
	assert_null(CommandCodec.from_dict({"type": "set_rally_point", "player": 1}))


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
