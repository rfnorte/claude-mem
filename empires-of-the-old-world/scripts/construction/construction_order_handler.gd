class_name ConstructionOrderHandler
extends RefCounted
## Executes PlaceBuilding, Build and CancelBuilding commands (ADR-020).
## Placement: validate (PlacementRules), pay the whole cost, place the
## foundation, move the player's own units out of it, send the builders.
## Cancel: refund the unused part of the cost, rounded down (never more than
## was paid), and remove the foundation.

var navigator: Navigator


func _init(nav: Navigator) -> void:
	navigator = nav


func register(processor: CommandProcessor) -> void:
	processor.register(PlaceBuildingCommand.TYPE, handle_place)
	processor.register(BuildCommand.TYPE, handle_build)
	processor.register(CancelBuildingCommand.TYPE, handle_cancel)


func handle_place(world: World, command: Command) -> CommandResult:
	var place: PlaceBuildingCommand = command as PlaceBuildingCommand
	if place == null:
		return CommandResult.failure(&"invalid_command")
	var def: BuildingDef = world.map.obstacle_defs.get_by_id(place.building_def) as BuildingDef
	var reason: StringName = PlacementRules.check(world, place.player, def, place.origin)
	if reason != PlacementRules.OK:
		return CommandResult.failure(reason)
	def = world.building_def_for(place.player, def.id)
	var stock: ResourceStock = world.get_player(place.player).stock
	if not stock.spend(def.cost):
		return CommandResult.failure(&"not_enough_resources")
	var building: Building = world.add_building(def, place.player, place.origin)
	if building == null:
		stock.add_all(def.cost)
		return CommandResult.failure(&"blocked")
	if def.blocks_movement:
		_evict_units(world, building)
	_assign_builders(world, builders(world, place.player, place.unit_ids), building)
	world.add_stat(&"buildings_placed")
	world.push_event(&"building_placed", {"building": building.id, "def": String(def.id), "player": place.player})
	return CommandResult.success(1)


func handle_build(world: World, command: Command) -> CommandResult:
	var build: BuildCommand = command as BuildCommand
	if build == null:
		return CommandResult.failure(&"invalid_command")
	var building: Building = world.get_building(build.building_id)
	if building == null or building.owner != build.player:
		return CommandResult.failure(&"invalid_target")
	if building.complete:
		return CommandResult.failure(&"already_complete")
	var workers: Array[Entity] = builders(world, build.player, build.unit_ids)
	if workers.is_empty():
		return CommandResult.failure(&"no_workers")
	_assign_builders(world, workers, building)
	return CommandResult.success(workers.size())


func handle_cancel(world: World, command: Command) -> CommandResult:
	var cancel: CancelBuildingCommand = command as CancelBuildingCommand
	if cancel == null:
		return CommandResult.failure(&"invalid_command")
	var building: Building = world.get_building(cancel.building_id)
	if building == null or building.owner != cancel.player:
		return CommandResult.failure(&"invalid_target")
	if building.complete:
		return CommandResult.failure(&"already_complete")
	var refund: Dictionary[StringName, int] = refund_of(building)
	if not world.get_player(cancel.player).stock.add_all(refund):
		return CommandResult.failure(&"stock_full")
	for entity: Entity in world.get_entities():
		if entity.work.task == Work.Task.BUILD and entity.work.target_id == building.id:
			entity.work.clear()
	world.remove_building(building.id)
	world.add_stat(&"buildings_cancelled")
	world.push_event(&"building_cancelled", {"building": building.id, "player": cancel.player})
	return CommandResult.success(1)


## Unused part of the cost: floor(cost * (1 - progress)) per resource (Building.refund).
static func refund_of(building: Building) -> Dictionary[StringName, int]:
	return building.refund()


## Own units able to build, ascending id.
static func builders(world: World, player: int, unit_ids: PackedInt32Array) -> Array[Entity]:
	var result: Array[Entity] = []
	for entity: Entity in world.owned_units(player, unit_ids):
		if entity.def.can_build:
			result.append(entity)
	return result


func _assign_builders(world: World, workers: Array[Entity], building: Building) -> void:
	for entity: Entity in workers:
		if not _is_inside(entity, building):
			navigator.stop(world, entity)
		entity.work.clear()
		entity.combat.clear()
		entity.work.task = Work.Task.BUILD
		entity.work.target_id = building.id
		entity.work.target_cell = building.origin


## Own units standing in (or stepping into) the new foundation walk to the nearest free cells.
func _evict_units(world: World, building: Building) -> void:
	for cell: Vector2i in MapObstacle.footprint_cells(building.origin, building.def.footprint):
		var entity: Entity = world.get_entity(world.occupancy.occupant(cell))
		if entity == null:
			continue
		var free: Array[Vector2i] = UnitFactory.free_cells_near(world, cell, 1, 8)
		if not free.is_empty():
			navigator.order_move(world, entity, free[0])
			world.add_stat(&"units_evicted")


static func _is_inside(entity: Entity, building: Building) -> bool:
	return building.rect().has_point(entity.get_cell())
