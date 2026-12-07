class_name Building
extends RefCounted
## State of a placed building (the map object with the same id carries the
## footprint). Built in stages: progress 0..1 by workers, then complete.

## Visual/construction stage (ISOMETRIC.md §12, ECONOMY.md §9).
enum Stage { FOUNDATION, FRAME, WALLS, COMPLETE }

const STAGE_NAMES: PackedStringArray = ["foundation", "frame", "walls", "complete"]

var id: int
var def: BuildingDef
var owner: int
var origin: Vector2i
## Construction progress in [0, 1].
var progress: float = 0.0
var complete: bool = false


func _init(building_id: int, building_def: BuildingDef, owner_id: int, origin_cell: Vector2i) -> void:
	id = building_id
	def = building_def
	owner = owner_id
	origin = origin_cell


func stage() -> Stage:
	if complete:
		return Stage.COMPLETE
	if progress < 1.0 / 3.0:
		return Stage.FOUNDATION
	return Stage.FRAME if progress < 2.0 / 3.0 else Stage.WALLS


## Hit points grow with construction: max_hp * (0.1 + 0.9 * progress) (ECONOMY.md §9).
func hp() -> int:
	if complete:
		return def.max_hp
	return maxi(1, roundi(def.max_hp * (0.1 + 0.9 * progress)))


func accepts(resource_type: StringName) -> bool:
	return complete and def.dropoff_types.has(resource_type)


## Unused part of the cost if cancelled now: floor(cost * (1 - progress)) per
## resource, never more than was paid (ECONOMY.md §9).
func refund() -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	for resource_type: StringName in def.cost:
		result[resource_type] = clampi(floori(def.cost[resource_type] * (1.0 - progress) + 0.000001), 0, def.cost[resource_type])
	return result


func rect() -> Rect2i:
	return Rect2i(origin, def.footprint)


## Logical centre of the footprint (cell units).
func centre() -> Vector2:
	return Vector2(origin) + Vector2(def.footprint) * 0.5


func to_dict() -> Dictionary:
	return {"id": id, "def": String(def.id), "owner": owner, "origin": [origin.x, origin.y],
		"progress": progress, "complete": complete}


## Null when the data is invalid or the def is not a building.
static func from_dict(data: Dictionary, object_defs: DefCatalog) -> Building:
	var building_id: int = data.get("id", 0)
	var building_def: BuildingDef = object_defs.get_by_id(StringName(str(data.get("def", "")))) as BuildingDef
	var origin_cell: Vector2i = Locomotion.cell_from(data.get("origin", []))
	if building_id <= 0 or building_def == null or origin_cell == Locomotion.NO_CELL:
		return null
	var owner_id: int = data.get("owner", 0)
	var progress_value: float = data.get("progress", 0.0)
	var building: Building = Building.new(building_id, building_def, owner_id, origin_cell)
	building.progress = clampf(progress_value, 0.0, 1.0)
	building.complete = data.get("complete", false)
	return building
