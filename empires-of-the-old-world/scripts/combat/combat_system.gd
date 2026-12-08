class_name CombatSystem
extends SimSystem
## Tick step after Movement (TECHNICAL_ARCHITECTURE §7.3): target acquisition,
## chase, attacks, projectiles, deaths (COMBAT.md §3–7).
##  - Acquisition at 5 Hz (units in buckets by id) and only for idle units with
##    auto_attack: the last enemy that hit them, else the nearest enemy unit in
##    sight, else the nearest enemy building.
##  - Hysteresis: an automatic target is kept until it dies, escapes or the
##    leash breaks; it is only swapped for an enemy that can be hit right now
##    while the current one cannot. Ordered targets are never swapped.
##  - Attack: windup (ticks) then impact, cooldown from the start of the attack.
##    Melee cancels if the target leaves its reach; ranged releases anyway.
##  - Leash ("recuo"): an automatic chase that drags the unit further than
##    GameRules.combat_leash from where it started ends with a walk back.

## Ticks between two acquisition scans of the same unit (20 Hz / 4 = 5 Hz).
const SCAN_PERIOD: int = 4
## Ticks between two chase orders towards a moving target.
const REPATH_TICKS: int = 10
## An automatic target further than sight + this is considered escaped.
const ESCAPE_SLACK: float = 2.0
## The last attacker is answered when within sight + this.
const RETALIATION_SLACK: float = 4.0

var navigator: Navigator
var resolver: CombatResolver = CombatResolver.new()
var index: SpatialIndex


func _init(nav: Navigator) -> void:
	navigator = nav


func tick(world: World) -> void:
	if index == null:
		index = SpatialIndex.new(world.map.get_size())
	index.rebuild(world.get_entities())
	for entity: Entity in world.get_entities():
		if entity.hp > 0:
			_update(world, entity)
		else:
			_last_blow(world, entity)
	resolver.advance_projectiles(world, index)
	resolver.process_casualties(world)


func _update(world: World, entity: Entity) -> void:
	var combat: Combat = entity.combat
	if combat.cooldown > 0:
		combat.cooldown -= 1
	if combat.retreating:
		_walk_back(world, entity)
		return
	if not entity.def.can_attack():
		return
	if not combat.has_target() and _scan_due(world, entity) and _is_idle(entity):
		_acquire(world, entity)
	if combat.has_target():
		_engage(world, entity)


## A unit killed earlier in this tick still lands an attack due now: hits of
## the same tick are simultaneous, whatever the processing order (no id bias).
func _last_blow(world: World, entity: Entity) -> void:
	var combat: Combat = entity.combat
	if combat.windup != 1:
		return
	var unit: Entity = world.get_entity(combat.target_unit) if combat.target_unit != 0 else null
	var building: Building = world.get_building(combat.target_building) if combat.target_building != 0 else null
	if unit != null and TargetFinder.can_reach_unit(entity, unit) or building != null and \
			TargetFinder.can_reach_building(entity, building):
		combat.windup = 0
		_impact(world, entity, unit, building)


static func _scan_due(world: World, entity: Entity) -> bool:
	return (world.tick_count + entity.id) % SCAN_PERIOD == 0


static func _is_idle(entity: Entity) -> bool:
	return not entity.work.is_active() and not entity.locomotion.is_active() and not entity.locomotion.stepping


## Picks an automatic target; true when one was found.
func _acquire(world: World, entity: Entity) -> bool:
	var def: UnitDef = entity.def
	if not def.auto_attack:
		return false
	var combat: Combat = entity.combat
	if def.attacks_units:
		var unit: Entity = _attacker_to_answer(world, entity)
		if unit == null:
			unit = TargetFinder.nearest_enemy_unit(index, entity, def.sight)
		if unit == null:
			unit = TargetFinder.ally_attacker(world, index, entity, def.sight, def.sight + RETALIATION_SLACK)
		combat.target_unit = unit.id if unit != null else 0
	if not combat.has_target():
		var building: Building = TargetFinder.nearest_enemy_building(world, entity, def.sight)
		combat.target_building = building.id if building != null else 0
	if not combat.has_target():
		return false
	combat.ordered = false
	if combat.anchor == Locomotion.NO_CELL:
		combat.anchor = entity.get_cell()
	world.add_stat(&"targets_acquired")
	return true


