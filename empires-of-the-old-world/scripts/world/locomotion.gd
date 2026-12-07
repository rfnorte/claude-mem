class_name Locomotion
extends RefCounted
## Movement state of a unit: destination, remaining path, current cell step
## and congestion counters. Pure data; the Navigation module drives it.

## IDLE: no order. PATH_PENDING: waiting for the path queue. FOLLOWING: walking the
## path. WAITING: the next cell is taken; the unit waits, swaps or repaths.
enum Status { IDLE, PATH_PENDING, FOLLOWING, WAITING }

const NO_CELL: Vector2i = Vector2i(-1, -1)

var status: Status = Status.IDLE
var destination: Vector2i = NO_CELL
## Cells still to visit, in order (the current cell is not included).
var path: Array[Vector2i] = []
## A step from `step_from` to `step_to` (adjacent cells) is in progress.
var stepping: bool = false
var step_from: Vector2i = NO_CELL
var step_to: Vector2i = NO_CELL
## Ticks waited for the next cell; reset when the unit moves.
var wait_ticks: int = 0
## Ticks without progress since the order (or last progress); used to give up.
var blocked_ticks: int = 0
var repaths: int = 0
## Cell to avoid in the next path request (the blocked next cell), or NO_CELL.
var avoid_cell: Vector2i = NO_CELL
## Shift-queued targets, executed after arriving.
var queued_targets: Array[Vector2i] = []


func is_active() -> bool:
	return status == Status.PATH_PENDING or status == Status.FOLLOWING or status == Status.WAITING


## Cell from which a new path must start (the step target while stepping).
func planning_cell(current_cell: Vector2i) -> Vector2i:
	return step_to if stepping else current_cell


func clear_order() -> void:
	status = Status.IDLE
	destination = NO_CELL
	path.clear()
	queued_targets.clear()
	wait_ticks = 0
	blocked_ticks = 0
	repaths = 0
	avoid_cell = NO_CELL


func to_dict() -> Dictionary:
	var path_list: Array = []
	for cell: Vector2i in path:
		path_list.append([cell.x, cell.y])
	var queued_list: Array = []
	for cell: Vector2i in queued_targets:
		queued_list.append([cell.x, cell.y])
	return {
		"status": status, "destination": _pair(destination), "path": path_list, "stepping": stepping,
		"step_from": _pair(step_from), "step_to": _pair(step_to), "wait_ticks": wait_ticks,
		"blocked_ticks": blocked_ticks, "repaths": repaths, "avoid_cell": _pair(avoid_cell), "queued": queued_list,
	}


static func from_dict(data: Dictionary) -> Locomotion:
	var loco: Locomotion = Locomotion.new()
	var status_value: int = data.get("status", 0)
	loco.status = clampi(status_value, 0, Status.size() - 1) as Status
	loco.destination = cell_from(data.get("destination", []))
	for entry: Variant in data.get("path", []):
		loco.path.append(cell_from(entry))
	loco.stepping = data.get("stepping", false)
	loco.step_from = cell_from(data.get("step_from", []))
	loco.step_to = cell_from(data.get("step_to", []))
	loco.wait_ticks = data.get("wait_ticks", 0)
	loco.blocked_ticks = data.get("blocked_ticks", 0)
	loco.repaths = data.get("repaths", 0)
	loco.avoid_cell = cell_from(data.get("avoid_cell", []))
	for entry: Variant in data.get("queued", []):
		loco.queued_targets.append(cell_from(entry))
	return loco


static func _pair(cell: Vector2i) -> Array:
	return [cell.x, cell.y]


static func cell_from(value: Variant) -> Vector2i:
	if typeof(value) != TYPE_ARRAY:
		return NO_CELL
	var pair: Array = value
	if pair.size() != 2:
		return NO_CELL
	var x: int = pair[0]
	var y: int = pair[1]
	return Vector2i(x, y)
