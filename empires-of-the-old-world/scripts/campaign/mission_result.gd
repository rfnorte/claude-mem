class_name MissionResult
extends RefCounted
## How a mission ended (CAMPAIGN.md §4–5): outcome, difficulty, time, the
## state of every objective and the Codex entries it unlocked. Built from the
## MissionRunner when the mission ends; recorded in the profile by
## CampaignProgress and shown on the result screen.

var mission_id: StringName = &""
var victory: bool = false
var difficulty: int = 1
var seconds: int = 0
var reason_key: String = ""
## [{id, primary, text_key, state}] in data order (state: MissionState.Objective).
var objectives: Array[Dictionary] = []
var codex: Array[StringName] = []


static func from_runner(runner: MissionRunner) -> MissionResult:
	var result: MissionResult = MissionResult.new()
	result.mission_id = runner.mission.id
	result.victory = runner.state.outcome == MissionState.Outcome.VICTORY
	result.difficulty = runner.difficulty
	var end_tick: int = runner.state.end_tick if runner.state.end_tick >= 0 else runner.world.tick_count
	result.seconds = (end_tick - runner.state.start_tick) / SimClock.TICK_RATE
	result.reason_key = runner.state.reason_key
	result.objectives = runner.objective_states()
	result.codex = runner.state.codex.duplicate()
	return result


func secondary_done() -> int:
	return _count(false, MissionState.Objective.COMPLETED)


func secondary_total() -> int:
	return _count(false, -1)


func primary_done() -> int:
	return _count(true, MissionState.Objective.COMPLETED)


func _count(primary: bool, wanted: int) -> int:
	var found: int = 0
	for entry: Dictionary in objectives:
		var is_primary: bool = entry["primary"]
		var value: int = entry["state"]
		if is_primary == primary and (wanted < 0 or value == wanted):
			found += 1
	return found


## Plain summary for the interface (the result screen cannot use this class):
## {mission, victory, difficulty, seconds, reason, objectives: [{text_key, primary, state}], codex: [ids]}.
func to_dict() -> Dictionary:
	var rows: Array = []
	for entry: Dictionary in objectives:
		rows.append({"text_key": entry["text_key"], "primary": entry["primary"], "state": entry["state"]})
	var entries: Array = []
	for entry_id: StringName in codex:
		entries.append(String(entry_id))
	return {"mission": String(mission_id), "victory": victory, "difficulty": difficulty, "seconds": seconds,
		"reason": reason_key, "objectives": rows, "codex": entries}
