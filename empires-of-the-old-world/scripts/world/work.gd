class_name Work
extends RefCounted
## Work order of a unit that gathers or builds (ECONOMY.md §3): what it works
## on, the phase of the cycle and what it carries. Pure data; the Economy and
## Construction systems drive it. Carried resources are part of the economy:
## they leave the source when picked up and enter the stock when deposited.

## GATHER: harvest `target_id` (or hunt `target_unit`). BUILD: build `target_id`.
## DEPOSIT: bring the load to `target_id` (a drop-off) and stop.
enum Task { NONE, GATHER, BUILD, DEPOSIT }
## TO_TARGET: walking to the work position. WORKING: at it. TO_DROPOFF: carrying a load home.
enum Phase { TO_TARGET, WORKING, TO_DROPOFF }

const TASK_NAMES: PackedStringArray = ["none", "gather", "build", "deposit"]

var task: Task = Task.NONE
var phase: Phase = Phase.TO_TARGET
## Map object (resource or building) worked on; 0 when none.
var target_id: int = 0
## Animal being hunted (entity id); 0 when none.
var target_unit: int = 0
## Last known origin of the target (used to find the carcass or a nearby source).
var target_cell: Vector2i = Locomotion.NO_CELL
## Resource type of the current gathering job.
var resource_type: StringName = &""
var carry_type: StringName = &""
var carry_amount: int = 0
## Fraction of the next resource unit already gathered.
var progress: float = 0.0
## Failed attempts to reach the work position (reset when it is reached).
var attempts: int = 0


func is_active() -> bool:
	return task != Task.NONE


## Stops the job; the load stays with the unit.
func clear() -> void:
	task = Task.NONE
	phase = Phase.TO_TARGET
	target_id = 0
	target_unit = 0
	target_cell = Locomotion.NO_CELL
	resource_type = &""
	progress = 0.0
	attempts = 0


func to_dict() -> Dictionary:
	return {
		"task": task, "phase": phase, "target_id": target_id, "target_unit": target_unit,
		"target_cell": [target_cell.x, target_cell.y], "resource_type": String(resource_type),
		"carry_type": String(carry_type), "carry_amount": carry_amount, "progress": progress, "attempts": attempts,
	}


static func from_dict(data: Dictionary) -> Work:
	var work: Work = Work.new()
	var task_value: int = data.get("task", 0)
	var phase_value: int = data.get("phase", 0)
	var carry_value: int = data.get("carry_amount", 0)
	var progress_value: float = data.get("progress", 0.0)
	var attempts_value: int = data.get("attempts", 0)
	work.task = clampi(task_value, 0, Task.size() - 1) as Task
	work.phase = clampi(phase_value, 0, Phase.size() - 1) as Phase
	work.target_id = data.get("target_id", 0)
	work.target_unit = data.get("target_unit", 0)
	work.target_cell = Locomotion.cell_from(data.get("target_cell", []))
	work.resource_type = StringName(str(data.get("resource_type", "")))
	work.carry_type = StringName(str(data.get("carry_type", "")))
	work.carry_amount = maxi(carry_value, 0)
	work.progress = clampf(progress_value, 0.0, 1.0)
	work.attempts = maxi(attempts_value, 0)
	if carry_value < 0 or work.carry_amount > 0 and not ResourceStock.is_type(work.carry_type):
		return null
	return work
