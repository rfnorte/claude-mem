class_name TargetFinder
extends RefCounted
## Reach and target queries of the combat (COMBAT.md §4). Distances are in
## cells between unit centres; a building is measured to the nearest point of
## its footprint. Enemies are units and buildings of another player (owner 0,
## the wild animals, is never attacked automatically).

## Melee reach between unit centres: adjacent cells, diagonals included.
const MELEE_REACH: float = 1.5
## Melee reach from a unit centre to a footprint (a unit on an adjacent cell).
const MELEE_BUILDING_REACH: float = 1.0
## Slack on ranged reach between centres (a unit fills its cell).
const RANGE_SLACK: float = 0.5


static func is_enemy(owner: int, other_owner: int) -> bool:
	return other_owner > 0 and other_owner != owner


## `bonus`: extra range of ranged units (Combat.boost_range, e.g. near fortifications).
static func unit_reach(def: UnitDef, bonus: float = 0.0) -> float:
	return def.attack_range + bonus + RANGE_SLACK if def.is_ranged() else MELEE_REACH


static func building_reach(def: UnitDef, bonus: float = 0.0) -> float:
	return def.attack_range + bonus if def.is_ranged() else MELEE_BUILDING_REACH


static func distance_to_building(point: Vector2, building: Building) -> float:
	var low: Vector2 = Vector2(building.origin)
	var high: Vector2 = low + Vector2(building.def.footprint)
	return point.distance_to(Vector2(clampf(point.x, low.x, high.x), clampf(point.y, low.y, high.y)))


static func can_reach_unit(attacker: Entity, target: Entity) -> bool:
	var reach: float = unit_reach(attacker.def, attacker.combat.boost_range)
	var distance: float = attacker.position.distance_squared_to(target.position)
	return distance <= reach * reach and not too_close(attacker.def, distance)


## True when a target at squared distance `distance_squared` is inside the minimum range.
static func too_close(def: UnitDef, distance_squared: float) -> bool:
	return distance_squared < def.attack_min_range * def.attack_min_range


static func can_reach_building(attacker: Entity, building: Building) -> bool:
	return distance_to_building(attacker.position, building) <= building_reach(attacker.def, attacker.combat.boost_range)


## Nearest living enemy unit within `radius` and outside the unit's minimum
## range (ties: lowest id); null when none.
static func nearest_enemy_unit(index: SpatialIndex, entity: Entity, radius: float) -> Entity:
	var best: Entity = null
	var best_distance: float = radius * radius
	for bucket: Array in index.buckets_near(entity.position, radius):
		for item: Entity in bucket:
			if item.hp <= 0 or not is_enemy(entity.owner, item.owner):
				continue
			var distance: float = entity.position.distance_squared_to(item.position)
			if distance > best_distance or too_close(entity.def, distance):
				continue
			if best == null or distance < best_distance or item.id < best.id:
				best = item
				best_distance = distance
	return best


## The enemy attacking an own unit within `radius` of `entity` (nearest ally
## first, ties by id), when that enemy is alive and within `reach` of the ally:
## idle units come to the help of the units being hit nearby.
static func ally_attacker(world: World, index: SpatialIndex, entity: Entity, radius: float, reach: float) -> Entity:
	var best: Entity = null
	var best_distance: float = radius * radius
	for bucket: Array in index.buckets_near(entity.position, radius):
		for ally: Entity in bucket:
			if ally.owner != entity.owner or ally.combat.last_attacker == 0 or ally.hp <= 0:
				continue
			var distance: float = entity.position.distance_squared_to(ally.position)
			if distance > best_distance or best != null and distance == best_distance:
				continue
			var enemy: Entity = world.get_entity(ally.combat.last_attacker)
			if enemy != null and enemy.hp > 0 and is_enemy(entity.owner, enemy.owner) and \
					ally.position.distance_squared_to(enemy.position) <= reach * reach and \
					not too_close(entity.def, entity.position.distance_squared_to(enemy.position)):
				best = enemy
				best_distance = distance
	return best


## Nearest enemy building within `radius` of the unit (ties: lowest id); null when none.
static func nearest_enemy_building(world: World, entity: Entity, radius: float) -> Building:
	var best: Building = null
	var best_distance: float = radius
	for building: Building in world.get_buildings():
		if not is_enemy(entity.owner, building.owner) or building.hp() <= 0:
			continue
		var distance: float = distance_to_building(entity.position, building)
		if distance <= best_distance and (best == null or distance < best_distance):
			best = building
			best_distance = distance
	return best
