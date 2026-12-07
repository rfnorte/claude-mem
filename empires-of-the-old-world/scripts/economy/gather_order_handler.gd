class_name GatherOrderHandler
extends RefCounted
## Executes Gather and Deposit commands (ADR-020): validates the workers and
## the target and gives each worker its work order; the EconomySystem runs it.

var navigator: Navigator


func _init(nav: Navigator) -> void:
	navigator = nav


func register(processor: CommandProcessor) -> void:
	processor.register(GatherCommand.TYPE, handle_gather)
	processor.register(DepositCommand.TYPE, handle_deposit)


func handle_gather(world: World, command: Command) -> CommandResult:
	var gather: GatherCommand = command as GatherCommand
	if gather == null:
		return CommandResult.failure(&"invalid_command")
	var workers: Array[Entity] = gatherers(world, gather.player, gather.unit_ids)
	if workers.is_empty():
		return CommandResult.failure(&"no_workers")
	var resource_type: StringName = _target_type(world, gather)
	if resource_type.is_empty():
		return CommandResult.failure(&"invalid_target")
	var cell: Vector2i = _target_cell(world, gather)
	for entity: Entity in workers:
		navigator.stop(world, entity)
		var work: Work = entity.work
		work.clear()
		entity.combat.clear()
		work.task = Work.Task.GATHER
		work.target_id = gather.target_id
		work.target_unit = gather.target_unit
		work.target_cell = cell
		work.resource_type = resource_type
	return CommandResult.success(workers.size())


func handle_deposit(world: World, command: Command) -> CommandResult:
	var deposit: DepositCommand = command as DepositCommand
	if deposit == null:
		return CommandResult.failure(&"invalid_command")
	var building: Building = world.get_building(deposit.building_id)
	if building == null or building.owner != deposit.player or not building.complete or building.def.dropoff_types.is_empty():
		return CommandResult.failure(&"invalid_target")
	var count: int = 0
	for entity: Entity in gatherers(world, deposit.player, deposit.unit_ids):
		if entity.work.carry_amount <= 0 or not building.accepts(entity.work.carry_type):
			continue
		navigator.stop(world, entity)
		entity.work.clear()
		entity.combat.clear()
		entity.work.task = Work.Task.DEPOSIT
		entity.work.phase = Work.Phase.TO_DROPOFF
		entity.work.target_id = building.id
		count += 1
	return CommandResult.success(count) if count > 0 else CommandResult.failure(&"nothing_to_deposit")


## Own units able to carry resources, ascending id.
static func gatherers(world: World, player: int, unit_ids: PackedInt32Array) -> Array[Entity]:
	var result: Array[Entity] = []
	for entity: Entity in world.owned_units(player, unit_ids):
		if entity.def.carry_capacity > 0:
			result.append(entity)
	return result


## Resource type of a valid target, or empty.
static func _target_type(world: World, gather: GatherCommand) -> StringName:
	if gather.target_unit > 0:
		var animal: Entity = world.get_entity(gather.target_unit)
		if animal == null or animal.def.harvest_obstacle.is_empty():
			return &""
		var harvest: ObstacleDef = world.map.obstacle_defs.get_by_id(animal.def.harvest_obstacle) as ObstacleDef
		return harvest.resource_type if harvest != null else &""
	if not ResourceFinder.source_usable(world, gather.player, gather.target_id):
		return &""
	return world.map.get_obstacle(gather.target_id).def.resource_type


static func _target_cell(world: World, gather: GatherCommand) -> Vector2i:
	if gather.target_unit > 0:
		return world.get_entity(gather.target_unit).get_cell()
	return world.map.get_obstacle(gather.target_id).origin
