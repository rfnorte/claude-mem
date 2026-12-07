class_name ProductionOrderHandler
extends RefCounted
## Executes TrainUnit, CancelTrain and SetRallyPoint commands (production
## queues of the military buildings and the village hall; CancelTrain also
## cancels a queued technology). Availability follows TechTree (F6).


func register(processor: CommandProcessor) -> void:
	processor.register(TrainUnitCommand.TYPE, handle_train)
	processor.register(CancelTrainCommand.TYPE, handle_cancel)
	processor.register(SetRallyPointCommand.TYPE, handle_rally)


func handle_train(world: World, command: Command) -> CommandResult:
	var train: TrainUnitCommand = command as TrainUnitCommand
	if train == null:
		return CommandResult.failure(&"invalid_command")
	var building: Building = _own_building(world, train.player, train.building_id)
	var base: UnitDef = world.unit_defs.get_by_id(train.unit_id) as UnitDef
	if base == null:
		return CommandResult.failure(&"unknown_unit")
	if building == null or not building.can_train(base.line_id()):
		return CommandResult.failure(&"invalid_building")
	var status: StringName = TechTree.unit_status(world, train.player, base.line_id())
	if status != TechTree.OK:
		return CommandResult.failure(status)
	# The player always trains the latest upgrade of the line, whichever id was asked.
	var def: UnitDef = world.unit_def_for(train.player, world.stats_of(train.player).current_unit(base.line_id()))
	if building.queue.size() >= world.rules.production_queue_max:
		return CommandResult.failure(&"queue_full")
	if not world.get_player(train.player).stock.spend(def.cost):
		return CommandResult.failure(&"cannot_afford")
	building.enqueue(def.id, def.cost)
	world.push_event(&"unit_queued", {"building": building.id, "def": String(def.id), "player": train.player})
	return CommandResult.success(1)


## Cancels a queued unit or technology and gives back what was paid for it.
func handle_cancel(world: World, command: Command) -> CommandResult:
	var cancel: CancelTrainCommand = command as CancelTrainCommand
	if cancel == null:
		return CommandResult.failure(&"invalid_command")
	var building: Building = _own_building(world, cancel.player, cancel.building_id)
	if building == null or cancel.slot >= building.queue.size():
		return CommandResult.failure(&"invalid_slot")
	var item_id: StringName = building.queue[cancel.slot]
	var amounts: Dictionary[StringName, int] = {}
	if cancel.slot < building.paid.size():
		amounts.assign(building.paid[cancel.slot])
	if not world.get_player(cancel.player).stock.add_all(amounts):
		return CommandResult.failure(&"stock_full")
	building.dequeue(cancel.slot)
	var kind: String = "tech" if world.tech_defs.has_id(item_id) else "def"
	world.push_event(&"unit_dequeued", {"building": building.id, kind: String(item_id), "player": cancel.player})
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
