class_name MissionState
extends RefCounted
## Everything a running mission remembers (CAMPAIGN.md §3), saved with the
## match: objective states, triggers fired and waiting, variables, timers,
## dialogues seen, Codex entries unlocked and the outcome. Pure data.

enum Objective { HIDDEN, ACTIVE, COMPLETED, FAILED }
enum Outcome { NONE, VICTORY, DEFEAT }

const STATE_NAMES: PackedStringArray = ["hidden", "active", "completed", "failed"]
const OUTCOME_NAMES: PackedStringArray = ["none", "victory", "defeat"]

## Tick the mission started at (elapsed time is counted from it).
var start_tick: int = 0
var started: bool = false
var objectives: Dictionary[StringName, int] = {}
## trigger id -> times fired; trigger id -> tick of the last firing.
var fired: Dictionary[StringName, int] = {}
var last_fired: Dictionary[StringName, int] = {}
## Triggers switched on or off by actions (overrides TriggerDef.enabled).
var enabled: Dictionary[StringName, bool] = {}
## Delayed firings: [tick due, trigger id], in the order they were scheduled.
var pending: Array[Array] = []
var variables: Dictionary[StringName, float] = {}
## timer id -> [tick it ends, label key].
var timers: Dictionary[StringName, Array] = {}
var dialogues_seen: Array[StringName] = []
var codex: Array[StringName] = []
var outcome: Outcome = Outcome.NONE
var reason_key: String = ""
var end_tick: int = -1


func objective(objective_id: StringName) -> Objective:
	return objectives.get(objective_id, Objective.HIDDEN) as Objective


## Tick the timer ends at (-1 when it is not running).
func timer_end(timer_id: StringName) -> int:
	if not timers.has(timer_id):
		return -1
	var end: int = timers[timer_id][0]
	return end


## Tick the pending firing at `index` is due.
func due_tick(index: int) -> int:
	var due: int = pending[index][0]
	return due


func is_trigger_enabled(trigger: TriggerDef) -> bool:
	return enabled.get(trigger.id, trigger.enabled)


func times_fired(trigger_id: StringName) -> int:
	return fired.get(trigger_id, 0)


func is_waiting(trigger_id: StringName) -> bool:
	for entry: Array in pending:
		if entry[1] == trigger_id:
			return true
	return false


func to_dict() -> Dictionary:
	var pending_list: Array = []
	for entry: Array in pending:
		pending_list.append([entry[0], str(entry[1])])
	var timer_map: Dictionary = {}
	for timer_id: StringName in timers:
		timer_map[str(timer_id)] = timers[timer_id].duplicate()
	return {
		"start_tick": start_tick, "started": started, "objectives": _strings(objectives), "fired": _strings(fired),
		"last_fired": _strings(last_fired), "enabled": _strings(enabled), "pending": pending_list,
		"variables": _strings(variables), "timers": timer_map, "dialogues_seen": _names(dialogues_seen),
		"codex": _names(codex), "outcome": OUTCOME_NAMES[outcome], "reason": reason_key, "end_tick": end_tick,
	}


## Null when the data is malformed.
static func from_dict(data: Dictionary) -> MissionState:
	var state: MissionState = MissionState.new()
	state.start_tick = data.get("start_tick", 0)
	state.started = data.get("started", false)
	state.end_tick = data.get("end_tick", -1)
	state.reason_key = str(data.get("reason", ""))
	var outcome_index: int = OUTCOME_NAMES.find(str(data.get("outcome", "none")))
	if outcome_index < 0:
		return null
	state.outcome = outcome_index as Outcome
	var objective_data: Dictionary = data.get("objectives", {})
	for key: Variant in objective_data:
		var value: int = objective_data[key]
		if value < Objective.HIDDEN or value > Objective.FAILED:
			return null
		state.objectives[StringName(str(key))] = value
	var fired_data: Dictionary = data.get("fired", {})
	var last_data: Dictionary = data.get("last_fired", {})
	_load_ints(fired_data, state.fired)
	_load_ints(last_data, state.last_fired)
	var enabled_data: Dictionary = data.get("enabled", {})
	for key: Variant in enabled_data:
		var on: bool = enabled_data[key]
		state.enabled[StringName(str(key))] = on
	var variable_data: Dictionary = data.get("variables", {})
	for key: Variant in variable_data:
		var number: float = variable_data[key]
		state.variables[StringName(str(key))] = number
	if not _load_lists(state, data):
		return null
	return state


static func _load_lists(state: MissionState, data: Dictionary) -> bool:
	for entry: Variant in data.get("pending", []):
		var pair: Array = entry
		if pair.size() != 2:
			return false
		var due: int = pair[0]
		state.pending.append([due, StringName(str(pair[1]))])
	var timer_data: Dictionary = data.get("timers", {})
	for key: Variant in timer_data:
		var timer: Array = timer_data[key]
		if timer.size() != 2:
			return false
		var end: int = timer[0]
		state.timers[StringName(str(key))] = [end, str(timer[1])]
	for entry: Variant in data.get("dialogues_seen", []):
		state.dialogues_seen.append(StringName(str(entry)))
	for entry: Variant in data.get("codex", []):
		state.codex.append(StringName(str(entry)))
	return true


static func _load_ints(raw: Dictionary, into: Dictionary[StringName, int]) -> void:
	for key: Variant in raw:
		var number: int = raw[key]
		into[StringName(str(key))] = number


## A typed dictionary with StringName keys as JSON-compatible data (string keys).
static func _strings(source: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key: Variant in source:
		out[str(key)] = source[key]
	return out


static func _names(source: Array[StringName]) -> Array:
	var out: Array = []
	for item: StringName in source:
		out.append(String(item))
	return out
