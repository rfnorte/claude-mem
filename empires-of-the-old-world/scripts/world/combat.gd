class_name Combat
extends RefCounted
## Combat order of a unit (COMBAT.md §3–5): its target (a unit or a building,
## never both), whether the player ordered it, the attack timers and the leash
## anchor of automatic engagements. Pure data; the CombatSystem drives it.
## Timers count ticks so the simulation stays integer-deterministic.

## Unit being attacked (entity id); 0 when none.
var target_unit: int = 0
## Building being attacked (map object id); 0 when none.
var target_building: int = 0
## True for player/AI orders (no leash, the target is kept until it dies).
var ordered: bool = false
## Cell where an automatic engagement started (leash centre); NO_CELL when none.
var anchor: Vector2i = Locomotion.NO_CELL
## Ticks until the next attack may start.
var cooldown: int = 0
## Ticks until the current attack lands (0 = not attacking right now).
var windup: int = 0
## Ticks until the chase may re-order movement towards a moving target.
var repath: int = 0
## Target cell of the last chase order (re-ordered only when the target moved).
var chase_cell: Vector2i = Locomotion.NO_CELL
## Walking back (retreat order or end of an automatic chase); enemies are ignored.
var retreating: bool = false
## Last unit that damaged this one (retaliation); 0 when none.
var last_attacker: int = 0


func has_target() -> bool:
	return target_unit != 0 or target_building != 0


## Drops the target and the attack in progress; the cooldown keeps running so
## switching targets never gives a free hit.
func clear() -> void:
	target_unit = 0
	target_building = 0
	ordered = false
	anchor = Locomotion.NO_CELL
	windup = 0
	repath = 0
	chase_cell = Locomotion.NO_CELL
	retreating = false


func to_dict() -> Dictionary:
	return {
		"target_unit": target_unit, "target_building": target_building, "ordered": ordered,
		"anchor": [anchor.x, anchor.y], "cooldown": cooldown, "windup": windup, "repath": repath,
		"chase_cell": [chase_cell.x, chase_cell.y],
		"retreating": retreating, "last_attacker": last_attacker,
	}


static func from_dict(data: Dictionary) -> Combat:
	var combat: Combat = Combat.new()
	var unit_value: int = data.get("target_unit", 0)
	var building_value: int = data.get("target_building", 0)
	var cooldown_value: int = data.get("cooldown", 0)
	var windup_value: int = data.get("windup", 0)
	var repath_value: int = data.get("repath", 0)
	var attacker_value: int = data.get("last_attacker", 0)
	combat.target_unit = maxi(unit_value, 0)
	combat.target_building = maxi(building_value, 0)
	combat.ordered = data.get("ordered", false)
	combat.anchor = Locomotion.cell_from(data.get("anchor", []))
	combat.cooldown = maxi(cooldown_value, 0)
	combat.windup = maxi(windup_value, 0)
	combat.repath = maxi(repath_value, 0)
	combat.chase_cell = Locomotion.cell_from(data.get("chase_cell", []))
	combat.retreating = data.get("retreating", false)
	combat.last_attacker = maxi(attacker_value, 0)
	if combat.target_unit != 0 and combat.target_building != 0:
		return null
	return combat
