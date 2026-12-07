class_name CombatOrderHandler
extends RefCounted
## Executes Attack and Retreat commands (COMBAT.md §3–4): validates the units
## and the target and sets their combat order; the CombatSystem runs it.

var navigator: Navigator


func _init(nav: Navigator) -> void:
	navigator = nav


func register(processor: CommandProcessor) -> void:
	processor.register(AttackCommand.TYPE, handle_attack)
	processor.register(RetreatCommand.TYPE, handle_retreat)


func handle_attack(world: World, command: Command) -> CommandResult:
	var attack: AttackCommand = command as AttackCommand
	if attack == null:
		return CommandResult.failure(&"invalid_command")
	var unit: Entity = world.get_entity(attack.target_unit) if attack.target_unit != 0 else null
	var building: Building = world.get_building(attack.target_building) if attack.target_building != 0 else null
	var target_owner: int = unit.owner if unit != null else (building.owner if building != null else attack.player)
	if target_owner == attack.player or (unit != null and unit.hp <= 0) or (building != null and building.hp() <= 0):
		return CommandResult.failure(&"invalid_target")
	var count: int = 0
	for entity: Entity in world.owned_units(attack.player, attack.unit_ids):
		if not entity.def.can_attack() or (unit != null and not entity.def.attacks_units):
			continue
		_order(world, entity, attack.target_unit, attack.target_building)
		count += 1
	return CommandResult.success(count) if count > 0 else CommandResult.failure(&"no_attackers")


func handle_retreat(world: World, command: Command) -> CommandResult:
	var retreat: RetreatCommand = command as RetreatCommand
	if retreat == null:
		return CommandResult.failure(&"invalid_command")
	var count: int = 0
	for entity: Entity in world.owned_units(retreat.player, retreat.unit_ids):
		var shelter: Building = nearest_own_building(world, entity)
		if shelter == null:
			continue
		entity.work.clear()
		entity.combat.clear()
		if navigator.order_approach(world, entity, shelter.rect(), false):
			entity.combat.retreating = entity.locomotion.is_active()
			count += 1
	return CommandResult.success(count) if count > 0 else CommandResult.failure(&"no_shelter")


## Nearest complete building of the unit's owner (ties: lowest id); null when none.
static func nearest_own_building(world: World, entity: Entity) -> Building:
	var best: Building = null
	var best_distance: float = 0.0
	for building: Building in world.get_buildings():
		if building.owner != entity.owner or not building.complete:
			continue
		var distance: float = TargetFinder.distance_to_building(entity.position, building)
		if best == null or distance < best_distance:
			best = building
			best_distance = distance
	return best


func _order(world: World, entity: Entity, unit_id: int, building_id: int) -> void:
	navigator.stop(world, entity)
	entity.work.clear()
	var combat: Combat = entity.combat
	combat.clear()
	combat.target_unit = unit_id
	combat.target_building = building_id
	combat.ordered = true
