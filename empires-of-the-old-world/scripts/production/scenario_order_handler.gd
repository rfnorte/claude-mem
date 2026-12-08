class_name ScenarioOrderHandler
extends RefCounted
## Executes the scenario commands of a mission (F9, ADR-059): SpawnUnits,
## GrantResources and TransferUnits. They change the world like any other
## command, in the tick's command step, but only the scenario may issue them
## (Command.player == SCENARIO): players and AIs never can. Spawned units ignore
## costs and the population cap, as reinforcements written into the story do.
## Events: units_spawned {owner, def, tag, units}, resources_granted
## {player, resource, amount}, units_transferred {tag, owner, units, buildings}.

## Issuer id of commands that come from the mission, not from a player.
const SCENARIO: int = 0

var navigator: Navigator


func _init(nav: Navigator) -> void:
	navigator = nav


func register(processor: CommandProcessor) -> void:
	processor.register(SpawnUnitsCommand.TYPE, handle_spawn)
	processor.register(GrantResourcesCommand.TYPE, handle_grant)
	processor.register(TransferUnitsCommand.TYPE, handle_transfer)


func handle_spawn(world: World, command: Command) -> CommandResult:
	var spawn: SpawnUnitsCommand = command as SpawnUnitsCommand
	if spawn == null or spawn.player != SCENARIO:
		return CommandResult.failure(&"not_scenario")
	var def: UnitDef = world.unit_defs.get_by_id(spawn.unit_id) as UnitDef
	if def == null:
		return CommandResult.failure(&"unknown_unit")
	if spawn.owner > 0 and world.get_player(spawn.owner) == null:
		return CommandResult.failure(&"unknown_player")
	var near: Vector2i = spawn.cell.clamp(Vector2i.ZERO, world.map.get_size() - Vector2i.ONE)
	var units: Array[Entity] = UnitFactory.spawn_group(world, def, spawn.owner, near, spawn.count)
	var ids: Array = []
	for entity: Entity in units:
		ids.append(entity.id)
		if not spawn.tag.is_empty():
			world.tags.tag_unit(spawn.tag, entity.id)
	world.push_event(&"units_spawned", {"owner": spawn.owner, "def": String(def.id), "tag": String(spawn.tag), "units": ids})
	return CommandResult.success(units.size())


func handle_grant(world: World, command: Command) -> CommandResult:
	var grant: GrantResourcesCommand = command as GrantResourcesCommand
	if grant == null or grant.player != SCENARIO:
		return CommandResult.failure(&"not_scenario")
	var player: PlayerState = world.get_player(grant.receiver)
	if player == null or not ResourceStock.is_type(grant.resource):
		return CommandResult.failure(&"invalid_command")
	var change: int = grant.amount
	if change >= 0:
		change = mini(change, player.stock.limit - player.stock.amount(grant.resource))
		player.stock.add(grant.resource, change)
	else:
		change = -mini(-change, player.stock.amount(grant.resource))
		var taken: Dictionary[StringName, int] = {grant.resource: -change}
		player.stock.spend(taken)
	world.push_event(&"resources_granted", {"player": grant.receiver, "resource": String(grant.resource), "amount": change})
	return CommandResult.success(1)


## Units keep their position but lose their orders; buildings lose their queue
## (nothing is refunded: the previous owner's investment changes hands too).
func handle_transfer(world: World, command: Command) -> CommandResult:
	var transfer: TransferUnitsCommand = command as TransferUnitsCommand
	if transfer == null or transfer.player != SCENARIO:
		return CommandResult.failure(&"not_scenario")
	if transfer.new_owner > 0 and world.get_player(transfer.new_owner) == null:
		return CommandResult.failure(&"unknown_player")
	var unit_ids: Array = []
	for entity: Entity in world.tags.units(world, transfer.tag):
		entity.work.clear()
		entity.combat.clear()
		navigator.stop(world, entity)
		entity.owner = transfer.new_owner
		entity.def = world.unit_def_for(transfer.new_owner, entity.def.id)
		unit_ids.append(entity.id)
	var building_ids: Array = []
	for building: Building in world.tags.buildings(world, transfer.tag):
		building.owner = transfer.new_owner
		building.def = world.building_def_for(transfer.new_owner, building.def.id)
		building.queue.clear()
		building.paid.clear()
		building.train_ticks = 0
		building.rally = Locomotion.NO_CELL
		world.notify_building_changed(building)
		building_ids.append(building.id)
	world.push_event(&"units_transferred", {"tag": String(transfer.tag), "owner": transfer.new_owner,
		"units": unit_ids, "buildings": building_ids})
	return CommandResult.success(unit_ids.size() + building_ids.size())