## The enemy that hit this unit last, while alive and close enough.
func _attacker_to_answer(world: World, entity: Entity) -> Entity:
	var attacker: Entity = world.get_entity(entity.combat.last_attacker)
	if attacker == null or attacker.hp <= 0 or not TargetFinder.is_enemy(entity.owner, attacker.owner):
		return null
	var radius: float = entity.def.sight + RETALIATION_SLACK
	var distance: float = entity.position.distance_squared_to(attacker.position)
	return attacker if distance <= radius * radius and not TargetFinder.too_close(entity.def, distance) else null


func _engage(world: World, entity: Entity) -> void:
	var combat: Combat = entity.combat
	var unit: Entity = world.get_entity(combat.target_unit) if combat.target_unit != 0 else null
	var building: Building = world.get_building(combat.target_building) if combat.target_building != 0 else null
	if _target_gone(entity, unit, building):
		_target_lost(world, entity)
		return
	if not combat.ordered and _beyond_leash(world, entity):
		_start_walk_back(world, entity)
		return
	var in_reach: bool = TargetFinder.can_reach_unit(entity, unit) if unit != null \
		else TargetFinder.can_reach_building(entity, building)
	if not in_reach and _swap_for_reachable(world, entity):
		return
	if not in_reach and unit != null and TargetFinder.too_close(entity.def, entity.position.distance_squared_to(unit.position)):
		combat.windup = 0
		return  # ordered target inside the minimum range: wait for it to move away
	if not in_reach:
		if combat.windup > 0 and entity.def.is_ranged():
			_attack(world, entity, unit, building)  # the missile leaves anyway
		else:
			combat.windup = 0
		_chase(world, entity, unit, building)
		return
	if entity.locomotion.is_active():
		navigator.stop(world, entity)
	combat.chase_cell = Locomotion.NO_CELL
	# The attack may start during the last step: a unit arriving in reach is not
	# a windup behind the one standing still (melee mirrors stay even).
	_attack(world, entity, unit, building)


func _target_gone(entity: Entity, unit: Entity, building: Building) -> bool:
	var combat: Combat = entity.combat
	if combat.target_unit != 0:
		if unit == null or unit.hp <= 0:
			return true
		var distance: float = entity.position.distance_squared_to(unit.position)
		if combat.ordered:
			return false
		var radius: float = entity.def.sight + ESCAPE_SLACK
		return distance > radius * radius or TargetFinder.too_close(entity.def, distance)
	return building == null or building.hp() <= 0


func _beyond_leash(world: World, entity: Entity) -> bool:
	var anchor: Vector2i = entity.combat.anchor
	return anchor != Locomotion.NO_CELL and \
		entity.position.distance_to(Entity.cell_centre(anchor)) > world.rules.combat_leash


## Automatic engagements only, on scan ticks: an enemy unit in reach replaces an
## unreachable target (units do not walk past the enemy hitting them).
func _swap_for_reachable(world: World, entity: Entity) -> bool:
	var combat: Combat = entity.combat
	if combat.ordered or not entity.def.attacks_units or not _scan_due(world, entity):
		return false
	var near: Entity = TargetFinder.nearest_enemy_unit(index, entity, TargetFinder.unit_reach(entity.def, entity.combat.boost_range))
	if near == null or near.id == combat.target_unit:
		return false
	combat.target_unit = near.id
	combat.target_building = 0
	combat.windup = 0
	world.add_stat(&"target_swaps")
	return true


