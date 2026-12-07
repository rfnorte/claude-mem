class_name ProductionOrderHandler
extends RefCounted
## Executes TrainUnit, CancelTrain and SetRallyPoint commands (production
## queues of the military buildings and the village hall).


func register(processor: CommandProcessor) -> void:
	processor.register(TrainUnitCommand.TYPE, handle_train)
	processor.register(CancelTrainCommand.TYPE, handle_cancel)
	processor.register(SetRallyPointCommand.TYPE, handle_rally)


func handle_train(world: World, command: Command) -> CommandResult:
	var train: TrainUnitCommand = command as TrainUnitCommand
	if train == null:
		return CommandResult.failure(&"invalid_command")
	var building: Building = _own_building(world, train.player, train.building_id)
	if building == null or not building.can_train(train.unit_id):
		return CommandResult.failure(&"invalid_building")
	var def: UnitDef = world.unit_defs.get_by_id(train.unit_id) as UnitDef
	if def == null:
		return CommandResult.failure(&"unknown_unit")
	if building.queue.size() >= world.rules.production_queue_max:
		return CommandResult.failure(&"queue_full")
	if not world.get_player(train.player).stock.spend(def.cost):
		return CommandResult.failure(&"cannot_afford")
	building.queue.append(def.id)
	world.push_event(&"unit_queued", {"building": building.id, "def": String(def.id), "player": train.player})
	return CommandResult.success(1)


func handle_cancel(world: World, command: Command) -> CommandResult:
	var cancel: CancelTrainCommand = command as CancelTrainCommand
	if cancel == null:
		return CommandResult.failure(&"invalid_command")
	var building: Building = _own_building(world, cancel.player, cancel.building_id)
	if building == null or cancel.slot >= building.queue.size():
		return CommandResult.failure(&"invalid_slot")
	var def: UnitDef = world.unit_defs.get_by_id(building.queue[cancel.slot]) as UnitDef
	if not world.get_player(cancel.player).stock.add_all(def.cost):
		return CommandResult.failure(&"stock_full")
	building.queue.remove_at(cancel.slot)
	if cancel.slot == 0:
		building.train_ticks = 0
	world.push_event(&"unit_dequeued", {"building": building.id, "def": String(def.id), "player": cancel.player})
	return CommandResult.success(1)


func handle_rally(world: World, command: Command) -> CommandResult:
	var rally: SetRallyPointCommand = command as SetRallyPointCommand
	if rally == null:
		return CommandResult.failure(&"invalid_command")
	var building: Building = _own_building(world, rally.player, rally.building_id)
	if building == null or building.def.trains.is_empty():
		return CommandResult.failure(&"invalid_building")
	if rally.cell != Locomotion.NO_CELL and not world.map.in_bounds(rally.cell):
		return CommandResult.failure(&"invalid_cell")
	building.rally = rally.cell
	return CommandResult.success(1)


static func _own_building(world: World, player: int, building_id: int) -> Building:
	var building: Building = world.get_building(building_id)
	return building if building != null and building.owner == player else null
