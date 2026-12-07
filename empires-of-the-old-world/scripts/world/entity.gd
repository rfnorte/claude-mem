class_name Entity
extends RefCounted
## A unit of the match (buildings and resources are map objects with state in
## World). Pure state: behaviour lives in systems (units, navigation, economy,
## construction). Referenced by `id` only.

## Behaviour state shown to the player and used by animations.
## Values are saved: new states are appended.
enum State { IDLE, MOVING, WAITING, GATHERING, BUILDING, ATTACKING, CHASING, RETREATING }

const STATE_NAMES: PackedStringArray = [
	"idle", "moving", "waiting", "gathering", "building", "attacking", "chasing", "retreating",
]

var id: int
var def: UnitDef
var owner: int
## Logical position (cell units, cell centre = cell + 0.5).
var position: Vector2
## Position at the start of the current tick (view interpolation).
var previous_position: Vector2
var state: State = State.IDLE
var locomotion: Locomotion = Locomotion.new()
var work: Work = Work.new()
## Hit points; the unit is removed from the world in the tick they reach 0.
var hp: int
var combat: Combat = Combat.new()


func _init(entity_id: int, unit_def: UnitDef, owner_id: int, cell: Vector2i) -> void:
	id = entity_id
	def = unit_def
	owner = owner_id
	position = cell_centre(cell)
	previous_position = position
	hp = unit_def.max_hp


func get_cell() -> Vector2i:
	return Vector2i(position.floor())


static func cell_centre(cell: Vector2i) -> Vector2:
	return Vector2(cell) + Vector2(0.5, 0.5)


func to_dict() -> Dictionary:
	return {
		"id": id, "def": String(def.id), "owner": owner,
		"position": [position.x, position.y], "previous_position": [previous_position.x, previous_position.y],
		"state": state, "locomotion": locomotion.to_dict(), "work": work.to_dict(),
		"hp": hp, "combat": combat.to_dict(),
	}


## Returns null when the data is invalid or the def is unknown.
static func from_dict(data: Dictionary, unit_defs: DefCatalog) -> Entity:
	var entity_id: int = data.get("id", 0)
	var unit_def: UnitDef = unit_defs.get_by_id(StringName(str(data.get("def", "")))) as UnitDef
	var position_list: Array = data.get("position", [])
	if entity_id <= 0 or unit_def == null or position_list.size() != 2:
		return null
	var owner_id: int = data.get("owner", 0)
	var entity: Entity = Entity.new(entity_id, unit_def, owner_id, Vector2i.ZERO)
	entity.position = _vector(position_list)
	entity.previous_position = _vector(data.get("previous_position", position_list))
	var state_value: int = data.get("state", 0)
	entity.state = clampi(state_value, 0, State.size() - 1) as State
	var loco_data: Dictionary = data.get("locomotion", {})
	entity.locomotion = Locomotion.from_dict(loco_data)
	var work_data: Dictionary = data.get("work", {})
	var restored_work: Work = Work.from_dict(work_data)
	if restored_work == null:
		return null
	entity.work = restored_work
	# v2 data has no combat part: full health, no target (migration v2 -> v3).
	var hp_value: int = data.get("hp", unit_def.max_hp)
	var combat_data: Dictionary = data.get("combat", {})
	var restored_combat: Combat = Combat.from_dict(combat_data)
	# The upper bound depends on the owner's bonuses: checked by WorldCodec.
	if hp_value <= 0 or restored_combat == null:
		return null
	entity.hp = hp_value
	entity.combat = restored_combat
	return entity


static func _vector(value: Variant) -> Vector2:
	var pair: Array = value
	var x: float = pair[0]
	var y: float = pair[1]
	return Vector2(x, y)
