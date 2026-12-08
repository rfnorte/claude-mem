class_name MissionRunner
extends SimSystem
## Tick step 11 (TECHNICAL_ARCHITECTURE §7.3, CAMPAIGN.md §3): runs a mission
## on top of an ordinary match. Every EVAL_PERIOD ticks (4 Hz) it fires the
## triggers whose conditions hold (after their delay), updates the objectives
## and decides the outcome: victory when every primary objective is complete
## (unless the mission says otherwise), defeat when one fails or the player is
## eliminated. It changes the world only through Commands (`submit`), like the
## AI; the rest is mission state (saved) and events for the interface.
## Events: mission_started, objective_changed {objective, state, primary},
## mission_dialogue, mission_timer, mission_camera, mission_history,
## codex_unlocked {entry}, mission_ended {outcome, reason}.

const EVAL_PERIOD: int = 5
const DIFFICULTIES: PackedStringArray = ["easy", "normal", "hard"]

var mission: MissionDef
var state: MissionState = MissionState.new()
## 0 easy, 1 normal, 2 hard.
var difficulty: int = 1
## The human player (player 1 of the mission).
var player: int = 1
## Receives the commands of the mission's actions (the match's command queue).
var submit: Callable
## World of the last tick (set at every tick; actions and conditions use it).
## Held weakly: the runner is one of the world's systems, and a strong
## reference both ways would keep the whole match alive after it ends.
var world: World:
	get:
		return _world.get_ref() as World if _world != null else null
	set(value):
		_world = weakref(value) if value != null else null

var _world: WeakRef = null


func _init(mission_def: MissionDef, level: int, submit_command: Callable, human: int = 1) -> void:
	mission = mission_def
	difficulty = clampi(level, 0, DIFFICULTIES.size() - 1)
	submit = submit_command
	player = human


static func difficulty_index(level: StringName) -> int:
	return maxi(DIFFICULTIES.find(String(level)), 0)


func tick(current: World) -> void:
	world = current
	if not state.started:
		_start()
	if state.outcome != MissionState.Outcome.NONE:
		return
	_run_due()
	if world.tick_count % EVAL_PERIOD != 0:
		return
	_evaluate_triggers()
	if state.outcome == MissionState.Outcome.NONE:
		_evaluate_objectives()
	if state.outcome == MissionState.Outcome.NONE:
		_check_end()


func elapsed_seconds() -> float:
	return (world.tick_count - state.start_tick) / float(SimClock.TICK_RATE)


func is_over() -> bool:
	return state.outcome != MissionState.Outcome.NONE


## Count of a `scaled` spawn at the chosen difficulty (at least one).
func scaled_count(base: float) -> int:
	var scale: float = mission.spawn_scale[difficulty] if difficulty < mission.spawn_scale.size() else 1.0
	return maxi(roundi(base * scale), 1)


func area_cell(area_id: StringName) -> Vector2i:
	var area: MissionAreaDef = mission.get_area(area_id)
	return area.centre_cell() if area != null else Vector2i.ZERO


func set_objective(objective_id: StringName, value: MissionState.Objective) -> void:
	var objective: ObjectiveDef = mission.get_objective(objective_id)
	if objective == null or state.objective(objective_id) == value:
		return
	var previous: MissionState.Objective = state.objective(objective_id)
	if previous == MissionState.Objective.COMPLETED or previous == MissionState.Objective.FAILED:
		return  # a decided objective stays decided
	state.objectives[objective_id] = value
	world.push_event(&"objective_changed", {"objective": String(objective_id), "state": MissionState.STATE_NAMES[value],
		"primary": objective.primary})


func unlock_codex(entry: StringName) -> void:
	if state.codex.has(entry):
		return
	state.codex.append(entry)
	world.push_event(&"codex_unlocked", {"entry": String(entry)})


## Ends the mission (once). Victory unlocks the mission's Codex entries.
func end(outcome: MissionState.Outcome, reason_key: String) -> void:
	if is_over():
		return
	state.outcome = outcome
	state.reason_key = reason_key
	state.end_tick = world.tick_count
	if outcome == MissionState.Outcome.VICTORY:
		for entry: StringName in mission.codex_unlocks:
			unlock_codex(entry)
	world.push_event(&"mission_ended", {"outcome": MissionState.OUTCOME_NAMES[outcome], "reason": reason_key,
		"mission": String(mission.id)})


## Objectives in data order with their state (for results and the interface).
func objective_states() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for objective: ObjectiveDef in mission.objectives:
		list.append({"id": objective.id, "primary": objective.primary, "text_key": objective.text_key,
			"state": state.objective(objective.id)})
	return list