func _attack(world: World, entity: Entity, unit: Entity, building: Building) -> void:
	var combat: Combat = entity.combat
	var def: UnitDef = entity.def
	if combat.windup > 0:
		combat.windup -= 1
		if combat.windup == 0:
			_impact(world, entity, unit, building)
		return
	if combat.cooldown > 0:
		return
	combat.windup = maxi(1, roundi(def.attack_windup / SimClock.TICK_SECONDS))
	combat.cooldown = maxi(combat.windup + 1, roundi(def.attack_cooldown / SimClock.TICK_SECONDS))
	world.push_event(&"attack_started", {"unit": entity.id, "target_unit": combat.target_unit,
		"target_building": combat.target_building, "impact_ticks": combat.windup})


func _impact(world: World, entity: Entity, unit: Entity, building: Building) -> void:
	if entity.def.is_ranged():
		resolver.release(world, entity, unit, building)
	elif unit != null:
		resolver.strike_unit(world, entity.def, entity.id, entity.owner, unit, DamageCalculator.fury_factor(entity),
			entity.combat.boost_attack)
	else:
		resolver.strike_building(world, entity.def, entity.id, entity.owner, building,
			DamageCalculator.fury_factor(entity), entity.combat.boost_attack)


## Walks into reach: next to the target (melee and buildings) or towards it
## until in range (ranged units stop as soon as they can shoot).
func _chase(world: World, entity: Entity, unit: Entity, building: Building) -> void:
	var combat: Combat = entity.combat
	if combat.repath > 0:
		combat.repath -= 1
		return
	var target_cell: Vector2i = unit.get_cell() if unit != null else building.origin
	var moving: bool = entity.locomotion.is_active() or entity.locomotion.stepping
	if moving and target_cell == combat.chase_cell:
		return
	combat.chase_cell = target_cell
	combat.repath = REPATH_TICKS
	var rect: Rect2i = Rect2i(target_cell, Vector2i.ONE) if unit != null else building.rect()
	if navigator.order_approach(world, entity, rect, false):
		return
	if unit != null:
		navigator.order_move(world, entity, target_cell)  # crowded target: queue up behind the others
	elif not combat.ordered:
		_target_lost(world, entity)


## The target died, escaped or cannot be reached: look for another one at once
## (automatic engagements) or stop.
func _target_lost(world: World, entity: Entity) -> void:
	var combat: Combat = entity.combat
	var was_ordered: bool = combat.ordered
	var anchor: Vector2i = combat.anchor
	combat.clear()
	if entity.locomotion.is_active():
		navigator.stop(world, entity)
	if was_ordered or not entity.def.auto_attack:
		return
	combat.anchor = anchor
	if _acquire(world, entity):
		return
	combat.anchor = Locomotion.NO_CELL
	if anchor != Locomotion.NO_CELL and entity.get_cell().distance_to(anchor) > 2.0:
		combat.anchor = anchor
		_start_walk_back(world, entity)


## The walk back keeps its anchor (a retreat order has none): that tells it
## apart from an ordered retreat, which ignores enemies until it arrives.
func _start_walk_back(world: World, entity: Entity) -> void:
	var anchor: Vector2i = entity.combat.anchor
	entity.combat.clear()
	entity.combat.retreating = true
	entity.combat.anchor = anchor
	var plan: Dictionary[int, Vector2i] = DestinationPlanner.plan(world, [entity], anchor)
	if plan.has(entity.id):
		navigator.order_move(world, entity, plan[entity.id])
	world.add_stat(&"leash_returns")


func _walk_back(world: World, entity: Entity) -> void:
	var combat: Combat = entity.combat
	if not entity.locomotion.is_active() and not entity.locomotion.stepping:
		combat.retreating = false
		combat.anchor = Locomotion.NO_CELL
		return
	if combat.anchor == Locomotion.NO_CELL or not _scan_due(world, entity) or not entity.def.attacks_units:
		return
	# Hit on the way back: turn and fight there (a new engagement, new leash).
	var attacker: Entity = _attacker_to_answer(world, entity)
	if attacker != null and TargetFinder.can_reach_unit(entity, attacker):
		combat.retreating = false
		combat.target_unit = attacker.id
		combat.anchor = entity.get_cell()
