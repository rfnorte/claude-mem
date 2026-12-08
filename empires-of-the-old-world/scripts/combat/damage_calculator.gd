class_name DamageCalculator
extends RefCounted
## Damage of one hit (COMBAT.md §2), pure and stateless:
##   raw   = max(0, atk_m - arm_m) + max(0, atk_p - arm_p) + sum of the attacker's bonuses for the target's tags
##   final = max(1, round(raw * multiplier))
## The multiplier is 1.0 for direct hits; area hits fall off towards the edge.

## Damage at the edge of an area hit, as a fraction of the centre's.
const AREA_EDGE_FACTOR: float = 0.5


## `extra_melee`: melee attack added by a support aura (Combat.boost_attack); only
## units with a melee attack benefit.
static func damage(attacker: UnitDef, armor_melee: int, armor_pierce: int, tags: Array[StringName],
		multiplier: float = 1.0, extra_melee: int = 0) -> int:
	var melee: int = attacker.attack_melee + extra_melee if attacker.attack_melee > 0 else 0
	var raw: int = maxi(0, melee - armor_melee) + maxi(0, attacker.attack_pierce - armor_pierce)
	for tag: StringName in tags:
		raw += attacker.attack_bonus.get(tag, 0)
	return maxi(1, roundi(raw * multiplier))


static func against_unit(attacker: UnitDef, target: UnitDef, multiplier: float = 1.0, extra_melee: int = 0) -> int:
	return damage(attacker, target.armor_melee, target.armor_pierce, target.tags, multiplier, extra_melee)


static func against_building(attacker: UnitDef, target: BuildingDef, multiplier: float = 1.0,
		extra_melee: int = 0) -> int:
	return damage(attacker, target.armor_melee, target.armor_pierce, target.tags, multiplier, extra_melee)


## Multiplier of a unit's own strikes: 1 + low_hp_attack_bonus below half its
## hit points (CIVILIZATIONS.md §5, e.g. the Ulfhednar), 1 otherwise.
static func fury_factor(attacker: Entity) -> float:
	if attacker.def.low_hp_attack_bonus > 0.0 and attacker.hp * 2 < attacker.def.max_hp:
		return 1.0 + attacker.def.low_hp_attack_bonus
	return 1.0


## Multiplier of an area hit at `distance` cells from its centre (1 at the centre, 0.5 at the edge).
static func area_falloff(distance: float, radius: float) -> float:
	if radius <= 0.0:
		return 1.0
	return 1.0 - (1.0 - AREA_EDGE_FACTOR) * clampf(distance / radius, 0.0, 1.0)
