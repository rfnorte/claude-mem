class_name Projectile
extends RefCounted
## A missile in flight (COMBAT.md §4). Single-target missiles follow their
## target and hit it on arrival; area missiles fly to the point aimed at and
## hit everything there (a moving target can step out of the way). The
## damage comes from the attacker's def, so the hit counts even if the shooter
## died in the meantime. Pure data; the CombatSystem moves it.

var id: int
var owner: int
## Unit that fired it (0 if unknown); credited as the attacker of the hit.
var shooter: int = 0
var attacker_def: UnitDef
var target_unit: int = 0
var target_building: int = 0
## Logical position (cell units) and the one at the start of the tick (view interpolation).
var position: Vector2
var previous_position: Vector2
## Where it lands (updated each tick while a single target is alive).
var aim: Vector2
## Cells per tick.
var speed: float = 0.0


func _init(projectile_id: int, def: UnitDef, owner_id: int, from: Vector2, to: Vector2) -> void:
	id = projectile_id
	attacker_def = def
	owner = owner_id
	position = from
	previous_position = from
	aim = to


func is_area() -> bool:
	return attacker_def.area_radius > 0.0


func to_dict() -> Dictionary:
	return {
		"id": id, "owner": owner, "shooter": shooter, "def": String(attacker_def.id),
		"target_unit": target_unit, "target_building": target_building,
		"position": [position.x, position.y], "previous_position": [previous_position.x, previous_position.y],
		"aim": [aim.x, aim.y], "speed": speed,
	}


## Null when the data is invalid or the def is unknown.
static func from_dict(data: Dictionary, unit_defs: DefCatalog) -> Projectile:
	var projectile_id: int = data.get("id", 0)
	var def: UnitDef = unit_defs.get_by_id(StringName(str(data.get("def", "")))) as UnitDef
	var position_list: Array = data.get("position", [])
	var aim_list: Array = data.get("aim", [])
	var speed_value: float = data.get("speed", 0.0)
	if projectile_id <= 0 or def == null or position_list.size() != 2 or aim_list.size() != 2 or speed_value <= 0.0:
		return null
	var owner_id: int = data.get("owner", 0)
	var projectile: Projectile = Projectile.new(projectile_id, def, owner_id, _vector(position_list), _vector(aim_list))
	projectile.previous_position = _vector(data.get("previous_position", position_list))
	projectile.shooter = data.get("shooter", 0)
	projectile.target_unit = data.get("target_unit", 0)
	projectile.target_building = data.get("target_building", 0)
	projectile.speed = speed_value
	return projectile


static func _vector(value: Variant) -> Vector2:
	var pair: Array = value
	var x: float = pair[0]
	var y: float = pair[1]
	return Vector2(x, y)
