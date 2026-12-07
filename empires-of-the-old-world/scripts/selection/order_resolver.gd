class_name OrderResolver
extends RefCounted
## Contextual right-click order (ECONOMY.md §11): what the selected units should
## do with the thing under the cursor. Pure: returns the Command to submit (or
## null), never changes the world.
##   huntable animal            -> Gather (hunt) with workers, Attack otherwise
##   enemy unit                  -> Attack (F5)
##   enemy building              -> Attack (F5)
##   resource source             -> Gather (trees, mines, carcasses, own finished field)
##   own unfinished building     -> Build
##   own drop-off, load accepted -> Deposit
##   anything else on the map    -> Move
## With only an own production building selected, a right click sets its rally
## point (rally_order).


## `unit_under` is the unit under the cursor (0 = none); `cell` the cell under it.
static func resolve(world: World, player: int, unit_ids: PackedInt32Array, cell: Vector2i, unit_under: int,
		queued: bool = false) -> Command:
	if unit_ids.is_empty() or not world.map.in_bounds(cell):
		return null
	var other: Entity = world.get_entity(unit_under)
	if other != null and other.owner != player and other.hp > 0:
		if not other.def.harvest_obstacle.is_empty() and _has_workers(world, player, unit_ids):
			return GatherCommand.new(player, unit_ids, 0, other.id)
		if _has_attackers(world, player, unit_ids, true):
			return AttackCommand.new(player, unit_ids, other.id)
	var enemy_building: Building = _enemy_building_at(world, player, cell)
	if enemy_building != null and _has_attackers(world, player, unit_ids, false):
		return AttackCommand.new(player, unit_ids, 0, enemy_building.id)
	var task: Command = task_at(world, player, unit_ids, cell)
	return task if task != null else MoveCommand.new(player, unit_ids, cell, queued)


## Work order for the map object on `cell`, or null when it offers none.
static func task_at(world: World, player: int, unit_ids: PackedInt32Array, cell: Vector2i) -> Command:
	var obstacle: MapObstacle = world.map.get_obstacle_at(cell)
	if obstacle == null or not _has_workers(world, player, unit_ids):
		return null
	var building: Building = world.get_building(obstacle.id)
	if building != null and building.owner == player:
		if not building.complete:
			return BuildCommand.new(player, unit_ids, building.id)
		if _carries_for(world, player, unit_ids, building):
			return DepositCommand.new(player, unit_ids, building.id)
	if ResourceFinder.source_usable(world, player, obstacle.id):
		return GatherCommand.new(player, unit_ids, obstacle.id)
	return null


## Rally point of an own complete building that trains units; null otherwise.
static func rally_order(world: World, player: int, building_id: int, cell: Vector2i) -> Command:
	var building: Building = world.get_building(building_id)
	if building == null or building.owner != player or not building.complete or building.def.trains.is_empty() \
			or not world.map.in_bounds(cell):
		return null
	return SetRallyPointCommand.new(player, building_id, cell)


static func _enemy_building_at(world: World, player: int, cell: Vector2i) -> Building:
	var obstacle: MapObstacle = world.map.get_obstacle_at(cell)
	var building: Building = world.get_building(obstacle.id) if obstacle != null else null
	return building if building != null and building.owner > 0 and building.owner != player else null


static func _has_attackers(world: World, player: int, unit_ids: PackedInt32Array, against_units: bool) -> bool:
	for entity: Entity in world.owned_units(player, unit_ids):
		if entity.def.can_attack() and (entity.def.attacks_units or not against_units):
			return true
	return false


static func _has_workers(world: World, player: int, unit_ids: PackedInt32Array) -> bool:
	for entity: Entity in world.owned_units(player, unit_ids):
		if entity.def.carry_capacity > 0 or entity.def.can_build:
			return true
	return false


static func _carries_for(world: World, player: int, unit_ids: PackedInt32Array, building: Building) -> bool:
	for entity: Entity in world.owned_units(player, unit_ids):
		if entity.work.carry_amount > 0 and building.accepts(entity.work.carry_type):
			return true
	return false
