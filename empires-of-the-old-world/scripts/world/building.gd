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
## Damage taken; hit points are the built ones minus this (destroyed at 0).
var damage: int = 0
## Units and technologies waiting (def ids, the first is in progress); paid when queued.
var queue: Array[StringName] = []
## What was paid for each queued item (same order as `queue`): a cancel gives
## back exactly this, whatever bonuses the player gained since.
var paid: Array[Dictionary] = []
## Ticks of production or research already spent on the first item of the queue.
var train_ticks: int = 0
## Cell where produced units walk to; NO_CELL = stay next to the building.
var rally: Vector2i = Locomotion.NO_CELL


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


## Hit points the building has without damage; they grow with construction:
## max_hp * (0.1 + 0.9 * progress) (ECONOMY.md §9).
func built_hp() -> int:
	if complete:
		return def.max_hp
	return maxi(1, roundi(def.max_hp * (0.1 + 0.9 * progress)))


## Current hit points (0 = destroyed).
func hp() -> int:
	return maxi(built_hp() - damage, 0)


## Ticks needed to produce one unit of `unit_def` in a building working at `rate`
## (also read by the UI for progress).
static func ticks_to_train(unit_def: UnitDef, rate: float = 1.0) -> int:
	return ticks_for(unit_def.train_time, rate)


## Ticks for `seconds` of work at `rate` (training or research).
static func ticks_for(seconds: float, rate: float = 1.0) -> int:
	return maxi(1, ceili(seconds / maxf(rate, 0.01) / SimClock.TICK_SECONDS - 0.000001))


## Produces units of the line `line_id`: complete and listing it.
func can_train(line_id: StringName) -> bool:
	return complete and def.trains.has(line_id)


## Adds an item paid with `cost` to the end of the queue.
func enqueue(item_id: StringName, cost: Dictionary[StringName, int]) -> void:
	queue.append(item_id)
	paid.append(cost.duplicate())


## Removes the item at `slot` and returns what was paid for it.
func dequeue(slot: int) -> Dictionary[StringName, int]:
	var refund_amounts: Dictionary[StringName, int] = {}
	if slot < paid.size():
		refund_amounts.assign(paid[slot])
		paid.remove_at(slot)
	queue.remove_at(slot)
	if slot == 0:
		train_ticks = 0
	return refund_amounts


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
	var queue_list: Array[String] = []
	for unit_id: StringName in queue:
		queue_list.append(String(unit_id))
	var paid_list: Array[Dictionary] = []
	for cost: Dictionary in paid:
		paid_list.append(ResourceStock.amounts_to_dict(cost))
	return {"id": id, "def": String(def.id), "owner": owner, "origin": [origin.x, origin.y],
		"progress": progress, "complete": complete, "damage": damage, "queue": queue_list,
		"train_ticks": train_ticks, "rally": [rally.x, rally.y], "paid": paid_list}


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
	# v2 data has no combat/production part: undamaged, empty queue (migration v2 -> v3).
	var damage_value: int = data.get("damage", 0)
	var ticks_value: int = data.get("train_ticks", 0)
	# Damage and queue depend on the owner's defs and are checked by WorldCodec.
	building.damage = maxi(damage_value, 0)
	building.train_ticks = maxi(ticks_value, 0)
	building.rally = Locomotion.cell_from(data.get("rally", []))
	for entry: Variant in data.get("queue", []):
		building.queue.append(StringName(str(entry)))
	# v3 data has no "paid" part: WorldCodec fills in the def costs.
	for entry: Variant in data.get("paid", []):
		var cost_data: Dictionary = entry
		var cost: Dictionary[StringName, int] = ResourceStock.amounts_from_dict(cost_data)
		building.paid.append(cost)
	return building
