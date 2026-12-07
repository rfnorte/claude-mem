class_name MoveOrderHandler
extends RefCounted
## Executes Move and Stop commands (ADR-020): validates the units, cancels
## their work orders (a carried load is kept), gives each
## its own destination cell around the target (DestinationPlanner, "Compact"
## arrangement) and starts their paths. Shift-queued moves are appended to
## units that already have an order.

var navigator: Navigator


func _init(nav: Navigator) -> void:
	navigator = nav


func register(processor: CommandProcessor) -> void:
	processor.register(MoveCommand.TYPE, handle_move)
	processor.register(StopCommand.TYPE, handle_stop)


func handle_move(world: World, command: Command) -> CommandResult:
	var move: MoveCommand = command as MoveCommand
	if move == null:
		return CommandResult.failure(&"invalid_command")
	if not world.map.in_bounds(move.target):
		return CommandResult.failure(&"target_out_of_bounds")
	var units: Array[Entity] = owned_units(world, move.player, move.unit_ids)
	if units.is_empty():
		return CommandResult.failure(&"no_units")
	var fresh: Array[Entity] = []
	for entity: Entity in units:
		entity.work.clear()
		entity.combat.clear()
		if move.queued and entity.locomotion.is_active():
			navigator.queue_target(entity, move.target)
		else:
			fresh.append(entity)
	var plan: Dictionary[int, Vector2i] = DestinationPlanner.plan(world, fresh, move.target)
	for entity: Entity in fresh:
		if plan.has(entity.id):
			navigator.order_move(world, entity, plan[entity.id])
		else:
			navigator.stop(world, entity)
			world.add_stat(&"orders_unreachable")
	return CommandResult.success(units.size())


func handle_stop(world: World, command: Command) -> CommandResult:
	var stop_command: StopCommand = command as StopCommand
	if stop_command == null:
		return CommandResult.failure(&"invalid_command")
	var units: Array[Entity] = owned_units(world, stop_command.player, stop_command.unit_ids)
	for entity: Entity in units:
		entity.work.clear()
		entity.combat.clear()
		navigator.stop(world, entity)
	return CommandResult.success(units.size())


## Existing, distinct units of `player`, in ascending id order.
static func owned_units(world: World, player: int, unit_ids: PackedInt32Array) -> Array[Entity]:
	return world.owned_units(player, unit_ids)
