class_name AuraSystem
extends SimSystem
## Tick step right after Combat (TECHNICAL_ARCHITECTURE §7.3, ADR-068): every
## PERIOD ticks it recomputes the bonuses each unit gets from its surroundings
## (Combat.boost_*, COMBAT.md §8):
##  - support auras of allied units (UnitDef.aura_*): extra melee attack and
##    speed for the units within the radius that carry one of the aura's tags;
##    auras of the same kind do not stack, the strongest counts;
##  - fortified range (UnitDef.fortified_*): extra range while near one of the
##    owner's completed buildings tagged "fortification".
## Neighbours come from the CombatSystem's SpatialIndex, rebuilt earlier in the
## same tick, so the step adds no rebuild of its own. The boosts are saved with
## the unit (save v7): they change only here, so a loaded match continues
## exactly as the original.

## Ticks between two refreshes (20 Hz / 4 = 5 Hz, like target acquisition).
const PERIOD: int = 4
const FORTIFICATION_TAG: StringName = &"fortification"

var _combat: CombatSystem
## Units carrying an aura or a fortified range at the last refresh (reused).
var _sources: Array[Entity] = []
## Completed fortifications by owner at the last refresh (reused).
var _fortifications: Array[Building] = []


func _init(combat: CombatSystem) -> void:
	_combat = combat


func tick(world: World) -> void:
	if world.tick_count % PERIOD != 0 or _combat.index == null:
		return
	_sources.clear()
	for entity: Entity in world.get_entities():
		var combat: Combat = entity.combat
		combat.boost_attack = 0
		combat.boost_speed = 0.0
		combat.boost_range = 0.0
		if entity.hp > 0 and (entity.def.has_support() or entity.def.fortified_range > 0.0):
			_sources.append(entity)
	if _sources.is_empty():
		return
	_collect_fortifications(world)
	for source: Entity in _sources:
		if source.def.has_support():
			_spread(source)
		if source.def.fortified_range > 0.0 and _near_fortification(source):
			source.combat.boost_range = source.def.fortified_range


func _spread(source: Entity) -> void:
	var def: UnitDef = source.def
	var radius_squared: float = def.aura_radius * def.aura_radius
	for bucket: Array in _combat.index.buckets_near(source.position, def.aura_radius):
		for ally: Entity in bucket:
			if ally.owner != source.owner or ally.hp <= 0 or not _receives(def, ally.def):
				continue
			if source.position.distance_squared_to(ally.position) > radius_squared:
				continue
			ally.combat.boost_attack = maxi(ally.combat.boost_attack, def.aura_attack)
			ally.combat.boost_speed = maxf(ally.combat.boost_speed, def.aura_speed)


static func _receives(aura: UnitDef, unit: UnitDef) -> bool:
	if aura.aura_tags.is_empty():
		return true
	for tag: StringName in aura.aura_tags:
		if unit.tags.has(tag):
			return true
	return false


func _collect_fortifications(world: World) -> void:
	_fortifications.clear()
	for source: Entity in _sources:
		if source.def.fortified_range > 0.0:
			for building: Building in world.get_buildings():
				if building.complete and building.hp() > 0 and building.def.tags.has(FORTIFICATION_TAG):
					_fortifications.append(building)
			return


func _near_fortification(unit: Entity) -> bool:
	for building: Building in _fortifications:
		if building.owner == unit.owner and \
				TargetFinder.distance_to_building(unit.position, building) <= unit.def.fortified_radius:
			return true
	return false
