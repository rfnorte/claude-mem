extends GutTest
## F9 scenario commands (ADR-059): serialisation, only the scenario may issue
## them, and what they do to the world.


func test_scenario_commands_round_trip() -> void:
	var commands: Array[Command] = [SpawnUnitsCommand.new(2, &"unit.militia", Vector2i(4, 5), 3, &"raiders"),
		GrantResourcesCommand.new(1, &"gold", 150), TransferUnitsCommand.new(&"deserters", 1)]
	for command: Command in commands:
		var data: Dictionary = EconomyFixture.json(command.to_dict())
		var restored: Command = CommandCodec.from_dict(data)
		assert_not_null(restored, String(command.type))
		assert_eq(EconomyFixture.json(restored.to_dict()), data)
	assert_null(CommandCodec.from_dict({"type": "spawn_units", "player": 0, "owner": 1, "unit": "unit.militia", "cell": [1], "count": 1}))
	assert_null(CommandCodec.from_dict({"type": "grant_resources", "player": 0, "receiver": 0, "resource": "gold", "amount": 1}))


func test_players_cannot_issue_scenario_commands() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(24, 24))
	for command: Command in [SpawnUnitsCommand.new(1, &"unit.knight", Vector2i(4, 4), 5), GrantResourcesCommand.new(1, &"gold", 999),
			TransferUnitsCommand.new(&"x", 1)]:
		command.player = 1
		var result: CommandResult = sim.processor.execute(sim.world, command)
		assert_false(result.ok)
		assert_eq(result.reason, &"not_scenario")


func test_spawn_grant_and_transfer() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(24, 24))
	var result: CommandResult = sim.processor.execute(sim.world, SpawnUnitsCommand.new(2, &"unit.militia", Vector2i(10, 10), 4, &"band"))
	assert_true(result.ok)
	assert_eq(sim.world.tags.units(sim.world, &"band").size(), 4)
	var barracks: Building = CombatFixture.building(sim, &"building.barracks", 2, Vector2i(2, 2))
	sim.world.tags.tag_building(&"band", barracks.id)
	barracks.enqueue(&"unit.militia", {&"food": 60})
	var gold: int = sim.world.get_player(1).stock.amount(&"gold")
	sim.processor.execute(sim.world, GrantResourcesCommand.new(1, &"gold", 120))
	assert_eq(sim.world.get_player(1).stock.amount(&"gold"), gold + 120)
	sim.processor.execute(sim.world, GrantResourcesCommand.new(1, &"gold", -99999))
	assert_eq(sim.world.get_player(1).stock.amount(&"gold"), 0, "never below zero")
	result = sim.processor.execute(sim.world, TransferUnitsCommand.new(&"band", 1))
	assert_eq(result.affected, 5)
	for entity: Entity in sim.world.tags.units(sim.world, &"band"):
		assert_eq(entity.owner, 1)
	assert_eq(barracks.owner, 1)
	assert_true(barracks.queue.is_empty(), "the queue is dropped")
	assert_false(sim.processor.execute(sim.world, SpawnUnitsCommand.new(9, &"unit.militia", Vector2i(1, 1))).ok, "unknown owner")
	assert_false(sim.processor.execute(sim.world, SpawnUnitsCommand.new(1, &"unit.nobody", Vector2i(1, 1))).ok)