func to_dict() -> Dictionary:
	return {"mission": String(mission.id), "difficulty": difficulty, "player": player, "state": state.to_dict()}


## Null when the data is for another mission or malformed.
static func from_dict(data: Dictionary, mission_def: MissionDef, submit_command: Callable) -> MissionRunner:
	if mission_def == null or str(data.get("mission", "")) != String(mission_def.id):
		return null
	var state_data: Dictionary = data.get("state", {})
	var restored: MissionState = MissionState.from_dict(state_data)
	if restored == null:
		return null
	var level: int = data.get("difficulty", 1)
	var human: int = data.get("player", 1)
	var runner: MissionRunner = MissionRunner.new(mission_def, level, submit_command, human)
	runner.state = restored
	return runner


func _start() -> void:
	state.started = true
	state.start_tick = world.tick_count
	for objective: ObjectiveDef in mission.objectives:
		if objective.visible:
			state.objectives[objective.id] = MissionState.Objective.ACTIVE
	world.push_event(&"mission_started", {"mission": String(mission.id)})


## Delayed firings whose time has come, in the order they were scheduled.
func _run_due() -> void:
	while not state.pending.is_empty() and state.due_tick(0) <= world.tick_count:
		var trigger_id: StringName = state.pending.pop_front()[1]
		for trigger: TriggerDef in mission.triggers:
			if trigger.id == trigger_id:
				_fire(trigger)
		if is_over():
			return


func _evaluate_triggers() -> void:
	for trigger: TriggerDef in mission.triggers:
		if is_over():
			return
		if not _ready_to_fire(trigger) or not _holds(trigger):
			continue
		if trigger.delay <= 0.0:
			_fire(trigger)
		else:
			var due: int = world.tick_count + roundi(trigger.delay * SimClock.TICK_RATE)
			var at: int = state.pending.size()
			while at > 0 and state.due_tick(at - 1) > due:
				at -= 1
			state.pending.insert(at, [due, trigger.id])


func _ready_to_fire(trigger: TriggerDef) -> bool:
	if not state.is_trigger_enabled(trigger) or state.is_waiting(trigger.id):
		return false
	var times: int = state.times_fired(trigger.id)
	if times == 0:
		return true
	if not trigger.repeatable:
		return false
	return world.tick_count - state.last_fired.get(trigger.id, 0) >= roundi(trigger.cooldown * SimClock.TICK_RATE)


func _holds(trigger: TriggerDef) -> bool:
	if trigger.conditions.is_empty():
		return true
	for condition: ConditionDef in trigger.conditions:
		var holds: bool = ConditionCatalog.evaluate(self, condition)
		if holds and not trigger.match_all:
			return true
		if not holds and trigger.match_all:
			return false
	return trigger.match_all


func _fire(trigger: TriggerDef) -> void:
	state.fired[trigger.id] = state.times_fired(trigger.id) + 1
	state.last_fired[trigger.id] = world.tick_count
	for action: ActionDef in trigger.actions:
		ActionCatalog.run(self, action)
		if is_over():
			return


func _evaluate_objectives() -> void:
	for objective: ObjectiveDef in mission.objectives:
		if state.objective(objective.id) != MissionState.Objective.ACTIVE:
			continue
		for condition: ConditionDef in objective.fail:
			if ConditionCatalog.evaluate(self, condition):
				set_objective(objective.id, MissionState.Objective.FAILED)
				break
		if state.objective(objective.id) == MissionState.Objective.ACTIVE and not objective.complete.is_empty() \
				and objective.complete.all(func(condition: ConditionDef) -> bool: return ConditionCatalog.evaluate(self, condition)):
			set_objective(objective.id, MissionState.Objective.COMPLETED)


func _check_end() -> void:
	var all_primaries: bool = true
	for objective: ObjectiveDef in mission.objectives:
		if not objective.primary:
			continue
		var value: MissionState.Objective = state.objective(objective.id)
		if value == MissionState.Objective.FAILED:
			end(MissionState.Outcome.DEFEAT, "MISSION_REASON_OBJECTIVE_FAILED")
			return
		all_primaries = all_primaries and value == MissionState.Objective.COMPLETED
	if mission.lose_on_elimination and not VictorySystem.assets_by_player(world).has(player):
		end(MissionState.Outcome.DEFEAT, "MISSION_REASON_ELIMINATED")
	elif mission.win_on_primaries and all_primaries:
		end(MissionState.Outcome.VICTORY, "MISSION_REASON_OBJECTIVES")
